// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  A 3.5-inch drive on the <see cref="DiskPort"/>, as the host sees it.
/// </summary>
/// <remarks>
///  <para>
///   A program ejects its disk, as the Finder does, so each look at the drive first notes a disk that has gone since
///   the last, for the host to take (<see cref="TakeEjected"/>).
///  </para>
/// </remarks>
public sealed class Apple2gsDisk35Drive : IDiskDrive, IEjectingSlot
{
    private readonly DiskPort _port;
    private readonly List<EjectedMedium> _ejected = [];
    private Disk35Disk? _known;
    private int _mountGeneration = MountGenerations.Next();
    private string _label = "";
    private string _format = "";

    /// <summary>
    ///  Creates the drive.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="drive">One or two.</param>
    internal Apple2gsDisk35Drive(DiskPort port, int drive)
    {
        _port = port;
        Drive = drive;
        Id = $"disk35d{drive}";
        Info = new()
        {
            Name = $"3.5 drive {drive}",
            ShortName = $"S5,D{drive}",
            Description = "Apple 3.5 Drive: 400K and 800K disks",
            FloppySize = FloppySize.Inch35,
            Controller = "Disk port, slot 5",
            Formats = [.. Disk35Disk.Extensions],
            SaveFormats = ["po", "2mg", "hdv", "img"],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
            Tracks = 80,
            Sides = 2
        };
    }

    /// <summary>
    ///  Gets the drive's number, one or two.
    /// </summary>
    public int Drive { get; }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the disk in the drive, with what has been written to it so far in its blocks, or null when it is empty.
    /// </summary>
    public Disk35Disk? Disk => Look().Disk;

    /// <inheritdoc/>
    public IMedium? Medium => Disk;

    /// <inheritdoc/>
    public int MountGeneration
    {
        get
        {
            Look();
            return _mountGeneration;
        }
    }

    /// <inheritdoc/>
    public MediaState? Media => Disk is { } disk ? new(_label, _format, disk.IsReadOnly, disk.IsDirty) : null;

    /// <inheritdoc/>
    public DeviceActivity Activity
    {
        get
        {
            SonyDrive drive = Look();
            if (drive.Disk is null || !drive.IsMotorOn) { return DeviceActivity.Idle; }
            return _port.IsWriting && _port.IsEnabled35(Drive) ? DeviceActivity.Writing : DeviceActivity.Reading;
        }
    }

    /// <inheritdoc/>
    public DiskHead Head
    {
        get
        {
            SonyDrive drive = Look();
            return new(drive.IsMotorOn, _port.IsEnabled35(Drive), drive.Track, drive.Side, Sector: null);
        }
    }

    /// <inheritdoc/>
    public bool HasEjected
    {
        get
        {
            Look();
            return _ejected.Count != 0;
        }
    }

    /// <summary>
    ///  Inserts a disk, in place of any there.
    /// </summary>
    /// <param name="disk">A 400K or 800K disk.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>PO</c>.</param>
    /// <exception cref="ArgumentException">The disk is an MFM one, which only a SuperDrive reads.</exception>
    public void Insert(Disk35Disk disk, string label, string format)
    {
        SonyDrive drive = Look();
        drive.Insert(disk);
        Changed(disk);
        _label = label;
        _format = format;
    }

    /// <summary>
    ///  Ejects the disk, leaving any unsaved changes to the caller.
    /// </summary>
    /// <returns>The disk, or null when the drive was empty.</returns>
    public Disk35Disk? Eject()
    {
        SonyDrive drive = Look();
        Disk35Disk? disk = drive.Eject() as Disk35Disk;
        if (disk is not null) { Changed(disk: null); }
        return disk;
    }

    /// <summary>
    ///  Sets whether the disk in the drive is write-protected.
    /// </summary>
    /// <param name="writeProtected">Whether it is.</param>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    public void SetWriteProtected(bool writeProtected) => RequireDisk().IsReadOnly = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole = true)
    {
        Disk35Disk disk = RequireDisk();
        if (whole) { disk.MarkSaved(); }
        else { disk.MarkChanged(); }
        _label = label;
        _format = format;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) => Insert(
        medium as Disk35Disk ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)),
        label,
        format);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <inheritdoc/>
    public IReadOnlyList<EjectedMedium> TakeEjected()
    {
        Look();
        if (_ejected.Count == 0) { return []; }
        EjectedMedium[] ejected = [.. _ejected];
        _ejected.Clear();
        return ejected;
    }

    // The drive at the present, once a disk that the machine ejected since the last look is noted.
    private SonyDrive Look()
    {
        SonyDrive drive = _port.Drive35(Drive);
        if (ReferenceEquals(drive.Disk, _known)) { return drive; }
        if (_known is { } known && ReferenceEquals(drive.Ejected, known)) { _ejected.Add(new(known, _label, _format)); }
        Changed(drive.Disk);
        return drive;
    }

    private void Changed(Disk35Disk? disk)
    {
        _known = disk;
        _mountGeneration = MountGenerations.Next();
        _label = "";
        _format = "";
    }

    private Disk35Disk RequireDisk() => Disk ?? throw new InvalidOperationException($"{Info.Name} is empty.");
}
