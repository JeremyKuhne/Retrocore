// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Lisa;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;
using static Retrocore.Tests.FluxFixtures;

namespace Retrocore.Tests;

/// <summary>
///  Flux images of Apple's own disks, made from disks' bits as a drive would time them, and real ones.
/// </summary>
[TestClass]
public class AppleFluxTests
{
    private const byte Disk525 = 1;
    private const byte Disk35 = 2;

    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The run's context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context) => s_root = Directory.CreateTempSubdirectory("retrocore-apple-flux").FullName;

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  A Disk II's disk lists its files and its sectors, converts to the image it was made from, and goes in a drive that does
    ///  not save it back.
    /// </summary>
    /// <param name="sectors">13 for DOS 3.2, or 16 for DOS 3.3.</param>
    [TestMethod]
    [DataRow(16)]
    [DataRow(13)]
    public void FilesReadAndConvert(int sectors)
    {
        byte[] image = Image(sectors);
        WozDisk disk = Disk(image);
        byte[] a2r = A2r(disk);

        MediaReading reading = MediaRecognizer.Read(a2r, ".a2r").Should().ContainSingle().Subject;
        reading.Format.Should().Be("A2R");
        reading.Notes.Should().BeEmpty();
        IMediaVolume volume = reading.Volumes.Should().ContainSingle().Subject;
        volume.List().Should().ContainSingle(file => file.Name == "PICTURE");
        FluentActions.Invoking(() => ((IEditableVolume)volume).Write("NEW", [4, 5]))
            .Should().Throw<InvalidDataException>().WithMessage("*only read*");

        RawDisk raw = RawDisk.Open(a2r, ".a2r");
        raw.CanWrite.Should().BeFalse();
        raw.Sectors.Should().HaveCount(35 * sectors);
        EncodedImage converted = ImageConverter.Convert(a2r, ".a2r", reading, sectors == 13 ? "d13" : "dsk").Image;
        converted.Bytes.Should().Equal(image);
        converted.Losses.Should().Contain(note => note.StartsWith("The recording itself", StringComparison.Ordinal));

        LoadedDisk loaded = DiskIIImage.Load(a2r, ".a2r", writable: true);
        loaded.Format.Should().Be("A2R");
        loaded.Codec.Should().BeNull();
        loaded.Disk.IsWriteProtected.Should().BeFalse();
        loaded.Disk.IsDirty.Should().BeFalse();
        DiskIIImage.Load(a2r, ".a2r").Disk.IsWriteProtected.Should().BeTrue();

        // The tracks are the same bits from the index on, and read from a quarter track to either side.
        for (int track = 0; track < 35; track++)
        {
            IsSameTurn(loaded.Disk.Track(track * 4), disk.Track(track * 4)).Should().BeTrue($"track {track}");
            loaded.Disk.Track((track * 4) + 1).Should().NotBeNull();
            loaded.Disk.Track((track * 4) + 2).Should().BeNull();
        }
    }

    /// <summary>
    ///  A track that a protected disk has between two others is kept when they have no sectors; what the head hears beside one with
    ///  sectors is not its own.
    /// </summary>
    [TestMethod]
    public void KeepsHalfTracks()
    {
        WozDisk disk = Disk(Image(16));
        DiskTrack protectedTrack = Protected(seed: 1);
        WozDisk read = AppleFlux.ReadDiskII(
        [
            Capture(disk.Track(0), 0),
            Capture(disk.Track(4), 2),
            Capture(disk.Track(4), 4),
            Capture(protectedTrack, 50)
        ]) ?? throw new AssertFailedException("It does not read.");

        read.Track(2).Should().BeNull();
        IsSameTurn(read.Track(50), protectedTrack).Should().BeTrue();

        static FluxCapture Capture(DiskTrack? bits, int quarter) =>
            AppleFluxTests.Capture(bits, quarter / 4, side: 0, cell: 4000) with { QuarterTrack = quarter };
    }

    /// <summary>
    ///  A drive of 80 tracks, as a KryoFlux or a SuperCard Pro usually has, has the disk's 35 at every other one, and what the head
    ///  reads between them is left out. So it is when the disk is protected, and none but track 0 has sectors.
    /// </summary>
    [TestMethod]
    public void ReadsADoubleSteppedDisk()
    {
        byte[] image = Image(16);
        WozDisk disk = Disk(image);
        WozDisk read = AppleFlux.ReadDiskII(
            Enumerable.Range(0, 70).Select(cylinder => Capture(disk.Track(cylinder / 2 * 4), cylinder, side: 0, cell: 4000)))
            ?? throw new AssertFailedException("It does not read.");

        SectorDiskReader.Decode(read, proDosOrder: false).Bytes[..image.Length].Should().Equal(image);

        DiskTrack[] tracks = [disk.Track(0) ?? throw new AssertFailedException("No track."), .. Enumerable.Range(1, 34).Select(Protected)];
        read = AppleFlux.ReadDiskII(Enumerable.Range(0, 70).Select(cylinder => Capture(tracks[cylinder / 2], cylinder, side: 0, cell: 4000)))
            ?? throw new AssertFailedException("It does not read.");

        IsSameTurn(read.Track(20 * 4), tracks[20]).Should().BeTrue();

        // Between tracks 0 and 1 the head can hear track 1 as well.
        read = AppleFlux.ReadDiskII(
            Enumerable.Range(0, 70).Select(cylinder => Capture(disk.Track((cylinder + 1) / 2 * 4) ?? disk.Track(0), cylinder, side: 0, cell: 4000)))
            ?? throw new AssertFailedException("It does not read.");

        SectorDiskReader.Decode(read, proDosOrder: false).Bytes[..image.Length].Should().Equal(image);
    }

    /// <summary>
    ///  A 400K or 800K disk reads the same bits from Apple's own drive, which turns slower for the outer tracks, and from one that
    ///  always turns at 300 rpm.
    /// </summary>
    /// <param name="sides">Its sides.</param>
    /// <param name="isMacintosh">Whether it has a Macintosh's format byte, not an Apple II's.</param>
    /// <param name="isFixed">Whether the drive has one speed.</param>
    [TestMethod]
    [DataRow(1, true, false)]
    [DataRow(2, true, true)]
    [DataRow(2, false, false)]
    [DataRow(2, false, true)]
    public void ReadsA35Disk(int sides, bool isMacintosh, bool isFixed)
    {
        RecordedDisk35 disk = Recorded(sides, isMacintosh);
        List<FluxCapture> captures = [];
        for (int place = 0; place < 160; place++)
        {
            // The side that a 400K disk doesn't have is one that was never written.
            (int track, int side) = (place / 2, place % 2);
            RecordedTrack35? bits = side < sides ? disk.Track(track, side) : null;
            double cell = isFixed && bits is not null ? 200e6 / bits.Cells.BitCount : 2000;
            captures.Add(Capture(bits?.Cells ?? new(Bytes(9000), 72000), track, side, cell));
        }

        AppleFlux.ReadDiskII(captures).Should().BeNull();
        RecordedDisk35 read = AppleFlux.ReadDisk35(captures) ?? throw new AssertFailedException("It does not read.");
        read.Sides.Should().Be(sides);
        read.IsMoof.Should().Be(isMacintosh);
        (RecordedSectors35 expected, RecordedSectors35 found) = (RecordedSectors35.Read(disk), RecordedSectors35.Read(read));
        found.Unread().Should().BeEmpty();
        found.Data.Should().Equal(expected.Data);
        found.Tags.Should().Equal(expected.Tags);
        for (int track = 0; track < 80; track += 13)
        {
            IsSameTurn(read.Track(track, sides - 1)?.Cells, disk.Track(track, sides - 1)?.Cells).Should().BeTrue($"track {track}");
        }
    }

    /// <summary>
    ///  Captures that do not start at the index, whose image can't say how long a turn is, read from a drive of 360 rpm and from one of
    ///  300 with Apple's 3½-inch disks. What is not in the disk is listed.
    /// </summary>
    [TestMethod]
    public void FindsTheDrivesSpeed()
    {
        byte[] image = Image(16);
        WozDisk disk = Disk(image);
        List<string> leftOut = [];
        // Of a track with any number of captures, only so many are looked at.
        int taken = 0;
        FluxCapture none = Capture(disk.Track(0), cylinder: 0, side: 0, 4000) with { Intervals = Take };
        AppleFlux.ReadDiskII(Enumerable.Repeat(none, 1000)).Should().BeNull();
        taken.Should().BeInRange(1, 100);

        FluxCapture unwritten = Capture(disk.Track(0), cylinder: 35, side: 0, 4000) with { Intervals = Noise };
        WozDisk read = AppleFlux.ReadDiskII(
            Enumerable.Range(0, 35)
                .Select(track => Capture(disk.Track(track * 4), track, side: 0, 4000 / 1.2))
                .Append(unwritten)
                .Append(Capture(disk.Track(0), 0, side: 1, 4000))
                .Select(Uncued),
            leftOut) ?? throw new AssertFailedException("It does not read.");

        SectorDiskReader.Decode(read, proDosOrder: false).Bytes[..image.Length].Should().Equal(image);
        for (int track = 0; track < 35; track++)
        {
            (read.Track(track * 4)?.BitCount).Should().Be(disk.Track(track * 4)?.BitCount);
        }

        leftOut.Should().HaveCount(2);
        leftOut[0].Should().StartWith("Side 1 of the disk");
        leftOut[1].Should().StartWith("Side 0 of tracks 35,");

        RecordedDisk35 large = Recorded(sides: 1, isMacintosh: true);
        RecordedDisk35 found = AppleFlux.ReadDisk35(Enumerable.Range(0, 80).Select(track =>
        {
            RecordedTrack35 bits = large.Track(track, 0) ?? throw new AssertFailedException("No track.");
            return Uncued(Capture(bits.Cells, track, side: 0, 200e6 / bits.Cells.BitCount));
        })) ?? throw new AssertFailedException("It does not read.");

        RecordedSectors35.Read(found).Data.Should().Equal(Bytes(800 * 512));

        int[] Take()
        {
            taken++;
            return [];
        }

        static FluxCapture Uncued(FluxCapture capture) => capture with { RevolutionTicks = null, IndexTicks = [] };
        static int[] Noise() => [.. Bytes(150_000, seed: 9).Select(value => 160 * (1 + (value & 3)))];
    }

    /// <summary>
    ///  A 400K disk that was an 800K one still has its old sectors on side 1, and is read as what side 0 says that it is.
    /// </summary>
    [TestMethod]
    public void ReadsAReformattedDisk()
    {
        (RecordedDisk35 disk, RecordedDisk35 old) = (Recorded(sides: 1, isMacintosh: true), Recorded(sides: 2, isMacintosh: true));
        RecordedDisk35 read = AppleFlux.ReadDisk35(
            Enumerable.Range(0, 160).Select(place => Capture((place % 2 == 0 ? disk : old).Track(place / 2, place % 2)?.Cells, place / 2, place % 2, 2000)))
            ?? throw new AssertFailedException("It does not read.");

        read.Sides.Should().Be(1);
        RecordedSectors35.Read(read).Data.Should().Equal(Bytes(800 * 512));
    }

    /// <summary>
    ///  An SCP image with one turn of each track of a 400K disk, and side 0 alone, reads, as a KryoFlux's streams of a Disk II's disk
    ///  do. A listing and a conversion say that the SCP's checksum doesn't match, and a listing that a stream failed.
    /// </summary>
    [TestMethod]
    public void ReadsTheOtherFormats()
    {
        RecordedDisk35 disk = Recorded(sides: 1, isMacintosh: true);
        (int, int[][])[] tracks =
        [
            .. Enumerable.Range(0, 80).Select(track => (track * 2, (int[][])[Intervals(Cells(disk.Track(track, 0)?.Cells), MfmCellTicks, 1)]))
        ];

        byte[] scp = ScpImageTests.Image(flags: 1, heads: 1, diskType: 0x24, revolutions: 1, tracks);
        AppleFlux.IsDisk35(scp, ".scp").Should().BeTrue();
        RecordedDisk35 read = AppleFlux.LoadDisk35(scp, ".scp")?.Disk ?? throw new AssertFailedException("It does not read.");
        RecordedSectors35.Read(read).Data.Should().Equal(Bytes(800 * 512));
        scp[12]++;
        MediaReading reading = MediaRecognizer.Read(scp, ".scp")[0];
        reading.Notes.Should().ContainSingle(note => note.StartsWith("The image's checksum", StringComparison.Ordinal));
        ImageConverter.Convert(scp, ".scp", reading, "po").Image.Losses.Should()
            .Contain(note => note.StartsWith("The image's checksum", StringComparison.Ordinal));

        byte[] image = Image(16);
        WozDisk small = Disk(image);
        byte[] streams = KryoFluxImageTests.Zip(Enumerable.Range(0, 35).Select(track => new KeyValuePair<string, byte[]>(
            $"track{track * 2:00}.0.raw",
            KryoFluxImageTests.Stream(Cells(small.Track(track * 4)), FmCellTicks, track == 3 ? 1u : 0))));

        reading = MediaRecognizer.Read(streams, ".zip")[0];
        reading.Format.Should().Be("KryoFlux");
        reading.Notes.Should().ContainSingle(note => note.StartsWith("The KryoFlux says", StringComparison.Ordinal));
        ImageConverter.Convert(streams, ".zip", reading, "dsk").Image.Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  A long stretch of a track without transitions keeps its length, a side with none at all is no track, and times of zero, which
    ///  a damaged image can have, leave the turn after them whole.
    /// </summary>
    [TestMethod]
    public void KeepsGaps()
    {
        List<byte> cells = Cells(Protected(seed: 1));
        cells.InsertRange(20_000, new byte[1000]);
        int[] intervals = Intervals(cells, FmCellTicks, 3);
        byte[] turn = Read(intervals, cells.Count)[0].Cells;
        turn.Should().HaveCount(cells.Count);
        Read([.. Enumerable.Repeat(cells.Count * FmCellTicks, 3)], cells.Count).Should().BeEmpty();

        int[] zeros = [.. Enumerable.Repeat(FmCellTicks, 600), .. new int[5400], .. intervals];
        for (int start = 0; start < 2000; start += 100)
        {
            Read(zeros[start..], cells.Count).Should().Contain(read => read.Repeats && read.Cells.Length == cells.Count);
        }

        static IReadOnlyList<(byte[] Cells, bool Repeats)> Read(int[] intervals, int cells) => FluxRevolution.Read(
            new(0, 0, 125, () => intervals) { RevolutionTicks = cells * FmCellTicks },
            cellNanoseconds: 4000,
            nominalRevolution: 200e6);
    }

    /// <summary>
    ///  An 800K image lists its volume, converts to its blocks, and goes in a Macintosh's drive.
    /// </summary>
    [TestMethod]
    public void AMacintoshReadsIt()
    {
        NewImageKind kind = NewImage.Kinds.Single(candidate => candidate.Id == "mac800");
        byte[] blocks = NewImage.Create(kind, ".img", "WORK");
        RecordedDisk35 disk = RecordedSectors35.Record(
            DiskCopyImage.Create("", blocks, [], DiskCopyImage.MacintoshFormat(sides: 2)),
            isMoof: true);

        byte[] a2r = A2r(disk);
        MediaReading reading = MediaRecognizer.Read(a2r, ".a2r").Should().ContainSingle().Subject;
        reading.Format.Should().Be("A2R");
        reading.Notes.Should().BeEmpty();
        reading.Volumes.Should().ContainSingle().Which.Name.Should().Be("WORK");
        FluentActions.Invoking(() => ((IEditableVolume)reading.Volumes[0]).Write("NEW", [4, 5], new(Type: null, Address: null)))
            .Should().Throw<InvalidDataException>().WithMessage("*only read*");

        RawDisk.Open(a2r, ".a2r").Sectors.Should().HaveCount(1600);
        ImageConverter.Convert(a2r, ".a2r", reading, "po").Image.Bytes.Should().Equal(blocks);

        string path = Path.Join(s_root, "disk.a2r");
        File.WriteAllBytes(path, a2r);
        Apple2gsDebugTarget.IsFloppy(path).Should().BeTrue();
        Apple2gsDebugTarget.MayBeHardDisk(path).Should().BeFalse();

        MacFloppyDrive drive = InMacintosh(new() { ["machine"] = "macplus" }, path);
        (drive.Media?.Format).Should().Be("A2R");
        drive.Medium.Should().BeOfType<RecordedDisk35>();
        MediaActions.Save(drive, []).String("reason").Should().Be("format");
    }

    /// <summary>
    ///  A 1.4 MB or 720K disk, which is in MFM as other computers' are, goes in a Macintosh's drive of high density as its blocks. One that a
    ///  sector is missing from, and another computer's disk, are refused.
    /// </summary>
    [TestMethod]
    public void AMacintoshReadsAnMfmDisk()
    {
        byte[] blocks = Bytes(2880 * 512);
        string path = Path.Join(s_root, "high.a2r");
        File.WriteAllBytes(path, Mfm(sectors: 18));
        MacFloppyDrive drive = InMacintosh(new() { ["machine"] = "macse", ["model"] = "fdhd" }, path);
        (drive.Media?.Format).Should().Be("A2R");
        drive.Medium.Should().BeOfType<Disk35Disk>().Which.ToImage().Should().Equal(blocks);
        (AppleFlux.LoadMacintosh(Mfm(sectors: 9), ".a2r")?.Disk).Should().BeOfType<Disk35Disk>()
            .Which.ToImage().Should().Equal(blocks[..(1440 * 512)]);

        FluentActions.Invoking(() => AppleFlux.LoadMacintosh(Mfm(sectors: 18, lost: 7), ".a2r"))
            .Should().Throw<InvalidDataException>().WithMessage("Not all of the disk reads*: 1 of its*");

        FluentActions.Invoking(() => AppleFlux.LoadMacintosh(Mfm(sectors: 18, spoiled: 9), ".a2r"))
            .Should().Throw<InvalidDataException>().WithMessage("Not all of the disk reads*: 1 of its*");

        FluentActions.Invoking(() => AppleFlux.LoadMacintosh(Mfm(sectors: 10), ".a2r"))
            .Should().Throw<InvalidDataException>().WithMessage("No Macintosh disk's*");

        // Tracks of 512-byte sectors, whose cells take a microsecond.
        byte[] Mfm(int sectors, int? lost = null, int? spoiled = null) => Version2(
            Disk35,
            [
                .. Enumerable.Range(0, 160)
                    .Select(place => (place, Intervals(MfmTrack(Track(place, sectors, lost, spoiled)), MfmCellTicks / 2, revolutions: 2), 2))
            ]);

        IEnumerable<(byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError)> Track(
            int place,
            int sectors,
            int? lost,
            int? spoiled)
        {
            return from sector in Enumerable.Range(0, sectors)
                   let block = (place * sectors) + sector
                   where block != lost
                   let data = blocks[(block * 512)..((block + 1) * 512)]
                   select ((byte)(place / 2), (byte)(place % 2), (byte)(sector + 1), (byte)0xFB, data, false, block == spoiled);
        }
    }

    /// <summary>
    ///  A 400K image goes in a Lisa's drive with its tags, which the Lisa's software needs, unless a sector doesn't read.
    /// </summary>
    [TestMethod]
    public void ALisaReadsIt()
    {
        RecordedDisk35 disk = Recorded(sides: 1, isMacintosh: true);
        string path = Path.Join(s_root, "lisa.a2r");
        File.WriteAllBytes(path, A2r(disk));
        disk.SetTrack(79, 0, Bytes(9000), 72000);
        string damaged = Path.Join(s_root, "damaged.a2r");
        File.WriteAllBytes(damaged, A2r(disk));
        string roms = LisaDebugTargetTests.RomFolder();
        try
        {
            JsonObject args = new() { ["romDirectory"] = roms, ["disks"] = new JsonArray(path) };
            LisaDebugTarget target = LisaDebugTarget.Launch(args);
            LisaSonyDrive drive = target.Devices.Installed.OfType<LisaSonyDrive>().Single();
            (drive.Media?.Format).Should().Be("A2R");
            DiskCopyImage inside = drive.Disk ?? throw new AssertFailedException("The drive is empty.");
            inside.Data.ToArray().Should().Equal(Bytes(800 * 512));
            inside.Tags.ToArray().Should().Equal(Bytes(800 * 12));
            JsonObject other = new() { ["path"] = damaged };
            FluentActions.Invoking(() => target.Devices.DeviceAction(drive, "insert", other))
                .Should().Throw<InvalidDataException>().WithMessage("Not all of the disk reads*Track 79*");

            (drive.Media?.Label).Should().Be(path);
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  A Macintosh's 1.4 MB disk, whose tracks are a PC's, lists its files from an image of tracks, and takes changes.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(".dmk")]
    [DataRow(".imd")]
    [DataRow(".hfe")]
    public void AMacintoshDiskOfAPcsTracksReads(string extension)
    {
        byte[] blocks = NewImage.Create(NewImage.Kinds.Single(each => each.Id == "mac1440"), ".img", "WORK");
        byte[] image = DmkFormat.Write(new StGeometry(80, 2, 18).Read(blocks));
        if (extension != ".dmk")
        {
            image = ImageConverter.Convert(image, ".dmk", MediaRecognizer.Read(image, ".dmk")[0], extension).Image.Bytes;
        }

        IEditableVolume volume = (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes.Should().ContainSingle().Subject;
        (volume.FileSystem, volume.Name).Should().Be(("HFS", "WORK"));
        image = volume.Write("PICTURE", Bytes(5000));
        MediaRecognizer.Read(image, extension)[0].Volumes[0].Read("PICTURE").Should().Equal(Bytes(5000));
    }

    /// <summary>
    ///  A Macintosh's disk of a PC's tracks that is missing some says which, and is only read.
    /// </summary>
    [TestMethod]
    public void AMacintoshDiskWithoutATrackIsOnlyRead()
    {
        byte[] blocks = NewImage.Create(NewImage.Kinds.Single(each => each.Id == "mac1440"), ".img", "WORK");
        StGeometry geometry = new(79, 2, 18);
        MediaReading reading = MediaRecognizer.Read(DmkFormat.Write(geometry.Read(blocks.AsSpan(0, 79 * 2 * 18 * 512))), ".dmk")[0];
        reading.Notes.Should().Contain("Track 79, side 1 is missing sectors, which read as zeros. The disk is only read.");
        IEditableVolume volume = (IEditableVolume)reading.Volumes.Should().ContainSingle().Subject;
        Action write = () => volume.Write("PICTURE", Bytes(5000));
        write.Should().Throw<InvalidDataException>().WithMessage("The disk is missing sectors, so it is only read.");
    }

    /// <summary>
    ///  A capture opened in Retrocore Desktop starts a machine whose drive takes a disk of its size.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="isHighDensity">Whether it is a 1.4 MB disk.</param>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("prodos", false, "apple2gs")]
    [DataRow("mac800", false, "macplus")]
    [DataRow("mac1440", true, "macsefdhd")]
    public void ItStartsAMachineThatReadsIt(string kind, bool isHighDensity, string machine)
    {
        NewImageKind made = NewImage.Kinds.Single(candidate => candidate.Id == kind);
        string extension = kind == "prodos" ? ".woz" : ".moof";
        RecordedDisk35 disk = RecordedDisk35.Load(NewImage.Create(made, extension, "WORK", kind == "prodos" ? 800 : null));
        int cellTicks = isHighDensity ? MfmCellTicks / 2 : MfmCellTicks;

        // The second capture is without a track near the disk's end, and the third without its last three cylinders.
        foreach (int[] leftOut in (int[][])[[], [150], [154, 155, 156, 157, 158, 159]])
        {
            string path = Path.Join(s_root, $"{kind}{leftOut.Length}.a2r");
            File.WriteAllBytes(path, A2r(disk, cellTicks, leftOut));
            (StartFile.Best(path)?.Machine.Id).Should().Be(machine, $"{leftOut.Length} tracks are left out");
        }

        string small = Path.Join(s_root, $"{kind}-starts.a2r");
        File.WriteAllBytes(small, A2r(Disk(Image(16))));
        (StartFile.Best(small)?.Machine.Id).Should().Be("apple2-iie-enhanced");
    }

    /// <summary>
    ///  An Apple IIgs puts a flux image in the drive of its disk's size.
    /// </summary>
    [TestMethod]
    public void AnAppleIIgsFindsTheDrive()
    {
        string large = Path.Join(s_root, "large.a2r");
        File.WriteAllBytes(large, A2r(Recorded(sides: 2, isMacintosh: false)));
        string small = Path.Join(s_root, "small.a2r");
        File.WriteAllBytes(small, A2r(Disk(Image(16))));
        (string Path, Type Type)[] images = [(large, typeof(DiskPort35Drive)), (small, typeof(DiskPort525Drive))];
        foreach ((string path, Type type) in images)
        {
            JsonObject args = new() { ["diskImage"] = path, ["controllers"] = false };
            Apple2gsRoms.GiveOrSkip(args, Apple2gsRomVersion.Rom01);
            using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
            IDiskDrive drive = target.Devices.Installed.OfType<IDiskDrive>().Single(drive => drive.Media is not null);
            drive.Should().BeOfType(type);
            (drive.Media?.Format).Should().Be("A2R");
        }
    }

    /// <summary>
    ///  A damaged flux image is one of the Apple IIgs's drives', which say what is wrong with it. A <c>.raw</c> file that is not a
    ///  KryoFlux's has a disk's sectors, in the order that its file system reads in.
    /// </summary>
    [TestMethod]
    public void OtherFilesAreNotFlux()
    {
        string path = Path.Join(s_root, "broken.a2r");
        File.WriteAllBytes(path, [.. "A2R2"u8, 1, 2, 3]);
        Apple2gsDebugTarget.IsFloppy(path).Should().BeTrue();
        FluentActions.Invoking(() => DiskIIImage.Load(File.ReadAllBytes(path), ".a2r")).Should().Throw<InvalidDataException>();

        byte[] volume = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "prodos"), ".po", "WORK", 140);
        SectorDiskReader.Decode(DiskIIImage.Load(volume, ".raw").Disk, proDosOrder: true).Bytes.Should().StartWith(volume);
    }

    /// <summary>
    ///  Real captures, in the cache's <c>flux-disks</c>, read the sectors of the WOZ image that was made from the same one: each
    ///  <c>.a2r</c> that has a <c>.woz</c> of its name.
    /// </summary>
    [TestMethod]
    public void RealCapturesMatchTheirWozImages()
    {
        string folder = Path.Join(ExternalTestData.Root, "flux-disks");
        string[] images =
        [
            .. (Directory.Exists(folder) ? Directory.GetFiles(folder, "*.a2r") : []).Where(image => File.Exists(Path.ChangeExtension(image, ".woz")))
        ];

        if (images.Length == 0) { Assert.Inconclusive($"There are no .a2r images with a .woz in {folder}."); }
        foreach (string image in images)
        {
            byte[] woz = File.ReadAllBytes(Path.ChangeExtension(image, ".woz"));
            (WozDisk? small, RecordedDisk35? large) = AppleFlux.Read(File.ReadAllBytes(image), "A2R");
            if (RecordedDisk35.IsImage(woz))
            {
                RecordedSectors35 expected = RecordedSectors35.Read(RecordedDisk35.Load(woz));
                RecordedSectors35 read = RecordedSectors35.Read(large ?? throw new AssertFailedException($"{image} does not read."));
                read.Count.Should().BeGreaterThanOrEqualTo(expected.Count, image);
                for (int block = 0; block < read.Found.Length; block++)
                {
                    if (!read.Found[block] || !expected.Found[block]) { continue; }
                    ReadOnlySpan<byte> data = expected.Data.AsSpan(block * 512, 512);
                    read.Data.AsSpan(block * 512, 512).SequenceEqual(data).Should().BeTrue($"{image}, block {block}");
                }

                continue;
            }

            WozDisk disk = small ?? throw new AssertFailedException($"{image} does not read.");
            foreach (Func<WozDisk, SectorImage> decode in (Func<WozDisk, SectorImage>[])
                [each => SectorDiskReader.Decode(each, proDosOrder: false), SectorDiskReader.DecodeThirteenSector])
            {
                (SectorImage expected, SectorImage found) = (decode(WozDisk.Load(woz)), decode(disk));
                found.SectorsRead.Should().Be(expected.SectorsRead, image);
                found.Bytes.Should().Equal(expected.Bytes, image);
            }
        }
    }

    // The first drive of a Macintosh with an image in it.
    private static MacFloppyDrive InMacintosh(JsonObject args, string path)
    {
        string roms = MacDebugTargetTests.RomFolder();
        try
        {
            File.WriteAllBytes(Path.Join(roms, "be06e171.rom"), new byte[MacModel.MacSEFdhd.RomSize]);
            args["romDirectory"] = roms;
            MacDebugTarget target = MacDebugTarget.Launch(args);
            MacFloppyDrive drive = target.Devices.Installed.OfType<MacFloppyDrive>().First();
            target.Devices.DeviceAction(drive, "insert", new JsonObject { ["path"] = path });
            return drive;
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    private static byte[] Bytes(int count, int seed = 3)
    {
        byte[] bytes = new byte[count];
        new Random(seed).NextBytes(bytes);
        return bytes;
    }

    // A track with no sectors that a drive's own controller could read.
    private static DiskTrack Protected(int seed) => new([0xD5, 0xBB, .. Bytes(6000, seed).Select(value => (byte)(value | 0xAA))], 6002 * 8);

    private static byte[] Image(int sectors) =>
        DosDisk.Create(new byte[3 * sectors * 256], [DosFile.Binary("PICTURE", 0x2000, Bytes(8192))], sectors);

    private static WozDisk Disk(byte[] image) => image.Length == 35 * 13 * 256
        ? SectorDiskConverter.ConvertThirteenSector(image)
        : SectorDiskConverter.Convert(image, proDosOrder: false);

    private static RecordedDisk35 Recorded(int sides, bool isMacintosh)
    {
        byte format = isMacintosh ? DiskCopyImage.MacintoshFormat(sides) : (byte)0x24;
        DiskCopyImage sectors = DiskCopyImage.Create("", Bytes(sides * 800 * 512), Bytes(sides * 800 * 12), format);
        return RecordedSectors35.Record(sectors, isMacintosh);
    }

    private static byte[] A2r(WozDisk disk) => Version2(
        Disk525,
        [.. Enumerable.Range(0, 35).Select(track => (track * 4, Intervals(Cells(disk.Track(track * 4)), FmCellTicks, 3), 3))]);

    // Of 1.4 MB disks, the cells are half as long.
    private static byte[] A2r(RecordedDisk35 disk, int cellTicks = MfmCellTicks, params int[] leftOut) => Version2(
        Disk35,
        [.. Enumerable.Range(0, 80 * disk.Sides).Select(place => place * (3 - disk.Sides)).Where(place => !leftOut.Contains(place))
            .Select(place => (place, Intervals(Cells(disk.Track(place >> 1, place & 1)?.Cells), cellTicks, 3), 3))]);

    // Three turns of a track from the index on, whose drive's speed drifts by a part in a thousand.
    private static FluxCapture Capture(DiskTrack? bits, int cylinder, int side, double cell)
    {
        List<byte> cells = Cells(bits);
        int[] intervals = Intervals(cells, cellTicks: 160, revolutions: 3);
        for (int at = 0; at < intervals.Length; at++)
        {
            intervals[at] = (int)(intervals[at] * (1 + (0.001 * Math.Sin(at / 5000.0))));
        }

        // The second index comes after the first turn's last transition and the cells without one that follow it.
        int second = intervals.Take(cells.Count(value => value != 0)).Sum() + ((cells.Count - 1 - cells.LastIndexOf(1)) * 160);
        return new(cylinder, side, cell / 160, () => intervals) { RevolutionTicks = second, IndexTicks = [0, second] };
    }

    private static List<byte> Cells(DiskTrack? bits)
    {
        if (bits is null) { throw new AssertFailedException("The disk has no such track."); }
        return [.. Enumerable.Range(0, bits.BitCount).Select(at => (byte)((bits.Bits[at >> 3] >> (7 - (at & 7))) & 1))];
    }

    // Whether two tracks are the same bits, that start at the index give or take one, as a transition is anywhere in its cell.
    private static bool IsSameTurn(DiskTrack? track, DiskTrack? other)
    {
        (List<byte> cells, List<byte> others) = (Cells(track), Cells(other));
        return cells.SequenceEqual(others)
            || cells.Skip(1).Append(cells[0]).SequenceEqual(others)
            || others.Skip(1).Append(others[0]).SequenceEqual(cells);
    }
}
