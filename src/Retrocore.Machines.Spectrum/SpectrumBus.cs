// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum's memory and I/O.
/// </summary>
/// <remarks>
///  <para>
///   The ROM is at <c>$0000</c>, the 16K of RAM that the ULA shares at <c>$4000</c>, and the 48K machine's other 32K at
///   <c>$8000</c> (<i>Servicing Manual for ZX Spectrum</i>, 4). The RAM is numbered here as the Spectrum 128 numbers
///   its pages, so the 48K machine has pages 5, 2 and 0.
///  </para>
///  <para>
///   A 128 has eight pages of RAM and two ROMs. Its bank register has the page at <c>$C000</c> in bits 0 to 2, the
///   page the ULA shows, 5 or 7, in bit 3 and the ROM in bit 4; bit 5 stops it changing until a reset clears it. It
///   answers ports with A1 and A15 clear, and it is clocked by reads too, which put in it what is on the bus. The sound
///   chip answers those with A1 clear and A15 set: with A14 set a write chooses a register and a read reads it, and
///   with A14 clear a write writes it (<i>Servicing Manual for Spectrum 128</i>, 4 and 5.6).
///  </para>
///  <para>
///   The manual has pages 4 to 7 as those the ULA shares (4.2). On the machine they are the odd ones
///   (<i>128K ZX Spectrum Technical Information</i>, comp.sys.sinclair FAQ).
///  </para>
///  <para>
///   A +2A and +3 have a second bank register, at ports with A1 and A13 to A15 clear and A12 set, such as <c>$1FFD</c>.
///   Its bit 0 puts RAM in all of the Z80's space, in one of four arrangements by bits 1 and 2; with it clear, bit 2 is
///   the high bit of the ROM's number. Bit 3 runs the drives' motors and bit 4 is the printer's strobe. The first
///   register needs A14 set here, and neither is clocked by reads. The pages that the gate array shares are 4 to 7. With
///   A12 to A15 at 0 a port is the printer's: written, the character, and read, <c>BUSY</c> in bit 0. At 2 and 3 are the
///   +3's µPD765's status and data (the FAQ; <i>Spectrum +3</i>'s manual, chapter 8, parts 23, 24 and 30).
///   The circuit diagram in the <i>Spectrum +3 Service Manual</i> has the controller's TC input grounded and its INT
///   output not joined to the Z80.
///  </para>
///  <para>
///   The ULA answers every port whose address has A0 clear (5.4.2). Written: bits 0 to 2 are the border's colour, bit 3
///   the tape output and bit 4 the loudspeaker. Read: bits 0 to 4 are the keys of the half-rows that A8 to A15 select
///   and bit 6 the tape input (<i>ZX Spectrum BASIC Programming</i>, chapter 23); bits 5 and 7 are 1. A Kempston
///   interface answers instead where A5 to A7 are clear. A port nothing answers has what the ULA's reads leave on the
///   bus (<see cref="SpectrumUla.ReadFloatingBus"/>). A +2A or +3 has <c>$FF</c> there, but its printer's port has the
///   last byte in the gate array's RAM (<see cref="SpectrumUla.ReadLatch"/>) in bits 1 to 7 until the bank registers
///   are locked (<i>+2A/+3 Floating Bus Test</i>, redcode's ZXSpectrum wiki).
///  </para>
/// </remarks>
public sealed class SpectrumBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  The size of a page of memory.
    /// </summary>
    public const int PageSize = 0x4000;

    private const byte OpenBus = 0xFF;

    /// <summary>
    ///  What a 128's bank register has for 48K BASIC: page 0, the second ROM, and the lock.
    /// </summary>
    internal const byte BasicBank = SecondRom | Locked;

    /// <summary>
    ///  What a +2A's or +3's second bank register has for 48K BASIC, whose ROM is the last of the four.
    /// </summary>
    internal const byte BasicSecondBank = HighRoms;

    // The bank register's bits.
    private const byte PageBits = 0x07;
    private const byte SecondScreen = 0x08;
    private const byte SecondRom = 0x10;
    private const byte Locked = 0x20;

    // The second bank register's bits. In all RAM, bits 1 and 2 choose the pages.
    private const byte AllRam = 0x01;
    private const byte HighRoms = 0x04;
    private const byte MemoryBits = 0x07;
    private const byte Motor = 0x08;
    private const byte Strobe = 0x10;

    // The +2A's and +3's ports, by A12 to A15 and A1.
    private const int PrinterDataPort = 0x0000;
    private const int SecondBankPort = 0x1000;
    private const int DiskStatusPort = 0x2000;
    private const int DiskDataPort = 0x3000;

    // The address line that is low for a ZX Printer.
    private const int NotZxPrinter = 0x0004;

    // The printer's BUSY where the port reads it.
    private const byte PrinterBusy = 0x01;

    private const int NoPage = -1;

    // Hitachi's 3-inch drive: one side of 40 tracks, and two more that its head reaches.
    private static readonly Upd765DriveKind s_driveKind = new(
        LastCylinder: 41,
        Sides: 1,
        HasHighDensity: false,
        IsProtectedWhenEmpty: true);

    // The keys that joysticks press, for left, right, down, up and fire.
    private static readonly SpectrumKey[] s_firstSinclair =
        [SpectrumKey.D6, SpectrumKey.D7, SpectrumKey.D8, SpectrumKey.D9, SpectrumKey.D0];

    private static readonly SpectrumKey[] s_secondSinclair =
        [SpectrumKey.D1, SpectrumKey.D2, SpectrumKey.D3, SpectrumKey.D4, SpectrumKey.D5];

    private static readonly SpectrumKey[] s_cursor =
        [SpectrumKey.D5, SpectrumKey.D8, SpectrumKey.D6, SpectrumKey.D7, SpectrumKey.D0];

    // The pages at $0000, $4000, $8000 and $C000 in the +2A's and +3's four special arrangements.
    private static readonly int[][] s_special = [[0, 1, 2, 3], [4, 5, 6, 7], [4, 5, 6, 3], [4, 7, 6, 3]];

    private readonly byte[][] _roms;
    private readonly byte[]?[] _pages = new byte[]?[8];

    // What the Z80 sees in each 16K of its space, null where there is nothing, and the RAM's page there, or NoPage.
    private readonly byte[]?[] _map = new byte[]?[4];
    private readonly int[] _slots = [NoPage, 5, 2, 0];

    // Whether the ULA shares each of the four.
    private readonly bool[] _shared = [false, true, false, false];

    // Pages 5 and 7, those the ULA shows.
    private readonly byte[] _screen;
    private readonly byte[] _secondScreen;

    private readonly bool _hasGateArray;

    // The cartridge's ROM since the last reset, or null.
    private byte[]? _cartridge;

    private readonly SpectrumJoystick[] _joysticks = new SpectrumJoystick[2];

    // The printer port's latch.
    private byte _printerData;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">The ROM.</param>
    /// <param name="timing">The timing.</param>
    internal SpectrumBus(SpectrumModel model, SpectrumRoms roms, SpectrumTiming timing)
    {
        Is128 = model >= SpectrumModel.Spectrum128;
        _hasGateArray = timing.HasGateArray;
        int count = _hasGateArray ? 4 : Is128 ? 2 : 1;
        if (roms.Roms.Count != count)
        {
            throw new ArgumentException($"This Spectrum has {count * 16}K of ROM, not {roms.Roms.Count * 16}K.", nameof(roms));
        }

        _roms = [.. roms.Roms.Select(rom => rom.ToArray())];
        ReadOnlySpan<int> pages = model switch
        {
            SpectrumModel.Spectrum16K => [5],
            SpectrumModel.Spectrum48K => [5, 2, 0],
            _ => [0, 1, 2, 3, 4, 5, 6, 7]
        };

        foreach (int page in pages) { _pages[page] = new byte[PageSize]; }
        _screen = _pages[5] = new byte[PageSize];
        _secondScreen = _pages[7] ?? _screen;

        Ula = new(timing, _screen);
        Audio = new(timing, Is128);
        Typing = new(Keyboard, timing.CyclesPerFrame);
        Cassette = new(timing.ClockHertz, () => !Is128 || (BankRegister & Locked) != 0);
        CassetteDrive = new(Cassette);
        if (_hasGateArray) { PrinterPort = new(timing.ClockHertz, "port $0FFD"); }
        if (model == SpectrumModel.Plus3)
        {
            Disks = CreateDrives(timing.ClockHertz);
            Drives =
            [
                new(Disks, 0, DriveInfo("A", "3-inch floppy drive")) { DskFormat = CpcDskFormat.Name },
                new(Disks, 1, DriveInfo("B", "Second 3-inch floppy drive")) { DskFormat = CpcDskFormat.Name }
            ];
        }

        Map();
    }

    // The controller's US0 output selects one of two drives and US1 goes nowhere, READY is the drive's, and WP/TS has only
    // its write protection.
    private static Upd765FloppyDrives CreateDrives(int clockHertz) => new(clockHertz, s_driveKind, s_driveKind)
    {
        UnitSelectMask = 1,
        IsReadyWired = true,
        IsTwoSideProtection = true
    };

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
    ///  Gets whether the machine has a 128's pages of RAM, more ROMs than one and sound chip.
    /// </summary>
    public bool Is128 { get; }

    /// <summary>
    ///  Gets a +2A's or +3's second bank register, at port <c>$1FFD</c>.
    /// </summary>
    public byte SecondBankRegister { get; private set; }

    /// <summary>
    ///  Gets the disk controller and drives, or null but on a +3.
    /// </summary>
    public Upd765FloppyDrives? Disks { get; }

    /// <summary>
    ///  Gets a +3's drives A and B, or none.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; } = [];

    /// <summary>
    ///  Gets the printer port, or null but on a +2A or +3.
    /// </summary>
    public ParallelPort? PrinterPort { get; }

    /// <summary>
    ///  Gets the ZX Printer on the expansion port, or null without one.
    /// </summary>
    public ZxPrinter? ZxPrinter { get; internal set; }

    /// <summary>
    ///  Gets the ZX Interface 1 on the expansion port, or null without one.
    /// </summary>
    public SpectrumInterface1? Interface1 { get; internal set; }

    [MemberNotNullWhen(returnValue: true, nameof(Interface1))]
    private bool HasInterface1Rom => Interface1?.IsPagedIn == true;

    /// <summary>
    ///  Gets whether a ZX Interface 2 works: a +2A's and +3's expansion port hasn't the line its cartridges need.
    /// </summary>
    public bool TakesCartridges => !_hasGateArray;

    /// <summary>
    ///  Gets a 128's bank register: the page at <c>$C000</c>, the one shown, the ROM and whether it is locked.
    /// </summary>
    public byte BankRegister { get; private set; }

    /// <summary>
    ///  Gets the ULA's picture.
    /// </summary>
    public SpectrumUla Ula { get; }

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public SpectrumAudio Audio { get; }

    /// <summary>
    ///  Gets the cassette recorder.
    /// </summary>
    public SpectrumCassette Cassette { get; }

    /// <summary>
    ///  Gets the cassette recorder as a device.
    /// </summary>
    public SpectrumCassetteDrive CassetteDrive { get; }

    /// <summary>
    ///  Gets or sets whether the ULA's port has been read since this was cleared.
    /// </summary>
    internal bool UlaWasRead { get; set; }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public SpectrumKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the characters being typed on the keyboard.
    /// </summary>
    public SpectrumTyping Typing { get; }

    /// <summary>
    ///  Gets the ZX Interface 2's cartridge slot. A cartridge put in or taken out is there from the next reset.
    /// </summary>
    public CartridgeSlot<SpectrumCartridge> CartridgeSlot { get; } = new(
        CartridgeSlotIds.Cartridge,
        new DeviceInfo
        {
            Name = "Cartridge",
            Description = "ZX Interface 2 cartridge slot, 16K of ROM in place of the Spectrum's.",
            Controller = "ZX Interface 2",
            Formats = ["bin", "rom"]
        },
        CartridgeSlotCapabilities.Insert | CartridgeSlotCapabilities.Eject | CartridgeSlotCapabilities.ResetRequired);

    /// <summary>
    ///  Gets or sets what joins the joysticks.
    /// </summary>
    public SpectrumJoystickInterface JoystickInterface
    {
        get;
        set
        {
            SpectrumJoystick first = _joysticks[0];
            SpectrumJoystick second = _joysticks[1];
            SetJoystick(0, SpectrumJoystick.None);
            SetJoystick(1, SpectrumJoystick.None);
            field = value;
            SetJoystick(0, first);
            SetJoystick(1, second);
        }
    }

    /// <summary>
    ///  Gets the ROM, or a 128's ROM 0.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _roms[0];

    /// <summary>
    ///  Gets the ROM with 48K BASIC, the last one.
    /// </summary>
    public ReadOnlySpan<byte> BasicRom => _roms[^1];

    /// <summary>
    ///  Gets one of the machine's ROMs.
    /// </summary>
    /// <param name="number">Its number, from 0 on.</param>
    /// <returns>Its 16K.</returns>
    public ReadOnlySpan<byte> RomImage(int number) => _roms[number];

    /// <summary>
    ///  Gets a page of RAM.
    /// </summary>
    /// <param name="number">The page, 0 to 7.</param>
    /// <returns>Its 16K, or nothing for one the machine hasn't.</returns>
    public Span<byte> Page(int number) => _pages[number];

    /// <summary>
    ///  Gets the page the ULA shows, 5 or a 128's 7.
    /// </summary>
    public int ShownPage => (BankRegister & SecondScreen) != 0 ? 7 : 5;

    /// <summary>
    ///  Gets what was last written to the ULA's port.
    /// </summary>
    public byte UlaOutput { get; private set; }

    /// <summary>
    ///  Sets a joystick's switches.
    /// </summary>
    /// <param name="number">The joystick, 0 or 1; only a Sinclair interface has a second.</param>
    /// <param name="switches">The closed switches.</param>
    public void SetJoystick(int number, SpectrumJoystick switches)
    {
        SpectrumKey[] keys = (JoystickInterface, number) switch
        {
            (SpectrumJoystickInterface.Sinclair, 0) => s_firstSinclair,
            (SpectrumJoystickInterface.Sinclair, 1) => s_secondSinclair,
            (SpectrumJoystickInterface.Cursor, 0) => s_cursor,
            _ => []
        };

        Keyboard.SetJoystick(keys, _joysticks[number], switches);
        _joysticks[number] = switches;
    }

    /// <summary>
    ///  Gets a joystick's closed switches.
    /// </summary>
    /// <param name="number">The joystick, 0 or 1.</param>
    /// <returns>The switches.</returns>
    public SpectrumJoystick Joystick(int number) => _joysticks[number];

    /// <summary>
    ///  Gets what an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public SpectrumMemoryArea AreaAt(ushort address)
    {
        int slot = address >> 14;
        if (_map[slot] is null) { return SpectrumMemoryArea.Empty; }
        int page = _slots[slot];
        if (page != NoPage)
        {
            bool isUsual = (slot, page) is (1, 5) or (2, 2) or (3, 0);
            if (isUsual) { return SpectrumMemoryArea.Ram; }
            return page == 0 ? SpectrumMemoryArea.Page0 : SpectrumMemoryArea.Page1 + (page - 1);
        }

        if (_cartridge is not null) { return SpectrumMemoryArea.Cartridge; }
        if (HasInterface1Rom) { return SpectrumMemoryArea.Interface1; }
        return RomNumber switch
        {
            0 => SpectrumMemoryArea.Rom,
            1 => SpectrumMemoryArea.Rom1,
            2 => SpectrumMemoryArea.Rom2,
            _ => SpectrumMemoryArea.Rom3
        };
    }

    /// <summary>
    ///  Gets the ROM the bank registers choose, from 0.
    /// </summary>
    public int RomNumber => ((BankRegister & SecondRom) != 0 ? 1 : 0) | ((SecondBankRegister & HighRoms) != 0 ? 2 : 0);

    /// <summary>
    ///  Gets whether a +2A or +3 has RAM in all of the Z80's space.
    /// </summary>
    public bool IsAllRam => (SecondBankRegister & AllRam) != 0;

    /// <summary>
    ///  Gets the page of RAM at an address, or -1 for none.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The page.</returns>
    public int PageAt(ushort address) => _slots[address >> 14];

    /// <summary>
    ///  Gets whether an address is in the RAM that the ULA shares.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    public bool IsShared(ushort address) => _shared[address >> 14];

    /// <inheritdoc/>
    public byte Read(ushort address) => _map[address >> 14]?[address & (PageSize - 1)] ?? OpenBus;

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        int slot = address >> 14;
        if (_slots[slot] != NoPage && _map[slot] is { } page) { page[address & (PageSize - 1)] = value; }
    }

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        byte value = Answer(port);
        if (ZxPrinter is { } printer && (port & NotZxPrinter) == 0)
        {
            // Its chip drives its bits, over what floats on the bus and what comes through the ULA's resistors.
            const byte Driven = ZxPrinter.DrivenBits;
            value = (byte)((value & ~Driven) | (printer.Read() & Driven));
        }

        if (Interface1 is { } interface1 && SpectrumInterface1.IsPort(port)) { value = interface1.Read(port, value); }
        if (IsBankPort(port) && !_hasGateArray) { SetBank(value); }
        return value;
    }

    // What a port's read finds on the bus.
    private byte Answer(ushort port)
    {
        // A Kempston interface is there while A5 to A7 are 0 (comp.sys.sinclair FAQ, "Hardware Ports"), and wins over
        // the ULA (the same, "48K ZX Spectrum Technical Information").
        if (JoystickInterface == SpectrumJoystickInterface.Kempston && (port & 0xE0) == 0)
        {
            return (byte)_joysticks[0];
        }

        if ((port & 1) == 0)
        {
            UlaWasRead = true;
            return (byte)(0xA0 | Keyboard.Read((byte)(port >> 8)) | (TapeInput ? 0x40 : 0));
        }

        if (Audio.Chip is { } chip && (port & 0xC002) == 0xC000) { return chip.Read(); }
        if (!_hasGateArray) { return Ula.ReadFloatingBus(IsShared(port)); }
        return (port & 0xF002) switch
        {
            PrinterDataPort when PrinterPort is { } printer => ReadPrinterPort(printer),
            DiskStatusPort when Disks is { } disks => disks.Controller.ReadStatus(),
            DiskDataPort when Disks is { } disks => disks.Controller.ReadData(),
            _ => OpenBus
        };
    }

    private byte ReadPrinterPort(ParallelPort printer)
    {
        byte value = (BankRegister & Locked) != 0 ? OpenBus : (byte)(Ula.ReadLatch() | PrinterBusy);
        return printer.Lines.HasFlag(PrinterLines.Busy) ? value : (byte)(value & ~PrinterBusy);
    }

    private bool IsBankPort(ushort port) =>
        Is128 && (_hasGateArray ? (port & 0xC002) == 0x4000 : (port & 0x8002) == 0);

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        if (IsBankPort(port)) { SetBank(value); }
        if (_hasGateArray) { WriteGateArray(port, value); }
        if ((port & NotZxPrinter) == 0) { ZxPrinter?.Write(value); }
        if (SpectrumInterface1.IsPort(port)) { Interface1?.Write(port, value); }
        if (Audio.Chip is { } chip && (port & 0x8002) == 0x8000)
        {
            if ((port & 0x4000) != 0) { chip.LatchAddress(value); }
            else { chip.Write(value); }
        }

        if ((port & 1) != 0) { return; }
        UlaOutput = value;
        Ula.Border = (byte)(value & 7);
    }

    private void WriteGateArray(ushort port, byte value)
    {
        switch (port & 0xF002)
        {
            case PrinterDataPort:
                _printerData = value;
                break;
            case SecondBankPort:
                SetSecondBank(value);
                break;
            case DiskDataPort:
                Disks?.Controller.WriteData(value);
                break;
        }
    }

    // The ULA's one pin for the tape and the loudspeaker, which with no tape reads as it is driven. The gate array has
    // two, and reads 0 with no tape.
    private bool TapeInput => Cassette.IsMoving && Cassette.Mode == TapeMode.Playing
        ? Cassette.Input
        : !_hasGateArray && (UlaOutput & 0x10) != 0;

    /// <summary>
    ///  Puts the cartridge, or without one the ROM, in the Z80's space.
    /// </summary>
    internal void MapCartridge()
    {
        _cartridge = TakesCartridges ? CartridgeSlot.Cartridge?.Rom : null;
        CartridgeSlot.AcknowledgeReset();
        Map();
    }

    /// <summary>
    ///  Puts the ROM in the Z80's space, whatever cartridge is in.
    /// </summary>
    internal void MapRom()
    {
        _cartridge = null;
        Map();
    }

    /// <summary>
    ///  Resets what the reset line reaches: a 128's bank registers and sound chip, the printer port's latch, the disk
    ///  controller and the ZX Interface 1.
    /// </summary>
    internal void Reset()
    {
        BankRegister = 0;
        SecondBankRegister = 0;
        _printerData = 0;
        Audio.Chip?.Reset();
        Interface1?.Reset();
        if (Disks is { } disks)
        {
            RunMotors(on: false);
            disks.Controller.ResetLine = true;
            disks.Controller.ResetLine = false;
        }

        Map();
    }

    /// <summary>
    ///  Writes a 128's bank register, unless it is locked.
    /// </summary>
    /// <param name="value">The value.</param>
    internal void SetBank(byte value)
    {
        if ((BankRegister & Locked) != 0) { return; }
        BankRegister = (byte)(value & 0x3F);
        Map();
    }

    /// <summary>
    ///  Writes a +2A's or +3's second bank register. The lock keeps the memory as it is, and leaves the drives' motors
    ///  and the printer's strobe.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <param name="isWritten">Whether a program writes it, and not a snapshot, which prints nothing.</param>
    internal void SetSecondBank(byte value, bool isWritten = true)
    {
        // The strobe is low while bit 4 is 0, and the printer takes the character as it goes high again. +3 BASIC changes
        // the character while it is low, and leaves it low in between.
        bool strobes = isWritten && (~SecondBankRegister & value & Strobe) != 0;
        int memory = (BankRegister & Locked) != 0 ? SecondBankRegister : value;
        SecondBankRegister = (byte)((memory & MemoryBits) | (value & (Motor | Strobe)));
        if (strobes) { PrinterPort?.Strobe(_printerData); }
        RunMotors((value & Motor) != 0);
        Map();
    }

    /// <summary>
    ///  Takes the ZX Interface 1's ROM out and stops its drives, for a debugger that moves the Z80 to the Spectrum's own.
    /// </summary>
    public void LeaveInterface1()
    {
        if (Interface1 is not { } interface1) { return; }
        interface1.Leave();
        Map();
    }

    /// <summary>
    ///  Lets the ZX Interface 1 follow a fetch: its ROM comes in and goes out by them.
    /// </summary>
    /// <param name="address">The address of an instruction.</param>
    /// <param name="isRead">Whether the Z80 has read it, and not just put the address on the bus.</param>
    internal void FollowFetch(ushort address, bool isRead)
    {
        bool? changed = Interface1?.Fetch(address, isRead);
        if (changed == true) { Map(); }
    }

    private void RunMotors(bool on)
    {
        for (int drive = 0; drive < Disks?.DriveCount; drive++) { Disks.SetMotor(drive, on); }
    }

    private void Map()
    {
        if (IsAllRam)
        {
            int[] pages = s_special[(SecondBankRegister >> 1) & 3];
            for (int slot = 0; slot < pages.Length; slot++) { MapPage(slot, pages[slot]); }
        }
        else
        {
            _slots[0] = NoPage;
            _shared[0] = false;
            _map[0] = _cartridge ?? (HasInterface1Rom ? Interface1.Image : _roms[RomNumber]);
            MapPage(1, 5);
            MapPage(2, 2);
            MapPage(3, BankRegister & PageBits);
        }

        Ula.Show((BankRegister & SecondScreen) != 0 ? _secondScreen : _screen);
    }

    private void MapPage(int slot, int page)
    {
        _slots[slot] = _pages[page] is null ? NoPage : page;
        _map[slot] = _pages[page];
        _shared[slot] = _hasGateArray ? page >= 4 : (page & 1) != 0;
    }

    /// <summary>
    ///  Runs one T-state of everything but the Z80.
    /// </summary>
    internal void Tick()
    {
        Ula.Tick();
        Audio.Tick(UlaOutput);
        if (Cassette.Mode != TapeMode.Stopped) { Cassette.Tick((UlaOutput & 0x08) != 0); }
        if (Typing.IsActive) { Typing.Tick(); }
        ZxPrinter?.Tick();
        Interface1?.Tick();
        if (!_hasGateArray) { return; }
        PrinterPort?.Advance(1);
        Disks?.Controller.Advance(1);
    }
}
