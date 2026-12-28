// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

/// <summary>
///  IBM's PS/2 Display Adapter, the VGA on a card for the PC, the AT and the Tandy 1000 SX: 256K of memory in four
///  planes, 16 or 256 of 262,144 colors, up to 480 lines, and a BIOS of its own.
/// </summary>
/// <remarks>
///  <para>
///   The registers are from "Video Subsystem (Type 1)" in IBM's <i>Personal System/2 Hardware Interface Technical
///   Reference</i> (May 1988). IBM's manual of the card itself (68X2251) is missing, so what a VGA needs on a card is
///   from its BIOS and from Video Seven's <i>V7 VGA Technical Reference Manual</i> (June 30, 1988). Port <c>46E8h</c>
///   turns the card on with bit 3 and puts it in setup mode with bit 4, in which port <c>102h</c> can turn it off.
///   While it is off it ignores its memory and its other ports, but shows its picture, and its BIOS is there. IBM's
///   BIOS writes port <c>102h</c> while bit 3 is off, so here setup mode is enough for that, unlike on Video Seven's.
///  </para>
///  <para>
///   The dots are 25.175 or 28.322 MHz. No document says how long the card holds the processor. Video Seven's says that
///   on IBM's the turns at the memory are evenly spaced. This gives it one memory cycle in five while a picture shows,
///   the worst that Richard F. Ferraro's <i>Programmer's Guide to the EGA, VGA, and Super VGA Cards</i> (1994) names,
///   three when the dots go at half speed, as on the Enhanced Graphics Adapter, and all of them outside the picture, as
///   Video Seven's does, or with the screen off, as IBM says. It is an estimate.
///  </para>
///  <para>
///   The BIOS tells a color monitor from a monochrome one, or none, by the switch sense bit. It gives the converters a
///   level for each color, and the bit is 1 when none of the three is above a limit. The BIOS's own table of levels
///   says that the limit is from <c>14h</c> to <c>1Fh</c> of the 63, when an output that no monitor terminates has
///   twice the level.
///  </para>
/// </remarks>
public sealed partial class Vga : IPcCard, IVideoSource
{
    /// <summary>
    ///  The BIOS's address.
    /// </summary>
    public const uint BiosAddress = 0xC0000;

    private const int EnablePort = 0x46E8;
    private const int SetupPort = 0x102;

    // The enable port's bits.
    private const int CardEnable = 0x08;
    private const int Setup = 0x10;

    // The miscellaneous output register.
    private const int ColorPorts = 0x01;
    private const int MemoryEnable = 0x02;
    private const int PageBit = 0x20;

    // The sequencer's clocking mode register.
    private const int NarrowCharacter = 0x01;
    private const int LongLoad = 0x04;
    private const int HalfClock = 0x08;
    private const int LongestLoad = 0x10;
    private const int ScreenOff = 0x20;

    // Two characters of 8 dots, and the dots of a memory cycle, a fifth of that, rounded up.
    private const int TurnDots = 16;
    private const int CycleDots = 4;
    private const int TurnCycles = 5;

    // The dots in one of the channel's clocks, 105/22 MHz: five, and these parts of one for each of the two crystals.
    private const int DotParts = 52500;
    private const int WholeDots = 5;
    private const int SlowParts = 14425;
    private const int FastParts = 49042;

    private const int SenseLimit = 0x1A;

    private readonly byte[] _bios;
    private readonly VgaMemory _memory = new();
    private readonly VgaCrtc _crtc;
    private readonly ImsG171 _dac;
    private int _enable;
    private bool _isOn;
    private byte _featureControl;
    private int _sequencerIndex;
    private int _graphicsIndex;
    private int _attributeIndex;
    private bool _isAttributeData;
    private bool _isRunning;

    // The dots until the next character, the parts of a dot, and where the memory's turns are.
    private int _dotsLeft;
    private int _parts;
    private int _turn;
    private int _readyDots;

    /// <summary>
    ///  Creates the adapter.
    /// </summary>
    /// <param name="bios">The 24K BIOS, IBM's part 8222554: the first 24K of MAME's <c>ibm-vga.bin</c>.</param>
    /// <param name="monitor">The monitor.</param>
    /// <exception cref="ArgumentException"><paramref name="bios"/> has another size.</exception>
    public Vga(ReadOnlySpan<byte> bios, VgaMonitor monitor = VgaMonitor.Color)
    {
        if (bios.Length != PcRoms.VgaBiosSize)
        {
            throw new ArgumentException($"The adapter's BIOS is {PcRoms.VgaBiosSize} bytes.", nameof(bios));
        }

        _bios = bios.ToArray();
        _crtc = new(CatchUp);
        _dac = new() { BeforeWrite = CatchUp };
        Monitor = monitor;
        Reset();
    }

    /// <summary>
    ///  Gets the memory, with the sequencer's and the graphics controller's registers.
    /// </summary>
    public VgaMemory Memory { get { CatchUp(); return _memory; } }

    /// <summary>
    ///  Gets the CRT controller.
    /// </summary>
    public VgaCrtc Crtc { get { CatchUp(); return _crtc; } }

    /// <summary>
    ///  Gets the color table and the converters.
    /// </summary>
    public ImsG171 Dac { get { CatchUp(); return _dac; } }

    /// <summary>
    ///  Gets the monitor.
    /// </summary>
    public VgaMonitor Monitor { get; }

    /// <summary>
    ///  Gets the miscellaneous output register, written at port <c>3C2h</c>.
    /// </summary>
    public byte Miscellaneous { get; private set; }

    /// <summary>
    ///  Gets whether the card answers at its memory and at all of its ports.
    /// </summary>
    public bool IsEnabled => (_enable & CardEnable) != 0 && _isOn;

    /// <inheritdoc/>
    public bool IsReady => _owed >= _readyAfter;

    /// <inheritdoc/>
    public int InterruptRequests => _crtc.Interrupt ? 1 << 2 : 0;

    // The CRT controller, the input status register 1 and the feature control register are where the monochrome adapter
    // or the color/graphics adapter has its own.
    private int PortBase => (Miscellaneous & ColorPorts) != 0 ? 0x3D0 : 0x3B0;

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) => address switch
    {
        >= BiosAddress and < BiosAddress + PcRoms.VgaBiosSize => PcMemoryArea.AdapterRom,
        _ when IsEnabled && (Miscellaneous & MemoryEnable) != 0 && _memory.IsMapped(address) => PcMemoryArea.Video,
        _ => PcMemoryArea.Empty
    };

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value)
    {
        if (address >= BiosAddress || !_isRunning) { return; }
        CatchUp();

        // The processor's next turn, of those in the 16 dots.
        int clocking = _memory.Sequencer[1];
        int turns = !_crtc.IsDisplaying || (clocking & ScreenOff) != 0
            ? TurnCycles
            : (clocking & HalfClock) != 0 ? 3 : 1;

        int next = (_turn * turns / TurnDots) + 1;
        _readyDots = (((next * TurnDots) + turns - 1) / turns) - _turn + CycleDots;
        _readyAfter = ClocksForDots(_readyDots);
    }

    /// <inheritdoc/>
    public byte ReadMemory(uint address)
    {
        if (address >= BiosAddress) { return _bios[address - BiosAddress]; }
        CatchUp();
        return _memory.Read(address);
    }

    /// <inheritdoc/>
    public byte PeekMemory(uint address)
    {
        if (address >= BiosAddress) { return _bios[address - BiosAddress]; }
        CatchUp();
        return _memory.Peek(address);
    }

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value)
    {
        if (address >= BiosAddress) { return; }
        CatchUp();
        _memory.Write(address, value);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Unlike the older cards, this one looks at the whole address, as port <c>46E8h</c> needs.
    ///  </para>
    /// </remarks>
    public bool HasPort(int port)
    {
        switch (port)
        {
            case EnablePort:
                return true;
            case SetupPort:
                return (_enable & Setup) != 0;
            case >= 0x3C0 and <= 0x3CF:
                return IsEnabled;
            default:
                return IsEnabled && (port - PortBase) is 0x4 or 0x5 or 0xA;
        }
    }

    /// <inheritdoc/>
    public byte ReadPort(int port)
    {
        CatchUp();
        switch (port)
        {
            case SetupPort:
                return (byte)(_isOn ? 1 : 0);
            case >= 0x3C0 and <= 0x3CF:
                return ReadAdapterPort(port & 0x0F);
            case 0x3B4 or 0x3B5 or 0x3D4 or 0x3D5:
                return _crtc.Read(port & 1);
            case 0x3BA or 0x3DA:
                _isAttributeData = false;
                return Status1;
            default:
                return 0xFF;
        }
    }

    /// <inheritdoc/>
    public void WritePort(int port, byte value)
    {
        CatchUp();
        switch (port)
        {
            case EnablePort:
                _enable = value;
                break;
            case SetupPort:
                _isOn = (value & 1) != 0;
                break;
            case >= 0x3C0 and <= 0x3CF:
                WriteAdapterPort(port & 0x0F, value);
                break;
            case 0x3B4 or 0x3B5 or 0x3D4 or 0x3D5:
                _crtc.Write(port & 1, value);
                if ((port & 1) != 0) { Schedule(); }
                break;
            case 0x3BA or 0x3DA:
                // IBM reserves all of it; Video Seven has these bits for the feature connector and the vertical
                // retrace.
                _featureControl = (byte)(value & 0x0B);
                break;
        }
    }

    /// <inheritdoc/>
    public void Reset()
    {
        CatchUp();
        _enable = 0;
        _isOn = true;
        _featureControl = 0;
        Miscellaneous = 0;
        _memory.IsLowPage = false;
        _memory.WriteSequencer(0, 0);
        _isRunning = false;
        _isAttributeData = false;
        _isDark = true;
        _readyDots = 0;
        _readyAfter = 0;
        _crtc.Reset();
        Schedule();
    }

    private byte ReadAdapterPort(int port)
    {
        switch (port)
        {
            case 0x0:
                return (byte)_attributeIndex;
            case 0x1:
                return ReadAttribute(_attributeIndex & 0x1F);
            case 0x2:
                return Status0;
            case 0x4:
                return (byte)_sequencerIndex;
            case 0x5:
                return _memory.ReadSequencer(_sequencerIndex);
            case 0x6 or 0x8 or 0x9 when !IsInSetup:
                return _dac.Read(port & 3);
            case 0x7 when !IsInSetup:
                return (byte)(_dac.IsReading ? 3 : 0);
            case 0xA:
                return _featureControl;
            case 0xC:
                return Miscellaneous;
            case 0xE:
                return (byte)_graphicsIndex;
            case 0xF:
                return _memory.ReadGraphics(_graphicsIndex);
            default:
                return 0xFF;
        }
    }

    private void WriteAdapterPort(int port, byte value)
    {
        switch (port)
        {
            case 0x0:
                if (_isAttributeData)
                {
                    WriteAttribute(_attributeIndex & 0x1F, value);
                }
                else
                {
                    _attributeIndex = value & 0x3F;
                }

                _isAttributeData = !_isAttributeData;
                break;
            case 0x2:
                Miscellaneous = (byte)(value & 0xEF);
                _memory.IsLowPage = (value & PageBit) != 0;
                UpdateIsRunning();
                if (_readyDots > 0) { _readyAfter = ClocksForDots(_readyDots); }
                Schedule();
                break;
            case 0x4:
                _sequencerIndex = value & 0x07;
                break;
            case 0x5:
                _memory.WriteSequencer(_sequencerIndex, value);
                if (_sequencerIndex == 0) { UpdateIsRunning(); }
                if (_sequencerIndex <= 1) { Schedule(); }
                break;
            case >= 0x6 and <= 0x9 when !IsInSetup:
                // The pixel mask, the address for reading, the address for writing and the color value.
                _dac.Write(port & 3, value);
                break;
            case 0xE:
                _graphicsIndex = value & 0x0F;
                break;
            case 0xF:
                _memory.WriteGraphics(_graphicsIndex, value);
                break;
        }
    }

    // In setup mode the color table doesn't answer.
    private bool IsInSetup => (_enable & Setup) != 0;

    // The sequencer runs with both of its resets off, and with a clock: the feature connector gives none.
    private void UpdateIsRunning() => _isRunning = (_memory.Sequencer[0] & 3) == 3 && (Miscellaneous & 0x08) == 0;

    // Bit 4 is the switch sense and bit 7 the interrupt. Bits 5 and 6 come from the feature connector, where nothing
    // is, so they are 1, and Video Seven's others are 0.
    private byte Status0 => (byte)(0x60 | (IsBelowLimit ? 0x10 : 0) | (_crtc.Interrupt ? 0x80 : 0));

    // A monochrome monitor terminates only the green output.
    private bool IsBelowLimit
    {
        get
        {
            int color = Shown;
            int unused = Monitor == VgaMonitor.Monochrome ? 1 : 0;
            return ((color >> 16) << unused) <= SenseLimit
                && ((color >> 8) & 0x3F) <= SenseLimit
                && ((color & 0x3F) << unused) <= SenseLimit;
        }
    }

    // Bit 0 no picture, bit 3 the vertical retrace, and bits 4 and 5 two of the attribute controller's outputs, chosen
    // by bits 4 and 5 of the color plane enable register. IBM leaves those two undefined, though its BIOS tests them;
    // which outputs they are, and the 1 for the light pen's switch in bit 2, are Video Seven's. In 256 colors its chip
    // shows the two halves of a pixel on their way, and here it is the whole pixel. Its register's bit 4 also stops the
    // cursor's blinking, which IBM doesn't say, and which isn't done here.
    private byte Status1
    {
        get
        {
            (int low, int high) = ((_attributes[PlaneEnable] >> 4) & 3) switch
            {
                0 => (0, 2),
                1 => (4, 5),
                2 => (1, 3),
                _ => (6, 7)
            };

            int colors = (((_output >> low) & 1) << 4) | (((_output >> high) & 1) << 5);
            return (byte)(0x04 | (_crtc.IsDisplaying ? 0 : 1) | (_crtc.IsVerticalSync ? 8 : 0) | colors);
        }
    }
}
