// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Writes a Disk II disk as a sector image: of 16 sectors a track, <c>.dsk</c> or <c>.do</c> in DOS's sector order
///  and <c>.po</c> (or a <c>.dsk</c> found to be in it) in ProDOS's; of 13, <c>.d13</c> in the order of their numbers.
/// </summary>
/// <remarks>
///  <para>
///   A sector image is guest-equivalent while every track is standard: the machine reads back the same sectors. What
///   it cannot hold is listed, as <see cref="SectorDiskReader"/> finds it. A sector that DOS 3.2 formatted and nothing
///   wrote is the exception: the machine can't read it on the disk, and reads zeros from the image, which a note says.
///  </para>
/// </remarks>
/// <param name="format">The format's name, such as <c>DSK</c>, or <c>D13</c> for 13 sectors a track.</param>
/// <param name="proDosOrder">Whether the image is in ProDOS's sector order, which a <c>.d13</c> never is.</param>
public sealed class SectorImageCodec(string format, bool proDosOrder) : IImageCodec
{
    /// <summary>
    ///  The name of the format with 13 sectors a track, for the disks of DOS 3.1 to 3.2.1.
    /// </summary>
    internal const string ThirteenSector = "D13";

    /// <inheritdoc/>
    public string Format { get; } = format;

    /// <summary>
    ///  Gets whether the image is in ProDOS's sector order.
    /// </summary>
    public bool ProDosOrder { get; } = proDosOrder;

    /// <summary>
    ///  Gets how many sectors each of the image's tracks has, 13 or 16.
    /// </summary>
    public int SectorsPerTrack => Format == ThirteenSector ? 13 : 16;

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != WozDisk.SnapshotKind)
        {
            throw new ArgumentException($"A sector image holds a Disk II disk, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        WozDisk disk = WozDisk.Load(snapshot.Image.Span, writable: true);
        SectorImage image = SectorsPerTrack == 13
            ? SectorDiskReader.DecodeThirteenSector(disk)
            : SectorDiskReader.Decode(disk, ProDosOrder);

        return new(image.Bytes, image.Losses) { Notes = image.Notes };
    }
}
