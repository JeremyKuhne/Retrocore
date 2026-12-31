// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  The CPC's memory and I/O.
/// </summary>
/// <remarks>
///  <para>
///   The ports are the <i>CPC 464/664/6128 Firmware</i> manual's (SOFT 968, Appendix XII), and what each decodes is on
///   the circuit diagrams in the <i>CPC464 Service Manual</i> and the <i>CPC6128 Service Manual</i>. Each device looks
///   at one address line or two that are 0, so a port can reach several: A15 the gate array, whose A14 must be 1, A14
///   the 6845, A13 the upper ROM's number, A12 the printer, A11 the 8255, and A10 with A7 the disk interface. A8 and A9
///   choose a register, where A9 is also the 6845's R/W.
///  </para>
///  <para>
///   The ROMs are over the RAM, for reading only: a write goes to the RAM under them. The upper ROM is BASIC unless its
///   number is that of one that is fitted, of which there is only the disk interface's, 7.
///  </para>
///  <para>
///   A 6128 has a second 64K and a PAL that takes the gate array's bytes with bits 6 and 7 set: bits 0 to 2 choose
///   which 16K blocks the Z80 sees where.
///  </para>
///  <para>
///   The 8255's port A is the sound chip's data bus, and bits 6 and 7 of port C are its BC1 and BDIR. Port C's bits 0
///   to 3 are the keyboard's row, which the sound chip's port A reads, bit 4 is the cassette's motor and bit 5 what it
///   records. Port B reads the vertical sync in bit 0, the links in bits 1 to 4, <c>/EXP</c> in bit 5, the printer's
///   <c>BUSY</c> in bit 6 and the cassette in bit 7.
///  </para>
/// </remarks>
public sealed class CpcBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  The size of a block of memory.
    /// </summary>
    public const int BlockSize = 0x4000;

    /// <summary>
    ///  The Z80's clock in hertz: a quarter of the 16 MHz crystal.
    /// </summary>
    internal const int ClockHertz = 4_000_000;

    /// <summary>
    ///  The disk interface's ROM's number.
    /// </summary>
    internal const byte DiskRomNumber = 7;

    private const byte OpenBus = 0xFF;

    // The T-states of a microsecond, and the one in which WAIT is let go: the second, so that a fetch that starts with
    // the microsecond doesn't wait.
    private const int Phases = 4;
    private const int FreePhase = 1;

    // Port B's bits. The links are the maker's name, all open for Amstrad, and 50 Hz.
    private const byte VerticalSync = 0x01;
    private const byte AmstradLinks = 0x0E;
    private const byte FiftyHertz = 0x10;
    private const byte NoExpansion = 0x20;
    private const byte PrinterBusy = 0x40;
    private const byte TapeRead = 0x80;

    // Port C's bits. The two highest are the sound chip's BDIR and BC1.
    private const byte KeyboardRow = 0x0F;
    private const byte TapeMotor = 0x10;
    private const byte TapeWrite = 0x20;

    // What port C reads before the firmware makes it an output: nothing drives it, and the transistor that switches the
    // cassette's motor has no pull-up on the CPC464 Service Manual's diagram, so it is off.
    private const byte UndrivenPortC = 0xFF & ~(TapeMotor | TapeWrite);

    // What BDIR and BC1 tell the sound chip, BC2 being high.
    private const int ChipReads = 1;
    private const int ChipWrites = 2;
    private const int ChipLatches = 3;

    private const byte PrinterStrobe = 0x80;

    // The 3-inch drive: one side of 40 tracks, and two more that its head reaches.
    private static readonly Upd765DriveKind s_driveKind = new(
        LastCylinder: 41,
        Sides: 1,
        HasHighDensity: false,
        IsProtectedWhenEmpty: true);

    // The blocks at $0000, $4000, $8000 and $C000 in a 6128's eight arrangements (SOFT 968, Appendix XII.E).
    private static readonly int[][] s_arrangements =
    [
        [0, 1, 2, 3], [0, 1, 2, 7], [4, 5, 6, 7], [0, 3, 2, 7], [0, 4, 2, 3], [0, 5, 2, 3], [0, 6, 2, 3], [0, 7, 2, 3]
    ];

    private readonly byte[] _ram;
    private readonly byte[] _firmware;
    private readonly byte[] _basic;
    private readonly byte[]? _disk;
    private int[] _blocks = s_arrangements[0];
    private byte[] _upperRom;
    private int _chipFunction;
    private byte _chipData;
    private byte _printer;
    private int _phase;

    // The port and the byte of an output that the gate array and the 6845 have taken before its end, or none.
    private (ushort Port, byte Value)? _begunOut;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">The ROMs.</param>
    internal CpcBus(CpcModel model, CpcRoms roms)
    {
        _ram = new byte[(model == CpcModel.Cpc6128 ? 8 : 4) * BlockSize];
        _firmware = roms.Firmware.ToArray();
        _basic = roms.Basic.ToArray();
        _upperRom = _basic;
        Video = new(_ram);
        Typing = new(Keyboard);
        PrinterPort = new(ClockHertz, "port $EFxx");
        CassetteDrive = new(Cassette, isBuiltIn: model == CpcModel.Cpc464);
        if (roms.Disk.Length == 0) { return; }
        _disk = roms.Disk.ToArray();

        // The controller's US0 output selects one of two drives and US1 goes nowhere, READY is the drive's, and WP/TS
        // has only its write protection. The diagrams have TC joined to the reset line, and INT and DRQ to nothing.
        Disks = new(ClockHertz, s_driveKind, s_driveKind)
        {
            UnitSelectMask = 1,
            IsReadyWired = true,
            IsTwoSideProtection = true
        };

        Drives =
        [
            new(Disks, 0, DriveInfo("A", "3-inch floppy drive")) { DskFormat = CpcDskFormat.Name },
            new(Disks, 1, DriveInfo("B", "Second 3-inch floppy drive")) { DskFormat = CpcDskFormat.Name }
        ];
    }

    private static DeviceInfo DriveInfo(string letter, string description) => new()
    {
        Name = $"Drive {letter}",
        ShortName = letter,
        Description = description,
        Controller = "µPD765A",
        Formats = ["dsk", "ipf", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["dsk", "imd", "dmk", "hfe"],
        Operations = MediaOperations.Insert
            | MediaOperations.Eject
            | MediaOperations.WriteProtect
            | MediaOperations.Save,
        FloppySize = FloppySize.Inch3,
        Tracks = 40,
        Sides = 1
    };

    /// <summary>
    ///  Gets the gate array and the 6845.
    /// </summary>
    public CpcVideo Video { get; }

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public CpcAudio Audio { get; } = new();

    /// <summary>
    ///  Gets the 8255.
    /// </summary>
    public Ppi8255 Ppi { get; } = new() { PortCInput = UndrivenPortC };

    /// <summary>
    ///  Gets the keyboard and the joysticks.
    /// </summary>
    public CpcKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the characters being typed on the keyboard.
    /// </summary>
    public CpcTyping Typing { get; }

    /// <summary>
    ///  Gets the printer port.
    /// </summary>
    public ParallelPort PrinterPort { get; }

    /// <summary>
    ///  Gets the disk controller and drives, or null without a disk interface.
    /// </summary>
    public Upd765FloppyDrives? Disks { get; }

    /// <summary>
    ///  Gets drives A and B, or none without a disk interface.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; } = [];

    /// <summary>
    ///  Gets the RAM, 64K or a 6128's 128K, in blocks of 16K.
    /// </summary>
    public Span<byte> Ram
    {
        get
        {
            Video.CatchUp();
            return _ram;
        }
    }

    /// <summary>
    ///  Gets the firmware's ROM, whether or not the Z80 sees it.
    /// </summary>
    public ReadOnlySpan<byte> FirmwareRom => _firmware;

    /// <summary>
    ///  Gets BASIC's ROM, whether or not the Z80 sees it.
    /// </summary>
    public ReadOnlySpan<byte> BasicRom => _basic;

    /// <summary>
    ///  Gets the disk interface's ROM, whether or not the Z80 sees it, or nothing without the interface.
    /// </summary>
    public ReadOnlySpan<byte> DiskRom => _disk;

    /// <summary>
    ///  Gets whether BASIC's is the upper ROM that is selected, whether or not it is switched on.
    /// </summary>
    public bool IsBasicSelected => _upperRom == _basic;

    /// <summary>
    ///  Gets the upper ROM's number as last written.
    /// </summary>
    public byte UpperRomNumber { get; private set; }

    /// <summary>
    ///  Gets which of its eight arrangements of blocks a 6128's RAM is in, or 0.
    /// </summary>
    public int Arrangement { get; private set; }

    /// <summary>
    ///  Gets whether the cassette's motor is on.
    /// </summary>
    public bool IsTapeMotorOn => (Ppi.PortC & TapeMotor) != 0;

    /// <summary>
    ///  Gets the level the cassette records.
    /// </summary>
    public bool TapeOutput => (Ppi.PortC & TapeWrite) != 0;

    /// <summary>
    ///  Gets the cassette recorder.
    /// </summary>
    public CpcCassette Cassette { get; } = new();

    /// <summary>
    ///  Gets the cassette recorder as a device.
    /// </summary>
    public CpcCassetteDrive CassetteDrive { get; }

    /// <summary>
    ///  Gets the block of RAM at an address, under a ROM if one is there.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The block, 0 to 7.</returns>
    public int BlockAt(ushort address) => _blocks[address >> 14];

    /// <summary>
    ///  Gets what a read of an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public CpcMemoryArea AreaAt(ushort address) => (address >> 14) switch
    {
        0 when Video.IsLowerRomOn => CpcMemoryArea.Firmware,
        3 when Video.IsUpperRomOn => IsBasicSelected ? CpcMemoryArea.Basic : CpcMemoryArea.DiskRom,
        _ => RamAreaAt(address)
    };

    /// <summary>
    ///  Gets what a write to an address reaches, which is always RAM.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public CpcMemoryArea RamAreaAt(ushort address)
    {
        int slot = address >> 14;
        int block = _blocks[slot];
        return block == slot ? CpcMemoryArea.Ram : CpcMemoryArea.Block3 + (block - 3);
    }

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        int slot = address >> 14;
        int offset = address & (BlockSize - 1);
        if (slot == 0 && Video.IsLowerRomOn) { return _firmware[offset]; }
        if (slot == 3 && Video.IsUpperRomOn) { return _upperRom[offset]; }
        return _ram[(_blocks[slot] * BlockSize) | offset];
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        int block = _blocks[address >> 14];
        Video.CatchUpBeforeWrite(block);
        _ram[(block * BlockSize) | (address & (BlockSize - 1))] = value;
    }

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        byte value = OpenBus;
        if ((port & 0x4200) == 0x0200) { value &= Video.Crtc.Read(port >> 8); }
        if ((port & 0x0800) == 0) { value &= ReadPpi(port >> 8); }
        if ((port & 0x0580) == 0x0100 && Disks is { } disks)
        {
            value &= (port & 1) == 0 ? disks.Controller.ReadStatus() : disks.Controller.ReadData();
        }

        return value;
    }

    /// <summary>
    ///  Takes what the Z80 has started to write to a port, for the gate array and the 6845, whose registers follow the
    ///  data as soon as <c>IORQ</c> and <c>WR</c> are low: they don't wait for the end of the cycle, which the gate
    ///  array's <c>WAIT</c> can put off by almost a microsecond.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="value">The byte.</param>
    internal void BeginOut(ushort port, byte value)
    {
        // The Z80 holds the byte there for as long as it waits.
        if (_begunOut is not null) { return; }
        _begunOut = (port, value);
        TakeOut(port, value);
    }

    private void TakeOut(ushort port, byte value)
    {
        if ((port & 0xC000) == 0x4000)
        {
            Video.Write(value);
            if (value >= 0xC0 && _ram.Length > 4 * BlockSize)
            {
                Arrangement = value & 7;
                _blocks = s_arrangements[Arrangement];
            }
        }

        if ((port & 0x4200) == 0)
        {
            Video.WriteCrtc(port >> 8, value, _phase == 0 ? CpcBeam.BlackDot : CpcBeam.LateBlackDot);
        }
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        if (_begunOut == (port, value))
        {
            _begunOut = null;
        }
        else
        {
            TakeOut(port, value);
        }

        if ((port & 0x2000) == 0) { SelectUpperRom(value); }
        if ((port & 0x1000) == 0) { WritePrinter(value); }
        if ((port & 0x0800) == 0)
        {
            Ppi.Write(port >> 8, value);
            DriveChip();
        }

        if ((port & 0x0480) == 0 && Disks is { } disks)
        {
            if ((port & 0x0100) == 0) { RunMotors((value & 1) != 0); }
            else if ((port & 1) != 0) { disks.Controller.WriteData(value); }
        }
    }

    private byte ReadPpi(int register)
    {
        if (_chipFunction == ChipReads)
        {
            Audio.Chip.PortAInput = Keyboard.Read(Ppi.PortC & KeyboardRow);
            Ppi.PortAInput = Audio.Chip.Read();
        }
        else
        {
            Ppi.PortAInput = OpenBus;
        }

        int inputs = AmstradLinks | FiftyHertz;
        if (Video.VerticalSync) { inputs |= VerticalSync; }
        if (Disks is null) { inputs |= NoExpansion; }

        // BUSY has a pull-up (NR101 on the CPC6128 Service Manual's diagram), so without a printer it reads as 1, and
        // PRINT #8 waits for one.
        if (!PrinterPort.IsAttached || PrinterPort.Lines.HasFlag(PrinterLines.Busy)) { inputs |= PrinterBusy; }
        if (Cassette.Input) { inputs |= TapeRead; }
        Ppi.PortBInput = (byte)inputs;
        return Ppi.Read(register);
    }

    // Gives the sound chip what port C tells it to do with what is on port A, if either has changed.
    private void DriveChip()
    {
        int function = Ppi.PortC >> 6;
        byte data = Ppi.PortA;
        if (function == _chipFunction && data == _chipData) { return; }
        _chipFunction = function;
        _chipData = data;
        if (function == ChipLatches) { Audio.Chip.LatchAddress(data); }
        else if (function == ChipWrites) { Audio.Chip.Write(data); }
    }

    private void SelectUpperRom(byte number)
    {
        UpperRomNumber = number;
        _upperRom = number == DiskRomNumber && _disk is not null ? _disk : _basic;
    }

    // Bits 0 to 6 are the character, whose eighth bit is always 0, and bit 7 is /STROBE inverted.
    private void WritePrinter(byte value)
    {
        if ((~_printer & value & PrinterStrobe) != 0) { PrinterPort.Strobe((byte)(value & 0x7F)); }
        _printer = value;
    }

    private void RunMotors(bool on)
    {
        for (int drive = 0; drive < Disks?.DriveCount; drive++) { Disks.SetMotor(drive, on); }
    }

    /// <summary>
    ///  Resets what the reset line reaches; the RAM keeps what it holds, and the drives' motors go on as they were (SOFT
    ///  968, Appendix XII, "Motor Control").
    /// </summary>
    internal void Reset()
    {
        _begunOut = null;
        Video.Reset();
        Ppi.Reset();
        Audio.Chip.Reset();
        _chipFunction = 0;
        _chipData = OpenBus;
        _printer = 0;
        SelectUpperRom(0);
        Arrangement = 0;
        _blocks = s_arrangements[0];
        if (Disks is not { } disks) { return; }
        disks.Controller.ResetLine = true;
        disks.Controller.ResetLine = false;
    }

    /// <summary>
    ///  Gets whether the gate array holds WAIT in the T-state that runs next: it lets the Z80 use the memory and the
    ///  ports in one T-state of every four.
    /// </summary>
    internal bool HoldsWait => _phase != FreePhase;

    /// <summary>
    ///  Runs one T-state of everything but the Z80.
    /// </summary>
    internal void Tick()
    {
        if (++_phase == Phases)
        {
            _phase = 0;
            Video.Advance();
            Audio.Advance(tape: Cassette.IsMoving && Cassette.Input);
        }

        if (Cassette.Mode != TapeMode.Stopped) { Cassette.Tick(IsTapeMotorOn, TapeOutput); }
        if (Typing.IsActive) { Typing.Tick(); }
        if (!PrinterPort.IsIdle) { PrinterPort.Advance(1); }
        Disks?.Controller.Advance(1);
    }
}
