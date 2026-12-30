// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Sol;

public sealed partial class HeliosDrive : IDiskDrive, IMediumSlot
{
    private HeliosDisk? _disk;
    private string _label = "";
    private string _format = "";

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    public DeviceInfo Info => new()
    {
        Name = $"Unit {Unit}",
        ShortName = $"{Unit}",
        Description = "PerSci 270 8-inch diskette unit",
        FloppySize = FloppySize.Inch8,
        Controller = "the Helios II controller, ports $F0-$F7",
        Formats = ["raw"],
        SaveFormats = ["raw"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = HeliosDisk.Tracks,
        Sides = 1,
    };

    /// <summary>
    ///  Gets the diskette mounted in this unit, or <see langword="null"/> when empty.
    /// </summary>
    public HeliosDisk? Disk => _disk;

    /// <inheritdoc/>
    public MediaState? Media => _disk is null ? null : new(_label, _format, _disk.IsWriteProtected, _disk.IsDirty);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => _disk;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity => _controller.SelectedDrive != this || _disk is null || !_controller.IsHeadLoaded
        ? DeviceActivity.Idle
        : _controller.IsWriting ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public DiskHead Head
    {
        get
        {
            bool selected = _controller.SelectedDrive == this;
            int? sector = selected && _disk is not null ? _controller.CurrentSector : null;
            return new(_disk is not null, selected && _controller.IsHeadLoaded, Track, 0, sector);
        }
    }

    /// <summary>
    ///  Inserts a diskette into this unit.
    /// </summary>
    /// <param name="disk">The Helios II diskette.</param>
    /// <param name="label">Display label or file path.</param>
    /// <param name="format">Image format name.</param>
    /// <param name="changed">Whether the disk starts with unsaved changes.</param>
    public void Insert(HeliosDisk disk, string label, string format = HeliosDiskCodec.Name, bool changed = false)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (changed)
        {
            disk.MarkChanged();
        }
        else
        {
            disk.MarkSaved();
        }

        Load(disk, label, format);
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) => Load(
        medium as HeliosDisk
            ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)),
        label,
        format);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <summary>
    ///  Ejects the diskette from this unit.
    /// </summary>
    /// <returns>The ejected diskette, or <see langword="null"/> when already empty.</returns>
    public HeliosDisk? Eject()
    {
        HeliosDisk? disk = _disk;
        _controller.NotifyDiskRemoved(this);
        _disk = null;
        _label = "";
        _format = "";
        if (disk is not null)
        {
            MountGeneration = MountGenerations.Next();
        }

        return disk;
    }

    /// <summary>
    ///  Sets the mounted diskette's write-protect state.
    /// </summary>
    /// <param name="writeProtected">Whether writing is inhibited.</param>
    /// <exception cref="InvalidOperationException">The unit is empty.</exception>
    public void SetWriteProtected(bool writeProtected) =>
        (_disk ?? throw new InvalidOperationException($"{Info.Name} is empty.")).IsWriteProtected = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (_disk is null)
        {
            throw new InvalidOperationException($"{Info.Name} is empty.");
        }

        _label = label;
        _format = format;
        if (whole)
        {
            _disk.MarkSaved();
        }
        else
        {
            _disk.MarkChanged();
        }
    }

    private void Load(HeliosDisk disk, string label, string format)
    {
        Eject();
        _disk = disk;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }
}
