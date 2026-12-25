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
///  <para>
///   The Macintosh SE FDHD's and Classic's MFM disks, 720K and 1440K, are <see cref="Disk35Disk"/>s, which it writes
///   in the same formats. They have no tags, and the name that DiskCopy gave the image is the codec's to keep.
///  </para>
///  <para>
///   Of a <see cref="RecordedDisk35"/> it writes the sectors that read, and lists the others.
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
    ///  Gets the name that a DiskCopy image of an MFM disk is written with, that of the image it was read from. The
    ///  other disks keep theirs.
    /// </summary>
    public string Name { get; init; } = "";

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
    ///  Reads an image that a Macintosh takes: a DiskCopy 4.2 image, or the data of a 400K, 800K, 720K or 1440K disk
    ///  alone.
    /// </summary>
    /// <param name="image">The image's bytes, whose size says which it is.</param>
    /// <param name="extension">Its file's extension, which names the format it saves back as.</param>
    /// <returns>
    ///  The disk, a <see cref="Disk35Disk"/> for the last two sizes and a <see cref="DiskCopyImage"/> for the others, and
    ///  the codec that writes it back.
    /// </returns>
    /// <exception cref="InvalidDataException">The image is neither.</exception>
    public static (IMedium Disk, DiskCopyCodec Codec) LoadMacintosh(ReadOnlySpan<byte> image, string extension)
    {
        const int SideSize = DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize;
        DiskCopyCodec raw = For(extension) is { IsRaw: true } named ? named : new("IMG");
        if (image.Length is SideSize or (2 * SideSize))
        {
            byte format = DiskCopyImage.MacintoshFormat(image.Length / SideSize);
            return (DiskCopyImage.Create("", image, [], format), raw);
        }

        if (image.Length % DiskCopyImage.SectorSize == 0
            && image.Length / DiskCopyImage.SectorSize is int blocks
            && (blocks == Disk35Disk.BlocksOf(Disk35Format.Mfm720) || blocks == Disk35Disk.BlocksOf(Disk35Format.Mfm1440)))
        {
            return (Disk35Disk.Load(image), raw);
        }

        if (!DiskCopyMfmImage.IsImage(image)) { return Load(image, extension); }
        (Disk35Disk disk, string name) = DiskCopyMfmImage.Read(image);
        return (disk, new(For(extension) is { IsRaw: false } codec ? codec.Format : "DC42") { Name = name });
    }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind == TwoImgContainer.SnapshotKind)
        {
            _ = TwoImgContainer.Read(snapshot.Image.Span, out ReadOnlySpan<byte> blocks, out _);
            return new(IsRaw ? blocks.ToArray() : DiskCopyMfmImage.Write(blocks, Name), []);
        }

        if (snapshot.Kind is RecordedDisk35.WozSnapshotKind or RecordedDisk35.MoofSnapshotKind)
        {
            RecordedDisk35 recorded = RecordedDisk35.Load(snapshot.Image.Span, writable: true);
            RecordedSectors35 sectors = RecordedSectors35.Read(recorded);
            (IReadOnlyList<string> losses, IReadOnlyList<string> notes) = sectors.Lacks(Format, keepsTags: !IsRaw);
            byte[] image = IsRaw
                ? sectors.Data
                : recorded.IsMfm ? DiskCopyMfmImage.Write(sectors.Data, Name) : sectors.ToDiskCopy(Name).ToImage();

            return new(image, losses) { Notes = [.. notes, .. recorded.OtherChunksNotes] };
        }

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
