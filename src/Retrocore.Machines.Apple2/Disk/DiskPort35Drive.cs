// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A 3.5-inch drive on the <see cref="DiskPort"/>, as the host sees it.
/// </summary>
/// <remarks>
///  <para>
///   A program ejects its disk, as the Finder does, so each look at the drive first notes a disk that has gone since
///   the last, for the host to take (<see cref="TakeEjected"/>).
///  </para>
/// </remarks>
public sealed class DiskPort35Drive : IDiskDrive, IEjectingSlot
{
    private readonly DiskPort _port;
    private readonly List<EjectedMedium> _ejected = [];
    private IMedium? _known;
    private int _mountGeneration = MountGenerations.Next();
    private string _label = "";
    private string _format = "";

    /// <summary>
    ///  Creates the drive.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="drive">Its number, from one.</param>
    /// <param name="place">Where programs find it.</param>
    /// <param name="name">The drive's name.</param>
    /// <param name="description">What the drive is.</param>
    internal DiskPort35Drive(DiskPort port, int drive, string place, string name, string description)
    {
        _port = port;
        Drive = drive;
        Id = $"disk35d{drive}";
        Info = new()
        {
            Name = name,
            ShortName = place,
            Description = $"{description}: 400K and 800K disks",
            FloppySize = FloppySize.Inch35,
            Controller = "Disk port, slot 5",
            Formats = [.. Disk35Disk.Extensions, "woz", "a2r", "scp", "raw"],
            SaveFormats = ["po", "2mg", "hdv", "img", "woz"],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
            Tracks = 80,
            Sides = 2
        };
    }

    /// <summary>
    ///  Gets the drive's number, from one.
    /// </summary>
    public int Drive { get; }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the disk in the drive, with what has been written to it so far in it, or null when it is empty: a
    ///  <see cref="Disk35Disk"/>, or a <see cref="RecordedDisk35"/> from a WOZ image.
    /// </summary>
    public IMedium? Medium => Look().Medium;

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
    public MediaState? Media => Medium is { } disk ? new(_label, _format, disk.IsWriteProtected, disk.IsDirty) : null;

    /// <inheritdoc/>
    public DeviceActivity Activity
    {
        get
        {
            SonyDrive drive = Look();
            if (drive.Medium is null || !drive.IsMotorOn) { return DeviceActivity.Idle; }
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
        Look().Insert(disk);
        Inserted(disk, label, format);
    }

    /// <summary>
    ///  Inserts a disk of recorded tracks, in place of any there.
    /// </summary>
    /// <param name="disk">A 400K or 800K disk.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>WOZ</c>.</param>
    /// <exception cref="ArgumentException">The disk is an MFM one, which only a SuperDrive reads.</exception>
    public void Insert(RecordedDisk35 disk, string label, string format)
    {
        Look().Insert(disk);
        Inserted(disk, label, format);
    }

    /// <summary>
    ///  Gets the drive's mechanism at the present, for what takes the waits out of its transfers.
    /// </summary>
    /// <returns>The mechanism, or null while the drive isn't the one that is on, or is written.</returns>
    internal SonyDrive? Running() => _port.Running35() is { } running && running == _port.Drive35(Drive) ? running : null;

    private void Inserted(IMedium disk, string label, string format)
    {
        Changed(disk);
        _label = label;
        _format = format;
    }

    /// <summary>
    ///  Ejects the disk, leaving any unsaved changes to the caller.
    /// </summary>
    /// <returns>The disk, or null when the drive was empty.</returns>
    public IMedium? Eject()
    {
        IMedium? disk = Look().Eject();
        if (disk is not null) { Changed(disk: null); }
        return disk;
    }

    /// <summary>
    ///  Sets whether the disk in the drive is write-protected.
    /// </summary>
    /// <param name="writeProtected">Whether it is.</param>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    public void SetWriteProtected(bool writeProtected) => RequireDisk().IsWriteProtected = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole = true)
    {
        IMedium disk = RequireDisk();
        if (whole) { disk.MarkSaved(); }
        else { disk.MarkChanged(); }
        _label = label;
        _format = format;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format)
    {
        switch (medium)
        {
            case Disk35Disk disk:
                Insert(disk, label, format);
                break;
            case RecordedDisk35 disk:
                Insert(disk, label, format);
                break;
            default:
                throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium));
        }
    }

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
        if (ReferenceEquals(drive.Medium, _known)) { return drive; }
        if (_known is { } known && ReferenceEquals(drive.Ejected, known)) { _ejected.Add(new(known, _label, _format)); }
        Changed(drive.Medium);
        return drive;
    }

    private void Changed(IMedium? disk)
    {
        _known = disk;
        _mountGeneration = MountGenerations.Next();
        _label = "";
        _format = "";
    }

    private IMedium RequireDisk() => Medium ?? throw new InvalidOperationException($"{Info.Name} is empty.");
}
