// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Alto;

// The drive as a device that holds a pack: what is in it, and loading, unloading and saving it.
public sealed partial class DiabloDrive : IDiskDrive, IMediumSlot, IBlankMediumSource
{
    // Both are the same format, whose size gives the model; .dsk44 is ContrAlto's extension for a Model 44's.
    private static readonly string[] s_formats = ["dsk", "dsk44"];

    private static readonly BlankMedium s_blank31 = new()
    {
        Id = "31",
        Label = "Model 31 pack",
        Description = "4,872 sectors, for CopyDisk or the operating system's Install to write",
        Formats = ["dsk"]
    };

    private static readonly BlankMedium s_blank44 = new()
    {
        Id = "44",
        Label = "Model 44 pack",
        Description = "9,744 sectors, for CopyDisk or the operating system's Install to write",
        Formats = s_formats
    };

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
        Description = Model == DiabloModel.Model31
            ? "Diablo Model 31 cartridge drive"
            : $"Diablo Model 44, the {(IsFixed ? "fixed" : "removable")} pack",
        Controller = "the disk controller, KADR's drive bit",
        Formats = s_formats,
        SaveFormats = s_formats,
        Blanks = Blanks,
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = Model.Cylinders,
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
    /// <exception cref="ArgumentException">The pack is the other model's.</exception>
    public void Insert(DiabloPack pack, string label, string format, bool changed = false)
    {
        ArgumentNullException.ThrowIfNull(pack);
        ThrowIfNotTaken(pack);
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

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every word is 0, headers and labels too, until the Alto writes the pack.
    ///  </para>
    /// </remarks>
    public IMedium CreateBlank(string kind, int? size)
    {
        if (!Info.Blanks.Any(blank => blank.Id == kind))
        {
            throw new ArgumentException($"{Info.Name} makes no {kind} blank.", nameof(kind));
        }

        return size is null
            ? new DiabloPack(kind == s_blank44.Id ? DiabloModel.Model44 : DiabloModel.Model31)
            : throw new ArgumentException("A blank pack has one size.", nameof(size));
    }

    // The blanks of the models whose packs the drive takes now, its own first.
    private BlankMedium[] Blanks => Model == DiabloModel.Model31
        ? _controller.Takes(this, DiabloModel.Model44) ? [s_blank31, s_blank44] : [s_blank31]
        : _controller.Takes(this, DiabloModel.Model31) ? [s_blank44, s_blank31] : [s_blank44];

    private void ThrowIfNotTaken(DiabloPack pack)
    {
        if (!_controller.Takes(this, pack.Model))
        {
            string drives = Model == DiabloModel.Model31 ? "Model 31 drives" : "a Model 44";
            throw new ArgumentException(
                $"This is a pack for a Diablo {pack.Model.Name}, and this Alto has {drives}"
                    + (_controller.FollowsPacks ? ", as its other pack needs." : "."),
                nameof(pack));
        }
    }

    private void Load(DiabloPack pack, string label, string format)
    {
        ThrowIfNotTaken(pack);
        Eject();
        _controller.Use(pack.Model);
        Pack = pack;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }
}
