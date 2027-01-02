// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using ScanPosition = (ushort HiresOffset, short Cell, bool MixedText);

using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  IIe NTSC memory scanning and video. Output is 560 by 192 RGBA pixels.
///  Scanner rules are cross-checked against Clock Signal's AppleII/Video.hpp, which documents
///  Sather's Understanding the Apple II/IIe blanking fetches. The DHGR palette and four-bit
///  grouping match Apple2TS ca16c7f487d5980003a2fa87ffc60bbbf3fc8ee3, ui/graphics.ts.
///  Colours are looked up, except on <see cref="Apple2Monitor.Television"/>, which decodes the composite signal.
/// </summary>
/// <remarks>
///  <para>
///   References:
///   <see href="https://github.com/TomHarte/CLK/blob/main/Machines/Apple/AppleII/Video.hpp">Clock Signal scanner</see>,
///   <see href="https://github.com/ct6502/apple2ts/blob/ca16c7f487d5980003a2fa87ffc60bbbf3fc8ee3/src/ui/graphics.ts">Apple2TS lookup renderer</see>.
///  </para>
///  <para>
///   Scanned frames are rolling raster histories: completed cells retain their last fetch until
///   scanned again. On <see cref="Apple2Monitor.Color"/>, HGR uses a six-colour lookup with half-dot delay, not analog
///   colour fringing, which only <see cref="Apple2Monitor.Television"/> has.
///   Mode changes are sampled at CPU-clock boundaries; sub-cycle propagation is not modeled.
///  </para>
///  <para>
///   On <see cref="Apple2Monitor.ColorRgb"/>, an RGB card's monitor, hi-res has no fringing: white runs stay white to
///   their edges and colored areas are solid. Text is white; lo-res and double hi-res are as on
///   <see cref="Apple2Monitor.Color"/>. That is while programs leave the card's own modes alone, which annunciator 3
///   picks.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2Video : IVideoSource, ICharacterSet
{
    /// <summary>
    ///  Number of CPU clocks in an NTSC frame.
    /// </summary>
    public const int CyclesPerFrame = 65 * 262;

    /// <summary>
    ///  Width in 14 MHz dots, including the half-pixel HGR delay.
    /// </summary>
    public const int Width = 560;

    /// <summary>
    ///  Number of visible scanlines.
    /// </summary>
    public const int Height = 192;

    private const int CyclesPerLine = 65;

    // The clock of a line that fetches its first visible cell.
    private const int FirstCellClock = 25;

    private static readonly ScanPosition[] s_scanPositions = CreateScanPositions();

    [NotState("Set as the machine is built")]
    private readonly Apple2Bus _bus;
    [NotState("ROM")]
    private readonly Apple2Roms _roms;
    [NotState("Draws the picture, and keeps nothing")]
    private readonly Apple2LineRenderer _lines;
    private readonly byte[] _main = new byte[40 * Height];
    private readonly byte[] _auxiliary = new byte[40 * Height];
    private readonly Apple2Switches[] _switches = new Apple2Switches[40 * Height];
    private readonly bool[] _flash = new bool[40 * Height];
    // The last cycle that ScanCycle began, and the first whose cell isn't captured yet.
    private ulong _begun = ulong.MaxValue;
    private ulong _settled;
    // What the scanner fetched in a cycle before something could change the switches or the display's memory in it.
    private ulong? _fetchCycle;
    private ushort _fetchAddress;
    private byte _floatingBus;

    /// <summary>
    ///  Attaches the scanner to physical RAM and caller-supplied character firmware.
    /// </summary>
    /// <param name="bus">The owning bus.</param>
    /// <param name="roms">The firmware.</param>
    internal Apple2Video(Apple2Bus bus, Apple2Roms roms)
    {
        _bus = bus;
        _roms = roms;
        _lines = new(roms.Characters)
        {
            HasAnnunciator3Modes = bus.Model.HasIIeFeatures(),
            HasRgbCard = bus.Model.IsIIe()
        };
    }

    /// <summary>
    ///  Gets or sets whether the board is an Apple II revision 0, whose hi-res has no half-dot delay: bit 7 of a byte
    ///  is ignored, so hi-res has four colors, black, white, green and violet, and not orange or blue.
    /// </summary>
    public bool Revision0
    {
        get => _lines.Revision0;
        set => _lines.Revision0 = value;
    }

    /// <summary>
    ///  Gets the beam position for the next CPU cycle.
    /// </summary>
    public Apple2Beam Beam => new(_bus.Scanline, _bus.ColumnClock, (int)(_bus.CycleCount % CyclesPerFrame));

    /// <summary>
    ///  Gets the physical main/auxiliary address fetched at the current beam position.
    ///  Blanking still fetches RAM, including the repeated first HBL byte and VBL wraparound.
    /// </summary>
    public ushort FetchAddress
    {
        get
        {
            return _fetchCycle == _bus.CycleCount
                ? _fetchAddress : CurrentFetchAddress(
                    s_scanPositions[(int)(_bus.CycleCount % CyclesPerFrame)],
                    _bus.Switches);
        }
    }

    /// <summary>
    ///  Gets the address the IIe's video fetches at a cycle of the frame, which the Apple IIgs's Mega II shares.
    /// </summary>
    /// <param name="frameCycle">The cycle, 65 to a line, from the start of the first line's blanking.</param>
    /// <param name="switches">The switches.</param>
    /// <param name="cell">Where the fetch is shown, 40 cells to a line, or -1 in blanking.</param>
    /// <returns>The address, in main and auxiliary memory.</returns>
    internal static ushort FetchAddressAt(int frameCycle, Apple2Switches switches, out int cell)
    {
        ref readonly ScanPosition position = ref s_scanPositions[frameCycle];
        cell = position.Cell;
        return CurrentFetchAddress(position, switches);
    }

    private static ushort CurrentFetchAddress(in ScanPosition position, Apple2Switches switches)
    {
        bool text = Has(switches, Apple2Switches.Text) || (Has(switches, Apple2Switches.Mixed) && position.MixedText);
        bool hires = Has(switches, Apple2Switches.HiRes) && !text;
        int page = Has(switches, Apple2Switches.Page2) && !Has(switches, Apple2Switches.Store80) ? 2 : 1;
        return (ushort)(page * (hires ? 0x2000 : 0x400) + (hires ? position.HiresOffset : position.HiresOffset & 0x3FF));
    }

    private static ScanPosition[] CreateScanPositions()
    {
        ScanPosition[] positions = new ScanPosition[CyclesPerFrame];
        for (int scanline = 0; scanline < 262; scanline++)
        {
            int row = scanline >= 256 ? 58 + (scanline & 255) : scanline % 192;
            int rowOffset = ((row >> 3) & 7) * 128 + (row >> 6) * 40;
            for (int columnClock = 0; columnClock < 65; columnClock++)
            {
                int column = columnClock == 0 ? 1 : columnClock;
                if (scanline >= Height) { column -= 8; }
                int offset = (rowOffset & ~127) + ((rowOffset + column - 25) & 127) + (row & 7) * 1024;
                short cell = scanline < Height && columnClock >= 25 ? (short)(scanline * 40 + columnClock - 25) : (short)-1;
                positions[scanline * 65 + columnClock] = new((ushort)offset, cell, row is >= 160 and < 192);
            }
        }

        return positions;
    }

    /// <summary>
    ///  Gets the main-memory byte on the floating bus. Auxiliary data is shifted out first
    ///  in double modes; the main fetch remains the byte visible to a CPU read.
    /// </summary>
    public byte FloatingBus => _fetchCycle == _bus.CycleCount ? _floatingBus : _bus.MainMemory[FetchAddress];

    /// <summary>
    ///  Marks video RAM as fetched on the current clock, before the CPU access. Does not advance time;
    ///  Apple2Bus.Tick completes the clock after the CPU access.
    /// </summary>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void ScanCycle() => _begun = _bus.CycleCount;

    /// <summary>
    ///  Captures the cells fetched since the last call: before a change to what the scanner reads, the switches or the
    ///  display's pages of memory, and when the picture or the state is wanted.
    /// </summary>
    internal void Settle()
    {
        ulong end = _bus.CycleCount;
        if (_begun == end)
        {
            if (_fetchCycle != end)
            {
                _fetchAddress = CurrentFetchAddress(s_scanPositions[(int)(end % CyclesPerFrame)], _bus.Switches);
                _floatingBus = _bus.MainMemory[_fetchAddress];
                _fetchCycle = end;
            }

            end++;
        }

        if (_settled < end) { Capture(end); }
    }

    // Captures the cells of the cycles up to end, a line's at a time. The switches and the memory are the same for all.
    private void Capture(ulong end)
    {
        ulong cycle = _settled;
        _settled = end;
        if (end - cycle > CyclesPerFrame) { cycle = end - CyclesPerFrame; }
        Apple2Switches switches = _bus.Switches;
        while (cycle < end)
        {
            (int line, int clock) = Math.DivRem((int)(cycle % CyclesPerFrame), CyclesPerLine);
            if (line >= Height)
            {
                cycle += (ulong)(CyclesPerFrame - ((line * CyclesPerLine) + clock));
                continue;
            }

            int first = Math.Max(clock, FirstCellClock);
            int last = (int)Math.Min(CyclesPerLine, (ulong)clock + (end - cycle));
            if (first < last)
            {
                // A line's 40 fetches are of consecutive bytes, and the flash changes only between lines.
                ref readonly ScanPosition position = ref s_scanPositions[(line * CyclesPerLine) + first];
                int address = CurrentFetchAddress(position, switches);
                int cell = position.Cell;
                int count = last - first;
                _bus.MainMemory.Slice(address, count).CopyTo(_main.AsSpan(cell));
                _bus.AuxiliaryMemory.Slice(address, count).CopyTo(_auxiliary.AsSpan(cell));
                _switches.AsSpan(cell, count).Fill(switches);
                _flash.AsSpan(cell, count).Fill(FlashPhaseAt(cycle));
            }

            cycle += (ulong)(last - clock);
        }
    }

    /// <summary>
    ///  Gets whether a write to an address of main or auxiliary memory can change what the scanner reads: the text
    ///  pages, and the hi-res pages while they are on.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="switches">The switches.</param>
    /// <returns>Whether it can.</returns>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal static bool Shows(int address, Apple2Switches switches) =>
        (uint)(address - 0x400) < 0x800 || ((uint)(address - 0x2000) < 0x4000 && Has(switches, Apple2Switches.HiRes));

    /// <summary>
    ///  Renders the bytes and switches actually captured at each visible fetch, preserving
    ///  mid-frame memory and mode changes. Unscanned cells initially contain black graphics.
    /// </summary>
    /// <returns>A newly allocated, opaque RGBA image.</returns>
    public byte[] RenderScannedBitmap()
    {
        byte[] pixels = new byte[Width * Height * 4];
        RenderScannedBitmap(pixels);
        return pixels;
    }

    /// <summary>
    ///  Renders a side-effect-free view of current RAM and switches, useful for inspecting
    ///  a graphics page while the CPU is paused. Unlike the scanned image, this is not a raster history.
    /// </summary>
    /// <returns>A newly allocated, opaque RGBA image.</returns>
    public byte[] RenderBitmap()
    {
        byte[] pixels = new byte[Width * Height * 4];
        RenderBitmap(pixels);
        return pixels;
    }

    /// <summary>
    ///  Renders the captured raster into reusable, caller-owned RGBA storage without allocating a frame.
    /// </summary>
    /// <param name="pixels">Exactly 560 * 192 * 4 destination bytes.</param>
    public void RenderScannedBitmap(Span<byte> pixels) => Render(pixels, scanned: true);

    /// <summary>
    ///  Renders current video RAM into reusable, caller-owned RGBA storage without allocating a frame.
    /// </summary>
    /// <param name="pixels">Exactly 560 * 192 * 4 destination bytes.</param>
    public void RenderBitmap(Span<byte> pixels) => Render(pixels, scanned: false);

    /// <summary>
    ///  Gets or sets the monitor the video is shown on: color, or a monochrome monitor that shows each of the 560 dots
    ///  on its own.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The value is not a monitor.</exception>
    public Apple2Monitor Monitor
    {
        get => _lines.Monitor;
        set
        {
            if (!Enum.IsDefined(value)) { throw new ArgumentOutOfRangeException(nameof(value)); }
            _lines.Monitor = value;
        }
    }

    /// <inheritdoc/>
    int IVideoSource.Width => Width;

    /// <inheritdoc/>
    int IVideoSource.Height => Height;

    /// <inheritdoc/>
    int IVideoSource.CyclesPerFrame => CyclesPerFrame;

    /// <inheritdoc/>
    void IVideoSource.Render(Span<byte> pixels, bool scanned) => Render(pixels, scanned);

    /// <inheritdoc/>
    public int CharacterWidth => 7;

    /// <inheritdoc/>
    public int CharacterHeight => 8;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Codes <c>$40</c>-<c>$7F</c> flash between their inverse character and their normal one unless the IIe's
    ///   alternate character set is on; <paramref name="flashed"/> draws the normal one.
    ///  </para>
    /// </remarks>
    public bool IsLit(byte code, int line, int pixel, bool flashed)
    {
        int glyph = Glyph(code, flashed);
        return ((_roms.Characters[(glyph * 8) + line] >> pixel) & 1) == 0;
    }

    /// <inheritdoc/>
    public char Character(byte code)
    {
        int glyph = Glyph(code, flashed: true);

        // The alternate set's $40-$5F: the original IIe's draw inverse uppercase again, as $00-$1F do, and read as
        // uppercase; the Enhanced IIe's are MouseText, which has no character.
        if (glyph is >= 0x40 and < 0x60)
        {
            return SameGlyph(glyph, glyph - 0x40) ? (char)glyph : '\0';
        }

        int low = glyph & 0x7F;
        return (low & 0x60) switch
        {
            0x00 => (char)(low + 0x40),

            // $60-$7F and $E0-$FF are lowercase where the character generator has it. Otherwise they repeat
            // uppercase, or on the II and II Plus, whose generator holds its 64 glyphs four times, the symbols and
            // digits of $A0-$BF.
            0x60 => SameGlyph(glyph, glyph - 0x20)
                ? (char)(low - 0x20)
                : SameGlyph(glyph, glyph - 0x40) ? (char)(low - 0x40) : (char)low,
            _ => (char)low
        };
    }

    // The character generator's code for a byte: flashing codes show their inverse code, or flashed their normal one.
    private int Glyph(byte code, bool flashed) =>
        code is >= 0x40 and < 0x80 && !Has(_bus.Switches, Apple2Switches.AlternateCharacters)
            ? (code & 0x3F) | (flashed ? 0x80 : 0)
            : code;

    // Whether two codes draw the same character.
    private bool SameGlyph(int first, int second) =>
        _roms.Characters.Slice(first * 8, 8).SequenceEqual(_roms.Characters.Slice(second * 8, 8));

    private bool FlashPhase => FlashPhaseAt(_bus.CycleCount);

    private static bool FlashPhaseAt(ulong cycle) => (cycle / (65 * 4203)) % 2 != 0;

    private void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        if (scanned) { Settle(); }

        Span<byte> main = stackalloc byte[40];
        Span<byte> auxiliary = stackalloc byte[40];
        Span<Apple2Switches> switches = stackalloc Apple2Switches[40];
        Span<bool> flash = stackalloc bool[40];
        for (int row = 0; row < Height; row++)
        {
            if (scanned)
            {
                _main.AsSpan(row * 40, 40).CopyTo(main);
                _auxiliary.AsSpan(row * 40, 40).CopyTo(auxiliary);
                _switches.AsSpan(row * 40, 40).CopyTo(switches);
                _flash.AsSpan(row * 40, 40).CopyTo(flash);
            }
            else
            {
                Apple2Switches state = _bus.Switches;
                int page = Has(state, Apple2Switches.Page2) && !Has(state, Apple2Switches.Store80) ? 2 : 1;
                bool hires = Has(state, Apple2Switches.HiRes) && !Apple2LineRenderer.IsText(state, row);
                int address = page * (hires ? 0x2000 : 0x400)
                    + ((row >> 3) & 7) * 128
                    + (row >> 6) * 40
                    + (hires ? (row & 7) * 1024 : 0);

                _bus.MainMemory.Slice(address, 40).CopyTo(main);
                _bus.AuxiliaryMemory.Slice(address, 40).CopyTo(auxiliary);
                switches.Fill(state);
                flash.Fill(FlashPhase);
            }

            Span<byte> line = pixels.Slice(row * Width * 4, Width * 4);
            _lines.Render(line, row, main, auxiliary, switches, flash);
        }
    }

    private static bool Has(Apple2Switches switches, Apple2Switches flag) => (switches & flag) != 0;
}
