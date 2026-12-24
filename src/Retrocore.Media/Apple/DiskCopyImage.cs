// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media;

/// <summary>
///  A DiskCopy 4.2 image of a 400K or 800K Apple 3.5-inch GCR disk: each sector's 512 data bytes and its 12 tag
///  bytes, as the Lisa and the early Macintosh write them.
/// </summary>
/// <remarks>
///  <para>
///   The image is an 84-byte header, then the data bytes of every sector in order, then their tag bytes. The header
///   holds the disk's name (a Pascal string of up to 63 bytes), the data and tag sizes, a checksum of each, the
///   encoding (0 for 400K, 1 for 800K), the format byte the disk's sector headers carry, and <c>$0100</c>. Each
///   checksum adds the big-endian words and rotates the sum right one bit after each; the tag checksum leaves out the
///   first sector's 12 bytes, as DiskCopy's does (every image of the TOSEC Lisa set checks out only that way).
///  </para>
///  <para>
///   Sectors are in track order, a track's sectors in sector order, and on an 800K disk side 0 before side 1 for each
///   track. Tracks 0-15 hold 12 sectors, and each group of 16 after holds one fewer, down to 8.
///  </para>
/// </remarks>
public sealed class DiskCopyImage : IMedium
{
    /// <summary>
    ///  The <see cref="MediumSnapshot.Kind"/> of a disk's snapshot: a DiskCopy 4.2 image with its tags, which
    ///  <see cref="Load"/> reads back.
    /// </summary>
    public const string SnapshotKind = "dc42";

    /// <summary>
    ///  The header's size.
    /// </summary>
    public const int HeaderSize = 0x54;

    /// <summary>
    ///  A sector's data bytes.
    /// </summary>
    public const int SectorSize = 512;

    /// <summary>
    ///  A sector's tag bytes.
    /// </summary>
    public const int TagSize = 12;

    /// <summary>
    ///  The tracks on a side.
    /// </summary>
    public const int Tracks = 80;

    /// <summary>
    ///  The sectors on one side of a disk.
    /// </summary>
    public const int SectorsPerSide = 800;

    private const int NameLength = 63;

    private readonly byte[] _data;
    private readonly byte[] _tags;
    private bool _writeProtected;

    private DiskCopyImage(string name, int sides, byte formatByte, byte[] data, byte[] tags)
    {
        Name = name;
        Sides = sides;
        FormatByte = formatByte;
        _data = data;
        _tags = tags;
    }

    /// <summary>
    ///  Gets the disk's name.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the sides: 1 for a 400K disk, 2 for an 800K one.
    /// </summary>
    public int Sides { get; }

    /// <summary>
    ///  Gets the format byte the disk's sector headers carry.
    /// </summary>
    public byte FormatByte { get; }

    /// <summary>
    ///  Gets the data bytes of every sector.
    /// </summary>
    public ReadOnlySpan<byte> Data => _data;

    /// <summary>
    ///  Gets the tag bytes of every sector.
    /// </summary>
    public ReadOnlySpan<byte> Tags => _tags;

    /// <summary>
    ///  Gets the format byte that the Macintosh gives a disk: 2 for the sectors' interleave, and <c>$20</c> for two
    ///  sides.
    /// </summary>
    /// <param name="sides">1 or 2.</param>
    /// <returns>The byte.</returns>
    public static byte MacintoshFormat(int sides) => sides == 2 ? (byte)0x22 : (byte)0x02;

    /// <summary>
    ///  Reads an image, checking its header and both checksums.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not a DiskCopy 4.2 image of a 400K or 800K GCR disk, or a checksum doesn't match.
    /// </exception>
    public static DiskCopyImage Load(ReadOnlySpan<byte> image)
    {
        if (image.Length < HeaderSize || image[0] > NameLength || image[0x52] != 1 || image[0x53] != 0)
        {
            throw new InvalidDataException("This is not a DiskCopy 4.2 image.");
        }

        byte encoding = image[0x50];
        if (encoding > 1)
        {
            throw new InvalidDataException($"Only 400K and 800K GCR disks are supported; this image's encoding is {encoding}.");
        }

        int sides = encoding + 1;
        int sectors = SectorsPerSide * sides;
        uint dataSize = BinaryPrimitives.ReadUInt32BigEndian(image[0x40..]);
        uint tagSize = BinaryPrimitives.ReadUInt32BigEndian(image[0x44..]);
        if (dataSize != (uint)(sectors * SectorSize)
            || tagSize is not 0 && tagSize != (uint)(sectors * TagSize)
            || image.Length != HeaderSize + dataSize + tagSize)
        {
            throw new InvalidDataException("The image's sizes don't match its encoding.");
        }

        ReadOnlySpan<byte> data = image.Slice(HeaderSize, (int)dataSize);
        ReadOnlySpan<byte> tags = image.Slice(HeaderSize + (int)dataSize, (int)tagSize);
        if (Checksum(data) != BinaryPrimitives.ReadUInt32BigEndian(image[0x48..])
            || TagChecksum(tags) != BinaryPrimitives.ReadUInt32BigEndian(image[0x4C..]))
        {
            throw new InvalidDataException("The image's checksums don't match its contents.");
        }

        byte[] allTags = new byte[sectors * TagSize];
        tags.CopyTo(allTags);
        string name = Encoding.Latin1.GetString(image.Slice(1, image[0]));
        return new(name, sides, image[0x51], data.ToArray(), allTags);
    }

    /// <summary>
    ///  Makes a disk from its sectors.
    /// </summary>
    /// <param name="name">The disk's name, up to 63 characters.</param>
    /// <param name="data">Every sector's data bytes: 400K or 800K.</param>
    /// <param name="tags">Every sector's tag bytes, or empty for none.</param>
    /// <param name="formatByte">The format byte for the sector headers.</param>
    /// <returns>The disk.</returns>
    public static DiskCopyImage Create(string name, ReadOnlySpan<byte> data, ReadOnlySpan<byte> tags, byte formatByte)
    {
        ArgumentNullException.ThrowIfNull(name);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(name.Length, NameLength, nameof(name));
        int sides = data.Length / (SectorsPerSide * SectorSize);
        if (sides is not (1 or 2) || data.Length != sides * SectorsPerSide * SectorSize)
        {
            throw new ArgumentException("A disk holds 400K or 800K.", nameof(data));
        }

        int tagBytes = sides * SectorsPerSide * TagSize;
        if (tags.Length is not 0 && tags.Length != tagBytes)
        {
            throw new ArgumentException("There are 12 tag bytes for each sector, or none.", nameof(tags));
        }

        byte[] allTags = new byte[tagBytes];
        tags.CopyTo(allTags);
        return new(name, sides, formatByte, data.ToArray(), allTags);
    }

    /// <summary>
    ///  Gets the sectors on a track.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <returns>12 on tracks 0-15, down to 8 on tracks 64-79.</returns>
    public static int SectorsOnTrack(int track)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(track);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(track, Tracks);
        return 12 - (track / 16);
    }

    /// <summary>
    ///  Gets a sector's data bytes.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="sector">The sector on the track.</param>
    /// <returns>The 512 bytes.</returns>
    public ReadOnlySpan<byte> SectorData(int track, int side, int sector) =>
        _data.AsSpan(IndexOf(track, side, sector) * SectorSize, SectorSize);

    /// <summary>
    ///  Gets a sector's tag bytes.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="sector">The sector on the track.</param>
    /// <returns>The 12 bytes.</returns>
    public ReadOnlySpan<byte> SectorTags(int track, int side, int sector) =>
        _tags.AsSpan(IndexOf(track, side, sector) * TagSize, TagSize);

    /// <summary>
    ///  Gets whether a sector has changed since the disk was read, made or saved.
    /// </summary>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A DiskCopy 4.2 image doesn't hold the write-protect tab, so a change doesn't make the disk
    ///   <see cref="IsDirty"/>.
    ///  </para>
    /// </remarks>
    public bool IsWriteProtected
    {
        get => _writeProtected;
        set
        {
            if (value == _writeProtected)
            {
                return;
            }

            _writeProtected = value;
            Version++;
        }
    }

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The snapshot is the disk's DiskCopy 4.2 image (<see cref="SnapshotKind"/>), which holds all of it.
    ///  </para>
    /// </remarks>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, _writeProtected, ToImage());

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    /// <summary>
    ///  Writes a sector's tag and data bytes.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="sector">The sector on the track.</param>
    /// <param name="tags">The 12 tag bytes.</param>
    /// <param name="data">The 512 data bytes.</param>
    public void WriteSector(int track, int side, int sector, ReadOnlySpan<byte> tags, ReadOnlySpan<byte> data)
    {
        ArgumentOutOfRangeException.ThrowIfNotEqual(tags.Length, TagSize, nameof(tags));
        ArgumentOutOfRangeException.ThrowIfNotEqual(data.Length, SectorSize, nameof(data));
        int index = IndexOf(track, side, sector);
        Span<byte> sectorTags = _tags.AsSpan(index * TagSize, TagSize);
        Span<byte> sectorData = _data.AsSpan(index * SectorSize, SectorSize);
        if (sectorTags.SequenceEqual(tags) && sectorData.SequenceEqual(data))
        {
            return;
        }

        tags.CopyTo(sectorTags);
        data.CopyTo(sectorData);
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  Writes the disk as a DiskCopy 4.2 image, with its tags.
    /// </summary>
    /// <returns>The image.</returns>
    public byte[] ToImage()
    {
        byte[] image = new byte[HeaderSize + _data.Length + _tags.Length];
        byte[] name = Encoding.Latin1.GetBytes(Name);
        image[0] = (byte)name.Length;
        name.CopyTo(image, 1);
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(0x40), (uint)_data.Length);
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(0x44), (uint)_tags.Length);
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(0x48), Checksum(_data));
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(0x4C), TagChecksum(_tags));
        image[0x50] = (byte)(Sides - 1);
        image[0x51] = FormatByte;
        image[0x52] = 1;
        _data.CopyTo(image, HeaderSize);
        _tags.CopyTo(image, HeaderSize + _data.Length);
        return image;
    }

    /// <summary>
    ///  Replaces an image's data bytes and their checksum, and keeps the rest of it.
    /// </summary>
    /// <param name="image">The image, which <see cref="Load"/> or <see cref="DiskCopyMfmImage.Read"/> reads.</param>
    /// <param name="data">Every sector's data bytes, as many as the image has.</param>
    /// <returns>The new image.</returns>
    internal static byte[] Replace(ReadOnlySpan<byte> image, ReadOnlySpan<byte> data)
    {
        byte[] replaced = image.ToArray();
        data.CopyTo(replaced.AsSpan(HeaderSize));
        BinaryPrimitives.WriteUInt32BigEndian(replaced.AsSpan(0x48), Checksum(data));
        return replaced;
    }

    /// <summary>
    ///  Replaces the data bytes and the tags of an image that has tags, and their checksums, and keeps the rest of it.
    /// </summary>
    /// <param name="image">The image, which <see cref="Load"/> reads.</param>
    /// <param name="data">Every sector's data bytes, as many as the image has.</param>
    /// <param name="tags">Every sector's tag bytes.</param>
    /// <returns>The new image.</returns>
    internal static byte[] Replace(ReadOnlySpan<byte> image, ReadOnlySpan<byte> data, ReadOnlySpan<byte> tags)
    {
        byte[] replaced = Replace(image, data);
        tags.CopyTo(replaced.AsSpan(HeaderSize + data.Length));
        BinaryPrimitives.WriteUInt32BigEndian(replaced.AsSpan(0x4C), TagChecksum(tags));
        return replaced;
    }

    /// <summary>
    ///  Computes DiskCopy's checksum: the sum of the big-endian words, rotated right one bit after each.
    /// </summary>
    /// <param name="bytes">The bytes, an even number of them.</param>
    /// <returns>The checksum.</returns>
    public static uint Checksum(ReadOnlySpan<byte> bytes)
    {
        uint sum = 0;
        for (int i = 0; i + 1 < bytes.Length; i += 2)
        {
            sum = uint.RotateRight(sum + BinaryPrimitives.ReadUInt16BigEndian(bytes[i..]), 1);
        }

        return sum;
    }

    private static uint TagChecksum(ReadOnlySpan<byte> tags) => tags.Length > TagSize ? Checksum(tags[TagSize..]) : 0;

    private int IndexOf(int track, int side, int sector)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(side);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(side, Sides);
        int sectors = SectorsOnTrack(track);
        ArgumentOutOfRangeException.ThrowIfNegative(sector);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(sector, sectors);
        int index = 0;
        for (int t = 0; t < track; t++)
        {
            index += SectorsOnTrack(t) * Sides;
        }

        return index + (side * sectors) + sector;
    }
}
