// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Atari;

/// <summary>
///  GTIA (CO14805), or the CTIA before it: the colours, the four players and four missiles, their priorities and
///  collisions, the console keys, the speaker and the joystick triggers.
/// </summary>
/// <remarks>
///  <para>
///   Behaviour follows the Altirra Hardware Reference Manual, chapter 6. GTIA draws two colour clocks a machine cycle
///   from the playfield codes ANTIC leaves in <see cref="Playfield"/>, over the visible clocks <c>$22-$DD</c> of
///   scan lines 8-247, into a 376 × 240 frame: two pixels a colour clock, so high-resolution modes keep their half
///   clocks.
///  </para>
///  <para>
///   Priority is the manual's gate logic (6.7), so the unofficial <c>PRIOR</c> combinations mix and black out as the
///   chip does. Counting from the first of the two colour clocks of the cycle that wrote it, a graphics register
///   changes one clock later, <c>PRIOR</c>'s mode bits two (one from no mode to mode 10), and a size three, as the
///   examples in section 6.10 have them, without the clock of artifacts some mode changes show. Other writes take
///   effect at once: a colour change shows a clock later than 6.10's table gives.
///  </para>
///  <para>
///   A position changes five clocks later. Section 6.10 says five too, but its example puts that two clocks earlier,
///   which would stop the player that Acid800's test of retriggering (Avery Lee, MIT licence) sees displayed.
///  </para>
/// </remarks>
public sealed class Gtia
{
    /// <summary>
    ///  The frame's width: 188 visible colour clocks of two pixels each.
    /// </summary>
    public const int FrameWidth = (AtariTiming.EndVisibleClock - AtariTiming.FirstVisibleClock) * 2;

    /// <summary>
    ///  The frame's height: scan lines 8-247.
    /// </summary>
    public const int FrameHeight = AtariTiming.VerticalBlankLine - AtariTiming.FirstDisplayLine;

    /// <summary>
    ///  Marks a high-resolution playfield clock in <see cref="Playfield"/>; bits 1 and 0 are its two half-clock pixels.
    /// </summary>
    public const byte HiresFlag = 0x10;

    private const int PendingSize = 16;

    // Stands for PRIOR's mode bits among the delayed writes.
    private const int ModeRegister = 0x20;

    private readonly byte[] _playfield = new byte[AtariTiming.ColorClocksPerLine + 32];
    private readonly byte[] _frame = new byte[FrameWidth * FrameHeight * 4];
    private readonly byte[] _colors = new byte[9];
    private readonly byte[] _playerPosition = new byte[4];
    private readonly byte[] _missilePosition = new byte[4];
    private readonly byte[] _playerSize = new byte[4];
    private readonly byte[] _playerGraphics = new byte[4];
    private readonly byte[] _playerShift = new byte[4];
    private readonly byte[] _playerState = new byte[4];
    private readonly byte[] _missileShift = new byte[4];
    private readonly byte[] _missileState = new byte[4];
    private readonly byte[] _missileToPlayfield = new byte[4];
    private readonly byte[] _playerToPlayfield = new byte[4];
    private readonly byte[] _missileToPlayer = new byte[4];
    private readonly byte[] _playerToPlayer = new byte[4];

    // How many of the eight objects start at each colour clock (their HPOS), and which objects' shifters hold bits:
    // players in bits 0-3, missiles in 4-7. A clock where neither is so shifts nothing out.
    private readonly byte[] _objectsAt = new byte[256];
    private int _shifting;
    private readonly (int Clock, byte Register, byte Value)[] _pending = new (int, byte, byte)[PendingSize];
    private readonly uint[] _palette;
    private readonly AtariGraphicsChip _chip;
    private readonly AtariVideoStandard _standard;

    private int _pendingCount;
    private byte _missileSize;
    private byte _missileGraphics;
    private byte _consoleOutput;
    private byte _triggerLatch = 0x0F;
    private int _line;
    private int _beam;
    private int _drawn;
    private bool _hires;
    private bool _blankingOpen;

    // PRIOR's mode bits as the display sees them, 0-3, and whether they have reset the high-resolution flip-flop,
    // which is only set in horizontal blank (6.8).
    private int _mode;
    private bool _hiresReset;

    /// <summary>
    ///  Constructs a GTIA at power-on.
    /// </summary>
    /// <param name="chip">GTIA or the earlier CTIA.</param>
    /// <param name="standard">The television standard, for the <c>PAL</c> register and the palette.</param>
    internal Gtia(AtariGraphicsChip chip, AtariVideoStandard standard)
    {
        _chip = chip;
        _standard = standard;
        _palette = AtariPalette.Create(standard);
        _objectsAt[0] = 8;
    }

    /// <summary>
    ///  Gets the playfield codes for the current scan line, by colour clock, which ANTIC fills ahead of the beam.
    /// </summary>
    internal Span<byte> Playfield => _playfield;

    /// <summary>
    ///  Gets or sets whether ANTIC is sending a high-resolution mode (2, 3 or F) on this line.
    /// </summary>
    internal bool Hires
    {
        get => _hires;
        set
        {
            if (_hires == value) { return; }
            CatchUp();
            _hires = value;
        }
    }

    /// <summary>
    ///  Gets or sets whether ANTIC sends playfield codes in vertical blank, as it does by mistake for a high-resolution
    ///  instruction left in its register. The real picture loses its vertical sync too, which isn't shown.
    /// </summary>
    internal bool BlankingOpen
    {
        get => _blankingOpen;
        set
        {
            if (_blankingOpen == value) { return; }
            CatchUp();
            _blankingOpen = value;
        }
    }

    /// <summary>
    ///  Gets or sets the console keys held, as <c>CONSOL</c> bits: 0 START, 1 SELECT, 2 OPTION.
    /// </summary>
    public byte ConsoleKeys { get; set; }

    /// <summary>
    ///  Gets or sets the joystick triggers held, bits 0-3 for triggers 0-3.
    /// </summary>
    public byte Triggers { get; set; }

    /// <summary>
    ///  Gets or sets whether <c>TRIG3</c> is held at 0 because an XL's or XE's cartridge slot, whose sense it reads, has no
    ///  cartridge at <c>$A000</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is apart from <see cref="Triggers"/>, which the host sets from its own thread.
    ///  </para>
    /// </remarks>
    internal bool NoCartridge { get; set; }

    // The trigger lines that are low.
    private int LowTriggers => NoCartridge ? Triggers | 0x08 : Triggers;

    /// <summary>
    ///  Gets the console speaker's level: <c>CONSOL</c> bit 3 as written.
    /// </summary>
    public bool Speaker => (_consoleOutput & 0x08) != 0;

    /// <summary>
    ///  Gets <c>PRIOR</c>.
    /// </summary>
    public byte Priority { get; private set; }

    /// <summary>
    ///  Gets <c>GRACTL</c>: bit 0 takes missile DMA, bit 1 player DMA, bit 2 latches the triggers.
    /// </summary>
    public byte GraphicsControl { get; private set; }

    /// <summary>
    ///  Gets <c>VDELAY</c>: bits 0-3 missiles and 4-7 players load their DMA only on odd scan lines.
    /// </summary>
    public byte VerticalDelay { get; private set; }

    /// <summary>
    ///  Gets a colour register: 0-3 <c>COLPM0</c>-<c>COLPM3</c>, 4-7 <c>COLPF0</c>-<c>COLPF3</c>, 8 <c>COLBK</c>.
    /// </summary>
    /// <param name="index">The register.</param>
    /// <returns>The colour: the hue in bits 4-7 and the luminance in bits 1-3.</returns>
    public byte Color(int index) => _colors[index];

    /// <summary>
    ///  Gets the frame as it was drawn, 376 × 240 RGBA.
    /// </summary>
    public ReadOnlySpan<byte> Frame
    {
        get
        {
            CatchUp();
            return _frame;
        }
    }

    /// <summary>
    ///  Gets the RGBA of a colour value.
    /// </summary>
    /// <param name="color">The colour: hue in bits 4-7, luminance in bits 0-3.</param>
    /// <returns>The colour as <c>0xAABBGGRR</c>.</returns>
    public uint Rgba(byte color) => _palette[color];

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">The register, the address's low five bits.</param>
    /// <returns>The value.</returns>
    public byte Read(int register)
    {
        register &= 0x1F;
        if (register < 0x10) { CatchUp(); }
        return register switch
        {
            <= 0x03 => _missileToPlayfield[register],
            <= 0x07 => _playerToPlayfield[register - 4],
            <= 0x0B => _missileToPlayer[register - 8],
            <= 0x0F => _playerToPlayer[register - 12],
            <= 0x13 => (byte)(((GraphicsControl & 4) != 0 ? _triggerLatch : ~LowTriggers) >> (register - 0x10) & 1),
            0x14 => _standard == AtariVideoStandard.Pal ? (byte)0x01 : (byte)0x0F,
            0x1F => (byte)(~ConsoleKeys & ~_consoleOutput & 0x0F),
            _ => 0x0F
        };
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register, the address's low five bits.</param>
    /// <param name="value">The value.</param>
    /// <param name="cycle">The cycle within the scan line, which times a delayed write.</param>
    public void Write(int register, byte value, int cycle)
    {
        CatchUp();
        register &= 0x1F;
        if (register <= 0x0C)
        {
            Defer((2 * cycle) + (register <= 0x07 ? 5 : 3), register, value);
            return;
        }

        if (register <= 0x11)
        {
            Defer((2 * cycle) + 1, register, value);
            return;
        }

        if (register == 0x1B && _chip == AtariGraphicsChip.Gtia && (value ^ Priority) >= 0x40)
        {
            Defer((2 * cycle) + (Priority < 0x40 && value >> 6 == 2 ? 1 : 2), ModeRegister, (byte)(value >> 6));
        }

        Apply(register, value, 0);
    }

    /// <summary>
    ///  Pulls a trigger line low for a moment, too short for <c>TRIG0</c>-<c>TRIG3</c> to be read low but enough for
    ///  their latches when <c>GRACTL</c> has them on.
    /// </summary>
    /// <param name="port">The controller port, 0-3.</param>
    internal void PulseTrigger(int port)
    {
        if ((GraphicsControl & 4) != 0) { _triggerLatch &= (byte)~(1 << port); }
    }

    /// <summary>
    ///  Gets whether a pixel of the frame, as the beam last drew it, is bright enough for a light pen to see.
    /// </summary>
    /// <param name="x">The pixel's column in the frame.</param>
    /// <param name="y">The pixel's line in the frame.</param>
    /// <returns>Whether its brightest component is at least a quarter of the brightest there is.</returns>
    internal bool IsLit(int x, int y)
    {
        CatchUp();
        ReadOnlySpan<byte> pixel = _frame.AsSpan(((y * FrameWidth) + x) * 4, 3);
        return Math.Max(pixel[0], Math.Max(pixel[1], pixel[2])) >= 0x40;
    }

    /// <summary>
    ///  Loads missile DMA for a scan line, if <c>GRACTL</c> takes it and <c>VDELAY</c> allows it.
    /// </summary>
    /// <param name="data">The missiles' bits: missile 3 in bits 7-6 down to missile 0 in bits 1-0.</param>
    /// <param name="line">The scan line.</param>
    internal void LoadMissiles(byte data, int line)
    {
        if ((GraphicsControl & 1) == 0) { return; }
        CatchUp();
        if ((line & 1) == 0 && (VerticalDelay & 0x0F) != 0)
        {
            // Missiles with VDELAY set keep their old bits on even lines.
            byte keep = 0;
            for (int missile = 0; missile < 4; missile++)
            {
                if ((VerticalDelay & (1 << missile)) != 0) { keep |= (byte)(3 << (missile * 2)); }
            }

            _missileGraphics = (byte)((_missileGraphics & keep) | (data & ~keep));
            return;
        }

        _missileGraphics = data;
    }

    /// <summary>
    ///  Loads a player's DMA for a scan line, if <c>GRACTL</c> takes it and <c>VDELAY</c> allows it.
    /// </summary>
    /// <param name="player">The player, 0-3.</param>
    /// <param name="data">The player's byte.</param>
    /// <param name="line">The scan line.</param>
    internal void LoadPlayer(int player, byte data, int line)
    {
        if ((GraphicsControl & 2) == 0) { return; }
        if ((line & 1) == 0 && (VerticalDelay & (0x10 << player)) != 0) { return; }
        CatchUp();
        _playerGraphics[player] = data;
    }

    /// <summary>
    ///  Starts a scan line: the playfield codes clear and the line's mode is taken.
    /// </summary>
    /// <param name="line">The scan line.</param>
    internal void StartLine(int line)
    {
        _line = line;
        Array.Clear(_playfield);
        _hires = false;
        _blankingOpen = false;
    }

    /// <summary>
    ///  Ends a scan line: latches the triggers and carries delayed writes into the next line.
    /// </summary>
    /// <param name="line">The scan line.</param>
    internal void EndLine(int line)
    {
        _ = line;
        CatchUp();
        _drawn = _beam = 0;

        // Horizontal blank has begun, so ANTIC sets the high-resolution flip-flop again.
        if (_mode == 0) { _hiresReset = false; }

        // With latching off (GRACTL bit 2 clear) the latches are held reset.
        if ((GraphicsControl & 4) != 0) { _triggerLatch &= (byte)~LowTriggers; }

        // A delayed write still pending is due past the line's last clock: its delay runs on into the next line, so a
        // size written in cycle 113 takes effect at that line's clock 1, and a position at 3 (section 6.10 times the delays
        // in colour clocks from the write, and the position counter runs on through horizontal blank).
        for (int index = 0; index < _pendingCount; index++)
        {
            _pending[index].Clock -= AtariTiming.ColorClocksPerLine;
        }
    }

    /// <summary>
    ///  Moves the beam past the two colour clocks of a completed machine cycle.
    /// </summary>
    /// <param name="cycle">The cycle within the line.</param>
    internal void AdvanceBeam(int cycle) => _beam = (cycle + 1) * 2;

    // ANTIC only changes playfield codes at or ahead of the beam, and sets both halves of a special-mode pair
    // before it advances. Draw past clocks before anything changes the inputs to their shifters and colours.
    private void CatchUp()
    {
        int end = _beam;
        int clock = _drawn;
        while (clock < end)
        {
            if (_pendingCount != 0 || _shifting != 0 || _objectsAt[clock] != 0)
            {
                Clock(_line, clock++);
                continue;
            }

            int next = _objectsAt.AsSpan(clock, end - clock).IndexOfAnyExcept((byte)0);
            int until = next < 0 ? end : clock + next;
            if (_line is >= AtariTiming.FirstDisplayLine and < AtariTiming.VerticalBlankLine)
            {
                int first = Math.Max(clock, AtariTiming.FirstVisibleClock);
                int last = Math.Min(until, AtariTiming.EndVisibleClock);
                if (last > first)
                {
                    if (_mode == 0 && !(_hiresReset && _hires) && last - first >= 8)
                    {
                        DrawPlayfield(first, last);
                    }
                    else
                    {
                        for (int x = first; x < last; x++) { Clock(_line, x); }
                    }
                }
            }

            clock = until;
        }

        _drawn = clock;
    }

    private void DrawPlayfield(int first, int last)
    {
        int offset = ((_line - AtariTiming.FirstDisplayLine) * FrameWidth * 4)
            + ((first - AtariTiming.FirstVisibleClock) * 8);

        Span<ulong> pixels = MemoryMarshal.Cast<byte, ulong>(_frame.AsSpan(offset, (last - first) * 8));
        ReadOnlySpan<byte> codes = _playfield.AsSpan(first, pixels.Length);
        uint background = _palette[_colors[8]];
        if (_hires)
        {
            uint dark = _palette[_colors[6]];
            uint lit = _palette[(_colors[6] & 0xF0) | (_colors[5] & 0x0E)];
            ReadOnlySpan<ulong> pairs = stackalloc ulong[4]
            {
                Pair(dark, dark),
                Pair(dark, lit),
                Pair(lit, dark),
                Pair(lit, lit)
            };

            ulong blank = Pair(background, background);
            for (int index = 0; index < pixels.Length; index++)
            {
                byte code = codes[index];
                pixels[index] = (code & HiresFlag) != 0 ? pairs[code & 3] : blank;
            }
        }
        else
        {
            ReadOnlySpan<ulong> pairs = stackalloc ulong[5]
            {
                Pair(background, background),
                Pair(_palette[_colors[4]], _palette[_colors[4]]),
                Pair(_palette[_colors[5]], _palette[_colors[5]]),
                Pair(_palette[_colors[6]], _palette[_colors[6]]),
                Pair(_palette[_colors[7]], _palette[_colors[7]])
            };

            for (int index = 0; index < pixels.Length; index++)
            {
                byte code = codes[index];
                if (code <= 4) { pixels[index] = pairs[code]; }
                else { Clock(_line, first + index); }
            }
        }

        static ulong Pair(uint left, uint right) => BitConverter.IsLittleEndian
            ? left | ((ulong)right << 32)
            : ((ulong)left << 32) | right;
    }

    private void Defer(int clock, int register, byte value)
    {
        if (_pendingCount == PendingSize) { ApplyPending(int.MaxValue); }
        _pending[_pendingCount++] = (clock, (byte)register, value);
    }

    private void ApplyPending(int clock)
    {
        int kept = 0;
        for (int index = 0; index < _pendingCount; index++)
        {
            (int at, byte register, byte value) = _pending[index];
            if (at <= clock)
            {
                Apply(register, value, at);
            }
            else
            {
                _pending[kept++] = _pending[index];
            }
        }

        _pendingCount = kept;
    }

    private void Apply(int register, byte value, int clock)
    {
        switch (register)
        {
            case ModeRegister:
                _mode = value;
                // The flip-flop (6.8) sets all through horizontal blank, not only at its start, as Acid800's pseudo mode E
                // test (Avery Lee, MIT licence) has it.
                if (value != 0) { _hiresReset = true; }
                else if (clock < AtariTiming.FirstVisibleClock) { _hiresReset = false; }
                break;
            case <= 0x03: Position(ref _playerPosition[register], value); break;
            case <= 0x07: Position(ref _missilePosition[register - 4], value); break;
            case <= 0x0B: _playerSize[register - 8] = (byte)(value & 3); break;
            case 0x0C: _missileSize = value; break;
            case <= 0x10: _playerGraphics[register - 0x0D] = value; break;
            case 0x11: _missileGraphics = value; break;
            case <= 0x1A: _colors[register - 0x12] = (byte)(value & 0xFE); break;
            case 0x1B: Priority = value; break;
            case 0x1C: VerticalDelay = value; break;
            case 0x1D:
                GraphicsControl = (byte)(value & 7);
                if ((value & 4) == 0) { _triggerLatch = 0x0F; }
                break;
            case 0x1E:
                Array.Clear(_missileToPlayfield);
                Array.Clear(_playerToPlayfield);
                Array.Clear(_missileToPlayer);
                Array.Clear(_playerToPlayer);
                break;
            case 0x1F: _consoleOutput = (byte)(value & 0x0F); break;
        }
    }

    // Moves an object to a new horizontal position.
    private void Position(ref byte position, byte value)
    {
        _objectsAt[position]--;
        _objectsAt[value]++;
        position = value;
    }

    private void Clock(int line, int clock)
    {
        if (_pendingCount != 0) { ApplyPending(clock); }

        // The players' and missiles' shifters run all the time, across blanking; with none holding bits and none
        // starting at this clock, they shift out nothing.
        int objects = 0;
        if (_shifting != 0 || _objectsAt[clock] != 0) { objects = Shift(clock); }

        bool visibleLine = line >= AtariTiming.FirstDisplayLine && line < AtariTiming.VerticalBlankLine;
        bool visibleClock = clock >= AtariTiming.FirstVisibleClock && clock < AtariTiming.EndVisibleClock;
        if (!visibleLine || !visibleClock)
        {
            // Nothing shows, but where ANTIC leaves the blanking open the objects still collide: with each other, and
            // with PF2, as its blanking code turns into lit high-resolution pixels.
            if (BlankingOpen && objects != 0) { ResolveClock(clock, objects, HiresFlag | 3, mode: 0, hires: true); }
            return;
        }

        byte code = _playfield[clock];
        int mode = _mode;
        bool hires = Hires && !_hiresReset;

        // Pseudo mode E: ANTIC still sends high-resolution pairs, which show as PF0-PF3 (6.8).
        if (_hiresReset && mode == 0 && (code & HiresFlag) != 0) { code = (byte)((code & 3) + 1); }
        bool hiresPlayfield = hires && (code & HiresFlag) != 0;
        byte color;
        if (objects == 0 && mode == 0 && (hires || code <= 4))
        {
            // With no visible objects, the ordinary modes select only one playfield or the background.
            int field = hires ? (hiresPlayfield ? 3 : 0) : code;
            color = _colors[field == 0 ? 8 : field + 3];
        }
        else
        {
            color = ResolveClock(clock, objects, code, mode, hires);
        }

        uint left = _palette[color];
        uint right = left;
        if (hiresPlayfield)
        {
            byte luminance = (byte)(_colors[5] & 0x0E);
            if ((code & 2) != 0) { left = _palette[(color & 0xF0) | luminance]; }
            if ((code & 1) != 0) { right = _palette[(color & 0xF0) | luminance]; }
        }

        int offset = ((((line - AtariTiming.FirstDisplayLine) * FrameWidth) + ((clock - AtariTiming.FirstVisibleClock) * 2)) * 4);
        Unsafe.WriteUnaligned(ref _frame[offset], left);
        Unsafe.WriteUnaligned(ref _frame[offset + 4], right);
    }

    private byte ResolveClock(int clock, int objects, byte code, int mode, bool hires)
    {
        int players = objects & 0x0F;
        int missiles = objects >> 4;

        // The playfield signals PF0-PF3 as bits 0-3, and what collides with them.
        int playfield;
        int collides;
        int special = -1;
        if (mode != 0)
        {
            // GTIA modes pair colour clocks into 4-bit pixels from the 2-bit ANTIC data; mode 10 shows a clock late.
            int pair = mode == 2 ? (clock - 1) & ~1 : clock & ~1;
            int pixel = (AnBits(_playfield[pair]) << 2) | AnBits(_playfield[pair + 1]);
            if (mode == 2)
            {
                // Nine colours: 0-3 the players' registers, 4-7 and 12-15 the playfields, 8-11 the background.
                playfield = pixel switch
                {
                    >= 4 and <= 7 or >= 12 => 1 << (pixel & 3),
                    _ => 0
                };

                collides = playfield;
                if (pixel <= 3) { special = pixel; }
            }
            else
            {
                playfield = 0;
                collides = 0;
                special = 0x100 | pixel;
            }
        }
        else if (hires)
        {
            playfield = (code & HiresFlag) != 0 ? 4 : 0;
            collides = (code & HiresFlag) != 0 && (code & 3) != 0 ? 4 : 0;
        }
        else
        {
            playfield = code == 0 ? 0 : 1 << (code - 1);
            collides = playfield;
        }

        // Collisions, which see the players and missiles whatever their colours or priorities.
        if (objects != 0)
        {
            for (int missile = 0; missile < 4; missile++)
            {
                if ((missiles & (1 << missile)) == 0) { continue; }
                _missileToPlayfield[missile] |= (byte)collides;
                _missileToPlayer[missile] |= (byte)players;
            }

            for (int player = 0; player < 4; player++)
            {
                if ((players & (1 << player)) == 0) { continue; }
                _playerToPlayfield[player] |= (byte)collides;
                _playerToPlayer[player] |= (byte)(players & ~(1 << player));
            }
        }

        return Resolve(players, missiles, playfield, special);
    }

    // Shifts the players and missiles one colour clock, and returns the objects whose bits show: players in bits 0-3,
    // missiles in 4-7. A shifter that holds no bits shows none and shifts nothing; its size count does not matter
    // until the object starts again, which resets it.
    private int Shift(int clock)
    {
        int shown = 0;
        int shifting = 0;
        for (int player = 0; player < 4; player++)
        {
            if (_playerPosition[player] == clock)
            {
                // The reload sends the state to 0, which shifts the old image if it wasn't there already (6.5).
                if (_playerState[player] != 0) { _playerShift[player] <<= 1; }
                _playerShift[player] |= _playerGraphics[player];
                _playerState[player] = 0;
            }

            int bits = _playerShift[player];
            if (bits == 0) { continue; }
            if ((bits & 0x80) != 0) { shown |= 1 << player; }
            int state = (_playerState[player] + 1) & _playerSize[player];
            _playerState[player] = (byte)state;
            if (state == 0) { bits = (byte)(bits << 1); _playerShift[player] = (byte)bits; }
            if (bits != 0) { shifting |= 1 << player; }
        }

        for (int missile = 0; missile < 4; missile++)
        {
            int shift = missile * 2;
            if (_missilePosition[missile] == clock)
            {
                if (_missileState[missile] != 0) { _missileShift[missile] <<= 1; }
                _missileShift[missile] |= (byte)(((_missileGraphics >> shift) & 3) << 6);
                _missileState[missile] = 0;
            }

            int bits = _missileShift[missile];
            if (bits == 0) { continue; }
            if ((bits & 0x80) != 0) { shown |= 0x10 << missile; }
            int state = (_missileState[missile] + 1) & ((_missileSize >> shift) & 3);
            _missileState[missile] = (byte)state;
            if (state == 0) { bits = (byte)(bits << 1); _missileShift[missile] = (byte)bits; }
            if (bits != 0) { shifting |= 0x10 << missile; }
        }

        _shifting = shifting;
        return shown;
    }

    // The two bits ANTIC sends on AN0-AN1 for a playfield code: a high-resolution pair as it is, and in the
    // low-resolution modes BAK and PF0 both as 00, PF1 01, PF2 10, PF3 11.
    private static int AnBits(byte code) => (code & HiresFlag) != 0
        ? code & 3
        : code switch
        {
            2 => 1,
            3 => 2,
            4 => 3,
            _ => 0
        };

    // The manual's priority gates (6.7): the selected objects' colours OR together.
    private byte Resolve(int players, int missiles, int playfield, int special)
    {
        byte prior = Priority;
        bool fifth = (prior & 0x10) != 0;
        bool multi = (prior & 0x20) != 0;
        int objects = fifth ? players : players | missiles;
        if (special is >= 0 and < 0x100) { objects |= 1 << special; }

        bool p0 = (objects & 1) != 0, p1 = (objects & 2) != 0, p2 = (objects & 4) != 0, p3 = (objects & 8) != 0;
        bool pf0 = (playfield & 1) != 0, pf1 = (playfield & 2) != 0, pf2 = (playfield & 4) != 0;
        bool pf3 = (playfield & 8) != 0 || (fifth && missiles != 0);
        bool pri0 = (prior & 1) != 0, pri1 = (prior & 2) != 0, pri2 = (prior & 4) != 0, pri3 = (prior & 8) != 0;
        bool pri01 = pri0 | pri1, pri12 = pri1 | pri2, pri23 = pri2 | pri3, pri03 = pri0 | pri3;
        bool pf01 = pf0 | pf1, pf23 = pf2 | pf3, p01 = p0 | p1, p23 = p2 | p3;

        bool sp0 = p0 && !(pf01 && pri23) && !(pri2 && pf23);
        bool sp1 = p1 && !(pf01 && pri23) && !(pri2 && pf23) && (!p0 || multi);
        bool sp2 = p2 && !p01 && !(pf23 && pri12) && !(pf01 && !pri0);
        bool sp3 = p3 && !p01 && !(pf23 && pri12) && !(pf01 && !pri0) && (!p2 || multi);
        bool sf3 = pf3 && !(p23 && pri03) && !(p01 && !pri2);
        bool sf0 = pf0 && !(p23 && pri0) && !(p01 && pri01) && !sf3;
        bool sf1 = pf1 && !(p23 && pri0) && !(p01 && pri01) && !sf3;
        bool sf2 = pf2 && !(p23 && pri03) && !(p01 && !pri2) && !sf3;
        bool sb = !p01 && !p23 && !pf01 && !pf23;

        int color = 0;
        if (sp0) { color |= _colors[0]; }
        if (sp1) { color |= _colors[1]; }
        if (sp2) { color |= _colors[2]; }
        if (sp3) { color |= _colors[3]; }
        if (sf0) { color |= _colors[4]; }
        if (sf1) { color |= _colors[5]; }
        if (sf2) { color |= _colors[6]; }
        if (sf3) { color |= _colors[7]; }
        if (sb)
        {
            if (special >= 0x100)
            {
                // GTIA modes 9 and 11 are the background, with the pixel's luminance or hue.
                int pixel = special & 0x0F;
                color |= _mode == 1
                    ? _colors[8] | pixel
                    : pixel == 0 ? _colors[8] & 0xF0 : _colors[8] | (pixel << 4);
            }
            else
            {
                color |= _colors[8];
            }
        }

        return (byte)color;
    }
}
