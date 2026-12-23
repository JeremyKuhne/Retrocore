// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Desktop;

/// <summary>
///  A file of an image, to edit.
/// </summary>
/// <param name="on">Where it is.</param>
/// <param name="file">The file, as its volume lists it.</param>
internal sealed class FileTarget(ImageLocation on, MediaFile file) : EditTarget(on, file.Path)
{
    /// <inheritdoc/>
    internal override string Title => file.Name;

    /// <inheritdoc/>
    internal override byte[] Read(ImageEdit edit) => new VolumeEditor(edit, Number).Volume.Read(file.Path);

    /// <inheritdoc/>
    internal override byte[] Store(ImageEdit edit, byte[] contents)
    {
        VolumeEditor volume = new(edit, Number);
        volume.Change(on => on.Write(file.Path, contents, overwrite: true));
        byte[] now = volume.Volume.Read(file.Path);
        volume.Commit($"Edit {file.Name}");
        return now;
    }
}
