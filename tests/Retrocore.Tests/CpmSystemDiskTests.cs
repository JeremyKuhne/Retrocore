// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  CP/M disks of 2K blocks and more than one extent to an entry, and the SoftCard's, the Model 4's and the Altair's
///  own CP/M disks: their records in CP/M's order, a program added to each, and the machine's CP/M running it.
/// </summary>
[TestClass]
public sealed class CpmSystemDiskTests
{
    // A CP/M program at $0100 that writes its line through the BDOS's print string and goes back to the CCP.
    private static readonly byte[] s_program =
    [
        0x11, 0x09, 0x01,       // LD DE,Message
        0x0E, 0x09,             // LD C,9
        0xCD, 0x05, 0x00,       // CALL 5
        0xC9,                   // RET
        .. "HELLO FROM THE SDK"u8, 0x0D, 0x0A, (byte)'$'
    ];

    /// <summary>
    ///  On a disk of 2K blocks whose entry holds two extents (EXM 1), a 20K file is one entry, its extent number 1 and
    ///  its record count the second 16K's; a 40K file is two, the second's extent 2. With one extent to an entry
    ///  (EXM 0), a 20K file is two entries of eight and two blocks. Each reads back.
    /// </summary>
    [TestMethod]
    public void TwoKBlocksAndExtentMasks()
    {
        byte[] small = [.. Enumerable.Range(0, 20 * 1024).Select(index => (byte)(index * 3))];
        byte[] large = [.. Enumerable.Range(0, 40 * 1024).Select(index => (byte)(index * 5))];

        byte[] model4 = Blank(CpmGeometry.Model4, 40);
        CpmDisk.Add(model4, CpmGeometry.Model4, "SMALL", "DAT", small);
        CpmDisk.Add(model4, CpmGeometry.Model4, "LARGE", "DAT", large);
        Span<byte> entries = model4.AsSpan(CpmGeometry.Model4.BlockOffset(0));
        entries[12..32].ToArray().Should().Equal([1, 0, 0, 32, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 0, 0, 0, 0, 0, 0]);
        entries[(32 + 12)..(32 + 16)].ToArray().Should().Equal(1, 0, 0, 128);
        entries[(64 + 12)..(64 + 18)].ToArray().Should().Equal(2, 0, 0, 64, 28, 29);
        CpmDisk.Read(model4, CpmGeometry.Model4, "SMALL", "DAT").Should().Equal(small);
        CpmDisk.Read(model4, CpmGeometry.Model4, "LARGE", "DAT").Should().Equal(large);

        byte[] altair = Blank(CpmGeometry.Altair, 77);
        CpmDisk.Add(altair, CpmGeometry.Altair, "SMALL", "DAT", small);
        Span<byte> altairEntries = altair.AsSpan(CpmGeometry.Altair.BlockOffset(0));
        altairEntries[12..26].ToArray().Should().Equal(0, 0, 0, 128, 2, 3, 4, 5, 6, 7, 8, 9, 0, 0);
        altairEntries[(32 + 12)..(32 + 20)].ToArray().Should().Equal(1, 0, 0, 32, 10, 11, 0, 0);
        CpmDisk.Read(altair, CpmGeometry.Altair, "SMALL", "DAT").Should().Equal(small);
    }

    /// <summary>
    ///  On each SoftCard CP/M disk, read in CP/M's order, every directory entry is CP/M's and DUMP.ASM reads as text to
    ///  its END; a program added reads back from the image, every other file reads as it did, and on a II Plus the
    ///  card's CP/M boots the disk and runs the program when its name is typed.
    /// </summary>
    /// <param name="disk">The disk image's file name, in <c>softcard-disks</c>.</param>
    [TestMethod]
    [DataRow("CPM2.2(56k).dsk")]
    [DataRow("CPM2.23(60k).dsk")]
    [DataRow("CPM_Z80SoftCard.dsk")]
    [DataRow("Softcard 16-sector disk (Microsoft 1980).dsk")]
    public void SoftCardDisksTakeAndRunAProgram(string disk)
    {
        byte[] image = Apple2CpmTests.Image(disk);
        byte[] records = CpmSectorOrder.SoftCard(image);
        Dictionary<string, byte[]> before = Files(records, CpmGeometry.SoftCard);
        Text(before["DUMP.ASM"]).TrimEnd().Should().EndWith("END");

        CpmDisk.Add(records, CpmGeometry.SoftCard, "SDKTEST", "COM", s_program);
        CpmSectorOrder.SoftCard(image, records);
        byte[] reread = CpmSectorOrder.SoftCard(image);
        CpmDisk.Read(reread, CpmGeometry.SoftCard, "SDKTEST", "COM")[..s_program.Length].Should().Equal(s_program);
        Unchanged(before, reread, CpmGeometry.SoftCard);

        Apple2Machine machine = Apple2CpmTests.Boot(image, disk, Apple2Model.IIPlus);
        Apple2CpmTests.RunUntil(machine, "A>", seconds: 20);
        Apple2CpmTests.Type(machine, "SDKTEST\r");
        Apple2CpmTests.RunUntil(machine, "HELLO FROM THE SDK", seconds: 10);
    }

    /// <summary>
    ///  A SoftCard disk's directory has 48 entries, as its BIOS says: with every one used, CP/M finds the last one's
    ///  program and runs it, and no more files fit.
    /// </summary>
    [TestMethod]
    public void SoftCardDirectoryHas48Entries()
    {
        const string Name = "CPM2.2(56k).dsk";
        byte[] image = Apple2CpmTests.Image(Name);
        byte[] records = CpmSectorOrder.SoftCard(image);
        int free = 48 - Enumerable.Range(0, 48).Count(index => records[CpmGeometry.SoftCard.BlockOffset(0) + (index * 32)] != 0xE5);
        for (int index = 1; index < free; index++)
        {
            CpmDisk.Add(records, CpmGeometry.SoftCard, $"EMPTY{index}", "", []);
        }

        CpmDisk.Add(records, CpmGeometry.SoftCard, "SDKTEST", "COM", s_program);
        records.AsSpan(CpmGeometry.SoftCard.BlockOffset(0) + (47 * 32), 12).ToArray().Should().Equal([0, .. "SDKTEST COM"u8]);
        Action add = () => CpmDisk.Add(records, CpmGeometry.SoftCard, "MORE", "", []);
        add.Should().Throw<InvalidOperationException>().WithMessage("The disk's directory has no room for MORE.");

        CpmSectorOrder.SoftCard(image, records);
        Apple2Machine machine = Apple2CpmTests.Boot(image, Name, Apple2Model.IIPlus);
        Apple2CpmTests.RunUntil(machine, "A>", seconds: 20);
        Apple2CpmTests.Type(machine, "SDKTEST\r");
        Apple2CpmTests.RunUntil(machine, "HELLO FROM THE SDK", seconds: 10);
    }

    /// <summary>
    ///  On the Model 4's CP/M disk, read in CP/M's order, every directory entry is CP/M's and DUMP.ASM reads as text to
    ///  its END; a program added reads back from the disk, every other file reads as it did, and the Model 4 boots the
    ///  disk, whose CP/M lists the program among its files at boot and runs it when its name is typed.
    /// </summary>
    [TestMethod]
    public void Model4DiskTakesAndRunsAProgram()
    {
        FloppyDisk disk = Model4Disk();
        byte[] records = CpmSectorOrder.Model4(disk);
        Dictionary<string, byte[]> before = Files(records, CpmGeometry.Model4);
        Text(before["DUMP.ASM"]).TrimEnd().Should().EndWith("END");
        before.Keys.Should().Contain(["PIP.COM", "STAT.COM", "MDM730.COM"]);

        CpmDisk.Add(records, CpmGeometry.Model4, "SDKTEST", "COM", s_program);
        CpmSectorOrder.Model4(disk, records);
        byte[] reread = CpmSectorOrder.Model4(disk);
        CpmDisk.Read(reread, CpmGeometry.Model4, "SDKTEST", "COM")[..s_program.Length].Should().Equal(s_program);
        Unchanged(before, reread, CpmGeometry.Model4);

        Trs80Model3Machine machine = Trs80Model3OracleTests.Create(Trs80Model3Variant.Model4, disk, "cpm22.dsk", "JV3");
        Trs80Model3OracleTests.Run(machine, [(25, "SDKTEST\r")], finish: 35);
        int columns = machine.Bus.Video.Eighty ? 80 : 64;
        string screen = new([.. Enumerable.Range(0, columns * machine.Bus.Video.Rows).Select(cell => (char)(machine.Bus.Video.Read(cell) & 0x7F))]);
        screen.Should().Contain("SDKTEST COM    2K", "its directory at boot lists the program");
        screen.Should().Contain("A>SDKTEST").And.Contain("HELLO FROM THE SDK");
    }

    /// <summary>
    ///  The Model 4's CP/M gets the characters that it reads with CTRL as typed or pasted.
    /// </summary>
    [TestMethod]
    public void Model4TypesTheCharactersOfControl()
    {
        Trs80Model3Machine machine = Trs80Model3OracleTests.Create(Trs80Model3Variant.Model4, Model4Disk(), "cpm22.dsk", "JV3");
        Trs80Model3OracleTests.Run(machine, [(25, "X^[\\]_`{|}~X")], finish: 35);
        int cells = (machine.Bus.Video.Eighty ? 80 : 64) * machine.Bus.Video.Rows;
        string screen = new([.. Enumerable.Range(0, cells).Select(cell => (char)(machine.Bus.Video.Read(cell) & 0x7F))]);
        screen.Should().Contain("A>X^[\\]_`{|}~X");
    }

    /// <summary>
    ///  On the Altair's CP/M 2.2b disk, read in CP/M's order, every directory entry is CP/M's and IOBYTE.TXT reads as
    ///  text; a program added reads back from the image, every other file reads as it did, and CP/M boots the disk
    ///  through DBL and runs the program when its name is typed.
    /// </summary>
    [TestMethod]
    public void AltairDiskTakesAndRunsAProgram()
    {
        byte[] image = AltairDiskTests.Fixture("cpm22b-56k.dsk");
        byte[] records = CpmSectorOrder.Altair(image);
        Dictionary<string, byte[]> before = Files(records, CpmGeometry.Altair);
        Text(before["IOBYTE.TXT"]).Should().MatchRegex(@"^[\x20-\x7E\t\r\n]+$");

        CpmDisk.Add(records, CpmGeometry.Altair, "SDKTEST", "COM", s_program);
        CpmSectorOrder.Altair(image, records);
        byte[] reread = CpmSectorOrder.Altair(image);
        CpmDisk.Read(reread, CpmGeometry.Altair, "SDKTEST", "COM")[..s_program.Length].Should().Equal(s_program);
        Unchanged(before, reread, CpmGeometry.Altair);

        AltairMachine machine = AltairDiskTests.Booted(image, "cpm22b-56k.dsk");
        AltairDiskTests.Type(machine, "SDKTEST");
        AltairDiskTests.Screen(machine).Should().Contain("HELLO FROM THE SDK");
    }

    /// <summary>
    ///  On the Altair's Minidisk of CP/M 2.2b, read in CP/M's order, every directory entry is CP/M's; a sector written
    ///  back is the bytes the BIOS wrote there; and a program added reads back from the image while every other file reads
    ///  as it did.
    /// </summary>
    [TestMethod]
    public void AltairMinidiskTakesAProgram()
    {
        byte[] image = AltairDiskTests.Fixture("minidisk-cpm22b-56k.dsk");
        byte[] records = CpmSectorOrder.Altair(image);
        Dictionary<string, byte[]> before = Files(records, CpmGeometry.AltairMinidisk);
        before.Keys.Should().Contain("STAT.COM");

        // The records of blocks 1 and 2 are changed and put back, so that their sectors' headers and checksums are made again.
        byte[] original = [.. image];
        byte[] emptied = [.. records];
        emptied.AsSpan(CpmGeometry.AltairMinidisk.BlockOffset(1), 16 * CpmDisk.RecordSize).Fill(0xA5);
        CpmSectorOrder.Altair(image, emptied);
        image.Should().NotEqual(original);
        CpmSectorOrder.Altair(image, records);
        image.Should().Equal(original);

        CpmDisk.Add(records, CpmGeometry.AltairMinidisk, "SDKTEST", "COM", s_program);
        CpmSectorOrder.Altair(image, records);
        byte[] reread = CpmSectorOrder.Altair(image);
        CpmDisk.Read(reread, CpmGeometry.AltairMinidisk, "SDKTEST", "COM")[..s_program.Length].Should().Equal(s_program);
        Unchanged(before, reread, CpmGeometry.AltairMinidisk);
    }

    /// <summary>
    ///  The orders refuse an image of the wrong size, the 8-inch one a disk missing a sector, and the Model
    ///  4's one short of its 40 tracks or missing a sector.
    /// </summary>
    [TestMethod]
    public void OrdersRefuseOtherImages()
    {
        Action softCard = () => CpmSectorOrder.SoftCard(new byte[1000]);
        softCard.Should().Throw<ArgumentException>().WithMessage("A SoftCard CP/M disk is 143,360 bytes*");
        Action altair = () => CpmSectorOrder.Altair(new byte[1000]);
        altair.Should().Throw<ArgumentException>().WithMessage("An Altair disk image is 337,568 bytes for an 8-inch disk and 76,720 for a Minidisk, or with its trailer; this is 1,000.");
        Action eightInch = () => CpmSectorOrder.Ibm3740(new byte[1000]);
        eightInch.Should().Throw<ArgumentException>().WithMessage("An 8-inch CP/M disk is 256,256 bytes*this is 1,000.");
        FloppyDisk bare = new();
        Action sectorless = () => CpmSectorOrder.Ibm3740(bare, new byte[Ibm3740Format.Length]);
        sectorless.Should().Throw<InvalidDataException>().WithMessage("The disk has no 128-byte sector 1 on track 0.");
        FloppyDisk empty = new();
        empty.Format(0, 0, [new FloppySector(0, 0, 1, new byte[256], doubleDensity: true)]);
        Action model4 = () => CpmSectorOrder.Model4(empty);
        model4.Should().Throw<InvalidDataException>().WithMessage("The disk has 1 tracks; CP/M's Model 4 disk has 40.");
        for (int track = 1; track < 40; track++)
        {
            empty.Format(track, 0, [new FloppySector((byte)track, 0, 1, new byte[256], doubleDensity: true)]);
        }

        model4.Should().Throw<InvalidDataException>().WithMessage("The disk has no 256-byte sector 3 on track 0.");
    }

    // The Model 4's CP/M disk, or the test inconclusive without it.
    private static FloppyDisk Model4Disk()
    {
        string path = TestMedia.PathOf("model4-cpm", "cpm22.dsk");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        return Trs80DiskImage.Read(File.ReadAllBytes(path), ".dsk").Disk;
    }

    // Every user 0 file a disk's directory names, by NAME.TYP, read; each entry checked to be CP/M's.
    private static Dictionary<string, byte[]> Files(byte[] records, CpmGeometry geometry)
    {
        Dictionary<string, byte[]> files = [];
        for (int index = 0; index < geometry.DirectoryEntries; index++)
        {
            ReadOnlySpan<byte> entry = records.AsSpan(geometry.BlockOffset(0) + (index * 32), 32);
            if (entry[0] == 0xE5) { continue; }
            entry[0].Should().BeLessThan((byte)16, $"entry {index} is a file's");
            string name = Encoding.ASCII.GetString([.. entry[1..9].ToArray().Select(value => (byte)(value & 0x7F))]).TrimEnd();
            string type = Encoding.ASCII.GetString([.. entry[9..12].ToArray().Select(value => (byte)(value & 0x7F))]).TrimEnd();
            name.Should().MatchRegex("^[A-Z0-9$-]*$", $"entry {index} is named as CP/M names a file, or not at all, as one of the disks has some");
            type.Should().MatchRegex("^[A-Z0-9$-]*$", $"entry {index} has a type as CP/M types a file");
            if (entry[0] == 0) { files.TryAdd($"{name}.{type}", CpmDisk.Read(records, geometry, name, type)); }
        }

        return files;
    }

    private static void Unchanged(Dictionary<string, byte[]> before, byte[] records, CpmGeometry geometry)
    {
        foreach ((string file, byte[] contents) in before)
        {
            string[] parts = file.Split('.');
            CpmDisk.Read(records, geometry, parts[0], parts[1]).Should().Equal(contents, file);
        }
    }

    private static string Text(byte[] contents) => Encoding.ASCII.GetString(contents).Split('\x1A')[0];

    private static byte[] Blank(CpmGeometry geometry, int tracks)
    {
        byte[] image = new byte[tracks * geometry.TrackBytes];
        image.AsSpan().Fill(0xE5);
        return image;
    }
}
