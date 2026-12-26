// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of <see cref="IpfFormat"/>: images made as the format's description lays them out, and real ones next to the STX
///  images of the same disks.
/// </summary>
[TestClass]
public class IpfFormatTests
{
    /// <summary>
    ///  A usual track's sectors read with their data, their places and the time they take.
    /// </summary>
    [TestMethod]
    public void AUsualTrackReads()
    {
        IpfTestTrack track = new(0, 0, [.. Enumerable.Range(1, 9).Select(number => Sector(0, 0, number))]);
        FloppyDisk disk = IpfFormat.Read(Ipf(track));
        disk.Cylinders.Should().Be(1);
        IReadOnlyList<FloppySector> sectors = disk.Track(0, 0);
        sectors.Select(sector => (int)sector.Sector).Should().Equal(Enumerable.Range(1, 9));
        foreach (FloppySector sector in sectors)
        {
            sector.Data.ToArray().Should().Equal(Data(0, 0, sector.Sector));
            (sector.CrcError, sector.IdCrcError, sector.HasData, sector.RandomBits.IsEmpty).Should().Be((false, false, true, true));
        }

        // Nine sectors of 9664 cells: 5000 to the first one's syncs, and 64 with the ID mark.
        double turn = 9 * 9664;
        sectors[0].Angle.Should().BeApproximately(5064 / turn, 1e-9);
        sectors[8].Angle.Should().BeApproximately((5064 + (8 * 9664)) / turn, 1e-9);
        sectors[0].ReadTime.Should().Be((int)Math.Round(200_000 * 8192 / turn));
    }

    /// <summary>
    ///  A read of the whole track gives what a WD1772 does: the first sync after zeros reads as <c>$14</c>.
    /// </summary>
    [TestMethod]
    public void ATracksImageIsWhatAReadTrackGives()
    {
        FloppyDisk disk = IpfFormat.Read(Ipf(new IpfTestTrack(0, 0, [Sector(0, 0, 1), Sector(0, 0, 2)]) { Start = 0 }));
        byte[] image = disk.TrackImage(0, 0).ToArray();

        // The index pulse is where the first sync starts, which the controller so sees with nothing before it.
        image[..4].Should().Equal(0xA1, 0xA1, 0xA1, 0xFE);
        byte[] field = [0x4E, .. new byte[12], 0x14, 0xA1, 0xA1, 0xFB, .. Data(0, 0, 1)];
        image.AsSpan().IndexOf(field).Should().Be(10 + 21);
        byte[] second = [0, 0x14, 0xA1, 0xA1, 0xFE, 0, 0, 2];
        image.AsSpan().IndexOf(second).Should().BeGreaterThan(0);
    }

    /// <summary>
    ///  A sector whose data goes on past the index pulse reads whole.
    /// </summary>
    [TestMethod]
    public void ASectorGoesOnPastTheIndex()
    {
        IpfTestBlock[] blocks = [.. Enumerable.Range(1, 3).Select(number => Sector(0, 0, number))];
        IpfTestTrack track = new(0, 0, blocks) { Start = 23992 };
        IReadOnlyList<FloppySector> sectors = IpfFormat.Read(Ipf(track)).Track(0, 0);
        sectors.Select(sector => (int)sector.Sector).Should().Equal(2, 3, 1);
        sectors[2].Data.ToArray().Should().Equal(Data(0, 0, 1));
        sectors.Should().OnlyContain(sector => !sector.CrcError);
    }

    /// <summary>
    ///  An element of random bits reads as such, and with a CRC error.
    /// </summary>
    [TestMethod]
    public void RandomBitsAreMarked()
    {
        byte[] data = Data(0, 0, 1);
        IpfTestBlock block = Sector(0, 0, 1) with
        {
            Elements = [.. Id(0, 0, 1), (1, Syncs), (2, [0xFB, .. data[..100]]), (5, new byte[12]), (2, data[112..]), (2, [0x12, 0x34])]
        };

        FloppySector sector = IpfFormat.Read(Ipf(new IpfTestTrack(0, 0, [block, Sector(0, 0, 2)]))).Track(0, 0)[0];
        sector.CrcError.Should().BeTrue();
        byte[] random = sector.RandomBits.ToArray();
        random.Should().Equal([.. new byte[100], .. Enumerable.Repeat((byte)0xFF, 12), .. new byte[400]]);
        sector.Data[..100].ToArray().Should().Equal(data[..100]);
        sector.Data[112..].ToArray().Should().Equal(data[112..]);
    }

    /// <summary>
    ///  A stretch with no transitions reads as noise, once the drive has turned up its gain.
    /// </summary>
    [TestMethod]
    public void AStretchWithNoTransitionsIsNoise()
    {
        IpfTestBlock block = Sector(0, 0, 1) with
        {
            Elements = [.. Id(0, 0, 1), (1, Syncs), (2, [0xFB, .. new byte[64]]), (4, new byte[900])]
        };

        FloppySector sector = IpfFormat.Read(Ipf(new IpfTestTrack(0, 0, [block, Sector(0, 0, 2)]))).Track(0, 0)[0];
        sector.CrcError.Should().BeTrue();
        byte[] random = sector.RandomBits.ToArray();

        // The last zero's clock is the last transition, so 16 cells after it end in the next byte's last bit.
        random[..64].Should().OnlyContain(bits => bits == 0);
        random[64].Should().Be(1);
        random[65..].Should().OnlyContain(bits => bits == 0xFF);
    }

    /// <summary>
    ///  A stretch with no transitions that goes on past the index pulse is one.
    /// </summary>
    [TestMethod]
    public void AQuietStretchGoesOnPastTheIndex()
    {
        IpfTestBlock block = Sector(0, 0, 1) with
        {
            Elements = [.. Id(0, 0, 1), (1, Syncs), (2, [0xFB, .. new byte[64]]), (4, new byte[900])]
        };

        // The index pulse is 3000 cells into the block, whose stretch starts 1792 into it.
        uint total = (2 * 672) + block.DataCells + Sector(0, 0, 2).DataCells;
        IpfTestTrack track = new(0, 0, [block, Sector(0, 0, 2)]) { Start = total - 3000 };
        FloppySector sector = IpfFormat.Read(Ipf(track)).Track(0, 0).Single(sector => sector.Sector == 1);
        sector.RandomBits.ToArray()[65..].Should().OnlyContain(bits => bits == 0xFF);
    }

    /// <summary>
    ///  A sector whose ID says 8K, longer than the track, has what a WD1772 reads, by the size code's low two bits, and what a
    ///  µPD765 does, which goes on over the track's start.
    /// </summary>
    [TestMethod]
    public void ASectorLongerThanTheTrackReadsPastItsStart()
    {
        byte[] id = Field(0xFE, 0, 0, 0xC1, 6);
        byte[] data = [.. Enumerable.Range(0, 5000).Select(index => (byte)(index * 7))];
        IpfTestBlock block = Sector(0, 0, 1) with
        {
            Elements = [(1, Syncs), (2, id), (3, [.. Enumerable.Repeat((byte)0x4E, 22)]), (1, Syncs), (2, [0xFB, .. data])]
        };

        FloppyDisk disk = IpfFormat.Read(Ipf(new IpfTestTrack(0, 0, [block])));
        FloppySector sector = disk.Track(0, 0).Should().ContainSingle().Subject;
        sector.SizeCode.Should().Be(6);
        sector.Data.ToArray().Should().Equal(data[..512]);
        byte[] whole = sector.LongData.ToArray();
        whole.Length.Should().Be(8192);
        whole[..5000].Should().Equal(data);
        whole.AsSpan(5000).IndexOf(id).Should().BeGreaterThan(0, "the track comes around");
        sector.LongCrcError.Should().BeTrue();

        MediumSnapshot snapshot = disk.Snapshot();
        StxFormat.IsStx(snapshot.Image.Span).Should().BeTrue();
        FloppyDisk kept = FloppyDisk.FromSnapshot(snapshot) ?? throw new InvalidOperationException("It isn't a floppy disk's.");
        FloppySector keptSector = kept.Track(0, 0).Should().ContainSingle().Subject;
        keptSector.LongData.ToArray().Should().Equal(whole);
        keptSector.LongCrcError.Should().BeTrue();
        StxFormat.Encode(disk).Losses.Should().ContainSingle(loss => loss.Contains("longer than the track"));
        StxFormat.Plain(disk).Losses.Should().ContainSingle(loss => loss.Contains("longer than the track"));
        snapshot = snapshot with { Image = snapshot.Image[..^1] };
        FluentActions.Invoking(() => FloppyDisk.FromSnapshot(snapshot)).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A track that a µPD765 formats on a protected disk, in single density or with sectors that no STX holds, stays in
    ///  the disk's snapshot.
    /// </summary>
    /// <param name="doubleDensity">Whether it formats in double density.</param>
    /// <param name="length">The sectors' length.</param>
    [TestMethod]
    [DataRow(false, 256)]
    [DataRow(true, 2048)]
    public void AReformattedTrackStaysInTheSnapshot(bool doubleDensity, int length)
    {
        FloppyDisk disk = IpfFormat.Read(Ipf(new IpfTestTrack(0, 0, [Sector(0, 0, 1)])));
        byte[] data = [.. Enumerable.Range(0, length).Select(index => (byte)(index * 3))];
        disk.Format(
            1,
            0,
            [
                new(9, 8, 7, data, doubleDensity, dataAddressMark: 0xF8) { SizeCode = 5, CrcError = true },
                new(1, 0, 2, new byte[length], doubleDensity)
            ]);

        MediumSnapshot snapshot = disk.Snapshot();
        StxFormat.IsStx(snapshot.Image.Span).Should().BeTrue();
        FloppyDisk kept = FloppyDisk.FromSnapshot(snapshot) ?? throw new InvalidOperationException("It isn't a floppy disk's.");
        kept.Track(0, 0).Should().ContainSingle();
        kept.Track(1, 0).Select(Fields).Should().Equal(disk.Track(1, 0).Select(Fields));
        kept.Track(1, 0)[0].Data.ToArray().Should().Equal(data);

        // Two versions of the disk differ by what a program writes there.
        disk.Write(disk.Track(1, 0)[1], data, dataAddressMark: 0xFB);
        HistoryDifferences
            .Compare(snapshot.Kind, snapshot.Image.Span, disk.Snapshot().Image.Span)
            .Changed.Should().Equal("1 side 0");

        static (byte, byte, byte, byte, byte, bool, bool, int) Fields(FloppySector sector) => (
            sector.Track,
            sector.Side,
            sector.Sector,
            sector.SizeCode,
            sector.DataAddressMark,
            sector.DoubleDensity,
            sector.CrcError,
            sector.Data.Length);
    }

    /// <summary>
    ///  A Copylock ST track's sixth sector takes 5% longer than the others.
    /// </summary>
    [TestMethod]
    public void CopylocksSectorIsSlower()
    {
        IpfTestBlock[] blocks = [.. Enumerable.Range(1, 10).Select(number => Sector(0, 0, number))];
        IpfTestTrack track = new(0, 0, blocks) { Density = 5 };
        double[] times = [.. IpfFormat.Read(Ipf(track)).Track(0, 0).Select(sector => (double)(sector.ReadTime ?? 0))];
        (times[5] / times[0]).Should().BeApproximately(1.05, 0.0002);
        times.Where((_, index) => index != 5).Should().OnlyContain(time => Math.Abs(time - times[0]) <= 1);
    }

    /// <summary>
    ///  ID fields with no data, with a bad CRC and inside another sector's data are all there.
    /// </summary>
    [TestMethod]
    public void OddIdFieldsRead()
    {
        byte[] bad = Field(0xFE, 0, 0, 7, 2);
        bad[^1] ^= 1;
        IpfTestBlock alone = new([.. Id(0, 0, 9), (3, [.. Enumerable.Repeat((byte)0x4E, 80)])], 672);
        IpfTestBlock wrong = new([(1, Syncs), (2, bad), (3, new byte[60])], 672);

        // This one's data field has the next ID field in it.
        IpfTestBlock outer = new([.. Id(0, 0, 3), (1, Syncs), (2, [0xFB, .. new byte[20]])], 192);
        IReadOnlyList<FloppySector> sectors = IpfFormat.Read(Ipf(new IpfTestTrack(0, 0, [alone, wrong, outer, Sector(0, 0, 4)]))).Track(0, 0);
        sectors.Select(sector => (sector.Sector, sector.HasData, sector.IdCrcError, sector.CrcError))
            .Should().Equal((9, false, false, false), (7, false, true, false), (3, true, false, true), (4, true, false, false));
    }

    /// <summary>
    ///  Gaps are filled from both ends, by the byte of an image of the first encoder and by the elements of the second's.
    /// </summary>
    [TestMethod]
    public void GapsFillFromBothEnds()
    {
        // 42 bytes of gap: 30 of $4E and 12 zeros, from elements and from one of each end with no length.
        byte[] made = [.. Enumerable.Repeat((byte)0x4E, 30), .. new byte[12]];
        Gap().Should().Equal(made);
        Gap(forward: [0x22, 8, 0x4E, 0]).Should().Equal(made);
        Gap(backward: [0x22, 8, 0x4E, 0x21, 96, 0x22, 8, 0, 0], forward: [0]).Should().Equal(made);

        // Without elements the descriptor's byte fills it, as it always does in the first encoder's images.
        Gap(forward: [], backward: [], usual: 0xE5).Should().Equal(Enumerable.Repeat((byte)0xE5, 42));
        Gap(usual: 0xE5, encoder: 1).Should().Equal(Enumerable.Repeat((byte)0xE5, 42));

        static byte[] Gap(byte[]? forward = null, byte[]? backward = null, byte usual = 0, uint encoder = 2)
        {
            IpfTestBlock usualBlock = Sector(0, 0, 1);
            IpfTestBlock block = usualBlock with
            {
                Forward = forward ?? usualBlock.Forward,
                Backward = backward ?? usualBlock.Backward,
                Usual = usual
            };

            byte[] ipf = Ipf(encoder, 2, new IpfTestTrack(0, 0, [block, Sector(0, 0, 2)]) { Start = 0 });
            byte[] image = IpfFormat.Read(ipf).TrackImage(0, 0).ToArray();

            // The three syncs and the ID field, the gap in the block, the syncs, the mark, the data and their CRC.
            return image[562..604];
        }
    }

    /// <summary>
    ///  A damaged image, one of something else and a disk of another kind are refused with the reason.
    /// </summary>
    [TestMethod]
    public void OthersAreRefused()
    {
        byte[] image = Ipf(new IpfTestTrack(0, 0, [Sector(0, 0, 1)]));
        IpfFormat.IsIpf(image).Should().BeTrue();
        IpfFormat.IsIpf(image.AsSpan(1)).Should().BeFalse();
        Refused([1, 2, 3]).Should().Be("The image isn't an IPF.");
        Refused(image[..^1]).Should().Contain("a track goes past its end");
        Refused(image[..50]).Should().Contain("a record goes past its end");
        Refused(Changed(^1)).Should().Contain("checksum of track 0");
        Refused(Changed(40)).Should().Contain("a record's checksum");
        Refused(Ipf(2, 1, new IpfTestTrack(0, 0, [new([(1, Syncs), (2, new byte[500])], 0)])))
            .Should().Be("The IPF's disk (Amiga) has no sectors of the kind that PCs and the Atari ST read.");

        Refused(Ipf(new IpfTestTrack(0, 0, [Sector(0, 0, 1)]), new IpfTestTrack(0, 0, [Sector(0, 0, 1)]))).Should().Contain("is twice in it");
        // One cut off between two tracks, whose own data is all there.
        byte[] two = Ipf(new IpfTestTrack(0, 0, [Sector(0, 0, 1)]), new IpfTestTrack(1, 0, [Sector(1, 0, 1)]));
        Refused(two[..(two.Length - image.Length + 12 + 96 + 80)]).Should().Contain("has no data");
        Refused(Ipf(new IpfTestTrack(0, 2, [Sector(0, 0, 1)]))).Should().Contain("side 2");
        Refused(Ipf(new IpfTestTrack(0, 0, [new([(9, new byte[4])], 0)]))).Should().Contain("unknown kind");

        // Every cut of an image, and every byte changed, reads or is refused, and nothing else.
        for (int index = 0; index < image.Length; index += 3)
        {
            Try(image[..index]);
            Try(Changed(index));
        }

        byte[] Changed(Index index)
        {
            byte[] changed = [.. image];
            changed[index] ^= 0x55;
            return changed;
        }

        static void Try(byte[] bytes)
        {
            try { _ = IpfFormat.Read(bytes); }
            catch (InvalidDataException) { }
        }

        static string Refused(byte[] bytes)
        {
            Action read = () => IpfFormat.Read(bytes);
            return read.Should().Throw<InvalidDataException>().Which.Message;
        }
    }

    /// <summary>
    ///  A track's blocks with any values in them read or are refused, whatever their checksums say.
    /// </summary>
    [TestMethod]
    public void DamagedBlocksAreRefused()
    {
        IpfTestTrack track = new(0, 0, [Sector(0, 0, 1), Sector(0, 0, 2)]);
        byte[] blocks = track.Blocks(encoder: 2);
        Random random = new(1);
        for (int count = 0; count < 3000; count++)
        {
            byte[] changed = [.. blocks];
            for (int index = random.Next(1, 4); index > 0; index--)
            {
                // Mostly in the descriptors and the lists' heads.
                changed[random.Next(random.Next(2) == 0 ? 100 : changed.Length)] = (byte)random.Next(256);
            }

            try { _ = IpfFormat.Read(Ipf(2, 2, track with { Raw = changed })); }
            catch (InvalidDataException) { }
        }
    }

    /// <summary>
    ///  Lists made to take long, or to add up to more than a number holds, are refused.
    /// </summary>
    [TestMethod]
    public void EndlessListsAreRefused()
    {
        byte[] gap = [.. Enumerable.Repeat<byte[]>([0x61, 0x06, 0x1A, 0x80, 0x22, 8, 0x4E], 6000).SelectMany(bytes => bytes), 0];
        IpfTestBlock block = Sector(0, 0, 1);
        Refused([block with { Forward = gap }]);
        Refused([block with { Backward = [.. new byte[500_000].Select(_ => (byte)1), 0] }]);
        Refused([.. Enumerable.Repeat(block with { Elements = [] }, 2000)]);
        Refused([new([(1, Syncs), .. Enumerable.Repeat((2, Array.Empty<byte>()), 5000)], 0)]);
        byte[] samples = [.. Enumerable.Repeat<byte[]>([0x22, 1, 0x80], 100_000).SelectMany(bytes => bytes), 0];
        Refused([.. Enumerable.Repeat(block with { Forward = samples }, 5)]);

        static void Refused(IpfTestBlock[] blocks)
        {
            Action read = () => IpfFormat.Read(Ipf(new IpfTestTrack(0, 0, blocks)));
            read.Should().Throw<InvalidDataException>().Which.Message.Should().NotContain("no length");
        }
    }

    /// <summary>
    ///  The disk tools list an image's files, read its sectors, make other images of it and don't change it.
    /// </summary>
    [TestMethod]
    public void TheDiskToolsReadOne()
    {
        // A disk with a file, as an ST formats and writes it.
        byte[] st = NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "atarist"), ".st");
        IEditableVolume blank = (IEditableVolume)MediaRecognizer.Read(st, "st")[0].Volumes[0];
        st = blank.Write("HELLO.TXT", "Hello"u8);
        FloppyDisk source = StDiskFormat.Read(st);
        byte[] ipf = Ipf(
        [
            .. source.Tracks().Select(track => new IpfTestTrack(
                track.Cylinder,
                track.Side,
                [.. track.Sectors.Select(sector => Sector(sector.Track, sector.Side, sector.Sector, sector.Data.ToArray()))]))
        ]);

        MediaReading reading = MediaRecognizer.Read(ipf, "ipf").Should().ContainSingle().Subject;
        reading.Format.Should().Be("IPF");
        reading.Volumes.Should().ContainSingle();
        ImageConverter.Convert(ipf, "ipf", reading, "st").Image.Bytes.Should().Equal(st);
        ConvertedImage stx = ImageConverter.Convert(ipf, "ipf", reading, "stx");
        stx.Image.Losses.Should().BeEmpty();
        StxFormat.Read(stx.Image.Bytes).TrackImage(0, 0).ToArray().Should().Equal(IpfFormat.Read(ipf).TrackImage(0, 0).ToArray());
        FloppyChanges.Takes("IPF").Should().BeFalse();
        RawDisk.Open(ipf, "ipf", reading).Sectors.Should().HaveCount(st.Length / 512);

        // One that is not a PC's kind of disk says so.
        byte[] amiga = Ipf(2, 1, new IpfTestTrack(0, 0, [new([(1, Syncs), (2, new byte[500])], 0)]));
        MediaRecognizer.Read(amiga, "ipf").Should().ContainSingle().Which.Notes.Should().ContainSingle().Which.Should().Contain("Amiga");
    }

    /// <summary>
    ///  Real images read, each with the sectors that an STX image of the same disk has, when a folder has any.
    ///  <c>RETROCORE_IPF_DISKS</c> names it: an <c>.stx</c> there has the name of its <c>.ipf</c>.
    /// </summary>
    [TestMethod]
    public void RealImagesReadAsTheirStxDo()
    {
        string folder = Environment.GetEnvironmentVariable("RETROCORE_IPF_DISKS") ?? "";
        string[] images = Directory.Exists(folder) ? Directory.GetFiles(folder, "*.ipf") : [];
        if (images.Length == 0) { Assert.Inconclusive("RETROCORE_IPF_DISKS names no folder of .ipf images."); }
        foreach (string path in images)
        {
            FloppyDisk disk = IpfFormat.Read(File.ReadAllBytes(path));
            string other = Path.ChangeExtension(path, ".stx");
            int count = disk.Tracks().Sum(track => track.Sectors.Count);
            Console.WriteLine($"{Path.GetFileName(path)}: {count} sectors");
            if (!File.Exists(other)) { continue; }
            FloppyDisk stx = StxFormat.Read(File.ReadAllBytes(other));
            int same = 0;
            int tracks = 0;
            foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in stx.Tracks())
            {
                IReadOnlyList<FloppySector> mine = disk.Track(cylinder, side);
                List<string> differences = [];
                mine.Select(Id).Order().Should().Equal(sectors.Select(Id).Order(), $"track {cylinder}.{side} of {path} has them");
                foreach ((FloppySector one, FloppySector two) in sectors.Zip(mine))
                {
                    if (Id(one) != Id(two)) { break; }
                    if (one.RandomBits.IsEmpty != two.RandomBits.IsEmpty)
                    {
                        differences.Add($"random bits of {one.Sector}");
                    }

                    if (one.CrcError != two.CrcError) { differences.Add($"CRC of {one.Sector}: {two.CrcError}"); }
                    if (one.HasData != two.HasData) { differences.Add($"data field of {one.Sector}: {two.HasData}"); }
                    if (one.RandomBits.IsEmpty && two.RandomBits.IsEmpty && !one.Data.SequenceEqual(two.Data))
                    {
                        differences.Add($"data of {one.Sector}");
                    }

                    if (Math.Abs((one.Angle ?? 0) - (two.Angle ?? 0)) > 0.01)
                    {
                        differences.Add($"place of {one.Sector}: {one.Angle:F3}, {two.Angle:F3}");
                    }

                    double time = (one.ReadTime ?? 16384) / (double)(two.ReadTime ?? 16384);
                    if (two.HasData && Math.Abs(time - 1) > 0.02)
                    {
                        differences.Add($"time of {one.Sector}: {one.ReadTime}, {two.ReadTime}");
                    }
                }

                if (Same(stx.TrackImage(cylinder, side), disk.TrackImage(cylinder, side))) { same++; }
                tracks++;
                if (differences.Count != 0)
                {
                    Console.WriteLine($"  {cylinder}.{side}: {string.Join("; ", differences)}");
                }
            }

            // The disks can be two copies, whose gaps inside a track differ where a drive wrote a sector's data by itself.
            same.Should().BeGreaterThan(tracks / 2);
            Console.WriteLine($"  {same} of {tracks} track images are the same past the first sync");
        }

        static (int, int, int, int) Id(FloppySector sector) => (sector.Track, sector.Side, sector.Sector, sector.SizeCode);

        // The bytes from the first ID field to near the last sector's end: the gap that the write ended in is by chance.
        static bool Same(ReadOnlySpan<byte> one, ReadOnlySpan<byte> two)
        {
            int first = one.IndexOf(IdStart);
            int second = two.IndexOf(IdStart);
            if (first < 0 || second < 0) { return first == second; }
            int length = Math.Min(one.Length - first, two.Length - second) - 250;
            return length > 0 && one.Slice(first, length).SequenceEqual(two.Slice(second, length));
        }
    }

    private static ReadOnlySpan<byte> IdStart => [0xA1, 0xA1, 0xFE];

    // Three $A1s without one of their clocks, as cells.
    private static byte[] Syncs => [0x44, 0x89, 0x44, 0x89, 0x44, 0x89];

    // A sector's data, which has no sync by chance as random bytes have.
    private static byte[] Data(int track, int side, int sector) =>
        [.. Enumerable.Range(0, 512).Select(index => (byte)((index % 13) + (track * 32) + (side * 16) + sector))];

    // A field with its CRC, which the syncs before it count in.
    private static byte[] Field(params byte[] bytes)
    {
        ushort crc = DmkFormat.Crc(DmkFormat.Crc(0xFFFF, [0xA1, 0xA1, 0xA1]), bytes);
        return [.. bytes, (byte)(crc >> 8), (byte)crc];
    }

    // An ID field's elements and those of the gap after it.
    private static (int Kind, byte[] Sample)[] Id(int track, int side, int sector) =>
    [
        (1, Syncs),
        (2, Field(0xFE, (byte)track, (byte)side, (byte)sector, 2)),
        (3, [.. Enumerable.Repeat((byte)0x4E, 22), .. new byte[12]])
    ];

    private static IpfTestBlock Sector(int track, int side, int sector) => Sector(track, side, sector, Data(track, side, sector));

    private static IpfTestBlock Sector(int track, int side, int sector, byte[] data) =>
        new([.. Id(track, side, sector), (1, Syncs), (2, Field([0xFB, .. data]))], 672);

    /// <summary>
    ///  Makes the image of an Atari ST disk of nine sectors on one track.
    /// </summary>
    /// <param name="platform">Whose disk the image says it is, the Atari ST's unless given.</param>
    /// <returns>The image.</returns>
    internal static byte[] Disk(uint platform = 2) =>
        Ipf(encoder: 2, platform, new IpfTestTrack(0, 0, [.. Enumerable.Range(1, 9).Select(number => Sector(0, 0, number))]));

    private static byte[] Ipf(params IpfTestTrack[] tracks) => Ipf(2, 2, tracks);

    private static byte[] Ipf(uint encoder, uint platform, params IpfTestTrack[] tracks)
    {
        List<byte> image = [.. Record("CAPS")];
        image.AddRange(Record("INFO", 1, encoder, 1, 1, 1, 0, 0, 79, 0, 1, 0, 0, platform, 0, 0, 0, 0, 0, 0, 0, 0));
        for (int index = 0; index < tracks.Length; index++)
        {
            IpfTestTrack track = tracks[index];
            image.AddRange(Record(
                "IMGE", (uint)track.Cylinder, (uint)track.Side, track.Density, 1, 0, 0, track.Start, 0, 0, 0,
                (uint)track.Content.Count, 0, 0, (uint)index + 1, 0, 0, 0));
        }

        for (int index = 0; index < tracks.Length; index++)
        {
            byte[] blocks = tracks[index].Raw ?? tracks[index].Blocks(encoder);
            image.AddRange(Record("DATA", (uint)blocks.Length, (uint)blocks.Length * 8, Crc32(blocks), (uint)index + 1));
            image.AddRange(blocks);
        }

        return [.. image];
    }

    private static byte[] Record(string type, params uint[] fields)
    {
        byte[] record = [.. Encoding.ASCII.GetBytes(type), .. Words((uint)(12 + (fields.Length * 4)), 0), .. Words(fields)];
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(8), Crc32(record));
        return record;
    }

    /// <summary>
    ///  Gets the bytes of some words, high byte first.
    /// </summary>
    /// <param name="words">The words.</param>
    /// <returns>The bytes.</returns>
    internal static byte[] Words(params uint[] words)
    {
        byte[] bytes = new byte[words.Length * 4];
        for (int index = 0; index < words.Length; index++)
        {
            BinaryPrimitives.WriteUInt32BigEndian(bytes.AsSpan(index * 4), words[index]);
        }

        return bytes;
    }

    private static uint Crc32(byte[] bytes)
    {
        uint crc = uint.MaxValue;
        foreach (byte value in bytes)
        {
            crc ^= value;
            for (int bit = 0; bit < 8; bit++) { crc = (crc >> 1) ^ ((crc & 1) * 0xEDB88320); }
        }

        return ~crc;
    }
}
