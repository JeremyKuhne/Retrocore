// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The STX images of copy-protected Atari ST disks (<see cref="StxFormat"/>), as Jean Louis-Guérin's description has
///  them.
/// </summary>
[TestClass]
public class StxFormatTests
{
    private const int SectorSize = 512;
    private const byte Missing = 0x10;
    private const byte CrcError = 0x08;
    private const byte Deleted = 0x20;
    private const byte VariableSpeed = 0x01;
    private const byte RandomBits = 0x80;

    /// <summary>
    ///  A track with only its descriptor has 512-byte sectors in order, on the side that the number's high bit says.
    /// </summary>
    [TestMethod]
    public void PlainTracksHaveSectorsInOrder()
    {
        byte[] data = [.. Filled(1), .. Filled(2)];
        FloppyDisk disk = StxFormat.Read(Image(revision: 2, Record(number: 0x83, flags: 0x20, count: 2, data)));
        (disk.Cylinders, disk.Sides).Should().Be((4, 2));
        disk.Track(3, 0).Should().BeEmpty();
        IReadOnlyList<FloppySector> sectors = disk.Track(3, 1);
        sectors.Select(sector => (sector.Track, sector.Side, sector.Sector)).Should().Equal((3, 1, 1), (3, 1, 2));
        sectors[1].Data.ToArray().Should().OnlyContain(value => value == 2);
        disk.TrackImage(3, 1).IsEmpty.Should().BeTrue();
        disk.Snapshot().Kind.Should().Be(DmkFormat.SnapshotKind, "it has nothing that a DMK can't hold");
    }

    /// <summary>
    ///  A sector's descriptor gives its place, its ID field, its read time and its errors.
    /// </summary>
    [TestMethod]
    public void DescriptorsGiveTheSectors()
    {
        // The last is an ID field alone, with a bad CRC, a size code whose high bits don't count, and no data.
        byte[] record = Record(
            number: 0,
            flags: 0x21,
            count: 4,
            [
                .. Descriptor(start: 0, position: 5000, readTime: 16450, sector: 1, status: 0),
                .. Descriptor(start: 512, position: 25000, readTime: 0, sector: 2, status: CrcError | Deleted),
                .. Descriptor(start: 0, position: 37500, readTime: 0, sector: 66, status: Missing),
                .. Descriptor(start: 0, position: 45000, readTime: 0, sector: 247, status: Missing | CrcError, size: 6),
                .. Filled(1),
                .. Filled(2)
            ]);

        IReadOnlyList<FloppySector> sectors = StxFormat.Read(Image(revision: 2, record)).Track(0, 0);
        sectors.Select(sector => sector.Angle).Should().Equal(0.1, 0.5, 0.75, 0.9);
        sectors.Select(sector => sector.Sector).Should().Equal((byte)1, (byte)2, (byte)66, (byte)247);
        sectors.Select(sector => sector.HasData).Should().Equal(true, true, false, false);
        sectors.Select(sector => sector.CrcError).Should().Equal(false, true, false, false);
        sectors.Select(sector => sector.IdCrcError).Should().Equal(false, false, false, true);
        sectors.Select(sector => sector.ReadTime).Should().Equal(16450, null, null, null);
        sectors.Select(sector => sector.DataAddressMark).Should().Equal((byte)0xFB, (byte)0xF8, (byte)0xFB, (byte)0xFB);
        sectors[0].Data.ToArray().Should().OnlyContain(value => value == 1);
        (sectors[3].SizeCode, sectors[3].Data.Length).Should().Be(((byte)6, SectorSize));
    }

    /// <summary>
    ///  Sectors listed in another order than they pass the head are put in that order, and one at the end of the turn
    ///  that overlaps the next stays with its place.
    /// </summary>
    [TestMethod]
    public void SectorsAreInTheHeadsOrder()
    {
        byte[] record = Record(
            number: 0,
            flags: 0x21,
            count: 3,
            [
                .. Descriptor(start: 0, position: 47700, readTime: 0, sector: 11, status: 0),
                .. Descriptor(start: 0, position: 48100, readTime: 0, sector: 12, status: 0),
                .. Descriptor(start: 0, position: 400, readTime: 0, sector: 1, status: 0),
                .. Filled(1)
            ]);

        StxFormat.Read(Image(revision: 2, record)).Track(0, 0).Select(sector => sector.Sector)
            .Should().Equal((byte)1, (byte)11, (byte)12);
    }

    /// <summary>
    ///  The masks follow the descriptors, for the sectors with random bits in turn; a bit of a mask is set where the
    ///  data reads the same.
    /// </summary>
    [TestMethod]
    public void MasksAreOfTheRandomSectors()
    {
        byte[] record = Record(
            number: 0,
            flags: 0x21,
            count: 3,
            [
                .. Descriptor(start: 0, position: 1000, readTime: 0, sector: 1, status: RandomBits | CrcError),
                .. Descriptor(start: 512, position: 9000, readTime: 0, sector: 2, status: 0),
                .. Descriptor(start: 1024, position: 17000, readTime: 0, sector: 3, status: RandomBits),
                .. Filled(0xFF)[..511], 0xF0,
                .. Filled(0x3F),
                .. Filled(1),
                .. Filled(2),
                .. Filled(3)
            ],
            maskSize: 1024);

        IReadOnlyList<FloppySector> sectors = StxFormat.Read(Image(revision: 2, record)).Track(0, 0);
        sectors[0].RandomBits.Span[510].Should().Be(0);
        sectors[0].RandomBits.Span[511].Should().Be(0x0F);
        sectors[1].RandomBits.IsEmpty.Should().BeTrue();
        sectors[2].RandomBits.ToArray().Should().OnlyContain(bits => bits == 0xC0);
        sectors[2].Data.ToArray().Should().OnlyContain(value => value == 3);
    }

    /// <summary>
    ///  A track's image comes first in its data, with or without the place of its first sync, and sectors can be in it.
    /// </summary>
    /// <param name="hasSync">Whether the first sync's place is given.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void TracksHaveImages(bool hasSync)
    {
        byte[] track = new byte[6300];
        Array.Fill(track, (byte)0x4E);

        // Two sectors with the same data, each after its mark.
        foreach (int start in (int[])[100, 900])
        {
            track[start - 1] = 0xFB;
            track.AsSpan(start, SectorSize).Fill(7);
        }

        byte[] header = hasSync ? [40, 0, .. Word(track.Length)] : Word(track.Length);
        byte[] record = Record(
            number: 0,
            flags: hasSync ? 0xE1 : 0x61,
            count: 2,
            [
                .. Descriptor(start: header.Length + 100, position: 450, readTime: 0, sector: 1, status: 0),
                .. Descriptor(start: header.Length + 900, position: 6800, readTime: 0, sector: 2, status: 0),
                .. header,
                .. track
            ]);

        FloppyDisk disk = StxFormat.Read(Image(revision: 2, record));
        disk.TrackImage(0, 0).ToArray().Should().Equal(track);
        disk.Track(0, 0)[0].Data.ToArray().Should().OnlyContain(value => value == 7);

        // A write changes the sector in the image too, and formatting the track takes the image away.
        disk.Write(disk.Track(0, 0)[1], Filled(9), 0xF8);
        disk.TrackImage(0, 0).Slice(898, 3).ToArray().Should().Equal(0x4E, 0xF8, 9);
        disk.TrackImage(0, 0)[1412].Should().Be(0x4E);
        disk.TrackImage(0, 0).Slice(99, 2).ToArray().Should().Equal(0xFB, 7);
        disk.Format(0, 0, []);
        disk.TrackImage(0, 0).IsEmpty.Should().BeTrue();
    }

    /// <summary>
    ///  The times of a sector recorded at a speed that varies are after the data, high byte first.
    /// </summary>
    /// <param name="isPadded">Whether a byte that makes the data's length even is before them.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void TimesFollowTheData(bool isPadded)
    {
        byte[] times = [.. Enumerable.Range(0, 32).SelectMany(block => (byte[])[0, (byte)(110 + block)])];
        byte[] record = Record(
            number: 0,
            flags: 0x21,
            count: 1,
            [
                .. Descriptor(start: 0, position: 800, readTime: 16417, sector: 1, status: VariableSpeed),
                .. Filled(1),
                .. isPadded ? (byte[])[0] : [],
                .. Word(5),
                .. Word(times.Length + 4),
                .. times
            ]);

        FloppySector sector = StxFormat.Read(Image(revision: 2, record)).Track(0, 0)[0];
        sector.BlockTimes.ToArray().Should().Equal(Enumerable.Range(110, 32).Select(time => (ushort)time));
    }

    /// <summary>
    ///  An image of revision 0 doesn't give a sector's times, which are Speedlock's: usual, slow, fast and usual again.
    /// </summary>
    [TestMethod]
    public void TimesLeftOutAreSpeedlocks()
    {
        byte[] record = Record(
            number: 0,
            flags: 0x21,
            count: 1,
            [.. Descriptor(start: 0, position: 800, readTime: 0, sector: 1, status: VariableSpeed), .. Filled(1)]);

        ushort[] times = StxFormat.Read(Image(revision: 0, record)).Track(0, 0)[0].BlockTimes.ToArray();
        times.Length.Should().Be(32);
        times.Chunk(8).Select(quarter => quarter.Distinct().Single()).Should().Equal(
            (ushort)127,
            (ushort)133,
            (ushort)121,
            (ushort)127);
    }

    /// <summary>
    ///  An image that is no STX, or is damaged, is refused.
    /// </summary>
    [TestMethod]
    public void DamagedImagesAreRefused()
    {
        byte[] record = Record(
            number: 0,
            flags: 0x21,
            count: 1,
            [.. Descriptor(start: 0, position: 800, readTime: 0, sector: 1, status: 0), .. Filled(1)]);

        byte[] image = Image(revision: 2, record);
        StxFormat.Read(image).Cylinders.Should().Be(1);

        // The signature, the version, a track too many, the record's length, the masks' and the data's place.
        foreach ((int at, byte value) in ((int, byte)[])[(0, 0), (4, 2), (10, 2), (16, 1), (17, 0xFF), (22, 1), (32, 1)])
        {
            byte[] damaged = [.. image];
            damaged[at] = value;
            Refuses(damaged, $"byte {at}");
        }

        Refuses(image[..^1], "it is cut short");
        Refuses(Image(revision: 2, record, record), "a track is twice in it");
        Refuses(Image(revision: 2, Record(number: 0, flags: 0, count: 2, Filled(1))), "a sector's data isn't there");
    }

    /// <summary>
    ///  A disk with everything an STX holds writes and reads back the same, as an image and as a snapshot.
    /// </summary>
    [TestMethod]
    public void EverythingRoundTrips()
    {
        FloppyDisk disk = Protected();
        disk.IsWriteProtected = true;
        MediumSnapshot snapshot = disk.Snapshot();
        snapshot.Kind.Should().Be(StxFormat.SnapshotKind);
        FloppyDisk copy = FloppyDisk.FromSnapshot(snapshot) ?? throw new AssertFailedException("It isn't a floppy's.");
        copy.IsWriteProtected.Should().BeTrue();
        IsSame(copy, disk);

        EncodedImage encoded = Codec("stx").Encode(snapshot);
        encoded.Losses.Should().BeEmpty();
        (FloppyDisk read, string format) = Trs80DiskImage.ReadAtariSt(encoded.Bytes, ".dat");
        format.Should().Be("STX");
        IsSame(read, disk);

        // One with none of it is a disk like any other: its tracks need no descriptors.
        FloppyDisk plain = StBoard.Disk(StBoard.FormattedImage());
        byte[] image = StxFormat.Encode(plain).Bytes;
        BinaryPrimitives.ReadUInt16LittleEndian(image.AsSpan(16 + 10)).Should().Be(0);
        Codec("st").Encode(StxFormat.Read(image).Snapshot()).Bytes.Should().Equal(StBoard.FormattedImage());
    }

    /// <summary>
    ///  Two snapshots of a protected disk differ by track.
    /// </summary>
    [TestMethod]
    public void SnapshotsDifferByTrack()
    {
        FloppyDisk disk = Protected();
        byte[] older = disk.Snapshot().Image.ToArray();
        disk.Write(disk.Track(2, 1)[0], Filled(6), 0xFB);
        HistoryComparison comparison = HistoryDifferences.Compare(StxFormat.SnapshotKind, older, disk.Snapshot().Image.Span);
        comparison.Unit.Should().Be("track");
        comparison.Changed.Should().Equal("2 side 1");
    }

    /// <summary>
    ///  The other formats take a protected disk's sectors and list what they leave out; an STX lists what it can't hold.
    /// </summary>
    [TestMethod]
    public void OtherFormatsSayWhatTheyLeaveOut()
    {
        EncodedImage encoded = Codec("dmk").Encode(Protected().Snapshot());
        FloppyDisk disk = DmkFormat.Read(encoded.Bytes);
        disk.Track(0, 0).Select(sector => sector.Sector).Should().Equal((byte)1, (byte)2, (byte)3);
        string losses = string.Join('\n', encoded.Losses);
        losses.Should().Contain("Where each sector is").And.Contain("Bits that read at random")
            .And.Contain("The time that sectors take").And.Contain("Sector IDs with no data");

        FloppyDisk other = new();
        other.Add(0, 0, new(0, 0, 1, new byte[256], doubleDensity: false));
        other.Add(1, 0, new(1, 0, 1, new byte[2048], doubleDensity: true, 0xFA));
        StxFormat.Encode(other).Losses.Should().HaveCount(3);

        // A high-density track, and an ID field that doesn't read, whose data goes with it.
        other = new();
        for (byte sector = 1; sector <= 18; sector++)
        {
            other.Add(0, 0, new(0, 0, sector, Filled(sector), doubleDensity: true));
        }

        other.Add(1, 0, new(1, 0, 1, Filled(1), doubleDensity: true) { IdCrcError = true });
        encoded = StxFormat.Encode(other);
        encoded.Losses.Should().HaveCount(2);
        FloppySector alone = StxFormat.Read(encoded.Bytes).Track(1, 0)[0];
        (alone.HasData, alone.IdCrcError, alone.CrcError).Should().Be((false, true, false));
    }

    /// <summary>
    ///  A protected disk's image is known by its contents, its files are listed, and it converts to the other formats.
    /// </summary>
    [TestMethod]
    public void ImagesAreRecognizedAndConverted()
    {
        FloppyDisk disk = StBoard.Disk(StBoard.FormattedImage());
        disk.SetTrackImage(79, 0, new byte[6250]);
        byte[] image = StxFormat.Encode(disk).Bytes;
        MediaReading reading = MediaRecognizer.Read(image, extension: null).Should().ContainSingle().Subject;
        reading.Format.Should().Be("STX");
        reading.Volumes.Should().ContainSingle();

        IReadOnlyList<ConvertedImage> images = ImageConverter.All(image, ".stx", reading);
        images.Select(converted => converted.Format).Should().Contain(["ST", "MSA", "DMK"]);
        images.Should().OnlyContain(converted => !converted.Image.IsLossless);
        images.Single(converted => converted.Format == "ST").Image.Bytes.Should().Equal(StBoard.FormattedImage());
    }

    /// <summary>
    ///  Files are read from the sectors with data: an ID field alone doesn't hide a sector of its number, or count as
    ///  one.
    /// </summary>
    [TestMethod]
    public void FilesPassOverIdFieldsAlone()
    {
        FloppyDisk formatted = StBoard.Disk(StBoard.FormattedImage());
        FloppyDisk disk = new();
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in formatted.Tracks())
        {
            for (int index = 0; index < sectors.Count; index++)
            {
                FloppySector sector = sectors[index];
                bool isLost = (cylinder, side, index) == (79, 0, 8);
                byte number = sector.Sector;
                if ((cylinder, side, index) == (0, 0, 0) || isLost)
                {
                    disk.Add(cylinder, side, new((byte)cylinder, (byte)side, number, new byte[SectorSize], doubleDensity: true)
                    {
                        Angle = isLost ? 0.95 : 0.01,
                        HasData = false
                    });
                }

                if (isLost) { continue; }
                disk.Add(cylinder, side, new((byte)cylinder, (byte)side, number, sector.Data, doubleDensity: true)
                {
                    Angle = 0.02 + (index * 0.1)
                });
            }
        }

        MediaReading reading = MediaRecognizer.Read(StxFormat.Encode(disk).Bytes, ".stx").Should().ContainSingle().Subject;
        IMediaVolume volume = reading.Volumes.Should().ContainSingle().Subject;
        string.Join('\n', volume.Problems).Should().Contain("lacks");
    }

    /// <summary>
    ///  Real images of protected disks, in the disks' folder's own <c>stx</c>, write and read back the same.
    /// </summary>
    [TestMethod]
    public void RealImagesRoundTrip()
    {
        string folder = Path.Join(StRoms.Disks, "stx");
        string[] images = Directory.Exists(folder) ? Directory.GetFiles(folder, "*.stx") : [];
        if (images.Length == 0) { Assert.Inconclusive($"There are no .stx images in {folder}."); }
        foreach (string image in images)
        {
            FloppyDisk disk = StxFormat.Read(File.ReadAllBytes(image));
            EncodedImage encoded = StxFormat.Encode(disk);
            encoded.Losses.Should().BeEmpty(image);
            IsSame(StxFormat.Read(encoded.Bytes), disk);
        }
    }

    // A disk with a track that has each of an STX's features, and a plain one.
    private static FloppyDisk Protected()
    {
        FloppyDisk disk = new();
        byte[] mask = new byte[SectorSize];
        mask[100] = 0x5A;
        ushort[] times = [.. Enumerable.Range(0, 32).Select(block => (ushort)(119 + (block / 2)))];
        disk.Add(0, 0, new(0, 0, 1, Filled(1), doubleDensity: true)
        {
            Angle = 0.02,
            RandomBits = mask,
            CrcError = true
        });

        disk.Add(0, 0, new(0, 0, 2, Filled(2), doubleDensity: true, 0xF8) { Angle = 0.3, ReadTime = 17000 });
        disk.Add(0, 0, new(0, 0, 9, new byte[1024], doubleDensity: true)
        {
            Angle = 0.5,
            HasData = false,
            SizeCode = 7
        });

        disk.Add(0, 0, new(0, 0, 3, Filled(3), doubleDensity: true)
        {
            Angle = 0.6,
            BlockTimes = times
        });

        disk.Add(0, 0, new(0, 0, 4, Filled(4), doubleDensity: true)
        {
            Angle = 0.62,
            HasData = false,
            IdCrcError = true
        });

        disk.SetTrackImage(0, 0, [.. Enumerable.Range(0, 6271).Select(value => (byte)(value * 7))]);
        disk.Add(2, 1, new(2, 1, 1, Filled(5), doubleDensity: true));
        return disk;
    }

    private static void IsSame(FloppyDisk actual, FloppyDisk expected)
    {
        (actual.Cylinders, actual.Sides).Should().Be((expected.Cylinders, expected.Sides));
        for (int cylinder = 0; cylinder < expected.Cylinders; cylinder++)
        {
            for (int side = 0; side < expected.Sides; side++)
            {
                string place = $"track {cylinder}, side {side}";
                bool isSame = actual.TrackImage(cylinder, side).SequenceEqual(expected.TrackImage(cylinder, side));
                isSame.Should().BeTrue(place);
                IReadOnlyList<FloppySector> sectors = actual.Track(cylinder, side);
                sectors.Select(Facts).Should().Equal(expected.Track(cylinder, side).Select(Facts), place);
            }
        }
    }

    // A sector's fields; the data of one that has none doesn't count.
    private static string Facts(FloppySector sector) => string.Join(
        ' ',
        sector.Track,
        sector.Side,
        sector.Sector,
        sector.SizeCode,
        sector.HasData,
        sector.CrcError,
        sector.IdCrcError,
        sector.HasData ? sector.DataAddressMark : null,
        sector.Angle,
        sector.ReadTime,
        Convert.ToHexString(sector.RandomBits.Span),
        string.Join(',', sector.BlockTimes.ToArray()),
        sector.HasData ? Convert.ToHexString(sector.Data) : null);

    private static FloppyImageCodec Codec(string extension) =>
        FloppyImageCodec.For(extension, ["st", "stx", "dmk"]) ?? throw new AssertFailedException("There is no codec.");

    private static void Refuses(byte[] image, string reason)
    {
        Action read = () => StxFormat.Read(image);
        read.Should().Throw<InvalidDataException>(reason);
    }

    private static byte[] Filled(byte value)
    {
        byte[] data = new byte[SectorSize];
        Array.Fill(data, value);
        return data;
    }

    // An image: its header and its tracks' records.
    private static byte[] Image(byte revision, params byte[][] records) =>
    [
        .. "RSY\0"u8, 3, 0, 1, 0, 0, 0, (byte)records.Length, revision, 0, 0, 0, 0,
        .. records.SelectMany(record => record)
    ];

    // A track's record: its descriptor, and the rest of it as given.
    private static byte[] Record(byte number, int flags, int count, byte[] rest, int maskSize = 0) =>
    [
        .. Word(16 + rest.Length), 0, 0,
        .. Word(maskSize), 0, 0,
        .. Word(count),
        .. Word(flags),
        .. Word(6250),
        number, 0,
        .. rest
    ];

    // A sector's descriptor; its ID field's CRC isn't looked at.
    private static byte[] Descriptor(int start, int position, int readTime, byte sector, int status, byte size = 2) =>
    [
        .. Word(start), 0, 0,
        .. Word(position),
        .. Word(readTime),
        0, 0, sector, size,
        0, 0,
        (byte)status, 0
    ];

    private static byte[] Word(int value) => [(byte)value, (byte)(value >> 8)];
}
