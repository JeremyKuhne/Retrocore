// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;
using static Retrocore.Tests.FluxFixtures;

namespace Retrocore.Tests;

/// <summary>
///  KryoFlux streams, built here as the "KryoFlux Stream File Documentation" 1.1 defines them.
/// </summary>
[TestClass]
public class KryoFluxImageTests
{
    // The fixtures' ticks are of 125 ns, so the sample clock that the streams give is of three times 8 MHz.
    private const int Clock = 24_000_000;
    private const int Scale = 3;

    /// <summary>
    ///  Every block of the stream buffer that has a time gives it, and the others are passed over.
    /// </summary>
    [TestMethod]
    public void ReadsEveryBlock()
    {
        byte[] stream =
        [
            .. Block(4, "name=KryoFlux DiskSystem, sck=24000000, ick=3000000\0"u8.ToArray()),
            0x0E, // Flux1
            0xFF,
            0x01, 0x23, // Flux2
            0x08, // Nop1
            0x09, 0x0D, // Nop2
            0x0A, 0x0D, 0x0D, // Nop3
            0x0C, 0x08, 0x00, // Flux3
            0x0B, 0x0B, 0x07, 0x02, // Two overflows, then Flux2
            .. Block(1, 0, 0),
            .. Block(3, 17, 0),
            0x0D, 0x0D, 0x0D, 0x0D
        ];

        KryoFluxStream read = KryoFluxStream.Read(stream);

        read.Intervals().Should().Equal(0x0E, 0xFF, 0x123, 0x800, 0x20702);
        read.TickNanoseconds.Should().BeApproximately(1e9 / Clock, 1e-9);
        read.HasFailed.Should().BeFalse();
    }

    /// <summary>
    ///  An index is as long after the transition before its position as its counter says, wherever its block is: before
    ///  the position, after it, past the last transition, or after an overflow that the transition is yet to follow.
    /// </summary>
    [TestMethod]
    public void TimesTheIndex()
    {
        byte[] stream =
        [
            .. Block(2, 1, 5, 0),
            100,
            100,
            0x0B, 100,
            .. Block(2, 3, 7, 0),
            .. Block(2, 4, 9, 0),
            .. Block(3, 4, 0)
        ];

        KryoFluxStream.Read(stream).IndexTicks.Should().Equal(105, 200 + 0x10000 + 7, 300 + 0x10000 + 9);
    }

    /// <summary>
    ///  A clock that the stream does not give is the hardware's own.
    /// </summary>
    [TestMethod]
    public void HasADefaultClock() =>
        KryoFluxStream.Read([.. Block(1, 0, 0), .. Block(3, 0, 0)]).TickNanoseconds.Should().BeApproximately(1e9 / 24_027_428.571, 1e-6);

    /// <summary>
    ///  A disk opens from any of its files, with the others beside it, and from a ZIP file of them.
    /// </summary>
    [TestMethod]
    public void ReadsADisksFiles()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-kryoflux").FullName;
        try
        {
            Dictionary<string, byte[]> files = new()
            {
                ["game00.0.raw"] = Stream(FmTrack(Sectors(0, 0, 10)), FmCellTicks),
                ["game00.1.raw"] = Stream(FmTrack(Sectors(0, 1, 10)), FmCellTicks),
                ["game01.0.RAW"] = Stream(MfmTrack(Sectors(1, 0, 18)), MfmCellTicks),
                ["other00.0.raw"] = Stream(FmTrack(Sectors(7, 0, 10)), FmCellTicks),
                ["game.raw"] = [1, 2, 3]
            };

            foreach ((string name, byte[] bytes) in files) { File.WriteAllBytes(Path.Join(folder, name), bytes); }
            FluxTrack[] expected = [new(0, 0, 10, 0, 0, 0), new(0, 1, 10, 0, 0, 0), new(1, 0, 18, 0, 0, 0)];

            foreach (string name in (string[])["game00.0.raw", "game00.1.raw", "game01.0.RAW"])
            {
                byte[] image = KryoFluxImage.ReadFile(Path.Join(folder, name));
                FluxImage.Find(image).Should().Be("KryoFlux");
                FluxImage.Decode(image, "KryoFlux").Tracks.Should().Equal(expected);
            }

            KryoFluxImage.ReadFile(Path.Join(folder, "game.raw")).Should().Equal(1, 2, 3);
            FluxImage.Decode(Zip(files.Where(file => file.Key.StartsWith("game0", StringComparison.Ordinal))), "KryoFlux").Tracks.Should().Equal(expected);
            FloppyDisk disk = FluxImage.Decode(KryoFluxImage.ReadFile(Path.Join(folder, "other00.0.raw")), "KryoFlux").Disk;
            disk.Track(0, 0)[4].Data.ToArray().Should().Equal(Filled(7, 0, 4).Data);
            disk.Track(0, 0).Select(sector => (int)sector.Sector).Should().Equal(Enumerable.Range(0, 10));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A drive takes any of a disk's files, and its disk saves only as another format.
    /// </summary>
    [TestMethod]
    public void DrivesReadIt()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-kryoflux").FullName;
        try
        {
            string path = Path.Join(folder, "track00.0.raw");
            File.WriteAllBytes(path, Stream(FmTrack(Sectors(0, 0, 10)), FmCellTicks));
            FloppyDrive drive = Trs80MachineTests.Create(new()).Drives[0];

            foreach (FloppyFamily family in Enum.GetValues<FloppyFamily>())
            {
                FloppyMedia.Insert(drive, path, family);
                drive.Media?.Format.Should().Be("KryoFlux");
                drive.Disk?.Track(0, 0).Should().HaveCount(10);
            }

            MediaActions.Save(drive, []).String("reason").Should().Be("format");
            ((Action)new ImageEdit(path, KryoFluxImage.ReadFile(path)).CheckWritable).Should().Throw<IOException>().WithMessage("*only read*");
            MediaActions.Recheck(path);
            MediaActions.Source(drive.Disk ?? throw new InvalidOperationException()).Should().NotBeNull()
                .And.Subject.As<DiskSource>().IsStale.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  In a list of files, the first of a disk's stands for it, even when that is not track 0's.
    /// </summary>
    [TestMethod]
    public void ListsADiskOnce() => KryoFluxImage.OnePerDisk(
        ["a.dsk", "b/track00.0.raw", "b/track00.1.raw", "b/TRACK01.0.RAW", "c/track00.1.raw", "c/track01.1.raw", "disk.raw", "track00.2.raw", "d/._track00.0.raw"])
        .Should().Equal("a.dsk", "b/track00.0.raw", "c/track00.1.raw", "disk.raw", "track00.2.raw", "d/._track00.0.raw");

    /// <summary>
    ///  A stream may start with flux, which its name and its end tell from another file.
    /// </summary>
    [TestMethod]
    public void ReadsAStreamThatStartsWithFlux()
    {
        KryoFluxStream.IsNamedStream([100, 100, .. Block(2, 1, 5, 0), 100, .. Block(3, 3, 0)]).Should().BeTrue();
        KryoFluxStream.IsNamedStream([100, 100, .. Block(2, 1, 5, 0), 100]).Should().BeFalse();
        KryoFluxStream.IsNamedStream([100, 0x0D, 0x0D, 0x0D, 0x0D]).Should().BeFalse();
    }

    /// <summary>
    ///  A stream that the KryoFlux says is not whole is read, with a note.
    /// </summary>
    [TestMethod]
    public void NotesAFailedRead()
    {
        byte[] stream = Stream(FmTrack(Sectors(0, 0, 10)), FmCellTicks, result: 1);

        MediaRecognizer.Read(Zip([new("track00.0.raw", stream)]), "zip").Should().ContainSingle().Which.Notes
            .Should().ContainMatch("*lost some of track 0, side 0*");
    }

    /// <summary>
    ///  Files that are no disk's streams, or are damaged, are refused with a reason.
    /// </summary>
    [TestMethod]
    public void RefusesBrokenImages()
    {
        byte[] stream = Stream(FmTrack(Sectors(0, 0, 10)), FmCellTicks);
        Refuse(stream, "*doesn't say which*");
        Refuse(Zip([new("track00.0.raw", stream[..5000])]), "track00.0.raw: *cut short*");
        byte[] endless = [.. Enumerable.Repeat((byte[])[0x07, 0xFF], 300_000).SelectMany(flux => flux), .. Block(3, 600_000, 0)];
        Refuse(Zip([new("track00.0.raw", endless)]), "track00.0.raw: *too long to be a track's*");
        Refuse(Zip([new("a00.0.raw", stream), new("b00.0.raw", stream)]), "*2 disks, a00.0.raw, b00.0.raw*");
        FluxImage.Find(Zip([new("readme.txt", stream)])).Should().BeNull();
        FluxImage.Find(Zip([new("track00.0.raw", [1, 2, 3])])).Should().BeNull();
        FluxImage.Find([.. "PK\x03\x04"u8, 1, 2, 3]).Should().BeNull();

        static void Refuse(byte[] image, string reason)
        {
            Action read = () => FluxImage.Read(image, extension: null);
            read.Should().Throw<InvalidDataException>().WithMessage(reason);
        }
    }

    /// <summary>
    ///  Real captures, in the cache's <c>flux-disks</c>, read the sectors of the sector image that KryoFlux's own
    ///  software made of the same disk: each <c>.zip</c> of streams there has an Atari ST <c>.img</c> of its name.
    /// </summary>
    [TestMethod]
    public void RealCapturesMatchTheirSectorImages()
    {
        string folder = Path.Join(ExternalTestData.Root, "flux-disks");
        string[] images =
        [
            .. (Directory.Exists(folder) ? Directory.GetFiles(folder, "*.zip") : []).Where(image => File.Exists(Path.ChangeExtension(image, ".img")))
        ];

        if (images.Length == 0) { Assert.Inconclusive($"There are no .zip images with an .img in {folder}."); }
        foreach (string image in images)
        {
            FloppyDisk disk = FluxImage.Decode(File.ReadAllBytes(image), "KryoFlux").Disk;
            foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in
                StDiskFormat.Read(File.ReadAllBytes(Path.ChangeExtension(image, ".img"))).Tracks())
            {
                foreach (FloppySector sector in sectors)
                {
                    string place = $"{Path.GetFileName(image)}, track {cylinder}, side {side}, sector {sector.Sector}";
                    FloppySector read = disk.Track(cylinder, side).Should().ContainSingle(read => read.Sector == sector.Sector, place).Subject;
                    read.CrcError.Should().BeFalse(place);
                    read.Data.SequenceEqual(sector.Data).Should().BeTrue(place);
                }
            }
        }
    }

    private static IEnumerable<(byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError)> Sectors(
        byte track,
        byte side,
        int count) => Enumerable.Range(count == 10 ? 0 : 1, count).Select(number => Filled(track, side, (byte)number));

    /// <summary>
    ///  Makes a stream of three turns of a track that start halfway to the first index, as a KryoFlux does not wait for it.
    /// </summary>
    /// <param name="cells">A turn's cells from the index on.</param>
    /// <param name="cellTicks">The ticks of 125 ns in a cell.</param>
    /// <param name="result">What the device said of the read, 0 for all well.</param>
    /// <returns>The stream.</returns>
    internal static byte[] Stream(List<byte> cells, int cellTicks, uint result = 0)
    {
        List<byte> stream = [.. Block(4, Encoding.ASCII.GetBytes($"name=KryoFlux DiskSystem, version=3.00s, sck={Clock}.0, ick=3000000.0\0"))];
        int half = cells.Count / 2;
        List<byte> turned = [.. cells[half..], .. cells[..half]];
        uint position = 0;
        long cell = 0, index = cells.Count - half, last = 0;
        for (int revolution = 0; revolution < 3; revolution++)
        {
            foreach (byte transition in turned)
            {
                if (cell == index)
                {
                    stream.AddRange(Block(2, position, (uint)((cell - last) * cellTicks * Scale), 0));
                    index += cells.Count;
                }

                cell++;
                if (transition == 0) { continue; }
                int ticks = (int)(cell - last) * cellTicks * Scale;
                last = cell;
                byte[] flux = ticks < 0x800 ? [(byte)(ticks >> 8), (byte)ticks] : [0x0C, (byte)(ticks >> 8), (byte)ticks];
                stream.AddRange(flux);
                position += (uint)flux.Length;
            }
        }

        return [.. stream, .. Block(3, position, result), 0x0D, 0x0D, 0x0D, 0x0D];
    }

    private static byte[] Block(byte type, params uint[] values)
    {
        byte[] data = new byte[values.Length * 4];
        for (int at = 0; at < values.Length; at++)
        {
            BinaryPrimitives.WriteUInt32LittleEndian(data.AsSpan(at * 4), values[at]);
        }

        return Block(type, data);
    }

    private static byte[] Block(byte type, byte[] data) => [0x0D, type, (byte)data.Length, (byte)(data.Length >> 8), .. data];

    /// <summary>
    ///  Makes a ZIP file.
    /// </summary>
    /// <param name="files">The files' names and bytes.</param>
    /// <returns>The file.</returns>
    internal static byte[] Zip(IEnumerable<KeyValuePair<string, byte[]>> files)
    {
        using MemoryStream image = new();
        using (ZipArchive archive = new(image, ZipArchiveMode.Create, leaveOpen: true))
        {
            foreach ((string name, byte[] bytes) in files)
            {
                using Stream to = archive.CreateEntry(name).Open();
                to.Write(bytes);
            }
        }

        return image.ToArray();
    }
}
