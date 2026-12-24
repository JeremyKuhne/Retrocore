// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media;

/// <summary>
///  Reads and writes DiskCopy 4.2 images of 720K and 1440K MFM disks, which a SuperDrive takes.
/// </summary>
/// <remarks>
///  <para>
///   The image is as <see cref="DiskCopyImage"/>'s, with 2 as its encoding for 720K and 3 for 1440K, the format byte of
///   a Macintosh's two-sided disk, and no tags, which an MFM disk's sectors don't have. The sectors are in the order of
///   the disk's blocks.
///  </para>
/// </remarks>
internal static class DiskCopyMfmImage
{
    private const int DataSizeOffset = 0x40;
    private const int TagSizeOffset = 0x44;
    private const int ChecksumOffset = 0x48;
    private const int EncodingOffset = 0x50;
    private const int FormatOffset = 0x51;
    private const int VersionOffset = 0x52;

    /// <summary>
    ///  The longest name that an image has a place for.
    /// </summary>
    private const int NameLength = 63;

    private const byte Encoding720K = 2;
    private const byte Encoding1440K = 3;

    /// <summary>
    ///  Gets whether a file is such an image, by its header and size.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsImage(ReadOnlySpan<byte> image) =>
        image.Length > DiskCopyImage.HeaderSize
            && image[0] <= NameLength
            && image[VersionOffset] == 1
            && image[VersionOffset + 1] == 0
            && SizeOf(image[EncodingOffset]) is { } size
            && BinaryPrimitives.ReadUInt32BigEndian(image[DataSizeOffset..]) == size
            && BinaryPrimitives.ReadUInt32BigEndian(image[TagSizeOffset..]) == 0
            && image.Length == DiskCopyImage.HeaderSize + size;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image, for which <see cref="IsImage"/> is true.</param>
    /// <returns>The disk and its name in the image.</returns>
    /// <exception cref="InvalidDataException">The checksum doesn't match the data.</exception>
    internal static (Disk35Disk Disk, string Name) Read(ReadOnlySpan<byte> image)
    {
        ReadOnlySpan<byte> data = image[DiskCopyImage.HeaderSize..];
        if (DiskCopyImage.Checksum(data) != BinaryPrimitives.ReadUInt32BigEndian(image[ChecksumOffset..]))
        {
            throw new InvalidDataException("The image's checksums don't match its contents.");
        }

        return (Disk35Disk.Load(data), Encoding.Latin1.GetString(image.Slice(1, image[0])));
    }

    /// <summary>
    ///  Writes an image.
    /// </summary>
    /// <param name="blocks">The disk's blocks, 720K or 1440K of them.</param>
    /// <param name="name">The disk's name, up to 63 characters.</param>
    /// <returns>The image.</returns>
    internal static byte[] Write(ReadOnlySpan<byte> blocks, string name)
    {
        byte[] image = new byte[DiskCopyImage.HeaderSize + blocks.Length];
        byte[] bytes = Encoding.Latin1.GetBytes(name);
        image[0] = (byte)bytes.Length;
        bytes.CopyTo(image, 1);
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(DataSizeOffset), (uint)blocks.Length);
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(ChecksumOffset), DiskCopyImage.Checksum(blocks));
        image[EncodingOffset] = blocks.Length == SizeOf(Encoding720K) ? Encoding720K : Encoding1440K;
        image[FormatOffset] = DiskCopyImage.MacintoshFormat(sides: 2);
        image[VersionOffset] = 1;
        blocks.CopyTo(image.AsSpan(DiskCopyImage.HeaderSize));
        return image;
    }

    /// <summary>
    ///  Gets whether a disk's blocks are as many as an MFM disk's.
    /// </summary>
    /// <param name="length">The blocks' bytes.</param>
    /// <returns>Whether they are.</returns>
    internal static bool IsSize(int length) => length == SizeOf(Encoding720K) || length == SizeOf(Encoding1440K);

    private static int? SizeOf(byte encoding) => encoding switch
    {
        Encoding720K => Disk35Disk.BlocksOf(Disk35Format.Mfm720) * DiskCopyImage.SectorSize,
        Encoding1440K => Disk35Disk.BlocksOf(Disk35Format.Mfm1440) * DiskCopyImage.SectorSize,
        _ => null
    };
}
