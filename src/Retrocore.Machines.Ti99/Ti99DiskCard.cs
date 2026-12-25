// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A disk controller card for the Peripheral Expansion System, and its drives.
/// </summary>
/// <remarks>
///  <para>
///   Every such card is at CRU <c>&gt;1100</c>, where TI's is and programs look for it, so the box takes one.
///  </para>
/// </remarks>
public abstract class Ti99DiskCard : Ti99PeripheralCard
{
    /// <summary>
    ///  The cards' CRU base.
    /// </summary>
    public const ushort CruAddress = 0x1100;

    /// <summary>
    ///  Creates the card with its DSR ROM.
    /// </summary>
    /// <param name="dsrRom">The DSR ROM's image from <c>&gt;4000</c>, up to 8 KB.</param>
    /// <exception cref="ArgumentException"><paramref name="dsrRom"/> is longer than 8 KB.</exception>
    private protected Ti99DiskCard(ReadOnlyMemory<byte> dsrRom)
        : base(CruAddress, dsrRom)
    {
    }

    /// <inheritdoc/>
    public override Ti99MemoryArea DsrArea => Ti99MemoryArea.DiskDsr;

    /// <summary>
    ///  Gets the card's whole ROM, bank after bank for a card whose ROM has some.
    /// </summary>
    public virtual ReadOnlyMemory<byte> RomImage => DsrRom;

    /// <summary>
    ///  Gets the floppy drives connected to the card, DSK1 first, with the ids <c>dsk1</c> and on.
    /// </summary>
    public abstract IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the places for hard disks on the card, WDS1 first, with the ids <c>wds1</c> and on; none by default.
    /// </summary>
    public virtual IReadOnlyList<Ti99HardDrive> HardDrives => [];

    /// <summary>
    ///  Gets the floppy drives connected to the card, from drive 1.
    /// </summary>
    public int ConnectedDrives => Drives.Count;

    /// <summary>
    ///  Gets whether the floppy drives' motors run.
    /// </summary>
    public abstract bool MotorOn { get; }

    /// <summary>
    ///  Puts a disk in a floppy drive, or empties it.
    /// </summary>
    /// <param name="drive">The drive, from 0 for drive 1.</param>
    /// <param name="disk">The disk, or <see langword="null"/>.</param>
    /// <exception cref="ArgumentOutOfRangeException">The card controls no such drive.</exception>
    public abstract void Insert(int drive, FloppyDisk? disk);

    /// <summary>
    ///  Creates the floppy drives connected to a controller.
    /// </summary>
    /// <param name="controller">The controller.</param>
    /// <param name="connectedDrives">The drives connected to the card, from drive 1.</param>
    /// <param name="maximumDrives">The drives the card controls.</param>
    /// <param name="driveInfo">Gets the description of a drive, by its number from 0.</param>
    /// <returns>The drives.</returns>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="connectedDrives"/> is not 1 to <paramref name="maximumDrives"/>.
    /// </exception>
    private protected static IReadOnlyList<FloppyDrive> CreateDrives(
        IFloppyController controller,
        int connectedDrives,
        int maximumDrives,
        Func<int, DeviceInfo> driveInfo)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(connectedDrives, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(connectedDrives, maximumDrives);
        List<FloppyDrive> drives = [];
        for (int drive = 0; drive < connectedDrives; drive++)
        {
            drives.Add(new(controller, drive, driveInfo(drive), $"dsk{drive + 1}") { DskFormat = Ti99DiskFormat.Name });
        }

        return drives;
    }

    /// <summary>
    ///  Describes a floppy drive.
    /// </summary>
    /// <param name="drive">The drive, from 0 for drive 1.</param>
    /// <param name="description">What the drive is.</param>
    /// <param name="controller">What drives it.</param>
    /// <returns>The description.</returns>
    private protected static DeviceInfo DescribeDrive(int drive, string description, string controller) => new()
    {
        Name = $"DSK{drive + 1}",
        ShortName = $"DSK{drive + 1}",
        Description = description,
        FloppySize = FloppySize.Inch525,
        Controller = controller,
        Formats = ["dsk", "dmk", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["dsk", "dmk", "hfe"],
        Operations = MediaOperations.Insert
            | MediaOperations.Eject
            | MediaOperations.WriteProtect
            | MediaOperations.Save,
        Tracks = Ti99DiskFormat.Tracks,
        Sides = 2
    };
}
