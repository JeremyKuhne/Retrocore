// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;
using static Retrocore.Tests.FluxFixtures;

namespace Retrocore.Tests;

/// <summary>
///  Flux captures of Commodore disks. The fixtures are the cells that Retrocore writes, as the times that a device would give for
///  them; the real captures come from <c>flux-disks</c> in the external cache.
/// </summary>
[TestClass]
public class CommodoreFluxTests
{
    private const int Ticks = 160;
    private const byte FromIndex = 0x01;

    /// <summary>
    ///  Each track reads in its zone, from a drive of 40 tracks or of 80, at 300 rpm or 360, which the capture can leave out.
    /// </summary>
    /// <param name="step">The drive's tracks for each of the disk's.</param>
    /// <param name="speed">How many times 300 rpm it turns.</param>
    /// <param name="isCued">Whether the capture says how long a turn is.</param>
    [TestMethod]
    [DataRow(1, 1.0, true)]
    [DataRow(1, 1.0, false)]
    [DataRow(2, 1.2, true)]
    [DataRow(2, 1.2, false)]
    public void ReadsEachZone(int step, double speed, bool isCued)
    {
        byte[] sectors = Sectors(D64Format.Size);
        CommodoreDisk disk = D64Format.Read(sectors);
        FluxCapture[] captures =
        [
            .. Enumerable.Range(0, 35 * step).Select(cylinder => Capture(disk, cylinder / step * 2, cylinder, side: 0, speed, isCued))
        ];

        CommodoreDisk read = Read(captures);
        D64Format.Write(read).Image.Should().Equal(sectors);
        read.Back.Should().BeNull();
        read.IsDirty.Should().BeFalse();
        for (int position = 0; position < 70; position += 2)
        {
            read.Zone(position).Should().Be(disk.Zone(position));
            read.BitCount(position).Should().BeInRange(disk.BitCount(position), disk.BitCount(position) + 8);
        }
    }

    /// <summary>
    ///  A disk of DOS 1 has its twentieth sectors, and one of a 1571 its second side.
    /// </summary>
    [TestMethod]
    public void ReadsTheOtherLayouts()
    {
        byte[] sectors = Sectors(D67Format.Size);
        CommodoreDisk disk = D67Format.Read(sectors);
        D67Format.Write(Read([.. Enumerable.Range(0, 35).Select(track => Capture(disk, track * 2, track))])).Image.Should().Equal(sectors);

        sectors = Sectors(D71Format.Size);
        disk = D71Format.Read(sectors);
        CommodoreDisk back = disk.TakeBack();
        CommodoreDisk read = Read(
        [
            .. Enumerable.Range(0, 70).Select(place => Capture((place & 1) == 0 ? disk : back, place & ~1, place >> 1, place & 1))
        ]);

        D71Format.Write(read).Image.Should().Equal(sectors);
    }

    /// <summary>
    ///  A protected track can be in another zone, and between two tracks. Those between tracks that read are left out, and so is what
    ///  isn't the same each turn, which is said.
    /// </summary>
    [TestMethod]
    public void KeepsProtectedTracks()
    {
        CommodoreDisk disk = D64Format.Read(Sectors(D64Format.Size));
        byte[] marks = [0xFF, 0xFF, .. Enumerable.Range(0, 7690).Select(at => (byte)(0x52 + (at * at % 5 * 8)))];
        disk.SetTrack(70, marks, marks.Length * 8, zone: 3);
        disk.SetTrack(73, marks, marks.Length * 8, zone: 3);
        FluxCapture noise = Capture(disk, 0, 40) with { Intervals = Noise };
        FluxCapture[] captures =
        [
            .. Enumerable.Range(0, 36).Select(track => Capture(disk, track * 2, track)),
            Capture(disk, 0, 0) with { QuarterTrack = 2 },
            Capture(disk, 73, 36) with { QuarterTrack = 146 },
            noise
        ];

        List<string> leftOut = [];
        CommodoreDisk read = CommodoreFlux.Read(captures, leftOut: leftOut) ?? throw new AssertFailedException("It does not read.");
        foreach (int position in (int[])[70, 73])
        {
            read.Zone(position).Should().Be(3);
            IsSameTurn(read.Track(position), marks).Should().BeTrue();
        }

        read.BitCount(1).Should().Be(0);
        read.BitCount(80).Should().Be(0);
        leftOut.Should().Equal("Side 0 of tracks 41, which read differently each turn, as one that was never written does.");

        static int[] Noise()
        {
            Random random = new(5);
            return [.. Enumerable.Range(0, 150_000).Select(_ => random.Next(100, 600))];
        }
    }

    /// <summary>
    ///  An SCP image of the type of a 1541's disk that says nothing of its heads has the half tracks where others have side 1. It is
    ///  recognized, converts to the disk's formats and goes in a drive, whose disk saves as another image.
    /// </summary>
    [TestMethod]
    public void ReadsAnScpImage()
    {
        byte[] sectors = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "commodore"), ".d64", "WORK");
        CommodoreDisk disk = D64Format.Read(sectors);
        byte[] marks = [0xFF, 0xFF, .. Enumerable.Range(0, 7000).Select(at => (byte)(0x53 + (at * at % 5 * 8)))];
        disk.SetTrack(73, marks, marks.Length * 8, zone: 1);
        byte[] image = ScpImageTests.Image(
            FromIndex,
            heads: 0,
            diskType: 0,
            revolutions: 2,
            [.. Enumerable.Range(0, 35).Select(track => track * 2).Append(73).Select(position => (position, Turns(disk, position)))]);

        CommodoreDisk read = CommodoreFlux.Read(image, "SCP") ?? throw new AssertFailedException("It does not read.");
        IsSameTurn(read.Track(73), marks).Should().BeTrue();

        MediaReading reading = MediaRecognizer.Read(image, ".scp").Should().ContainSingle().Subject;
        reading.Format.Should().Be("SCP");
        reading.Volumes.Should().ContainSingle().Which.Name.Should().Be("WORK");
        IReadOnlyList<ConvertedImage> others = ImageConverter.All(image, ".scp", reading);
        others.Select(other => other.Format).Should().Equal("G64", "D64");
        others[1].Image.Bytes.Should().Equal(sectors);
        others[1].Image.Losses.Should().Contain(lost => lost.StartsWith("The recording itself"));

        string path = Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.scp");
        try
        {
            File.WriteAllBytes(path, image);
            Cbm1541 serial = new(new Cbm1541Roms(new byte[8192], new byte[8192], "1541"), new SerialBus());
            Vic20DebugTarget.Insert(serial.Drive, path);
            CommodoreDisk inserted = serial.Drive.Disk ?? throw new AssertFailedException("The drive is empty.");
            serial.Drive.Media?.Format.Should().Be("SCP");
            D64Format.Write(inserted).Image.Should().Equal(sectors);
            (MediaActions.Source(inserted) ?? throw new AssertFailedException("The disk has no source.")).Codec.Should().BeNull();
        }
        finally
        {
            File.Delete(path);
        }

        static int[][] Turns(CommodoreDisk disk, int position)
        {
            int[] turn = Intervals(Cells(disk, position), CellTicks(disk, position, speed: 1), 1);
            return [turn, turn];
        }
    }

    /// <summary>
    ///  A protected track is found in its zone in a drive of 360 rpm, whether the image gives a turn's length, the index's times or
    ///  neither.
    /// </summary>
    /// <param name="given">Which it gives.</param>
    [TestMethod]
    [DataRow("turn")]
    [DataRow("index")]
    [DataRow("")]
    public void FindsTheZoneInAFastDrive(string given)
    {
        CommodoreDisk disk = D64Format.Read(Sectors(D64Format.Size));
        byte[] marks = [0xFF, 0xFF, .. Enumerable.Range(0, 7690).Select(at => (byte)(0x53 + (at * at % 5 * 8)))];
        disk.SetTrack(70, marks, marks.Length * 8, zone: 3);
        CommodoreDisk read = Read([.. Enumerable.Range(0, 36).Select(track => Given(Capture(disk, track * 2, track, speed: 1.2)))]);
        read.Zone(70).Should().Be(3);
        IsSameTurn(read.Track(70), marks).Should().BeTrue();

        FluxCapture Given(FluxCapture capture) => given switch
        {
            "turn" => capture with { IndexTicks = [] },
            "index" => capture with { RevolutionTicks = null },
            _ => capture with { RevolutionTicks = null, IndexTicks = [] }
        };
    }

    /// <summary>
    ///  A 4040 and a 1541 take one file of a KryoFlux's, whose others are beside it.
    /// </summary>
    [TestMethod]
    public void DrivesTakeStreams()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-commodore-flux").FullName;
        try
        {
            byte[] sectors = Sectors(D64Format.Size);
            CommodoreDisk disk = D64Format.Read(sectors);
            for (int track = 0; track < 35; track++)
            {
                byte[] stream = KryoFluxImageTests.Stream(Cells(disk, track * 2), CellTicks(disk, track * 2, speed: 1));
                File.WriteAllBytes(Path.Join(folder, $"track{track:D2}.0.raw"), stream);
            }

            Cbm1541 serial = new(new Cbm1541Roms(new byte[8192], new byte[8192], "1541"), new SerialBus());
            PetRoms roms = PetSdkModules.BuildRoms(PetModel.Pet4032, Path.Join(BasicNames.Inputs, "Pet"));
            PetMachine pet = new(roms, PetModel.Pet4032, 32);
            Cbm4040 dual = pet.AddDisk(new Cbm4040Roms(new byte[0x3000], new byte[0x400], new byte[0x800]), 8);
            string path = Path.Join(folder, "track00.0.raw");
            Vic20DebugTarget.Insert(serial.Drive, path);
            PetDebugTarget.Insert(dual.Drive1, path);
            foreach (CommodoreFloppyDrive drive in (CommodoreFloppyDrive[])[serial.Drive, dual.Drive1])
            {
                D64Format.Write(drive.Disk ?? throw new AssertFailedException("The drive is empty.")).Image.Should().Equal(sectors);
            }

            serial.Drive.Takes("D67").Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  What an image has that could be half tracks or side 1 is said to be left out when it reads as neither.
    /// </summary>
    [TestMethod]
    public void SaysWhenHalvesOrSidesDoNotRead()
    {
        CommodoreDisk disk = D64Format.Read(Sectors(D64Format.Size));
        FluxCapture[] fronts = [.. Enumerable.Range(0, 35).Select(track => Capture(disk, track * 2, track))];
        List<string> leftOut = [];
        FluxCapture empty = new(3, 1, fronts[3].TickNanoseconds, () => []);
        CommodoreFlux.Read([.. fronts, empty], mayHaveHalves: true, leftOut).Should().NotBeNull();
        leftOut.Should().Contain("Captures that are of half tracks or of side 1, the image not saying which, and that have nothing to read as either.");
    }

    /// <summary>
    ///  Any number of captures of one track of side 1 are not all looked at.
    /// </summary>
    [TestMethod]
    public void LooksAtSoManyCapturesOfSide1()
    {
        CommodoreDisk disk = D64Format.Read(Sectors(D64Format.Size));
        FluxCapture first = Capture(disk, 0, 0);
        int read = 0;
        FluxCapture back = new(0, 1, first.TickNanoseconds, () =>
        {
            read++;
            return [];
        });

        Read([first, .. Enumerable.Repeat(back, 1000)]);
        read.Should().BeInRange(1, 200);
    }

    /// <summary>
    ///  A track with more transitions than a disk can have is not one, and the disk does without it.
    /// </summary>
    [TestMethod]
    public void HostileTracksAreLeftOut()
    {
        CommodoreDisk disk = D64Format.Read(Sectors(D64Format.Size));
        FluxCapture hostile = Capture(disk, 0, 0) with
        {
            Intervals = () => [.. Enumerable.Repeat(3, 600_000)],
            RevolutionTicks = 1_600_000,
            IndexTicks = [],
            TickNanoseconds = 125
        };

        Read([hostile, .. Enumerable.Range(1, 34).Select(track => Capture(disk, track * 2, track))]).BitCount(0).Should().Be(0);
    }

    /// <summary>
    ///  Another machine's disk is not taken for a Commodore's.
    /// </summary>
    [TestMethod]
    public void OtherDisksAreNotCommodores()
    {
        byte[] track = [.. MfmTrack([Filled(0, 0, 1)])];
        int[] turn = Intervals([.. track], 80, 1);
        byte[] image = ScpImageTests.Image(FromIndex, heads: 0, diskType: 0x30, revolutions: 2, (0, [turn, turn]), (2, [turn, turn]));
        CommodoreFlux.Read(image, "SCP").Should().BeNull();
        Action load = () => CommodoreDiskCodec.LoadAny(image);
        load.Should().Throw<InvalidDataException>().WithMessage("*not of a Commodore disk*");
    }

    /// <summary>
    ///  Real captures read every sector of the D64 or G64 image that was made of the same disk: each <c>.a2r</c>, <c>.scp</c> or
    ///  <c>.zip</c> of streams that has one of its name.
    /// </summary>
    [TestMethod]
    public void RealCapturesMatchTheirImages()
    {
        string folder = Path.Join(ExternalTestData.Root, "flux-disks");
        (string Path, CommodoreDisk Disk)[] pairs =
        [
            .. (Directory.Exists(folder) ? Directory.GetFiles(folder) : [])
                .Where(file => Path.GetExtension(file) is ".a2r" or ".scp" or ".zip")
                .SelectMany(file => ((string[])[".d64", ".g64"])
                    .Select(extension => Path.ChangeExtension(file, extension))
                    .Where(File.Exists)
                    .Select(other => (file, CommodoreDiskCodec.Load(File.ReadAllBytes(other)).Disk)))
        ];

        if (pairs.Length == 0) { Assert.Inconclusive($"There are no captures with a .d64 or .g64 in {folder}."); }
        foreach ((string file, CommodoreDisk expected) in pairs)
        {
            (CommodoreDisk read, _, _) = CommodoreDiskCodec.LoadAny(File.ReadAllBytes(file));
            (byte[] image, IReadOnlyList<string> unreadable) = D64Format.Write(expected);
            (byte[] found, IReadOnlyList<string> missing) = D64Format.Write(read);
            missing.Should().BeSubsetOf(unreadable, file);
            found.Should().Equal(image, file);
        }
    }

    private static CommodoreDisk Read(FluxCapture[] captures) =>
        CommodoreFlux.Read(captures) ?? throw new AssertFailedException("It does not read.");

    private static byte[] Sectors(int size)
    {
        byte[] sectors = new byte[size];
        new Random(11).NextBytes(sectors);
        return sectors;
    }

    // Three turns of a position from the index on.
    private static FluxCapture Capture(
        CommodoreDisk disk,
        int position,
        int cylinder,
        int side = 0,
        double speed = 1,
        bool isCued = true)
    {
        List<byte> cells = Cells(disk, position);
        int[] intervals = Intervals(cells, Ticks, revolutions: 3);
        double cell = 200e6 / speed / cells.Count;
        double turn = (double)cells.Count * Ticks;
        FluxCapture capture = new(cylinder, side, cell / Ticks, () => intervals);
        return isCued ? capture with { RevolutionTicks = turn, IndexTicks = [0, turn] } : capture;
    }

    // An SCP image's ticks are 25 ns, or as many as its resolution says.
    private static int CellTicks(CommodoreDisk disk, int position, double speed) =>
        (int)Math.Round(200e6 / speed / disk.BitCount(position) / ScpImageTests.TickNanoseconds);

    private static List<byte> Cells(CommodoreDisk disk, int position) =>
        [.. Enumerable.Range(0, disk.BitCount(position)).Select(cell => disk.Read(position, cell) ? (byte)1 : (byte)0)];

    // Whether two tracks have the same bytes one after the other, wherever they start, but for the sync's length.
    private static bool IsSameTurn(ReadOnlySpan<byte> track, byte[] other)
    {
        string whole = Bits(other);
        string twice = Bits([.. track, .. track]);
        return twice.Contains(whole[16..], StringComparison.Ordinal);

        static string Bits(byte[] bytes) => string.Concat(bytes.Select(value => Convert.ToString(value, 2).PadLeft(8, '0')));
    }
}
