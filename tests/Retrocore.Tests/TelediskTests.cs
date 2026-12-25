// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Teledisk (TD0) images, normal and packed with Teledisk 2's advanced compression, built here so the tests need no
///  fixture, and TRSDOS-II 4.2's image from MAME's software list when it is in <c>trs80-disks</c>.
/// </summary>
[TestClass]
public sealed class TelediskTests
{
    private const byte Duplicated = 0x01;
    private const byte CrcError = 0x02;
    private const byte Deleted = 0x04;
    private const byte Skipped = 0x10;
    private const byte NoData = 0x20;

    // The header of TRSDOS-II 4.2's image and the first 93 bytes Teledisk 2.1 packed after it, and what they expand to:
    // its comment, its first track's header and its first sector's ID.
    private const string Packed =
        "74640037150205800002BCD6C68F78B19EBC9E6B439CDD783BDDFE876EE759D5B3B602E05E6FABEC"
            + "AC480437BC28D0856D1F2FDFFAAC254767E1F88C09E15C4C93427E0CCB29FDC0A01F187FE57DF2D5"
            + "351B87CDDCB9594805DE719F8B790069A38674D867470430DC";

    private const string Expanded =
        "019256005F070E15102E545253444F532049492076342E32202620545253444F532031362076342E"
            + "3120666F7220545253204D646C203136004453444420353132206279746520736563746F722C2031"
            + "2D31362C2031303A31000000000000001A0080470000170000D1";

    /// <summary>
    ///  Each sector encoding and flag reads as Teledisk recorded it, packed or not: raw data, a repeated pattern and
    ///  runs, in single and double density; deleted marks and CRC errors kept; sectors skipped or with no data left off
    ///  their track; a sector flagged as duplicated kept each time, the same data or not; and an unflagged sector read
    ///  again, over another turn, kept once.
    /// </summary>
    /// <param name="compressed">Whether the image is packed.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ReadsEachEncodingAndFlag(bool compressed)
    {
        byte[] image = Image(compressed, rate: 2, comment: null, EncodingsAndFlags());
        TelediskFormat.IsTeledisk(image).Should().BeTrue();
        Describe(TelediskFormat.Read(image)).Should().Equal(
            "0/0 0.0.1 128 FM FB ok " + Hex(Counting(128)),
            "0/0 0.0.2 128 FM F8 crc " + Hex(Filled(128, 0xE5)),
            "0/1 0.1.1 256 MFM FB ok " + Hex(Runs()),
            "0/1 0.1.1 256 MFM FB ok " + Hex(Filled(256, 0x11)),
            "0/1 0.1.5 256 MFM FB ok " + Hex(Counting(256)),
            "0/1 0.1.5 256 MFM FB ok " + Hex(Counting(256)),
            "1/0 9.0.3 512 MFM FB ok " + Hex(Pattern(512, 0x6D, 0xB6)));
    }

    /// <summary>
    ///  A header whose data rate has bit 7 set says the whole disk is single density, whatever its tracks say.
    /// </summary>
    [TestMethod]
    public void HeaderMarksAWholeDiskSingleDensity()
    {
        byte[] image = Image(compressed: false, rate: 0x82, comment: null, [Track(5, 0, Raw(5, 0, 1, Counting(256)))]);
        TelediskFormat.Read(image).Track(5, 0).Single().DoubleDensity.Should().BeFalse();
    }

    /// <summary>
    ///  The comment's date and lines read back, packed or not; an image without one has none.
    /// </summary>
    /// <param name="compressed">Whether the image is packed.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ReadsTheComment(bool compressed)
    {
        byte[] image = Image(compressed, rate: 2, comment: "First line\0Second line\0", [Track(0, 0, Raw(0, 0, 1, Counting(256)))]);
        TelediskComment comment = TelediskFormat.ReadComment(image) ?? throw new AssertFailedException("No comment.");
        comment.Created.Should().Be(new DateTime(1995, 8, 14, 21, 16, 46));
        comment.Text.Should().Be("First line\nSecond line");
        TelediskFormat.Read(image).Track(0, 0).Should().ContainSingle("the tracks follow the comment");

        TelediskFormat.ReadComment(Image(compressed, rate: 2, comment: null, [])).Should().BeNull();
    }

    /// <summary>
    ///  A damaged image is refused rather than read as a disk: a header, comment, track or sector whose CRC fails, a
    ///  truncated image, an undefined encoding, runs that overfill their sector, and Teledisk 1's compression, which is
    ///  another scheme.
    /// </summary>
    [TestMethod]
    public void RefusesDamagedImages()
    {
        byte[] good = Image(compressed: false, rate: 2, comment: "Note\0", [Track(0, 0, Raw(0, 0, 1, Counting(256)))]);
        TelediskFormat.Read(good).Track(0, 0).Should().ContainSingle();

        byte[] header = [.. good];
        header[9] ^= 1;
        TelediskFormat.IsTeledisk(header).Should().BeFalse();
        Refused(header, "header");

        // The comment starts at 12; its text at 22, the track header at 27, the sector's ID at 31 and its data at 40.
        Refused(Flip(good, 23), "comment");
        Refused(Flip(good, 28), "track header");
        Refused(Flip(good, 45), "sector data");
        Refused(good[..^10], "truncated");

        byte[] encoding = Image(compressed: false, rate: 2, comment: null, [Track(0, 0, Sector(0, 0, 1, 1, 0, Counting(256), [3, 0]))]);
        Refused(encoding, "undefined encoding");

        // Runs of 4 bytes 65 times overfill a 256-byte sector.
        byte[] overfill = Image(compressed: false, rate: 2, comment: null, [Track(0, 0, Sector(0, 0, 1, 1, 0, Counting(256), [2, 2, 65, 1, 2, 3, 4]))]);
        Refused(overfill, "overfilled runs");

        // A damaged packed image expands to other bytes, which fail their CRCs.
        byte[] packed = Image(compressed: true, rate: 2, comment: "Note\0", [Track(0, 0, Raw(0, 0, 1, Counting(256)))]);
        TelediskFormat.Read(packed).Track(0, 0).Should().ContainSingle();
        Refused(Flip(packed, packed.Length / 2), "packed");

        // A track on cylinder 255, which no disk has, even with no sectors to add.
        Refused(Image(compressed: false, rate: 2, comment: null, [Track(255, 0)]), "cylinder 255");

        byte[] old = Image(compressed: true, rate: 2, comment: null, [Track(0, 0, Raw(0, 0, 1, Counting(256)))]);
        old[4] = 15;
        Rehead(old);
        TelediskFormat.IsTeledisk(old).Should().BeTrue();
        FluentActions.Invoking(() => TelediskFormat.Read(old)).Should().Throw<InvalidDataException>().WithMessage("*1.5*");

        static void Refused(byte[] image, string because) =>
            FluentActions.Invoking(() => TelediskFormat.Read(image)).Should().Throw<InvalidDataException>(because);

        static byte[] Flip(byte[] image, int at)
        {
            byte[] flipped = [.. image];
            flipped[at] ^= 0x40;
            return flipped;
        }
    }

    /// <summary>
    ///  A TRS-80 drive finds a Teledisk image by its contents, with no extension or a <c>.dsk</c> one, and by its own
    ///  extension.
    /// </summary>
    [TestMethod]
    public void TrsDiskImageFindsTeledisk()
    {
        byte[] image = Image(compressed: true, rate: 2, comment: null, EncodingsAndFlags());
        Trs80DiskImage.Read(image, ".dsk").Format.Should().Be("TD0", "a .dsk is found by its contents");
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(image, extension: null);
        format.Should().Be("TD0");
        Describe(disk).Should().Equal(Describe(TelediskFormat.Read(image)));
        Trs80DiskImage.Read(image, ".TD0").Format.Should().Be("TD0");
        FloppyImageCodec.ForImage("TD0", image).Should().BeNull("Teledisk is read, not written");

        // The other formats are still found as themselves.
        FloppyDisk other = new();
        other.Add(0, 0, new FloppySector(0, 0, 0, Counting(256), doubleDensity: false));
        Trs80DiskImage.Read(DmkFormat.Write(other), extension: null).Format.Should().Be("DMK");
        Trs80DiskImage.Read(Jv3Format.Encode(other).Bytes, extension: null).Format.Should().Be("JV3");
        Trs80DiskImage.Read(new byte[256 * 10], extension: null).Format.Should().Be("JV1");
        Trs80DiskImage.Read(ImdFormat.Encode(other).Bytes, extension: null).Format.Should().Be("IMD");
    }

    /// <summary>
    ///  A Teledisk image in the Model II's drive saves only as another format, and as IMD keeps all of the disk.
    /// </summary>
    [TestMethod]
    public void SavesAsImd()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-teledisk").FullName;
        try
        {
            string path = Path.Join(folder, "disk.td0");
            byte[] image = Image(compressed: true, rate: 2, comment: "Saved\0", EncodingsAndFlags());
            File.WriteAllBytes(path, image);
            FloppyDrive drive = Trs80Model2RomTests.Create().Drives[0];
            FloppyMedia.Insert(drive, path, FloppyFamily.Trs80);
            (drive.Media ?? throw new AssertFailedException("No medium.")).Format.Should().Be("TD0");
            FloppyDisk disk = drive.Disk ?? throw new AssertFailedException("The drive is empty.");
            disk.Write(disk.Track(0, 1)[2], Filled(256, 0x77), 0xFB);
            MediaActions.Save(drive, []).String("reason").Should().Be("format");
            File.ReadAllBytes(path).Should().Equal(image, "the Teledisk image is not written");

            string imd = Path.Join(folder, "disk.imd");
            JsonObject saveAs = [];
            saveAs["path"] = imd;
            MediaActions.Save(drive, saveAs).String("outcome").Should().Be("saved");
            (drive.Media ?? throw new AssertFailedException("No medium.")).Format.Should().Be("IMD");
            Describe(ImdFormat.Read(File.ReadAllBytes(imd))).Should().Equal(Describe(disk));
            ImdFormat.Encode(TelediskFormat.Read(image)).IsLossless.Should().BeTrue();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  LZHUF expands Teledisk's own stream: the first 93 packed bytes of TRSDOS-II 4.2's image, from MAME's
    ///  <c>trs80m2</c> software list, are its comment, dated, its first track's header and its first sector's ID, and
    ///  the comment's CRC holds. This checks the expansion against Teledisk 2.1 itself, with no fixture.
    /// </summary>
    [TestMethod]
    public void LzhufExpandsTeledisksOwnStream()
    {
        byte[] image = Convert.FromHexString(Packed);
        byte[] expected = Convert.FromHexString(Expanded);

        TelediskFormat.IsTeledisk(image).Should().BeTrue();
        byte[] expanded = TelediskLzhuf.Expand(image.AsSpan(12));
        expanded.AsSpan(0, expected.Length).SequenceEqual(expected).Should().BeTrue();
        TelediskFormat.Crc(expected.AsSpan(2, 0x56 + 8)).Should().Be(0x9201, "the comment's CRC holds");
    }

    /// <summary>
    ///  LZHUF expands what LZHUF.C's compressor (ported here) packs, through more symbols than the Huffman tree counts
    ///  before it halves its counts and rebuilds, adding at most the few bytes the last byte's padding decodes to.
    /// </summary>
    [TestMethod]
    public void LzhufExpandsWhatItsCompressorPacks()
    {
        byte[] input = new byte[200_000];
        uint state = 0x2545F491;
        for (int index = 0; index < input.Length; index++)
        {
            state ^= state << 13;
            state ^= state >> 17;
            state ^= state << 5;

            // Sixteen letters, and every so often a run, so it has short and long matches and literals.
            input[index] = index % 997 < 120 ? input[Math.Max(0, index - 300)] : (byte)('A' + (state >> 28));
        }

        LzhufCompressor compressor = new(input);
        byte[] packed = compressor.Compress();
        compressor.Symbols.Should().BeGreaterThan(TelediskLzhuf.MostFrequent, "the tree is rebuilt");

        // The compressor's stream is pinned, so a change to its tree shows, and the round trip below catches a change to
        // the expansion's. Only ReadsTrsdosII, whose image is Tandy's and not in the repository, checks a rebuild
        // against Teledisk's own stream; LzhufExpandsTeledisksOwnStream is too short to reach one.
        Convert.ToHexString(SHA256.HashData(packed)).Should().Be("950ABA019F2D63142B6A42934EACE393ED5FCC1D7BF29EB7EDBA78D3D8D7D002");
        byte[] expanded = TelediskLzhuf.Expand(packed);
        expanded.AsSpan(0, input.Length).SequenceEqual(input).Should().BeTrue();
        expanded.Length.Should().BeLessThan(input.Length + 8);

        TelediskLzhuf.Expand([]).Should().BeEmpty();
    }

    /// <summary>
    ///  A stream may expand to as much as its limit and no more, so a damaged one stops rather than growing without end;
    ///  the limit, 16 MB, is far beyond any floppy disk's image.
    /// </summary>
    [TestMethod]
    public void LzhufStopsAtItsLimit()
    {
        byte[] packed = new LzhufCompressor([.. Enumerable.Repeat((byte)0xE5, 5000)]).Compress();
        int length = TelediskLzhuf.Expand(packed).Length;
        length.Should().BeGreaterThanOrEqualTo(5000);
        TelediskLzhuf.Expand(packed, largest: length).Should().HaveCount(length);
        FluentActions.Invoking(() => TelediskLzhuf.Expand(packed, largest: length - 1)).Should().Throw<InvalidDataException>();
        TelediskLzhuf.LargestOutput.Should().Be(16 * 1024 * 1024);
    }

    /// <summary>
    ///  TRSDOS-II 4.2 for the Model 16, from MAME's <c>trs80m2</c> software list, reads whole: its comment, 77
    ///  cylinders on 2 sides, its single-density boot track, 16 512-byte sectors on the rest, and the track that
    ///  Teledisk listed over more than one turn, with its sectors once each and the second sector 3 it found, pinned by
    ///  digest; and saves as IMD with nothing lost. MAME 0.264 and 0.289 refuse the image for that track (see
    ///  <c>docs/Trs80Model3And2.md</c>). The test is inconclusive without the image.
    /// </summary>
    [TestMethod]
    public void ReadsTrsdosII()
    {
        string path = Path.Join(ExternalTestData.Root, "trs80-disks", "M16TRSDOS42.td0");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        byte[] image = File.ReadAllBytes(path);
        image[..2].Should().Equal((byte)'t', (byte)'d');
        TelediskComment comment = TelediskFormat.ReadComment(image) ?? throw new AssertFailedException("No comment.");
        comment.Created.Should().Be(new DateTime(1995, 8, 14, 21, 16, 46));
        comment.Text.Should().Be("TRSDOS II v4.2 & TRSDOS 16 v4.1 for TRS Mdl 16\nDSDD 512 byte sector, 1-16, 10:1");

        FloppyDisk disk = TelediskFormat.Read(image);
        disk.Cylinders.Should().Be(77);
        disk.Sides.Should().Be(2);
        disk.Track(0, 0).Should().HaveCount(26);
        disk.Track(0, 0).All(sector => !sector.DoubleDensity && sector.Data.Length == 128).Should().BeTrue("the boot track is FM");
        disk.Track(72, 1).Select(sector => (int)sector.Sector).Should().Equal(1, 9, 6, 14, 3, 11, 8, 16, 5, 13, 2, 10, 7, 15, 4, 12, 3);
        disk.Track(69, 1).Should().HaveCount(15);
        disk.Tracks().Sum(track => track.Sectors.Count).Should().Be(2474);
        Digest(disk).Should().Be("8CB4DDD8A587687E0F5EA2ECCE6E7C33D93BC4D946D83727C7B00BABA7E61DA6");

        EncodedImage imd = ImdFormat.Encode(disk);
        imd.IsLossless.Should().BeTrue();
        Digest(ImdFormat.Read(imd.Bytes)).Should().Be(Digest(disk));
    }

    // Two tracks that use every encoding and flag, and one whose sector's ID names another cylinder.
    private static byte[][] EncodingsAndFlags() =>
    [
        Track(0, 0x80,
            Raw(0, 0, 1, Counting(128)),
            Sector(0, 0, 2, 0, Deleted | CrcError, Filled(128, 0xE5), [1, 64, 0, 0xE5, 0xE5])),
        Track(0, 1,
            Sector(0, 1, 1, 1, 0, Runs(), [2, 0, 3, 1, 2, 3, 1, 10, 4, 5, 3, 29, 6, 7, 8, 9, 10, 11, 12, 13, 0, 1, 10]),
            Sector(0, 1, 2, 1, Skipped, [], []),
            Sector(0, 1, 3, 1, NoData, [], []),
            Raw(0, 1, 1, Filled(256, 0x11), Duplicated),
            Raw(0, 1, 5, Counting(256)),
            Raw(0, 1, 5, Counting(256)),
            Raw(0, 1, 5, Counting(256), Duplicated)),
        Track(1, 0, Sector(9, 0, 3, 2, 0, Pattern(512, 0x6D, 0xB6), [1, 0, 1, 0x6D, 0xB6]))
    ];

    // The bytes the runs above decode to: a literal of 3, 10 of a 2-byte fragment, 29 of an 8-byte one (2 to the power
    // of its type, 3, as MAME reads it), and a literal of 1.
    private static byte[] Runs() =>
        [1, 2, 3, .. Pattern(20, 4, 5), .. Enumerable.Repeat<byte[]>([6, 7, 8, 9, 10, 11, 12, 13], 29).SelectMany(bytes => bytes), 10];

    /// <summary>
    ///  Packs a disk of 512-byte sectors, two sides and 80 cylinders in a Teledisk image.
    /// </summary>
    /// <param name="sectors">The disk's sectors in order.</param>
    /// <returns>The image.</returns>
    internal static byte[] PackedDisk(byte[] sectors)
    {
        int perTrack = sectors.Length / (512 * 160);
        return Image(compressed: true, rate: 2, comment: null,
        [
            .. Enumerable.Range(0, 160).Select(track => Track((byte)(track / 2), (byte)(track % 2),
            [
                .. Enumerable.Range(0, perTrack).Select(sector => Raw(
                    (byte)(track / 2),
                    (byte)(track % 2),
                    (byte)(sector + 1),
                    sectors.AsSpan(((track * perTrack) + sector) * 512, 512).ToArray()))
            ]))
        ]);
    }

    // An image: its header, packed or not, with a comment dated 14 August 1995 21:16:46 when it has one, then its
    // tracks and the end.
    private static byte[] Image(bool compressed, byte rate, string? comment, byte[][] tracks)
    {
        List<byte> body = [];
        if (comment is not null)
        {
            byte[] text = System.Text.Encoding.Latin1.GetBytes(comment);
            List<byte> fields = [(byte)text.Length, (byte)(text.Length >> 8), 95, 7, 14, 21, 16, 46, .. text];
            ushort crc = TelediskFormat.Crc([.. fields]);
            body.AddRange([(byte)crc, (byte)(crc >> 8), .. fields]);
        }

        foreach (byte[] track in tracks) { body.AddRange(track); }
        body.Add(0xFF);

        byte[] header = [.. compressed ? "td"u8 : "TD"u8, 0, 0, 21, rate, 5, (byte)(comment is null ? 0 : 0x80), 0, 2, 0, 0];
        byte[] image = [.. header, .. compressed ? new LzhufCompressor([.. body]).Compress() : [.. body]];
        Rehead(image);
        return image;
    }

    // Writes the header's CRC.
    private static void Rehead(byte[] image)
    {
        ushort crc = TelediskFormat.Crc(image.AsSpan(0, 10));
        image[10] = (byte)crc;
        image[11] = (byte)(crc >> 8);
    }

    // A track: its sector count, cylinder and head byte, the low byte of their CRC, and its sectors.
    private static byte[] Track(byte cylinder, byte head, params byte[][] sectors)
    {
        byte[] fields = [(byte)sectors.Length, cylinder, head];
        return [.. fields, (byte)TelediskFormat.Crc(fields), .. sectors.SelectMany(sector => sector)];
    }

    // A sector recorded raw.
    private static byte[] Raw(byte cylinder, byte head, byte number, byte[] data, byte flags = 0) =>
        Sector(cylinder, head, number, (byte)(System.Numerics.BitOperations.Log2((uint)data.Length) - 7), flags, data, [0, .. data]);

    // A sector: its ID, flags and the low byte of its data's CRC, then for one with data its block, the encoding and
    // what follows it.
    private static byte[] Sector(byte cylinder, byte head, byte number, byte sizeCode, byte flags, byte[] data, byte[] block)
    {
        byte[] id = [cylinder, head, number, sizeCode, flags, (byte)TelediskFormat.Crc(data)];
        return (flags & (Skipped | NoData)) != 0 ? id : [.. id, (byte)block.Length, (byte)(block.Length >> 8), .. block];
    }

    private static byte[] Counting(int length) => [.. Enumerable.Range(0, length).Select(value => (byte)(value * 7))];

    private static byte[] Filled(int length, byte value) => [.. Enumerable.Repeat(value, length)];

    private static byte[] Pattern(int length, byte first, byte second) =>
        [.. Enumerable.Range(0, length).Select(index => index % 2 == 0 ? first : second)];

    private static string Hex(byte[] bytes) => Convert.ToHexString(bytes);

    // Each sector by track, ID, size, density, mark, CRC status and data.
    private static List<string> Describe(FloppyDisk disk) =>
    [
        .. disk.Tracks().SelectMany(track => track.Sectors.Select(sector =>
            $"{track.Cylinder}/{track.Side} {sector.Track}.{sector.Side}.{sector.Sector} {sector.Data.Length} "
                + $"{(sector.DoubleDensity ? "MFM" : "FM")} {sector.DataAddressMark:X2} {(sector.CrcError ? "crc" : "ok")} "
                + Convert.ToHexString(sector.Data)))
    ];

    // Every sector's ID, density and data in order.
    private static string Digest(FloppyDisk disk)
    {
        using MemoryStream stream = new();
        foreach ((_, _, IReadOnlyList<FloppySector> sectors) in disk.Tracks())
        {
            foreach (FloppySector sector in sectors)
            {
                stream.Write([sector.Track, sector.Side, sector.Sector, (byte)(sector.DoubleDensity ? 1 : 0)]);
                stream.Write(sector.Data);
            }
        }

        return Convert.ToHexString(SHA256.HashData(stream.ToArray()));
    }
}
