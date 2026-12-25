// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media;

/// <summary>
///  Reads and writes the Lisa's ProFile hard disk images: each block's 20 tag bytes and 512 data bytes.
/// </summary>
/// <remarks>
///  <para>
///   Two kinds are in use. A raw image, as the hardware ProFile emulators (IDEFile, ESProFile, Cameo/Aphid) keep
///   theirs and usually named <c>.image</c>, is each block's 20 tags then its 512 data bytes, 532 bytes a block, in
///   the order the Lisa numbers the blocks; a 5 MB ProFile's 9,728 blocks make 5,175,296 bytes. It has no signature,
///   so <see cref="IsRaw"/> goes by its size, its name or a boot block. LisaEm keeps its ProFiles in DiskCopy 4.2
///   images (see <see cref="DiskCopyImage"/>) with 20 tag bytes for each block, encoding 3 and format byte
///   <c>$96</c>, and with the blocks of each group of 16 in a 5:1 interleave: block 1 is the image's sector 13, block
///   2 its sector 10, and so on (LisaEm's <c>profile.c</c>, <c>deinterleave5</c>), so its blocks are whole groups of
///   16, as every ProFile's are. Its checksums are written as DiskCopy's, the tag checksum leaving out the first
///   sector's tags, but not checked when it is read: LisaEm never checks them, and rewrites them only when it closes
///   the image, so one left open when LisaEm stopped holds stale ones.
///  </para>
/// </remarks>
public static class ProFileImage
{
    /// <summary>
    ///  A block's tag bytes.
    /// </summary>
    public const int TagSize = 20;

    /// <summary>
    ///  A block's data bytes.
    /// </summary>
    public const int BlockSize = 512;

    /// <summary>
    ///  A raw image's bytes for each block: its tags, then its data.
    /// </summary>
    public const int RawBlockSize = TagSize + BlockSize;

    /// <summary>
    ///  The blocks of a 5 MB ProFile.
    /// </summary>
    public const int FiveMegabyteBlocks = 9728;

    /// <summary>
    ///  The DiskCopy encoding byte LisaEm gives its hard disk images.
    /// </summary>
    public const byte DiskCopyEncoding = 3;

    /// <summary>
    ///  The DiskCopy format byte LisaEm gives its hard disk images.
    /// </summary>
    public const byte DiskCopyFormat = 0x96;

    // Where a block's tags have its file, and the file that the boot ROM starts, by "Lisa Boot ROM Manual", version 1.3.
    private const int BootTag = 4;
    private const ushort BootFile = 0xAAAA;

    // For each block of a group of 16, the sector of the group a DiskCopy image keeps it in.
    private static ReadOnlySpan<byte> DiskCopySectors => [0, 13, 10, 7, 4, 1, 14, 11, 8, 5, 2, 15, 12, 9, 6, 3];

    /// <summary>
    ///  Reads a DiskCopy 4.2 image with 20-byte tags, or else a raw image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The blocks, not yet written.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is neither: not a DiskCopy 4.2 image of whole groups of 16 blocks with 20 tag bytes each, nor a
    ///  whole number of raw 532-byte blocks.
    /// </exception>
    public static TaggedBlockDevice Load(ReadOnlySpan<byte> image) =>
        IsDiskCopy(image) ? LoadDiskCopy(image) : LoadRaw(image);

    /// <summary>
    ///  Reads a raw image.
    /// </summary>
    /// <param name="image">The image: each block's tags then its data, in block order.</param>
    /// <returns>The blocks, not yet written.</returns>
    /// <exception cref="InvalidDataException">The image is not one or more whole 532-byte blocks.</exception>
    public static TaggedBlockDevice LoadRaw(ReadOnlySpan<byte> image)
    {
        if (image.IsEmpty || image.Length % RawBlockSize != 0)
        {
            throw new InvalidDataException("A raw ProFile image is whole 532-byte blocks.");
        }

        int blocks = image.Length / RawBlockSize;
        byte[] data = new byte[blocks * BlockSize];
        byte[] tags = new byte[blocks * TagSize];
        for (int block = 0; block < blocks; block++)
        {
            ReadOnlySpan<byte> source = image.Slice(block * RawBlockSize, RawBlockSize);
            source[..TagSize].CopyTo(tags.AsSpan(block * TagSize));
            source[TagSize..].CopyTo(data.AsSpan(block * BlockSize));
        }

        return new TaggedBlockDevice(data, tags, TagSize);
    }

    /// <summary>
    ///  Reads a DiskCopy 4.2 image with 20-byte tags, as LisaEm writes, without checking its checksums.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The blocks, in the Lisa's order, not yet written.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not a DiskCopy 4.2 image of whole groups of 16 blocks with 20 tag bytes each.
    /// </exception>
    public static TaggedBlockDevice LoadDiskCopy(ReadOnlySpan<byte> image)
    {
        if (!IsDiskCopy(image))
        {
            throw new InvalidDataException("This is not a DiskCopy 4.2 image of a ProFile.");
        }

        int blocks = (int)(BinaryPrimitives.ReadUInt32BigEndian(image[0x40..]) / BlockSize);
        ReadOnlySpan<byte> sectorData = image.Slice(DiskCopyImage.HeaderSize, blocks * BlockSize);
        ReadOnlySpan<byte> sectorTags = image.Slice(DiskCopyImage.HeaderSize + (blocks * BlockSize), blocks * TagSize);
        byte[] data = new byte[blocks * BlockSize];
        byte[] tags = new byte[blocks * TagSize];
        for (int block = 0; block < blocks; block++)
        {
            int sector = SectorOf(block);
            sectorData.Slice(sector * BlockSize, BlockSize).CopyTo(data.AsSpan(block * BlockSize));
            sectorTags.Slice(sector * TagSize, TagSize).CopyTo(tags.AsSpan(block * TagSize));
        }

        return new TaggedBlockDevice(data, tags, TagSize);
    }

    /// <summary>
    ///  Writes a raw image.
    /// </summary>
    /// <param name="device">The blocks, with 20 tag bytes each.</param>
    /// <returns>The image: each block's tags then its data, in block order.</returns>
    /// <exception cref="ArgumentException">The blocks don't carry 20 tag bytes.</exception>
    public static byte[] ToRawImage(ITaggedBlockDevice device)
    {
        CheckTags(device);
        int blocks = checked((int)device.BlockCount);
        byte[] image = new byte[checked(blocks * RawBlockSize)];
        for (int block = 0; block < blocks; block++)
        {
            Span<byte> destination = image.AsSpan(block * RawBlockSize, RawBlockSize);
            device.ReadTags((uint)block, destination[..TagSize]);
            device.ReadBlock((uint)block, destination[TagSize..]);
        }

        return image;
    }

    /// <summary>
    ///  Writes a DiskCopy 4.2 image as LisaEm does, its blocks interleaved and its checksums set.
    /// </summary>
    /// <param name="device">The blocks, with 20 tag bytes each.</param>
    /// <param name="name">The image's name, up to 63 characters.</param>
    /// <returns>The image.</returns>
    /// <exception cref="ArgumentException">
    ///  The blocks don't carry 20 tag bytes, or are not whole groups of 16.
    /// </exception>
    /// <exception cref="ArgumentOutOfRangeException">The name is longer than 63 characters.</exception>
    public static byte[] ToDiskCopyImage(ITaggedBlockDevice device, string name)
    {
        CheckTags(device);
        if (device.BlockCount % 16 != 0)
        {
            throw new ArgumentException("A DiskCopy image interleaves whole groups of 16 blocks.", nameof(device));
        }

        ArgumentNullException.ThrowIfNull(name);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(name.Length, 63, nameof(name));
        int blocks = checked((int)device.BlockCount);
        int dataSize = checked(blocks * BlockSize);
        int tagSize = blocks * TagSize;
        byte[] image = new byte[checked(DiskCopyImage.HeaderSize + dataSize + tagSize)];
        Span<byte> sectorData = image.AsSpan(DiskCopyImage.HeaderSize, dataSize);
        Span<byte> sectorTags = image.AsSpan(DiskCopyImage.HeaderSize + dataSize, tagSize);
        for (int block = 0; block < blocks; block++)
        {
            int sector = SectorOf(block);
            device.ReadBlock((uint)block, sectorData.Slice(sector * BlockSize, BlockSize));
            device.ReadTags((uint)block, sectorTags.Slice(sector * TagSize, TagSize));
        }

        byte[] nameBytes = Encoding.Latin1.GetBytes(name);
        image[0] = (byte)nameBytes.Length;
        nameBytes.CopyTo(image, 1);
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(0x40), (uint)dataSize);
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(0x44), (uint)tagSize);
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(0x48), DiskCopyImage.Checksum(sectorData));
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(0x4C), DiskCopyImage.Checksum(sectorTags[TagSize..]));
        image[0x50] = DiskCopyEncoding;
        image[0x51] = DiskCopyFormat;
        image[0x52] = 1;
        return image;
    }

    /// <summary>
    ///  Writes changed blocks in the kind of image they were read from; a DiskCopy one keeps its name.
    /// </summary>
    /// <param name="image">The image they were read from, which is not changed.</param>
    /// <param name="device">The blocks, as many as the image's, with 20 tag bytes each.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">
    ///  The blocks don't carry 20 tag bytes, or are more or fewer than the image's.
    /// </exception>
    public static byte[] Replace(ReadOnlySpan<byte> image, ITaggedBlockDevice device)
    {
        CheckTags(device);
        bool isDiskCopy = IsDiskCopy(image);
        int header = isDiskCopy ? DiskCopyImage.HeaderSize : 0;
        if (image.Length - header != (long)device.BlockCount * RawBlockSize)
        {
            throw new ArgumentException("The image has another number of blocks.", nameof(device));
        }

        if (!isDiskCopy) { return ToRawImage(device); }
        byte[] changed = ToDiskCopyImage(device, name: "");
        image[..0x48].CopyTo(changed);
        image[0x50..0x54].CopyTo(changed.AsSpan(0x50));
        return changed;
    }

    /// <summary>
    ///  Gets whether an image reads as a ProFile's raw blocks, which have no signature.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="extension">Its extension, with or without its dot, or null.</param>
    /// <returns>
    ///  True for whole blocks that are named <c>.image</c>, as the hardware emulators name theirs, or start with a block
    ///  whose tags say that a Lisa boots from it, or are as many as a 5 MB or 10 MB drive's. Those sizes are also whole
    ///  blocks of 512 bytes, so they do not count for one named <c>.hda</c>, <c>.hdv</c>, <c>.img</c> or <c>.po</c>.
    /// </returns>
    public static bool IsRaw(ReadOnlySpan<byte> image, string? extension = null)
    {
        if (image.IsEmpty || image.Length % RawBlockSize != 0) { return false; }
        int blocks = image.Length / RawBlockSize;
        string kind = (extension ?? "").TrimStart('.').ToUpperInvariant();
        return kind == "IMAGE"
            || (blocks is FiveMegabyteBlocks or 2 * FiveMegabyteBlocks && kind is not ("HDA" or "HDV" or "IMG" or "PO"))
            || BinaryPrimitives.ReadUInt16BigEndian(image[BootTag..]) == BootFile;
    }

    /// <summary>
    ///  Gets the sector of a DiskCopy image that holds a block: the 5:1 interleave within each group of 16.
    /// </summary>
    /// <param name="block">The block, as the Lisa numbers it.</param>
    /// <returns>The image's sector.</returns>
    public static int SectorOf(int block) => (block & ~15) | DiskCopySectors[block & 15];

    /// <summary>
    ///  Gets whether an image is a DiskCopy 4.2 image of a ProFile: whole groups of 16 blocks, with 20 tag bytes each.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>
    ///  True for a DiskCopy image that <see cref="LoadDiskCopy"/> reads; false for any other, a raw one too.
    /// </returns>
    public static bool IsDiskCopy(ReadOnlySpan<byte> image)
    {
        if (image.Length < DiskCopyImage.HeaderSize || image[0] > 63 || image[0x52] != 1 || image[0x53] != 0)
        {
            return false;
        }

        uint dataSize = BinaryPrimitives.ReadUInt32BigEndian(image[0x40..]);
        uint tagSize = BinaryPrimitives.ReadUInt32BigEndian(image[0x44..]);
        uint blocks = dataSize / BlockSize;
        return blocks != 0
            && blocks % 16 == 0
            && dataSize % BlockSize == 0
            && tagSize == blocks * TagSize
            && (ulong)image.Length == (ulong)DiskCopyImage.HeaderSize + dataSize + tagSize;
    }

    private static void CheckTags(ITaggedBlockDevice device)
    {
        ArgumentNullException.ThrowIfNull(device);
        if (device.TagSize != TagSize)
        {
            throw new ArgumentException("A ProFile's blocks carry 20 tag bytes.", nameof(device));
        }
    }
}
