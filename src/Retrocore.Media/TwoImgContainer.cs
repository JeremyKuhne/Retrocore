// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media;

/// <summary>
///  What a 2MG file holds around its blocks: its header, with the creator, version, flags and fields no reader here
///  knows, and its comment, creator data and any other bytes, kept so a disk saved back gives the same file.
/// </summary>
/// <remarks>
///  <para>
///   A 2MG file is a 64-byte (or longer) header, then its data, then its comment and creator data, wherever the
///   header says they are. Only ProDOS-ordered blocks are read here, as a 3.5-inch disk and a hard disk hold them;
///   bit 31 of the flags is the disk's lock. See
///   <see href="https://ciderpress2.com/formatdoc/TwoIMG-notes.html">CiderPress II's 2IMG format notes</see>.
///  </para>
/// </remarks>
public sealed class TwoImgContainer
{
    /// <summary>
    ///  The snapshot kind of a block device: a 2MG file of its blocks, which holds its lock and any 2MG's header.
    /// </summary>
    public const string SnapshotKind = "2mg";

    /// <summary>
    ///  The length of a 2MG header, the least a 2MG file starts with.
    /// </summary>
    public const int HeaderLength = 64;

    private const uint Locked = 0x8000_0000;
    private const int FlagsOffset = 16;
    private static ReadOnlySpan<byte> Magic => "2IMG"u8;

    // Everything before the blocks, and everything after them, as the file had them.
    private readonly byte[] _before;
    private readonly byte[] _after;

    private TwoImgContainer(byte[] before, byte[] after)
    {
        _before = before;
        _after = after;
    }

    /// <summary>
    ///  Gets whether the 2MG has a comment or creator data, which a format of bare blocks cannot keep.
    /// </summary>
    public bool HasExtras { get; private init; }

    /// <summary>
    ///  Gets whether an image is a 2MG file.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>True when it starts with a 2MG header.</returns>
    public static bool IsTwoImg(ReadOnlySpan<byte> image) => image.Length >= HeaderLength && image[..4].SequenceEqual(Magic);

    /// <summary>
    ///  Gets how many bytes of data a 2MG header says its file holds, before the file is read.
    /// </summary>
    /// <param name="header">The file's first <see cref="HeaderLength"/> bytes, a 2MG header.</param>
    /// <returns>The data's length, or its block count times 512 when the length is left zero.</returns>
    public static long DataLength(ReadOnlySpan<byte> header)
    {
        uint length = BinaryPrimitives.ReadUInt32LittleEndian(header[28..]);
        return length != 0 ? length : BinaryPrimitives.ReadUInt32LittleEndian(header[20..]) * 512L;
    }

    /// <summary>
    ///  Gets a 2MG file's data, whatever its sector order.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <param name="proDosOrder">
    ///  Whether the data is in ProDOS's sector order, as blocks are, rather than DOS's.
    /// </param>
    /// <returns>The data.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file is not a 2MG, holds nibbles rather than sectors, or its data runs past its end.
    /// </exception>
    public static ReadOnlySpan<byte> Data(ReadOnlySpan<byte> image, out bool proDosOrder)
    {
        if (!IsTwoImg(image)) { throw new InvalidDataException("The image is not a 2MG file."); }
        uint order = BinaryPrimitives.ReadUInt32LittleEndian(image[12..]);
        if (order > 1) { throw new InvalidDataException("The 2MG image holds nibbles, not sectors."); }
        proDosOrder = order == 1;
        return DataAt(image, out _);
    }

    /// <summary>
    ///  Gets the volume number that an image gives its DOS 3.3 disk.
    /// </summary>
    /// <param name="image">The image, which is a 2MG.</param>
    /// <returns>The number, in the flags' low byte, or null when their bit 8 is clear.</returns>
    internal static byte? DiskVolume(ReadOnlySpan<byte> image) =>
        (image[FlagsOffset + 1] & 1) != 0 ? image[FlagsOffset] : null;

    /// <summary>
    ///  Gets whether an image has a comment or its creator's data after its blocks.
    /// </summary>
    /// <param name="image">The image, which is a 2MG.</param>
    /// <returns>Whether it has either.</returns>
    internal static bool HasExtraData(ReadOnlySpan<byte> image) =>
        BinaryPrimitives.ReadUInt32LittleEndian(image[36..]) != 0 || BinaryPrimitives.ReadUInt32LittleEndian(image[44..]) != 0;

    /// <summary>
    ///  Gets whether a 2MG file's disk is locked.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns>True when it is.</returns>
    internal static bool IsLocked(ReadOnlySpan<byte> image) =>
        (BinaryPrimitives.ReadUInt32LittleEndian(image[FlagsOffset..]) & Locked) != 0;

    /// <summary>
    ///  Replaces a 2MG file's data, whatever its sector order, and keeps the rest of the file.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <param name="data">The new data, as long as the old.</param>
    /// <returns>The new file.</returns>
    /// <exception cref="InvalidDataException">The data runs past the file's end.</exception>
    internal static byte[] Replace(ReadOnlySpan<byte> image, ReadOnlySpan<byte> data)
    {
        DataAt(image, out int start);
        byte[] file = image.ToArray();
        data.CopyTo(file.AsSpan(start));
        return file;
    }

    // The data and its offset. Some writers leave the offset or length zero, meaning just after the header and all of the
    // blocks; the length is figured in 64 bits, so a block count too large for the file cannot wrap to one that fits.
    private static ReadOnlySpan<byte> DataAt(ReadOnlySpan<byte> image, out int start)
    {
        long offset = BinaryPrimitives.ReadUInt32LittleEndian(image[24..]);
        long length = DataLength(image);
        if (offset == 0)
        {
            int headerLength = BinaryPrimitives.ReadUInt16LittleEndian(image[8..]);
            offset = Math.Max(headerLength, HeaderLength);
        }

        if (offset < HeaderLength || offset > image.Length || length > image.Length - offset)
        {
            throw new InvalidDataException("The 2MG image's data runs past the end of the file.");
        }

        start = (int)offset;
        return image.Slice(start, (int)length);
    }

    /// <summary>
    ///  Reads a 2MG file of ProDOS-ordered blocks.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="blocks">The blocks, a slice of <paramref name="image"/>.</param>
    /// <param name="locked">Whether the file's locked flag is set.</param>
    /// <returns>What the file holds around the blocks.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file is not a 2MG, holds its data in another order, or its data runs past its end.
    /// </exception>
    public static TwoImgContainer Read(ReadOnlySpan<byte> image, out ReadOnlySpan<byte> blocks, out bool locked)
    {
        if (!IsTwoImg(image)) { throw new InvalidDataException("The image is not a 2MG file."); }
        uint order = BinaryPrimitives.ReadUInt32LittleEndian(image[12..]);
        uint flags = BinaryPrimitives.ReadUInt32LittleEndian(image[FlagsOffset..]);
        if (order != 1) { throw new InvalidDataException("A 2MG block image must hold its blocks in ProDOS order."); }

        locked = (flags & Locked) != 0;
        blocks = DataAt(image, out int start);
        return new(image[..start].ToArray(), image[(start + blocks.Length)..].ToArray())
        {
            HasExtras = HasExtraData(image),
        };
    }

    /// <summary>
    ///  Makes a new 2MG file's container, for blocks no 2MG gave: a 64-byte header naming Retrocore as the creator.
    /// </summary>
    /// <param name="blockCount">The number of blocks it holds.</param>
    /// <returns>The container.</returns>
    public static TwoImgContainer Create(uint blockCount)
    {
        byte[] header = new byte[HeaderLength];
        Magic.CopyTo(header);
        "RTRC"u8.CopyTo(header.AsSpan(4));
        BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(8), HeaderLength);
        BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(10), 1);
        BinaryPrimitives.WriteUInt32LittleEndian(header.AsSpan(12), 1);
        BinaryPrimitives.WriteUInt32LittleEndian(header.AsSpan(20), blockCount);
        BinaryPrimitives.WriteUInt32LittleEndian(header.AsSpan(24), HeaderLength);
        BinaryPrimitives.WriteUInt32LittleEndian(header.AsSpan(28), blockCount * 512);
        return new(header, []);
    }

    /// <summary>
    ///  Writes blocks in the container: the 2MG file as it was, with these blocks and this lock.
    /// </summary>
    /// <param name="blocks">The blocks, as many bytes as the container's file held.</param>
    /// <param name="locked">Whether the disk is locked.</param>
    /// <returns>The file.</returns>
    public byte[] Wrap(ReadOnlySpan<byte> blocks, bool locked)
    {
        byte[] file = new byte[_before.Length + blocks.Length + _after.Length];
        _before.CopyTo(file, 0);
        blocks.CopyTo(file.AsSpan(_before.Length));
        _after.CopyTo(file, _before.Length + blocks.Length);
        Span<byte> flags = file.AsSpan(FlagsOffset, 4);
        uint value = BinaryPrimitives.ReadUInt32LittleEndian(flags);
        BinaryPrimitives.WriteUInt32LittleEndian(flags, locked ? value | Locked : value & ~Locked);
        return file;
    }
}
