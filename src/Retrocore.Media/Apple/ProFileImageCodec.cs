// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media;

/// <summary>
///  Writes a Lisa ProFile's blocks as one of its images (see <see cref="ProFileImage"/>): raw, each block's tags then
///  its data, as the hardware emulators keep them, or LisaEm's DiskCopy 4.2 image, with the name it had.
/// </summary>
public sealed class ProFileImageCodec : IImageCodec
{
    /// <summary>
    ///  The name a DiskCopy image this codec writes takes when none was read: LisaEm's.
    /// </summary>
    public const string DefaultName = "-not a Macintosh disk-";

    /// <summary>
    ///  Creates the codec.
    /// </summary>
    /// <param name="format">The format's name: <c>DC42</c> or <c>IMAGE</c>.</param>
    /// <param name="isDiskCopy">Whether it writes a DiskCopy 4.2 image; else a raw one.</param>
    /// <param name="name">The DiskCopy image's name.</param>
    public ProFileImageCodec(string format, bool isDiskCopy, string name = DefaultName)
    {
        Format = format;
        IsDiskCopy = isDiskCopy;
        Name = name;
    }

    /// <inheritdoc/>
    public string Format { get; }

    /// <summary>
    ///  Gets whether it writes a DiskCopy 4.2 image; else a raw one.
    /// </summary>
    public bool IsDiskCopy { get; }

    /// <summary>
    ///  Gets the name a DiskCopy image it writes takes.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the codec for an image file's extension: <c>.dc42</c> is a DiskCopy image, and <c>.image</c> a raw one, as
    ///  the hardware emulators name theirs.
    /// </summary>
    /// <param name="extension">The extension, with or without its dot.</param>
    /// <param name="name">
    ///  The name a DiskCopy image takes, such as the one the disk's image had, or null for <see cref="DefaultName"/>.
    /// </param>
    /// <returns>The codec, or null for an extension that is neither.</returns>
    public static ProFileImageCodec? For(string extension, string? name = null)
    {
        return extension.TrimStart('.').ToUpperInvariant() switch
        {
            "DC42" => new("DC42", isDiskCopy: true, name ?? DefaultName),
            "IMAGE" => new("IMAGE", isDiskCopy: false),
            _ => null,
        };
    }

    /// <summary>
    ///  Reads an image, raw or DiskCopy by what it holds, whatever its file is named, with the codec that writes it
    ///  back as it was: <c>DC42</c> for a DiskCopy image, keeping its name, and <c>IMAGE</c> for a raw one.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The blocks and the codec.</returns>
    /// <exception cref="InvalidDataException">The image is neither kind of ProFile image.</exception>
    public static (TaggedBlockDevice Blocks, ProFileImageCodec Codec) Load(ReadOnlySpan<byte> image)
    {
        if (!ProFileImage.IsDiskCopy(image))
        {
            return (ProFileImage.LoadRaw(image), new("IMAGE", isDiskCopy: false));
        }

        string name = Encoding.Latin1.GetString(image.Slice(1, Math.Min((int)image[0], 63)));
        return (ProFileImage.LoadDiskCopy(image), new("DC42", isDiskCopy: true, name));
    }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != TaggedBlockDevice.SnapshotKind)
        {
            throw new ArgumentException($"A ProFile image holds tagged blocks, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        TaggedBlockDevice blocks = TaggedBlockDevice.FromSnapshot(snapshot.Image.Span, snapshot.WriteProtected);
        return new(IsDiskCopy ? ProFileImage.ToDiskCopyImage(blocks, Name) : ProFileImage.ToRawImage(blocks), []);
    }
}
