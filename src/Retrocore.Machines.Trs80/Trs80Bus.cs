// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Trs80;

/// <summary>
///  The Model I's memory map and port <c>$FF</c>.
/// </summary>
/// <remarks>
///  <para>
///   <c>$0000</c>-<c>$2FFF</c> is BASIC (Level I fills only <c>$0FFF</c>). With the Expansion Interface,
///   <c>$37E0</c> reads the interrupt latch (bit 7 the 40 Hz clock, which the read clears, and bit 6 the disk
///   controller) and writes select drives, <c>$37E8</c> is the printer and <c>$37EC</c>-<c>$37EF</c> the
///   disk controller. <c>$3800</c> is the keyboard, <c>$3C00</c> video RAM and <c>$4000</c> RAM.
///  </para>
/// </remarks>
public sealed partial class Trs80Bus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    private const ushort Latches = 0x37E0;
    private const ushort PrinterAddress = 0x37E8;
    private const ushort Controller = 0x37EC;
    private const ushort KeyboardStart = 0x3800;
    private const ushort VideoStart = 0x3C00;
    private const ushort RamStart = 0x4000;

    // The printer's status, whose other bits read 0. Bits 5 and 4 are set for a printer that is selected and has no fault.
    private const byte PrinterBusy = 0x80;
    private const byte PrinterPaperOut = 0x40;
    private const byte PrinterSelected = 0x20;
    private const byte PrinterWorks = 0x10;

    private readonly byte[] _rom;
    private readonly byte[] _ram;
    private readonly int _romEnd;
    private readonly bool _expansion;
    private readonly bool _controller;
    private readonly Trs80Doubler _doubler;
    private int _tick;
    private bool _clock;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="configuration">The machine's options.</param>
    /// <param name="roms">BASIC and the character generator.</param>
    internal Trs80Bus(Trs80Configuration configuration, Trs80Roms roms)
    {
        _rom = roms.System.ToArray();
        _romEnd = _rom.Length;
        _ram = new byte[configuration.RamKilobytes * 1024];
        _expansion = configuration.ExpansionInterface;
        _controller = _expansion && configuration.DiskController;
        Video = new(roms.CharacterGenerator, configuration.LowercaseModification) { Snow = configuration.VideoSnow };
        bool level1 = configuration.Rom == Trs80Rom.Level1;
        Keyboard = new(letters: level1 ? Trs80TypedLetters.Unshifted : Trs80TypedLetters.ShiftForLowercase);
        Cassette = new(level1 ? 250 : 500);
        _doubler = configuration.Doubler;
        Disks = new(Trs80Timing.ClockHertz);
    }

    /// <summary>
    ///  Gets whether the Expansion Interface has its disk controller.
    /// </summary>
    public bool HasDiskController => _controller;

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public Trs80Keyboard Keyboard { get; }

    /// <summary>
    ///  Gets the video.
    /// </summary>
    public Trs80Video Video { get; }

    /// <summary>
    ///  Gets the cassette interface.
    /// </summary>
    public Trs80Cassette Cassette { get; }

    /// <summary>
    ///  Gets the disk controller and drives.
    /// </summary>
    public WesternDigitalFloppyDiskController Disks { get; }

    /// <summary>
    ///  Gets the printer port, which takes a write to <c>$37E8</c>-<c>$37EB</c> with the Expansion Interface.
    /// </summary>
    public ParallelPort PrinterPort { get; } =
        new(Trs80Timing.ClockHertz, "The Expansion Interface's printer port, $37E8");

    /// <summary>
    ///  Gets the printer.
    /// </summary>
    public OutputDevice Printer => PrinterPort.Device;

    /// <summary>
    ///  Gets whether the Expansion Interface requests an interrupt: its clock or the disk controller.
    /// </summary>
    public bool InterruptRequested => _expansion && (_clock || (_controller && Disks.InterruptRequest));

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (address >= RamStart) { return address - RamStart < _ram.Length ? _ram[address - RamStart] : (byte)0xFF; }
        if (address >= VideoStart) { return Video.CpuRead(address - VideoStart); }
        if (address >= KeyboardStart) { return Keyboard.Read(address); }
        if (address < _romEnd) { return _rom[address]; }
        if (address < Latches || !_expansion) { return 0xFF; }
        if (address < Latches + 4)
        {
            // Reading the latch acknowledges the clock interrupt.
            byte latch = Latch();
            _clock = false;
            return latch;
        }

        if (address is >= PrinterAddress and < Controller) { return PrinterStatus(); }
        return _controller && address < Controller + 4 ? Disks.Read(address - Controller) : (byte)0xFF;
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address >= RamStart)
        {
            if (address - RamStart < _ram.Length) { _ram[address - RamStart] = value; }
            return;
        }

        if (address >= VideoStart)
        {
            Video.CpuWrite(address - VideoStart, value);
            return;
        }

        if (!_expansion || address is < Latches or >= KeyboardStart) { return; }
        if (address < Latches + 4)
        {
            SelectDrive(value);
        }
        else if (address is >= PrinterAddress and < Controller)
        {
            PrinterPort.Strobe(value);
        }
        else if (_controller && address < Controller + 4)
        {
            WriteController(address - Controller, value);
        }
    }

    // The drive select latch: bits 0-3 select drives 0-3 and start the motors. Double-sided drives take their side
    // select from bit 3, drive 3's select, so bit 3 with drive 0, 1 or 2 selects side 1 of that drive, and a Model I
    // with double-sided drives has three drives.
    private void SelectDrive(byte value)
    {
        int side = (value & 0x07) != 0 && (value & 0x08) != 0 ? 1 : 0;
        if (side == 1) { value &= 0xF7; }
        int drive = (value & 0x0F) switch
        {
            0x01 => 0,
            0x02 => 1,
            0x04 => 2,
            0x08 => 3,
            _ => -1
        };

        Disks.SelectTimed(drive, side, Disks.DoubleDensity);
    }

    // The FD1771's registers, with the doublers watching them for their density selects. The controller decodes only
    // the low two address bits, so $37E4-$37E7 reach its registers too.
    private void WriteController(int register, byte value)
    {
        register &= 3;

        // A Percom doubler takes $FE and $FF as density selects rather than commands.
        if (register == 0 && (_doubler & Trs80Doubler.Percom) != 0 && value is 0xFE or 0xFF)
        {
            Disks.SetDensity(value == 0xFF);
            return;
        }

        // The Radio Shack doubler watches the sector register for its controller selects.
        if (register == 2 && (_doubler & Trs80Doubler.Tandy) != 0 && value is 0x80 or 0xA0)
        {
            Disks.SetDensity(value == 0x80);
        }

        Disks.Write(register, value);
    }

    /// <inheritdoc/>
    public byte In(ushort port) => (byte)port == 0xFF ? Cassette.Read() : (byte)0xFF;

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        if ((byte)port != 0xFF) { return; }
        Cassette.Write(value);
        Video.WideCharacters = (value & 0x08) != 0;
    }

    /// <summary>
    ///  Reads without side effects, for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte a read would return.</returns>
    public byte Peek(ushort address)
    {
        if (Area(address) == Trs80MemoryArea.Video) { return Video.Read(address - VideoStart); }
        if (Area(address) != Trs80MemoryArea.ExpansionInterface) { return Read(address); }
        if (address < Latches + 4) { return Latch(); }

        // The controller's registers, and their mirror at $37E4-$37E7, since it decodes only the low two address bits.
        return _controller && address is (>= Latches + 4 and < PrinterAddress) or (>= Controller and < Controller + 4)
            ? Disks.Peek(address & 3)
            : Read(address);
    }

    /// <summary>
    ///  Gets the region an address is in.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The region.</returns>
    public Trs80MemoryArea Area(ushort address) => address switch
    {
        >= RamStart => address - RamStart < _ram.Length ? Trs80MemoryArea.Ram : Trs80MemoryArea.None,
        >= VideoStart => Trs80MemoryArea.Video,
        >= KeyboardStart => Trs80MemoryArea.Keyboard,
        _ when address < _romEnd => Trs80MemoryArea.Rom,
        >= Latches when _expansion => Trs80MemoryArea.ExpansionInterface,
        _ => Trs80MemoryArea.None
    };

    /// <summary>
    ///  Advances the devices one T-state.
    /// </summary>
    internal void Tick()
    {
        Video.Tick();
        Keyboard.Tick();
        Cassette.Tick();
        if (!_expansion) { return; }
        if (++_tick == Trs80Timing.CyclesPerTick)
        {
            _tick = 0;
            _clock = true;
        }

        if (_controller) { Disks.Tick(); }
        PrinterPort.Advance(1);
    }

    private byte PrinterStatus()
    {
        PrinterLines lines = PrinterPort.Lines;
        int status = (lines & PrinterLines.Busy) != 0 ? PrinterBusy : 0;
        if ((lines & PrinterLines.PaperOut) != 0) { status |= PrinterPaperOut; }
        if ((lines & PrinterLines.Selected) != 0) { status |= PrinterSelected; }
        if ((lines & PrinterLines.Fault) == 0) { status |= PrinterWorks; }
        return (byte)status;
    }

    private byte Latch() => (byte)((_clock ? 0x80 : 0) | (_controller && Disks.InterruptRequest ? 0x40 : 0));
}
