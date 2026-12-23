// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Alto;

// The drive as a device that holds a pack: what is in it, and loading, unloading and saving it.
public sealed partial class TridentDrive : IDiskDrive, IMediumSlot, IBlankMediumSource
{
    // The two models' images differ only in size.
    private static readonly string[] s_formats = [TridentModel.T80.Format, TridentModel.T300.Format];

    private static readonly BlankMedium s_blank80 = new()
    {
        Id = "80",
        Label = "T-80 pack",
        Description = "36,675 sectors, for TFU's Certify and Erase to write",
        Formats = [s_formats[0]]
    };

    private static readonly BlankMedium s_blank300 = new()
    {
        Id = "300",
        Label = "T-300 pack",
        Description = "139,365 sectors, for TFU's Certify and Erase to write",
        Formats = [s_formats[1]]
    };

    private string _label = "";
    private string _format = "";

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A pack is saved in its own model's format alone.
    ///  </para>
    /// </remarks>
    public DeviceInfo Info => new()
    {
        Name = $"Trident {Number}",
        Description = Pack is null ? "Century Data Trident T-80 or T-300 drive" : $"Century Data Trident {Model.Name} drive",
        Controller = "the Trident controller",
        Formats = s_formats,
        SaveFormats = Pack is null ? s_formats : [Model.Format],
        Blanks = [s_blank80, s_blank300],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = TridentModel.Cylinders,
        Sides = Model.Heads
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
    /// <remarks>The spindle turns while a pack is loaded.</remarks>
    public DiskHead Head
    {
        get
        {
            bool selected = _controller.SelectedDrive == this;
            int? sector = selected && Ready ? _controller.Sector : null;
            return new(Pack is not null, selected, Cylinder, SelectedHead, sector);
        }
    }

    /// <summary>
    ///  Loads a pack, taking out the one in the drive.
    /// </summary>
    /// <param name="pack">The pack, of either model.</param>
    /// <param name="label">What the host calls it, such as its file's path.</param>
    /// <param name="format">Its image format.</param>
    /// <param name="changed">Whether it has changes its image lacks.</param>
    public void Insert(TridentPack pack, string label, string format, bool changed = false)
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
            medium as TridentPack ?? throw new ArgumentException($"{Info.Name} does not take a {medium.GetType().Name}.", nameof(medium)),
            label,
            format);
    }

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <summary>
    ///  Takes the pack out; the drive is no longer on line.
    /// </summary>
    /// <returns>The pack, or null when the drive was empty.</returns>
    public TridentPack? Eject()
    {
        TridentPack? pack = Pack;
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
    ///  Sets the pack's write protection, the drive's Read Only switch.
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
        TridentModel model = kind switch
        {
            "80" => TridentModel.T80,
            "300" => TridentModel.T300,
            _ => throw new ArgumentException($"{Info.Name} makes no {kind} blank.", nameof(kind))
        };

        return size is null
            ? new TridentPack(model)
            : throw new ArgumentException("A blank pack has one size.", nameof(size));
    }

    // The heads load on cylinder 0 as the pack comes up to speed; the twenty seconds of that aren't modeled.
    private void Load(TridentPack pack, string label, string format)
    {
        Eject();
        Pack = pack;
        Model = pack.Model;
        _deviceCheck = false;
        _offset = false;
        _settleCycles = 0;
        Cylinder = 0;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }
}
