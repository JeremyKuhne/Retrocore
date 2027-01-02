// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A 3.5-inch drive that moves whole blocks: one of the 3.5 controller's two, an Apple SuperDrive, which takes 400K and
///  800K Apple disks and 720K and 1440K MFM disks, or a UniDisk 3.5 (<see cref="UniDisk35Drive"/>).
/// </summary>
[Stateful]
public abstract partial class Apple2Disk35Drive : IDiskDrive, IEjectingSlot
{
    // The disks a program ejected, until the host takes them.
    [NotState("The disk, which the state keeps itself")]
    private readonly List<EjectedMedium> _ejected = [];
    [NotState("The disk, which the state keeps itself")]
    private string _label = "";
    [NotState("The disk, which the state keeps itself")]
    private string _format = "";
    [NotState("The disk, which the state keeps itself")]
    private int _generation = MountGenerations.Next();
    private bool _isEjectedByProgram;
    [NotState("Set as the machine is built")]
    private DeviceInfo _info;

    /// <summary>
    ///  Creates the drive.
    /// </summary>
    /// <param name="drive">One or two.</param>
    /// <param name="slot">
    ///  The slot to name the drive by too, in a machine that has other 3.5-inch drives, or null in one that has none.
    /// </param>
    private protected Apple2Disk35Drive(int drive, int? slot = null)
    {
        Drive = drive;
        Id = slot is null ? $"disk35d{drive}" : $"slot{slot}disk35d{drive}";
        _info = new()
        {
            Name = slot is null ? $"3.5 drive {drive}" : $"Slot {slot}, 3.5 drive {drive}",
            Description = "Apple SuperDrive: 400K and 800K Apple disks, 720K and 1440K MFM disks",
            FloppySize = FloppySize.Inch35,
            Controller = "Apple II 3.5 Disk Controller Card",
            Formats = [.. Disk35Disk.Extensions],
            SaveFormats = ["po", "2mg", "hdv", "img"],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
            Tracks = 80,
            Sides = 2
        };
    }

    /// <summary>
    ///  Creates a drive that is not the controller's.
    /// </summary>
    /// <param name="drive">Its number among those of its kind, from one.</param>
    /// <param name="id">Its <see cref="IDevice.Id"/>.</param>
    /// <param name="info">What it is.</param>
    private protected Apple2Disk35Drive(int drive, string id, DeviceInfo info)
    {
        Drive = drive;
        Id = id;
        _info = info;
    }

    /// <summary>
    ///  Gets the drive's number, from one, which on the controller is its SmartPort unit.
    /// </summary>
    public int Drive { get; }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Its short name has the slot its card is in now, as the card can be moved.
    ///  </para>
    /// </remarks>
    public DeviceInfo Info
    {
        get
        {
            string shortName = ShortName;
            if (_info.ShortName != shortName) { _info = _info with { ShortName = shortName }; }
            return _info;
        }
    }

    /// <summary>
    ///  Gets the drive's short name.
    /// </summary>
    private protected virtual string ShortName => $"S{Slot},D{Drive}";

    /// <summary>
    ///  Gets the slot the drive's card is in, or that the drive answers as.
    /// </summary>
    private protected abstract int Slot { get; }

    /// <summary>
    ///  Gets the disk in the drive, or null when it is empty.
    /// </summary>
    public abstract Disk35Disk? Disk { get; }

    /// <summary>
    ///  Gets whether a program ejected the disk, which the host may want to know to save it.
    /// </summary>
    public bool EjectedByProgram
    {
        get
        {
            Update();
            return _isEjectedByProgram;
        }
    }

    /// <inheritdoc/>
    public IMedium? Medium => Disk;

    /// <inheritdoc/>
    public int MountGeneration
    {
        get
        {
            Update();
            return _generation;
        }
    }

    /// <inheritdoc/>
    public MediaState? Media => Disk is { } disk ? new(_label, _format, disk.IsReadOnly, disk.IsDirty) : null;

    /// <inheritdoc/>
    public abstract DeviceActivity Activity { get; }

    /// <inheritdoc/>
    public abstract DiskHead Head { get; }

    /// <summary>
    ///  Inserts a disk.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>PO</c>.</param>
    public void Insert(Disk35Disk disk, string label, string format)
    {
        ArgumentNullException.ThrowIfNull(disk);
        Update();
        Load(disk);
        _generation = MountGenerations.Next();
        _label = label;
        _format = format;
        _isEjectedByProgram = false;
    }

    /// <summary>
    ///  Ejects the disk, leaving any unsaved changes to the caller.
    /// </summary>
    /// <returns>The disk, or null when the drive was empty.</returns>
    public Disk35Disk? Eject()
    {
        Disk35Disk? disk = Disk;
        if (disk is not null)
        {
            Unload();
            _generation = MountGenerations.Next();
        }

        _label = "";
        _format = "";
        return disk;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) =>
        Insert(medium as Disk35Disk ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)), label, format);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole = true)
    {
        Disk35Disk disk = Disk ?? throw new InvalidOperationException($"{Info.Name} is empty.");
        if (whole)
        {
            disk.MarkSaved();
        }
        else
        {
            disk.MarkChanged();
        }

        _label = label;
        _format = format;
    }

    /// <summary>
    ///  Sets whether the disk in the drive is write-protected.
    /// </summary>
    /// <param name="writeProtected">Whether it is.</param>
    public void SetWriteProtected(bool writeProtected)
    {
        if (Disk is { } disk) { disk.IsReadOnly = writeProtected; }
    }

    /// <summary>
    ///  Notes what a program did to the disk since the last look: one that it ejected goes to
    ///  <see cref="KeepEjected"/>.
    /// </summary>
    private protected virtual void Update()
    {
    }

    /// <summary>
    ///  Puts a disk in the mechanism, in place of any there.
    /// </summary>
    /// <param name="disk">The disk.</param>
    private protected abstract void Load(Disk35Disk disk);

    /// <summary>
    ///  Takes the disk out of the mechanism.
    /// </summary>
    private protected abstract void Unload();

    /// <summary>
    ///  Keeps a disk that a program ejected, for the host to take.
    /// </summary>
    /// <param name="disk">The disk, which is out of the mechanism.</param>
    private protected void KeepEjected(Disk35Disk disk)
    {
        _ejected.Add(new(disk, _label, _format));
        _generation = MountGenerations.Next();
        _label = "";
        _format = "";
        _isEjectedByProgram = true;
    }

    /// <inheritdoc/>
    public bool HasEjected
    {
        get
        {
            Update();
            return _ejected.Count != 0;
        }
    }

    /// <inheritdoc/>
    public IReadOnlyList<EjectedMedium> TakeEjected()
    {
        Update();
        if (_ejected.Count == 0) { return []; }
        EjectedMedium[] ejected = [.. _ejected];
        _ejected.Clear();
        return ejected;
    }

}
