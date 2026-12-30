// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  ANTIC (CO12296): the display list processor. It counts the beam, runs the display list, takes the bus from the
///  CPU for its DMA, hands the playfield and the player/missile data to GTIA, raises the display list and vertical
///  blank interrupts, and holds the CPU for <c>WSYNC</c>.
/// </summary>
/// <remarks>
///  <para>
///   Timing follows the Altirra Hardware Reference Manual, chapter 4. On each scan line of 114 cycles: missile DMA
///   on cycle 0, the display list instruction on cycle 1, players on cycles 2-5 and an LMS or jump address on cycles
///   6-7. NMIST changes on cycle 7 and the NMI is pulled on cycle 8. Nine refresh cycles fall due from cycle 25, every
///   four cycles, each put off to the next free cycle when playfield DMA has the bus, but only one at a time.
///   Playfield DMA follows the fetch width (64, 80 or 96 cycles, one step wider with horizontal scrolling): bitmap
///   fetches from cycle 28, 20 or 12, character names from 26, 18 or 10 and their data three cycles after each name,
///   each start one cycle later for each two colour clocks of <c>HSCROL</c>. A bitmap byte fetched on cycle <c>c</c>
///   shows from colour clock <c>2c + 8</c>, and character data from <c>2c + 6</c>, one clock later again for an odd
///   <c>HSCROL</c>.
///  </para>
///  <para>
///   The fetches come from the DMA clock (4.12), a ring of two, four or eight cycles in an eight-bit shift register.
///   The playfield's start puts a bit into it, which asks for a character's name at once, a bitmap byte two cycles
///   later and a character's data three later, each time round; the playfield's stop takes out the bit then at the
///   head. A write that moves the stop to a cycle with no bit there leaves the clock running into the next scan line,
///   and so does a slower mode line after one whose last bits have yet to shift out. Such abnormal DMA skips playfield
///   bytes and overlaps the other fetches: the bus then carries the AND of the addresses, and each takes the byte.
///  </para>
///  <para>
///   Fetches on cycle 0 and from cycle 106 on, and those while <c>DMACTL</c> has the playfield off, don't take the
///   bus: ANTIC loads whatever is on it, mostly the CPU's byte. The manual gives both 111 and 113 as the last such
///   cycle and has cycle 0 both ways; its charts show such a fetch on 113 and on the next line's cycle 0. It also
///   has the line buffer both loaded and left alone while the playfield is off (4.11); here it's loaded.
///  </para>
///  <para>
///   One effect of abnormal DMA is left out: in mode 8, with fetches on both even and odd cycles, ANTIC shifts pixels
///   out at twice the speed.
///  </para>
///  <para>
///   The playfield is handed to GTIA as a code per colour clock in <see cref="Gtia.Playfield"/>: <c>0</c> for the
///   background, <c>1</c>-<c>4</c> for PF0-PF3 in the low-resolution modes, or <see cref="Gtia.HiresFlag"/> with
///   the two half-clock pixels in bits 1 and 0 in modes 2, 3 and F.
///  </para>
/// </remarks>
public sealed class Antic
{
    // Scan lines per mode line, by mode (0 and 1 are worked out from the instruction).
    private static readonly byte[] s_heights = [1, 1, 8, 10, 8, 16, 8, 16, 8, 4, 4, 2, 1, 2, 1, 1];

    private readonly AtariBus _bus;
    private readonly Gtia _gtia;
    private readonly int _linesPerFrame;

    // What the DMA clock asks for on a cycle: a character's name, its data, or a bitmap byte.
    private const int NameFetch = 1;
    private const int DataFetch = 2;
    private const int BitmapFetch = 4;

    // GTIA takes the cycle's byte for the missiles or for a player.
    private const int ObjectFetch = 8;

    // GTIA takes the first cycle of horizontal blank that ANTIC halts the CPU for as the missiles' DMA, and the second
    // to fifth after it as the players', whatever they are for (Altirra 6.5; its cycles 3-7 for the players after a
    // display list's fetch on 1 are five for four, taken here as 3-6). The cycle, or -1: at most 16, the last in
    // horizontal blank, so player 3's at most 21.
    private const int LastObjectCycle = 21;
    private int _objectCycle = -1;

    // The line buffer's counter has 63 states, of which the first 48 have memory behind them.
    private const int LineBufferSize = 48;
    private const int LineBufferStates = 63;

    // Character names, or bitmap bytes, from the first line of the mode line.
    private readonly byte[] _lineBuffer = new byte[LineBufferSize];

    // The character names of the DMA clock's last four cycles, and this cycle's place: a character's data is fetched
    // three cycles after its name, maybe on the next scan line.
    private readonly byte[] _names = new byte[4];
    private int _nameSlot;

    // Whether this cycle's names and bitmap bytes come from memory, as on a mode line's first scan line.
    private bool _loadsLineBuffer;

    private ushort _displayList;
    private byte _addressLow;
    private ushort _memoryScan;
    private byte _instruction;
    private int _mode;
    private int _row;
    private int _heightRow;
    private bool _endsVerticalScroll;
    private bool _interruptRow;
    private bool _lastRow;
    private bool _previousVerticalScroll;
    private bool _firstLine;
    private bool _modeLineDone = true;
    private bool _waitForVerticalBlank;
    private bool _hires;
    private int _dmaStartLine;

    // The DMA clock, its head in bit 0, and its length for the mode of the cycle before.
    private int _dmaClock;
    private int _dmaRing = 2;

    // The playfield's start and stop, on their way to the DMA clock. The stop reaches it two cycles after its position, and
    // so does the start, whose compare is a cycle later and joins the pipe a step on.
    private int _startPipe;
    private int _stopPipe;

    // The cycle after the playfield's start position, whose compare sees a write on that cycle (4.11), the cycles that
    // compare as its stop and the wide playfield's stop, or -1, and the colour clocks of the playfield's edges.
    private int _startCycle = -1;
    private int _stopCycle = -1;
    private int _wideStopCycle = -1;
    private int _leftEdge = -1;
    private int _rightEdge = -1;

    // Whether this line's playfield has started, so that the line buffer's counter runs.
    private bool _playfieldStarted;
    private int _lineBufferIndex;

    // What this cycle's playfield fetches put on the address bus, and what waits for the cycle's byte.
    private int _fetchAddress = 0xFFFF;
    private int _virtualFetch;
    private byte _busData = 0xFF;

    // A bitmap byte read from the line buffer on the cycle after its fetch: the fetch's cycle, or -1.
    private int _bitmapCycle = -1;
    private int _bitmapIndex;

    // Whether the beam is within the playfield's width.
    private bool _inPlayfield;

    // DMACTL as of a cycle ago: a write takes two cycles to reach the DMA.
    private byte _dmaControlBefore;

    private bool _refreshPending;
    private long _wsyncFrom = -1;
    private bool _nmiRequested;
    private bool _nmiLate;
    private bool _nmiForced;
    private byte _nmiCandidates;
    private byte _nmiEnableAtSeven;
    private bool _nmiEdge;
    private bool _resetHeld;

    /// <summary>
    ///  Constructs ANTIC at power-on.
    /// </summary>
    /// <param name="bus">The bus it reads for DMA.</param>
    /// <param name="gtia">The GTIA it drives.</param>
    /// <param name="standard">The television standard, which sets the frame length.</param>
    internal Antic(AtariBus bus, Gtia gtia, AtariVideoStandard standard)
    {
        _bus = bus;
        _gtia = gtia;
        _linesPerFrame = AtariTiming.LinesPerFrame(standard);
    }

    /// <summary>
    ///  Gets the scan line, 0 to 261 (NTSC) or 311 (PAL).
    /// </summary>
    public int Line { get; private set; }

    /// <summary>
    ///  Gets the cycle within the scan line, 0-113.
    /// </summary>
    public int Cycle { get; private set; }

    /// <summary>
    ///  Gets <c>DMACTL</c>: bits 0-1 the playfield width (off, narrow, normal, wide), bit 2 missile DMA, bit 3 player
    ///  DMA, bit 4 one-line player resolution, bit 5 display list DMA.
    /// </summary>
    public byte DmaControl { get; private set; }

    /// <summary>
    ///  Gets <c>CHACTL</c>: bit 0 blanks, and bit 1 inverts, mode 2 and 3 characters with bit 7 set; bit 2 turns every
    ///  character upside down.
    /// </summary>
    public byte CharacterControl { get; private set; }

    /// <summary>
    ///  Gets the display list pointer, <c>DLISTL</c> and <c>DLISTH</c>.
    /// </summary>
    public ushort DisplayList => _displayList;

    /// <summary>
    ///  Gets where this frame's display list started: the pointer as the first display line began.
    /// </summary>
    public ushort FrameDisplayList { get; private set; }

    /// <summary>
    ///  Gets the address of the last display list instruction fetched.
    /// </summary>
    public ushort InstructionAddress { get; private set; }

    /// <summary>
    ///  Gets the memory scan counter.
    /// </summary>
    public ushort MemoryScan => _memoryScan;

    /// <summary>
    ///  Gets the instruction register: the display list instruction now running.
    /// </summary>
    public byte Instruction => _instruction;

    /// <summary>
    ///  Gets <c>HSCROL</c>, the fine horizontal scroll in colour clocks.
    /// </summary>
    public byte HorizontalScroll { get; private set; }

    /// <summary>
    ///  Gets <c>VSCROL</c>, the fine vertical scroll in scan lines.
    /// </summary>
    public byte VerticalScroll { get; private set; }

    /// <summary>
    ///  Gets <c>PMBASE</c>, the page of player/missile data.
    /// </summary>
    public byte PlayerMissileBase { get; private set; }

    /// <summary>
    ///  Gets <c>CHBASE</c>, the page of the character set.
    /// </summary>
    public byte CharacterBase { get; private set; }

    /// <summary>
    ///  Gets <c>NMIEN</c>: bit 6 enables the vertical blank interrupt, bit 7 the display list interrupt.
    /// </summary>
    public byte NmiEnable { get; private set; }

    /// <summary>
    ///  Gets <c>NMIST</c>'s status bits: 7 a display list interrupt, 6 vertical blank, 5 SYSTEM RESET.
    /// </summary>
    public byte NmiStatus { get; private set; }

    /// <summary>
    ///  Gets or sets whether SYSTEM RESET is held. On the 400 and 800 it raises ANTIC's reset NMI at the start of
    ///  vertical blank.
    /// </summary>
    public bool ResetKey
    {
        get => _resetHeld;
        set => _resetHeld = value;
    }

    /// <summary>
    ///  Gets <c>VCOUNT</c>: bits 1-8 of the scan line, changing on cycle 111 of the line before.
    /// </summary>
    public byte VerticalCount
    {
        get
        {
            int line = Line;
            if (Cycle >= 111)
            {
                // The counter wraps one cycle late, so the last line's cycle 111 shows line 262 (or 312).
                line = line + 1 == _linesPerFrame && Cycle > 111 ? 0 : line + 1;
            }

            return (byte)(line >> 1);
        }
    }

    /// <summary>
    ///  Gets <c>PENH</c>: the colour clock, 0-227, at which a controller port's trigger line was last pulled low.
    /// </summary>
    public byte PenHorizontal { get; private set; }

    /// <summary>
    ///  Gets <c>PENV</c>: <c>VCOUNT</c> when a controller port's trigger line was last pulled low; <c>$FF</c> before
    ///  one has been.
    /// </summary>
    public byte PenVertical { get; private set; } = 0xFF;

    /// <summary>
    ///  Latches the beam's place in the light pen registers, as a trigger line pulled low does: a light pen's, when it
    ///  sees the beam, or a joystick's button (Hardware Manual, II.32 and III.23).
    /// </summary>
    /// <param name="clock">The colour clock on the current scan line, 0-227.</param>
    internal void LatchPen(int clock)
    {
        PenHorizontal = (byte)clock;
        PenVertical = VerticalCount;
    }

    /// <summary>
    ///  Gets whether the next CPU cycle is held by <c>WSYNC</c> (the RDY line).
    /// </summary>
    public bool HoldsCpu => _wsyncFrom >= 0 && _bus.Cycles >= _wsyncFrom;

    /// <summary>
    ///  Takes a pending NMI edge, which the CPU latches.
    /// </summary>
    /// <returns>Whether ANTIC pulled NMI since the last call.</returns>
    internal bool TakeNmi()
    {
        bool edge = _nmiEdge;
        _nmiEdge = false;
        return edge;
    }

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">The register, the address's low four bits.</param>
    /// <returns>The value; registers that can't be read return <c>$FF</c>.</returns>
    public byte Read(int register) => (register & 0x0F) switch
    {
        0x0B => VerticalCount,
        0x0C => PenHorizontal,
        0x0D => PenVertical,
        0x0F => (byte)(NmiStatus | 0x1F),
        _ => 0xFF
    };

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register, the address's low four bits.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        switch (register & 0x0F)
        {
            case 0x00:
                DmaControl = (byte)(value & 0x3F);
                PlacePlayfield();
                break;
            case 0x01: CharacterControl = (byte)(value & 0x07); break;
            case 0x02: _displayList = (ushort)((_displayList & 0xFF00) | value); break;
            case 0x03: _displayList = (ushort)((_displayList & 0x00FF) | (value << 8)); break;
            case 0x04:
                HorizontalScroll = (byte)(value & 0x0F);
                PlacePlayfield();
                break;
            case 0x05: VerticalScroll = (byte)(value & 0x0F); break;
            case 0x07: PlayerMissileBase = value; break;
            case 0x09: CharacterBase = value; break;
            case 0x0A:
                // The CPU runs one more cycle, then waits for cycle 105. A read-modify-write instruction writes twice,
                // and its first write starts the wait, unless the second is too late for this line's (Altirra 4.9).
                if (_wsyncFrom < 0 || Cycle == 104) { _wsyncFrom = _bus.Cycles + 2; }
                break;
            case 0x0E: NmiEnable = (byte)(value & 0xC0); break;
            case 0x0F:
                // A bit that sets on this cycle stays set. The manual doesn't say; Acid800's NMIST/NMIRES test (Avery Lee,
                // MIT licence) has it.
                NmiStatus = Cycle == 7 ? (byte)(_nmiCandidates | (_nmiForced ? 0x20 : 0)) : (byte)0;
                break;
        }
    }

    /// <summary>
    ///  Starts a machine cycle: ANTIC either takes the bus for DMA or leaves it to the CPU.
    /// </summary>
    /// <returns>Whether ANTIC used the bus, so the CPU is halted.</returns>
    internal bool BeginCycle()
    {
        int cycle = Cycle;
        if (cycle == 0) { StartLine(); }

        // Release WSYNC on cycle 105.
        if (_wsyncFrom >= 0 && cycle == 105 && _bus.Cycles >= _wsyncFrom) { _wsyncFrom = -1; }

        byte dmaControl = _dmaControlBefore;
        _dmaControlBefore = DmaControl;
        bool display = Line >= AtariTiming.FirstDisplayLine && Line < AtariTiming.VerticalBlankLine;
        int fetches = 0;
        if (display && ((_dmaClock | _startPipe | _stopPipe) != 0 || cycle == _startCycle || _bitmapCycle >= 0))
        {
            fetches = RunDmaClock(cycle);
        }

        bool busy = false;
        switch (cycle)
        {
            case 0:
                if (display && (dmaControl & 0x0C) != 0)
                {
                    Fetch(PlayerMissileAddress(0x180, 0x300));
                    busy = true;
                }

                break;
            case 1:
                busy = FetchInstruction(display, dmaControl);
                break;
            case 2:
            case 3:
            case 4:
            case 5:
                if (display && (dmaControl & 0x08) != 0)
                {
                    int player = cycle - 2;
                    Fetch(PlayerMissileAddress(0x200 + (player * 0x80), 0x400 + (player * 0x100)));
                    busy = true;
                }

                break;
            case 6:
            case 7:
                // VSCROL must be written by cycle 5 to move a display list interrupt (Altirra 4.7).
                if (cycle == 6) { _interruptRow = OnLastRow; }
                busy = FetchAddress(cycle, dmaControl);
                if (cycle == 7) { RaiseNmis(); }
                break;
            case 8:
                // ANTIC's NMI pulse lasts two cycles, and NMIEN gates it (ijor's schematics, reverse engineered from the
                // chip: AtariAge, "ANTIC decap and reverse engineering", January 2011). Either cycle interrupts. This runs
                // before cycle 8's write, so NmiEnable has cycle 7's and _nmiEnableAtSeven cycle 6's. Enabled on cycle 7,
                // the interrupt comes a cycle late (Altirra 4.8). It must be disabled by cycle 6: Avery Lee's tests found that
                // (same thread), and Acid800's NMIST/NMIRES test checks it, both counting it as cycle 5. The Altirra
                // manual says cycle 8.
                bool onTime = _nmiForced || (_nmiCandidates & _nmiEnableAtSeven) != 0;
                _nmiRequested = onTime || (_nmiCandidates & NmiEnable) != 0;
                _nmiLate = !onTime;
                _nmiCandidates = 0;
                _nmiForced = false;
                if (display) { _gtia.Hires = _hires; }
                break;
            case 9:
                TakeNmiEdge(late: false);
                break;
            case 10:
                TakeNmiEdge(late: true);
                break;
            case 109:
                // ... and by cycle 108 to end a mode line.
                _lastRow = OnLastRow;
                break;
        }

        if (fetches != 0) { busy = FetchPlayfield(cycle, fetches, busy, (dmaControl & 3) != 0); }

        // Refresh: due on cycles 25, 29, ... 57; a blocked one waits for a free cycle, and only one can wait.
        bool due = cycle >= 25 && cycle <= 57 && ((cycle - 25) & 3) == 0;
        if (busy)
        {
            if (due) { _refreshPending = true; }
        }
        else if (due || _refreshPending)
        {
            _refreshPending = false;
            busy = true;

            // Nothing drives the bus in a refresh cycle.
            _busData = 0xFF;
        }

        if (cycle <= LastObjectCycle) { FollowObjectDma(cycle, busy); }
        return busy;
    }

    // Marks the cycles whose byte GTIA takes for the missiles and the players.
    private void FollowObjectDma(int cycle, bool busy)
    {
        if (_objectCycle < 0)
        {
            if (!busy || cycle * 2 >= AtariTiming.FirstVisibleClock) { return; }
            _objectCycle = cycle;
        }

        bool taken = (cycle - _objectCycle) is 0 or (>= 2 and <= 5);
        if (taken && (_gtia.GraphicsControl & 3) != 0) { _virtualFetch |= ObjectFetch; }
    }

    /// <summary>
    ///  Gets whether ANTIC or GTIA loads this cycle's byte from the bus once the cycle has run.
    /// </summary>
    internal bool FetchesVirtually => _virtualFetch != 0;

    /// <summary>
    ///  Gets the byte ANTIC's own DMA last put on the bus.
    /// </summary>
    internal byte BusData => _busData;

    /// <summary>
    ///  Gives ANTIC the cycle's byte for the playfield fetches that didn't take the bus, and GTIA the byte for its
    ///  players and missiles.
    /// </summary>
    /// <param name="data">The byte on the bus.</param>
    internal void EndVirtualFetch(byte data)
    {
        int fetches = _virtualFetch;
        _virtualFetch = 0;
        if ((fetches & ObjectFetch) != 0)
        {
            int player = Cycle - _objectCycle - 2;
            if (player < 0) { _gtia.LoadMissiles(data, Line); }
            else { _gtia.LoadPlayer(player, data, Line); }

            fetches &= ~ObjectFetch;
        }

        if (fetches != 0) { TakePlayfield(Cycle, fetches, data); }
    }

    /// <summary>
    ///  Ends a machine cycle: its playfield is ready for GTIA and the beam moves on.
    /// </summary>
    internal void EndCycle()
    {
        bool display = Line >= AtariTiming.FirstDisplayLine && Line < AtariTiming.VerticalBlankLine;
        if (display ? _mode >= 2 : _hires) { WindowPlayfield(display); }

        _gtia.AdvanceBeam(Cycle);
        if (++Cycle == AtariTiming.CyclesPerLine)
        {
            Cycle = 0;
            EndLine();
        }
    }

    /// <summary>
    ///  Resets ANTIC at power-on: <c>NMIEN</c> and <c>DMACTL</c> clear, and with them an NMI on its way to the 6502.
    ///  <c>NMIST</c> stays (Altirra 4.1, "Reset behavior"). On the 400 and 800 the reset button doesn't reach ANTIC.
    /// </summary>
    internal void PowerOn()
    {
        NmiEnable = 0;
        _nmiEnableAtSeven = 0;
        _nmiCandidates = 0;
        _nmiRequested = false;
        _nmiEdge = false;
        DmaControl = 0;
        _dmaControlBefore = 0;
        PlacePlayfield();
        StopDmaClock();

        // WSYNC isn't reset (Altirra 4.1, "Reset behavior"): a CPU held by it is still released on cycle 105.
    }

    private ushort PlayerMissileAddress(int twoLineOffset, int oneLineOffset)
    {
        int line = Line;
        return (DmaControl & 0x10) != 0
            ? (ushort)(((PlayerMissileBase & 0xF8) << 8) + oneLineOffset + line)
            : (ushort)(((PlayerMissileBase & 0xFC) << 8) + twoLineOffset + (line >> 1));
    }

    private void StartLine()
    {
        int line = Line;
        if (line == AtariTiming.FirstDisplayLine)
        {
            _waitForVerticalBlank = false;
            _modeLineDone = true;
            FrameDisplayList = _displayList;
        }

        _gtia.StartLine(line);
        _objectCycle = -1;
        _playfieldStarted = false;
        _lineBufferIndex = 0;
        _bitmapCycle = -1;
        _inPlayfield = false;
    }

    // Reads a byte for the display list or the players and missiles. A playfield fetch on the same cycle, which only
    // abnormal DMA has, shares the bus: it carries the AND of the addresses.
    private byte Fetch(ushort address)
    {
        _busData = _bus.DmaRead((ushort)(address & _fetchAddress));
        return _busData;
    }

    /// <summary>
    ///  Gets how many scan lines an instruction's mode line has, before vertical scrolling.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <returns>The scan lines, 1-16.</returns>
    public static int Height(byte instruction) => (instruction & 0x0F) switch
    {
        0 => ((instruction >> 4) & 7) + 1,
        int mode => s_heights[mode]
    };

    // Cycle 1: a new mode line fetches its instruction.
    private bool FetchInstruction(bool display, byte dmaControl)
    {
        if (!display || !_modeLineDone) { return false; }

        _firstLine = true;
        bool fetched = false;
        if (!_waitForVerticalBlank && (dmaControl & 0x20) != 0)
        {
            InstructionAddress = _displayList;
            _instruction = Fetch(_displayList);
            _displayList = NextDisplayListAddress(_displayList);
            fetched = true;
        }

        _mode = _instruction & 0x0F;
        PlacePlayfield();
        _dmaStartLine = Line;
        _hires = _mode is 2 or 3 or 0x0F;

        bool verticalScroll = _mode >= 2 && (_instruction & 0x20) != 0;
        _row = verticalScroll && !_previousVerticalScroll ? VerticalScroll : 0;
        _heightRow = (Height(_instruction) - 1) & 0x0F;
        _endsVerticalScroll = !verticalScroll && _previousVerticalScroll;
        _previousVerticalScroll = verticalScroll;
        _modeLineDone = false;
        return fetched;
    }

    // Whether the scan line is its mode line's last. VSCROL ends the first mode line after a vertically scrolled region,
    // as it stands when the row is compared.
    private bool OnLastRow => _row == (_endsVerticalScroll ? VerticalScroll : _heightRow);

    // Cycles 6 and 7: the address of an LMS or a jump, on the mode line's first scan line; a jump that vertical
    // scrolling stretches over more scan lines fetches it again on each (Altirra 4.7, "Mode lines with unusual
    // height").
    private bool FetchAddress(int cycle, byte dmaControl)
    {
        if (_waitForVerticalBlank || (dmaControl & 0x20) == 0) { return false; }
        bool jump = _mode == 1;
        bool lms = _mode >= 2 && (_instruction & 0x40) != 0;
        if (!jump && !lms) { return false; }

        // A fetched instruction is already in the register; JVB's address is fetched once. A plain jump fetches again
        // only on the scan lines its own mode line runs to, never in vertical blank.
        bool display = Line >= AtariTiming.FirstDisplayLine && Line < AtariTiming.VerticalBlankLine;
        bool again = jump && display && !_firstLine && !_modeLineDone;
        if (!again && (!_firstLine || Line != _dmaStartLine)) { return false; }

        byte value = Fetch(_displayList);
        _displayList = NextDisplayListAddress(_displayList);
        if (cycle == 6)
        {
            _addressLow = value;
            return true;
        }

        ushort address = (ushort)(_addressLow | (value << 8));
        if (jump)
        {
            _displayList = address;
            if ((_instruction & 0x40) != 0) { _waitForVerticalBlank = true; }
        }
        else
        {
            _memoryScan = address;
        }

        return true;
    }

    // Hands the 6502 a requested NMI's edge: on time, or with late true, for one enabled on cycle 7. ANTIC pulls NMI
    // on cycle 8; the 6502 takes two cycles to see it, so the interrupt sequence starts on cycle 10 at the earliest,
    // or 11 for an interrupt enabled on cycle 7 (Altirra 4.8). The 6502 polls NMI on an instruction's last cycle and
    // starts the sequence on the next, so the edge reaches it a cycle before: on cycle 9, or 10.
    private void TakeNmiEdge(bool late)
    {
        if (_nmiRequested && _nmiLate == late)
        {
            _nmiRequested = false;
            _nmiEdge = true;
        }
    }

    // Cycle 7: NMIST changes, and the NMI follows on cycle 8 if NMIEN allows it.
    private void RaiseNmis()
    {
        _nmiEnableAtSeven = NmiEnable;
        int line = Line;
        if (line == AtariTiming.VerticalBlankLine)
        {
            NmiStatus = (byte)((NmiStatus & 0x20) | 0x40);
            _nmiCandidates = 0x40;
            if (_resetHeld)
            {
                NmiStatus |= 0x20;
                _nmiForced = true;
            }

            return;
        }

        bool display = line >= AtariTiming.FirstDisplayLine && line < AtariTiming.VerticalBlankLine;
        if (display && (_instruction & 0x80) != 0 && _interruptRow)
        {
            NmiStatus = (byte)((NmiStatus & 0x20) | 0x80);
            _nmiCandidates = 0x80;
        }
    }

    // The cycles a mode line's playfield fetches span, by the fetch width, 1-3.
    private static int FetchWindow(int fetchWidth) => 48 + (fetchWidth * 16);

    // The cycles from one playfield fetch to the next, by mode.
    private static int FetchStep(int mode) => mode switch
    {
        <= 5 => 2,
        6 or 7 => 4,
        8 or 9 => 8,
        0x0A or 0x0B or 0x0C => 4,
        _ => 2
    };

    /// <summary>
    ///  Gets how many bytes of screen memory an instruction's mode line reads.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="dmaControl"><c>DMACTL</c>, whose bits 0-1 are the playfield's width.</param>
    /// <returns>The bytes, 0 for blank lines, jumps and a playfield that's off.</returns>
    public static int PlayfieldBytes(byte instruction, byte dmaControl)
    {
        int mode = instruction & 0x0F;
        int width = dmaControl & 3;
        if (mode < 2 || width == 0) { return 0; }
        return FetchWindow((instruction & 0x10) != 0 && width < 3 ? width + 1 : width) / FetchStep(mode);
    }

    private void StopDmaClock()
    {
        _dmaClock = 0;
        _startPipe = 0;
        _stopPipe = 0;
        _fetchAddress = 0xFFFF;
        _virtualFetch = 0;
        _bitmapCycle = -1;
    }

    // Works out where the playfield starts and stops, from DMACTL, HSCROL and the instruction.
    private void PlacePlayfield()
    {
        int width = DmaControl & 3;
        (_leftEdge, _rightEdge) = width switch
        {
            // Turned off, the playfield keeps its edges, for when it's turned on again.
            0 => (_leftEdge, _rightEdge),
            1 => (0x40, 0xC0),
            2 => (0x30, 0xD0),
            _ => (0x2C, 0xDE)
        };

        if (width == 0 || _mode < 2)
        {
            _startCycle = -1;
            _stopCycle = -1;
            _wideStopCycle = -1;
            return;
        }

        bool scrolled = (_instruction & 0x10) != 0;
        int fetchWidth = scrolled && width < 3 ? width + 1 : width;
        int delay = scrolled ? HorizontalScroll >> 1 : 0;
        _startCycle = 33 - (fetchWidth * 8) + delay;
        _stopCycle = 80 + (fetchWidth * 8) + delay;
        _wideStopCycle = 104 + delay;
    }

    // Moves the DMA clock on a cycle and works out what it asks for, and the address the playfield puts on the bus.
    private int RunDmaClock(int cycle)
    {
        _fetchAddress = 0xFFFF;
        if (_mode < 2)
        {
            // A blank line or a jump stops the clock.
            StopDmaClock();
            return 0;
        }

        // The register keeps eight bits whatever the ring's length, so a shorter ring's last bits are still in it when
        // a slower mode line, whose instruction comes on cycle 1, makes the ring longer: the bits there on cycle 2 come
        // round on 3.
        int clock = ((_dmaClock << 1) & 0xFF) | ((_dmaClock >> (_dmaRing - 1)) & 1);
        _dmaRing = FetchStep(_mode);

        _nameSlot = (_nameSlot + 1) & 3;

        // The first scan line begins with the line itself, before its instruction is fetched on cycle 1.
        _loadsLineBuffer = _firstLine || _modeLineDone;

        _startPipe = (_startPipe << 1) & 7;
        _stopPipe = (_stopPipe << 1) & 7;
        if (cycle == _startCycle) { _startPipe |= 2; }

        // The wide playfield's stop is always there, to end one whose own stop moved behind it.
        if (cycle == _stopCycle || cycle == _wideStopCycle) { _stopPipe |= 1; }

        if ((_startPipe & 4) != 0)
        {
            clock |= 1;
            _playfieldStarted = true;
        }

        if ((_stopPipe & 4) != 0) { clock &= ~1; }
        _dmaClock = clock;

        int fetches = 0;
        if (_mode <= 7)
        {
            if ((clock & 1) != 0) { fetches = NameFetch; }
            if ((clock & 8) != 0) { fetches |= DataFetch; }
        }
        else if ((clock & 4) != 0)
        {
            fetches = BitmapFetch;
        }

        if ((fetches & BitmapFetch) == 0 && _bitmapCycle >= 0) { DrawBufferedBitmap(_bitmapIndex); }
        if (!Blocked(cycle))
        {
            if ((fetches & (NameFetch | BitmapFetch)) != 0 && _loadsLineBuffer) { _fetchAddress = _memoryScan; }
            if ((fetches & DataFetch) != 0) { _fetchAddress &= CharacterAddress(_names[(_nameSlot + 1) & 3]); }
        }

        return fetches;
    }

    // Playfield fetches never take the bus on these cycles, though the counters still move on.
    private static bool Blocked(int cycle) => cycle is 0 or >= 106;

    // A cycle's playfield fetches: returns whether ANTIC has the bus.
    private bool FetchPlayfield(int cycle, int fetches, bool busy, bool enabled)
    {
        // After the mode line's first scan line, names and bitmap bytes come from the line buffer.
        if (!_loadsLineBuffer && (fetches & DataFetch) == 0)
        {
            TakePlayfield(cycle, fetches, 0);
            return busy;
        }

        if (Blocked(cycle) || (!busy && !enabled))
        {
            _virtualFetch = fetches;
            return busy;
        }

        if (!busy) { _busData = _bus.DmaRead((ushort)_fetchAddress); }
        TakePlayfield(cycle, fetches, _busData);
        return true;
    }

    // Gives the byte on the bus to a cycle's playfield fetches.
    private void TakePlayfield(int cycle, int fetches, byte data)
    {
        if ((fetches & DataFetch) != 0)
        {
            byte name = _names[(_nameSlot + 1) & 3];
            DrawCharacter(cycle, name, BlankRow(name) ? (byte)0 : data);
        }

        if ((fetches & (NameFetch | BitmapFetch)) == 0) { return; }

        int index = _lineBufferIndex;
        if (_loadsLineBuffer)
        {
            _memoryScan = (ushort)((_memoryScan & 0xF000) | ((_memoryScan + 1) & 0x0FFF));
            if (index < LineBufferSize) { _lineBuffer[index] = data; }
        }

        if ((fetches & NameFetch) != 0)
        {
            _names[_nameSlot] = BufferedByte(index);
        }
        else
        {
            // Of fetches on successive cycles, all but the last read the line buffer once it has moved on.
            if (_bitmapCycle >= 0) { DrawBufferedBitmap(index); }
            _bitmapCycle = cycle;
            _bitmapIndex = index;
        }

        // The counter waits at the first byte for the playfield's start.
        if (_playfieldStarted) { _lineBufferIndex = index + 1 == LineBufferStates ? 0 : index + 1; }
    }

    private byte BufferedByte(int index) => index < LineBufferSize ? _lineBuffer[index] : (byte)0xFF;

    private void DrawBufferedBitmap(int index)
    {
        DrawBitmap(_bitmapCycle, BufferedByte(index));
        _bitmapCycle = -1;
    }

    // The row of a character's data that a scan line shows, before the row is taken within the character.
    private int DataRow => _mode is 5 or 7 ? (_row & 0x0F) >> 1 : _row & 0x0F;

    // Whether a scan line of a mode 2 or 3 character is one of the blank ones: in mode 3 the first two rows of the
    // descenders, $60-$7F, and the last two of the others.
    private bool BlankRow(byte name)
    {
        if (_mode > 3) { return false; }
        int row = DataRow;
        if (row >= 10) { row -= 8; }
        if (_mode == 2 && row < 8) { return false; }
        return (name & 0x60) == 0x60 ? row < 2 : row >= 8;
    }

    private ushort CharacterAddress(byte name)
    {
        int row = DataRow & 7;
        if ((CharacterControl & 4) != 0) { row = 7 - row; }
        return _mode <= 5
            ? (ushort)(((CharacterBase & 0xFC) << 8) | ((name & 0x7F) << 3) | row)
            : (ushort)(((CharacterBase & 0xFE) << 8) | ((name & 0x3F) << 3) | row);
    }

    // Keeps the playfield within its width, as DMACTL stands when the beam gets to each edge, and hides it while DMACTL
    // has it off. In vertical blank, a high-resolution instruction left in the register opens the blanking there.
    private void WindowPlayfield(bool display)
    {
        int clock = Cycle * 2;
        bool ends = clock == _rightEdge || clock == 0xDE;
        bool enabled = (DmaControl & 3) != 0;
        if (display && _inPlayfield && !ends && enabled) { return; }

        if (ends) { _inPlayfield = false; }
        if (clock == _leftEdge)
        {
            _inPlayfield = true;
            if (_hires && display)
            {
                // High resolution shows PF2 across the playfield, data or not.
                foreach (ref byte code in _gtia.Playfield[clock..0xDE]) { code |= Gtia.HiresFlag; }
            }
        }

        bool shown = _inPlayfield && enabled;
        if (!display)
        {
            _gtia.BlankingOpen = shown;
        }
        else if (!shown)
        {
            Span<byte> playfield = _gtia.Playfield;
            playfield[clock] = 0;
            playfield[clock + 1] = 0;
        }
    }

    private void DrawBitmap(int cycle, byte data)
    {
        if (HoldsShiftRegister(cycle)) { return; }
        int clock = (2 * cycle) + 8 + ScrollClock;
        Span<byte> playfield = _gtia.Playfield;
        switch (_mode)
        {
            case 0x08:
                for (int pixel = 0; pixel < 4; pixel++)
                {
                    Load(playfield, clock + (pixel * 4), 4, FourColor((data >> (6 - (pixel * 2))) & 3));
                }

                break;
            case 0x09:
                for (int pixel = 0; pixel < 8; pixel++)
                {
                    Load(playfield, clock + (pixel * 2), 2, (byte)((data >> (7 - pixel)) & 1));
                }

                break;
            case 0x0A:
                for (int pixel = 0; pixel < 4; pixel++)
                {
                    Load(playfield, clock + (pixel * 2), 2, FourColor((data >> (6 - (pixel * 2))) & 3));
                }

                break;
            case 0x0B:
            case 0x0C:
                for (int pixel = 0; pixel < 8; pixel++)
                {
                    Load(playfield, clock + pixel, 1, (byte)((data >> (7 - pixel)) & 1));
                }

                break;
            case 0x0D:
            case 0x0E:
                for (int pixel = 0; pixel < 4; pixel++)
                {
                    Load(playfield, clock + pixel, 1, FourColor((data >> (6 - (pixel * 2))) & 3));
                }

                break;
            default:
                for (int pixel = 0; pixel < 4; pixel++)
                {
                    Load(playfield, clock + pixel, 1, (byte)(Gtia.HiresFlag | ((data >> (6 - (pixel * 2))) & 3)));
                }

                break;
        }
    }

    private void DrawCharacter(int cycle, byte name, byte glyph)
    {
        if (HoldsShiftRegister(cycle)) { return; }
        int clock = (2 * cycle) + 6 + ScrollClock;
        Span<byte> playfield = _gtia.Playfield;
        if (_mode <= 3)
        {
            if ((name & 0x80) != 0)
            {
                if ((CharacterControl & 1) != 0) { glyph = 0; }
                if ((CharacterControl & 2) != 0) { glyph ^= 0xFF; }
            }

            for (int pixel = 0; pixel < 4; pixel++)
            {
                Fill(playfield, clock + pixel, 1, (byte)(Gtia.HiresFlag | ((glyph >> (6 - (pixel * 2))) & 3)));
            }
        }
        else if (_mode <= 5)
        {
            for (int pixel = 0; pixel < 4; pixel++)
            {
                int bits = (glyph >> (6 - (pixel * 2))) & 3;
                byte code = bits == 3 && (name & 0x80) != 0 ? (byte)4 : FourColor(bits);
                Fill(playfield, clock + pixel, 1, code);
            }
        }
        else
        {
            byte color = (byte)((name >> 6) + 1);
            for (int pixel = 0; pixel < 8; pixel++)
            {
                Fill(playfield, clock + pixel, 1, (glyph & (0x80 >> pixel)) != 0 ? color : (byte)0);
            }
        }
    }

    // The colour clock that an odd HSCROL adds, with a mode line that scrolls.
    private int ScrollClock => (_instruction & 0x10) != 0 ? HorizontalScroll & 1 : 0;

    // The shift register is held clear on cycles 0-7.
    private static bool HoldsShiftRegister(int cycle) => cycle < 8;

    // Loads bits into the shift register, which keeps those it has yet to shift out: with abnormal DMA they OR together.
    private static void Load(Span<byte> playfield, int clock, int count, byte code)
    {
        foreach (ref byte at in playfield.Slice(clock, count)) { at |= code; }
    }

    private static void Fill(Span<byte> playfield, int clock, int count, byte code) => playfield.Slice(clock, count).Fill(code);

    private static byte FourColor(int bits) => (byte)bits;

    private void EndLine()
    {
        int line = Line;
        bool display = line >= AtariTiming.FirstDisplayLine && line < AtariTiming.VerticalBlankLine;
        if (display && !_modeLineDone)
        {
            _firstLine = false;
            if (_lastRow)
            {
                _modeLineDone = true;
            }
            else
            {
                _row = (_row + 1) & 0x0F;
            }

            // A jump-and-wait repeats as a one-line blank until vertical blank.
            if (_waitForVerticalBlank && _mode == 1) { _modeLineDone = true; }
        }

        _gtia.EndLine(line);
        if (++line == _linesPerFrame) { line = 0; }
        Line = line;
        if (line == AtariTiming.VerticalBlankLine)
        {
            // A mode line running into vertical blank is cut short.
            _modeLineDone = true;

            // The DMA clock stops, and the instruction register keeps all but bit 6 (Altirra 4.7 and 4.12).
            StopDmaClock();
            _instruction &= 0xBF;
        }
    }

    /// <summary>
    ///  Gets the display list address after one: the counter's low 10 bits count, and the top 6 don't.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The next.</returns>
    public static ushort NextDisplayListAddress(ushort address) =>
        (ushort)((address & 0xFC00) | ((address + 1) & 0x03FF));
}
