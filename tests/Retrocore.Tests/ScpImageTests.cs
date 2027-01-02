// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;
using static Retrocore.Tests.FluxFixtures;

// A sector to record: its ID, mark and data, and whether to spoil its CRCs.
using Sector = (byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError);

namespace Retrocore.Tests;

/// <summary>
///  SuperCard Pro flux images, built here as the "SuperCard Pro Image File Specification" v2.5 defines them.
/// </summary>
[TestClass]
public class ScpImageTests
{
    // The fixtures' ticks, of 125 ns: a resolution of 25 ns and 4 more ("Byte 0x0B").
    private const byte Resolution = 4;

    /// <summary>
    ///  The length of the images' ticks.
    /// </summary>
    internal const int TickNanoseconds = 125;

    private const byte FromIndex = 0x01;
    private const byte Fast = 0x04;
    private const byte ReadWrite = 0x10;
    private const byte Extended = 0x40;
    private const int Header = 0x10 + (168 * 4);

    /// <summary>
    ///  A two-sided disk reads from its table: entry 2n is track n of side 0, and 2n + 1 of side 1.
    /// </summary>
    [TestMethod]
    public void ReadsBothSides()
    {
        byte[] image = Scp(
            revolutions: 2,
            (0, Fm(0, 0)),
            (1, Fm(0, 1)),
            (6, Mfm(3, 0)));

        (FloppyDisk disk, IReadOnlyList<FluxTrack> tracks, IReadOnlyList<string> notes) = FluxImage.Decode(image, "SCP");

        tracks.Should().Equal([new FluxTrack(0, 0, 10, 0, 0, 0), new FluxTrack(0, 1, 10, 0, 0, 0), new FluxTrack(3, 0, 18, 0, 0, 0)]);
        notes.Should().BeEmpty();
        disk.Track(0, 1)[4].Data.ToArray().Should().Equal(Filled(0, 1, 4).Data);
        disk.Track(3, 0).Should().AllSatisfy(sector => sector.DoubleDensity.Should().BeTrue());
        ScpImage.Read(image).TickNanoseconds.Should().Be(TickNanoseconds);
    }

    /// <summary>
    ///  A track's sectors are in order from the index, where a capture that has it starts.
    /// </summary>
    [TestMethod]
    public void OrdersSectorsFromTheIndex()
    {
        FloppyDisk disk = FluxImage.Decode(Scp(revolutions: 3, (0, Fm(0, 0))), "SCP").Disk;

        disk.Track(0, 0).Select(sector => (int)sector.Sector).Should().Equal(Enumerable.Range(0, 10));
    }

    /// <summary>
    ///  A field that crosses the index reads whole, both from revolutions that follow each other and from one alone.
    /// </summary>
    /// <param name="revolutions">The revolutions.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void ReadsAFieldAcrossTheIndex(int revolutions)
    {
        // The index is in the middle of the fifth sector or so, a cell after a transition. The first time of
        // the first revolution is from the index, and that of the second from the transition before it, a cell longer.
        List<byte> cells = Fm(0, 0).Cells;
        int middle = cells.Count / 2;
        while (cells[middle - 1] != 0 || cells[middle - 2] == 0) { middle++; }
        List<byte> turned = [.. cells[middle..], .. cells[..middle]];
        int[] first = Intervals(turned, FmCellTicks, 1);
        int[] next = [first[0] + FmCellTicks, .. first[1..]];
        byte[] image = Image(FromIndex, heads: 0, diskType: 0x80, revolutions, (0, revolutions == 1 ? [first] : [first, next]));

        // Every revolution takes as long.
        for (int revolution = 0; revolution < revolutions; revolution++)
        {
            BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(Header + 4 + (revolution * 12)), (uint)(turned.Count * FmCellTicks * TickNanoseconds / 25));
        }

        FloppyDisk disk = FluxImage.Decode(image, "SCP").Disk;

        disk.Track(0, 0).Select(sector => (int)sector.Sector).Should().BeEquivalentTo(Enumerable.Range(0, 10));
        disk.Track(0, 0).Should().AllSatisfy(sector => sector.CrcError.Should().BeFalse());
    }

    /// <summary>
    ///  A time of 0 adds 65536 ticks to the next, so a stretch with no transitions is as long as it was.
    /// </summary>
    [TestMethod]
    public void AddsUpLongTimes()
    {
        byte[] image = Image(FromIndex, heads: 0, diskType: 0x80, revolutions: 1, (0, [[100, (2 * 65536) + 32767, 200]]));

        ScpImage.Read(image).Captures().Should().ContainSingle().Which.Intervals().Should().Equal(100, 163839, 200);
    }

    /// <summary>
    ///  A single-sided image's odd entries are half tracks, which are not side 1.
    /// </summary>
    /// <param name="heads">The heads that the image says it has.</param>
    /// <param name="diskType">The disk's type.</param>
    /// <param name="halves">Whether its odd entries are half tracks.</param>
    [TestMethod]
    [DataRow((byte)1, (byte)0x80, true)]
    [DataRow((byte)0, (byte)0x40, true)]
    [DataRow((byte)0, (byte)0x42, false)]
    [DataRow((byte)0, (byte)0x00, false)]
    public void SkipsHalfTracks(byte heads, byte diskType, bool halves)
    {
        int[][] flux = [Intervals(Fm(0, 0).Cells, FmCellTicks, 1)];
        byte[] image = Image(FromIndex, heads, diskType, revolutions: 1, (0, flux), (1, flux));

        FluxImage.Decode(image, "SCP").Disk.Sides.Should().Be(halves ? 1 : 2);
    }

    /// <summary>
    ///  A disk recorded at 300 rpm reads from a drive that turns at 360, whose cells take 5/6 of the time.
    /// </summary>
    [TestMethod]
    public void ReadsASlowDiskInAFastDrive()
    {
        int[] flux = [.. Intervals(Mfm(1, 0).Cells, MfmCellTicks, 1).Select(ticks => (int)Math.Round(ticks / 1.2))];
        byte[] image = Image(FromIndex | Fast, heads: 0, diskType: 0x80, revolutions: 2, (2, [flux, flux]));

        FluxImage.Decode(image, "SCP").Tracks.Should().Equal([new FluxTrack(1, 0, 18, 0, 0, 0)]);
    }

    /// <summary>
    ///  A revolution that was not read from the index has only the drive's nominal duration, so that is not used.
    /// </summary>
    [TestMethod]
    public void MeasuresARevolutionWithoutTheIndex()
    {
        byte[] image = Scp(revolutions: 1, (0, Fm(0, 0)));
        image[8] = 0;
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(Header + 4), 166_666_667 / 25);

        FluxCapture capture = ScpImage.Read(image).Captures().Should().ContainSingle().Subject;
        capture.RevolutionTicks.Should().BeNull();
        capture.IndexTicks.Should().BeEmpty();
        FluxImage.Decode(image, "SCP").Tracks.Should().Equal([new FluxTrack(0, 0, 10, 0, 0, 0)]);
    }

    /// <summary>
    ///  A 40-track disk read by a drive of 80 tracks has its own track numbers, though each is at twice its number.
    /// </summary>
    [TestMethod]
    public void HalvesADoubleSteppedDisk()
    {
        // The drive's odd tracks are the edges of the disk's, which read as the one or the other.
        byte[] image = Scp(revolutions: 1, [.. Enumerable.Range(0, 10).Select(track => (track * 2, Fm((byte)(track / 2), 0)))]);

        FloppyDisk disk = FluxImage.Decode(image, "SCP").Disk;

        disk.Cylinders.Should().Be(5);
        disk.Tracks().Should().AllSatisfy(track => track.Sectors.Should().HaveCount(10).And.AllSatisfy(sector => sector.Track.Should().Be((byte)track.Cylinder)));
    }

    /// <summary>
    ///  A checksum that does not match is noted, but not one of 0, nor a writable image's, which has none.
    /// </summary>
    [TestMethod]
    public void NotesADamagedImage()
    {
        byte[] image = Scp(revolutions: 1, (0, Fm(0, 0)));
        ScpImage.Read(image).IsDamaged.Should().BeFalse();
        image[^1]++;
        ScpImage.Read(image).IsDamaged.Should().BeTrue();
        MediaRecognizer.Read(image, "scp").Should().ContainSingle().Which.Notes.Should().ContainMatch("*checksum does not match*");
        image[8] |= ReadWrite;
        ScpImage.Read(image).IsDamaged.Should().BeFalse();
        image[8] = FromIndex;
        image.AsSpan(12, 4).Clear();
        ScpImage.Read(image).IsDamaged.Should().BeFalse();
    }

    /// <summary>
    ///  An image that is another kind's, or cut short, is refused with a reason.
    /// </summary>
    [TestMethod]
    public void RefusesBrokenImages()
    {
        byte[] image = Scp(revolutions: 1, (0, Fm(0, 0)));
        Refuse(image[..^2], "*cut short*");
        Refuse(image[..100], "*not SCP*");
        Refuse(new byte[4000], "*not SCP*");
        Refuse(With(8, FromIndex | Extended), "*hard disk or a tape*");
        Refuse(With(9, 8), "*8 bits*");
        Refuse(With(5, 0), "*no revolutions*");

        // A table entry past the image, after a good one.
        Refuse(With(0x10 + 7, 0x7F), "*entry 1*");

        // Two tracks that share one's data.
        byte[] shared = With(0x10 + 4, image[0x10]);
        shared[0x10 + 5] = image[0x10 + 1];
        Refuse(shared, "*more data than it holds*");

        byte[] With(int offset, byte value)
        {
            byte[] changed = [.. image];
            changed[offset] = value;
            return changed;
        }

        static void Refuse(byte[] bytes, string reason)
        {
            Action read = () => FluxImage.Read(bytes, ".scp");
            read.Should().Throw<InvalidDataException>().WithMessage(reason);
        }
    }

    /// <summary>
    ///  Its files list as those of any other image of the disk, and it converts to the formats that hold the disk.
    /// </summary>
    [TestMethod]
    public void ListsAndConverts()
    {
        FloppyDisk disk = DmkFormat.Read(MediaExplorerFixtures.Trs("DMK").Image);
        byte[] image = Scp(
            revolutions: 1,
            [
                .. disk.Tracks().Select(track => (track.Cylinder * 2, (MfmTrack(track.Sectors.Select(sector => (Sector)(
                    sector.Track, sector.Side, sector.Sector, sector.DataAddressMark, sector.Data.ToArray(), false, false))), MfmCellTicks)))
            ]);

        MediaReading reading = MediaRecognizer.Read(image).Should().ContainSingle().Subject;

        reading.Format.Should().Be("SCP");
        reading.Notes.Should().BeEmpty();
        reading.Volumes.Should().ContainSingle().Which.Read("OLD/CMD").Should().Equal("OLD"u8.ToArray());
        ConvertedImage dmk = ImageConverter.Convert(image, "scp", reading, "dmk");
        dmk.Image.Losses.Should().ContainSingle().Which.Should().StartWith("The recording itself");
        MediaRecognizer.Read(dmk.Image.Bytes, "dmk")[0].Volumes[0].Read("OLD/CMD").Should().Equal("OLD"u8.ToArray());
        RawDisk.Open(image, "scp", reading).Sectors.Should().HaveCount(disk.Tracks().Sum(track => track.Sectors.Count));
    }

    /// <summary>
    ///  Every family's drive takes an image by its signature, whatever it is called, and saves its disk only as another
    ///  format.
    /// </summary>
    [TestMethod]
    public void DrivesReadIt()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-scp-{Guid.NewGuid():N}.scp");
        string dmk = Path.ChangeExtension(path, ".dmk");
        byte[] image = Scp(revolutions: 1, (0, Fm(0, 0)));
        File.WriteAllBytes(path, image);
        try
        {
            Trs80Machine machine = Trs80MachineTests.Create(new());
            FloppyDrive drive = machine.Drives[0];
            foreach (FloppyFamily family in Enum.GetValues<FloppyFamily>())
            {
                FloppyMedia.Insert(drive, path, family);
                drive.Media?.Format.Should().Be("SCP");
                drive.Disk?.Track(0, 0).Should().HaveCount(10);
            }

            Trs80DiskImage.Read(image, ".dsk").Format.Should().Be("SCP");
            MediaActions.Save(drive, []).String("reason").Should().Be("format");
            JsonObject saveAs = [];
            saveAs["path"] = dmk;
            MediaActions.Save(drive, saveAs).String("outcome").Should().Be("saved");
            DmkFormat.Read(File.ReadAllBytes(dmk)).Track(0, 0).Should().HaveCount(10);
            File.ReadAllBytes(path).Should().Equal(image);
        }
        finally
        {
            File.Delete(path);
            File.Delete(dmk);
        }
    }

    /// <summary>
    ///  Real captures, in <c>flux-disks</c> (<see cref="TestMedia"/>), read the sectors that another program read from the same disk:
    ///  each <c>.scp</c> there has an <c>.imd</c>, <c>.dmk</c> or Atari ST <c>.st</c> of its name.
    /// </summary>
    [TestMethod]
    public void RealCapturesMatchTheirSectorImages()
    {
        string folder = TestMedia.PathOf("flux-disks");
        (string Image, string Other)[] pairs =
        [
            .. from image in Directory.Exists(folder) ? Directory.GetFiles(folder, "*.scp") : []
               from extension in (string[])[".imd", ".dmk", ".st"]
               let other = Path.ChangeExtension(image, extension)
               where File.Exists(other)
               select (image, other)
        ];

        if (pairs.Length == 0) { Assert.Inconclusive($"There are no .scp images with sector images in {folder}."); }
        foreach ((string image, string other) in pairs)
        {
            byte[] bytes = File.ReadAllBytes(other);
            FloppyDisk expected = Path.GetExtension(other) switch
            {
                ".imd" => ImdFormat.Read(bytes),
                ".dmk" => DmkFormat.Read(bytes),
                _ => StDiskFormat.Read(bytes)
            };

            FloppyDisk disk = FluxImage.Decode(File.ReadAllBytes(image), "SCP").Disk;
            foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in expected.Tracks())
            {
                foreach (FloppySector sector in sectors.Where(sector => !sector.CrcError))
                {
                    string place = $"{Path.GetFileName(image)}, track {cylinder}, side {side}, sector {sector.Sector}";
                    disk.Track(cylinder, side)
                        .Where(read => read.Sector == sector.Sector && read.Data.SequenceEqual(sector.Data))
                        .Should().ContainSingle(place).Which.CrcError.Should().BeFalse(place);
                }
            }
        }
    }

    private static (List<byte> Cells, int Ticks) Fm(byte track, byte side) =>
        (FmTrack(Enumerable.Range(0, 10).Select(number => Filled(track, side, (byte)number))), FmCellTicks);

    private static (List<byte> Cells, int Ticks) Mfm(byte track, byte side) =>
        (MfmTrack(Enumerable.Range(1, 18).Select(number => Filled(track, side, (byte)number))), MfmCellTicks);

    /// <summary>
    ///  Makes an image of MFM tracks of 18 sectors on side 0.
    /// </summary>
    /// <param name="cylinders">The tracks.</param>
    /// <returns>The image.</returns>
    internal static byte[] MfmImage(params int[] cylinders) =>
        Scp(revolutions: 2, [.. cylinders.Select(cylinder => (cylinder * 2, Mfm((byte)cylinder, 0)))]);

    // An image of tracks at their entries, each the same in every revolution, which starts at the index.
    private static byte[] Scp(int revolutions, params (int Entry, (List<byte> Cells, int Ticks) Track)[] tracks) =>
        Image(
            FromIndex,
            heads: 0,
            diskType: 0x80,
            revolutions,
            [.. tracks.Select(track => (track.Entry, Enumerable.Repeat(Intervals(track.Track.Cells, track.Track.Ticks, 1), revolutions).ToArray()))]);

    /// <summary>
    ///  Makes an image as the specification lays it out: the header, the table of offsets, each track and its revolutions' times.
    /// </summary>
    /// <param name="flags">The header's flags.</param>
    /// <param name="heads">0 for both sides, or 1 for side 0 alone.</param>
    /// <param name="diskType">The disk's type.</param>
    /// <param name="revolutions">The revolutions of each track.</param>
    /// <param name="tracks">Each track's place in the table, and its revolutions' intervals.</param>
    /// <returns>The image.</returns>
    internal static byte[] Image(
        byte flags,
        byte heads,
        byte diskType,
        int revolutions,
        params (int Entry, int[][] Revolutions)[] tracks)
    {
        List<byte> image =
        [
            .. "SCP"u8, 0x25, diskType, (byte)revolutions, (byte)tracks[0].Entry, (byte)tracks[^1].Entry, flags, 0, heads, Resolution
        ];

        image.AddRange(new byte[Header - image.Count]);
        Dictionary<int, uint> offsets = [];
        foreach ((int entry, int[][] flux) in tracks)
        {
            offsets[entry] = (uint)image.Count;
            List<byte> data = [];
            image.AddRange([.. "TRK"u8, (byte)entry]);
            foreach (int[] revolution in flux)
            {
                int start = data.Count;
                foreach (int interval in revolution)
                {
                    for (int over = interval >> 16; over > 0; over--) { data.AddRange([0, 0]); }
                    data.AddRange([(byte)(interval >> 8), (byte)interval]);
                }

                Add32(image, (uint)(Ticks(revolution) * TickNanoseconds / 25));
                Add32(image, (uint)(data.Count - start) / 2);
                Add32(image, (uint)(4 + (revolutions * 12) + start));
            }

            image.AddRange(data);
        }

        byte[] bytes = [.. image];
        foreach ((int entry, uint offset) in offsets)
        {
            BinaryPrimitives.WriteUInt32LittleEndian(bytes.AsSpan(0x10 + (entry * 4)), offset);
        }

        uint sum = 0;
        foreach (byte value in bytes.AsSpan(0x10)) { sum += value; }
        BinaryPrimitives.WriteUInt32LittleEndian(bytes.AsSpan(12), sum);
        return bytes;
    }
}
