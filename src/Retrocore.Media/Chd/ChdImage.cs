// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Chd;

/// <summary>
///  Reads MAME's compressed hard disks (<c>.chd</c>), of versions 1 to 5.
/// </summary>
/// <remarks>
///  <para>
///   A CHD has a disk's bytes in <i>hunks</i> of one size, each compressed for itself or the same as another, and a map
///   of where they are. A hunk is compressed with deflate, LZMA, FLAC, Zstandard or Huffman codes, whichever made it
///   smallest. Its metadata has a hard disk's shape, or a CD's tracks.
///  </para>
///  <para>
///   Only a whole hard disk is read. One that has a <i>parent</i> has only its changes to that other CHD, and those of a
///   CD, a DVD, a GD-ROM or a LaserDisc have no blocks that a machine here takes.
///  </para>
///  <para>
///   The format has no document. The headers, the maps, the metadata and the codecs' settings are as MAME's
///   <c>chd.cpp</c> and <c>chdcodec.cpp</c> have them (BSD-3-Clause, copyright Aaron Giles); see
///   THIRD-PARTY-NOTICES.
///  </para>
/// </remarks>
public static class ChdImage
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "CHD";

    /// <summary>
    ///  Why a change to a CHD is refused.
    /// </summary>
    internal const string OnlyRead = "A CHD image is only read. Convert it to HDA to change it.";

    private const int SectorSize = 512;

    // A TI-99/4A's sector.
    private const int ShortestHunk = 256;

    /// <summary>
    ///  Gets whether an image is a CHD.
    /// </summary>
    /// <param name="image">The image, or its first 8 bytes.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsChd(ReadOnlySpan<byte> image) => image.StartsWith("MComprHD"u8);

    /// <summary>
    ///  Reads the disk in a CHD.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="mostBlocks">The most blocks of 512 bytes that the disk can have.</param>
    /// <returns>The disk's bytes, from its first sector to its last.</returns>
    /// <exception cref="InvalidDataException">
    ///  It is no CHD, a damaged one, not of a whole hard disk, or of too large a one.
    /// </exception>
    public static byte[] Read(byte[] image, int mostBlocks = int.MaxValue)
    {
        ArgumentNullException.ThrowIfNull(image);
        if (!IsChd(image)) { throw new InvalidDataException("The image is not a CHD."); }
        uint version = Number(image, 12);
        ChdHeader header = version switch
        {
            1 or 2 => ReadFirst(image, version),
            3 or 4 => ReadThird(image, version),
            5 => ReadFifth(image),
            _ => throw new InvalidDataException($"The CHD is of version {version}, and only versions 1 to 5 are read.")
        };

        CheckMetadata(image, header.Metadata);

        // Before the disk takes memory, which the CHD's own length says nothing of.
        if (header.Length > (long)mostBlocks * SectorSize)
        {
            throw new InvalidDataException($"The disk in the CHD has more than the {mostBlocks} blocks of 512 bytes that fit here.");
        }

        return Decompress(image, header);
    }

    private static byte[] Decompress(byte[] image, ChdHeader header)
    {
        int size = header.HunkSize;
        byte[] disk = new byte[header.Length];
        try
        {
            // Each hunk stands alone, but for those that are the same as an earlier one.
            Parallel.For(0, header.Hunks.Length, index => ReadHunk(image, header.Hunks[index], index, Place(index), size));
        }
        catch (AggregateException exception)
        {
            // One of what can be many of the same.
            throw exception.InnerExceptions.OfType<InvalidDataException>().FirstOrDefault() ?? (Exception)exception;
        }

        for (int index = 0; index < header.Hunks.Length; index++)
        {
            if (header.Hunks[index] is not { Kind: ChdHunkKind.Same, Other: int other }) { continue; }
            if (other < 0 || other >= index) { throw Damaged("A hunk of it is the same as one that isn't before it."); }

            // Only the last hunk can be cut short, and no other is after it.
            Span<byte> place = Place(index).Span;
            Place(other).Span[..place.Length].CopyTo(place);
        }

        return disk;

        Memory<byte> Place(int index)
        {
            int start = index * size;
            return disk.AsMemory(start, Math.Min(size, disk.Length - start));
        }
    }

    private static void ReadHunk(byte[] image, ChdHunk hunk, int index, Memory<byte> place, int size)
    {
        if (hunk.Kind is ChdHunkKind.Zeros or ChdHunkKind.Same) { return; }

        // The last hunk can go on past the disk's end.
        byte[]? whole = place.Length == size ? null : new byte[size];
        Span<byte> bytes = whole ?? place.Span;
        if (hunk.Kind == ChdHunkKind.Repeated)
        {
            Span<byte> pattern = stackalloc byte[8];
            BinaryPrimitives.WriteUInt64BigEndian(pattern, hunk.Offset);
            for (int at = 0; at < bytes.Length; at++) { bytes[at] = pattern[at % 8]; }
        }
        else
        {
            ReadOnlySpan<byte> source = Slice(image, hunk.Offset, hunk.Length);
            if (hunk.Kind == ChdHunkKind.Stored) { source.CopyTo(bytes); }
            else
            {
                try
                {
                    ChdCodec.Decode(hunk.Codec, source, bytes);
                }
                catch (InvalidDataException exception)
                {
                    throw new InvalidDataException($"The CHD's hunk {index} does not read. {exception.Message}", exception);
                }
            }
        }

        if ((hunk.Crc16 is { } crc16 && crc16 != DmkFormat.Crc(0xFFFF, bytes)) || (hunk.Crc32 is { } crc32 && crc32 != Crc32(bytes)))
        {
            throw Damaged($"The checksum of its hunk {index} is wrong.");
        }

        if (whole is not null) { bytes[..place.Length].CopyTo(place.Span); }
    }

    // Versions 1 and 2, whose entries are a length and a place in one number.
    private static ChdHeader ReadFirst(byte[] image, uint version)
    {
        const int Entry = 8;
        const uint Uncompressed = 0, Deflate = 1;
        int start = version == 1 ? 76 : 80;
        CheckHeader(image, start);
        CheckParent((Number(image, 16) & 1) != 0);
        uint codec = Number(image, 20);
        if (codec > Deflate) { throw Unread($"compression {codec}"); }

        ulong sector = version == 1 ? SectorSize : Number(image, 76);
        ulong length = Number(image, 32) * (ulong)Number(image, 36) * Number(image, 40);
        length = length <= int.MaxValue ? length * sector : ulong.MaxValue;
        (int count, int size) = Count(length, Number(image, 24) * sector);
        if (count > Number(image, 28)) { throw Damaged("Its map is shorter than its disk."); }

        ReadOnlySpan<byte> map = Slice(image, (ulong)start, (long)count * Entry);
        ChdHunk[] hunks = new ChdHunk[count];
        for (int index = 0; index < count; index++)
        {
            ulong entry = Long(map, index * Entry);
            int stored = (int)(entry >> 44);
            bool isStored = stored == size || codec == Uncompressed;
            hunks[index] = new(
                isStored ? ChdHunkKind.Stored : ChdHunkKind.Compressed,
                entry & ((1UL << 44) - 1),
                isStored ? size : stored,
                ChdCodec.Deflate);
        }

        return new((long)length, size, hunks, Metadata: 0);
    }

    // Versions 3 and 4, whose entries have a checksum and say what kind they are.
    private static ChdHeader ReadThird(byte[] image, uint version)
    {
        const int Entry = 16;
        const uint LastDeflate = 2;
        const int NoCrc = 0x10;
        int start = version == 3 ? 120 : 108;
        CheckHeader(image, start);
        CheckParent((Number(image, 16) & 1) != 0);
        uint codec = Number(image, 20);
        if (codec > LastDeflate) { throw Unread(codec == 3 ? "a LaserDisc's compression" : $"compression {codec}"); }

        ulong length = Long(image, 28);
        (int count, int size) = Count(length, Number(image, version == 3 ? 76 : 44));
        if (count > Number(image, 24)) { throw Damaged("Its map is shorter than its disk."); }

        ReadOnlySpan<byte> map = Slice(image, (ulong)start, (long)count * Entry);
        ChdHunk[] hunks = new ChdHunk[count];
        for (int index = 0; index < count; index++)
        {
            ReadOnlySpan<byte> entry = map.Slice(index * Entry, Entry);
            ulong offset = Long(entry, 0);
            uint? crc = (entry[15] & NoCrc) != 0 ? null : Number(entry, 8);
            int stored = (entry[14] << 16) | BinaryPrimitives.ReadUInt16BigEndian(entry[12..]);
            hunks[index] = (entry[15] & 0x0F) switch
            {
                1 => new(ChdHunkKind.Compressed, offset, stored, ChdCodec.Deflate, Crc32: crc),
                2 => new(ChdHunkKind.Stored, offset, size, Crc32: crc),
                3 => new(ChdHunkKind.Repeated, offset, Crc32: crc),
                4 => Same(offset),
                5 => throw NeedsParent(),
                _ => throw Damaged($"The map's entry for hunk {index} is of no known kind.")
            };
        }

        return new((long)length, size, hunks, Long(image, 36));
    }

    private static ChdHeader ReadFifth(byte[] image)
    {
        const int Entry = 4;
        CheckHeader(image, 124);
        CheckParent(image.AsSpan(104, 20).ContainsAnyExcept((byte)0));
        ulong length = Long(image, 32);
        ulong start = Long(image, 40);
        (int count, int size) = Count(length, Number(image, 56));
        ulong metadata = Long(image, 48);
        if (Number(image, 16) != 0) { return new((long)length, size, ReadMap(image, start, count, size), metadata); }

        // With no compression, a hunk is at a multiple of its size, or nowhere when it was never written.
        ReadOnlySpan<byte> map = Slice(image, start, (long)count * Entry);
        ChdHunk[] hunks = new ChdHunk[count];
        for (int index = 0; index < count; index++)
        {
            uint place = Number(map, index * Entry);
            hunks[index] = place == 0 ? new(ChdHunkKind.Zeros) : new(ChdHunkKind.Stored, place * (ulong)size, size);
        }

        return new((long)length, size, hunks, metadata);
    }

    // The map of a compressed version 5, itself compressed: what kind each hunk is, in Huffman codes, and then the numbers
    // that each kind needs.
    private static ChdHunk[] ReadMap(byte[] image, ulong start, int count, int size)
    {
        const int HeaderSize = 16;
        const int Codecs = 4, Stored = 4, Other = 5, Parent = 6;
        const int OtherAgain = 9, OtherNext = 10, LastKind = 13;

        ReadOnlySpan<byte> about = Slice(image, start, HeaderSize);
        ChdBits bits = new(Slice(image, start + HeaderSize, Number(about, 0)));
        ulong offset = Long(about, 2) & ((1UL << 48) - 1);
        ushort checksum = BinaryPrimitives.ReadUInt16BigEndian(about[10..]);
        int lengthBits = about[12];
        int otherBits = about[13];
        if (lengthBits > 24 || otherBits > 48) { throw Damaged("Its map's header is wrong."); }

        byte[] kinds;
        try
        {
            kinds = ReadKinds(ref bits, count);
        }
        catch (InvalidDataException exception)
        {
            throw new InvalidDataException($"The CHD's map does not read. {exception.Message}", exception);
        }

        // The checksum is of the map as it is when it is not compressed.
        byte[] map = new byte[count * 12L];
        ChdHunk[] hunks = new ChdHunk[count];
        ulong other = 0;
        for (int index = 0; index < count; index++)
        {
            int kind = kinds[index];
            uint length = 0;
            ushort crc = 0;
            ulong place = offset;
            switch (kind)
            {
                case < Codecs:
                case Stored:
                    length = kind == Stored ? (uint)size : (uint)bits.Read(lengthBits);
                    crc = (ushort)bits.Read(16);
                    offset += length;
                    break;
                case Other or OtherAgain or OtherNext:
                    if (kind == Other) { other = bits.Read(otherBits); }
                    else if (kind == OtherNext) { other++; }
                    place = other;
                    kind = Other;
                    break;
                case Parent or (> OtherNext and <= LastKind):
                    throw NeedsParent();
                default:
                    throw Damaged($"The map's entry for hunk {index} is of no known kind.");
            }

            Span<byte> entry = map.AsSpan(index * 12, 12);
            BinaryPrimitives.WriteUInt32BigEndian(entry, ((uint)kind << 24) | length);
            BinaryPrimitives.WriteUInt64BigEndian(entry[4..], (place << 16) | crc);
            hunks[index] = kind switch
            {
                Other => Same(place),
                Stored => new(ChdHunkKind.Stored, place, size, Crc16: crc),
                _ => new(ChdHunkKind.Compressed, place, (int)length, Number(image, 16 + (kind * 4)), Crc16: crc)
            };
        }

        return !bits.IsPastEnd && DmkFormat.Crc(0xFFFF, map) == checksum ? hunks : throw Damaged("The checksum of its map is wrong.");
    }

    // What kind each hunk of the map is, in which a kind can be one that says how often the one before comes again.
    private static byte[] ReadKinds(ref ChdBits bits, int count)
    {
        const int ShortRun = 7, LongRun = 8;

        byte[] kinds = new byte[count];
        ChdHuffman codes = ChdHuffman.ReadRuns(ref bits, 16);
        byte last = 0;
        for (int index = 0; index < count;)
        {
            int run = 1;
            byte kind = codes.Next(ref bits);
            if (bits.IsPastEnd) { throw new InvalidDataException("It is cut short."); }
            if (kind == ShortRun) { run = 2 + codes.Next(ref bits) + 1; }
            else if (kind == LongRun)
            {
                run = 2 + 16 + (codes.Next(ref bits) << 4);
                run += codes.Next(ref bits) + 1;
            }
            else { last = kind; }

            run = Math.Min(run, count - index);
            kinds.AsSpan(index, run).Fill(last);
            index += run;
        }

        return kinds;
    }

    private static ChdHunk Same(ulong other) => new(ChdHunkKind.Same, Other: other <= int.MaxValue ? (int)other : -1);

    // Looks through the metadata for what says that it is not a hard disk.
    private static void CheckMetadata(byte[] image, ulong place)
    {
        const int EntryHeader = 16;
        const int MostEntries = 10_000;
        for (int count = 0; place != 0; count++)
        {
            // Entries that go round would never end.
            if (count == MostEntries) { throw Damaged("Its metadata has no end."); }
            ReadOnlySpan<byte> entry = Slice(image, place, EntryHeader);
            string? other = ChdCodec.Tag(Number(entry, 0)) switch
            {
                "CHCD" or "CHTR" or "CHT2" or "CHSE" => "a CD-ROM",
                "CHGT" or "CHGD" => "a GD-ROM",
                "DVD " => "a DVD",
                "AVAV" or "AVLD" => "a LaserDisc",
                _ => null
            };

            if (other is not null)
            {
                throw new InvalidDataException($"The CHD is of {other}, and only a hard disk's is read.");
            }

            place = Long(entry, 8);
        }
    }

    // How many hunks a disk has, and their size.
    private static (int Count, int Size) Count(ulong length, ulong size)
    {
        // MAME's own tool makes hunks of at most 1 MB, and a hard disk's of whole sectors.
        const ulong LongestHunk = 8 * 1024 * 1024;
        if (length == 0 || size is < ShortestHunk or > LongestHunk) { throw Damaged("Its header has no size."); }
        return length <= (ulong)Array.MaxLength
            ? ((int)((length + size - 1) / size), (int)size)
            : throw new InvalidDataException("The disk in the CHD is larger than the 2 GB that can be read.");
    }

    private static void CheckHeader(ReadOnlySpan<byte> image, int length)
    {
        if (Number(image, 8) != length || image.Length < length) { throw Damaged("Its header is cut short."); }
    }

    private static void CheckParent(bool hasParent)
    {
        if (hasParent) { throw NeedsParent(); }
    }

    private static ReadOnlySpan<byte> Slice(byte[] image, ulong start, long length) =>
        start <= (ulong)image.Length && length <= image.Length - (long)start
            ? image.AsSpan((int)start, (int)length)
            : throw Damaged("It is cut short.");

    private static uint Number(ReadOnlySpan<byte> bytes, int at) =>
        bytes.Length >= at + 4 ? BinaryPrimitives.ReadUInt32BigEndian(bytes[at..]) : throw Damaged("It is cut short.");

    private static ulong Long(ReadOnlySpan<byte> bytes, int at) => BinaryPrimitives.ReadUInt64BigEndian(bytes[at..]);

    /// <summary>
    ///  Computes the CRC-32 that ZIP files have.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The CRC.</returns>
    internal static uint Crc32(ReadOnlySpan<byte> bytes)
    {
        ReadOnlySpan<uint> table = s_crc32;
        uint crc = uint.MaxValue;
        foreach (byte value in bytes) { crc = (crc >> 8) ^ table[(byte)crc ^ value]; }
        return ~crc;
    }

    private static readonly uint[] s_crc32 =
    [
        .. Enumerable.Range(0, 256).Select(value =>
        {
            uint crc = (uint)value;
            for (int bit = 0; bit < 8; bit++) { crc = (crc >> 1) ^ ((crc & 1) * 0xEDB88320); }
            return crc;
        })
    ];

    private static InvalidDataException Damaged(string how) => new($"The CHD is damaged. {how}");

    private static InvalidDataException Unread(string what) => new($"The CHD has {what}, which is not read.");

    private static InvalidDataException NeedsParent() => new(
        "The CHD has only what differs from another, its parent, so it can't be read alone. "
            + "MAME's chdman makes a whole one of the two with its copy command.");
}
