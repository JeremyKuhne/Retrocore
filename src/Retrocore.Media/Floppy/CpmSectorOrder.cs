// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Altair;

namespace Retrocore.Media.Floppy;

/// <summary>
///  A CP/M disk's records in CP/M's order, which <see cref="CpmDisk"/> reads and writes, from the order a machine's
///  image holds them in, and back.
/// </summary>
/// <remarks>
///  <para>
///   Each read gives the disk's every track, its records in the order CP/M numbers them, one after another, as
///   <see cref="CpmGeometry.TrackBytes"/> counts them; each write puts back the sectors whose records differ, and
///   leaves the rest of the image as it was. The orders were read off the machines' own CP/M disks, where they make
///   every directory entry CP/M's and one text file on each disk, which the tests check, read clean.
///  </para>
/// </remarks>
public static class CpmSectorOrder
{
    /// <summary>
    ///  The size of a SoftCard disk's image: 35 tracks of sixteen 256-byte sectors.
    /// </summary>
    public const int SoftCardBytes = 35 * 16 * 256;

    // DOS 3.3's order: the physical sector its logical sector n is, which a DOS-order image keeps its sectors in.
    private static readonly int[] s_dosPhysical = [0, 13, 11, 9, 7, 5, 3, 1, 14, 12, 10, 8, 6, 4, 2, 15];

    // The Altair CP/M 2.2b BIOS's translate table (tranTbl): the one-based sector CP/M's record n is.
    private static readonly int[] s_altairTranslate =
    [
        1, 9, 17, 25, 3, 11, 19, 27, 5, 13, 21, 29, 7, 15, 23, 31,
        2, 10, 18, 26, 4, 12, 20, 28, 6, 14, 22, 30, 8, 16, 24, 32
    ];

    // The same table for the Minidisk, whose BIOS reads every other sector and swaps none.
    private static readonly int[] s_minidiskTranslate = [1, 3, 5, 7, 9, 11, 13, 15, 2, 4, 6, 8, 10, 12, 14, 16];

    // CP/M's standard translate table, a skew of 6 (the skeletal CBIOS of Digital Research's CP/M 2): the
    // one-based sector its record n is.
    private static readonly int[] s_ibmTranslate =
        [1, 7, 13, 19, 25, 5, 11, 17, 23, 3, 9, 15, 21, 2, 8, 14, 20, 26, 6, 12, 18, 24, 4, 10, 16, 22];

    /// <summary>
    ///  Gets the records of an 8-inch CP/M disk in IBM's 3740 format, from its raw image: CP/M's record n is the sector
    ///  its standard translate table gives, on every track.
    /// </summary>
    /// <param name="image">The image, 256,256 bytes.</param>
    /// <returns>The records, 77 tracks of 26.</returns>
    /// <exception cref="ArgumentException">The image is not 256,256 bytes.</exception>
    public static byte[] Ibm3740(ReadOnlySpan<byte> image)
    {
        CheckIbm3740(image.Length);
        byte[] records = new byte[image.Length];
        for (int record = 0; record < records.Length / CpmDisk.RecordSize; record++)
        {
            image.Slice(Ibm3740Offset(record), CpmDisk.RecordSize).CopyTo(records.AsSpan(record * CpmDisk.RecordSize));
        }

        return records;
    }

    /// <summary>
    ///  Puts an 8-inch CP/M disk's records back in its raw image, in the order
    ///  <see cref="Ibm3740(ReadOnlySpan{byte})"/> reads them.
    /// </summary>
    /// <param name="image">The image, which is changed.</param>
    /// <param name="records">The records.</param>
    /// <exception cref="ArgumentException">The image or the records are not 256,256 bytes.</exception>
    public static void Ibm3740(byte[] image, ReadOnlySpan<byte> records)
    {
        ArgumentNullException.ThrowIfNull(image);
        CheckIbm3740(image.Length);
        CheckIbm3740(records.Length);
        for (int record = 0; record < records.Length / CpmDisk.RecordSize; record++)
        {
            records.Slice(record * CpmDisk.RecordSize, CpmDisk.RecordSize).CopyTo(image.AsSpan(Ibm3740Offset(record)));
        }
    }

    /// <summary>
    ///  Gets the records of an 8-inch CP/M disk in IBM's 3740 format, as
    ///  <see cref="Ibm3740(ReadOnlySpan{byte})"/> does from a raw image.
    /// </summary>
    /// <param name="disk">The disk; its tracks past the 77th are left out.</param>
    /// <returns>The records, 77 tracks of 26.</returns>
    /// <exception cref="InvalidDataException">The disk lacks one of the sectors.</exception>
    public static byte[] Ibm3740(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        byte[] records = new byte[Ibm3740Format.Length];
        for (int record = 0; record < records.Length / CpmDisk.RecordSize; record++)
        {
            Ibm3740Sector(disk, record).Data.CopyTo(records.AsSpan(record * CpmDisk.RecordSize));
        }

        return records;
    }

    /// <summary>
    ///  Puts an 8-inch CP/M disk's records back on it, in the order <see cref="Ibm3740(FloppyDisk)"/> reads them,
    ///  writing only the sectors that differ.
    /// </summary>
    /// <param name="disk">The disk, which is changed.</param>
    /// <param name="records">The records.</param>
    /// <exception cref="ArgumentException">The records are not 256,256 bytes.</exception>
    /// <exception cref="InvalidDataException">The disk lacks one of the sectors; nothing is written then.</exception>
    public static void Ibm3740(FloppyDisk disk, ReadOnlySpan<byte> records)
    {
        ArgumentNullException.ThrowIfNull(disk);
        CheckIbm3740(records.Length);

        // Every sector is found before the first is written, so a disk missing one is left as it was.
        int count = records.Length / CpmDisk.RecordSize;
        FloppySector[] sectors = [.. Enumerable.Range(0, count).Select(record => Ibm3740Sector(disk, record))];
        for (int record = 0; record < sectors.Length; record++)
        {
            ReadOnlySpan<byte> data = records.Slice(record * CpmDisk.RecordSize, CpmDisk.RecordSize);
            if (!sectors[record].Data.SequenceEqual(data))
            {
                disk.Write(sectors[record], data, sectors[record].DataAddressMark);
            }
        }
    }

    /// <summary>
    ///  Gets the records of a SoftCard CP/M disk, a 35-track DOS-order image of sixteen 256-byte sectors: CP/M's
    ///  256-byte sector n is physical sector 3n, wrapping at 16, which the image keeps where DOS keeps that sector.
    /// </summary>
    /// <param name="image">The image, 143,360 bytes.</param>
    /// <returns>The records.</returns>
    /// <exception cref="ArgumentException">The image is not 143,360 bytes.</exception>
    public static byte[] SoftCard(ReadOnlySpan<byte> image)
    {
        CheckSoftCard(image.Length);
        byte[] records = new byte[image.Length];
        for (int track = 0; track < 35; track++)
        {
            for (int sector = 0; sector < 16; sector++)
            {
                image.Slice(SoftCardOffset(track, sector), 256).CopyTo(records.AsSpan((track * 4096) + (sector * 256)));
            }
        }

        return records;
    }

    /// <summary>
    ///  Puts a SoftCard CP/M disk's records back in its image, in the order <see cref="SoftCard(ReadOnlySpan{byte})"/>
    ///  reads them, writing only the sectors that differ.
    /// </summary>
    /// <param name="image">The image, which is changed.</param>
    /// <param name="records">The records.</param>
    /// <exception cref="ArgumentException">The image or the records are not 143,360 bytes.</exception>
    public static void SoftCard(byte[] image, ReadOnlySpan<byte> records)
    {
        ArgumentNullException.ThrowIfNull(image);
        CheckSoftCard(image.Length);
        CheckSoftCard(records.Length);
        for (int track = 0; track < 35; track++)
        {
            for (int sector = 0; sector < 16; sector++)
            {
                ReadOnlySpan<byte> data = records.Slice((track * 4096) + (sector * 256), 256);
                Span<byte> target = image.AsSpan(SoftCardOffset(track, sector), 256);
                if (!target.SequenceEqual(data)) { data.CopyTo(target); }
            }
        }
    }

    /// <summary>
    ///  Gets the records of a TRS-80 Model 4 CP/M disk, its first side's 40 tracks of eighteen 256-byte sectors,
    ///  numbered from 1: CP/M's 256-byte sectors take every other sector, 1, 3 and on to 17, then 2, 4 and on to 18. A
    ///  track or side past those is not CP/M's, and left alone.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The records, 40 tracks of 36.</returns>
    /// <exception cref="InvalidDataException">
    ///  The disk has fewer than 40 tracks, or one of them lacks one of its eighteen sectors.
    /// </exception>
    public static byte[] Model4(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        CheckModel4(disk);
        byte[] records = new byte[Model4Tracks * 18 * 256];
        for (int track = 0; track < Model4Tracks; track++)
        {
            for (int sector = 0; sector < 18; sector++)
            {
                Model4Sector(disk, track, sector).Data.CopyTo(records.AsSpan(((track * 18) + sector) * 256));
            }
        }

        return records;
    }

    /// <summary>
    ///  Puts a Model 4 CP/M disk's records back on it, in the order <see cref="Model4(FloppyDisk)"/> reads them,
    ///  writing only the sectors that differ.
    /// </summary>
    /// <param name="disk">The disk, which is changed.</param>
    /// <param name="records">The records.</param>
    /// <exception cref="ArgumentException">The records are not 40 tracks'.</exception>
    /// <exception cref="InvalidDataException">
    ///  The disk has fewer than 40 tracks, or one of them lacks one of its eighteen sectors; nothing is written then.
    /// </exception>
    public static void Model4(FloppyDisk disk, ReadOnlySpan<byte> records)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (records.Length != Model4Tracks * 18 * 256)
        {
            throw new ArgumentException(
                $"The records are {records.Length} bytes; CP/M's 40 tracks of a Model 4 disk are {Model4Tracks * 18 * 256}.", nameof(records));
        }

        CheckModel4(disk);

        // Every sector is found before the first is written, so a disk missing one is left as it was.
        FloppySector[] sectors = [.. Enumerable.Range(0, Model4Tracks * 18).Select(index => Model4Sector(disk, index / 18, index % 18))];
        for (int index = 0; index < sectors.Length; index++)
        {
            ReadOnlySpan<byte> data = records.Slice(index * 256, 256);
            if (!sectors[index].Data.SequenceEqual(data))
            {
                disk.Write(sectors[index], data, sectors[index].DataAddressMark);
            }
        }
    }

    /// <summary>
    ///  Gets the records of a Kaypro II's or 4's CP/M disk: each cylinder's side 0, its sectors 0-9, then on a Kaypro
    ///  4's its side 1, 10-19, as the disk's raw image has them.
    /// </summary>
    /// <param name="disk">The disk; its cylinders past the 40th are left out.</param>
    /// <returns>The records, 40 or 80 tracks of 40.</returns>
    /// <exception cref="InvalidDataException">
    ///  The disk has fewer than 40 cylinders, or lacks one of their sectors.
    /// </exception>
    public static byte[] Kaypro(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (disk.Cylinders < KayproFormat.Tracks)
        {
            throw new InvalidDataException($"The disk has {disk.Cylinders} cylinders; a Kaypro's has {KayproFormat.Tracks}.");
        }

        byte[] records = new byte[disk.Sides * KayproFormat.SingleSidedLength];
        for (int index = 0; index < records.Length / KayproFormat.SectorSize; index++)
        {
            KayproSector(disk, index).Data.CopyTo(records.AsSpan(index * KayproFormat.SectorSize));
        }

        return records;
    }

    /// <summary>
    ///  Puts a Kaypro CP/M disk's records back on it, in the order <see cref="Kaypro(FloppyDisk)"/> reads them, writing
    ///  only the sectors that differ.
    /// </summary>
    /// <param name="disk">The disk, which is changed.</param>
    /// <param name="records">The records.</param>
    /// <exception cref="ArgumentException">The records are not the disk's length.</exception>
    /// <exception cref="InvalidDataException">The disk lacks one of the sectors; nothing is written then.</exception>
    public static void Kaypro(FloppyDisk disk, ReadOnlySpan<byte> records)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (records.Length != disk.Sides * KayproFormat.SingleSidedLength)
        {
            throw new ArgumentException(
                $"The records are {records.Length} bytes; the disk's are {disk.Sides * KayproFormat.SingleSidedLength}.", nameof(records));
        }

        FloppySector[] sectors = [.. Enumerable.Range(0, records.Length / KayproFormat.SectorSize).Select(index => KayproSector(disk, index))];
        for (int index = 0; index < sectors.Length; index++)
        {
            ReadOnlySpan<byte> data = records.Slice(index * KayproFormat.SectorSize, KayproFormat.SectorSize);
            if (!sectors[index].Data.SequenceEqual(data))
            {
                disk.Write(sectors[index], data, sectors[index].DataAddressMark);
            }
        }
    }

    /// <summary>
    ///  Gets the records of an Altair CP/M 2.2b disk, 8-inch or Minidisk, as its BIOS reads them: CP/M's record n is the
    ///  BIOS's translated sector, and on an 8-inch disk's data tracks, from track 6, an odd one is the hard sector 16 from
    ///  it; its 128 bytes are from offset 3 of the 137-byte sector on the system tracks, and offset 7 on the data tracks,
    ///  which start at track 4 on a Minidisk.
    /// </summary>
    /// <param name="image">The image, of a length that <see cref="AltairDiskLayout.Find"/> knows.</param>
    /// <returns>The records, 77 tracks of 32, or 35 of 16.</returns>
    /// <exception cref="ArgumentException">The image is not an Altair disk's.</exception>
    public static byte[] Altair(ReadOnlySpan<byte> image)
    {
        AltairDiskLayout layout = AltairLayout(image.Length);
        byte[] records = new byte[layout.Tracks * layout.SectorsPerTrack * CpmDisk.RecordSize];
        for (int index = 0; index < layout.Tracks * layout.SectorsPerTrack; index++)
        {
            int track = index / layout.SectorsPerTrack;
            (int offset, _) = AltairSector(layout, index);
            image.Slice(offset + AltairPayload(layout, track), CpmDisk.RecordSize).CopyTo(records.AsSpan(index * CpmDisk.RecordSize));
        }

        return records;
    }

    /// <summary>
    ///  Puts an Altair CP/M disk's records back in its image, in the order <see cref="Altair(ReadOnlySpan{byte})"/>
    ///  reads them, each record that differs in a sector made as CP/M 2.2b's BIOS writes one: on a system track the
    ///  track with its top bit, <c>$0100</c>, the record, <c>$FF</c> and the record's checksum; on a data track the
    ///  track with its top bit, the sector (on an 8-inch disk the one before the hard sector's swap), two zeros, the
    ///  checksum, two zeros, the record and <c>$FF</c>. The checksum is the record's bytes' sum.
    /// </summary>
    /// <param name="image">The image, which is changed.</param>
    /// <param name="records">The records.</param>
    /// <exception cref="ArgumentException">The image or the records are not an Altair disk's.</exception>
    public static void Altair(byte[] image, ReadOnlySpan<byte> records)
    {
        ArgumentNullException.ThrowIfNull(image);
        AltairDiskLayout layout = AltairLayout(image.Length);
        int count = layout.Tracks * layout.SectorsPerTrack;
        if (records.Length != count * CpmDisk.RecordSize)
        {
            throw new ArgumentException($"The records are {records.Length} bytes; an Altair {layout.Name} disk's are {count * CpmDisk.RecordSize}.", nameof(records));
        }

        for (int index = 0; index < count; index++)
        {
            int track = index / layout.SectorsPerTrack;
            (int offset, int sector) = AltairSector(layout, index);
            ReadOnlySpan<byte> data = records.Slice(index * CpmDisk.RecordSize, CpmDisk.RecordSize);
            Span<byte> target = image.AsSpan(offset, AltairDisk.SectorBytes);
            int payload = AltairPayload(layout, track);
            if (target.Slice(payload, CpmDisk.RecordSize).SequenceEqual(data)) { continue; }

            byte sum = 0;
            foreach (byte value in data) { sum += value; }
            data.CopyTo(target[payload..]);
            target[0] = (byte)(track | 0x80);
            if (track < AltairDataTrack(layout))
            {
                target[1] = 0x00;
                target[2] = 0x01;
                target[131] = 0xFF;
                target[132] = sum;
            }
            else
            {
                target[1] = (byte)sector;
                target[2] = target[3] = target[5] = target[6] = 0;
                target[4] = sum;
                target[135] = 0xFF;
            }
        }
    }

    // The tracks of the Model 4's CP/M disk, a 40-track drive's.
    private const int Model4Tracks = 40;

    private static int Ibm3740Offset(int record) =>
        ((record / s_ibmTranslate.Length * s_ibmTranslate.Length) + s_ibmTranslate[record % s_ibmTranslate.Length] - 1)
            * CpmDisk.RecordSize;

    private static FloppySector Ibm3740Sector(FloppyDisk disk, int record)
    {
        int track = record / s_ibmTranslate.Length;
        int number = s_ibmTranslate[record % s_ibmTranslate.Length];
        return disk.Track(track, 0).FirstOrDefault(found => found.Sector == number && found.Data.Length == CpmDisk.RecordSize)
            ?? throw new InvalidDataException($"The disk has no 128-byte sector {number} on track {track}.");
    }

    private static void CheckIbm3740(int length)
    {
        if (length != Ibm3740Format.Length)
        {
            throw new ArgumentException(
                $"An 8-inch CP/M disk is {Ibm3740Format.Length:N0} bytes, 77 tracks of 26 128-byte sectors; this is {length:N0}.");
        }
    }

    private static int SoftCardOffset(int track, int sector) =>
        (track * 4096) + (Array.IndexOf(s_dosPhysical, (sector * 3) % 16) * 256);

    private static void CheckSoftCard(int length)
    {
        if (length != SoftCardBytes)
        {
            throw new ArgumentException($"A SoftCard CP/M disk is {SoftCardBytes:N0} bytes, 35 tracks of 16 256-byte sectors; this is {length:N0}.");
        }
    }

    private static void CheckModel4(FloppyDisk disk)
    {
        if (disk.Cylinders < Model4Tracks)
        {
            throw new InvalidDataException($"The disk has {disk.Cylinders} tracks; CP/M's Model 4 disk has {Model4Tracks}.");
        }
    }

    private static FloppySector KayproSector(FloppyDisk disk, int index)
    {
        int track = index / KayproFormat.SectorsPerTrack;
        int cylinder = track / disk.Sides;
        int side = track % disk.Sides;
        int number = (side * KayproFormat.SectorsPerTrack) + (index % KayproFormat.SectorsPerTrack);
        return disk.Track(cylinder, side)
            .FirstOrDefault(found => found.Sector == number && found.Data.Length == KayproFormat.SectorSize)
            ?? throw new InvalidDataException($"The disk has no 512-byte sector {number} on cylinder {cylinder}, side {side}.");
    }

    private static FloppySector Model4Sector(FloppyDisk disk, int track, int sector)
    {
        int number = sector < 9 ? 1 + (sector * 2) : 2 + ((sector - 9) * 2);
        return disk.Track(track, 0).FirstOrDefault(found => found.Sector == number && found.Data.Length == 256)
            ?? throw new InvalidDataException($"The disk has no 256-byte sector {number} on track {track}.");
    }

    // The first data track of an Altair's disk, whose sectors' format differs from the system tracks'.
    private static int AltairDataTrack(AltairDiskLayout layout) => layout == AltairDiskLayout.Minidisk ? 4 : 6;

    // The offset in the image of a record's sector, counting from the disk's first, and the sector's number before the
    // 8-inch disk's data tracks' swap.
    private static (int Offset, int Sector) AltairSector(AltairDiskLayout layout, int index)
    {
        (int track, int record) = Math.DivRem(index, layout.SectorsPerTrack);
        bool isMinidisk = layout == AltairDiskLayout.Minidisk;
        int sector = (isMinidisk ? s_minidiskTranslate : s_altairTranslate)[record] - 1;
        bool swapped = !isMinidisk && track >= AltairDataTrack(layout) && (sector & 1) != 0;
        int hard = swapped ? sector ^ 0x10 : sector;
        return (((track * layout.SectorsPerTrack) + hard) * AltairDisk.SectorBytes, sector);
    }

    private static int AltairPayload(AltairDiskLayout layout, int track) => track < AltairDataTrack(layout) ? 3 : 7;

    private static AltairDiskLayout AltairLayout(int length) =>
        AltairDiskLayout.Find(length) ?? throw new ArgumentException(
            $"An Altair disk image is {AltairDiskLayout.EightInch.ImageBytes:N0} bytes for an 8-inch disk and "
                + $"{AltairDiskLayout.Minidisk.ImageBytes:N0} for a Minidisk, or with its trailer; this is {length:N0}.");
}
