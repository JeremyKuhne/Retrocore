// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

// A sector to record: its ID, mark and data, and whether to spoil its CRCs.
using Sector = (byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError);

namespace Retrocore.Tests;

/// <summary>
///  Applesauce A2R flux images: the container, as the A2R 2.x and 3.x references define it, and the sectors a Western
///  Digital controller reads from the flux, as the FD1771 and FD179x data sheets define them. The flux here is built
///  from those documents, cell by cell.
/// </summary>
[TestClass]
public class A2rFormatTests
{
    // A2R 2's tick, 125 ns, makes FM's 4-microsecond cell 32 ticks and MFM's 2-microsecond cell 16.
    private const int FmCellTicks = 32;
    private const int MfmCellTicks = 16;

    /// <summary>
    ///  A single-density track of ten 256-byte sectors with the FD1771's marks reads back sector for sector, a
    ///  deleted-data mark included.
    /// </summary>
    [TestMethod]
    public void ReadsAnFmTrack()
    {
        Sector[] sectors = [.. Enumerable.Range(0, 10).Select(number => Filled(17, 0, (byte)number, mark: number == 3 ? (byte)0xFA : (byte)0xFB))];
        byte[] image = Version2(driveType: 1, (Location: 17 * 4, Intervals(FmTrack(sectors), FmCellTicks, revolutions: 2), Revolutions: 2));

        (FloppyDisk disk, IReadOnlyList<A2rTrack> tracks) = A2rFormat.Decode(image);

        tracks.Should().Equal([new A2rTrack(17, 0, Sectors: 10, CrcErrors: 0, IdCrcErrors: 0, MissingData: 0)]);
        IReadOnlyList<FloppySector> read = disk.Track(17, 0);
        read.Select(sector => sector.Sector).Should().Equal(Enumerable.Range(0, 10).Select(number => (byte)number));
        read.Should().AllSatisfy(sector => sector.DoubleDensity.Should().BeFalse());
        read[3].DataAddressMark.Should().Be(0xFA);
        read[5].Data.ToArray().Should().Equal(sectors[5].Data);
        read[5].CrcError.Should().BeFalse();
    }

    /// <summary>
    ///  A double-density track of eighteen 256-byte sectors, each mark after three <c>$A1</c>s with a missing clock,
    ///  reads back in MFM.
    /// </summary>
    [TestMethod]
    public void ReadsAnMfmTrack()
    {
        Sector[] sectors = [.. Enumerable.Range(1, 18).Select(number => Filled(2, 0, (byte)number))];
        byte[] image = Version2(driveType: 1, (Location: 8, Intervals(MfmTrack(sectors), MfmCellTicks, revolutions: 2), Revolutions: 2));

        FloppyDisk disk = A2rFormat.Read(image);

        IReadOnlyList<FloppySector> read = disk.Track(2, 0);
        read.Select(sector => sector.Sector).Should().Equal(Enumerable.Range(1, 18).Select(number => (byte)number));
        read.Should().AllSatisfy(sector => sector.DoubleDensity.Should().BeTrue());
        read[17].Data.ToArray().Should().Equal(sectors[17].Data);
    }

    /// <summary>
    ///  A track with an FM sector and an MFM sector, as a doubler's disks mix densities, gives both.
    /// </summary>
    [TestMethod]
    public void ReadsBothDensitiesOnOneTrack()
    {
        // One capture: a revolution of an FM sector, then one of an MFM sector.
        int[] fm = Intervals(FmTrack([Filled(0, 0, 1)]), FmCellTicks, revolutions: 1);
        int[] mfm = Intervals(MfmTrack([Filled(0, 0, 2)]), MfmCellTicks, revolutions: 1);
        byte[] image = Version2(driveType: 1, (0, [.. fm, .. mfm], 1));

        IReadOnlyList<FloppySector> read = A2rFormat.Read(image).Track(0, 0);

        read.Select(sector => (sector.Sector, sector.DoubleDensity)).Should().BeEquivalentTo([((byte)1, false), ((byte)2, true)]);
    }

    /// <summary>
    ///  A sector one revolution misread takes another revolution's good copy; a sector every revolution misread keeps
    ///  its data with a CRC error; an ID field no revolution read is left out and counted once, though each revolution
    ///  misread it differently.
    /// </summary>
    [TestMethod]
    public void TakesTheBestRevolution()
    {
        Sector[] good = [Filled(5, 0, 0), Filled(5, 0, 1), Filled(5, 0, 2)];
        Sector badData0 = good[0] with { DataCrcError = true };
        Sector badData1 = good[1] with { DataCrcError = true };
        Sector badId2 = good[2] with { IdCrcError = true };
        Sector[] first = [badData0, badData1, badId2];
        Sector[] second = [good[0], badData1, good[2] with { Number = 9, IdCrcError = true }];
        int[] flux = [.. Intervals(FmTrack(first), FmCellTicks, revolutions: 1), .. Intervals(FmTrack(second), FmCellTicks, revolutions: 1)];
        byte[] image = Version2(driveType: 1, (20, flux, 2));

        (FloppyDisk disk, IReadOnlyList<A2rTrack> tracks) = A2rFormat.Decode(image);

        tracks.Should().Equal([new A2rTrack(5, 0, Sectors: 2, CrcErrors: 1, IdCrcErrors: 1, MissingData: 0)]);
        IReadOnlyList<FloppySector> read = disk.Track(5, 0);
        read[0].CrcError.Should().BeFalse("the second revolution read it");
        read[1].CrcError.Should().BeTrue("no revolution read it");
        read[1].Data.ToArray().Should().Equal(good[1].Data, "the data is kept, as the controller reads it");
    }

    /// <summary>
    ///  A drive running 3% slow, with each transition up to 10% off, still reads: the data separator follows the
    ///  speed.
    /// </summary>
    [TestMethod]
    public void FollowsSpeedAndJitter()
    {
        Sector[] sectors = [.. Enumerable.Range(0, 10).Select(number => Filled(1, 0, (byte)number))];
        Random random = new(1771);
        int[] flux = [.. Intervals(FmTrack(sectors), FmCellTicks, revolutions: 2)
            .Select(ticks => (int)Math.Round(ticks * 1.03 * (1 + ((random.NextDouble() - 0.5) * 0.2))))];

        (_, IReadOnlyList<A2rTrack> tracks) = A2rFormat.Decode(Version2(driveType: 1, (4, flux, 2)));

        tracks.Should().Equal([new A2rTrack(1, 0, Sectors: 10, CrcErrors: 0, IdCrcErrors: 0, MissingData: 0)]);
    }

    /// <summary>
    ///  Only whole tracks of a quarter-stepped drive are read; captures between tracks are skipped.
    /// </summary>
    [TestMethod]
    public void SkipsQuarterTracks()
    {
        int[] flux = Intervals(FmTrack([Filled(3, 0, 0)]), FmCellTicks, revolutions: 1);
        FloppyDisk disk = A2rFormat.Read(Version2(driveType: 1, (12, flux, 1), (13, flux, 1), (14, flux, 1)));

        disk.Tracks().Select(track => (track.Cylinder, track.Side, track.Sectors.Count)).Should().Equal([(3, 0, 1)]);
    }

    /// <summary>
    ///  Version 3 gives an RWCP chunk its tick and each capture its index times; a double-sided drive's location is
    ///  the track times two plus the side; a solved track reads as well, a sector across its loop included.
    /// </summary>
    [TestMethod]
    public void ReadsVersion3()
    {
        // 62.5 ns ticks: FM's 4-microsecond cell is 64.
        int[] side0 = Intervals(FmTrack([Filled(7, 0, 1)]), 64, revolutions: 2);
        int[] side1 = Intervals(MfmTrack([Filled(7, 1, 1)]), 32, revolutions: 2);
        // The solved track starts partway through its sector's data field, so the field crosses the loop's seam.
        List<byte> track = FmTrack([Filled(8, 0, 4)]);
        int seam = 200 * 16;
        int[] solved = Intervals([.. track[seam..], .. track[..seam]], 64, revolutions: 1);
        byte[] image = Version3(driveType: 4, tickPicoseconds: 62_500, [(14, side0), (15, side1)], [(16, solved)]);

        A2rImage a2r = A2rImage.Read(image);
        a2r.Version.Should().Be(3);
        a2r.Captures.Select(capture => capture.Type).Should().Equal([A2rCaptureType.ExtendedTiming, A2rCaptureType.ExtendedTiming, A2rCaptureType.Solved]);
        a2r.Captures[0].IndexTicks.Should().NotBeEmpty();
        a2r.Metadata["title"].Should().Be("Test");

        FloppyDisk disk = A2rFormat.Read(image);
        disk.Tracks().Select(track => (track.Cylinder, track.Side, track.Sectors.Count, track.Sectors[0].Sector, track.Sectors[0].DoubleDensity))
            .Should().Equal([(7, 0, 1, (byte)1, false), (7, 1, 1, (byte)1, true), (8, 0, 1, (byte)4, false)]);
    }

    /// <summary>
    ///  A version 3 capture need not start at the index: its index time, from the capture's start, puts the track's
    ///  sectors in order from the index.
    /// </summary>
    [TestMethod]
    public void OrdersSectorsFromTheIndex()
    {
        // The capture starts halfway around the track, and the index comes where the track starts.
        List<byte> track = FmTrack([.. Enumerable.Range(0, 4).Select(number => Filled(2, 0, (byte)number))]);
        int start = track.Count / 2;
        List<byte> turned = [.. track[start..], .. track[..start]];
        int[] flux = Intervals(turned, 64, revolutions: 2);
        uint index = (uint)((track.Count - start) * 64);
        byte[] image = Version3(driveType: 4, tickPicoseconds: 62_500, [(4, flux)], [], [index]);

        A2rFormat.Read(image).Track(2, 0).Select(sector => sector.Sector).Should().Equal([(byte)0, 1, 2, 3]);
    }

    /// <summary>
    ///  A solved track is one revolution, so it is one vote: a sector no revolution read with a good CRC keeps the
    ///  data a raw revolution read first, not the solved track's, on a tie.
    /// </summary>
    [TestMethod]
    public void ASolvedTrackIsOneRevolution()
    {
        Sector raw = Filled(3, 0, 1) with { DataCrcError = true };
        Sector solved = raw with { Data = [.. raw.Data.Select(value => (byte)~value)] };
        int[] rawFlux = Intervals(FmTrack([raw]), 64, revolutions: 1);
        int[] solvedFlux = Intervals(FmTrack([solved]), 64, revolutions: 1);
        byte[] image = Version3(driveType: 4, tickPicoseconds: 62_500, [(6, rawFlux)], [(6, solvedFlux)]);

        FloppySector read = A2rFormat.Read(image).Track(3, 0).Should().ContainSingle().Subject;

        read.CrcError.Should().BeTrue();
        read.Data.ToArray().Should().Equal(raw.Data);
    }

    /// <summary>
    ///  The header and chunks are checked: a bad signature, a missing INFO or a chunk past the end is refused.
    /// </summary>
    [TestMethod]
    public void RefusesBrokenImages()
    {
        byte[] good = Version2(driveType: 1, (0, Intervals(FmTrack([Filled(0, 0, 0)]), FmCellTicks, revolutions: 1), 1));
        A2rImage.IsA2r(good).Should().BeTrue();

        byte[] translated = [.. good];
        translated[5] = 0x0D;
        A2rImage.IsA2r(translated).Should().BeFalse("line endings were translated");
        FluentActions.Invoking(() => A2rImage.Read(translated)).Should().Throw<InvalidDataException>();

        byte[] cut = good[..^20];
        FluentActions.Invoking(() => A2rImage.Read(cut)).Should().Throw<InvalidDataException>();

        byte[] noInfo = [.. "A2R2"u8, 0xFF, 0x0A, 0x0D, 0x0A];
        FluentActions.Invoking(() => A2rImage.Read(noInfo)).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A TRS-80 drive takes an <c>.a2r</c> image by its extension or its signature.
    /// </summary>
    [TestMethod]
    public void Trs80DrivesReadA2r()
    {
        byte[] image = Version2(driveType: 1, (0, Intervals(FmTrack([Filled(0, 0, 0)]), FmCellTicks, revolutions: 1), 1));

        Trs80DiskImage.Read(image, ".a2r").Format.Should().Be("A2R");
        Trs80DiskImage.Read(image, ".dsk").Format.Should().Be("A2R");
        FloppyImageCodec.ForImage("A2R", image).Should().BeNull("a changed disk saves in another format");
    }

    /// <summary>
    ///  A flux image's files list as those of any other image of the disk do, and the sectors it lost are noted.
    /// </summary>
    [TestMethod]
    public void ItsVolumeLists()
    {
        FloppyDisk disk = DmkFormat.Read(MediaExplorerFixtures.Trs("DMK").Image);
        (int, int[], int)[] Tracks(bool lost) =>
        [
            .. disk.Tracks().Select(track => (
                track.Cylinder * 4,
                Intervals(
                    MfmTrack(track.Sectors.Select(sector => (Sector)(
                        sector.Track,
                        sector.Side,
                        sector.Sector,
                        sector.DataAddressMark,
                        sector.Data.ToArray(),
                        lost && sector.Sector == 17,
                        false))),
                    MfmCellTicks,
                    revolutions: 1),
                1))
        ];

        MediaReading reading = MediaRecognizer.Read(Version2(driveType: 1, Tracks(lost: false)), "a2r").Should().ContainSingle().Subject;
        reading.Format.Should().Be("A2R");
        reading.Volumes.Should().ContainSingle().Which.Read("OLD/CMD").Should().Equal("OLD"u8.ToArray());
        reading.Notes.Should().BeEmpty();
        reading = MediaRecognizer.Read(Version2(driveType: 1, Tracks(lost: true)), "a2r").Should().ContainSingle().Subject;
        reading.Notes.Should().HaveCount(40).And.Contain("Track 3, side 0, sectors: 1 with a bad checksum in the ID did not read.");
        MediaRecognizer.Read(Version2(driveType: 1), "a2r").Should().ContainSingle().Which.Format.Should().Be("A2R");
    }

    /// <summary>
    ///  A disk read from flux saves as DMK, its snapshot, with every sector, density, mark and CRC error, and reads
    ///  back the same.
    /// </summary>
    [TestMethod]
    public void SavesAsDmk()
    {
        Sector[] sectors = [Filled(0, 0, 0), Filled(0, 0, 1, mark: 0xF8) with { DataCrcError = true }];
        byte[] image = Version2(driveType: 1, (0, Intervals(FmTrack(sectors), FmCellTicks, revolutions: 2), 2));
        FloppyDisk disk = A2rFormat.Read(image);

        FloppyDisk dmk = DmkFormat.Read(disk.Snapshot().Image.Span);

        Describe(dmk).Should().Equal(Describe(disk));
        dmk.Track(0, 0)[1].CrcError.Should().BeTrue();
    }

    /// <summary>
    ///  A Model I drive takes an <c>.a2r</c> file; saving to it is refused as a format no image is written in, and
    ///  saving as DMK writes the disk there and leaves the flux image as it was.
    /// </summary>
    [TestMethod]
    public void SavesOnlyAsAnotherFormat()
    {
        byte[] image = Version2(driveType: 1, (0, Intervals(FmTrack([Filled(0, 0, 0), Filled(0, 0, 1)]), FmCellTicks, revolutions: 1), 1));
        string path = Path.Join(Path.GetTempPath(), $"retrocore-a2r-{Guid.NewGuid():N}.a2r");
        string dmk = Path.ChangeExtension(path, ".dmk");
        File.WriteAllBytes(path, image);
        try
        {
            Trs80Machine machine = Trs80MachineTests.Create(new());
            FloppyDrive drive = machine.Drives[0];
            FloppyMedia.Insert(drive, path, FloppyFamily.Trs80);
            drive.Media?.Format.Should().Be("A2R");

            MediaActions.Save(drive, []).String("reason").Should().Be("format");
            JsonObject saveAs = [];
            saveAs["path"] = dmk;
            MediaActions.Save(drive, saveAs).String("outcome").Should().Be("saved");

            Describe(DmkFormat.Read(File.ReadAllBytes(dmk))).Should().Equal(Describe(A2rFormat.Read(image)));
            File.ReadAllBytes(path).Should().Equal(image);
        }
        finally
        {
            File.Delete(path);
            File.Delete(dmk);
        }
    }

    /// <summary>
    ///  The CRC is CCITT's, preset to all ones, and an FM mark's cells are its clock and data bits interleaved.
    /// </summary>
    [TestMethod]
    public void ComputesTheControllersCrc()
    {
        // CRC-16/CCITT-FALSE of "123456789" is $29B1.
        FluxDecoder.Crc(doubleDensity: false, "123456789"u8).Should().Be(0x29B1);
        FluxDecoder.FmCells(0xC7, 0xFE).Should().Be(0xF57E, "the FM ID mark's cells");
        FluxDecoder.FmCells(0xFF, 0x00).Should().Be(0xAAAA, "a zero's clock-only cells");
    }

    // Each sector's number, mark, CRC error, density and data.
    private static List<string> Describe(FloppyDisk disk) =>
        [.. disk.Track(0, 0).Select(sector =>
            $"{sector.Sector} {sector.DataAddressMark:X2} {sector.CrcError} {sector.DoubleDensity} {Convert.ToHexString(sector.Data)}")];

    private static Sector Filled(byte track, byte side, byte number, byte mark = 0xFB) =>
        (track, side, number, mark, [.. Enumerable.Range(0, 256).Select(index => (byte)((index * 7) + number + track))], false, false);

    // FM, as the FD1771 formats a track: gaps of $FF, six $00s before each mark, an ID field and a data field, each
    // mark with clock $C7.
    private static List<byte> FmTrack(IEnumerable<Sector> sectors)
    {
        List<byte> cells = [];
        Fm(cells, 0xFF, 0xFF, 40);
        foreach (Sector sector in sectors)
        {
            Fm(cells, 0xFF, 0x00, 6);
            byte[] id = [0xFE, sector.Track, sector.Side, sector.Number, 1];
            Fm(cells, 0xC7, 0xFE, 1);
            FmBytes(cells, [.. id[1..], .. Crc(doubleDensity: false, id, sector.IdCrcError)]);
            Fm(cells, 0xFF, 0xFF, 11);
            Fm(cells, 0xFF, 0x00, 6);
            Fm(cells, 0xC7, sector.Mark, 1);
            FmBytes(cells, [.. sector.Data, .. Crc(doubleDensity: false, [sector.Mark, .. sector.Data], sector.DataCrcError)]);
            Fm(cells, 0xFF, 0xFF, 27);
        }

        Fm(cells, 0xFF, 0xFF, 60);
        return cells;
    }

    private static void FmBytes(List<byte> cells, IEnumerable<byte> bytes)
    {
        foreach (byte value in bytes) { Fm(cells, 0xFF, value, 1); }
    }

    private static void Fm(List<byte> cells, byte clock, byte data, int count)
    {
        for (int repeat = 0; repeat < count; repeat++) { Cells(cells, FluxDecoder.FmCells(clock, data)); }
    }

    // MFM, as the FD179x formats a track: gaps of $4E, twelve $00s and three $A1s with a missing clock before each
    // mark.
    private static List<byte> MfmTrack(IEnumerable<Sector> sectors)
    {
        List<byte> cells = [];
        Mfm(cells, Enumerable.Repeat((byte)0x4E, 60));
        foreach (Sector sector in sectors)
        {
            byte[] id = [0xFE, sector.Track, sector.Side, sector.Number, 1];
            MfmSync(cells);
            Mfm(cells, [.. id, .. Crc(doubleDensity: true, id, sector.IdCrcError)]);
            Mfm(cells, Enumerable.Repeat((byte)0x4E, 22));
            MfmSync(cells);
            Mfm(cells, [sector.Mark, .. sector.Data, .. Crc(doubleDensity: true, [sector.Mark, .. sector.Data], sector.DataCrcError)]);
            Mfm(cells, Enumerable.Repeat((byte)0x4E, 24));
        }

        Mfm(cells, Enumerable.Repeat((byte)0x4E, 100));
        return cells;
    }

    private static void MfmSync(List<byte> cells)
    {
        Mfm(cells, new byte[12]);
        for (int repeat = 0; repeat < 3; repeat++) { Cells(cells, 0x4489); }
    }

    // A clock between two zero data bits, none elsewhere.
    private static void Mfm(List<byte> cells, IEnumerable<byte> bytes)
    {
        foreach (byte value in bytes)
        {
            for (int bit = 7; bit >= 0; bit--)
            {
                int data = (value >> bit) & 1;
                int previous = cells.Count == 0 ? 0 : cells[^1];
                cells.Add((byte)(data == 0 && previous == 0 ? 1 : 0));
                cells.Add((byte)data);
            }
        }
    }

    private static void Cells(List<byte> cells, ushort pattern)
    {
        for (int bit = 15; bit >= 0; bit--) { cells.Add((byte)((pattern >> bit) & 1)); }
    }

    private static byte[] Crc(bool doubleDensity, byte[] field, bool spoil)
    {
        ushort crc = FluxDecoder.Crc(doubleDensity, field);
        if (spoil) { crc ^= 0x0101; }
        return [(byte)(crc >> 8), (byte)crc];
    }

    // The ticks between transitions of a track's cells, for some revolutions.
    private static int[] Intervals(List<byte> cells, int cellTicks, int revolutions)
    {
        List<int> intervals = [];
        int ticks = 0;
        for (int revolution = 0; revolution < revolutions; revolution++)
        {
            foreach (byte cell in cells)
            {
                ticks += cellTicks;
                if (cell == 0) { continue; }
                intervals.Add(ticks);
                ticks = 0;
            }
        }

        return [.. intervals];
    }

    private static long Ticks(int[] intervals) => intervals.Sum(interval => (long)interval);

    // An A2R 2 image: INFO, then STRM with each capture's location, type xtiming, length and loop point, then $FF.
    private static byte[] Version2(byte driveType, params (int Location, int[] Intervals, int Revolutions)[] captures)
    {
        List<byte> image = [.. "A2R2"u8, 0xFF, 0x0A, 0x0D, 0x0A];
        Chunk(image, "INFO", [1, .. Creator(), driveType, 0, 1]);
        List<byte> stream = [];
        foreach ((int location, int[] intervals, int revolutions) in captures)
        {
            byte[] data = Flux(intervals);
            stream.Add((byte)location);
            stream.Add(3);
            Add32(stream, (uint)data.Length);
            Add32(stream, (uint)(Ticks(intervals) / revolutions));
            stream.AddRange(data);
        }

        stream.Add(0xFF);
        Chunk(image, "STRM", stream);
        return [.. image];
    }

    // An A2R 3 image: INFO with the hard sector count, an RWCP chunk of captures each with one index time partway
    // into it, as a capture that did not start at the index has, an SLVD chunk and META.
    private static byte[] Version3(
        byte driveType,
        uint tickPicoseconds,
        (int Location, int[] Intervals)[] captures,
        (int Location, int[] Intervals)[] solved,
        uint[]? indexes = null)
    {
        List<byte> image = [.. "A2R3"u8, 0xFF, 0x0A, 0x0D, 0x0A];
        Chunk(image, "INFO", [1, .. Creator(), driveType, 0, 1, 0]);
        List<byte> raw = [1];
        Add32(raw, tickPicoseconds);
        raw.AddRange(new byte[11]);
        for (int capture = 0; capture < captures.Length; capture++)
        {
            (int location, int[] intervals) = captures[capture];
            byte[] data = Flux(intervals);
            raw.Add((byte)'C');
            raw.Add(3);
            raw.Add((byte)location);
            raw.Add((byte)(location >> 8));
            raw.Add(1);
            Add32(raw, indexes?[capture] ?? (uint)(Ticks(intervals) / 5));
            Add32(raw, (uint)data.Length);
            raw.AddRange(data);
        }

        raw.Add((byte)'X');
        Chunk(image, "RWCP", raw);

        List<byte> slvd = [2];
        Add32(slvd, tickPicoseconds);
        slvd.AddRange(new byte[11]);
        foreach ((int location, int[] intervals) in solved)
        {
            byte[] data = Flux(intervals);
            slvd.Add((byte)'T');
            slvd.Add((byte)location);
            slvd.Add((byte)(location >> 8));
            slvd.AddRange(new byte[8]);
            slvd.Add(0);
            Add32(slvd, (uint)data.Length);
            slvd.AddRange(data);
        }

        slvd.Add((byte)'X');
        Chunk(image, "SLVD", slvd);
        Chunk(image, "META", Encoding.UTF8.GetBytes("title\tTest\nside\tDisk 1, Side A\n"));
        return [.. image];
    }

    private static byte[] Creator() => Encoding.UTF8.GetBytes("Retrocore tests".PadRight(32));

    // A byte of ticks per interval, 255 adding 255 and going on.
    private static byte[] Flux(int[] intervals)
    {
        List<byte> data = [];
        foreach (int interval in intervals)
        {
            int left = interval;
            while (left >= 255)
            {
                data.Add(255);
                left -= 255;
            }

            data.Add((byte)left);
        }

        return [.. data];
    }

    private static void Chunk(List<byte> image, string id, IReadOnlyCollection<byte> data)
    {
        image.AddRange(Encoding.ASCII.GetBytes(id));
        Add32(image, (uint)data.Count);
        image.AddRange(data);
    }

    private static void Add32(List<byte> bytes, uint value)
    {
        Span<byte> buffer = stackalloc byte[4];
        BinaryPrimitives.WriteUInt32LittleEndian(buffer, value);
        bytes.AddRange(buffer.ToArray());
    }
}
