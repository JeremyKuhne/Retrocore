// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Chd;

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads the IPF image of a disk, the Software Preservation Society's: what was written on each track, from which this
///  gets the sectors, their places and times, and the track as a read track command gives it, as an STX image has them.
/// </summary>
/// <remarks>
///  <para>
///   This follows Jean Louis-Guérin's <em>IPF Documentation</em> (version 1.6, 2016), section 3. The society publishes a
///   library to read the format, whose license isn't a free one, and no description.
///  </para>
///  <para>
///   An image is a list of records, each with a type, a length and a CRC, and all big-endian: CAPS, which marks the file;
///   INFO, which says what made it and for which computers; an IMGE for each track, with its size and the place of its
///   first block; and a DATA for each of those, with the track's blocks. A block is about a sector: a descriptor, a list
///   of data elements and up to two lists of elements that fill the gap after it (<see cref="IpfTrack"/>).
///  </para>
///  <para>
///   The document leaves open what these say of real images, which was found from 22 of them. Ten have an STX image of the
///   same disk, or of another copy of it, whose tracks read the same from both, byte for byte, but for where a track's end
///   meets its start:
///  </para>
///  <para>
///   - A gap element's count is of bits of gap, not of its sample's repeats.<br/>
///   - An element of random bits has as many bits as its count says, clock and data for each.<br/>
///   - A Copylock ST track (density 5) has its sixth block recorded about 5% slower.
///  </para>
/// </remarks>
public static class IpfFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "IPF";

    private const int HeaderSize = 12;
    private const int InfoSize = 96;
    private const int ImageSize = 80;
    private const int DataSize = 28;

    // A field's offset in its record.
    private const int LengthOffset = 4;
    private const int CrcOffset = 8;
    private const int EncoderOffset = 16;
    private const int PlatformsOffset = 60;
    private const int PlatformCount = 4;
    private const int TrackOffset = 12;
    private const int SideOffset = 16;
    private const int DensityOffset = 20;
    private const int StartOffset = 36;
    private const int BlockCountOffset = 52;
    private const int ImageKeyOffset = 64;
    private const int DataLengthOffset = 12;
    private const int DataCrcOffset = 20;
    private const int DataKeyOffset = 24;

    private static readonly string[] s_platforms =
        ["", "Amiga", "Atari ST", "PC", "Amstrad CPC", "Spectrum", "SAM Coupé", "Archimedes", "Commodore 64", "Atari 8-bit"];

    // The CPC's and the Spectrum's numbers in that list.
    private const uint CpcPlatform = 4;
    private const uint SpectrumPlatform = 5;

    /// <summary>
    ///  Gets whether an image starts as an IPF does.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it does.</returns>
    public static bool IsIpf(ReadOnlySpan<byte> image) =>
        image.Length >= HeaderSize && image.StartsWith("CAPS"u8) && Field(image, LengthOffset) == HeaderSize;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image isn't an IPF, is damaged, or is of a disk with no sectors that a PC's or an Atari ST's controller reads.
    /// </exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (!IsIpf(image)) { throw new InvalidDataException("The image isn't an IPF."); }
        Dictionary<uint, Range> tracks = [];
        FloppyDisk disk = new();
        HashSet<(int, int)> read = [];
        int expected = 0;
        uint encoder = 0;
        string platforms = "";
        bool hasSectors = false;
        int position = 0;
        while (position < image.Length)
        {
            if (image.Length - position < HeaderSize) { throw Damaged("it ends in a record"); }
            uint length = Field(image[position..], LengthOffset);
            if (length < HeaderSize || length > image.Length - position)
            {
                throw Damaged("a record goes past its end");
            }

            Range place = position..(position + (int)length);
            ReadOnlySpan<byte> record = image[place];
            position += (int)length;
            if (record.StartsWith("INFO"u8))
            {
                Check(record, InfoSize);
                encoder = Field(record, EncoderOffset);
                platforms = Platforms(record);
            }
            else if (record.StartsWith("IMGE"u8))
            {
                Check(record, ImageSize);
                if (!tracks.TryAdd(Field(record, ImageKeyOffset), place)) { throw Damaged("two tracks have a key"); }
                if (Field(record, BlockCountOffset) != 0) { expected++; }
            }
            else if (record.StartsWith("DATA"u8))
            {
                Check(record, DataSize);
                uint size = Field(record, DataLengthOffset);
                if (size > image.Length - position) { throw Damaged("a track goes past its end"); }
                ReadOnlySpan<byte> blocks = image.Slice(position, (int)size);
                position += (int)size;
                if (!tracks.TryGetValue(Field(record, DataKeyOffset), out Range track))
                {
                    throw Damaged("it has a track with no place");
                }

                if (Field(image[track], BlockCountOffset) != 0) { expected--; }
                hasSectors |= ReadTrack(disk, read, image[track], Field(record, DataCrcOffset), blocks, encoder);
            }
        }

        if (expected != 0) { throw Damaged("a track has no data"); }
        return hasSectors
            ? disk
            : throw new InvalidDataException($"The IPF's disk{platforms} has no sectors of the kind that PCs and the Atari ST read.");
    }

    // Reads a track into the disk, and gets whether it has any sector.
    private static bool ReadTrack(
        FloppyDisk disk,
        HashSet<(int Cylinder, int Side)> read,
        ReadOnlySpan<byte> record,
        uint crc,
        ReadOnlySpan<byte> blocks,
        uint encoder)
    {
        uint cylinder = Field(record, TrackOffset);
        uint side = Field(record, SideOffset);
        uint count = Field(record, BlockCountOffset);
        if (cylinder >= FloppyDisk.MaximumCylinders || side > 1)
        {
            throw Damaged($"it has a track {cylinder}, side {side}");
        }

        if (!read.Add(((int)cylinder, (int)side))) { throw Damaged($"track {cylinder}, side {side}, is twice in it"); }

        // An unformatted track has no blocks.
        if (count == 0) { return false; }
        if (ChdImage.Crc32(blocks) != crc)
        {
            throw Damaged($"the checksum of track {cylinder}, side {side}, doesn't match");
        }

        try
        {
            IpfTrack track = IpfTrack.Read(blocks, (int)Math.Min(count, int.MaxValue), encoder, Field(record, StartOffset), Field(record, DensityOffset));
            IReadOnlyList<FloppySector> sectors = track.Sectors();
            foreach (FloppySector sector in sectors) { disk.Add((int)cylinder, (int)side, sector); }
            disk.SetTrackImage((int)cylinder, (int)side, track.Image());
            return sectors.Count != 0;
        }
        catch (InvalidDataException exception)
        {
            throw Damaged($"track {cylinder}, side {side}: {exception.Message}", exception);
        }
    }

    // Checks a record's length and its CRC, which is taken with the CRC's own field zero.
    private static void Check(ReadOnlySpan<byte> record, int size)
    {
        if (record.Length < size) { throw Damaged("a record is short"); }
        byte[] bytes = record.ToArray();
        bytes.AsSpan(CrcOffset, sizeof(uint)).Clear();
        if (ChdImage.Crc32(bytes) != Field(record, CrcOffset)) { throw Damaged("a record's checksum doesn't match"); }
    }

    /// <summary>
    ///  Gets whether an image is an IPF that says its disk is for the Spectrum, which is the +3.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsForSpectrum(ReadOnlySpan<byte> image) => IsFor(image, SpectrumPlatform);

    /// <summary>
    ///  Gets whether an image is an IPF that says its disk is for the Amstrad CPC.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsForCpc(ReadOnlySpan<byte> image) => IsFor(image, CpcPlatform);

    private static bool IsFor(ReadOnlySpan<byte> image, uint platform)
    {
        // The information record is the first after the header.
        if (!IsIpf(image) || image.Length < HeaderSize + PlatformsOffset + (PlatformCount * 4)) { return false; }
        ReadOnlySpan<byte> record = image[HeaderSize..];
        if (!record.StartsWith("INFO"u8)) { return false; }
        for (int index = 0; index < PlatformCount; index++)
        {
            if (Field(record, PlatformsOffset + (index * 4)) == platform) { return true; }
        }

        return false;
    }

    private static string Platforms(ReadOnlySpan<byte> record)
    {
        List<string> names = [];
        for (int index = 0; index < PlatformCount; index++)
        {
            uint platform = Field(record, PlatformsOffset + (index * 4));
            if (platform != 0 && platform < s_platforms.Length) { names.Add(s_platforms[platform]); }
        }

        return names.Count == 0 ? "" : $" ({string.Join(", ", names)})";
    }

    private static uint Field(ReadOnlySpan<byte> bytes, int offset) => BinaryPrimitives.ReadUInt32BigEndian(bytes[offset..]);

    private static InvalidDataException Damaged(string reason, Exception? inner = null) => new($"The IPF is damaged: {reason}.", inner);
}
