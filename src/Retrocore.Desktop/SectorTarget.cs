// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A sector of a volume, to edit.
/// </summary>
/// <param name="on">Where it is.</param>
/// <param name="index">Its place in the volume's map.</param>
/// <param name="name">Its name there.</param>
/// <param name="isRaw">Whether the map is of the disk's own sectors, and not of the volume's.</param>
internal sealed class SectorTarget(ImageLocation on, int index, string name, bool isRaw = false) : EditTarget(on, string.Create(CultureInfo.InvariantCulture, $"{(isRaw ? "disk " : "")}{index}"))
{
    // The volume that this last wrote to and what, by which it writes again while nothing else has changed the image, as the
    // volume may not read any more.
    private (byte[] Image, ISectorVolume Volume, byte[] Contents)? _stored;

    /// <summary>
    ///  Gets the sector's place in its volume.
    /// </summary>
    internal int Index => index;

    /// <inheritdoc/>
    internal override string Title => name;

    /// <inheritdoc/>
    internal override byte[] Read(ImageEdit edit) =>
        Stored(edit) is { } stored ? stored.Contents : Volume(edit).ReadSector(index);

    /// <inheritdoc/>
    internal override void Check(ImageEdit edit, byte[] contents) => _ = Volume(edit).WriteSector(index, contents);

    /// <inheritdoc/>
    internal override byte[] Store(ImageEdit edit, byte[] contents)
    {
        // Applied as it is, though the volume may not read after it: that is for Undo to mend.
        edit.CheckWritable();
        ISectorVolume volume = Volume(edit);
        byte[] image = volume.WriteSector(index, contents);
        edit.Apply($"Edit {name}", image);
        _stored = (image, volume, contents);
        return contents;
    }

    // What this last wrote, when the image has nothing else since.
    private (byte[] Image, ISectorVolume Volume, byte[] Contents)? Stored(ImageEdit edit) =>
        _stored is { } stored && edit.Bytes.AsSpan().SequenceEqual(stored.Image) ? stored : null;

    private ISectorVolume Volume(ImageEdit edit)
    {
        // The rest of that volume is as it was, so writing the sector to it gives the image with only that changed.
        if (Stored(edit) is { } stored) { return stored.Volume; }
        if (isRaw)
        {
            MediaImage image = new(edit.Name, On.Image.Path, edit.Bytes, edit.Extension, () => On.Image);
            return image.Sectors(On.Number);
        }

        IMediaVolume? volume = MediaRecognizer.Read(edit.Bytes, edit.Extension)
            .SelectMany(reading => reading.Volumes)
            .ElementAtOrDefault(Number - 1);

        return volume as ISectorVolume ?? throw new IOException($"{edit.Name} no longer has the volume that {name} is on.");
    }
}
