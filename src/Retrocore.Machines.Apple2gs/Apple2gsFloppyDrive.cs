// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  A 5.25-inch drive on the <see cref="DiskPort"/>, as the host sees it.
/// </summary>
public sealed class Apple2gsFloppyDrive : IDiskDrive, IMediumSlot
{
    private readonly DiskPort _port;
    private string _label = "";
    private string _format = "";

    /// <summary>
    ///  Creates the drive.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="drive">One or two.</param>
    internal Apple2gsFloppyDrive(DiskPort port, int drive)
    {
        _port = port;
        Drive = drive;
        Id = $"disk525d{drive}";
        Info = new()
        {
            Name = $"5.25 drive {drive}",
            ShortName = $"S6,D{drive}",
            Description = "Apple 5.25 Drive",
            FloppySize = FloppySize.Inch525,
            Controller = "Disk port, slot 6",
            Formats = ["woz", "dsk", "do", "po", "nib", "a2r", "scp", "raw"],
            SaveFormats = ["woz", "dsk", "do", "po"],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
            Tracks = 35,
            Sides = 1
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
    ///  Gets the disk in the drive, turned to the present, or null when it is empty.
    /// </summary>
    public WozDisk? Disk => _port.Disk525(Drive);

    /// <inheritdoc/>
    public IMedium? Medium => Disk;

    /// <inheritdoc/>
    public int MountGeneration => _port.MountGeneration525(Drive);

    /// <inheritdoc/>
    public MediaState? Media =>
        Disk is { } disk ? new(_label, _format, disk.IsWriteProtected, disk.IsDirty) : null;

    /// <inheritdoc/>
    public DeviceActivity Activity => !_port.IsEnabled525(Drive) || Disk is null
        ? DeviceActivity.Idle
        : _port.IsWriting ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The head steps in quarter tracks, so the track can have a fraction.
    ///  </para>
    /// </remarks>
    public DiskHead Head
    {
        get
        {
            bool on = _port.IsEnabled525(Drive);
            return new(on, on, _port.QuarterTrack(Drive) / 4.0, Side: 0, Sector: null);
        }
    }

    /// <summary>
    ///  Inserts a disk, in place of any there.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>WOZ</c>.</param>
    public void Insert(WozDisk disk, string label, string format)
    {
        _port.Mount525(Drive, disk);
        _label = label;
        _format = format;
    }

    /// <summary>
    ///  Ejects the disk, leaving any unsaved changes to the caller.
    /// </summary>
    /// <returns>The disk, or null when the drive was empty.</returns>
    public WozDisk? Eject()
    {
        _label = "";
        _format = "";
        return _port.Eject525(Drive);
    }

    /// <summary>
    ///  Covers or uncovers the disk's write-protect notch.
    /// </summary>
    /// <param name="writeProtected">Whether the disk is protected.</param>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    public void SetWriteProtected(bool writeProtected) => RequireDisk().IsWriteProtected = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole = true)
    {
        WozDisk disk = RequireDisk();
        if (whole) { disk.MarkSaved(); }
        else { disk.MarkChanged(); }
        _label = label;
        _format = format;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) => Insert(
        medium as WozDisk ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)),
        label,
        format);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    private WozDisk RequireDisk() => Disk ?? throw new InvalidOperationException($"{Info.Name} is empty.");
}
