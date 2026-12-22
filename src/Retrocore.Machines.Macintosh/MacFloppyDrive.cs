// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  One of the Macintosh 128K's and 512K's 400K drives, as a host sees it: its disk, with what the host calls it, and
///  the disks the machine ejected.
/// </summary>
public sealed class MacFloppyDrive : IDiskDrive, IEjectingSlot, IBlankMediumSource
{
    private const byte SingleSidedFormat = 0x02;

    private static readonly BlankMedium s_blank = new()
    {
        Id = "400K",
        Label = "400K disk",
        Description = "One side, 800 sectors, for the Finder to initialize",
        Formats = ["dc42", "image"]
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
    /// <param name="description">What it is.</param>
    internal MacFloppyDrive(MacDrives drives, SonyDrive drive, string id, string name, string description)
    {
        _drives = drives;
        Drive = drive;
        Id = id;
        Info = new()
        {
            Name = name,
            Description = description,
            Controller = "IWM on the logic board",
            Formats = ["dc42", "image"],
            SaveFormats = ["dc42", "image"],
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save,
            Blanks = [s_blank],
            Tracks = DiskCopyImage.Tracks,
            Sides = 1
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
    ///  Gets the disk in the drive, if any, as of the last write that ended.
    /// </summary>
    public DiskCopyImage? Disk => Drive.Medium as DiskCopyImage;

    /// <inheritdoc/>
    public MediaState? Media => Disk is { } disk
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
            return Disk;
        }
    }

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity => !Drive.IsMotorOn || Disk is null
        ? DeviceActivity.Idle
        : Drive.IsWriting ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public DiskHead Head => new(Drive.IsMotorOn, _drives.IsEnabled(this), Drive.Track, Side: 0, Sector: null);

    /// <inheritdoc/>
    public bool HasEjected => _ejected.Count != 0;

    /// <summary>
    ///  Inserts a disk, in place of any in the drive.
    /// </summary>
    /// <param name="disk">The disk, of one side.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>DC42</c>.</param>
    /// <exception cref="ArgumentException">The disk has two sides.</exception>
    public void Insert(DiskCopyImage disk, string label = "", string format = "")
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (disk.Sides != 1)
        {
            throw new ArgumentException($"{Info.Name} reads 400K disks, and this is an 800K one.", nameof(disk));
        }

        _drives.Run();
        Drive.Insert(disk);
        MountGeneration = MountGenerations.Next();
        _label = label ?? "";
        _format = format ?? "";
    }

    /// <summary>
    ///  Takes the disk out, leaving any unsaved changes to the caller.
    /// </summary>
    /// <returns>The disk, or null for an empty drive.</returns>
    public DiskCopyImage? Eject()
    {
        _drives.Run();
        if (Drive.Eject() is not DiskCopyImage disk) { return null; }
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
        DiskCopyImage disk = Loaded;
        if (whole) { disk.MarkSaved(); }
        else { disk.MarkChanged(); }
        _label = label;
        _format = format;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) => Insert(
        medium as DiskCopyImage
            ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)),
        label,
        format);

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
        if (kind != s_blank.Id) { throw new ArgumentException($"{Info.Name} makes no {kind} blank.", nameof(kind)); }
        byte[] data = new byte[DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize];
        return DiskCopyImage.Create("Blank", data, [], SingleSidedFormat);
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

    private DiskCopyImage Loaded => Disk ?? throw new InvalidOperationException($"{Info.Name} is empty.");
}
