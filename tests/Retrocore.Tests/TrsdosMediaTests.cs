// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's TRS-80 DOS media: a <c>/CMD</c> load module, and a file added to an LDOS, TRSDOS 6 or LS-DOS disk, which
///  reads back, and which the DOS runs.
/// </summary>
[TestClass]
public sealed class TrsdosMediaTests
{
    private static string Disks => Path.Join(ExternalTestData.Root, "trs80-disks");

    /// <summary>
    ///  A load module is a name record, load records of at most 253 bytes, each with its address, and the transfer
    ///  record with the entry; it reads back as its loader reads it.
    /// </summary>
    [TestMethod]
    public void LoadModulesRecordTheirBytesAndEntry()
    {
        byte[] program = [.. Enumerable.Range(0, 300).Select(index => (byte)index)];
        byte[] module = LoadModule.Write(0x5200, program, 0x5210, "HELLO");

        module[..7].Should().Equal([0x05, 5, .. "HELLO"u8]);
        module[7..11].Should().Equal(0x01, 255, 0x00, 0x52);
        module[(11 + 253)..(11 + 253 + 4)].Should().Equal(0x01, 49, 0xFD, 0x52);
        module[^4..].Should().Equal(0x02, 2, 0x10, 0x52);
        module.Should().HaveCount(7 + 4 + 253 + 4 + 47 + 4);

        (List<(int Address, byte[] Bytes)> blocks, int entry) = LoadModule.Read(module);
        entry.Should().Be(0x5210);
        blocks.Select(block => block.Address).Should().Equal(0x5200, 0x52FD);
        blocks.SelectMany(block => block.Bytes).Should().Equal(program);

        // A loader reads a length of 0 to 2 as 256 to 258, which the writer never writes.
        LoadModule.Read([0x01, 0, 0x00, 0x30, .. new byte[254], 0x02, 2, 0x00, 0x30]).Blocks.Single().Bytes.Should().HaveCount(254);

        Action empty = () => LoadModule.Write(0x5200, [], 0x5200);
        empty.Should().Throw<ArgumentException>();
        Action past = () => LoadModule.Write(0xFFFF, [1, 2], 0xFFFF);
        past.Should().Throw<ArgumentException>();
        Action unended = () => LoadModule.Read([0x01, 3, 0x00, 0x52, 0xC9]);
        unended.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A file takes the lowest free granules, as extents that run on across cylinders and break at the directory's
    ///  cylinder and at granules in use; its entry gives its last sector's bytes, sector count, blank passwords and
    ///  extents, the HIT its hash, and the GAT its granules. It reads back, and the disk lists it.
    /// </summary>
    [TestMethod]
    public void FilesTakeGranulesExtentsAndEntries()
    {
        FloppyDisk disk = Blank();
        byte[] large = [.. Enumerable.Range(0, (20 * 6 * 256) + 10).Select(index => (byte)(index * 7))];
        LdosDisk.Add(disk, "HELLO", "CMD", [0xC9]);
        LdosDisk.Add(disk, "LARGE", "DAT", large);

        // HELLO takes cylinder 0's free granule 1. LARGE's 21 granules run from granule 2 through cylinder 6, stop at
        // the directory's cylinder 7, which the blank disk has there, and go on in cylinder 8's granules 0 and 1.
        byte[] gat = Sector(disk, 7, 0);
        gat[0..7].Should().OnlyContain(value => value == 0xFF);
        gat[7].Should().Be(0xFF, "the directory's cylinder");
        gat[8].Should().Be(0xFB, "LARGE ends in its granule 1");
        gat[9].Should().Be(0xF8);

        byte[] hit = Sector(disk, 7, 1);
        byte[] entries = Sector(disk, 7, 10);
        byte[] hello = entries[..32];
        hit[8].Should().Be(LdosDisk.Hash("HELLO   CMD"u8));
        hello[0].Should().Be(LdosDisk.InUse);
        hello[1..5].Should().Equal([0x40, 0, 1, 0], "it is not backed up, has no date and uses a byte of its last sector");
        hello[5..16].Should().Equal("HELLO   CMD"u8.ToArray());
        hello[16..22].Should().Equal(0x96, 0x42, 0x96, 0x42, 1, 0);
        hello[22..32].Should().Equal(0, 0x20, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF);

        byte[] largeEntry = Sector(disk, 7, 11)[..32];
        hit[9].Should().Be(LdosDisk.Hash("LARGE   DAT"u8));
        largeEntry[3].Should().Be(10);
        (largeEntry[20] | (largeEntry[21] << 8)).Should().Be((20 * 6) + 1);
        largeEntry[22..32].Should().Equal(0, (2 << 5) | 18, 8, 1, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF);

        LdosDisk.Read(disk, "HELLO", "CMD").Should().Equal(0xC9);
        LdosDisk.Read(disk, "LARGE", "DAT").Should().Equal(large);
        LdosDisk.Files(disk).Should().Equal("HELLO/CMD", "LARGE/DAT");

        // An empty file is an entry with no sectors and no extents.
        LdosDisk.Add(disk, "EMPTY", "", []);
        LdosDisk.Read(disk, "EMPTY", "").Should().BeEmpty();
        Sector(disk, 7, 12)[20..24].Should().Equal(0, 0, 0xFF, 0xFF);
    }

    /// <summary>
    ///  A name is the SDK's, once on the disk; a file too large for the free granules is refused, and
    ///  the disk is left as it was.
    /// </summary>
    [TestMethod]
    public void RefusesWhatItCannotHold()
    {
        FloppyDisk disk = Blank();
        LdosDisk.Add(disk, "FIRST", "CMD", [1]);
        Action again = () => LdosDisk.Add(disk, "FIRST", "CMD", [2]);
        again.Should().Throw<ArgumentException>().WithMessage("The disk already has FIRST/CMD.");
        Action lower = () => LdosDisk.Add(disk, "first", "CMD", [1]);
        lower.Should().Throw<ArgumentException>().WithMessage("'first' is not an LDOS file name*");
        Action digit = () => LdosDisk.Add(disk, "GAME", "1X", [1]);
        digit.Should().Throw<ArgumentException>().WithMessage("'1X' is not an LDOS extension*");

        byte[] before = Image(disk);
        Action huge = () => LdosDisk.Add(disk, "HUGE", "DAT", new byte[200 * 1024]);
        huge.Should().Throw<InvalidOperationException>().WithMessage("HUGE/DAT does not fit on the disk: it needs 134 granules*");
        Image(disk).Should().Equal(before);

        // Granules 0 and 2 in use on each cylinder past 0 leave pieces of one granule each after cylinder 0's two, so a
        // file of six has five extents, the last in an extension entry.
        FloppyDisk spotted = Blank();
        byte[] gat = Sector(spotted, 7, 0);
        for (int cylinder = 1; cylinder < 40; cylinder++) { gat[cylinder] = 0xFD; }
        spotted.Write(spotted.Track(7, 0).First(sector => sector.Sector == 0), gat, 0xF8);
        byte[] contents = [.. Enumerable.Range(0, 6 * 6 * 256).Select(index => (byte)(index * 11 / 7))];
        LdosDisk.Add(spotted, "SPOTTED", "DAT", contents);
        LdosDisk.Read(spotted, "SPOTTED", "DAT").Should().Equal(contents);
        byte[] hit = Sector(spotted, 7, 1);
        hit[8].Should().Be(LdosDisk.Hash("SPOTTED DAT"u8));
        hit[9].Should().Be(hit[8]);
        Sector(spotted, 7, 10)[22..32].Should().Equal(0, 0x21, 1, 0x20, 2, 0x20, 3, 0x20, 0xFE, 9);
        Sector(spotted, 7, 11)[..2].Should().Equal(0x90, 8);
        Sector(spotted, 7, 11)[22..32].Should().Equal(4, 0x20, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF);
    }

    /// <summary>
    ///  On each DOS's own disk, each <c>/CMD</c> load module's transfer record lies in the last sector its entry gives;
    ///  a file added reads back, the disk lists it, and every file the disk had reads as it did, but the directory's.
    /// </summary>
    /// <param name="image">The disk's file name, in <c>trs80-disks</c>.</param>
    [TestMethod]
    [DataRow("LDOS513.dsk")]
    [DataRow("TRSDOS60.dmk")]
    [DataRow("TRSDOS62.imd")]
    [DataRow("LSDOS63J.dsk")]
    public void AddsToEachDosDisk(string image)
    {
        FloppyDisk disk = Load(image);
        List<string> files = LdosDisk.Files(disk);
        files.Should().Contain(["BOOT/SYS", "DIR/SYS", "SYS0/SYS"]);
        Dictionary<string, byte[]> before = files.ToDictionary(file => file, file => ReadFile(disk, file));

        // Each /CMD load module on the disk, read as far as its entry's sector count and last sector's bytes say, holds its
        // transfer record, and in its last sector: the count and end are read as the DOS and its tools write them, the
        // last sector counted even when it is partial. (Some tools pad a whole last sector after the record.)
        foreach ((string file, byte[] contents) in before.Where(pair => pair.Key.EndsWith("/CMD", StringComparison.Ordinal)))
        {
            Action whole = () => LoadModule.Read(contents);
            whole.Should().NotThrow(file);
            Action shortened = () => LoadModule.Read(contents[..((contents.Length - 1) / LdosDisk.SectorSize * LdosDisk.SectorSize)]);
            shortened.Should().Throw<InvalidDataException>(file);
        }

        byte[] program = [.. Enumerable.Range(0, 600).Select(index => (byte)index)];
        LdosDisk.Add(disk, "SDKTEST", "CMD", program);
        LdosDisk.Read(disk, "SDKTEST", "CMD").Should().Equal(program);
        LdosDisk.Files(disk).Should().BeEquivalentTo([.. files, "SDKTEST/CMD"]);
        // DIR/SYS is the directory's cylinder itself, which the file's entry, HIT byte and granules change.
        foreach ((string file, byte[] contents) in before.Where(pair => pair.Key != "DIR/SYS"))
        {
            ReadFile(disk, file).Should().Equal(contents, file);
        }
    }

    /// <summary>
    ///  A program added to the DOS's disk as a load module runs when its name is typed at the DOS's prompt: under
    ///  LDOS 5.1.3 on the Model III, through the ROM's character output and back to LDOS at <c>@EXIT</c>, <c>$402D</c>;
    ///  under TRSDOS 6 and LS-DOS 6.3 on the Model 4, through the <c>@DSPLY</c> and <c>@EXIT</c> SVCs, after
    ///  <c>@HIGH$</c> gives <c>$FFFF</c>, the top of the memory the program has. The DOS shows its prompt again after
    ///  the program's line.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="image">The disk's file name, in <c>trs80-disks</c>.</param>
    /// <param name="prompt">The DOS's prompt.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk", "LDOS Ready")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS60.dmk", "TRSDOS Ready")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "TRSDOS Ready")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "LS-DOS Ready")]
    public void TheDosRunsTheProgram(Trs80Model3Variant variant, string image, string prompt)
    {
        (FloppyDisk disk, string format) = Read(image);
        byte[] message = [.. "HELLO FROM THE SDK"u8, 0x0D];
        byte[] module = variant == Trs80Model3Variant.Model3
            ? LoadModule.Write(
                0x5200,
                [
                    0x21, 0x10, 0x52,       // ld hl,Message
                    0x7E,                   // Next: ld a,(hl)
                    0xB7,                   // or a
                    0xCA, 0x2D, 0x40,       // jp z,$402D (@EXIT)
                    0xE5,                   // push hl
                    0xCD, 0x33, 0x00,       // call $0033 (the ROM's character output)
                    0xE1,                   // pop hl
                    0x23,                   // inc hl
                    0x18, 0xF3,             // jr Next
                    .. message, 0x00
                ],
                0x5200)
            : LoadModule.Write(
                0x3000,
                [
                    0x21, 0x00, 0x00,       // ld hl,0
                    0x06, 0x00,             // ld b,0
                    0x3E, 0x64, 0xEF,       // ld a,@HIGH$; rst $28
                    0x22, 0x00, 0x31,       // ld ($3100),hl
                    0x21, 0x17, 0x30,       // ld hl,Message
                    0x3E, 0x0A, 0xEF,       // ld a,@DSPLY; rst $28
                    0x21, 0x00, 0x00,       // ld hl,0
                    0x3E, 0x16, 0xEF,       // ld a,@EXIT; rst $28
                    .. message
                ],
                0x3000);

        LdosDisk.Add(disk, "HELLO", "CMD", module);
        Trs80Model3Machine machine = Trs80Model3OracleTests.Create(variant, disk, image, format);
        Trs80Model3OracleTests.Run(machine, [(15, "11/14/86\r"), (18, "\r"), (22, "HELLO\r")], finish: 30);

        int columns = machine.Bus.Video.Eighty ? 80 : 64;
        string screen = new([.. Enumerable.Range(0, columns * machine.Bus.Video.Rows).Select(cell => (char)(machine.Bus.Video.Read(cell) & 0x7F))]);
        Console.WriteLine(string.Join(Environment.NewLine, screen.Chunk(columns).Select(row => new string(row))));
        int shown = screen.IndexOf("HELLO FROM THE SDK", StringComparison.Ordinal);
        shown.Should().BeGreaterThan(0, "the program ran");
        screen.LastIndexOf(prompt, StringComparison.OrdinalIgnoreCase).Should().BeGreaterThan(shown, "the program went back to the DOS");
        if (variant == Trs80Model3Variant.Model4)
        {
            // @HIGH$, with HL 0 and B 0, gives the top of the memory a program has, which the Model 4's map frees to.
            (machine.Bus.Read(0x3100) | (machine.Bus.Read(0x3101) << 8)).Should().Be(0xFFFF, "HIGH$ is $FFFF with nothing loaded high");
        }
    }

    /// <summary>
    ///  A volume lists the files that the DOS's own <c>DIR</c> shows.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="image">The disk's file name, in <c>trs80-disks</c>.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk")]
    public void TheVolumeListsWhatDirDoes(Trs80Model3Variant variant, string image)
    {
        (FloppyDisk disk, string format) = Read(image);
        Trs80Model3Machine machine = Trs80Model3OracleTests.Create(variant, disk, image, format);
        Trs80Model3OracleTests.Run(machine, [(15, "11/14/86\r"), (18, "\r"), (22, "DIR :0\r")], finish: 34);
        int columns = machine.Bus.Video.Eighty ? 80 : 64;
        string screen = new([.. Enumerable.Range(0, columns * machine.Bus.Video.Rows).Select(cell => (char)(machine.Bus.Video.Read(cell) & 0x7F))]);
        IMediaVolume volume = MediaRecognizer.Read(File.ReadAllBytes(Path.Join(Disks, image)), Path.GetExtension(image))[0].Volumes[0];
        screen.Split(' ').Where(word => word.Length != 0 && char.IsAsciiLetter(word[0]) && word.Contains('/', StringComparison.Ordinal))
            .Should().BeEquivalentTo(volume.List().Where(file => !file.Hidden).Select(file => file.Path));

        VolumeSpace space = volume.Space ?? throw new InvalidOperationException("The disk has a table.");
        double free = space.Free * space.UnitBytes / 1024.0;
        string shown = free.ToString(variant == Trs80Model3Variant.Model3 ? "0.0 K" : "0.00K", CultureInfo.InvariantCulture);
        screen.Should().MatchRegex($"Free( space)? ?= +{shown} ");

        screen.Should().Contain(volume.Name);
    }

    private static FloppyDisk Load(string image) => Read(image).Disk;

    private static (FloppyDisk Disk, string Format) Read(string image)
    {
        string path = Path.Join(Disks, image);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        return Trs80DiskImage.Read(File.ReadAllBytes(path), Path.GetExtension(path));
    }

    private static byte[] ReadFile(FloppyDisk disk, string file)
    {
        string[] parts = file.Split('/');
        return LdosDisk.Read(disk, parts[0], parts.Length > 1 ? parts[1] : "");
    }

    // Every sector's bytes, track by track.
    private static byte[] Image(FloppyDisk disk) =>
        [.. disk.Tracks().SelectMany(track => track.Sectors).SelectMany(sector => sector.Data.ToArray())];

    private static byte[] Sector(FloppyDisk disk, int cylinder, int sector) =>
        disk.Track(cylinder, 0).First(found => found.Sector == sector).Data.ToArray();

    /// <summary>
    ///  Makes a 40-cylinder, single-sided, double-density LDOS disk of 18 sectors a track, three granules of six to a
    ///  cylinder, its directory on cylinder 7, empty but for granule 0 of cylinder 0, the boot's.
    /// </summary>
    /// <returns>The disk.</returns>
    internal static FloppyDisk Blank()
    {
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < 40; cylinder++)
        {
            List<FloppySector> sectors = [];
            for (int number = 0; number < 18; number++)
            {
                byte[] data = new byte[256];
                if (cylinder == 0 && number == 0) { data[1] = 0xFE; data[2] = 7; }
                if (cylinder == 7 && number == 0)
                {
                    data.AsSpan(0, 40).Fill(0xF8);
                    data[0] = 0xF9;
                    data[7] = 0xFF;
                    data.AsSpan(40, 0x60).Fill(0xFF);
                    data[0xCB] = 0x51;
                    data[0xCC] = 5;
                    data[0xCD] = 0x42;
                    Encoding.ASCII.GetBytes("SDKDISK 11/14/86").CopyTo(data, 0xD0);
                }

                sectors.Add(new FloppySector((byte)cylinder, 0, (byte)number, data, doubleDensity: true, cylinder == 7 ? (byte)0xF8 : (byte)0xFB));
            }

            disk.Format(cylinder, 0, sectors);
        }

        disk.MarkSaved();
        return disk;
    }
}
