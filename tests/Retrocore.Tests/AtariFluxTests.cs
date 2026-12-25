// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Atari;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;
using static Retrocore.Tests.FluxFixtures;

namespace Retrocore.Tests;

/// <summary>
///  Flux captures of Atari 8-bit disks. The fixtures are cells as the drives' controllers format them, with the data inverted; the
///  real captures come from <c>flux-disks</c> in the external cache.
/// </summary>
[TestClass]
public class AtariFluxTests
{
    private const byte FromIndex = 0x01;

    /// <summary>
    ///  A disk of each density has the sectors of its ATR, and its files, whichever drive read it.
    /// </summary>
    /// <param name="sectors">The disk's sectors.</param>
    /// <param name="size">Their size.</param>
    /// <param name="step">The drive's tracks for each of the disk's.</param>
    [TestMethod]
    [DataRow(720, 128, 1)]
    [DataRow(720, 128, 2)]
    [DataRow(1040, 128, 1)]
    [DataRow(720, 256, 1)]
    public void ReadsEachDensity(int sectors, int size, int step)
    {
        byte[] atr = Files(sectors, size);
        byte[] image = Scp(atr, step);
        MediaReading reading = MediaRecognizer.Read(image, ".scp").Should().ContainSingle().Subject;
        reading.Format.Should().Be("SCP");
        reading.Volumes.Should().ContainSingle().Which.Read("A.DAT").Should().Equal(Bytes(3000));

        IReadOnlyList<ConvertedImage> others = ImageConverter.All(image, ".scp", reading);
        others.Select(other => other.Format).Should().Equal(size == 128 ? ["ATX", "ATR", "XFD"] : ["ATX", "ATR"]);
        others[1].Image.Bytes.Should().Equal(atr);
        others[0].Image.Losses.Should().ContainSingle().Which.Should().Be("The recording itself: only the sectors that read from it are kept.");
        RawDisks.Read(image, ".scp", reading.Format).Format.Should().Be("SCP");
    }

    /// <summary>
    ///  What copy protection uses is kept, as an ATX has it: a second copy of a sector, a bad checksum, data that differs each turn,
    ///  a mark of deleted data, a missing sector, and where each is.
    /// </summary>
    [TestMethod]
    public void KeepsProtection()
    {
        List<(byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError)> track = Track(Bytes(720 * 128), 0, 18, 128);
        track.Insert(9, track[2] with { Data = Bytes(128, seed: 8) });
        track[4] = track[4] with { DataCrcError = true };
        track[6] = track[6] with { Mark = 0xF8 };
        track.RemoveAt(12);
        List<byte> once = FmTrack(track);
        track[5] = track[5] with { DataCrcError = true };
        List<byte> second = FmTrack(track);
        byte[] weak = [.. track[5].Data[..40], .. Bytes(88, seed: 9)];
        track[5] = track[5] with { Data = weak };
        int[] intervals =
        [
            .. Intervals(second, FmCellTicks, 1),
            .. Intervals(FmTrack(track), FmCellTicks, 1),
            .. Intervals(second, FmCellTicks, 1)
        ];

        double turn = once.Count * (double)FmCellTicks;
        FluxCapture capture = new(0, 0, 125, () => intervals)
        {
            RevolutionTicks = turn,
            IndexTicks = [0, turn, turn * 2]
        };

        AtariDisk disk = AtariFlux.Read([capture], isAtari: true) ?? throw new AssertFailedException("It does not read.");
        IReadOnlyList<FloppySector> read = disk.Tracks?.Track(0, 0) ?? [];
        read.Select(sector => sector.Sector).Should().Equal(track.Select(sector => sector.Number));
        read.Select(sector => sector.Angle).Should().BeInAscendingOrder();
        read[0].Data.ToArray().Should().Equal(track[0].Data.Select(value => (byte)~value));
        read[4].CrcError.Should().BeTrue();
        read[4].WeakOffset.Should().BeNull();
        read[5].WeakOffset.Should().Be(40);
        read[6].DataAddressMark.Should().Be(0xF8);
        read.Where(sector => sector.CrcError).Should().HaveCount(2);

        // A snapshot is an ATX, which reads as the same.
        FloppyDisk again = AtariDisk.Load(disk.Snapshot().Image.Span).Tracks ?? throw new AssertFailedException("It has no tracks.");
        again.Track(0, 0).Select(sector => (sector.Sector, sector.CrcError, sector.WeakOffset))
            .Should().Equal(read.Select(sector => (sector.Sector, sector.CrcError, sector.WeakOffset)));
    }

    /// <summary>
    ///  What does not read is said: a sector with a bad checksum, one with no data, and an ID field that names another track, which
    ///  is not kept.
    /// </summary>
    [TestMethod]
    public void SaysWhatDoesNotRead()
    {
        List<(byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError)> track = Track(Starting(), 0, 18, 128);
        track[4] = track[4] with { DataCrcError = true };

        // The controller takes no such mark for data's.
        track[6] = track[6] with { Mark = 0xF0 };
        track[8] = track[8] with { Track = 5 };
        int[] turn = Intervals(FmTrack(track), FmCellTicks, 1);
        byte[] image = ScpImageTests.Image(FromIndex, heads: 1, diskType: 0x10, revolutions: 2, (0, [turn, turn]));
        MediaRecognizer.Read(image, ".scp")[0].Notes.Should().Equal(
            "Track 0, side 0 has no data for sector 7.",
            "Track 0, side 0, sector 5 has a bad checksum, and reads as it is.",
            "Not read: ID fields that name another track, or that one turn alone has and reads badly, on tracks 0.");

        List<string> leftOut = [];
        AtariDisk disk = AtariFlux.Read(image, "SCP", leftOut: leftOut) ?? throw new AssertFailedException("It does not read.");
        leftOut.Should().ContainSingle();
        disk.Tracks?.Track(0, 0).Should().HaveCount(17);
    }

    /// <summary>
    ///  An ID field that never reads well is a sector's when turns read it in two ways, the one that most of them do.
    /// </summary>
    [TestMethod]
    public void KeepsOneOfAnIdsReadings()
    {
        List<(byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError)> track = Track(Bytes(720 * 128), 0, 18, 128);
        track[6] = track[6] with { IdCrcError = true };
        List<byte> usual = FmTrack(track);
        track[6] = track[6] with { Number = 99 };
        int[] intervals =
        [
            .. Intervals(usual, FmCellTicks, 1),
            .. Intervals(FmTrack(track), FmCellTicks, 1),
            .. Intervals(usual, FmCellTicks, 1)
        ];

        double turn = usual.Count * (double)FmCellTicks;
        FluxCapture capture = new(0, 0, 125, () => intervals)
        {
            RevolutionTicks = turn,
            IndexTicks = [0, turn, turn * 2]
        };

        List<string> leftOut = [];
        FloppyDisk disk = AtariFlux.Read([capture], isAtari: true, leftOut: leftOut)?.Tracks ?? throw new AssertFailedException("It does not read.");
        disk.Track(0, 0).Where(sector => sector.IdCrcError).Select(sector => sector.Sector).Should().Equal(7);
        leftOut.Should().BeEmpty();
    }

    /// <summary>
    ///  An ATX says less of a sector's mark, and of its density on a track that has both, which is a loss.
    /// </summary>
    [TestMethod]
    public void AtxLossesAreSaid()
    {
        List<(byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError)> track = Track(Bytes(720 * 128), 0, 18, 128);
        track[3] = track[3] with { Mark = 0xFA };
        int[] turn = Intervals(FmTrack(track), FmCellTicks, 1);
        FluxCapture capture = new(0, 0, 125, () => [.. turn, .. turn]);
        FloppyDisk disk = AtariFlux.Read([capture], isAtari: true)?.Tracks ?? throw new AssertFailedException("It does not read.");
        AtxFormat.Losses(disk).Should().Equal("The data address marks $F9 and $FA on tracks 0, which become deleted data's $F8.");
        disk.Add(0, 0, new(0, 0, 19, new byte[128], doubleDensity: true, 0xFB));
        AtxFormat.Losses(disk).Should().HaveCount(2);
    }

    /// <summary>
    ///  A Color Computer's disk, whose tracks are like a double-density Atari's, is not taken for one, nor is a TRS-80's a
    ///  CP/M disk's in the sectors of an Atari's, or an 8-inch disk of 26 sectors of 128 bytes.
    /// </summary>
    [TestMethod]
    public void OtherDisksAreNotAtaris()
    {
        int[] coco = Intervals(MfmTrack(Enumerable.Range(1, 18).Select(number => Filled(0, 0, (byte)number))), MfmCellTicks, 1);
        int[] trs80 = Intervals(FmTrack(Enumerable.Range(0, 10).Select(number => Filled(0, 0, (byte)number))), FmCellTicks, 1);
        var sectors =
            from number in Enumerable.Range(1, 26)
            select Filled(0, 0, (byte)number) with { Data = Bytes(128, number) };

        int[] cpm = Intervals(FmTrack(Track(Bytes(720 * 128), 0, 18, 128)), FmCellTicks, 1);
        int[] eight = Intervals(FmTrack(sectors), FmCellTicks / 2, 1);

        foreach (int[] turn in (int[][])[coco, trs80, cpm, eight])
        {
            byte[] image = ScpImageTests.Image(FromIndex, heads: 1, diskType: 0x40, revolutions: 2, (0, [turn, turn]));
            AtariFlux.Read(image, "SCP").Should().BeNull();
            MediaRecognizer.Read(image, ".scp")[0].Notes.Should().BeEmpty();
            FluxImage.Decode(image, "SCP").Disk.Track(0, 0).Should().NotBeEmpty();
        }
    }

    /// <summary>
    ///  Real captures have the sectors of the ATX image that was made of the same disk, each where it is there: each <c>.scp</c>
    ///  that has one of its name.
    /// </summary>
    [TestMethod]
    public void RealCapturesMatchTheirAtxImages()
    {
        string folder = Path.Join(ExternalTestData.Root, "flux-disks");
        string[] images =
        [
            .. (Directory.Exists(folder) ? Directory.GetFiles(folder, "*.scp") : []).Where(image => File.Exists(Path.ChangeExtension(image, ".atx")))
        ];

        if (images.Length == 0) { Assert.Inconclusive($"There are no .scp images with an .atx in {folder}."); }
        foreach (string image in images)
        {
            AtariDisk expected = AtariDisk.Load(File.ReadAllBytes(Path.ChangeExtension(image, ".atx")));
            AtariDisk read = AtariFlux.Load(File.ReadAllBytes(image), "SCP");
            for (int track = 0; track < 40; track++)
            {
                IReadOnlyList<FloppySector> there = expected.Tracks?.Track(track, 0) ?? [];
                IReadOnlyList<FloppySector> here = read.Tracks?.Track(track, 0) ?? [];
                here.Select(Reads).Should().Equal(there.Select(Reads), $"{image}, track {track}");
                here.Zip(there).Should().OnlyContain(pair => Math.Abs((pair.First.Angle - pair.Second.Angle) ?? 1) < 0.02);
            }

            read.ToAtr().Should().Equal(expected.ToAtr(), image);
        }

        static (byte, bool, bool, int?, bool) Reads(FloppySector sector) =>
            (sector.Sector, sector.HasData, sector.CrcError, sector.WeakOffset, sector.DataAddressMark == 0xFB);
    }

    // A disk of Atari's DOS with a file on it.
    private static byte[] Files(int sectors, int size)
    {
        string kind = (sectors, size) switch
        {
            (1040, _) => "atari-enhanced",
            (_, 256) => "atari-double",
            _ => "atari"
        };

        byte[] image = NewImage.Create(NewImage.Kinds.Single(each => each.Id == kind), ".atr");
        IMediaVolume volume = MediaRecognizer.Read(image, ".atr")[0].Volumes[0];
        return ((IEditableVolume)volume).Write("A.DAT", Bytes(3000));
    }

    private static byte[] Scp(byte[] atr, int step)
    {
        AtariDisk disk = AtariDisk.Load(atr);
        int count = disk.SectorCount / 40;
        byte[] data = new byte[disk.SectorCount * disk.SectorSize];
        for (int sector = 1; sector <= disk.SectorCount; sector++)
        {
            disk.ReadSector(sector, data.AsSpan((sector - 1) * disk.SectorSize));
        }

        bool isFm = count == 18 && disk.SectorSize == 128;
        return ScpImageTests.Image(
            FromIndex,
            heads: 1,
            diskType: 0x10,
            revolutions: 2,
            [
                .. Enumerable.Range(0, 40 * step).Select(cylinder =>
                {
                    List<(byte, byte, byte, byte, byte[], bool, bool)> track = Track(data, cylinder / step, count, disk.SectorSize);
                    int[] turn = Intervals(isFm ? FmTrack(track) : MfmTrack(track), isFm ? FmCellTicks : MfmCellTicks, 1);
                    return (cylinder * 2, (int[][])[turn, turn]);
                })
            ]);
    }

    private static List<(byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError)> Track(
        byte[] data,
        int track,
        int count,
        int size) =>
        [
            .. Enumerable.Range(0, count).Select(sector => (
                (byte)track,
                (byte)0,
                (byte)(sector + 1),
                (byte)0xFB,
                data.AsSpan(((track * count) + sector) * size, size).ToArray().Select(value => (byte)~value).ToArray(),
                false,
                false))
        ];

    // Data of a disk that starts at $0700.
    private static byte[] Starting()
    {
        byte[] data = Bytes(720 * 128);
        ((ReadOnlySpan<byte>)[0, 1, 0x00, 0x07]).CopyTo(data);
        return data;
    }

    private static byte[] Bytes(int count, int seed = 3)
    {
        byte[] bytes = new byte[count];
        new Random(seed).NextBytes(bytes);
        return bytes;
    }
}
