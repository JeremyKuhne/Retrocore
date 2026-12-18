// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Alto;

// The drive as a device that holds a pack: what is in it, and loading, unloading and saving it.
public sealed partial class DiabloDrive : IDiskDrive, IMediumSlot
{
    private string _label = "";
    private string _format = "";

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    public DeviceInfo Info => new()
    {
        Name = $"Drive {Number}",
        Description = "Diablo Model 31 cartridge drive",
        Controller = "the disk controller, KADR's drive bit",
        Formats = ["dsk"],
        SaveFormats = ["dsk"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = DiabloPack.Cylinders,
        Sides = DiabloPack.Heads
    };

    /// <inheritdoc/>
    public MediaState? Media => Pack is null ? null : new(_label, _format, Pack.IsWriteProtected, Pack.IsDirty);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => Pack;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity => _controller.ActivityOf(this);

    /// <inheritdoc/>
    /// <remarks>The spindle turns while a pack is loaded (File Ready).</remarks>
    public DiskHead Head
    {
        get
        {
            bool selected = _controller.SelectedDrive == this;
            int? sector = selected && Ready ? _controller.Sector : null;
            return new(Ready, selected, Cylinder, selected ? _controller.Head : 0, sector);
        }
    }

    /// <summary>
    ///  Loads a pack, taking out the one in the drive.
    /// </summary>
    /// <param name="pack">The pack.</param>
    /// <param name="label">What the host calls it, such as its file's path.</param>
    /// <param name="format">Its image format.</param>
    /// <param name="changed">Whether it has changes its image lacks.</param>
    public void Insert(DiabloPack pack, string label, string format, bool changed = false)
    {
        ArgumentNullException.ThrowIfNull(pack);
        if (changed)
        {
            pack.MarkChanged();
        }
        else
        {
            pack.MarkSaved();
        }

        Load(pack, label, format);
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format)
    {
        ArgumentNullException.ThrowIfNull(medium);
        Load(
            medium as DiabloPack ?? throw new ArgumentException($"{Info.Name} does not take a {medium.GetType().Name}.", nameof(medium)),
            label,
            format);
    }

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <summary>
    ///  Takes the pack out; the drive is no longer File Ready.
    /// </summary>
    /// <returns>The pack, or null when the drive was empty.</returns>
    public DiabloPack? Eject()
    {
        DiabloPack? pack = Pack;
        Pack = null;
        _label = "";
        _format = "";
        if (pack is not null)
        {
            MountGeneration = MountGenerations.Next();
        }

        return pack;
    }

    /// <summary>
    ///  Sets the pack's write protection.
    /// </summary>
    /// <param name="writeProtected">Whether the drive may not write it.</param>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    public void SetWriteProtected(bool writeProtected) =>
        (Pack ?? throw new InvalidOperationException($"{Info.Name} is empty.")).IsWriteProtected = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (Pack is null)
        {
            throw new InvalidOperationException($"{Info.Name} is empty.");
        }

        _label = label;
        _format = format;
        if (whole)
        {
            Pack.MarkSaved();
        }
        else
        {
            Pack.MarkChanged();
        }
    }

    private void Load(DiabloPack pack, string label, string format)
    {
        Eject();
        Pack = pack;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }
}
