// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;

namespace Retrocore.Media;

/// <summary>
///  A part of a <see cref="ShrinkItRecord"/>, which is compressed for itself.
/// </summary>
/// <remarks>
///  <para>
///   ShrinkIt compresses 4,096 bytes at a time, the last of them filled up with zeros: first runs of a byte, then the
///   result with LZW, each only when that makes it shorter. LZW/1 is the 8-bit ShrinkIt's, which starts a new table
///   for each 4,096 bytes. LZW/2 is GS/ShrinkIt's, which keeps the table until a code clears it or 4,096 bytes are
///   stored without it.
///  </para>
///  <para>
///   Both are as the file type note for NuFX has them (see <see cref="ShrinkItArchive"/>). Where it is wrong or says nothing,
///   this is what makes the checksums of real archives right:
///  </para>
///  <para>
///   A run is the escape byte, the byte repeated, and how many there are less one: the note has the last two the other way
///   round. A code's lowest bit is first, and codes get longer one code before the table needs it.
///  </para>
///  <para>
///   With the table, LZW/2 keeps the last string of one 4,096 bytes for the first new one of the next, though the codes of
///   each start at a whole byte. The length that it gives compressed bytes has its two bytes the wrong way round in some
///   archives, so it is not used.
///  </para>
///  <para>
///   The note's other compressions, <i>squeeze</i> and Unix's <c>compress</c>, are refused.
///  </para>
/// </remarks>
internal sealed class ShrinkItThread
{
    /// <summary>
    ///  The <see cref="Kind"/> of a file's data fork.
    /// </summary>
    internal const int DataForkKind = 0;

    /// <summary>
    ///  The <see cref="Kind"/> of a disk's blocks.
    /// </summary>
    internal const int DiskKind = 1;

    /// <summary>
    ///  The <see cref="Kind"/> of a file's resource fork.
    /// </summary>
    internal const int ResourceForkKind = 2;

    // More than a ProDOS file or volume holds, so that a damaged length can't take all memory.
    private const int Longest = 64 * 1024 * 1024;

    private const int ChunkSize = 4096;
    private const int Stored = 0;
    private const int Lzw1 = 2;
    private const int Lzw2 = 3;

    private readonly ReadOnlyMemory<byte> _packed;
    private readonly int _format;
    private readonly int? _crc;
    private readonly bool _isCutShort;

    /// <summary>
    ///  Describes a thread.
    /// </summary>
    /// <param name="threadClass">What it is of.</param>
    /// <param name="kind">Which it is of its class.</param>
    /// <param name="format">The number of its compression.</param>
    /// <param name="length">Its length when it is unpacked.</param>
    /// <param name="crc">The checksum of the unpacked bytes, or null when the archive has none.</param>
    /// <param name="packed">Its bytes in the archive.</param>
    /// <param name="isCutShort">Whether the archive ends before they do.</param>
    internal ShrinkItThread(
        ShrinkItThreadClass threadClass,
        int kind,
        int format,
        long length,
        int? crc,
        ReadOnlyMemory<byte> packed,
        bool isCutShort)
    {
        Class = threadClass;
        Kind = kind;
        Length = length;
        _format = format;
        _crc = crc;
        _packed = packed;
        _isCutShort = isCutShort;
    }

    /// <summary>
    ///  Gets what it is of.
    /// </summary>
    internal ShrinkItThreadClass Class { get; }

    /// <summary>
    ///  Gets which it is of its class, such as <see cref="DiskKind"/>.
    /// </summary>
    internal int Kind { get; }

    /// <summary>
    ///  Gets its length when it is unpacked.
    /// </summary>
    internal long Length { get; }

    /// <summary>
    ///  Gets the bytes of a name or a comment, which are not compressed and can have more room than they use.
    /// </summary>
    internal ReadOnlySpan<byte> Text => _packed.Span[..(int)Math.Min(Length, _packed.Length)];

    /// <summary>
    ///  Gets why it cannot be unpacked, as far as that shows without trying, or null.
    /// </summary>
    internal string? Problem
    {
        get
        {
            // An empty file can have no packed bytes at all.
            if (Length == 0) { return null; }
            if (_isCutShort) { return Damage("It is cut short."); }
            if (Length > Longest) { return Damage("It says it is too long."); }
            return _format is Stored or Lzw1 or Lzw2
                ? null
                : $"The ShrinkIt archive's compression {_format} is not one that Retrocore reads.";
        }
    }

    /// <summary>
    ///  Unpacks it.
    /// </summary>
    /// <returns>Its bytes.</returns>
    /// <exception cref="InvalidDataException">It is damaged, or of a compression that is not read.</exception>
    internal byte[] Read()
    {
        if (Length == 0) { return []; }
        if (Problem is { } problem) { throw new InvalidDataException(problem); }
        byte[] bytes = _format switch
        {
            Stored when _packed.Length >= Length => _packed.Span[..(int)Length].ToArray(),
            Stored => throw Damaged("It is shorter than it should be."),
            _ => Expand()
        };

        // Compression has no part in this checksum, which only records of version 3 have.
        return _crc is not { } crc || DmkFormat.Crc(0xFFFF, bytes) == crc ? bytes : throw Damaged("Its checksum is wrong.");
    }

    private byte[] Expand()
    {
        bool isSecond = _format == Lzw2;
        ReadOnlySpan<byte> packed = _packed.Span;

        // LZW/1 starts with a checksum of its own. Then both have the disk's volume number, which only formatting a disk
        // needs, and the byte that a run starts with.
        int at = isSecond ? 0 : 2;
        if (packed.Length < at + 2) { throw Damaged("It is cut short."); }
        byte escape = packed[at + 1];
        at += 2;

        // In whole chunks, as they are packed. The array grows with what is read, since the length can be damaged.
        int whole = (int)((Length + ChunkSize - 1) / ChunkSize * ChunkSize);
        byte[] result = new byte[Math.Min(whole, 64 * ChunkSize)];
        byte[] runs = new byte[ChunkSize];
        ShrinkItCodes codes = new();
        for (int done = 0; done < whole; done += ChunkSize)
        {
            if (result.Length == done) { Array.Resize(ref result, (int)Math.Min(whole, done * 2L)); }
            Span<byte> chunk = result.AsSpan(done, ChunkSize);
            if (packed.Length - at < (isSecond ? 2 : 3)) { throw Damaged("It is cut short."); }
            int word = BinaryPrimitives.ReadUInt16LittleEndian(packed[at..]);
            at += 2;
            int length = isSecond ? word & 0x1FFF : word;
            bool isCoded = isSecond ? (word & 0x8000) != 0 : packed[at++] != 0;
            if (length > ChunkSize) { throw Damaged("A part of it is too long."); }

            // A chunk with no runs is unpacked in its place.
            Span<byte> unpacked = length == ChunkSize ? chunk : runs.AsSpan(0, length);
            if (isCoded)
            {
                if (isSecond) { at += 2; }
                else { codes.Clear(); }
                bool isRight = at <= packed.Length && codes.TryRead(packed, ref at, unpacked, isSecond);
                if (!isRight) { throw Damaged("Its codes are wrong."); }
            }
            else
            {
                if (packed.Length - at < length) { throw Damaged("It is cut short."); }
                packed.Slice(at, length).CopyTo(unpacked);
                at += length;
                codes.Clear();
            }

            if (length != ChunkSize && !TryRepeat(unpacked, escape, chunk)) { throw Damaged("Its runs are wrong."); }
        }

        if (!isSecond && DmkFormat.Crc(0, result) != BinaryPrimitives.ReadUInt16LittleEndian(packed))
        {
            throw Damaged("Its checksum is wrong.");
        }

        return result.Length == Length ? result : result[..(int)Length];
    }

    // Writes out the runs in a chunk, which have to fill it.
    private static bool TryRepeat(ReadOnlySpan<byte> from, byte escape, Span<byte> to)
    {
        int filled = 0;
        while (!from.IsEmpty)
        {
            int plain = from.IndexOf(escape);
            if (plain < 0) { plain = from.Length; }
            if (plain > to.Length - filled) { return false; }
            from[..plain].CopyTo(to[filled..]);
            filled += plain;
            from = from[plain..];
            if (from.IsEmpty) { break; }
            if (from.Length < 3) { return false; }
            int count = from[2] + 1;
            if (count > to.Length - filled) { return false; }
            to.Slice(filled, count).Fill(from[1]);
            filled += count;
            from = from[3..];
        }

        return filled == to.Length;
    }

    private static InvalidDataException Damaged(string why) => new(Damage(why));

    private static string Damage(string why) => $"Part of the ShrinkIt archive is damaged. {why}";
}
