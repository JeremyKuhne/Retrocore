// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  The 12 bytes of tags that each block of a 400K or 800K Macintosh disk has, which say what file the block is of:
///  <em>Inside Macintosh</em>, Volume II, "File Tags on Volumes".
/// </summary>
/// <remarks>
///  <para>
///   They are the file's number, a byte with the fork, a byte of the file's attributes, the block's number in the fork,
///   from 0, and a date: the time on an MFS volume, and the volume's count of its writes on an HFS one. A program that
///   rescues files finds their blocks by them when the directory is lost.
///  </para>
///  <para>
///   The document gives the fork as bit 1 of its byte. The rest is as the Macintosh Plus's ROM writes it: bit 0 for a
///   file that is open for writing, no attributes, and 1 for the file of the volume's own blocks, with <c>$FFFFFFFF</c>
///   for the fork and the place.
///  </para>
/// </remarks>
internal static class MacTags
{
    private const int BlockSize = DiskCopyImage.SectorSize;
    private const int TagSize = DiskCopyImage.TagSize;

    /// <summary>
    ///  Replaces the data of a DiskCopy 4.2 image, and the tags of the blocks that it changes.
    /// </summary>
    /// <param name="image">The image, which <see cref="DiskCopyImage.Load"/> reads.</param>
    /// <param name="data">Every block's data bytes, as many as the image has.</param>
    /// <returns>The new image.</returns>
    /// <remarks>
    ///  <para>
    ///   A block has new tags when its bytes change or it becomes another file's. One that is free keeps the tags of the
    ///   file that it was of, as on a Macintosh, and so do the two that a disk starts from. An image without tags stays
    ///   so. On a damaged volume, a block that two files have keeps its tags, as they can tell whose it is, and all the
    ///   tags stay when the disk isn't one volume that reads, before the change and after it.
    ///  </para>
    /// </remarks>
    public static byte[] Replace(byte[] image, byte[] data)
    {
        int tagStart = DiskCopyImage.HeaderSize + data.Length;
        ReadOnlySpan<byte> old = image.AsSpan(DiskCopyImage.HeaderSize, data.Length);
        if (image.Length == tagStart || Open(old) is not { } before || Open(data) is not { } after)
        {
            return DiskCopyImage.Replace(image, data);
        }

        Dictionary<int, ulong> owners = before.TagOwners();
        byte[] tags = image[tagStart..];
        foreach ((int block, ulong owner) in after.TagOwners())
        {
            int at = block * BlockSize;
            if (owners.TryGetValue(block, out ulong other)
                && other == owner
                && old.Slice(at, BlockSize).SequenceEqual(data.AsSpan(at, BlockSize)))
            {
                continue;
            }

            // The ROM gives a block the volume's count of writes before its own. A change here is one write in that count,
            // so all of its blocks have the count before it.
            Span<byte> tag = tags.AsSpan(block * TagSize, TagSize);
            BinaryPrimitives.WriteUInt64BigEndian(tag, owner);
            BinaryPrimitives.WriteUInt32BigEndian(tag[8..], before.TagDate);
        }

        return DiskCopyImage.Replace(image, data, tags);
    }

    private static MacVolume? Open(ReadOnlySpan<byte> blocks)
    {
        try
        {
            return HfsVolume.IsVolume(blocks) ? HfsVolume.Read(blocks) : MfsVolume.IsVolume(blocks) ? MfsVolume.Read(blocks) : null;
        }
        catch (InvalidDataException)
        {
            return null;
        }
    }
}
