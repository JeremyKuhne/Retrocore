// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The whole of an image, to edit as its file's bytes.
/// </summary>
/// <param name="on">The image.</param>
internal sealed class ImageTarget(ImageLocation on) : EditTarget(on, "")
{
    /// <inheritdoc/>
    internal override string Title => On.Image.Name;

    /// <inheritdoc/>
    internal override byte[] Read(ImageEdit edit) => edit.Bytes;

    /// <inheritdoc/>
    internal override byte[] Store(ImageEdit edit, byte[] contents)
    {
        edit.CheckWritable();
        edit.Apply("Edit Bytes", contents);
        return contents;
    }
}
