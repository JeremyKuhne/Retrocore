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
internal sealed class SectorTarget(ImageLocation on, int index, string name) : EditTarget(on, index.ToString(CultureInfo.InvariantCulture))
{
    /// <inheritdoc/>
    internal override string Title => name;

    /// <inheritdoc/>
    internal override byte[] Read(ImageEdit edit) => Volume(edit).ReadSector(index);

    /// <inheritdoc/>
    internal override void Check(ImageEdit edit, byte[] contents) => _ = Volume(edit).WriteSector(index, contents);

    /// <inheritdoc/>
    internal override byte[] Store(ImageEdit edit, byte[] contents)
    {
        // Applied as it is, though the volume may not read after it: that is for Undo, or for the next sector to mend.
        edit.CheckWritable();
        edit.Apply($"Edit {name}", Volume(edit).WriteSector(index, contents));
        return contents;
    }

    private ISectorVolume Volume(ImageEdit edit)
    {
        IMediaVolume? volume = MediaRecognizer.Read(edit.Bytes, Path.GetExtension(edit.Path))
            .SelectMany(reading => reading.Volumes)
            .ElementAtOrDefault(Number - 1);

        return volume as ISectorVolume ?? throw new IOException($"{edit.Name} no longer has the volume that {name} is on.");
    }
}
