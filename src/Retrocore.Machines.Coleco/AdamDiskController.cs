// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  An Adam disk drive: a 6801 in mode 2 (as an MC6803, without its ROM) running the drive's 4K of firmware
///  (<c>adam disk u10 ad 31 rev a 09-27-84.u10</c>), a WD2793 and 1K of RAM, with its node on ADAMnet.
/// </summary>
/// <remarks>
///  <para>
///   Follows MAME 0.289's <c>fdc.cpp</c> (BSD-3-Clause, copyright holder Curt Coder), whose license
///   THIRD-PARTY-NOTICES carries: the 4 MHz crystal's quarter, 1 MHz, is both the 6801's E and the WD2793's
///   clock, and the WD2793's INTRQ drives the 6801's NMI. As MAME's <c>adam_fdc</c>, the 160K drive, it reads side 0
///   only: the 320K EPROM's drive selects the side with port 1 bit 4, which this one leaves alone. Its sectors pass
///   the head where the Adam's format puts them (<see cref="AdamDiskFormat.SectorPitch"/>): CP/M's loader races the
///   master's status polls, and it boots only with the drive's timing near the real one.
///  </para>
/// </remarks>
public sealed class AdamDiskController
{
    private readonly AdamDiskPins _pins;
    private bool _interrupting;

    /// <summary>
    ///  Creates the drive, reset.
    /// </summary>
    /// <param name="rom">The firmware, 4K.</param>
    /// <param name="net">The network.</param>
    /// <param name="node">The drive's bit on the network.</param>
    /// <param name="second">Whether the drive is the second disk drive (DS2), not the first (DS1).</param>
    internal AdamDiskController(ReadOnlySpan<byte> rom, AdamNet net, int node, bool second)
    {
        Chip = new(clockHertz: 1_000_000, wd179x: true)
        {
            SectorLayout = (FirstId: AdamDiskFormat.FirstIdByte, Pitch: AdamDiskFormat.SectorPitch)
        };

        Drive = new(Chip, drive: 0, DriveInfo(second), id: second ? "disk1" : "disk0");
        _pins = new(Chip, net, node, second);
        AdamDiskBus bus = new(rom, Chip, _pins);
        Processor = new(bus, _pins, rom: []);
        Processor.AllowSleep();
        bus.Connect(Processor);
        Reset();
    }

    /// <summary>
    ///  Gets the 6801.
    /// </summary>
    public M6801Microcomputer<AdamDiskBus, AdamDiskPins> Processor { get; }

    /// <summary>
    ///  Gets the WD2793, with the drive as its drive 0. Its registers are the 6801's to write: a sleeping one isn't
    ///  told of what others write. Disks can change at any time, as its status shows nothing of them while no drive is
    ///  selected.
    /// </summary>
    public WesternDigitalFloppyDiskController Chip { get; }

    /// <summary>
    ///  Gets the drive, the device a disk goes in.
    /// </summary>
    public FloppyDrive Drive { get; }

    /// <summary>
    ///  Gets the disk in the drive, if any.
    /// </summary>
    public FloppyDisk? Disk => Chip.Disk(0);

    /// <summary>
    ///  Puts a disk in the drive, or takes it out.
    /// </summary>
    /// <param name="disk">The disk, or <see langword="null"/>.</param>
    public void Insert(FloppyDisk? disk) => Chip.Insert(0, disk);

    private static DeviceInfo DriveInfo(bool second) => new()
    {
        Name = second ? "Disk drive 2" : "Disk drive 1",
        // SmartBASIC's names, by its DRIVE_DEVICES table: D1 and D2 are the Data Pack drives.
        ShortName = second ? "D6" : "D5",
        Description = "5¼-inch single-sided double-density floppy drive on ADAMnet, 160K",
        FloppySize = FloppySize.Inch525,
        Controller = $"Its own 6801 and WD2793, ADAMnet device {(second ? 5 : 4)}",
        Formats = ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["dsk", "imd", "dmk", "hfe"],
        Operations = MediaOperations.Insert
            | MediaOperations.Eject
            | MediaOperations.WriteProtect
            | MediaOperations.Save,
        Tracks = AdamDiskFormat.Tracks,
        Sides = 1
    };

    /// <summary>
    ///  Resets the 6801, which reads mode 2 from port 2. The WD2793 is left as it is: MAME also resets it, and the
    ///  controller has no reset to model that with.
    /// </summary>
    public void Reset() => Processor.Reset();

    /// <summary>
    ///  Runs one E cycle: the 6801's, then the WD2793's, whose INTRQ is the 6801's NMI.
    /// </summary>
    internal void StepCycle()
    {
        Processor.StepOrSleep();
        Chip.Tick();
        bool request = Chip.InterruptRequest;
        if (request != _interrupting)
        {
            _interrupting = request;
            M6800Signals signals = Processor.Signals & ~M6800Signals.NonMaskableInterrupt;
            Processor.Signals = request ? signals | M6800Signals.NonMaskableInterrupt : signals;
        }
    }
}
