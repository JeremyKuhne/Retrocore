// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  Myarc's Hard and Floppy Disk Controller (HFDC) card for the Peripheral Expansion System: an SMC HDC 9234 for up to
///  four floppy drives in single or double density and three ST506 hard disks, with a 16 KB DSR ROM in four pages, 32
///  KB of RAM and a clock.
/// </summary>
/// <remarks>
///  <para>
///   From Myarc's <i>Hard and Floppy Disk Controller</i> manual, 4th edition, <i>CRU definition</i>, <i>Memory map
///   definition</i> and <i>Controller chips</i>, and SMC's data sheet for the controller:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     Memory: a 4 KB page of the DSR ROM at <c>&gt;4000</c>-<c>&gt;4FBF</c>, the tape interface at <c>&gt;4FC0</c>,
///     the disk controller at <c>&gt;4FD0</c>, the clock at <c>&gt;4FE0</c>-<c>&gt;4FFF</c>, the RAM's page 8 at
///     <c>&gt;5000</c>-<c>&gt;53FF</c>, and any of its 32 pages of 1 KB at <c>&gt;5400</c>, <c>&gt;5800</c> and
///     <c>&gt;5C00</c>.
///    </description>
///   </item>
///   <item>
///    <description>
///     CRU outputs: 0 the card; 1 the controller's reset, active at 0; 2 the floppy motors, and the data separator's
///     clock divider CD0; 3 and 4 the ROM's page, high bit first, 3 also CD1 and 4 also which inputs are read; 9-13,
///     14-18 and 19-23 the RAM's pages, low bit first.
///    </description>
///   </item>
///   <item>
///    <description>
///     CRU inputs with output 4 at 0: 0 the controller's interrupt, 1 its DMA in progress, 2 the motors' status, active
///     at 0, 3 whether to wait for the first hard disk to come ready, and 4-7 the tape's; with it at 1 the eight
///     switches, from 4 down to 1 and 8 down to 5, 1 for off.
///    </description>
///   </item>
///   <item>
///    <description>
///     The switches choose two for each drive, 1 and 2 drive 1's: 40 tracks with 16 ms steps, both off as shipped, or
///     with 8 ms steps, the first on, or 80 tracks with 2 ms steps, the second on.
///    </description>
///   </item>
///  </list>
///  <para>
///   The rest is read from the card's own DSR ROM. The controller and the clock are on the even addresses, the
///   processor's high byte. The controller is read at <c>&gt;4FD0</c>, and its interrupt status at <c>&gt;4FD4</c>, and
///   written two bytes on, at <c>&gt;4FD2</c> and <c>&gt;4FD6</c>, as the TMS 9900 reads an address before it writes
///   it. The clock's 16 registers are each two addresses apart. A switch reads 1 when it is off. The controller's DMA
///   addresses the RAM from 0. The floppy drives are all on its drive select 0, its user outputs 0-3 picking the drive,
///   and the hard disks on 1-3. The data separator reads MFM at 250 kilobits a second with CD1 and CD0 at 0 and 1, and
///   FM at 125 with them at 1 and 0.
///  </para>
///  <para>
///   The model's reading where these are silent: the motors run on for 5 seconds after output 2 goes off, as on TI's
///   card, since the ROM turns it off to read single density; the disks are ready at once, so input 3 doesn't ask for a
///   wait; the tape's inputs read 0 and its addresses nothing. The high-density format the manual keeps for "possible
///   future expansion" isn't modeled.
///  </para>
/// </remarks>
public sealed class Ti99HfdcController : Ti99DiskCard, IHdc9234Board
{
    /// <summary>
    ///  The floppy drives the card controls.
    /// </summary>
    public const int MaximumDrives = Hdc9234FloppyDrives.MaximumDrives;

    /// <summary>
    ///  The hard disks the card controls.
    /// </summary>
    public const int MaximumHardDrives = 3;

    /// <summary>
    ///  The DSR ROM's size, all four pages.
    /// </summary>
    public const int RomSize = 4 * RomPageSize;

    /// <summary>
    ///  The RAM's size.
    /// </summary>
    public const int RamSize = 0x8000;

    /// <summary>
    ///  The RAM's first address.
    /// </summary>
    public const ushort RamStart = 0x5000;

    /// <summary>
    ///  The address the controller's registers are read at, which are written two bytes on.
    /// </summary>
    public const ushort ControllerStart = 0x4FD0;

    /// <summary>
    ///  The clock's first address.
    /// </summary>
    public const ushort ClockStart = 0x4FE0;

    private const int RomPageSize = 0x1000;
    private const ushort RomEnd = 0x4FC0;
    private const int RamPageSize = 0x400;
    private const int FixedRamPage = 8;
    private const int FloppySelect = 0;

    // The CRU outputs.
    private const int ResetBit = 1;
    private const int MotorBit = 2;
    private const int RomPageHighBit = 3;
    private const int RomPageLowBit = 4;
    private const int FirstRamPageBit = 9;
    private const int RamPageBits = 5;
    private const int OutputBits = 24;

    // The console's clock is 3 MHz, and the controller's 10.
    private const int ProcessorHz = 3_000_000;
    private const int ControllerTicks = 10;
    private const int ProcessorTicks = 3;

    private const long MotorClocks = 5L * ProcessorHz;

    private readonly ReadOnlyMemory<byte> _rom;
    private readonly byte[] _ram = new byte[RamSize];
    private readonly Hdc9234FloppyDrives _floppies;
    private readonly Ti99HardDrive[] _hardDrives;
    private int _outputs;
    private long _motorClocks;
    private int _remainder;

    /// <summary>
    ///  Creates the card with its DSR ROM.
    /// </summary>
    /// <param name="dsrRom">The DSR ROM's 16 KB, the page with the DSR's header first.</param>
    /// <param name="connectedDrives">The floppy drives connected to the card, 1 to 4, from drive 1.</param>
    /// <exception cref="ArgumentException"><paramref name="dsrRom"/> is not 16 KB.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="connectedDrives"/> is not 1 to 4.</exception>
    public Ti99HfdcController(ReadOnlyMemory<byte> dsrRom, int connectedDrives = MaximumDrives)
        : base(dsrRom.Length == RomSize
            ? dsrRom[..RomPageSize]
            : throw new ArgumentException($"The DSR ROM is {RomSize} bytes, not {dsrRom.Length}.", nameof(dsrRom)))
    {
        _rom = dsrRom;
        Controller = new(this) { IsInReset = true };
        _floppies = new(Controller, FloppySelect);
        Drives = CreateDrives(_floppies, connectedDrives, MaximumDrives, DriveInfo);
        _hardDrives = [.. Enumerable.Range(1, MaximumHardDrives).Select(drive => new Ti99HardDrive(Controller, drive))];
    }

    /// <inheritdoc/>
    public override ReadOnlyMemory<byte> RomImage => _rom;

    /// <summary>
    ///  Gets the card's controller.
    /// </summary>
    public Hdc9234 Controller { get; }

    /// <summary>
    ///  Gets the card's clock.
    /// </summary>
    public Mm58274 Clock { get; } = new();

    /// <summary>
    ///  Gets or sets the card's switches, switch 1 as bit 0, a bit 1 for on; all are off by default, as shipped.
    /// </summary>
    public byte Switches { get; set; }

    /// <summary>
    ///  Gets the CRU outputs, the first as bit 0, as last written.
    /// </summary>
    public int Outputs => _outputs;

    /// <summary>
    ///  Gets the page of the DSR ROM at <c>&gt;4000</c>, 0-3.
    /// </summary>
    public int RomPage => (Output(RomPageHighBit) ? 2 : 0) + (Output(RomPageLowBit) ? 1 : 0);

    /// <inheritdoc/>
    public override IReadOnlyList<FloppyDrive> Drives { get; }

    /// <inheritdoc/>
    public override IReadOnlyList<Ti99HardDrive> HardDrives => _hardDrives;

    /// <inheritdoc/>
    public override bool MotorOn => _motorClocks > 0;

    /// <inheritdoc/>
    public override void Insert(int drive, FloppyDisk? disk) => _floppies.Insert(drive, disk);

    /// <inheritdoc/>
    public override byte? ReadMemory(ushort address)
    {
        if (!IsDsrSelected || (address & 1) != 0 || address is < ControllerStart or >= RamStart)
        {
            return PeekMemory(address);
        }

        return address switch
        {
            >= ClockStart => Clock.Read(ClockRegister(address)),
            _ when (address & 2) != 0 => null,
            _ when (address & 4) != 0 => Controller.ReadStatus(),
            _ => Controller.ReadData()
        };
    }

    /// <inheritdoc/>
    public override byte? PeekMemory(ushort address)
    {
        if (!IsDsrSelected || address is < DsrStart or >= DsrStart + DsrSpace)
        {
            return null;
        }

        if (address < RomEnd)
        {
            return _rom.Span[(RomPage * RomPageSize) + address - DsrStart];
        }

        if (address >= RamStart)
        {
            return _ram[RamOffset(address)];
        }

        return address switch
        {
            < ControllerStart => null,
            _ when (address & 1) != 0 => null,
            >= ClockStart => Clock.Peek(ClockRegister(address)),
            _ when (address & 2) != 0 => null,
            _ when (address & 4) != 0 => Controller.PeekStatus(),
            _ => Controller.PeekData()
        };
    }

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (!IsDsrSelected || address is < ControllerStart or >= DsrStart + DsrSpace)
        {
            return;
        }

        if (address >= RamStart)
        {
            _ram[RamOffset(address)] = value;
        }
        else if ((address & 1) != 0)
        {
            return;
        }
        else if (address >= ClockStart)
        {
            Clock.Write(ClockRegister(address), value);
        }
        else if ((address & 6) == 6)
        {
            Controller.WriteCommand(value);
        }
        else if ((address & 6) == 2)
        {
            Controller.WriteData(value);
        }
    }

    /// <inheritdoc/>
    public override MemoryKind KindAt(ushort address)
    {
        if (!IsDsrSelected || address is < DsrStart or >= DsrStart + DsrSpace)
        {
            return MemoryKind.None;
        }

        return address switch
        {
            < RomEnd => MemoryKind.Rom,
            < RamStart => MemoryKind.Io,
            _ => MemoryKind.Ram
        };
    }

    /// <inheritdoc/>
    public override void Advance(long clocks)
    {
        long ticks = (clocks * ControllerTicks) + _remainder;
        _remainder = (int)(ticks % ProcessorTicks);
        ticks /= ProcessorTicks;
        foreach (Ti99HardDrive drive in _hardDrives) { drive.Drive.Advance(ticks); }
        Controller.Advance(ticks);
        if (_motorClocks > 0 && !Output(MotorBit))
        {
            _motorClocks = Math.Max(0, _motorClocks - clocks);
            _floppies.MotorOn = MotorOn;
        }
    }

    /// <inheritdoc/>
    public override void PowerOn()
    {
        base.PowerOn();
        _outputs = 0;
        _motorClocks = 0;
        _remainder = 0;
        Array.Clear(_ram);
        Controller.IsInReset = true;
        SetFloppyLines();
    }

    /// <inheritdoc/>
    public IHdc9234Drive? Drive(int select, int userOutputs) => select switch
    {
        FloppySelect => _floppies.Drive(userOutputs),
        _ when _hardDrives[select - 1].Drive is { IsReady: true } drive => drive,
        _ => null
    };

    /// <inheritdoc/>
    public byte ReadDma(int address) => _ram[address & (RamSize - 1)];

    /// <inheritdoc/>
    public void WriteDma(int address, byte value) => _ram[address & (RamSize - 1)] = value;

    /// <inheritdoc/>
    protected override bool? ReadBlockBit(int bit) => bit switch
    {
        >= 8 => null,
        _ when Output(RomPageLowBit) => (Switches & (1 << (bit ^ 3))) == 0,
        0 => Controller.Interrupt,
        1 => Controller.DmaInProgress,
        2 => !MotorOn,
        _ => false
    };

    /// <inheritdoc/>
    protected override void WriteBlockBit(int bit, bool value)
    {
        if (bit >= OutputBits)
        {
            return;
        }

        _outputs = value ? _outputs | (1 << bit) : _outputs & ~(1 << bit);
        if (bit == ResetBit)
        {
            Controller.IsInReset = !value;
        }

        SetFloppyLines();
    }

    private static DeviceInfo DriveInfo(int drive) => DescribeDrive(
        drive,
        "5¼-inch double-sided double-density floppy drive",
        $"HDC9234 on Myarc's Hard and Floppy Disk Controller, user output {drive}");

    private static int ClockRegister(ushort address) => (address - ClockStart) >> 1;

    private bool Output(int bit) => (_outputs & (1 << bit)) != 0;

    private int RamOffset(ushort address)
    {
        int window = (address - RamStart) / RamPageSize;
        int page = window == 0
            ? FixedRamPage
            : (_outputs >> (FirstRamPageBit + ((window - 1) * RamPageBits))) & ((1 << RamPageBits) - 1);

        return (page * RamPageSize) + (address & (RamPageSize - 1));
    }

    private void SetFloppyLines()
    {
        if (Output(MotorBit))
        {
            _motorClocks = MotorClocks;
        }

        _floppies.MotorOn = MotorOn;
        _floppies.ReadsSingleDensity = (Output(RomPageHighBit), Output(MotorBit)) switch
        {
            (true, false) => true,
            (false, true) => false,
            _ => null
        };
    }
}
