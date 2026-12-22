// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  The Macintosh's first file system, whose volumes have one directory: <em>Inside Macintosh</em>, Volume II, and
///  Volume IV's "Flat Directory Volumes".
/// </summary>
/// <remarks>
///  <para>
///   Block 2 has the volume's information, 64 bytes, then the allocation block map: 12 bits for each block from number
///   2, 0 when it is free, 1 for a file's last, or else the number of the file's next. The directory's entries, 51 bytes
///   and the name, are at even places and never go past a block's end.
///  </para>
/// </remarks>
internal static class MfsVolume
{
    private const int BlockSize = 512;
    private const int Information = 2 * BlockSize;
    private const int MapStart = Information + 64;
    private const ushort Signature = 0xD2D7;
    private const int LongestVolumeName = 27;
    private const int EntrySize = 51;

    // The map's 12 bits number blocks from 2 to 4095, as 0 and 1 are a free block and a file's last one.
    private const int MostBlocks = 4094;
    private const byte InUse = 0x80;

    /// <summary>
    ///  Gets whether blocks start with a volume.
    /// </summary>
    /// <param name="blocks">The blocks.</param>
    /// <returns>Whether they do.</returns>
    public static bool IsVolume(ReadOnlySpan<byte> blocks) =>
        blocks.Length >= Information + BlockSize && BinaryPrimitives.ReadUInt16BigEndian(blocks[Information..]) == Signature;

    /// <summary>
    ///  Reads a volume.
    /// </summary>
    /// <param name="blocks">Its blocks.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">The blocks don't hold one.</exception>
    public static IMediaVolume Read(ReadOnlyMemory<byte> blocks)
    {
        if (!IsVolume(blocks.Span)) { throw new InvalidDataException("The blocks have no MFS volume."); }
        ReadOnlySpan<byte> information = blocks.Span.Slice(Information, BlockSize);
        int files = BinaryPrimitives.ReadUInt16BigEndian(information[12..]);
        int directory = BinaryPrimitives.ReadUInt16BigEndian(information[14..]);
        int directoryBlocks = BinaryPrimitives.ReadUInt16BigEndian(information[16..]);
        int count = BinaryPrimitives.ReadUInt16BigEndian(information[18..]);
        uint size = BinaryPrimitives.ReadUInt32BigEndian(information[20..]);
        int first = BinaryPrimitives.ReadUInt16BigEndian(information[28..]);
        int free = BinaryPrimitives.ReadUInt16BigEndian(information[34..]);
        if (size == 0
            || size % BlockSize != 0
            || count is 0 or > MostBlocks
            || MapStart + (((count * 3) + 1) / 2) > blocks.Length
            || (first * (long)BlockSize) + (count * (long)size) > blocks.Length
            || directory < 3
            || (directory + directoryBlocks) * (long)BlockSize > blocks.Length)
        {
            throw new InvalidDataException("The MFS volume's directory or blocks are outside the image.");
        }

        MacVolume volume = new("MFS", MacText.ReadString(information[36..], LongestVolumeName), new(free, count, (int)size, "blocks"));
        int found = 0;
        for (int block = directory; block < directory + directoryBlocks; block++)
        {
            ReadOnlySpan<byte> entries = blocks.Span.Slice(block * BlockSize, BlockSize);
            while (entries.Length >= EntrySize && (entries[0] & InUse) != 0)
            {
                int length = EntrySize + entries[50];
                if (length > entries.Length)
                {
                    volume.Report($"The directory's block {block} has a name that goes past its end, so the rest of it is not listed.");
                    break;
                }

                MacFile file = new(
                    MacVolume.NameOf(entries[50..], byte.MaxValue),
                    entries[EntrySize..length].ToArray(),
                    entries.Slice(2, 16).ToArray(),
                    (entries[0] & 1) != 0,
                    BinaryPrimitives.ReadUInt32BigEndian(entries[42..]),
                    BinaryPrimitives.ReadUInt32BigEndian(entries[46..]),
                    Fork(entries[22..]),
                    Fork(entries[32..]));

                volume.AddFile("", file, (int)((file.Data.Allocated + file.Resources.Allocated) / size));
                found++;

                // The last entry can end one byte before the block does.
                entries = entries[Math.Min(length + (length & 1), entries.Length)..];
            }
        }

        if (found != files)
        {
            volume.Report($"The volume says that it has {files} files, and its directory lists {found}.");
        }

        return volume;

        // A fork's first block, its length and the bytes of its blocks.
        MacFork Fork(ReadOnlySpan<byte> place)
        {
            int block = BinaryPrimitives.ReadUInt16BigEndian(place);
            uint length = BinaryPrimitives.ReadUInt32BigEndian(place[2..]);
            uint allocated = BinaryPrimitives.ReadUInt32BigEndian(place[6..]);
            if (length > count * (long)size)
            {
                return new(length, allocated, Contents: null, "It is longer than the volume.");
            }

            int next = block;
            for (long done = 0; done < length; done += size)
            {
                if (next < 2 || next >= count + 2)
                {
                    return new(length, allocated, Contents: null, "Its blocks end before it does.");
                }

                next = Next(next);
            }

            return new(length, allocated, () => Contents(block, length), Problem: null);
        }

        // The contents of a fork whose blocks are all there.
        byte[] Contents(int block, uint length)
        {
            byte[] contents = new byte[length];
            for (int done = 0; done < contents.Length; block = Next(block))
            {
                int part = (int)Math.Min(size, contents.Length - done);
                blocks.Span.Slice((first * BlockSize) + ((block - 2) * (int)size), part).CopyTo(contents.AsSpan(done));
                done += part;
            }

            return contents;
        }

        // Two entries of the map are three bytes.
        int Next(int block)
        {
            ReadOnlySpan<byte> map = blocks.Span[(MapStart + ((block - 2) * 3 / 2))..];
            return (block & 1) == 0 ? (map[0] << 4) | (map[1] >> 4) : ((map[0] & 0x0F) << 8) | map[1];
        }
    }
}
