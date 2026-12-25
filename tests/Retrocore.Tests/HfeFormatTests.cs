// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;
using static Retrocore.Tests.FluxFixtures;

// A sector to record: its ID, mark and data, and whether to spoil its CRCs.
using Sector = (byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError);

namespace Retrocore.Tests;

/// <summary>
///  HFE images, of the versions that "HFE HxC Floppy Emulator file format", revision 3.1, defines.
/// </summary>
[TestClass]
public class HfeFormatTests
{
    private const int Block = 512;

    // Where the header has the bit rate, the revolutions a minute and the write protection.
    private const int RateAt = 0x0C;
    private const int RpmAt = 0x0E;
    private const int ProtectAt = 0x14;

    /// <summary>
    ///  A disk with FM and MFM tracks, deleted data, a bad checksum and sectors of every usual size comes back whole.
    /// </summary>
    [TestMethod]
    public void KeepsEverySector()
    {
        FloppyDisk disk = new() { IsWriteProtected = true };
        disk.Format(0, 0, Enumerable.Range(1, 16).Select(number => Made(0, 0, number, 128, doubleDensity: false)));
        disk.Format(0, 1, Enumerable.Range(1, 18).Select(number => Made(0, 1, number, 256, doubleDensity: true)));
        disk.Format(1, 0, Enumerable.Range(1, 9).Select(number => Made(1, 0, number, 512, doubleDensity: true, mark: 0xF8)));
        disk.Format(1, 1, [.. Enumerable.Range(1, 5).Select(number => Made(1, 1, number, 1024, doubleDensity: true, crcError: number == 3))]);
        disk.Format(39, 0, [Made(39, 0, 1, 256, doubleDensity: false), Made(39, 0, 2, 256, doubleDensity: true), Made(39, 0, 3, 256, doubleDensity: false)]);

        EncodedImage encoded = HfeFormat.Encode(disk);
        FloppyDisk read = HfeFormat.Read(encoded.Bytes);

        encoded.Losses.Should().BeEmpty();
        Same(read, disk);
        read.IsWriteProtected.Should().BeTrue();

        // The header's encoding is track 1's, MFM, and track 0's first side has its own.
        encoded.Bytes[..12].Should().Equal([.. "HXCPICFE"u8, 0, 40, 2, 0]);
        encoded.Bytes[0x14..0x1A].Should().Equal(0, 0xFF, 0, 2, 0xFF, 0xFF);
    }

    /// <summary>
    ///  A new image has the rate of the drive that a disk's tracks fit in.
    /// </summary>
    /// <param name="sectors">The sectors on a track.</param>
    /// <param name="size">The bytes in each.</param>
    /// <param name="doubleDensity">Whether they are MFM.</param>
    /// <param name="rate">The thousands of bits a second.</param>
    /// <param name="rpm">The revolutions a minute.</param>
    /// <param name="length">The bytes of a side's cells.</param>
    [TestMethod]
    [DataRow(10, 256, false, 250, 300, 12_500)]
    [DataRow(18, 256, true, 250, 300, 12_500)]
    [DataRow(11, 512, true, 250, 300, 12_500)]
    [DataRow(26, 128, false, 500, 360, 20_833)]
    [DataRow(26, 256, true, 500, 360, 20_833)]
    [DataRow(18, 512, true, 500, 300, 25_000)]
    public void PicksARate(int sectors, int size, bool doubleDensity, int rate, int rpm, int length)
    {
        FloppyDisk disk = new();
        disk.Format(0, 0, Enumerable.Range(1, sectors).Select(number => Made(0, 0, number, size, doubleDensity)));

        EncodedImage encoded = HfeFormat.Encode(disk);

        encoded.Losses.Should().BeEmpty();
        Read16(encoded.Bytes, RateAt).Should().Be(rate);
        Read16(encoded.Bytes, RpmAt).Should().Be(rpm);
        Read16(encoded.Bytes, Block + 2).Should().Be(length * 2);
        Same(HfeFormat.Read(encoded.Bytes), disk);
    }

    /// <summary>
    ///  A track that holds more than a floppy disk's is written longer or without gaps, and said to be.
    /// </summary>
    /// <param name="sectors">The sectors on it.</param>
    /// <param name="size">The bytes in each.</param>
    /// <param name="doubleDensity">Whether they are MFM.</param>
    [TestMethod]
    [DataRow(15, 1024, true)]
    [DataRow(30, 512, true)]
    [DataRow(58, 128, false)]
    public void SaysWhenATrackIsTooFull(int sectors, int size, bool doubleDensity)
    {
        FloppyDisk disk = new();
        disk.Format(0, 0, Enumerable.Range(1, sectors).Select(number => Made(0, 0, number, size, doubleDensity)));

        EncodedImage encoded = HfeFormat.Encode(disk);

        encoded.Losses.Should().ContainSingle().Which.Should().Contain("Gaps that a controller");
        Same(HfeFormat.Read(encoded.Bytes), disk);
    }

    /// <summary>
    ///  Codes among the cells of versions 2 and 3 are left out of them, and stay where they are when a sector changes.
    /// </summary>
    /// <param name="version">The version.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void ChangesASectorInPlace(int version)
    {
        byte[] image = Image(version, MfmTrack(Sectors(0, 0, 16)), FmTrack(Sectors(0, 1, 10)));
        FloppyDisk disk = HfeFormat.Read(image);
        disk.Track(0, 0).Should().HaveCount(16);
        disk.Track(0, 1).Should().HaveCount(10);
        disk.Track(0, 0)[3].Data.ToArray().Should().Equal(Filled(0, 0, 3).Data);

        // The same disk is the same image.
        HfeFormat.Encode(disk, image).Bytes.Should().Equal(image);

        byte[] data = [.. Enumerable.Range(0, 256).Select(value => (byte)value)];
        disk.Write(disk.Track(0, 0)[3], data, 0xF8);
        disk.Write(disk.Track(0, 1)[9], data, 0xFB, crcError: true);
        byte[] changed = HfeFormat.Encode(disk, image).Bytes;

        Same(HfeFormat.Read(changed), disk);
        changed.Should().HaveSameCount(image);

        // No more than the two sectors' cells: 16 to a byte of MFM, and 32 to one of FM.
        int differences = image.Zip(changed).Count(pair => pair.First != pair.Second);
        differences.Should().BeInRange(500, (259 * 2) + (259 * 4) + 2);
        if (version != 1) { Codes(changed, version).Should().Equal(Codes(image, version)); }
    }

    /// <summary>
    ///  A field that goes across the end of a track's cells is read and written.
    /// </summary>
    [TestMethod]
    public void ReadsAcrossTheIndex()
    {
        List<byte> cells = MfmTrack(Sectors(0, 0, 16));
        cells.AddRange(Enumerable.Repeat((byte)0, (8 - (cells.Count % 8)) % 8));

        // The first sector's data is some 100 bytes in, so its middle comes to the end.
        int turn = 230 * 16;
        byte[] image = Image(1, [.. cells[turn..], .. cells[..turn]]);
        FloppyDisk disk = HfeFormat.Read(image);
        disk.Track(0, 0).Select(sector => sector.Sector).Should().BeEquivalentTo(Enumerable.Range(0, 16));
        FloppySector across = disk.Track(0, 0).Single(sector => sector.Sector == 0);
        across.Data.ToArray().Should().Equal(Filled(0, 0, 0).Data);

        disk.Write(across, new byte[256], 0xFB);
        byte[] changed = HfeFormat.Encode(disk, image).Bytes;

        Same(HfeFormat.Read(changed), disk);
        image.Zip(changed).Count(pair => pair.First != pair.Second).Should().BeInRange(400, (259 * 2) + 1);
    }

    /// <summary>
    ///  Random cells give a sector with a bad checksum, and a note.
    /// </summary>
    [TestMethod]
    public void NotesWeakBits()
    {
        byte[] image = Image(3, MfmTrack(Sectors(0, 0, 16)));

        // Version 3's random code in place of a byte of the second sector's data, whose bits the file has in reverse.
        image[(Block * 2) + At(1000)] = 0x2F;
        (FloppyDisk disk, _, IReadOnlyList<string> notes) = FluxImage.Decode(image, "HFE");

        notes.Should().ContainSingle().Which.Should().Contain("weak bits");
        disk.Track(0, 0).Count(sector => sector.CrcError).Should().Be(1);
        disk.Track(0, 0).Should().HaveCount(16);

        // Another sector changes in place, but the one with them can't, and a new image has no weak bits.
        disk.Write(disk.Track(0, 0).First(sector => !sector.CrcError), new byte[256], 0xFB);
        EncodedImage kept = HfeFormat.Encode(disk, image);
        kept.Losses.Should().BeEmpty();
        kept.Bytes.Should().HaveSameCount(image);
        disk.Write(disk.Track(0, 0).Single(sector => sector.CrcError), new byte[256], 0xFB);
        EncodedImage remade = HfeFormat.Encode(disk, image);
        remade.Losses.Should().ContainSingle().Which.Should().Contain("weak bits");
        Same(HfeFormat.Read(remade.Bytes), disk);
    }

    /// <summary>
    ///  A 40-track disk imaged with 80 steps keeps them when a sector changes or a track is formatted.
    /// </summary>
    [TestMethod]
    public void KeepsDoubleSteps()
    {
        FloppyDisk steps = new();
        for (int track = 0; track < 40; track++)
        {
            steps.Format(track * 2, 0, Enumerable.Range(1, 9).Select(number => Made(track, 0, number, 512, doubleDensity: true)));
        }

        byte[] image = HfeFormat.Encode(steps).Bytes;
        FloppyDisk disk = HfeFormat.Read(image);
        disk.Cylinders.Should().Be(40);
        disk.Write(disk.Track(39, 0)[3], new byte[512], 0xFB);
        disk.Format(20, 0, Enumerable.Range(1, 5).Select(number => Made(20, 0, number, 1024, doubleDensity: true)));

        EncodedImage encoded = HfeFormat.Encode(disk, image);

        encoded.Losses.Should().BeEmpty();
        encoded.Bytes[9].Should().Be(image[9]);
        Same(HfeFormat.Read(encoded.Bytes), disk);
    }

    /// <summary>
    ///  A disk imaged in a faster drive, with cells that are no multiple of the image's, is written as a new image, not
    ///  over at another rate.
    /// </summary>
    [TestMethod]
    public void RemakesAnImageOfUnevenCells()
    {
        List<byte> cells = MfmTrack(Sectors(0, 0, 16));
        List<byte> uneven = [.. new byte[(cells.Count * 5 / 3) + 1]];
        for (int at = 0; at < cells.Count; at++)
        {
            if (cells[at] != 0) { uneven[at * 5 / 3] = 1; }
        }

        byte[] image = Image(1, uneven);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(RateAt), 500);
        FloppyDisk disk = HfeFormat.Read(image);
        disk.Track(0, 0).Should().HaveCount(16);
        disk.Write(disk.Track(0, 0)[3], new byte[256], 0xFB);

        byte[] remade = HfeFormat.Encode(disk, image).Bytes;

        Read16(remade, RateAt).Should().Be(250);
        Same(HfeFormat.Read(remade), disk);

        disk.Format(0, 0, Enumerable.Range(1, 9).Select(number => Made(0, 0, number, 512, doubleDensity: true)));
        byte[] formatted = HfeFormat.Encode(disk, image).Bytes;
        Read16(formatted, RateAt).Should().Be(250);
        Same(HfeFormat.Read(formatted), disk);
    }

    /// <summary>
    ///  Sectors read from a track that is mostly noise, whose flux is as close as that of cells half as long.
    /// </summary>
    [TestMethod]
    public void ReadsBesideNoise()
    {
        List<byte> cells = MfmTrack(Sectors(0, 0, 3));
        for (int at = 0; at < 30_000; at++) { cells.Add((byte)(at % 7 is 0 or 1 or 3 or 4 ? 1 : 0)); }
        HfeFormat.Read(Image(1, cells)).Track(0, 0).Should().HaveCount(3);
    }

    /// <summary>
    ///  FM whose cells are one each of the image's, as an 8-inch disk's are at 250 kilobits a second, is read, written and
    ///  formatted.
    /// </summary>
    [TestMethod]
    public void TakesFmOfOneCell()
    {
        byte[] image = Image(1, FmTrack(Sectors(0, 0, 10)));
        FloppyDisk disk = HfeFormat.Read(image);
        disk.Track(0, 0).Should().HaveCount(10);
        disk.Write(disk.Track(0, 0)[3], new byte[256], 0xF8);
        byte[] changed = HfeFormat.Encode(disk, image).Bytes;
        changed.Should().HaveSameCount(image);
        Same(HfeFormat.Read(changed), disk);

        disk.Format(0, 0, Enumerable.Range(1, 12).Select(number => Made(0, 0, number, 128, doubleDensity: false)));
        byte[] formatted = HfeFormat.Encode(disk, image).Bytes;
        formatted.Should().HaveSameCount(image);
        Same(HfeFormat.Read(formatted), disk);
    }

    /// <summary>
    ///  A track that has the same place in the file as another isn't written there, and one too full for gaps isn't either.
    /// </summary>
    [TestMethod]
    public void WritesNoTrackOverAnother()
    {
        FloppyDisk disk = new();
        for (int track = 0; track < 2; track++)
        {
            disk.Format(track, 0, Enumerable.Range(1, 9).Select(number => Made(track, 0, number, 512, doubleDensity: true)));
        }

        byte[] image = HfeFormat.Encode(disk).Bytes;
        disk.Format(1, 0, Enumerable.Range(1, 6).Select(number => Made(1, 0, number, 1024, doubleDensity: true)));
        byte[] full = HfeFormat.Encode(disk, image).Bytes;
        Read16(full, RateAt).Should().Be(500);
        Same(HfeFormat.Read(full), disk);

        image.AsSpan(Block, 4).CopyTo(image.AsSpan(Block + 4));
        FloppyDisk shared = HfeFormat.Read(image);
        shared.Track(1, 0).Should().HaveCount(9);
        shared.Write(shared.Track(1, 0)[3], new byte[512], 0xFB);
        byte[] apart = HfeFormat.Encode(shared, image).Bytes;
        Same(HfeFormat.Read(apart), shared);
    }

    /// <summary>
    ///  A formatted track is laid out where the old one was, and a disk that grows past its image gets a new one.
    /// </summary>
    [TestMethod]
    public void TakesAFormat()
    {
        byte[] image = Image(3, MfmTrack(Sectors(0, 0, 16)), MfmTrack(Sectors(0, 1, 16)));
        FloppyDisk disk = HfeFormat.Read(image);
        disk.Format(0, 0, Enumerable.Range(1, 5).Select(number => Made(0, 0, number, 512, doubleDensity: true)));
        byte[] formatted = HfeFormat.Encode(disk, image).Bytes;
        Same(HfeFormat.Read(formatted), disk);
        formatted[..8].Should().Equal([.. "HXCHFEV3"u8]);
        formatted.Should().HaveSameCount(image);

        disk.Format(1, 0, Enumerable.Range(1, 18).Select(number => Made(1, 0, number, 256, doubleDensity: true)));
        byte[] grown = HfeFormat.Encode(disk, image).Bytes;
        Same(HfeFormat.Read(grown), disk);
        grown[..10].Should().Equal([.. "HXCPICFE"u8, 0, 2]);
    }

    /// <summary>
    ///  A disk that a drive changed saves back to its image, lock and all, and its codec survives a restart.
    /// </summary>
    [TestMethod]
    public void ADriveSavesIt()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-hfe").FullName;
        try
        {
            string path = Path.Join(folder, "disk.hfe");
            byte[] image = Image(3, MfmTrack(Sectors(0, 0, 16)));
            File.WriteAllBytes(path, image);
            FloppyDrive drive = Trs80MachineTests.Create(new()).Drives[0];
            FloppyMedia.Insert(drive, path, FloppyFamily.Trs80);
            drive.Media?.Format.Should().Be("HFE");
            FloppyDisk disk = drive.Disk ?? throw new InvalidOperationException();
            disk.Write(disk.Track(0, 0)[2], new byte[256], 0xFB);

            JsonObject saved = MediaActions.Save(drive, []);

            saved.String("reason").Should().BeNull();
            byte[] written = File.ReadAllBytes(path);
            Same(HfeFormat.Read(written), disk);
            Codes(written, 3).Should().Equal(Codes(image, 3));

            FloppyImageCodec codec = FloppyImageCodec.ForImage("HFE", image) ?? throw new InvalidOperationException();
            codec.KeepsLock.Should().BeTrue();
            disk.IsWriteProtected = true;
            FloppyImageCodec again = FloppyImageCodec.ForLayout("HFE", codec.Layout ?? []) ?? throw new InvalidOperationException();
            byte[] locked = again.Encode(disk.Snapshot()).Bytes;
            locked[ProtectAt].Should().Be(0);
            locked[ProtectAt] = 0xFF;
            locked.Should().Equal(written);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  An unformatted image has 80 tracks of two sides with no sectors, which a format fills in place.
    /// </summary>
    [TestMethod]
    public void MakesAnUnformattedDisk()
    {
        byte[] image = NewImage.Create(NewImage.Unformatted.Single(kind => kind.Id == "blank-floppy"), ".hfe");
        image[..12].Should().Equal([.. "HXCPICFE"u8, 0, 80, 2, 0]);
        FloppyDisk disk = HfeFormat.Read(image);
        disk.Tracks().Should().BeEmpty();
        disk.IsWriteProtected.Should().BeFalse();

        disk.Format(79, 1, Enumerable.Range(1, 9).Select(number => Made(79, 1, number, 512, doubleDensity: true)));
        byte[] formatted = HfeFormat.Encode(disk, image).Bytes;

        Same(HfeFormat.Read(formatted), disk);
        formatted.Should().HaveSameCount(image);
        formatted[..^(49 * Block)].Should().Equal(image[..^(49 * Block)]);
    }

    /// <summary>
    ///  Images that are cut short, or of another version, are refused with a reason.
    /// </summary>
    [TestMethod]
    public void RefusesBrokenImages()
    {
        byte[] image = Image(1, MfmTrack(Sectors(0, 0, 16)));
        Refuse(image[..^(4 * Block)], "*track 0 is not all in it*");
        Refuse(image[..Block], "*list of tracks*");
        Refuse(image[..100], "*not HFE*");
        image[8] = 9;
        Refuse(image, "*version*");
        FluxImage.Find(image[..100]).Should().BeNull();

        static void Refuse(byte[] image, string reason)
        {
            Action read = () => HfeFormat.Read(image);
            read.Should().Throw<InvalidDataException>().WithMessage(reason);
        }
    }

    /// <summary>
    ///  Real images, in the cache's <c>flux-disks</c>, have the sectors of the <c>.img</c> of their name, and still do once written as new ones.
    /// </summary>
    [TestMethod]
    public void RealImagesMatchTheirSectorImages()
    {
        string folder = Path.Join(ExternalTestData.Root, "flux-disks");
        string[] images = Directory.Exists(folder) ? Directory.GetFiles(folder, "*.hfe") : [];
        images = [.. images.Where(image => File.Exists(Path.ChangeExtension(image, ".img")))];
        if (images.Length == 0) { Assert.Inconclusive($"There are no .hfe images with an .img in {folder}."); }
        foreach (string image in images)
        {
            FloppyDisk expected = StDiskFormat.Read(File.ReadAllBytes(Path.ChangeExtension(image, ".img")));
            byte[] bytes = File.ReadAllBytes(image);
            FloppyDisk disk = HfeFormat.Read(bytes);
            Same(disk, expected);
            Same(HfeFormat.Read(HfeFormat.Encode(disk).Bytes), expected);
            HfeFormat.Encode(disk, bytes).Bytes.Should().Equal(bytes);
        }
    }

    private static Sector[] Sectors(byte track, byte side, int count) =>
        [.. Enumerable.Range(0, count).Select(number => Filled(track, side, (byte)number))];

    private static FloppySector Made(int track, int side, int number, int size, bool doubleDensity, byte mark = 0xFB, bool crcError = false) => new(
        (byte)track,
        (byte)side,
        (byte)number,
        [.. Enumerable.Range(0, size).Select(index => (byte)((index * 5) + number + (track * 31) + (side * 101)))],
        doubleDensity,
        mark)
    {
        CrcError = crcError
    };

    // Sectors in the same places, whatever order a track's come round in.
    private static void Same(FloppyDisk disk, FloppyDisk expected)
    {
        disk.Tracks().Select(track => (track.Cylinder, track.Side)).Should().Equal(expected.Tracks().Select(track => (track.Cylinder, track.Side)));
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in expected.Tracks())
        {
            List<string> read = [.. disk.Track(cylinder, side).Select(Describe)];
            read.Should().Equal([.. sectors.Select(Describe)], $"track {cylinder}, side {side}");
        }

        static string Describe(FloppySector sector) =>
            $"{sector.Track}:{sector.Side}:{sector.Sector} {sector.DoubleDensity} {sector.DataAddressMark:X2} {sector.CrcError} {Convert.ToHexString(sector.Data)}";
    }

    // The place of a side's byte in its track's blocks.
    private static int At(int index) => (index / 256 * Block) + (index % 256);

    // An image of one cylinder: each side's cells, an FM one's as two, with codes among them in versions 2 and 3.
    private static byte[] Image(int version, List<byte> front, List<byte>? back = null)
    {
        List<byte> second = back is null ? [.. new byte[front.Count]] : [.. back.SelectMany(cell => (byte[])[0, cell])];
        byte[][] sides = [Encode(front, version), Encode(second, version)];

        int length = sides.Max(side => side.Length);
        byte[] track = new byte[(length + 255) / 256 * Block];
        for (int side = 0; side < 2; side++)
        {
            // Codes that do nothing fill the shorter side, of four bytes in version 2.
            for (int at = 0; at < length; at++)
            {
                byte pad = version switch { 1 => 0x92, 2 => (byte)(at % 4 == 1 ? 5 : 0), _ => 0x0F };
                track[At(at) + (side * 256)] = at < sides[side].Length ? sides[side][at] : pad;
            }
        }

        byte[] image = [.. Enumerable.Repeat((byte)0xFF, Block * 2), .. track];
        (version == 3 ? "HXCHFEV3"u8 : "HXCPICFE"u8).CopyTo(image);
        image[8] = version == 2 ? (byte)1 : (byte)0;
        image[9] = 1;
        image[10] = 2;
        image[11] = 0;
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(RateAt), 250);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x12), 1);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(Block), 2);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(Block + 2), (ushort)(length * 2));
        return image;
    }

    // Cells as bytes, the first cell in the lowest bit, with each code of the version now and then.
    private static byte[] Encode(List<byte> cells, int version)
    {
        List<byte> bytes = [];
        int at = 0;
        for (int count = 0; at < cells.Count; count++)
        {
            // A byte of data that is 0 is said with a code in version 2.
            if (count % 50 == 0 && version != 1)
            {
                bytes.AddRange(version == 2 ? [0, 1, 23, 0, 0, 5, 0, 0] : [0x0F, 0x4F, Reverse(72)]);
                if (count == 100)
                {
                    bytes.AddRange(version == 2 ? [0, 4, 0, 0, 0, 3, Next(0), 0] : [0xCF, Reverse(3), Next(3)]);
                }

            }

            byte value = Next(0);
            bytes.AddRange(value == 0 && version == 2 ? [0, 3, 0, 0] : [value]);
        }

        while (version == 2 && bytes.Count % 4 != 0) { bytes.Add(0x92); }
        return [.. bytes];

        byte Next(int skip)
        {
            int value = 0;
            for (int bit = skip; bit < 8 && at < cells.Count; bit++) { value |= cells[at++] << bit; }
            return (byte)value;
        }
    }

    // The codes of version 2 or 3 and where each is, going by what the document says of them.
    private static List<string> Codes(byte[] image, int version)
    {
        List<string> codes = [];
        int length = Read16(image, Block + 2) / 2;
        for (int side = 0; side < 2; side++)
        {
            for (int at = 0; at < length; at++)
            {
                byte value = image[(Block * 2) + At(at) + (side * 256)];
                if (version == 3 ? (value & 0x0F) == 0x0F : value == 0) { codes.Add($"{side}:{at}:{value:X2}"); }
            }
        }

        return codes;
    }

    private static byte Reverse(int value)
    {
        int reversed = 0;
        for (int bit = 0; bit < 8; bit++) { reversed = (reversed << 1) | ((value >> bit) & 1); }
        return (byte)reversed;
    }

    private static int Read16(byte[] bytes, int at) => BinaryPrimitives.ReadUInt16LittleEndian(bytes.AsSpan(at));
}
