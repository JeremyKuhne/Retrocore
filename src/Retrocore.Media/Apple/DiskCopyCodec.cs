// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Writes a 3.5-inch disk as a DiskCopy 4.2 image (see <see cref="DiskCopyImage"/>), which holds all of it, under the
///  name its file takes: <c>IMAGE</c>, as the TOSEC Lisa set names them, or <c>DC42</c>.
/// </summary>
public sealed class DiskCopyCodec : IImageCodec
{
    /// <summary>
    ///  Creates the codec.
    /// </summary>
    /// <param name="format">The format's name, such as <c>IMAGE</c>.</param>
    public DiskCopyCodec(string format) => Format = format;

    /// <inheritdoc/>
    public string Format { get; }

    /// <summary>
    ///  Gets the codec for an image file's extension.
    /// </summary>
    /// <param name="extension">The extension, with or without its dot, such as <c>.image</c>.</param>
    /// <returns>The codec, or null for an extension that is not a DiskCopy image's.</returns>
    public static DiskCopyCodec? For(string extension) => extension.TrimStart('.').ToUpperInvariant() switch
    {
        "IMAGE" => new("IMAGE"),
        "DC42" => new("DC42"),
        _ => null,
    };

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <param name="extension">Its file's extension, which names the format it saves back as.</param>
    /// <returns>The disk and the codec that writes it back.</returns>
    /// <exception cref="InvalidDataException">The image is not a DiskCopy 4.2 image of a 3.5-inch disk.</exception>
    public static (DiskCopyImage Disk, DiskCopyCodec Codec) Load(ReadOnlySpan<byte> image, string extension) =>
        (DiskCopyImage.Load(image), For(extension) ?? new("DC42"));

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != DiskCopyImage.SnapshotKind)
        {
            throw new ArgumentException($"A DiskCopy image holds a 3.5-inch disk, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        return new(snapshot.Image.ToArray(), []);
    }
}
