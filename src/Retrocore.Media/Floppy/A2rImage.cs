// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Floppy;

/// <summary>
///  An Applesauce A2R flux image, version 2 or 3: the times between a drive's flux transitions as it read each track,
///  usually several revolutions of each.
/// </summary>
/// <remarks>
///  <para>
///   The A2R 2.x reference (applesaucefdc.com/a2r2-reference, 2.0.1) and the A2R 3.x reference
///   (applesaucefdc.com/a2r, 3.0) define the container. Both start with an 8-byte header, the signature <c>A2R2</c> or
///   <c>A2R3</c>, then <c>$FF</c> to catch 7-bit transfers and LF CR LF to catch line-ending translation ("File
///   Header"). Chunks follow, each a 4-byte ID and a little-endian 32-bit size ("Chunks"); unknown ones are skipped by
///   their size. <c>INFO</c> comes first.
///  </para>
///  <para>
///   Version 2 keeps its captures in <c>STRM</c>, with a fixed 125-nanosecond tick ("STRM Chunk"). Version 3 keeps
///   them in <c>RWCP</c> chunks, each with its own tick in picoseconds and index times for each capture ("RWCP
///   Chunk"), and may add one solved revolution of a track in <c>SLVD</c> ("SLVD Chunk"). Both encode each flux
///   interval as a byte of ticks, a 255 adding 255 and going on to the next byte. A <c>bits</c> capture, a
///   bitstream the references deprecate, is not flux and is not kept.
///  </para>
/// </remarks>
public sealed class A2rImage
{
    // Version 2's tick ("STRM Chunk": "125 nanoseconds per tick").
    private const long Version2TickPicoseconds = 125_000;

    private A2rImage(int version, int driveType, bool writeProtected, int hardSectors, IReadOnlyDictionary<string, string> metadata, IReadOnlyList<A2rCapture> captures)
    {
        Version = version;
        DriveType = driveType;
        IsWriteProtected = writeProtected;
        HardSectors = hardSectors;
        Metadata = metadata;
        Captures = captures;
    }

    /// <summary>
    ///  Gets the version: 2 or 3.
    /// </summary>
    public int Version { get; }

    /// <summary>
    ///  Gets the drive the disk was read in, as version 3's <c>INFO</c> numbers it ("INFO Chunk", Drive Type): 1 a
    ///  5¼-inch 40-track drive stepped in quarter tracks, 2 Apple's 3½-inch drive, 3 a 5¼-inch 80-track drive, 4 a
    ///  5¼-inch 40-track double-sided drive, 5 a 3½-inch drive, 6 an 8-inch drive, 7 and 8 3-inch drives. Version 2's
    ///  disk type, 1 for 5¼ inches and 2 for 3½, is the same as types 1 and 2.
    /// </summary>
    public int DriveType { get; }

    /// <summary>
    ///  Gets whether the disk was write-protected.
    /// </summary>
    public bool IsWriteProtected { get; }

    /// <summary>
    ///  Gets the number of hard sectors, 0 for a soft-sectored disk; version 2 has only soft-sectored disks.
    /// </summary>
    public int HardSectors { get; }

    /// <summary>
    ///  Gets the <c>META</c> chunk's keys and values ("META Chunk"), such as <c>title</c> and <c>side</c>.
    /// </summary>
    public IReadOnlyDictionary<string, string> Metadata { get; }

    /// <summary>
    ///  Gets the flux captures in the order the image has them, a track's solved revolution last.
    /// </summary>
    public IReadOnlyList<A2rCapture> Captures { get; }

    /// <summary>
    ///  Gets whether the drive steps in quarter tracks, so a capture's location is a quarter track: drive type 1.
    /// </summary>
    public bool QuarterTracks => DriveType == 1;

    /// <summary>
    ///  Gets whether an image starts with an A2R 2 or 3 header.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is A2R.</returns>
    public static bool IsA2r(ReadOnlySpan<byte> image) =>
        image.Length >= 8
            && image[..3].SequenceEqual("A2R"u8)
            && image[3] is (byte)'2' or (byte)'3'
            && image[4..8].SequenceEqual((ReadOnlySpan<byte>)[0xFF, 0x0A, 0x0D, 0x0A]);

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidDataException">The image is not A2R 2 or 3, or a chunk runs past its end.</exception>
    public static A2rImage Read(ReadOnlySpan<byte> image)
    {
        if (!IsA2r(image)) { throw new InvalidDataException("The image is not A2R 2 or 3."); }
        int version = image[3] - '0';
        int driveType = 0;
        bool writeProtected = false;
        int hardSectors = 0;
        bool sawInfo = false;

        Dictionary<string, string> metadata = [with(StringComparer.Ordinal)];
        List<A2rCapture> captures = [];
        List<A2rCapture> solved = [];

        int offset = 8;
        while (image.Length - offset >= 8)
        {
            uint size = BinaryPrimitives.ReadUInt32LittleEndian(image[(offset + 4)..]);
            if (size > image.Length - offset - 8)
            {
                throw new InvalidDataException($"An A2R chunk at {offset} runs past the end of the image.");
            }

            ReadOnlySpan<byte> chunk = image.Slice(offset + 8, (int)size);
            switch (Encoding.ASCII.GetString(image.Slice(offset, 4)))
            {
                case "INFO":
                    // "INFO Chunk": version, 32-byte creator, then the disk or drive type, write protection,
                    // synchronization and, in version 3, the hard sector count.
                    if (chunk.Length < 36) { throw new InvalidDataException("The A2R INFO chunk is too short."); }
                    driveType = chunk[33];
                    writeProtected = chunk[34] == 1;
                    hardSectors = version >= 3 && chunk.Length >= 37 ? chunk[36] : 0;
                    sawInfo = true;
                    break;
                case "STRM" when version == 2:
                    ReadStream(chunk, captures);
                    break;
                case "RWCP" when version >= 3:
                    ReadRawCaptures(chunk, captures);
                    break;
                case "SLVD" when version >= 3:
                    ReadSolved(chunk, solved);
                    break;
                case "META":
                    ReadMetadata(chunk, metadata);
                    break;
            }

            offset += 8 + (int)size;
        }

        if (!sawInfo) { throw new InvalidDataException("The A2R image has no INFO chunk."); }
        return new(version, driveType, writeProtected, hardSectors, metadata, [.. captures, .. solved]);
    }

    // "STRM Chunk": each capture is its location, type, data length and estimated loop point, then its data; a location
    // of $FF ends them.
    private static void ReadStream(ReadOnlySpan<byte> chunk, List<A2rCapture> captures)
    {
        int offset = 0;
        while (offset < chunk.Length && chunk[offset] != 0xFF)
        {
            if (chunk.Length - offset < 10)
            {
                throw new InvalidDataException("An A2R STRM capture's header is cut short.");
            }

            int location = chunk[offset];
            int type = chunk[offset + 1];
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(chunk[(offset + 2)..]);
            uint loop = BinaryPrimitives.ReadUInt32LittleEndian(chunk[(offset + 6)..]);
            offset += 10;
            if (length > chunk.Length - offset)
            {
                throw new InvalidDataException("An A2R STRM capture runs past its chunk.");
            }

            ReadOnlySpan<byte> data = chunk.Slice(offset, (int)length);
            offset += (int)length;
            if (type is 1 or 3)
            {
                captures.Add(new(location, (A2rCaptureType)type, Version2TickPicoseconds, Intervals(data), loop == 0 ? null : loop));
            }
        }
    }

    // "RWCP Chunk": a version, the tick in picoseconds and 11 reserved bytes; then each capture, marked "C", with its
    // type, 16-bit location, index times and data; "X" ends them.
    private static void ReadRawCaptures(ReadOnlySpan<byte> chunk, List<A2rCapture> captures)
    {
        if (chunk.Length < 16) { throw new InvalidDataException("The A2R RWCP chunk is too short."); }
        long tick = BinaryPrimitives.ReadUInt32LittleEndian(chunk[1..]);
        if (tick == 0) { throw new InvalidDataException("An A2R RWCP chunk's resolution is zero."); }
        int offset = 16;
        while (offset < chunk.Length && chunk[offset] == (byte)'C')
        {
            if (chunk.Length - offset < 5) { throw new InvalidDataException("An A2R capture's header is cut short."); }
            int type = chunk[offset + 1];
            int location = BinaryPrimitives.ReadUInt16LittleEndian(chunk[(offset + 2)..]);
            int indexes = chunk[offset + 4];
            offset += 5;
            uint[] index = ReadIndexes(chunk, ref offset, indexes);
            if (chunk.Length - offset < 4) { throw new InvalidDataException("An A2R capture's header is cut short."); }
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(chunk[offset..]);
            offset += 4;
            if (length > chunk.Length - offset)
            {
                throw new InvalidDataException("An A2R capture runs past its chunk.");
            }

            ReadOnlySpan<byte> data = chunk.Slice(offset, (int)length);
            offset += (int)length;
            if (type is 1 or 3)
            {
                A2rCapture capture = new(location, (A2rCaptureType)type, tick, Intervals(data), RevolutionTicks: null)
                {
                    IndexTicks = index,
                };

                captures.Add(capture);
            }

        }
    }

    // "SLVD Chunk": a version, the tick and 11 reserved bytes; then each track, marked "T", with its location, mirror
    // distances, 6 reserved bytes, index times and flux; "X" ends them.
    private static void ReadSolved(ReadOnlySpan<byte> chunk, List<A2rCapture> solved)
    {
        if (chunk.Length < 16) { throw new InvalidDataException("The A2R SLVD chunk is too short."); }
        long tick = BinaryPrimitives.ReadUInt32LittleEndian(chunk[1..]);
        if (tick == 0) { throw new InvalidDataException("An A2R SLVD chunk's resolution is zero."); }
        int offset = 16;
        while (offset < chunk.Length && chunk[offset] == (byte)'T')
        {
            if (chunk.Length - offset < 12)
            {
                throw new InvalidDataException("An A2R solved track's header is cut short.");
            }

            int location = BinaryPrimitives.ReadUInt16LittleEndian(chunk[(offset + 1)..]);
            int indexes = chunk[offset + 11];
            offset += 12;
            uint[] index = ReadIndexes(chunk, ref offset, indexes);
            if (chunk.Length - offset < 4)
            {
                throw new InvalidDataException("An A2R solved track's header is cut short.");
            }

            uint length = BinaryPrimitives.ReadUInt32LittleEndian(chunk[offset..]);
            offset += 4;
            if (length > chunk.Length - offset)
            {
                throw new InvalidDataException("An A2R solved track runs past its chunk.");
            }

            int[] flux = Intervals(chunk.Slice(offset, (int)length));
            offset += (int)length;

            // A solved track is one revolution that loops on itself.
            long revolution = 0;
            foreach (int interval in flux) { revolution += interval; }
            A2rCapture track = new(location, A2rCaptureType.Solved, tick, flux, revolution == 0 ? null : revolution)
            {
                IndexTicks = index,
            };

            solved.Add(track);
        }
    }

    private static uint[] ReadIndexes(ReadOnlySpan<byte> chunk, ref int offset, int count)
    {
        if (chunk.Length - offset < count * 4)
        {
            throw new InvalidDataException("An A2R capture's index times are cut short.");
        }

        uint[] index = new uint[count];
        for (int at = 0; at < count; at++)
        {
            index[at] = BinaryPrimitives.ReadUInt32LittleEndian(chunk[(offset + (at * 4))..]);
        }

        offset += count * 4;
        return index;
    }

    // "STRM Chunk" and "RWCP Chunk": a byte of ticks per interval, 255 adding 255 and going on.
    private static int[] Intervals(ReadOnlySpan<byte> data)
    {

        List<int> intervals = [with(data.Length)];
        int ticks = 0;
        foreach (byte value in data)
        {
            ticks += value;
            if (value == 255) { continue; }
            intervals.Add(ticks);
            ticks = 0;
        }

        return [.. intervals];
    }

    // "META Chunk": UTF-8 rows of a key, a tab and a value, each ending in a line feed.
    private static void ReadMetadata(ReadOnlySpan<byte> chunk, Dictionary<string, string> metadata)
    {
        foreach (string row in Encoding.UTF8.GetString(chunk).Split('\n'))
        {
            int tab = row.IndexOf('\t', StringComparison.Ordinal);
            if (tab > 0) { metadata[row[..tab]] = row[(tab + 1)..]; }
        }
    }
}