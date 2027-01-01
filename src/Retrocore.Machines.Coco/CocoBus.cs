// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The CoCo's bus: the SAM's memory map over RAM, the BASIC ROMs and the cartridge port, and the two PIAs wired to
///  the keyboard, video, sound, cassette and interrupts. A CoCo 3 adds the GIME, with its own memory map and video.
/// </summary>
/// <remarks>
///  <para>
///   Map type 0: RAM at <c>$0000-$7FFF</c> (the upper 32 KB of 64 when P1 is set), Extended Color BASIC at
///   <c>$8000-$9FFF</c>, Color BASIC at <c>$A000-$BFFF</c>, the cartridge at <c>$C000-$FEFF</c>, PIA 0 at
///   <c>$FF00</c> and PIA 1 at <c>$FF20</c> (each mirrored every 4 bytes), the cartridge's I/O at <c>$FF40</c>,
///   the SAM's switches at <c>$FFC0-$FFDF</c>, and the vectors from Color BASIC's last 32 bytes at
///   <c>$FFE0-$FFFF</c>. Map type 1 with 64 KB puts RAM over <c>$8000-$FEFF</c> too.
///  </para>
///  <para>
///   Unmapped addresses read the floating bus. On the hardware a dead cycle before most accesses leaves
///   <c>$FFFF</c>'s byte on it, so they read the reset vector's low byte, as this does.
///  </para>
///  <para>
///   PIA 0: port A bits 0-6 read the keyboard's rows and bit 7 the joystick comparator; port B strobes the
///   keyboard's columns; CA1 is HS and CB1 FS; CA2 and CB2 select the joystick and sound source; both IRQ outputs
///   drive the CPU's IRQ. PIA 1: port A bit 0 reads the cassette, bit 1 sends serial data and bits 2-7 drive the
///   DAC; port B bit 0 reads serial data, bit 1 drives single-bit sound, bit 2 reads the RAM-size strap, and bits
///   3-7 set the VDG's CSS, GM0-GM2 and A/G; CA2 runs the cassette motor and CB2 enables sound; both IRQ outputs
///   drive FIRQ; CB1 is the cartridge's CART line.
///  </para>
///  <para>
///   PA1 and PB0 are the serial I/O port's (<see cref="CocoSerialPort"/>). The cartridge port (<see cref="CartridgePort"/>)
///   holds one pak, or a Multi-Pak with four: it sees <c>$FF40-$FF9F</c> (<c>$FF40-$FF8F</c> on a CoCo 3), with SCS
///   for <c>$FF40-$FF5F</c>, and the
///   RS-232 Pak answers at <c>$FF68-$FF6B</c>, its interrupt on CART.
///  </para>
///  <para>
///   A Dragon has the same map and chips, with what its <see cref="CocoBoard"/> says it does differently: a 16 KB BASIC
///   at <c>$8000-$BFFF</c>, the keyboard's rows in another order, a printer on PA1, PB0 and port B of PIA 0
///   (<see cref="Printer"/>) in place of the serial I/O port, and a RAM-size strap that is low for 32 KB and more. A
///   Dragon 64 has a second ROM, which that strap's line selects instead, and a 6551 (<see cref="DragonSerial"/>) between
///   PIA 0's addresses (<see cref="CocoBoard.IsDragon64"/>).
///  </para>
///  <para>
///   The Brazilian and Mexican clones are Color Computers here. The Micro-SEP 1600 has a third ROM of its own at
///   <c>$F000-$FEFF</c>, over the cartridge's (<see cref="CocoBoard.HighRom"/>).
///  </para>
/// </remarks>
public sealed partial class CocoBus : IBus<ushort, byte>
{
    private readonly byte[] _ram;
    private readonly int _ramMask;
    private readonly byte[] _rom3;
    private readonly CocoVideo? _video;
    private readonly Coco3Video? _video3;
    private readonly CocoSerialPort? _serialPort;
    private readonly DragonSerialPort? _dragonSerial;
    private readonly bool _dragon;

    // The two BASIC ROMs of 8 KB, or halves of a Dragon's one. A Dragon 64 swaps in its other ROM's: _firstBasic and
    // _secondBasic have both, low half first, and are null on the other machines.
    private byte[] _colorBasic;
    private byte[] _extendedBasic;
    private readonly (byte[] Low, byte[] High)? _firstBasic;
    private readonly (byte[] Low, byte[] High)? _secondBasic;
    private byte _floating;

    // The Micro-SEP 1600's ROM at $F000-$FEFF, or null.
    private readonly byte[]? _highRom;

    // PIA 1's PB2 where a strap, or a Dragon 64's pull-up, holds it, or null where it follows PIA 0's PB6.
    private readonly bool? _ramStrap;
    private int _keyboardVersion = -1;
    private byte _keyboardButtons;

    // Whether this cycle's access, on a CoCo 1 or 2, is to RAM or PIA 0, which the address-dependent rate runs slow.
    private bool _slowAccess;

    // The Q clock's level, which a ROM pack that starts itself ties CART to.
    private bool _q = true;

    // The pak in the cartridge port, and the same pak typed as its sealed class, so that Tick, every cycle, calls it
    // directly, without testing its type; and the processor's NMI and HALT, looked at twice a cycle, are read from the
    // disk controller, in the port or a Multi-Pak's slot, as directly.
    private CocoPak? _cartridgePort;
    private CocoRs232Pak? _rs232InPort;
    private CocoDiskPak? _diskPakInPort;
    private CocoDiskController? _diskControllerInPort;
    private DragonDiskController? _dragonDiskInPort;
    private CocoCartridge? _packInPort;
    private CocoMultiPak? _multiPakInPort;

    // The Dragon 200-E's BASIC has its keyboard in capitals until CASFLG, at $0149, is zero.
    private bool SpanishCapitals() => _ram[LowRam(0x0149)] != 0;

    /// <summary>
    ///  Builds the bus for a configuration and its ROMs.
    /// </summary>
    /// <param name="configuration">The configuration.</param>
    /// <param name="roms">The ROMs.</param>
    internal CocoBus(CocoConfiguration configuration, CocoRoms roms)
    {
        Configuration = configuration;
        CocoBoard board = configuration.Board;
        _dragon = board.IsDragon;
        Keyboard = new(board.DigitRowsFirst, board.IsSpanishDragon ? SpanishCapitals : null);
        Cassette = new(board.TimeRate);
        Audio = new(board.TimeRate);
        if (board.ParallelPrinter)
        {
            Printer = new(board.TimeRate);
        }
        else
        {
            _serialPort = new();
        }

        if (board.IsDragon64) { _dragonSerial = new(board.TimeRate); }
        _ram = new byte[configuration.RamBytes];

        // DRAM powers up holding no particular values; MAME fills it with $FF, and so does this, so that what
        // programs leave unwritten, such as the rest of a disk sector's buffer, matches.
        _ram.AsSpan().Fill(0xFF);
        _ramMask = _ram.Length - 1;
        _ramStrap = _ram.Length switch
        {
            < 0x4000 => false,
            < 0x8000 => true,
            _ => _dragon ? board.IsDragon64 : null
        };

        _colorBasic = roms.ColorBasic.ToArray();
        _extendedBasic = roms.ExtendedBasic.ToArray();
        _highRom = board.HighRom ? roms.HighRom.ToArray() : null;
        if (board.IsDragon64)
        {
            _firstBasic = (_extendedBasic, _colorBasic);
            _secondBasic = (roms.Basic64[..CocoRoms.BasicSize].ToArray(), roms.Basic64[CocoRoms.BasicSize..].ToArray());
        }

        if (roms.IsCoco3)
        {
            _rom3 = roms.Coco3.ToArray();
            _floating = _rom3[0x7FFF];
            Gime = new(configuration.GimeRevision);
            _video3 = new(this, Gime, configuration.RgbMonitor, configuration.ArtifactColors);
            VideoOutput = _video3;
        }
        else
        {
            _rom3 = [];
            _floating = _colorBasic[0x1FFF];
            CocoArtifactColors artifacts = board.ArtifactColors ? configuration.ArtifactColors : CocoArtifactColors.None;
            _video = new(this, configuration.LowercaseVdg, artifacts, board.HeldLines, roms.CharacterRom);
            VideoOutput = _video;
        }

        Reset();
    }

    /// <summary>
    ///  Gets the configuration.
    /// </summary>
    public CocoConfiguration Configuration { get; }

    /// <summary>
    ///  Gets the SAM.
    /// </summary>
    public CocoSam Sam { get; } = new();

    /// <summary>
    ///  Gets PIA 0: the keyboard, joystick comparator and video sync.
    /// </summary>
    public Pia6821 Pia0 { get; } = new();

    /// <summary>
    ///  Gets PIA 1: the DAC, cassette, serial port, VDG mode and cartridge interrupt.
    /// </summary>
    public Pia6821 Pia1 { get; } = new();

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public CocoKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the CoCo 1's or 2's or a Dragon's video, the 6847 VDG's, or null for a CoCo 3.
    /// </summary>
    public CocoVideo? Video => _video;

    /// <summary>
    ///  Gets the CoCo 3's video, the GIME's, or null for another machine.
    /// </summary>
    public Coco3Video? Coco3Video => _video3;

    /// <summary>
    ///  Gets the video output, whichever model.
    /// </summary>
    public IVideoSource VideoOutput { get; }

    /// <summary>
    ///  Gets whether the monitor is an NTSC composite one that shows artifact colors, and so <see cref="Monitor"/> can
    ///  change. PAL-M turns half of the color signal over on each line, which isn't decoded.
    /// </summary>
    public bool HasArtifactColors => Configuration.ArtifactColors != CocoArtifactColors.None
        && !Configuration.Board.PalM
        && (_video3 is null ? Configuration.Board.ArtifactColors : !Configuration.RgbMonitor);

    /// <summary>
    ///  Gets or sets how the monitor shows the composite video.
    /// </summary>
    /// <exception cref="InvalidOperationException">The machine has no such monitor.</exception>
    public CocoMonitor Monitor
    {
        get => _video3?.Monitor ?? _video?.Monitor ?? CocoMonitor.Color;
        set
        {
            if (value != CocoMonitor.Color && !HasArtifactColors)
            {
                throw new InvalidOperationException("The machine has no NTSC composite monitor with artifact colors.");
            }

            _video3?.Monitor = value;
            _video?.Monitor = value;
        }
    }

    /// <summary>
    ///  Gets the CoCo 3's GIME, or null for another machine.
    /// </summary>
    public CocoGime? Gime { get; }

    /// <summary>
    ///  Reads the text screen as characters, for the debugger.
    /// </summary>
    /// <returns>The rows.</returns>
    public string[] TextRows() => _video3 is not null ? _video3.TextRows() : _video?.TextRows() ?? [];

    /// <summary>
    ///  Gets the joysticks.
    /// </summary>
    public CocoJoysticks Joysticks { get; } = new();

    /// <summary>
    ///  Gets the cassette.
    /// </summary>
    public CocoCassette Cassette { get; }

    /// <summary>
    ///  Gets the sound output.
    /// </summary>
    public CocoAudio Audio { get; }

    /// <summary>
    ///  Gets elapsed machine time in eight-crystal-period units, retained across RESET.
    /// </summary>
    public ulong TimeUnits { get; private set; }

    /// <summary>
    ///  Gets or sets what is in the cartridge port: a pak, a Multi-Pak with up to four, or null.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Replacing it does not eject or save an outgoing disk controller's media; the caller keeps that responsibility.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentException">
    ///  The machine does not take the pak: a Dragon takes ROM packs and disk controllers made for its clock, and a Color
    ///  Computer any but the Dragon's disk controller.
    /// </exception>
    public CocoPak? CartridgePort
    {
        get => _cartridgePort;
        set
        {
            ThrowIfNotTaken(value);
            _cartridgePort = value;
            _rs232InPort = value as CocoRs232Pak;
            _diskPakInPort = value as CocoDiskPak;
            _diskControllerInPort = value as CocoDiskController;
            _dragonDiskInPort = value as DragonDiskController;
            _packInPort = value as CocoCartridge;
            _multiPakInPort = value as CocoMultiPak;
        }
    }

    /// <summary>
    ///  Gets the Multi-Pak in the cartridge port, or null.
    /// </summary>
    public CocoMultiPak? MultiPak => _multiPakInPort;

    /// <summary>
    ///  Gets or sets the ROM pack in the cartridge port or a Multi-Pak's slot (the first, with several), or null.
    /// </summary>
    /// <exception cref="InvalidOperationException">
    ///  Another pak is in the cartridge port, without a Multi-Pak, or the Multi-Pak has no free slot.
    /// </exception>
    /// <exception cref="ArgumentException">The pak is in another of the Multi-Pak's slots already.</exception>
    /// <remarks>
    ///  <para>
    ///   Setting it replaces the ROM pack where it is: in the port, or in its Multi-Pak slot; a Multi-Pak takes a new one
    ///   in slot 3, or the first free slot. Null takes it out.
    ///  </para>
    /// </remarks>
    public CocoCartridge? Cartridge
    {
        get => Find<CocoCartridge>();
        set => Replace(Find<CocoCartridge>(), value, CartridgeSlot);
    }

    /// <summary>
    ///  Gets or sets the disk controller cartridge in the cartridge port or a Multi-Pak's slot, or null.
    /// </summary>
    /// <exception cref="InvalidOperationException">
    ///  Another pak is in the cartridge port, without a Multi-Pak, or the Multi-Pak has no free slot.
    /// </exception>
    /// <exception cref="ArgumentException">
    ///  The pak is in another of the Multi-Pak's slots already, or the machine does not take it.
    /// </exception>
    /// <remarks>
    ///  <para>
    ///   Setting it replaces the controller where it is; a Multi-Pak takes a new one in slot 4, as its owner's manual
    ///   suggests, or the first free slot. Null takes it out.
    ///  </para>
    ///  <para>
    ///   Replacing this reference does not eject or save the outgoing controller's caller-owned media. The caller
    ///   retains responsibility for that controller and its media.
    ///  </para>
    /// </remarks>
    public CocoDiskPak? DiskController
    {
        get => Find<CocoDiskPak>();
        set => Replace(Find<CocoDiskPak>(), value, DiskControllerSlot);
    }

    /// <summary>
    ///  Gets the serial I/O port, on PIA 1's PA1 and PB0.
    /// </summary>
    /// <exception cref="InvalidOperationException">
    ///  The machine has a printer port there (<see cref="Printer"/>).
    /// </exception>
    public CocoSerialPort SerialPort =>
        _serialPort ?? throw new InvalidOperationException("A Dragon has a printer port in place of the serial I/O port.");

    /// <summary>
    ///  Gets a Dragon's printer port, on PIA 1's PA1 and PB0 and PIA 0's port B, or null on a machine with the serial I/O
    ///  port.
    /// </summary>
    public DragonPrinterPort? Printer { get; }

    /// <summary>
    ///  Gets a Dragon 64's serial port, a 6551 at <c>$FF04-$FF07</c>, or null on another machine.
    /// </summary>
    public DragonSerialPort? DragonSerial => _dragonSerial;

    /// <summary>
    ///  Gets or sets the RS-232 Pak in the cartridge port or a Multi-Pak's slot, or null.
    /// </summary>
    /// <exception cref="InvalidOperationException">
    ///  Another pak is in the cartridge port, without a Multi-Pak, or the Multi-Pak has no free slot.
    /// </exception>
    /// <exception cref="ArgumentException">
    ///  The pak is in another of the Multi-Pak's slots already, or the machine is a Dragon.
    /// </exception>
    /// <remarks>
    ///  <para>
    ///   Setting it replaces the pak where it is; a Multi-Pak takes a new one in slot 1, or the first free slot.
    ///  </para>
    ///  <para>
    ///   Its pull-up holds CART high from the next cycle, while it has CART: in the port, or in a Multi-Pak's CTS slot.
    ///   Fitted at power on, as a launch fits it, that sets no flag; fitted while Color BASIC runs, CB1 is set for the
    ///   rising edge, so the rise takes BASIC's FIRQ to <c>$C000</c>, as plugging in a cartridge would. Taken out, it
    ///   leaves CART where it was, as nothing drives it.
    ///  </para>
    /// </remarks>
    public CocoRs232Pak? Rs232Pak
    {
        get => Find<CocoRs232Pak>();
        set => Replace(Find<CocoRs232Pak>(), value, Rs232PakSlot);
    }

    /// <summary>
    ///  Gets the ROM the cartridge port's CTS selects: the pak's, or in a Multi-Pak the CTS slot's; null when none.
    /// </summary>
    public CocoCartridge? CartridgeRom => CartridgePort?.CtsRom;

    // The Multi-Pak slots each kind of pak goes in when a property fits it: the disk controller where the owner's
    // manual suggests, the others apart from it.
    private const int Rs232PakSlot = 1;
    private const int CartridgeSlot = 3;
    private const int DiskControllerSlot = 4;

    /// <summary>
    ///  Gets the analog multiplexer's selection, PIA 0's CA2 in bit 0 and CB2 in bit 1: the joystick axis the
    ///  comparator reads, and the sound source (0 the DAC, 1 the cassette, 2 the cartridge, 3 none).
    /// </summary>
    public int MultiplexerSelection => (Pia0.CA2Output ? 1 : 0) | (Pia0.CB2Output ? 2 : 0);

    /// <summary>
    ///  Gets the sound level, -1 to 1: the multiplexer's source while PIA 1's CB2 enables sound, plus the
    ///  single-bit output on PIA 1's PB1.
    /// </summary>
    public float SoundLevel
    {
        get
        {
            float level = 0;
            if (Pia1.CB2Output)
            {
                level = MultiplexerSelection switch
                {
                    0 => (DacValue / 63f) - 0.5f,
                    1 => Cassette.Input ? 0.25f : -0.25f,
                    _ => 0
                };
            }

            return level + ((Pia1.PortBOutput & 0x02) != 0 && (Pia1.PortBDirection & 0x02) != 0 ? 0.25f : 0);
        }
    }

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets Color BASIC's ROM, for the debugger to match against its source, or the second half of the Dragon's BASIC
    ///  that is mapped.
    /// </summary>
    internal ReadOnlySpan<byte> ColorBasicRom => _colorBasic;

    /// <summary>
    ///  Gets whether Extended Color BASIC's ROM, or the first half of a Dragon's BASIC, is fitted.
    /// </summary>
    internal bool HasExtendedBasic => _extendedBasic.Length != 0;

    /// <summary>
    ///  Gets Extended Color BASIC's ROM, empty when none is fitted, for the debugger to match against its source.
    /// </summary>
    internal ReadOnlySpan<byte> ExtendedBasicRom => _extendedBasic;

    /// <summary>
    ///  Gets the Micro-SEP 1600's ROM at <c>$F000-$FEFF</c>, empty on any other machine.
    /// </summary>
    internal ReadOnlySpan<byte> HighRom => _highRom;

    /// <summary>
    ///  Gets the 16 KB BASIC ROM of a Dragon that it starts on, whichever a Dragon 64 has mapped.
    /// </summary>
    internal byte[] DragonBasicRom => _firstBasic is { } first ? [.. first.Low, .. first.High] : [.. _extendedBasic, .. _colorBasic];

    /// <summary>
    ///  Gets a Dragon 64's second BASIC ROM, for its 64K mode, or null when there is none.
    /// </summary>
    internal byte[]? DragonBasic64Rom => _secondBasic is { } second ? [.. second.Low, .. second.High] : null;

    /// <summary>
    ///  Gets the CoCo 3's 32 KB ROM, empty on a CoCo 1 or 2, for the debugger to match against its source.
    /// </summary>
    internal ReadOnlySpan<byte> Coco3Rom => _rom3;

    /// <summary>
    ///  Gets the VDG's mode bits as PIA 1's port B drives them: CSS in bit 3, GM0-GM2 in bits 4-6 and A/G in bit 7.
    /// </summary>
    public byte VideoMode => (byte)(Pia1.PortBOutput & 0xF8);

    /// <summary>
    ///  Gets the 6-bit DAC's value, PIA 1's port A bits 2-7.
    /// </summary>
    public int DacValue => Pia1.PortAOutput >> 2;

    /// <summary>
    ///  Gets whether the cassette motor relay is closed (PIA 1's CA2).
    /// </summary>
    public bool CassetteMotor => Pia1.CA2Output;

    /// <summary>
    ///  Gets whether either PIA 0 output, a Dragon 64's ACIA, or on a CoCo 3 the GIME, asks for an IRQ.
    /// </summary>
    public bool InterruptRequested =>
        Pia0.InterruptA
            || Pia0.InterruptB
            || Gime is { InterruptRequested: true }
            || _dragonSerial is { Interrupt: true };

    /// <summary>
    ///  Gets whether either PIA 1 output, or on a CoCo 3 the GIME, asks for an FIRQ.
    /// </summary>
    public bool FastInterruptRequested =>
        Pia1.InterruptA || Pia1.InterruptB || Gime is { FastInterruptRequested: true };

    /// <summary>
    ///  Gets whether a pak in the cartridge port, or in any of a Multi-Pak's slots, drives NMI.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Of the paks only the disk controller drives NMI and HALT, and a Multi-Pak holds at most one.
    ///  </para>
    /// </remarks>
    public bool NonMaskableInterruptRequested =>
        (_diskPakInPort ?? _multiPakInPort?.DiskController) is { NonMaskableInterrupt: true };

    /// <summary>
    ///  Gets whether a pak in the cartridge port, or in any of a Multi-Pak's slots, drives HALT.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Of the paks only the disk controller drives NMI and HALT, and a Multi-Pak holds at most one.
    ///  </para>
    /// </remarks>
    public bool HaltRequested => (_diskPakInPort ?? _multiPakInPort?.DiskController) is { Halt: true };

    /// <summary>
    ///  Gets the time units the last access takes at the SAM's rate: 2 at the slow rate, 1 at the fast rate, and in
    ///  the address-dependent rate 2 for RAM and PIA 0 and 1 elsewhere.
    /// </summary>
    /// <returns>The units.</returns>
    /// <remarks>
    ///  <para>
    ///   The access is the one <see cref="Read"/> or <see cref="Write"/> noted since <see cref="BeginCycle"/>; a
    ///   cycle with neither is a dead cycle, which runs fast.
    ///  </para>
    /// </remarks>
    internal int CycleUnits() => Sam.Rate switch
    {
        _ when Gime is not null => Sam.Rate == 0 ? CocoTiming.UnitsPerSlowCycle : 1,
        0 => CocoTiming.UnitsPerSlowCycle,
        1 => _slowAccess ? CocoTiming.UnitsPerSlowCycle : 1,
        _ => 1
    };

    /// <summary>
    ///  Starts a CPU cycle, which has made no access yet.
    /// </summary>
    internal void BeginCycle() => _slowAccess = false;

    // The end of the I/O the cartridge port sees on a CoCo 1 or 2: the SAM leaves $FF40-$FFBF to it, and a Multi-Pak's
    // data buffer passes $FF40-$FF9F, its slot-select register's two addresses among them.
    private const ushort PortIoEnd = 0xFFA0;

    // Whether ReadHigh and writes above $8000 reach RAM: the all-RAM map with 64K.
    private bool HighRam => Sam.MapType1 && Sam.MemorySize >= 2;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        // RAM and PIA 0 stay slow in the address-dependent rate.
        if (Gime is not null) { return ReadCoco3(address); }
        if (address < 0x8000)
        {
            _slowAccess = true;
            return _ram[LowRam(address)];
        }

        if (address < 0xFF00)
        {
            _slowAccess = HighRam;
            return ReadHigh(address);
        }

        _slowAccess = address < 0xFF20;
        return address switch
        {
            < 0xFF40 when _dragonSerial is not null && (address & 4) != 0 =>
                address < 0xFF20 ? _dragonSerial.Acia.Read(address) : _floating,
            < 0xFF20 => ReadPia0(address),
            < 0xFF40 => Pia1.Read(address & 3),
            < PortIoEnd => CartridgePort?.Read(address, IsScs(address), _floating) ?? _floating,
            < 0xFFE0 => _floating,
            _ => _colorBasic[0x1FE0 + (address & 0x1F)]
        };
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (Gime is not null)
        {
            WriteCoco3(address, value);
            return;
        }

        if (address < 0x8000)
        {
            _slowAccess = true;
            _ram[LowRam(address)] = value;
            return;
        }

        if (address < 0xFF00)
        {
            bool highRam = HighRam;
            _slowAccess = highRam;
            if (highRam) { _ram[address & _ramMask] = value; }
            return;
        }

        _slowAccess = address < 0xFF20;
        if (_dragonSerial is not null && address < 0xFF40 && (address & 4) != 0)
        {
            if (address < 0xFF20) { _dragonSerial.Acia.Write(address, value); }
        }
        else if (address < 0xFF20)
        {
            Pia0.Write(address & 3, value);
            RefreshKeyboard(force: true);
        }
        else if (address < 0xFF40)
        {
            Pia1.Write(address & 3, value);
            SelectBasic();
        }
        else if (address < PortIoEnd)
        {
            CartridgePort?.Write(address, value, IsScs(address));
        }
        else if (address is >= 0xFFC0 and < 0xFFE0)
        {
            Sam.Write(address);
        }
    }

    /// <summary>
    ///  Reads what the CPU would see at an address, without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    public byte Peek(ushort address)
    {
        if (Gime is not null) { return PeekCoco3(address); }
        if (address < 0x8000) { return _ram[LowRam(address)]; }
        if (address < 0xFF00) { return ReadHigh(address); }
        return address switch
        {
            < 0xFF40 when _dragonSerial is not null && (address & 4) != 0 =>
                address < 0xFF20 ? _dragonSerial.Acia.Peek(address) : _floating,
            < 0xFF20 => Pia0.Peek(address & 3),
            < 0xFF40 => Pia1.Peek(address & 3),
            < PortIoEnd => CartridgePort?.Peek(address, IsScs(address), _floating) ?? _floating,
            < 0xFFE0 => _floating,
            _ => _colorBasic[0x1FE0 + (address & 0x1F)]
        };
    }

    /// <summary>
    ///  Gets what backs an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public CocoMemoryArea Area(ushort address) => Gime is not null ? AreaCoco3(address) : address switch
    {
        < 0x8000 => CocoMemoryArea.Ram,
        < 0xFF00 when Sam.MapType1 && Sam.MemorySize >= 2 => CocoMemoryArea.Ram,
        < 0xC000 when _dragon => CocoMemoryArea.DragonBasic,
        < 0xA000 => _extendedBasic.Length == 0 ? CocoMemoryArea.None : CocoMemoryArea.ExtendedBasic,
        < 0xC000 => CocoMemoryArea.ColorBasic,
        >= 0xF000 and < 0xFF00 when _highRom is not null => CocoMemoryArea.HighRom,
        < 0xFF00 => CartridgeRom is null ? CocoMemoryArea.None : CocoMemoryArea.Cartridge,
        >= 0xFF20 and < 0xFF40 when _dragonSerial is not null && (address & 4) != 0 => CocoMemoryArea.None,
        < 0xFF40 => CocoMemoryArea.Io,
        < PortIoEnd when PortDecodes(address) => CocoMemoryArea.Io,
        < 0xFFC0 => CocoMemoryArea.None,
        < 0xFFE0 => CocoMemoryArea.Io,
        _ => _dragon ? CocoMemoryArea.DragonBasic : CocoMemoryArea.ColorBasic
    };

    /// <summary>
    ///  Reads RAM through the SAM's video address counter, which the memory size masks.
    /// </summary>
    /// <param name="counter">The counter's address.</param>
    /// <returns>The byte.</returns>
    internal byte VideoRead(int counter)
    {
        int address = Sam.MemorySize switch
        {
            0 => counter & 0x0FFF,
            1 => counter & 0x3FFF,
            _ => counter & 0xFFFF
        };

        return _ram[address & _ramMask];
    }

    /// <summary>
    ///  Advances the video and keyboard and passes the sync lines to PIA 0.
    /// </summary>
    /// <param name="units">The cycle's time units.</param>
    internal void Tick(int units)
    {
        TimeUnits += (ulong)units;
        if (_video3 is not null)
        {
            _video3.Tick(units);
            Pia0.CA1 = _video3.HorizontalSync;
            Pia0.CB1 = _video3.FieldSync;
        }
        else if (_video is not null)
        {
            _video.Tick(units);
            Pia0.CA1 = _video.HorizontalSync;
            Pia0.CB1 = _video.FieldSync;
        }

        Keyboard.Tick();
        RefreshKeyboard(force: false);
        Cassette.Tick(units, CassetteMotor, DacValue);
        Pia1.PortAInput = (byte)(Cassette.Input ? 0xFF : 0xFE);

        if (_serialPort is not null)
        {
            // The serial input reaches the GIME too, which interrupts as it falls, at a start bit.
            if (_serialPort.Tick(TimeUnits, (Pia1.PortAOutput & 0x02) != 0)) { Gime?.Raise(CocoGime.SerialInterrupt); }
        }
        else if (Printer is not null)
        {
            bool strobe = (Pia1.PortAOutput & Pia1.PortADirection & 0x02) != 0;
            Pia1.CA1 = Printer.Tick(units, strobe, Pia0.PortBOutput);
            _dragonSerial?.Tick(units);
        }

        // A ROM pack that starts itself ties CART to the Q clock, so CB1 sees an edge every cycle. The RS-232 Pak's
        // pull-up holds CART high and its ACIA's IRQ, active low, pulls it down while it interrupts, as the pak's
        // schematic has it. (MAME's coco_rs232 drives CART high.) A Multi-Pak passes the CTS slot's CART alone. CART
        // nothing drives stays where it was. The GIME's cartridge interrupt is raised on each of Q's rises, and as the
        // pak's CART falls.
        //
        // The pak in the port is clocked through its own sealed type, which Native AOT calls directly and can inline;
        // the virtual calls through CocoPak that the Multi-Pak brought cost the CoCo 2 with the RS-232 Pak a fifth of
        // its speed (docs/CoreOptimization.md). A Multi-Pak still clocks its slots' paks virtually. A pak of a
        // kind missing here would not be clocked: CocoPak's five sealed kinds are all there are.
        _q = !_q;
        if (_cartridgePort is not null)
        {
            bool? cart = null;
            if (_rs232InPort is { } rs232)
            {
                rs232.Tick(units);
                cart = rs232.Cart(_q);
            }
            else if (_diskControllerInPort is { } disk)
            {
                disk.Tick(units);
                cart = disk.Cart(_q);
            }
            else if (_packInPort is { } pack)
            {
                pack.Tick(units);
                cart = pack.Cart(_q);
            }
            else if (_multiPakInPort is { } multiPak)
            {
                multiPak.Tick(units);
                cart = multiPak.Cart(_q);
            }
            else if (_dragonDiskInPort is { } dragonDisk)
            {
                // Its DRQ drives CART.
                dragonDisk.Tick(units);
                cart = dragonDisk.Cart(_q);
            }

            if (cart is { } level && level != Pia1.CB1) { ChangeCart(level); }
        }

        Audio.Tick(units, Audio.Listening ? SoundLevel : 0);
    }

    // CART as a pak drives it to a new level, reaching PIA 1's CB1; the GIME's cartridge interrupt as it falls, or on
    // each of Q's rises for a ROM pack that starts itself.
    private void ChangeCart(bool cart)
    {
        Pia1.CB1 = cart;
        bool qDriven = CartridgeRom is { Autostart: true };
        if (cart == qDriven) { Gime?.Raise(CocoGime.CartridgeInterrupt); }
    }

    /// <summary>
    ///  Resets the SAM and PIAs, as the RESET button does; RAM is kept.
    /// </summary>
    internal void Reset()
    {
        // RESET reaches the cartridge port: it clears the RS-232 Pak's ACIA, which lets CART rise to the pak's pull-up
        // on the next cycle, after PIA 1's reset has selected CB1's falling edge, so the rise sets no flag; it stops
        // the disk controller's motors; and it hands a Multi-Pak's selection back to its switch.
        CartridgePort?.Reset();

        Sam.Reset();
        Pia0.Reset();
        Pia1.Reset();
        _dragonSerial?.Reset();
        SelectBasic();
        Gime?.Reset();
        _video?.Reset();
        _video3?.Reset();
        UpdatePia1Inputs();
        RefreshKeyboard(force: true);
    }

    // $0000-$7FFF through the SAM: the memory size masks the address, P1 picks the upper half of 64 KB in map type
    // 0, and smaller RAM repeats.
    private int LowRam(ushort address)
    {
        int physical = Sam.MemorySize switch
        {
            0 => address & 0x0FFF,
            1 => address & 0x3FFF,
            _ => Sam.Page1 && !Sam.MapType1 ? address | 0x8000 : address
        };

        return physical & _ramMask;
    }

    private byte ReadHigh(ushort address)
    {
        if (Sam.MapType1 && Sam.MemorySize >= 2) { return _ram[address & _ramMask]; }
        if (address < 0xA000) { return _extendedBasic.Length == 0 ? _floating : _extendedBasic[address - 0x8000]; }
        if (address < 0xC000) { return _colorBasic[address - 0xA000]; }
        if (address >= 0xF000 && _highRom is not null) { return _highRom[address - 0xF000]; }
        return CartridgeRom is { } cartridge ? cartridge.Read(address - 0xC000) : _floating;
    }

    // Maps the ROM a Dragon 64's PIA 1 selects with PB2: low the second, and high, or not an output yet, the first. The
    // vectors and what an open bus reads come from the ROM that is mapped.
    private void SelectBasic()
    {
        if (((Pia1.PortBOutput & 0x04) == 0 ? _secondBasic : _firstBasic) is not { } basic) { return; }
        (_extendedBasic, _colorBasic) = basic;
        _floating = _colorBasic[0x1FFF];
    }

    private void ThrowIfNotTaken(CocoPak? pak)
    {
        if (pak is null or CocoCartridge) { return; }
        if (_dragon && pak is not CocoDiskPak)
        {
            throw new ArgumentException("Of the Color Computer's paks, a Dragon takes only ROM packs and disk controllers.");
        }

        if (!_dragon && pak is DragonDiskController)
        {
            throw new ArgumentException("The Dragon's disk controller goes in a Dragon.");
        }

        if (pak is CocoDiskPak disk && disk.TimeRate != Configuration.Board.TimeRate)
        {
            throw new ArgumentException("The disk controller was made for another machine's clock.");
        }
    }

    // The pak of a kind in the port, or in a Multi-Pak's slots, the first of several.
    private T? Find<T>()
        where T : CocoPak
    {
        switch (CartridgePort)
        {
            case T pak:
                return pak;
            case CocoMultiPak multiPak:
                foreach (CocoPak? pak in multiPak.Slots)
                {
                    if (pak is T found) { return found; }
                }

                break;
        }

        return null;
    }

    // Puts a pak in place of another of its kind: where that one is, or in a Multi-Pak's slot for its kind, or the
    // first free one; without a Multi-Pak, only into an empty port or in place of the pak there.
    private void Replace(CocoPak? current, CocoPak? replacement, int preferredSlot)
    {
        if (ReferenceEquals(current, replacement)) { return; }
        ThrowIfNotTaken(replacement);
        if (CartridgePort is CocoMultiPak multiPak)
        {
            int slot = current is null ? 0 : multiPak.SlotOf(current);
            if (slot == 0)
            {
                if (replacement is null) { return; }
                slot = multiPak.Slots[preferredSlot - 1] is null ? preferredSlot : FreeSlot(multiPak);
            }

            multiPak.Fit(slot, replacement);
            return;
        }

        if (CartridgePort is null || ReferenceEquals(CartridgePort, current))
        {
            CartridgePort = replacement;
            return;
        }

        if (replacement is not null)
        {
            throw new InvalidOperationException(
                "The cartridge port has another pak in it; a Multi-Pak (CartridgePort) holds more than one.");
        }
    }

    private static int FreeSlot(CocoMultiPak multiPak)
    {
        for (int slot = 1; slot <= CocoMultiPak.SlotCount; slot++)
        {
            if (multiPak.Slots[slot - 1] is null) { return slot; }
        }

        throw new InvalidOperationException("The Multi-Pak's four slots are full.");
    }

    // SCS selects the cartridge port's $FF40-$FF5F.
    private static bool IsScs(ushort address) => address is >= 0xFF40 and < 0xFF60;

    // Whether a pak in the port answers an I/O address.
    private bool PortDecodes(ushort address) => CartridgePort?.Peek(address, IsScs(address), _floating) is not null;

    private byte ReadPia0(ushort address)
    {
        RefreshKeyboard(force: true);
        return Pia0.Read(address & 3);
    }

    // The keyboard matrix connects port B's column strobes to port A's row inputs, and back for a reverse scan; the
    // joystick buttons pull rows low too, and PA7 reads the comparator.
    private void RefreshKeyboard(bool force)
    {
        // A joystick button pulls a row low as a key does, so a change of either rescans.
        byte buttons = Joysticks.Buttons;
        if (!force && _keyboardVersion == Keyboard.Version && _keyboardButtons == buttons) { return; }
        _keyboardVersion = Keyboard.Version;
        _keyboardButtons = buttons;
        Keyboard.Scan(Pia0.PortBOutput, (byte)(Pia0.PortAOutput & ~buttons), out byte rows, out byte columns);
        bool comparator = Joysticks.Axis(MultiplexerSelection) >= DacValue;
        byte input = (byte)(rows & ~buttons & 0x7F);

        // The GIME sees the seven rows as one line, low while any row is, and its keyboard interrupt fires as that
        // line falls: a key in a strobed column, or a joystick button, going down while no other row is low. MAME
        // instead fires as the first key or button goes down and as the last comes up, whatever port B strobes.
        if (Gime is not null && (Pia0.PortAInput & 0x7F) == 0x7F && input != 0x7F)
        {
            Gime.Raise(CocoGime.KeyboardInterrupt);
        }

        Pia0.PortAInput = (byte)((comparator ? 0x80 : 0) | input);
        Pia0.PortBInput = columns;
    }

    // PB0 reads the serial port's input, or the busy line of a Dragon's printer, which is 1 for busy. RAMSZ (PIA 1
    // PB2) is strapped for the RAM chips: low for 4 KB chips, high for 16 KB, and PIA 0's PB6 for 64 KB chips, which
    // Color BASIC reads to choose the SAM's memory size. The Dragon 32's is low for anything over 16 KB, and a Dragon
    // 64's is its ROM select, pulled high.
    private void UpdatePia1Inputs()
    {
        bool sense = _ramStrap ?? (Pia0.PortBOutput & 0x40) != 0;
        bool level = _serialPort?.Input ?? (Printer?.IsBusy == true);
        Pia1.PortBInput = (byte)((sense ? 0xFF : 0xFB) & (level ? 0xFF : 0xFE));
    }

    /// <summary>
    ///  Updates inputs that follow other outputs; called after each CPU cycle.
    /// </summary>
    internal void AfterCycle() => UpdatePia1Inputs();
}
