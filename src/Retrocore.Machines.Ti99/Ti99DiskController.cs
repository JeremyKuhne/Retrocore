// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  TI's disk controller card for the Peripheral Expansion System: a Western Digital FD1771 for up to three
///  single-density 5¼-inch drives, double sided, with its DSR ROM and its CRU bits at <c>&gt;1100</c>.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>Peripheral Expansion System Theory of Operation</i> (§11-12) and the card's schematic (sheet 1):
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     The DSR ROM is 8 KB, two 4 KB chips at <c>&gt;4000</c> and <c>&gt;5000</c>, the second's top 16 bytes,
///     from <c>&gt;5FF0</c>, trapped for the 1771 (§11.6, §12.2.1, §12.2.4).
///    </description>
///   </item>
///   <item>
///    <description>
///     The 1771 answers even bytes only (A15 gates its read and write enables, §12.2.2), A13 and A14 on its A1 and A0.
///     Its read and write enables come from a decoder of WE and A12 (sheet 1, U24), so it is read at
///     <c>&gt;5FF0</c>-<c>&gt;5FF6</c> (status, track, sector, data) and written at <c>&gt;5FF8</c>-<c>&gt;5FFE</c>
///     (command, track, sector, data); the other half selects nothing in it. Its data lines are inverted (FD1771
///     manual, DAL0-DAL7) and wired D0 to DAL7 (sheet 1), so the processor reads and writes each register's complement.
///    </description>
///   </item>
///   <item>
///    <description>
///     CRU outputs (§11.7.1): 0 the DSR ROM and the LED, 1 the motor keep-alive strobe, 2 the wait enable, 3 the
///     head load timing to the 1771, 4-6 drive 1-3 selects, 7 the side select. Inputs (§11.7.2): 0 the 1771's head
///     load, 1-3 drive 1-3 connected (0 = connected), 4 the motor on (0 = on), 5-6 Vcc, 7 ground. System RESET
///     clears the outputs (§11.7).
///    </description>
///   </item>
///   <item>
///    <description>
///     The strobe keeps the drives' motors on for 5 seconds (§11.10). With the wait enabled, an access to the 1771
///     holds READY low until the 1771's DRQ or IRQ, unless the keep-alive has run out (§12.2.3).
///    </description>
///   </item>
///   <item>
///    <description>
///     The 1771 has a 1 MHz clock (§11.11, §12.2.10): one for every three of the processor's.
///    </description>
///   </item>
///   <item>
///    <description>
///     The card interrupts on level B (§11.12, §12.2.9), which the 99/4A's port doesn't carry (only INTA, §3.3),
///     so it has no interrupt here.
///    </description>
///   </item>
///  </list>
///  <para>
///   The model's reading where the documents are silent: the strobe starts the keep-alive as its bit goes to 1; with
///   more than one drive select set, the lowest is the drive; the 1771's head load output, CRU input 0, shows while
///   it runs a command; the head load timing input isn't modeled; a read in the 1771's write half, or of its odd
///   bytes, drives nothing; and the console's RESET stops the 1771's command as a Force Interrupt would.
///  </para>
/// </remarks>
public sealed class Ti99DiskController : Ti99PeripheralCard
{
    /// <summary>
    ///  The card's CRU base.
    /// </summary>
    public const ushort CruAddress = 0x1100;

    /// <summary>
    ///  The drives the card controls.
    /// </summary>
    public const int MaximumDrives = 3;

    /// <summary>
    ///  The first address of the 1771's registers, the top of the DSR ROM's space.
    /// </summary>
    public const ushort RegisterStart = 0x5FF0;

    /// <summary>
    ///  The processor clocks to each of the 1771's.
    /// </summary>
    public const int ProcessorClocksPerControllerClock = 3;

    /// <summary>
    ///  The 1771's clock rate.
    /// </summary>
    public const int ControllerHz = 1_000_000;

    /// <summary>
    ///  The 1771's clocks the drives' motors run for after the keep-alive strobe: 5 seconds.
    /// </summary>
    public const int KeepAliveClocks = 5 * ControllerHz;

    // The CRU output bits.
    private const int MotorStrobeBit = 1;
    private const int WaitEnableBit = 2;
    private const int FirstDriveBit = 4;
    private const int SideBit = 7;
    private const int OutputBits = 8;

    // The first register of the 1771's write half (A12 set).
    private const ushort WriteStart = 0x5FF8;

    private readonly int _connected;
    private byte _outputs;
    private int _keepAlive;

    // The processor clocks not yet a whole 1771 clock.
    private int _remainder;

    // The processor clocks the card has run ahead of the console in READY waits, which the next Advance skips.
    private long _ranAhead;
    private long _readyClocks;

    /// <inheritdoc/>
    public override Ti99MemoryArea DsrArea => Ti99MemoryArea.DiskDsr;

    /// <summary>
    ///  Creates the card with its DSR ROM.
    /// </summary>
    /// <param name="dsrRom">The DSR ROM's image from <c>&gt;4000</c>, up to 8 KB.</param>
    /// <param name="connectedDrives">The drives connected to the card, 1 to 3, from drive 1.</param>
    /// <exception cref="ArgumentException"><paramref name="dsrRom"/> is longer than 8 KB.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="connectedDrives"/> is not 1 to 3.</exception>
    public Ti99DiskController(ReadOnlyMemory<byte> dsrRom, int connectedDrives = MaximumDrives)
        : base(CruAddress, dsrRom)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(connectedDrives, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(connectedDrives, MaximumDrives);
        _connected = connectedDrives;
        Controller = new(ControllerHz, fd1771At1Megahertz: true);
        List<FloppyDrive> drives = [];
        for (int drive = 0; drive < connectedDrives; drive++)
        {
            drives.Add(new(Controller, drive, DriveInfo(drive), $"dsk{drive + 1}") { DskFormat = Ti99DiskFormat.Name });
        }

        Drives = drives;
    }

    /// <summary>
    ///  Gets the drives connected to the card, DSK1 first, with the ids <c>dsk1</c>-<c>dsk3</c>.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the card's 1771, whose drives 0-2 are drives 1-3.
    /// </summary>
    public WesternDigitalFloppyDiskController Controller { get; }

    /// <summary>
    ///  Gets the drives connected to the card, from drive 1.
    /// </summary>
    public int ConnectedDrives => _connected;

    /// <summary>
    ///  Gets the CRU output bits 0-7, as last written.
    /// </summary>
    public byte Outputs => _outputs;

    /// <summary>
    ///  Gets whether the keep-alive has the drives' motors on.
    /// </summary>
    public bool MotorOn => _keepAlive > 0;

    /// <summary>
    ///  Gets whether an access to the 1771 waits for its DRQ or IRQ.
    /// </summary>
    public bool WaitEnabled => Output(WaitEnableBit);

    /// <summary>
    ///  Puts a disk in a drive, or empties it.
    /// </summary>
    /// <param name="drive">The drive, 0-2 for drives 1-3.</param>
    /// <param name="disk">The disk, or <see langword="null"/>.</param>
    public void Insert(int drive, FloppyDisk? disk)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(drive);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(drive, MaximumDrives);
        Controller.Insert(drive, disk);
    }

    /// <inheritdoc/>
    public override byte? ReadMemory(ushort address)
    {
        if (!IsRegister(address))
        {
            return base.ReadMemory(address);
        }

        if (!IsRead(address))
        {
            return null;
        }

        Wait();
        return (byte)~Controller.Read(Register(address));
    }

    /// <inheritdoc/>
    public override byte? PeekMemory(ushort address)
    {
        if (!IsRegister(address))
        {
            return base.PeekMemory(address);
        }

        return IsRead(address) ? (byte)~Controller.Peek(Register(address)) : null;
    }

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (!IsRegister(address) || (address & 1) != 0 || address < WriteStart)
        {
            return;
        }

        Wait();
        Controller.Write(Register(address), (byte)~value);
    }

    /// <inheritdoc/>
    public override void Advance(long clocks)
    {
        long skip = Math.Min(clocks, _ranAhead);
        _ranAhead -= skip;
        long total = _remainder + clocks - skip;
        _remainder = (int)(total % ProcessorClocksPerControllerClock);
        Run(total / ProcessorClocksPerControllerClock);
    }

    /// <inheritdoc/>
    public override long TakeReadyClocks()
    {
        long clocks = _readyClocks;
        _readyClocks = 0;
        return clocks;
    }

    /// <inheritdoc/>
    public override void PowerOn()
    {
        base.PowerOn();
        _outputs = 0;
        _keepAlive = 0;
        _remainder = 0;
        _ranAhead = 0;
        _readyClocks = 0;
        Controller.Write(0, 0xD0);
        UpdateDrives();
    }

    /// <inheritdoc/>
    protected override bool? ReadBlockBit(int bit) => bit switch
    {
        0 => Controller.IsBusy,
        >= 1 and <= MaximumDrives => bit > _connected,
        4 => !MotorOn,
        5 or 6 => true,
        7 => false,
        _ => null
    };

    /// <inheritdoc/>
    protected override void WriteBlockBit(int bit, bool value)
    {
        if (bit >= OutputBits)
        {
            return;
        }

        if (bit == MotorStrobeBit && value && !Output(MotorStrobeBit))
        {
            _keepAlive = KeepAliveClocks;
        }

        _outputs = value ? (byte)(_outputs | (1 << bit)) : (byte)(_outputs & ~(1 << bit));
        UpdateDrives();
    }

    private static DeviceInfo DriveInfo(int drive) => new()
    {
        Name = $"DSK{drive + 1}",
        ShortName = $"DSK{drive + 1}",
        Description = "5¼-inch double-sided single-density floppy drive",
        FloppySize = FloppySize.Inch525,
        Controller = $"FD1771 on the disk controller card, CRU >1100 bit {FirstDriveBit + drive}",
        Formats = ["dsk", "dmk"],
        SaveFormats = ["dsk", "dmk"],
        Operations = MediaOperations.Insert
            | MediaOperations.Eject
            | MediaOperations.WriteProtect
            | MediaOperations.Save,
        Tracks = Ti99DiskFormat.Tracks,
        Sides = 2
    };

    // The 1771's register for an address: A13 on its A1, A14 on its A0.
    private static int Register(ushort address) => (address >> 1) & 3;

    // A read selects the 1771 at an even byte in its read half.
    private static bool IsRead(ushort address) => (address & 1) == 0 && address < WriteStart;

    private bool IsRegister(ushort address) => IsDsrSelected && address >= RegisterStart && address < 0x6000;

    private bool Output(int bit) => (_outputs & (1 << bit)) != 0;

    // Holds READY low until the 1771's DRQ or IRQ, or until the keep-alive runs out, running the card ahead of the
    // console by the clocks held.
    private void Wait()
    {
        if (!WaitEnabled)
        {
            return;
        }

        int ticks = 0;
        while (_keepAlive > 0 && !Controller.DataRequest && !Controller.InterruptRequest)
        {
            Run(1);
            ticks++;
        }

        long clocks = (long)ticks * ProcessorClocksPerControllerClock;
        _readyClocks += clocks;
        _ranAhead += clocks;
    }

    // Runs the 1771 and the keep-alive for 1771 clocks.
    private void Run(long ticks)
    {
        if (_keepAlive > 0)
        {
            int run = (int)Math.Min(ticks, _keepAlive);
            Tick(run);
            ticks -= run;
            _keepAlive -= run;
            if (_keepAlive == 0)
            {
                UpdateDrives();
            }
        }

        Tick(ticks);
    }

    private void Tick(long ticks)
    {
        for (long i = 0; i < ticks; i++)
        {
            Controller.Tick();
        }
    }

    // Selects the drive and side the outputs name, with the motors on while the keep-alive runs.
    private void UpdateDrives()
    {
        int drive = -1;
        for (int i = 0; i < MaximumDrives; i++)
        {
            if (Output(FirstDriveBit + i))
            {
                drive = i;
                break;
            }
        }

        Controller.Control(drive, Output(SideBit) ? 1 : 0, MotorOn, doubleDensity: false);
    }
}
