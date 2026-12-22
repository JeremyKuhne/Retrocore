// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Writes a 3.5-inch disk as a DiskCopy 4.2 image (see <see cref="DiskCopyImage"/>), which holds all of it, under the
///  name its file takes: <c>IMAGE</c>, as the TOSEC Lisa set names them, or <c>DC42</c>; or as its sectors' data alone,
///  <c>IMG</c> or <c>DSK</c>, which loses the tags.
/// </summary>
/// <remarks>
///  <para>
///   A DiskCopy image has 12 tag bytes for each sector. The Lisa's software needs them, and the Macintosh's file
///   systems write and don't need them, so images of the data alone are for the Macintosh.
///  </para>
/// </remarks>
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
        "IMG" => new("IMG"),
        "DSK" => new("DSK"),
        _ => null,
    };

    /// <summary>
    ///  Gets whether the codec writes the sectors' data alone.
    /// </summary>
    public bool IsRaw => Format is "IMG" or "DSK";

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <param name="extension">Its file's extension, which names the format it saves back as.</param>
    /// <returns>The disk and the codec that writes it back.</returns>
    /// <exception cref="InvalidDataException">The image is not a DiskCopy 4.2 image of a 3.5-inch disk.</exception>
    public static (DiskCopyImage Disk, DiskCopyCodec Codec) Load(ReadOnlySpan<byte> image, string extension) =>
        (DiskCopyImage.Load(image), For(extension) is { IsRaw: false } codec ? codec : new("DC42"));

    /// <summary>
    ///  Reads an image that a Macintosh takes: a DiskCopy 4.2 image, or the data of a 400K or 800K disk alone.
    /// </summary>
    /// <param name="image">The image's bytes, whose size says which it is.</param>
    /// <param name="extension">Its file's extension, which names the format it saves back as.</param>
    /// <returns>The disk and the codec that writes it back.</returns>
    /// <exception cref="InvalidDataException">The image is neither.</exception>
    public static (DiskCopyImage Disk, DiskCopyCodec Codec) LoadMacintosh(ReadOnlySpan<byte> image, string extension)
    {
        const int SideSize = DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize;
        if (image.Length is not (SideSize or (2 * SideSize))) { return Load(image, extension); }
        byte format = DiskCopyImage.MacintoshFormat(image.Length / SideSize);
        DiskCopyImage disk = DiskCopyImage.Create("", image, [], format);
        return (disk, For(extension) is { IsRaw: true } codec ? codec : new("IMG"));
    }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != DiskCopyImage.SnapshotKind)
        {
            throw new ArgumentException($"A DiskCopy image holds a 3.5-inch disk, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        if (!IsRaw) { return new(snapshot.Image.ToArray(), []); }
        DiskCopyImage disk = DiskCopyImage.Load(snapshot.Image.Span);
        return new(disk.Data.ToArray(), [])
        {
            Notes = disk.Tags.ContainsAnyExcept((byte)0) ? [$"{Format} does not keep the sectors' tags."] : []
        };
    }
}
