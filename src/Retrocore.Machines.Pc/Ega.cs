// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  IBM's Enhanced Graphics Adapter: up to 256K of memory in four planes, 16 of 64 colors, 350 lines, characters that
///  programs can load, and a BIOS of its own.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM Enhanced Graphics Adapter" (August 2, 1984), in the <i>Technical Reference Options and Adapters</i>,
///   with its diagrams and the listing of its BIOS. Where the text and the listing disagree, this does what makes the
///   BIOS work: bit 0 of the input status register 1 is 1 when the picture is off, as on the color/graphics adapter,
///   and the miscellaneous output register's page bit gives the even addresses when it is 1. Bit 7 of the input status
///   register 0 is the interrupt line (sheets 3 and 9).
///  </para>
///  <para>
///   The dots are the bus's 14.31818 MHz or the adapter's own 16.257 MHz. The memory has five cycles in the time of two
///   characters of the high-resolution modes, of which the picture takes four, or two in the others. The text doesn't
///   say which ones, nor how long the sequencer holds the processor, so here a processor's cycle waits for the next of
///   evenly spaced turns and then for a memory cycle.
///  </para>
/// </remarks>
public sealed partial class Ega : IPcCard, IVideoSource
{
    /// <summary>
    ///  The BIOS's address.
    /// </summary>
    public const uint BiosAddress = 0xC0000;

    // The miscellaneous output register.
    private const int ColorPorts = 0x01;
    private const int MemoryEnable = 0x02;
    private const int PageBit = 0x20;
    private const int NegativeVertical = 0x80;

    // The sequencer's clocking mode register.
    private const int NarrowCharacter = 0x01;
    private const int LowBandwidth = 0x02;
    private const int LongLoad = 0x04;
    private const int HalfClock = 0x08;

    // Two characters of 8 dots, and the dots of a memory cycle, a fifth of that, rounded up.
    private const int TurnDots = 16;
    private const int CycleDots = 4;

    // The 16.257 MHz clock's cycles in one of the processor's, 59609/17500.
    private const int FastDots = 59609;
    private const int FastClocks = 17500;

    private readonly byte[] _bios;
    private readonly int _switches;
    private int _sequencerIndex;
    private int _graphicsIndex;
    private int _attributeIndex;
    private bool _isAttributeData;
    private bool _lightPen;
    private bool _isRunning;

    // The dots until the next character, the fraction of a dot left over, and where the memory's turns are.
    private int _dotsLeft;
    private int _fraction;
    private int _turn;
    private int _readyDots;

    /// <summary>
    ///  Creates the adapter.
    /// </summary>
    /// <param name="bios">
    ///  The 16K BIOS: IBM's part 6277356 as its chip holds it, backwards because the adapter inverts the address, or in
    ///  the order that the processor sees.
    /// </param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="kilobytes">The memory: 64, 128 or 256.</param>
    /// <exception cref="ArgumentException"><paramref name="bios"/> has another size.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="kilobytes"/> is another size.</exception>
    public Ega(ReadOnlySpan<byte> bios, EgaMonitor monitor = EgaMonitor.Enhanced, int kilobytes = 256)
    {
        if (bios.Length != PcRoms.EgaBiosSize)
        {
            throw new ArgumentException($"The adapter's BIOS is {PcRoms.EgaBiosSize} bytes.", nameof(bios));
        }

        _bios = bios.ToArray();
        if (_bios is [.., 0xAA, 0x55]) { Array.Reverse(_bios); }
        Memory = new(kilobytes);
        Monitor = monitor;

        // Switch 1 is bit 0, and an open switch 1: the adapter as the primary one with the monitor's 80 columns, and
        // with the 5154 its 350 lines.
        _switches = monitor switch
        {
            EgaMonitor.Color => 0b0111,
            EgaMonitor.Monochrome => 0b1011,
            _ => 0b1001
        };

        _scanned = new(monitor);
        _whole = new(monitor);
    }

    /// <summary>
    ///  Gets the memory, with the sequencer's and the graphics controllers' registers.
    /// </summary>
    public EgaMemory Memory { get; }

    /// <summary>
    ///  Gets the CRT controller.
    /// </summary>
    public EgaCrtc Crtc { get; } = new();

    /// <summary>
    ///  Gets the monitor.
    /// </summary>
    public EgaMonitor Monitor { get; }

    /// <summary>
    ///  Gets the miscellaneous output register, port <c>3C2h</c>.
    /// </summary>
    public byte Miscellaneous { get; private set; }

    /// <inheritdoc/>
    public bool IsReady => _readyDots <= 0;

    /// <inheritdoc/>
    public int InterruptRequests => Crtc.Interrupt ? 1 << 2 : 0;

    // The CRT controller, the input status register 1 and the light pen's ports are where the monochrome adapter or the
    // color/graphics adapter has them.
    private int PortBase => (Miscellaneous & ColorPorts) != 0 ? 0x3D0 : 0x3B0;

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) => address switch
    {
        >= BiosAddress and < BiosAddress + PcRoms.EgaBiosSize => PcMemoryArea.AdapterRom,
        _ when (Miscellaneous & MemoryEnable) != 0 && Memory.IsMapped(address) => PcMemoryArea.Video,
        _ => PcMemoryArea.Empty
    };

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value)
    {
        if (address >= BiosAddress || !_isRunning) { return; }
        // The next of three turns, or of one, in the 16 dots.
        int turns = (Memory.Sequencer[1] & LowBandwidth) != 0 ? 3 : 1;
        int next = (_turn * turns / TurnDots) + 1;
        _readyDots = (((next * TurnDots) + turns - 1) / turns) - _turn + CycleDots;
    }

    /// <inheritdoc/>
    public byte ReadMemory(uint address) =>
        address >= BiosAddress ? _bios[address - BiosAddress] : Memory.Read(address);

    /// <inheritdoc/>
    public byte PeekMemory(uint address) =>
        address >= BiosAddress ? _bios[address - BiosAddress] : Memory.Peek(address);

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value)
    {
        if (address < BiosAddress) { Memory.Write(address, value); }
    }

    /// <inheritdoc/>
    public bool HasPort(int port) => (port & 0x3F0) == 0x3C0 || (port & 0x3F0) == PortBase;

    /// <inheritdoc/>
    public byte ReadPort(int port)
    {
        if ((port & 0x3F0) == 0x3C0) { return (port & 0x0F) == 2 ? Status0 : (byte)0xFF; }
        switch (port & 0x0F)
        {
            case 4 or 5:
                return Crtc.Read(port & 1);
            case 0xA:
                _isAttributeData = false;
                return Status1;
            case 0xB or 0xC:
                WritePort(port, 0);
                break;
        }

        return 0xFF;
    }

    /// <inheritdoc/>
    public void WritePort(int port, byte value)
    {
        if ((port & 0x3F0) == 0x3C0)
        {
            WriteAdapterPort(port & 0x0F, value);
            return;
        }

        switch (port & 0x0F)
        {
            case 4 or 5:
                Crtc.Write(port & 1, value);
                break;
            case 0xB:
                _lightPen = false;
                break;
            case 0xC:
                if (!_lightPen) { Crtc.StrobeLightPen(); }
                _lightPen = true;
                break;
        }
    }

    /// <inheritdoc/>
    public void Clock()
    {
        int dots = PcTiming.DotsPerClock;
        if ((Miscellaneous & 0x04) != 0)
        {
            _fraction += FastDots;
            dots = _fraction / FastClocks;
            _fraction %= FastClocks;
        }

        if (_readyDots > 0) { _readyDots -= dots; }
        if (!_isRunning) { return; }
        _turn = (_turn + dots) & (TurnDots - 1);
        _dotsLeft -= dots;
        if (_dotsLeft > 0) { return; }
        int width = _lastWidth;
        Crtc.Tick();
        _lastWidth = _characterDots;
        _dotsLeft += _lastWidth;
        _output = Draw(ref _beam, _scanned, Crtc, width);
    }

    /// <inheritdoc/>
    public void Reset()
    {
        Miscellaneous = 0;
        Memory.IsLowPage = false;
        Memory.WriteSequencer(0, 0);
        _isRunning = false;
        _isAttributeData = false;
        Crtc.Reset();
    }

    private void WriteAdapterPort(int port, byte value)
    {
        switch (port)
        {
            case 0x0 or 0x1:
                // The attribute controller doesn't see address bit 0, and the BIOS writes its data to the second port.
                if (_isAttributeData) { WriteAttribute(value); } else { _attributeIndex = value & 0x3F; }
                _isAttributeData = !_isAttributeData;
                break;
            case 0x2:
                Miscellaneous = value;
                Memory.IsLowPage = (value & PageBit) != 0;
                UpdateIsRunning();
                break;
            case 0x4:
                _sequencerIndex = value & 0x0F;
                break;
            case 0x5:
                Memory.WriteSequencer(_sequencerIndex, value);
                if (_sequencerIndex == 0) { UpdateIsRunning(); }
                else if (_sequencerIndex == 1)
                {
                    _characterPixels = (value & NarrowCharacter) != 0 ? 8 : 9;
                    _characterDots = (value & HalfClock) != 0 ? _characterPixels * 2 : _characterPixels;
                }

                break;
            case 0xE:
                _graphicsIndex = value & 0x0F;
                break;
            case 0xF:
                Memory.WriteGraphics(_graphicsIndex, value);
                break;
        }
    }

    // The sequencer runs with both of its resets off, and with a clock: the feature connector gives none.
    private void UpdateIsRunning() => _isRunning = (Memory.Sequencer[0] & 3) == 3 && (Miscellaneous & 0x08) == 0;

    // Bits 5 and 6 come from the feature connector, where nothing is, so they float high, as the bits that nothing
    // drives do. The clock select picks the switch, the last one with 0.
    private byte Status0
    {
        get
        {
            int select = (Miscellaneous >> 2) & 3;
            return (byte)(0x6F | (((_switches >> (3 - select)) & 1) << 4) | (Crtc.Interrupt ? 0x80 : 0));
        }
    }

    // Bit 0 no picture, bit 1 the light pen's latch, bit 2 its switch, open, bit 3 the vertical retrace, and bits 4 and
    // 5 two of the six colors that the beam shows, chosen by the color plane enable register.
    private byte Status1
    {
        get
        {
            (int low, int high) = ((_planeEnable >> 4) & 3) switch
            {
                0 => (0, 2),
                1 => (1, 3),
                2 => (4, 5),
                _ => (6, 6)
            };

            int color = _output & 0x3F;
            int colors = (((color >> low) & 1) << 4) | (((color >> high) & 1) << 5);
            int status = (Crtc.DisplayEnable ? 0 : 1) | (_lightPen ? 2 : 0) | (Crtc.VerticalSync ? 8 : 0);
            return (byte)(0xC4 | status | colors);
        }
    }
}
