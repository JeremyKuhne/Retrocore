// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Lisa;

/// <summary>
///  What the tags of a page on a Lisa disk say of it: the file it is of and its place there.
/// </summary>
/// <remarks>
///  <para>
///   Apple's manuals say that the tags are there, but not their layout, which is from disks that the Lisa Workshop wrote.
///   A floppy's 12 bytes are six words: the version of the file's number, the kind of page, the file's number, the
///   page's place in the file, and the next and the last page of it, each in 11 bits. The 5 bits over those two are the
///   high and the low half of how many bytes of the page are in use.
///  </para>
///  <para>
///   A hard disk's 20 bytes start with the same three words. Then come the bytes in use, with the top bit set, the
///   page's number in three bytes, the exclusive or of every other byte of the tags and the page, the place in the file,
///   and the next and the last page in three bytes each.
///  </para>
/// </remarks>
/// <param name="Version">How often the file's number was used before.</param>
/// <param name="Kind">What the page is: <see cref="HintKind"/>, or 0 for a file's own.</param>
/// <param name="File">The file's number, or 0 for none. A hint page has it negative.</param>
/// <param name="Place">The page's place in the file.</param>
/// <param name="Used">How many bytes of the page are in use.</param>
/// <param name="Next">The file's next page, or null.</param>
/// <param name="Last">The file's page before, or null.</param>
internal readonly record struct LisaTag(ushort Version, ushort Kind, ushort File, int Place, int Used, int? Next, int? Last)
{
    /// <summary>
    ///  The kind of the page that says where a file is.
    /// </summary>
    internal const ushort HintKind = 0x0100;

    /// <summary>
    ///  The size of a floppy's tags. A hard disk's have <see cref="ProFileImage.TagSize"/>.
    /// </summary>
    internal const int FloppySize = DiskCopyImage.TagSize;

    private const int NoLink = 0x7FF;
    private const int NoLongLink = 0xFFFFFF;
    private const int UsedPlace = 6;
    private const int ChecksumPlace = 11;

    /// <summary>
    ///  Reads a page's tags.
    /// </summary>
    /// <param name="tags">The tags, 12 or 20 bytes.</param>
    /// <returns>What they say.</returns>
    internal static LisaTag Read(ReadOnlySpan<byte> tags)
    {
        ushort version = BinaryPrimitives.ReadUInt16BigEndian(tags);
        ushort kind = BinaryPrimitives.ReadUInt16BigEndian(tags[2..]);
        ushort file = BinaryPrimitives.ReadUInt16BigEndian(tags[4..]);
        if (tags.Length == FloppySize)
        {
            int next = BinaryPrimitives.ReadUInt16BigEndian(tags[8..]);
            int last = BinaryPrimitives.ReadUInt16BigEndian(tags[10..]);
            return new(
                version,
                kind,
                file,
                BinaryPrimitives.ReadUInt16BigEndian(tags[6..]),
                ((next >> 11) << 5) | (last >> 11),
                Link(next & NoLink, NoLink),
                Link(last & NoLink, NoLink));
        }

        return new(
            version,
            kind,
            file,
            BinaryPrimitives.ReadUInt16BigEndian(tags[12..]),
            BinaryPrimitives.ReadUInt16BigEndian(tags[UsedPlace..]) & 0x7FFF,
            Link(Triple(tags[14..]), NoLongLink),
            Link(Triple(tags[17..]), NoLongLink));
    }

    /// <summary>
    ///  Writes a page's tags.
    /// </summary>
    /// <param name="tags">Where they go, 12 or 20 bytes. A hard disk's still need <see cref="SetChecksum"/>.</param>
    /// <param name="page">The page.</param>
    internal void Write(Span<byte> tags, int page)
    {
        BinaryPrimitives.WriteUInt16BigEndian(tags, Version);
        BinaryPrimitives.WriteUInt16BigEndian(tags[2..], Kind);
        BinaryPrimitives.WriteUInt16BigEndian(tags[4..], File);
        if (tags.Length == FloppySize)
        {
            BinaryPrimitives.WriteUInt16BigEndian(tags[6..], (ushort)Place);
            BinaryPrimitives.WriteUInt16BigEndian(tags[8..], (ushort)(((Used >> 5) << 11) | (Next ?? NoLink)));
            BinaryPrimitives.WriteUInt16BigEndian(tags[10..], (ushort)(((Used & 0x1F) << 11) | (Last ?? NoLink)));
            return;
        }

        BinaryPrimitives.WriteUInt16BigEndian(tags[UsedPlace..], (ushort)(0x8000 | Used));
        SetTriple(tags[8..], page);
        BinaryPrimitives.WriteUInt16BigEndian(tags[12..], (ushort)Place);
        SetTriple(tags[14..], Next ?? NoLongLink);
        SetTriple(tags[17..], Last ?? NoLongLink);
    }

    /// <summary>
    ///  Makes a hard disk page's checksum right, when its tags have one. A floppy's have none.
    /// </summary>
    /// <param name="tags">The tags.</param>
    /// <param name="contents">The page.</param>
    internal static void SetChecksum(Span<byte> tags, ReadOnlySpan<byte> contents)
    {
        if (tags.Length == FloppySize || (tags[UsedPlace] & 0x80) == 0) { return; }
        tags[ChecksumPlace] = 0;
        byte sum = 0;
        foreach (byte value in tags) { sum ^= value; }
        foreach (byte value in contents) { sum ^= value; }
        tags[ChecksumPlace] = sum;
    }

    private static int? Link(int value, int none) => value == none ? null : value;

    private static int Triple(ReadOnlySpan<byte> bytes) => (bytes[0] << 16) | (bytes[1] << 8) | bytes[2];

    private static void SetTriple(Span<byte> bytes, int value)
    {
        bytes[0] = (byte)(value >> 16);
        bytes[1] = (byte)(value >> 8);
        bytes[2] = (byte)value;
    }
}
