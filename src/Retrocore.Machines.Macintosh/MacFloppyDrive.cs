// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  One of the classic Macintosh's 400K, 800K or 1.4 MB drives, as a host sees it: its disk, with what the host calls
///  it, and the disks the machine ejected.
/// </summary>
public sealed class MacFloppyDrive : IDiskDrive, IEjectingSlot, IBlankMediumSource
{
    private static readonly string[] s_formats = ["dc42", "image", "img", "dsk", "moof"];

    private static readonly BlankMedium s_blank = new()
    {
        Id = "400K",
        Label = "400K disk",
        Description = "One side, 800 sectors, for the Finder to initialize",
        Formats = s_formats
    };

    private static readonly BlankMedium s_blankDoubleSided = new()
    {
        Id = "800K",
        Label = "800K disk",
        Description = "Two sides, 1,600 sectors, for the Finder to initialize",
        Formats = s_formats
    };

    private static readonly BlankMedium s_blankHighDensity = new()
    {
        Id = "1440K",
        Label = "1.4 MB disk",
        Description = "High density, 2,880 sectors, for the Finder to initialize",
        Formats = s_formats
    };

    private readonly MacDrives _drives;
    private readonly List<EjectedMedium> _ejected = [];
    private string _label = "";
    private string _format = "";

    /// <summary>
    ///  Creates an empty drive.
    /// </summary>
    /// <param name="drives">The drives it is one of.</param>
    /// <param name="drive">Its mechanism.</param>
    /// <param name="id">Its identifier.</param>
    /// <param name="name">Its name.</param>
    /// <param name="shortName">Its number.</param>
    /// <param name="description">What it is.</param>
    internal MacFloppyDrive(MacDrives drives, SonyDrive drive, string id, string name, string shortName, string description)
    {
        _drives = drives;
        Drive = drive;
        Id = id;
        Info = new()
        {
            Name = name,
            ShortName = shortName,
            Description = description,
            FloppySize = FloppySize.Inch35,
            Controller = drives.Controller,
            Formats = [.. s_formats, "a2r", "scp", "raw"],
            SaveFormats = s_formats,
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save,
            Blanks = drive.Kind switch
            {
                SonyDriveKind.SingleSided => [s_blank],
                SonyDriveKind.SuperDrive => [s_blankHighDensity, s_blankDoubleSided, s_blank],
                _ => [s_blankDoubleSided, s_blank]
            },
            Tracks = DiskCopyImage.Tracks,
            Sides = drive.IsSingleSided ? 1 : 2
        };
    }

    /// <summary>
    ///  Gets the drive's mechanism.
    /// </summary>
    public SonyDrive Drive { get; }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the 400K or 800K disk of sectors in the drive, if any, as of the last write that ended.
    /// </summary>
    public DiskCopyImage? Disk => Drive.Medium as DiskCopyImage;

    /// <summary>
    ///  Gets the 720K or 1.4 MB disk of sectors in the drive, if any, as of the last write that ended.
    /// </summary>
    public Disk35Disk? MfmDisk => Drive.Disk;

    /// <inheritdoc/>
    public MediaState? Media => Drive.Medium is { } disk
        ? new(_label, _format, disk.IsWriteProtected, disk.IsDirty || Drive.IsTrackWritten)
        : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Reading it puts the sectors written so far in the disk first.
    ///  </para>
    /// </remarks>
    public IMedium? Medium
    {
        get
        {
            _drives.Run();
            Drive.Store();
            return Drive.Medium;
        }
    }

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity => !Drive.IsMotorOn || Drive.Medium is null
        ? DeviceActivity.Idle
        : Drive.IsWriting ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public DiskHead Head => new(
        Drive.IsMotorOn,
        _drives.IsEnabled(this),
        Drive.Track,
        Drive.IsSingleSided ? 0 : Drive.Side,
        Sector: null);

    /// <inheritdoc/>
    public bool HasEjected => _ejected.Count != 0;

    /// <summary>
    ///  Inserts a 400K or 800K disk, in place of any in the drive.
    /// </summary>
    /// <param name="disk">The disk, of one side for a 400K drive.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>DC42</c>.</param>
    /// <exception cref="ArgumentException">The disk has two sides, and the drive one head.</exception>
    public void Insert(DiskCopyImage disk, string label = "", string format = "")
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (disk.Sides != 1 && Drive.IsSingleSided)
        {
            throw new ArgumentException($"{Info.Name} reads 400K disks, and this is an 800K one.", nameof(disk));
        }

        _drives.Run();
        Drive.Insert(disk);
        Inserted(label, format);
    }

    /// <summary>
    ///  Inserts a 720K or 1.4 MB disk, in place of any in the drive.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>IMG</c>.</param>
    /// <exception cref="ArgumentException">
    ///  The drive isn't a 1.4 MB one, or the disk is a 400K or 800K one, which a <see cref="DiskCopyImage"/> holds here.
    /// </exception>
    public void Insert(Disk35Disk disk, string label = "", string format = "")
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (!disk.IsMfm)
        {
            throw new ArgumentException("A 400K or 800K disk is a DiskCopyImage here, with its tags.", nameof(disk));
        }

        if (!Drive.IsSuperDrive)
        {
            string size = disk.IsHighDensity ? "a 1.4 MB" : "an MS-DOS 720K";
            throw new ArgumentException(
                $"{Info.Name} is {(Drive.IsSingleSided ? "a 400K" : "an 800K")} drive, and this is {size} disk.",
                nameof(disk));
        }

        _drives.Run();
        Drive.Insert(disk);
        Inserted(label, format);
    }

    /// <summary>
    ///  Inserts a disk of recorded tracks, from a MOOF or a WOZ image, in place of any in the drive.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>MOOF</c>.</param>
    /// <exception cref="ArgumentException">
    ///  The disk has two sides and the drive one head, or it is a 1.4 MB one and the drive is not.
    /// </exception>
    public void Insert(RecordedDisk35 disk, string label = "", string format = "")
    {
        ArgumentNullException.ThrowIfNull(disk);
        if ((disk.Sides != 1 && Drive.IsSingleSided) || (disk.IsMfm && !Drive.IsSuperDrive))
        {
            throw new ArgumentException(
                $"{Info.Name} is {(Drive.IsSingleSided ? "a 400K" : "an 800K")} drive, and this is {(disk.IsMfm ? "a 1.4 MB" : "an 800K")} disk.",
                nameof(disk));
        }

        _drives.Run();
        Drive.Insert(disk);
        Inserted(label, format);
    }

    /// <summary>
    ///  Takes the disk out, leaving any unsaved changes to the caller.
    /// </summary>
    /// <returns>The disk, or null for an empty drive.</returns>
    public IMedium? Eject()
    {
        _drives.Run();
        if (Drive.Eject() is not { } disk) { return null; }
        MountGeneration = MountGenerations.Next();
        _label = _format = "";
        return disk;
    }

    /// <summary>
    ///  Covers or uncovers the disk's write-protect hole.
    /// </summary>
    /// <param name="writeProtected">Whether the disk is protected.</param>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    public void SetWriteProtected(bool writeProtected)
    {
        _drives.Run();
        Drive.Store();
        Loaded.IsWriteProtected = writeProtected;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        IMedium disk = Loaded;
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
            case DiskCopyImage disk:
                Insert(disk, label, format);
                break;
            case Disk35Disk disk:
                Insert(disk, label, format);
                break;
            case RecordedDisk35 disk:
                Insert(disk, label, format);
                break;
            default:
                string kind = medium?.GetType().Name ?? "null";
                throw new ArgumentException($"{Info.Name} does not take a {kind}.", nameof(medium));
        }
    }

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <inheritdoc/>
    public IReadOnlyList<EjectedMedium> TakeEjected()
    {
        if (_ejected.Count == 0) { return []; }
        EjectedMedium[] ejected = [.. _ejected];
        _ejected.Clear();
        return ejected;
    }

    /// <inheritdoc/>
    public IMedium CreateBlank(string kind, int? size)
    {
        if (size is not null) { throw new ArgumentException($"A blank {kind} disk has one size.", nameof(size)); }
        if (!Info.Blanks.Any(blank => blank.Id == kind))
        {
            throw new ArgumentException($"{Info.Name} makes no {kind} blank.", nameof(kind));
        }

        if (kind == s_blankHighDensity.Id) { return Disk35Disk.Blank(Disk35Format.Mfm1440); }
        int sides = kind == s_blankDoubleSided.Id ? 2 : 1;
        byte[] data = new byte[DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize * sides];
        return DiskCopyImage.Create("Blank", data, [], DiskCopyImage.MacintoshFormat(sides));
    }

    /// <summary>
    ///  Keeps the disk the machine has just ejected, if it has, with what it was called, until the host takes it.
    /// </summary>
    internal void KeepEjected()
    {
        if (Drive.Ejected is not { } disk) { return; }
        _ejected.Add(new(disk, _label, _format));
        Drive.Eject();
        MountGeneration = MountGenerations.Next();
        _label = _format = "";
    }

    private void Inserted(string label, string format)
    {
        MountGeneration = MountGenerations.Next();
        _label = label ?? "";
        _format = format ?? "";
    }

    private IMedium Loaded => Drive.Medium ?? throw new InvalidOperationException($"{Info.Name} is empty.");
}
