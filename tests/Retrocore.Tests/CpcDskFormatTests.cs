// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of <see cref="CpcDskFormat"/>, on images laid out as the format's definition says.
/// </summary>
[TestClass]
public class CpcDskFormatTests
{
    /// <summary>
    ///  An extended image has each sector's ID, mark and errors, its several readings, and tracks that aren't formatted.
    /// </summary>
    [TestMethod]
    public void ReadsAnExtendedImage()
    {
        byte[] first = Pattern(512, 1);
        byte[] second = [.. first];
        second[100] ^= 0x81;
        byte[] third = [.. first];
        third[101] ^= 0x02;
        byte[] protectedTrack = Track(
            1,
            0,
            ([1, 0, 1, 2, 0x00, 0x40], first),
            ([1, 0, 2, 2, 0x20, 0x20], first),
            ([1, 0, 3, 2, 0x20, 0x00], first),
            ([1, 0, 4, 2, 0x01, 0x01], []),
            ([1, 0, 5, 2, 0x20, 0x20], [.. first, .. second, .. third]),
            ([1, 0, 6, 2, 0x00, 0x00], first[..256]),
            ([1, 0, 7, 8, 0x00, 0x00], first[..128]));

        byte[] longTrack = Track(2, 0, ([2, 0, 1, 6, 0x20, 0x20], Pattern(0x1900, 3)));
        byte[] fm = Track(3, 0, ([3, 0, 1, 1, 0, 0], Pattern(256, 4)));
        fm[0x13] = 1;
        FloppyDisk disk = CpcDskFormat.Read(Extended(1, [], protectedTrack, longTrack, fm));

        disk.Track(0, 0).Should().BeEmpty();
        IReadOnlyList<FloppySector> sectors = disk.Track(1, 0);
        sectors.Select(sector => sector.Sector).Should().Equal(1, 2, 3, 4, 5, 6, 7);
        sectors.Select(sector => sector.CrcError).Should().Equal(false, true, false, false, true, false, false);
        sectors.Select(sector => sector.IdCrcError).Should().Equal(false, false, true, false, false, false, false);
        sectors.Select(sector => sector.HasData).Should().Equal(true, true, true, false, true, true, true);
        sectors.Select(sector => sector.DoubleDensity).Should().AllBeEquivalentTo(expectation: true);
        sectors[0].DataAddressMark.Should().Be(0xF8);
        sectors[0].Data.ToArray().Should().Equal(first);
        byte[] random = new byte[512];
        random[100] = 0x81;
        random[101] = 0x02;
        sectors[4].RandomBits.ToArray().Should().Equal(random);
        sectors[5].Data.ToArray().Should().Equal([.. first[..256], .. Enumerable.Repeat((byte)0x4E, 256)]);
        sectors[6].Data.Length.Should().Be(128, "a size of 8 is 0's");

        FloppySector longSector = disk.Track(2, 0).Should().ContainSingle().Subject;
        longSector.SizeCode.Should().Be(6);
        longSector.LongData.ToArray().Should().Equal([.. Pattern(0x1900, 3), .. Enumerable.Repeat((byte)0x4E, 0x700)]);
        longSector.LongCrcError.Should().BeTrue();
        longSector.Data.ToArray().Should().Equal(Pattern(0x1900, 3)[..512]);
        disk.Track(3, 0)[0].DoubleDensity.Should().BeFalse();
    }

    /// <summary>
    ///  A standard image has one length for its tracks, whose two sides alternate, and one for a track's sectors.
    /// </summary>
    [TestMethod]
    public void ReadsAStandardImage()
    {
        // The second sector is one of 256 bytes, in the place of one of 512.
        List<byte> image = [.. new byte[0x100]];
        for (int index = 0; index < 4; index++)
        {
            byte number = (byte)(index / 2);
            byte side = (byte)(index % 2);
            image.AddRange(Track(
                number,
                side,
                ([number, side, 0xC1, 2, 0, 0], Pattern(512, index)),
                ([number, side, 0xC2, 1, 0, 0], Pattern(512, index + 10))));
        }

        byte[] bytes = [.. image];
        Encoding.ASCII.GetBytes("MV - CPCEMU Disk-File\r\nDisk-Info\r\n").CopyTo(bytes, 0);
        (bytes[0x30], bytes[0x31]) = (2, 2);
        (bytes[0x32], bytes[0x33]) = (0x00, 0x05);
        for (int track = 0; track < 4; track++)
        {
            // A standard image has nothing of the sectors' lengths.
            for (int sector = 0; sector < 2; sector++) { bytes[0x100 + (track * 0x500) + 0x18 + (sector * 8) + 7] = 0; }
        }

        FloppyDisk disk = CpcDskFormat.Read(bytes);
        (disk.Cylinders, disk.Sides).Should().Be((2, 2));
        disk.Track(1, 0)[1].Data.ToArray().Should().Equal(Pattern(256, 12));
        disk.Track(1, 0)[1].RandomBits.IsEmpty.Should().BeTrue();
        disk.Track(0, 1)[0].Data.ToArray().Should().Equal(Pattern(512, 1));
    }

    /// <summary>
    ///  What Retrocore writes reads back the same: errors, marks, random bits, long sectors and the order of sectors.
    /// </summary>
    [TestMethod]
    public void WritesWhatItReads()
    {
        FloppyDisk disk = Protected();
        EncodedImage encoded = CpcDskFormat.Encode(disk);
        encoded.Losses.Should().BeEmpty();
        CpcDskFormat.IsImage(encoded.Bytes).Should().BeTrue();
        (encoded.Bytes.Length % 0x100).Should().Be(0);
        ShouldBeSame(CpcDskFormat.Read(encoded.Bytes), disk);
    }

    /// <summary>
    ///  A disk keeps all of it in a snapshot, with sectors that an STX can hold next to ones that it can't.
    /// </summary>
    [TestMethod]
    public void SnapshotsKeepTheDisk()
    {
        FloppyDisk disk = Protected();
        FloppyDisk kept = FloppyDisk.FromSnapshot(disk.Snapshot()) ?? throw new InvalidOperationException("It isn't a floppy disk's.");
        ShouldBeSame(kept, disk);
        FloppyImageCodec codec = FloppyImageCodec.For("dsk", ["dsk", "imd"], CpcDskFormat.Name)
            ?? throw new InvalidOperationException("The drive saves no .dsk.");

        ShouldBeSame(CpcDskFormat.Read(codec.Encode(disk.Snapshot()).Bytes), disk);
    }

    /// <summary>
    ///  What the format has no place for is listed.
    /// </summary>
    [TestMethod]
    public void ListsWhatItLoses()
    {
        FloppyDisk disk = new();
        disk.Add(0, 0, new(0, 0, 1, new byte[256], doubleDensity: true) { Angle = 0.5 });
        disk.Add(0, 0, new(0, 0, 2, new byte[256], doubleDensity: false, dataAddressMark: 0xFA));
        for (byte sector = 0; sector < 30; sector++)
        {
            disk.Add(1, 0, new(1, 0, sector, new byte[128], doubleDensity: true));
        }

        EncodedImage encoded = CpcDskFormat.Encode(disk);
        encoded.Losses.Should().HaveCount(4);
        CpcDskFormat.Read(encoded.Bytes).Track(1, 0).Should().HaveCount(29);
        CpcDskFormat.Read(CpcDskFormat.Encode(new()).Bytes).Cylinders.Should().Be(0);
    }

    /// <summary>
    ///  A track of overlapping sectors of every size, as some protected disks have, keeps them all, though the ends of the
    ///  longest go when they are together more than the format has room for.
    /// </summary>
    [TestMethod]
    public void KeepsOverlappingSectors()
    {
        FloppyDisk disk = new();
        for (byte size = 0; size < 16; size++)
        {
            byte[] whole = Pattern(128 << (size & 7), size);
            disk.Add(20, 0, new(size, size, size, whole[..(128 << (size & 3))], doubleDensity: true)
            {
                SizeCode = size,
                LongData = (size & 7) >= 4 ? whole : default
            });
        }

        EncodedImage encoded = CpcDskFormat.Encode(disk);
        encoded.Losses.Should().Equal("The ends of the longest sectors, on track 20.");
        IReadOnlyList<FloppySector> sectors = CpcDskFormat.Read(encoded.Bytes).Track(20, 0);
        sectors.Select(sector => sector.SizeCode).Should().Equal(Enumerable.Range(0, 16).Select(size => (byte)size));
        sectors[13].LongData.ToArray().Should().Equal(disk.Track(20, 0)[13].LongData.ToArray());
        sectors[15].LongData.Length.Should().Be(16384);
        sectors[15].LongData.Span[..0x1800].SequenceEqual(disk.Track(20, 0)[15].LongData.Span[..0x1800]).Should().BeTrue();
        CpcDskFormat.Encode(CpcDskFormat.Read(encoded.Bytes)).Bytes.Should().Equal(encoded.Bytes);
    }

    /// <summary>
    ///  A track of more sectors than there is room for one after another, and one of single density with a sector that has
    ///  no data, read and stay in snapshots; a bad ID of a long sector stays its ID's.
    /// </summary>
    [TestMethod]
    public void KeepsRareTracks()
    {
        (byte[] Entry, byte[] Data)[] ids =
        [
            .. Enumerable.Range(0, 16).Select(sector => ((byte[])[0, 0, (byte)sector, 3, 1, 1], Array.Empty<byte>()))
        ];

        byte[] fm = Track(1, 0, ([1, 0, 1, 1, 0, 0], Pattern(256, 1)), ([1, 0, 2, 1, 1, 1], []));
        fm[0x13] = 1;
        (byte[] Entry, byte[] Data)[] halves =
        [
            .. Enumerable.Range(1, 16).Select(sector => ((byte[])[3, 0, (byte)sector, 2, 0, 0], Pattern(512, sector)))
        ];

        byte[] fullFm = Track(3, 0, halves);
        fullFm[0x13] = 1;
        byte[] badId = Track(2, 0, ([2, 0, 1, 6, 0x20, 0], Pattern(0x1800, 2)));
        FloppyDisk disk = CpcDskFormat.Read(Extended(1, Track(0, 0, ids), fm, badId, fullFm));
        disk.Track(3, 0).Should().HaveCount(16);
        disk.Track(0, 0).Should().HaveCount(16);
        disk.Track(2, 0)[0].IdCrcError.Should().BeTrue();
        disk.Track(2, 0)[0].LongCrcError.Should().BeFalse();
        FloppyDisk kept = FloppyDisk.FromSnapshot(disk.Snapshot()) ?? throw new InvalidOperationException("It isn't a floppy disk's.");
        ShouldBeSame(kept, disk);
        EncodedImage encoded = CpcDskFormat.Encode(kept);
        encoded.Losses.Should().BeEmpty();
        ShouldBeSame(CpcDskFormat.Read(encoded.Bytes), disk);
    }

    /// <summary>
    ///  Damaged images are refused.
    /// </summary>
    [TestMethod]
    public void RefusesDamagedImages()
    {
        byte[] image = Extended(1, Track(0, 0, ([0, 0, 1, 2, 0, 0], Pattern(512, 0))));
        CpcDskFormat.Read(image).Track(0, 0).Should().ContainSingle();
        Refuses(image[..^1]);
        Refuses(image[..0x80]);
        Refuses(With(0x31, 3));
        Refuses(With(0x30, 0));
        Refuses(With(0x30, 205));
        Refuses(With(0x100, 0));
        Refuses(With(0x115, 30));
        Refuses(With(0x118 + 7, 3));

        byte[] With(int offset, byte value)
        {
            byte[] changed = [.. image];
            changed[offset] = value;
            return changed;
        }

        static void Refuses(byte[] bytes) =>
            FluentActions.Invoking(() => CpcDskFormat.Read(bytes)).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  The media commands know the format whatever the file is named, and convert to it and from it.
    /// </summary>
    [TestMethod]
    public void Converts()
    {
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < 40; cylinder++)
        {
            for (byte sector = 1; sector <= 9; sector++)
            {
                disk.Add(cylinder, 0, new((byte)cylinder, 0, sector, Pattern(512, cylinder + sector), doubleDensity: true));
            }
        }

        byte[] image = CpcDskFormat.Encode(disk).Bytes;
        MediaReading reading = MediaRecognizer.Read(image, extension: null)[0];
        reading.Format.Should().Be(CpcDskFormat.Name);
        byte[] imd = ImageConverter.Convert(image, ".dsk", reading, "imd").Image.Bytes;
        ConvertedImage back = ImageConverter.Convert(imd, ".imd", MediaRecognizer.Read(imd, ".imd")[0], "edsk");
        back.Extension.Should().Be("dsk");
        back.Image.Bytes.Should().Equal(image);

        // The extension alone means a JVC for other disks, and nothing for one that is an EDSK already.
        ImageConverter.Convert(imd, ".imd", MediaRecognizer.Read(imd, ".imd")[0], "dsk").Format.Should().Be("JVC");
        FluentActions.Invoking(() => ImageConverter.Convert(image, ".dsk", reading, "dsk")).Should().Throw<InvalidDataException>();
        Trs80DiskImage.ReadSpectrum(image, ".dsk").Format.Should().Be(CpcDskFormat.Name);
    }

    private static FloppyDisk Protected()
    {
        FloppyDisk disk = new();
        byte[] random = new byte[512];
        random[7] = 0xFF;
        disk.Add(0, 0, new(0, 0, 1, Pattern(512, 1), doubleDensity: true, dataAddressMark: 0xF8));
        disk.Add(0, 0, new(9, 1, 2, Pattern(2048, 2), doubleDensity: true) { CrcError = true });
        disk.Add(0, 0, new(0, 0, 3, Pattern(512, 3), doubleDensity: true) { RandomBits = random, CrcError = true });
        disk.Add(0, 0, new(0, 0, 4, new byte[512], doubleDensity: true) { HasData = false });
        disk.Add(0, 0, new(0, 0, 5, Pattern(512, 5), doubleDensity: true) { IdCrcError = true });
        disk.Add(2, 0, new(2, 0, 1, Pattern(8192, 6)[..512], doubleDensity: true)
        {
            SizeCode = 6,
            CrcError = true,
            LongData = Pattern(8192, 6),
            LongCrcError = true
        });

        return disk;
    }

    private static void ShouldBeSame(FloppyDisk disk, FloppyDisk expected)
    {
        disk.Tracks().Select(track => (track.Cylinder, track.Side))
            .Should().Equal(expected.Tracks().Select(track => (track.Cylinder, track.Side)));

        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in expected.Tracks())
        {
            IReadOnlyList<FloppySector> actual = disk.Track(cylinder, side);
            actual.Select(Fields).Should().Equal(sectors.Select(Fields));
            for (int index = 0; index < sectors.Count; index++)
            {
                if (sectors[index].HasData)
                {
                    actual[index].Data.ToArray().Should().Equal(sectors[index].Data.ToArray());
                }

                actual[index].RandomBits.ToArray().Should().Equal(sectors[index].RandomBits.ToArray());
                actual[index].LongData.ToArray().Should().Equal(sectors[index].LongData.ToArray());
            }
        }

        static (byte, byte, byte, byte, byte, bool, bool, bool) Fields(FloppySector sector) => (
            sector.Track,
            sector.Side,
            sector.Sector,
            sector.SizeCode,
            sector.DataAddressMark,
            sector.CrcError,
            sector.IdCrcError,
            sector.HasData);
    }

    private static byte[] Pattern(int length, int seed) =>
        [.. Enumerable.Range(0, length).Select(index => (byte)((index * 7) + (index >> 8) + seed))];

    private static byte[] Extended(int sides, params byte[][] tracks)
    {
        byte[] header = new byte[0x100];
        Encoding.ASCII.GetBytes("EXTENDED CPC DSK File\r\nDisk-Info\r\nMade by a test").CopyTo(header, 0);
        header[0x30] = (byte)(tracks.Length / sides);
        header[0x31] = (byte)sides;
        for (int index = 0; index < tracks.Length; index++)
        {
            header[0x34 + index] = (byte)(tracks[index].Length / 0x100);
        }

        return [.. header, .. tracks.SelectMany(track => track)];
    }

    private static byte[] Track(byte number, byte side, params (byte[] Entry, byte[] Data)[] sectors)
    {
        byte[] block = new byte[0x100];
        Encoding.ASCII.GetBytes("Track-Info\r\n").CopyTo(block, 0);
        block[0x10] = number;
        block[0x11] = side;
        block[0x14] = sectors[0].Entry[3];
        block[0x15] = (byte)sectors.Length;
        List<byte> data = [];
        for (int index = 0; index < sectors.Length; index++)
        {
            (byte[] entry, byte[] bytes) = sectors[index];
            entry.CopyTo(block, 0x18 + (index * 8));
            block[0x18 + (index * 8) + 6] = (byte)bytes.Length;
            block[0x18 + (index * 8) + 7] = (byte)(bytes.Length >> 8);
            data.AddRange(bytes);
        }

        while (data.Count % 0x100 != 0) { data.Add(0); }
        return [.. block, .. data];
    }
}
