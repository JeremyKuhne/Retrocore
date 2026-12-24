// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  Reads and writes JVC images, the Color Computer's <c>.dsk</c> files: each track's sectors in order, side 0
///  then side 1, after an optional header.
/// </summary>
/// <remarks>
///  <para>
///   The header is the image's length modulo 256 bytes long. Its bytes, each defaulting when the header is shorter,
///   are the sectors per track (18), the sides (1), the sector size code (1, 256 bytes), the first sector's number
///   (1) and an attribute byte that marks a sector's data address mark (0). The sectors are double density, as
///   Disk Extended Color BASIC formats them: 35 tracks of 18 256-byte sectors on one side is 161,280 bytes.
///  </para>
///  <para>
///   Images of OS-9 disks usually have no header even when the disk has two sides, as other programs read the geometry
///   from the disk itself: its first sector, OS-9's identification sector, gives the disk's sectors, sides and
///   sectors per track. A headerless image whose identification sector describes two sides of 18 sectors that fill it
///   is read as that and saves back without a header (<see cref="Sides"/>). So is one whose directory is that of a
///   DragonDOS disk of two sides, though a disk converted or made here gets the header, which other programs go by.
///  </para>
///  <para>
///   A disk saves back with the header it was read with, its sides grown to the disk's, so a geometry other than
///   Disk BASIC's stays. An image without one gains a header only when it would otherwise read as other
///   sides. A disk from elsewhere takes its geometry from its first track, with the shortest header that gives it.
///   Every track must then be sectors of that size, numbered from the first sector on, in double density with the
///   <c>$FB</c> mark, no CRC errors and IDs naming where they are; anything else is listed as lost. A track's sector
///   order is not kept, which a program sees only in its timing.
///  </para>
/// </remarks>
public static class JvcFormat
{
    /// <summary>
    ///  Disk BASIC's sectors per track.
    /// </summary>
    public const int SectorsPerTrack = 18;

    /// <summary>
    ///  Disk BASIC's sector size.
    /// </summary>
    public const int SectorSize = 256;

    /// <summary>
    ///  Disk BASIC's tracks.
    /// </summary>
    public const int Tracks = 35;

    // The track of a DragonDOS disk's directory.
    private const int DragonDosDirectory = 20;

    // The header's fields and the values a shorter header leaves them.
    private static readonly byte[] s_defaults = [SectorsPerTrack, 1, 1, 1];

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image's header is unsupported or its size is not whole tracks.
    /// </exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        int headerLength = image.Length % 256;
        ReadOnlySpan<byte> header = image[..headerLength];
        int sectors = headerLength > 0 ? header[0] : SectorsPerTrack;
        int sides = Sides(image);
        int sizeCode = headerLength > 2 ? header[2] : 1;
        int first = headerLength > 3 ? header[3] : 1;
        bool attributes = headerLength > 4 && header[4] != 0;
        if (sectors == 0 || sides is not (1 or 2) || sizeCode > 3 || attributes)
        {
            throw new InvalidDataException("The JVC header describes an unsupported geometry.");
        }

        int size = 128 << sizeCode;
        int trackLength = sectors * size * sides;
        ReadOnlySpan<byte> body = image[headerLength..];
        if (body.Length == 0 || body.Length % trackLength != 0)
        {
            throw new InvalidDataException("A JVC image is a whole number of tracks.");
        }

        FloppyDisk disk = new();
        int offset = 0;
        for (int track = 0; offset < body.Length; track++)
        {
            for (int side = 0; side < sides; side++)
            {
                for (int sector = 0; sector < sectors; sector++)
                {
                    ReadOnlySpan<byte> data = body.Slice(offset, size);
                    disk.Add(track, side, new((byte)track, (byte)side, (byte)(sector + first), data, doubleDensity: true));
                    offset += size;
                }
            }
        }

        return disk;
    }

    /// <summary>
    ///  Gets an image's header: its first bytes, as many as its length is past whole 256-byte blocks.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The header, empty for a headerless image.</returns>
    public static ReadOnlySpan<byte> Header(ReadOnlySpan<byte> image) => image[..(image.Length % 256)];

    /// <summary>
    ///  Writes a disk as JVC in the geometry of its first track, listing what that geometry cannot hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    /// <exception cref="InvalidOperationException">The sectors do not fill whole 256-byte blocks.</exception>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        IReadOnlyList<FloppySector> first = disk.Track(0, 0);
        byte[] fields =
        [
            first.Count is > 0 and < 256 ? (byte)first.Count : (byte)SectorsPerTrack,
            1,
            first.Count > 0 && first[0].SizeCode <= 3 ? first[0].SizeCode : (byte)1,   // JVC sizes 128 to 1024 bytes
            first.Count > 0 ? first.Min(sector => sector.Sector) : (byte)1,
        ];

        // Other programs do not look for DragonDOS's two sides in the directory, so the header says them.
        IReadOnlyList<FloppySector> directory = disk.Cylinders > DragonDosDirectory ? disk.Track(DragonDosDirectory, 0) : [];
        FloppySector? map = directory.FirstOrDefault(sector => sector.Sector == 1 && sector.Data.Length == SectorSize);
        if (map is not null && DragonDosDisk.Shape(map.Data) is { Sides: 2 }) { fields[1] = 2; }

        // The shortest header that gives the geometry: none for Disk BASIC's.
        int length = fields.Length;
        while (length > 0 && fields[length - 1] == s_defaults[length - 1]) { length--; }
        return Encode(disk, fields.AsSpan(0, length));
    }

    /// <summary>
    ///  Writes a disk as JVC with the header of the image it was read from, its sides grown to the disk's, listing
    ///  what that geometry cannot hold. No header gains one when the image would otherwise read as other sides.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="header">The header, as <see cref="Header"/> gives it; empty for none.</param>
    /// <returns>The image and its losses.</returns>
    /// <exception cref="ArgumentException">The header is not one <see cref="Read"/> takes.</exception>
    /// <exception cref="InvalidOperationException">
    ///  The sectors do not fill whole 256-byte blocks, which an odd number of 128-byte sectors leaves the image's length
    ///  unable to give its header's.
    /// </exception>
    public static EncodedImage Encode(FloppyDisk disk, ReadOnlySpan<byte> header)
    {
        ArgumentNullException.ThrowIfNull(disk);
        byte[] fields = [.. s_defaults];
        header[..Math.Min(header.Length, fields.Length)].CopyTo(fields);
        int sectors = fields[0];
        int size = 128 << fields[2];
        int firstSector = fields[3];
        if (sectors == 0 || fields[1] is not (1 or 2) || fields[2] > 3 || (header.Length > 4 && header[4] != 0))
        {
            throw new ArgumentException("The JVC header describes an unsupported geometry.", nameof(header));
        }

        // The header's length is the image's past whole 256-byte blocks, so the sectors must fill whole blocks.
        int sides = Math.Max(fields[1], disk.Sides);
        int cylinders = Math.Max(1, disk.Cylinders);
        int length = cylinders * sides * sectors * size;
        if (length % 256 != 0)
        {
            throw new InvalidOperationException(
                $"JVC cannot hold {cylinders * sides * sectors} sectors of {size} bytes, which do not fill whole "
                    + "256-byte blocks; save it as DMK.");
        }

        FloppyLosses losses = new();
        byte[] body = Sectors(disk, cylinders, sides, sectors, size, firstSector, "JVC", losses);

        // The header says how many sides the disk has, as when it gained one, unless the image reads as that without.
        fields[1] = (byte)sides;
        byte[] written = header.ToArray();
        if (header.Length >= 2) { written[1] = fields[1]; }
        else if (sides != (header.IsEmpty ? Sides(body) : 1)) { written = fields[..2]; }

        return new([.. written, .. body], losses.ToList());
    }

    /// <summary>
    ///  Gets how many sides an image has: its header's, or without one, two for an OS-9 disk whose identification
    ///  sector says so, or a DragonDOS disk whose directory does, and one otherwise.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The sides.</returns>
    public static int Sides(ReadOnlySpan<byte> image)
    {
        ReadOnlySpan<byte> header = Header(image);
        if (header.Length > 1) { return header[1]; }

        const int CylinderLength = 2 * SectorsPerTrack * SectorSize;
        if (image.Length == 0 || image.Length % CylinderLength != 0) { return 1; }

        // DD.TOT, the disk's sectors; bit 0 of DD.FMT, two sides; and DD.SPT, a track's sectors.
        int total = (image[0] << 16) | (image[1] << 8) | image[2];
        bool twoSides = total * SectorSize == image.Length
            && (image[0x10] & 1) != 0
            && ((image[0x11] << 8) | image[0x12]) == SectorsPerTrack;

        return twoSides || IsDragonDos(image) ? 2 : 1;
    }

    // Whether bare sectors are those of DragonDOS's disk of two sides, whose directory is where that puts it.
    private static bool IsDragonDos(ReadOnlySpan<byte> image)
    {
        const int Directory = DragonDosDirectory * 2 * SectorsPerTrack * SectorSize;
        return image.Length >= Directory + SectorSize
            && DragonDosDisk.Shape(image.Slice(Directory, SectorSize)) is { Sides: 2 } shape
            && shape.Tracks * 2 * SectorsPerTrack * SectorSize == image.Length;
    }

    /// <summary>
    ///  Writes a disk as JVC in the geometry of its first track, which must hold all of it.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidOperationException">JVC cannot hold all of the disk.</exception>
    public static byte[] Write(FloppyDisk disk)
    {
        EncodedImage encoded = Encode(disk);
        return encoded.IsLossless
            ? encoded.Bytes
            : throw new InvalidOperationException($"JVC cannot hold all of the disk: {string.Join(" ", encoded.Losses)}");
    }

    /// <summary>
    ///  Gets a disk's sectors as an image of bare sectors has them: by track, then side, then number.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="cylinders">The image's cylinders.</param>
    /// <param name="sides">The image's sides.</param>
    /// <param name="sectors">The sectors on a track.</param>
    /// <param name="size">A sector's bytes.</param>
    /// <param name="firstSector">The first sector's number.</param>
    /// <param name="format">The image's format, for the losses.</param>
    /// <param name="losses">Takes what the image cannot hold.</param>
    /// <returns>The bytes.</returns>
    internal static byte[] Sectors(
        FloppyDisk disk,
        int cylinders,
        int sides,
        int sectors,
        int size,
        int firstSector,
        string format,
        FloppyLosses losses)
    {
        byte[] body = new byte[cylinders * sides * sectors * size];
        for (int cylinder = 0; cylinder < cylinders; cylinder++)
        {
            for (int side = 0; side < sides; side++)
            {
                int track = ((cylinder * sides) + side) * sectors * size;
                Track(disk, cylinder, side, body.AsSpan(track, sectors * size), size, firstSector, format, losses);
            }
        }

        return body;
    }

    // A track's sectors in order from the first sector's number, each where its number puts it.
    private static void Track(
        FloppyDisk disk,
        int cylinder,
        int side,
        Span<byte> track,
        int size,
        int firstSector,
        string format,
        FloppyLosses losses)
    {
        int sectors = track.Length / size;
        bool[] seen = new bool[sectors];
        foreach (FloppySector sector in disk.Track(cylinder, side))
        {
            // Sector numbers wrap past 255, as Read numbers them.
            int index = (byte)(sector.Sector - firstSector);
            if (index >= sectors || seen[index])
            {
                losses.Add($"Sectors other than {Numbers(firstSector, sectors)}, or repeated", cylinder);
                continue;
            }

            if (sector.Data.Length != size)
            {
                losses.Add($"Sectors of other than {size} bytes", cylinder);
                continue;
            }

            seen[index] = true;
            if (!sector.DoubleDensity) { losses.Add("Single-density sectors", cylinder); }
            if (sector.DataAddressMark != 0xFB) { losses.Add("Data address marks other than $FB", cylinder); }
            if (sector.CrcError) { losses.Add("Sectors with CRC errors", cylinder); }
            if (sector.Track != cylinder || sector.Side != side)
            {
                losses.Add("Sector IDs naming another track or side", cylinder);
            }

            sector.Data.CopyTo(track[(index * size)..]);
        }

        if (seen.Contains(value: false))
        {
            losses.Add($"Sectors {Numbers(firstSector, sectors)} missing, which {format} writes as zeros", cylinder);
        }
    }

    // A track's sector numbers, from the first, wrapping past 255.
    private static string Numbers(int firstSector, int sectors) => $"{firstSector}-{(byte)(firstSector + sectors - 1)}";

    /// <summary>
    ///  Creates a disk formatted as Disk BASIC's DSKINI leaves it: every byte <c>$FF</c>, which on track 17 is a
    ///  granule table with all 68 granules free and an empty directory.
    /// </summary>
    /// <returns>The disk.</returns>
    public static FloppyDisk Formatted()
    {
        byte[] image = new byte[Tracks * SectorsPerTrack * SectorSize];
        image.AsSpan().Fill(0xFF);
        return Read(image);
    }
}
