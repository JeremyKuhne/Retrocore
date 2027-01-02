// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Partitions;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  <c>retrocore media</c> describes an image, lists its files and copies them out.
/// </summary>
[TestClass]
public class MediaCommandTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-media-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  <c>info</c> and <c>ls</c> give the volume, its room and its files, as text and as JSON.
    /// </summary>
    [TestMethod]
    public void DescribesAndLists()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        Run(0, "info", disk).Should().Be("DOS order\n  Volume 1: DOS 3.3 \"254\", 489 of 560 sectors free\n");
        string[] lines = Run(0, "ls", disk).TrimEnd().Split('\n');
        lines.Should().Equal(
            "DOS 3.3 \"254\", 489 of 560 sectors free",
            "  type   sectors      bytes    address  name",
            "  B            3        300      $2000  MAZE",
            "* T            2          6             NOTES",
            "  A            2          4             A/B");

        JsonNode? files = JsonNode.Parse(Run(0, "ls", disk, "--json"));
        ((string?)files?[0]?["name"], (int?)files?[0]?["address"], (int?)files?[0]?["length"]).Should().Be(("MAZE", 0x2000, 300));
        JsonNode? info = JsonNode.Parse(Run(0, "info", disk, "--json"));
        ((string?)info?[0]?["volumes"]?[0]?["fileSystem"]).Should().Be("DOS 3.3");
        Run(0, "info", Write("blank.dsk", new byte[143360])).Should().Contain("No file system that Retrocore reads.");
    }

    /// <summary>
    ///  A disk's sectors are listed, read and written, whatever is on it, and it is formatted.
    /// </summary>
    [TestMethod]
    public void ReadsWritesAndFormatsSectors()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        Run(0, "sectors", disk).Should().Be("DOS order, 560 sectors, 143,360 bytes\nTracks 0 to 34: sectors 0 to 15 of 256 bytes\n");
        string sector = Path.Join(_folder, "sector.bin");
        Run(0, "read", disk, "17/0", sector).Should().StartWith("Copied track 17, sector 0, 256 bytes");
        byte[] table = File.ReadAllBytes(sector);
        table.Should().Equal(MediaVolumeTests.Dos()[(17 * 4096)..((17 * 4096) + 256)]);
        Run(0, "read", disk, "17/0").Should().StartWith("0000");
        Run(1, "read", disk, "17/0", sector).Should().Contain("--overwrite");
        Run(1, "read", disk, "17").Should().Contain("track/sector, from 0/0 to 34/15");

        Run(0, "write", disk, "0/1", sector).Should().Contain("to track 0, sector 1");
        File.ReadAllBytes(disk)[256..512].Should().Equal(table);
        Run(1, "write", disk, "0/1", Write("short.bin", new byte[3])).Should().Contain("256 bytes, not 3");

        Run(0, "format", disk).Should().Contain("Formatted").And.Contain("DOS 3.3 \"254\", 496 of 560");
        Run(0, "format", disk).Should().Contain("left as it is");
        Run(1, "format", disk, "--system", disk).Should().Contain("system").And.NotContain("Usage");
        Run(0, "format", disk, "prodos", "WORK").Should().Contain("ProDOS \"WORK\"");
        Run(1, "format", disk, "ldos").Should().Contain("The kinds that fit it are prodos, dos33, pascal, cpm-softcard.");

        string blank = Path.Join(_folder, "blank.woz");
        Run(0, "new", blank, "blank-apple2").Should().Contain("Unformatted");
        Run(0, "sectors", blank).Should().Contain("may not be formatted");
        Run(0, "format", blank, "dos33").Should().Contain("Volume 1: DOS 3.3");
        Run(0, "sectors", blank).Should().Contain("Tracks 0 to 34: sectors 0 to 15 of 256 bytes");
    }

    /// <summary>
    ///  A volume's sectors are shown by what has them, and a file's own when it is named.
    /// </summary>
    [TestMethod]
    public void MapsSectors()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        string[] lines = Run(0, "map", disk, "maze").TrimEnd().Split('\n');
        lines.Should().HaveCount(2 + 35);
        lines[2].Should().Be("  0  SSSSSSSSSSSSSSSS");
        lines[2 + 17].Should().Be(" 17  DDDDDDDDDDDDDDDD");
        string.Concat(lines.Skip(2)).Count(letter => letter == '@').Should().Be(3);
        string.Concat(lines.Skip(2)).Count(letter => letter == '#').Should().Be(4);
        Run(0, "map", Write("work.po", MediaExplorerFixtures.ProDos(280)), "dir/child").Should().Contain("#@#");
        // A Commodore's tracks count from 1, and have fewer sectors the further in they are.
        lines = Run(0, "map", Write("work.d64", CbmDosDisk.Format("WORK", "RC").ToD64())).TrimEnd().Split('\n');
        lines.Should().HaveCount(2 + 35);
        lines[2].Should().Be($"  1  {new string('.', 21)}");
        lines[2 + 17].Should().Be($" 18  {new string('D', 19)}");
        lines[^1].Should().Be($" 35  {new string('.', 17)}");
        Run(0, "new", Path.Join(_folder, "mac.img"), "mac400", "My Disk").Should().Contain("mac.img");
        lines = Run(0, "map", Path.Join(_folder, "mac.img")).TrimEnd().Split('\n');
        lines.Should().HaveCount(2 + 50);
        lines[2].Should().Be("  0  SSDDDDDDDDDDDDDD");
        lines[^1].Should().Be("784  ..............D-");
    }

    /// <summary>
    ///  What is wrong with a disk is listed with its repairs, and one is made by its number.
    /// </summary>
    [TestMethod]
    public void ChecksAndRepairs()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        Run(0, "check", disk).Should().Contain("each sector has one use");
        byte[] before = File.ReadAllBytes(disk);

        // Track 34's sectors are in use.
        byte[] damaged = [.. before];
        damaged.AsSpan((17 * 16 * 256) + 0x38 + (34 * 4), 2).Clear();
        File.WriteAllBytes(disk, damaged);
        Run(1, "check", disk).Should().Contain("1. Track 34, sector 0 and 15 more sectors are in use").And.Contain("Repair 1: Mark What No File Has as Free");
        Run(1, "repair", disk, "2").Should().Contain("none of the 1");
        File.ReadAllBytes(disk).Should().Equal(damaged);
        Run(0, "repair", disk, "1").Should().Contain("Repaired: Mark What No File Has as Free.").And.Contain("each sector has one use");
        File.ReadAllBytes(disk).Should().Equal(before);
        Run(0, "check", Write("work.dsk44", NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "alto"), ".dsk44"))).Should().Contain("not checked");
        Run(1, "repair", Write("other.dsk", MediaVolumeTests.Dos()), "1").Should().Contain("none of the 0");
        Run(2, "check", disk, "--all");
    }

    /// <summary>
    ///  <c>deleted</c> lists the deleted files that are still whole, and <c>recover</c> puts one back.
    /// </summary>
    [TestMethod]
    public void ListsAndRecoversDeletedFiles()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        Run(0, "deleted", disk).Should().Contain("No deleted file is still whole.");
        IEditableVolume before = Dos();
        string name = before.List().First(file => !file.Locked).Path;
        Run(0, "rm", disk, name);
        Run(0, "deleted", disk).Should().Contain($"1. {name}  ");
        Run(1, "recover", disk, "2").Should().Contain("none of the 1");
        byte[] deleted = File.ReadAllBytes(disk);
        Run(0, "recover", disk, "1").Should().Contain($"Recovered: {name}.");
        File.ReadAllBytes(disk).Should().Equal(MediaVolumeTests.Dos());
        File.WriteAllBytes(disk, deleted);
        Run(0, "recover", disk, "1", "BACK AGAIN");
        Dos().Read("BACK AGAIN").Should().Equal(before.Read(name));
        Run(1, "deleted", Write("work.pdd", MediaExplorerFixtures.Portable())).Should().Contain("does not find the deleted files");

        IEditableVolume Dos() => (IEditableVolume)MediaRecognizer.Read(File.ReadAllBytes(disk), ".dsk")[0].Volumes[0];
    }

    /// <summary>
    ///  <c>compare</c> lists what differs between two images, and ends with 1 when anything does.
    /// </summary>
    [TestMethod]
    public void ComparesTwoImages()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        string other = Write("other.dsk", MediaVolumeTests.Dos());
        Run(0, "compare", disk, other).Should().StartWith("First:  games.dsk, DOS 3.3").And.Contain("Second: other.dsk").And.EndWith("the same.\n");
        string name = ((IEditableVolume)MediaRecognizer.Read(MediaVolumeTests.Dos(), ".dsk")[0].Volumes[0]).List().First(file => !file.Locked).Path;
        Run(0, "rm", other, name);
        Run(1, "compare", disk, other).Should().Contain($"only first   {name}  ");
        Run(1, "compare", other, disk).Should().Contain($"only second  {name}  ");
        Run(1, "compare", disk, Write("work.pdd", MediaExplorerFixtures.Portable())).Should().Contain("only their files are compared");
    }

    /// <summary>
    ///  A tape's files are shown with their times, and put in another order.
    /// </summary>
    [TestMethod]
    public void PutsATapeInOrder()
    {
        byte[] one = CocoTape.Write("ONE", 0x3000, new byte[14000], 0x3000);
        byte[] two = CocoTape.Write("TWO", 0x3000, [1, 2, 3], 0x3000);
        string tape = Write("games.cas", [.. one, .. two]);
        Run(0, "ls", tape).Should().Contain("ONE").And.Contain("TWO");
        string[] lines = Run(0, "map", tape).TrimEnd().Split('\n');
        lines[0].Should().Be("Color Computer tape");
        lines[2].Should().MatchRegex(@"^ +0:00 +1:1\d  ONE +machine$");
        lines[3].Should().MatchRegex(@"^ +1:1\d +0:01  TWO +machine$");
        Run(0, "order", tape, "two", "1").Should().Be("TWO is now file 1.\n");
        File.ReadAllBytes(tape).Should().Equal([.. two, .. one]);
        Run(1, "order", tape, "two", "3").Should().Contain("files 1 to 2");
        Run(1, "order", tape, "two", "0").Should().Contain("files 1 to 2");
        Run(1, "map", tape, "two").Should().Contain("all of its files");
        Run(1, "order", Write("order.dsk", MediaVolumeTests.Dos()), "maze", "1").Should().Contain("no order");
        Run(0, "rm", tape, "one");
        File.ReadAllBytes(tape).Should().Equal(two);
        Run(0, "rm", tape, "two");
        File.ReadAllBytes(tape).Should().OnlyContain(value => value == CocoTape.Leader, "it is a blank tape");
        File.WriteAllBytes(tape, two);

        // A name is without its extension, and a Level II program's is one character.
        string list = Write("list.bas", "10 PRINT 1\n"u8.ToArray());
        Run(0, "put", tape, list, "--text").Should().Contain("to LIST.");
        Run(1, "put", tape, list, "--text").Should().Contain("--overwrite");
        Run(0, "put", tape, list, "--text", "--overwrite").Should().Contain("to LIST.");
        Run(0, "ls", tape).Split("LIST").Should().HaveCount(2);
        Run(0, "ls", tape).Should().MatchRegex("BASIC .* LIST\n");
        tape = Write("system.cas", SystemTape.Write("GAME", 0x7000, [1, 2, 3], 0x7000));
        Run(0, "put", tape, list, "--text").Should().Contain("to L.");
        Run(0, "view", tape, "L").Should().Be("10 PRINT 1\n");

        // What a tape does not hold is said.
        string named = Write("named.cmd", LoadModule.Write(0x7000, [1, 2, 3], 0x7000, "NAMED"));
        Run(0, "put", tape, named).Should().Contain("other records");
        Run(1, "put", tape, Write("bad.bas", "10 PRINT 1\n20 PRINT \"£\"\n"u8.ToArray()), "--text").Should().Contain("Line 2").And.NotContain("copied as text");

        // A Level I file goes out and back with its address in its name.
        byte[] level1 = [.. new byte[128], 0xA5, 0x50, 0x00, 0x50, 0x02, 1, 2, 0xFD];
        tape = Write("level1.cas", level1);
        Run(0, "get", tape, "LEVEL1", Folder("out")).Should().Contain("LEVEL1#065000");
        Run(0, "put", tape, Path.Join(Folder("out"), "LEVEL1#065000"), "SECOND");
        File.ReadAllBytes(tape).Should().Equal([.. level1, .. level1]);
    }

    /// <summary>
    ///  <c>get</c> names a copy in a folder by its type and address, writes it to a path given, and replaces a file only
    ///  when asked.
    /// </summary>
    [TestMethod]
    public void CopiesAFile()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        string folder = Folder("out");
        Run(0, "get", disk, "MAZE", folder);
        File.ReadAllBytes(Path.Join(folder, "MAZE#062000")).Should().HaveCount(300);
        Run(1, "get", disk, "MAZE", folder).Should().Contain("--overwrite");
        Run(0, "get", disk, "MAZE", folder, "--overwrite");
        string named = Path.Join(folder, "maze.bin");
        Run(0, "get", disk, "maze", named);
        File.Exists(named).Should().BeTrue();
        Run(1, "get", disk, "NONE", folder).Should().Contain("NONE");
        Run(1, "ls", disk, "--volume", "2").Should().Contain("volumes 1 to 1");
    }

    /// <summary>
    ///  <c>get --all</c> copies every file that reads, directories as folders and an Acorn file with its <c>.inf</c>, and
    ///  fails when one does not.
    /// </summary>
    [TestMethod]
    public void CopiesEveryFile()
    {
        string folder = Folder("prodos");
        Run(0, "get", Write("work.po", MediaExplorerFixtures.ProDos(280)), "--all", folder);
        File.ReadAllText(Path.Join(folder, "DIR", "CHILD#040000")).Should().Be("CHILD");
        File.Exists(Path.Join(folder, "OLD#062000")).Should().BeTrue();

        folder = Folder("acorn");
        Run(0, "get", Write("work.ssd", MediaExplorerFixtures.Ssd()), "--all", folder);
        File.ReadAllText(Path.Join(folder, "$.OLD.inf")).Should().StartWith("$.OLD 00001900 00008023");

        byte[] damaged = MediaVolumeTests.Dos();
        damaged[(((17 * 16) + 15) * 256) + 11] = 40;
        folder = Folder("damaged");
        Run(1, "get", Write("damaged.dsk", damaged), "--all", folder).Should().Contain("Copied 2 files").And.Contain("MAZE: ");
        Directory.GetFiles(folder).Should().HaveCount(2);
    }

    /// <summary>
    ///  <c>get --all</c> stops at a ProDOS directory that leads back to itself, copies each file of one name, and warns
    ///  of a file that reads though its length is wrong.
    /// </summary>
    [TestMethod]
    public void CopiesWhatADamagedDiskHas()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> root = MediaExplorerFixtures.Block(image, 2);
        int directory = root[4 + 0x27 + 0x11] | (root[4 + 0x27 + 0x12] << 8);
        Span<byte> block = MediaExplorerFixtures.Block(image, directory);
        MediaExplorerFixtures.Entry(block.Slice(4 + (2 * 0x27), 0x27), "LOOP", 13, directory, 1, 512, 15, 0, 0xE3);
        "NEW"u8.CopyTo(image.AsSpan(20 * 512));
        MediaExplorerFixtures.Entry(root.Slice(4 + (3 * 0x27), 0x27), "OLD", 1, 20, 1, 3, 6, 0x2000, 0xE3);
        root.Slice(4 + 0x27, 0x27).CopyTo(root[(4 + (4 * 0x27))..]);
        root.Slice(4 + 0x27, 0x27).CopyTo(root[(4 + (5 * 0x27))..]);
        MediaExplorerFixtures.Word(root[(4 + (5 * 0x27))..], 0x11, 21);
        block.CopyTo(image.AsSpan(21 * 512));
        string folder = Folder("loop");
        Run(1, "get", Write("loop.po", image), "--all", folder).Should()
            .Contain("DIR/LOOP: 'LOOP': It leads to").And.Contain("DIR#2: 'DIR': It leads to")
            .And.Contain("DIR#3/LOOP: 'LOOP': It leads to").And.Contain("Copied 4 files")
            .And.Contain("OLD#2: copied, but").And.Contain("DIR#3: copied, but");

        Directory.GetFiles(folder, "CHILD#040000", SearchOption.AllDirectories).Should().HaveCount(2);
        File.ReadAllText(Path.Join(folder, "OLD#062000")).Should().Be("OLD");
        File.ReadAllText(Path.Join(folder, "OLD (2)#062000")).Should().Be("NEW");

        // A catalog that breaks off may have lost files.
        image = MediaVolumeTests.Dos();
        image[(((17 * 16) + 15) * 256) + 1] = 50;
        folder = Folder("catalog");
        Run(1, "get", Write("catalog.dsk", image), "--all", folder).Should().Contain("Copied 3 files").And.Contain("track 50");
        Run(0, "ls", Write("catalog.dsk", image), "--json").Should().Contain("track 50");

        image = MediaVolumeTests.Dos();
        int entry = (((17 * 16) + 15) * 256) + 11;
        int list = ((image[entry] * 16) + image[entry + 1]) * 256;
        image[(((image[list + 12] * 16) + image[list + 13]) * 256) + 3] = 5;
        folder = Folder("length");
        Run(0, "get", Write("length.dsk", image), "--all", folder).Should().Contain("MAZE: copied, but something is wrong");
        Run(0, "get", Write("length.dsk", image), "MAZE", folder, "--overwrite").Should().Contain("Its length does not fit");
    }

    /// <summary>
    ///  <c>view</c> shows a file as its type says, or as asked.
    /// </summary>
    [TestMethod]
    public void ShowsAFile()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        Run(0, "view", disk, "MAZE").Should().StartWith("2000  ").And.Contain("\n2120  20 21 ");
        string notes = Run(0, "view", disk, "notes");
        notes.Should().EndWith("\n").And.NotStartWith("0000  ");
        Run(0, "view", disk, "NOTES", "--hex").Should().StartWith("0000  ");
        Run(0, "view", disk, "NOTES", "--text").Should().Be(notes);
        Run(1, "view", disk, "NONE").Should().Contain("no file 'NONE'");
        Run(0, "view", Write("dir.po", MediaExplorerFixtures.ProDos(280)), "dir/child").Should().NotBeEmpty();
        Run(0, "view", Write("ldos.dmk", MediaExplorerFixtures.Trs("DMK").Image), "OLD/CMD").Should().Be("OLD\n");
    }

    /// <summary>
    ///  <c>find</c> lists the files, on an image and the images in a folder, whose names or contents have the text.
    /// </summary>
    [TestMethod]
    public void FindsFiles()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        string folder = Path.GetDirectoryName(disk) ?? "";
        string ldos = Write("ldos.dmk", MediaExplorerFixtures.Trs("DMK").Image);
        Write("notes.txt", "MAZE"u8.ToArray());
        Run(0, "find", "maz", disk).Should().Be($"{disk}: MAZE\n");
        Run(0, "find", "*e*", folder).Should().Be($"{disk}: MAZE\n{disk}: NOTES\n");
        Run(1, "find", "zebra", folder).Should().BeEmpty();
        Run(0, "find", "old", folder).Should().Be($"{ldos}: OLD/CMD\n");
        string[] held = Run(0, "find", "OLD", ldos, "--contents", "--json").Split('\n');
        ((string?)JsonNode.Parse(held[0])?[0]?["path"]).Should().Be("OLD/CMD");
        Run(1, "find", "maze", Path.Join(folder, "none.dsk")).Should().Contain("is not there");

        // By contents: the file's name does not have the text, and its first line that does is shown.
        Run(1, "find", "hell", disk).Should().BeEmpty();
        Run(0, "find", "hell", disk, "--contents").Should().Be($"{disk}: NOTES  HELLO\n");
    }

    /// <summary>
    ///  <c>put</c>, <c>rm</c>, <c>mv</c>, <c>lock</c> and <c>unlock</c> change the image, a copy that <c>get</c> made goes
    ///  back as it was, and a change that is refused leaves the image alone.
    /// </summary>
    [TestMethod]
    public void ChangesAnImage()
    {
        string disk = Write("games.dsk", MediaVolumeTests.Dos());
        string folder = Folder("out");
        Run(0, "get", disk, "MAZE", folder);
        Run(0, "get", disk, "A/B", folder);
        string listing = Run(0, "ls", disk);
        Run(0, "rm", disk, "MAZE").Should().Be("Deleted MAZE.\n");
        Run(0, "rm", disk, "A/B");
        Run(0, "put", disk, Path.Join(folder, "MAZE#062000")).Should().EndWith("300 bytes, to MAZE.\n");
        Run(0, "put", disk, Path.Join(folder, "A%2FB#FC0801"));
        Run(0, "ls", disk).Should().Be(listing);

        string raw = Path.Join(folder, "raw");
        File.WriteAllBytes(raw, [1, 2]);
        Run(0, "put", disk, raw, "RAW", "--type", "BIN", "--address", "$300");
        Run(0, "mv", disk, "RAW", "COOKED").Should().Be("Renamed RAW to COOKED.\n");
        Run(0, "lock", disk, "COOKED").Should().Be("Locked COOKED.\n");
        Run(0, "ls", disk).Should().Contain("* B            2          2      $0300  COOKED");

        // A change that changes nothing keeps the backup of the last one that did.
        string backup = LocalData.BackupFor(disk);
        byte[] kept = File.ReadAllBytes(backup);
        Run(0, "lock", disk, "COOKED");
        File.ReadAllBytes(backup).Should().Equal(kept);

        byte[] before = File.ReadAllBytes(disk);
        kept.Should().NotEqual(before);
        Run(1, "rm", disk, "COOKED").Should().Contain("locked");
        Run(1, "put", disk, raw, "MAZE").Should().Contain("--overwrite");
        File.ReadAllBytes(disk).Should().Equal(before);
        Run(0, "put", disk, raw, "maze", "--overwrite").Should().EndWith("to MAZE.\n");
        Run(0, "unlock", disk, "COOKED").Should().Be("Unlocked COOKED.\n");

        // A change goes through a link to the image, and leaves a read-only one alone.
        if (!OperatingSystem.IsWindows())
        {
            string link = Path.Join(folder, "link.dsk");
            File.CreateSymbolicLink(link, disk);
            Run(0, "rm", link, "COOKED");
            Run(0, "ls", disk).Should().NotContain("COOKED");
            new FileInfo(link).LinkTarget.Should().Be(disk);
        }

        File.SetAttributes(disk, FileAttributes.ReadOnly);
        Run(1, "rm", disk, "MAZE").Should().Contain("read-only");
        File.SetAttributes(disk, FileAttributes.Normal);

        string other = Write("other.img", MacVolumeTests.Mfs());
        Run(1, "rm", other, "ANY").Should().Contain("no file 'ANY'");
        Run(1, "mkdir", disk, "GAMES").Should().Contain("DOS 3.3 volume has no directories");
    }

    /// <summary>
    ///  Text and BASIC programs convert each way with <c>--text</c>.
    /// </summary>
    [TestMethod]
    public void ConvertsTextAndPrograms()
    {
        string disk = Path.Join(_folder, "text.dsk");
        string listing = Write("hello.bas", "10 PRINT 1\n"u8.ToArray());
        Run(0, "new", disk, "dos33");
        Run(0, "put", disk, listing, "--text").Should().EndWith("to HELLO.\n");
        Run(0, "view", disk, "HELLO").Should().Contain("10 PRINT 1");
        Run(0, "put", disk, Write("notes.txt", "One\n“Two”\n"u8.ToArray()), "NOTES", "--text").Should().Contain("became '?'");
        Run(1, "put", disk, Write("raw.txt", [0xFF]), "--text").Should().Contain("not UTF-8 text");
        Run(0, "get", disk, "--all", Path.Join(_folder, "text"), "--text");
        File.ReadAllText(Path.Join(_folder, "text", "HELLO.bas")).Should().Be("REM retrocore applesoft\n10 PRINT 1\n");
        Run(0, "get", disk, "notes", Path.Join(_folder, "text", "n"), "--text");
        File.ReadAllText(Path.Join(_folder, "text", "n")).Should().Be("One\n?Two?\n");
    }

    /// <summary>
    ///  Converting an image writes another beside it, lists the formats there are, and writes none that loses something
    ///  unless told to.
    /// </summary>
    [TestMethod]
    public void Converts()
    {
        string disk = Path.Join(_folder, "disk.dsk");
        string woz = Path.Join(_folder, "disk.woz");
        Run(0, "new", disk, "dos33");
        Run(0, "convert", disk).Should().Contain("WOZ  .woz  keeps all the data").And.NotContain("DSK");
        Run(0, "convert", disk, woz).Should().Contain($"Wrote {woz}, a WOZ image.");
        Run(1, "convert", disk, woz).Should().Contain("--overwrite");
        Run(0, "convert", disk, woz, "--overwrite");
        Run(0, "info", woz).Should().Contain("DOS 3.3");
        Run(0, "convert", woz, Path.Join(_folder, "disk.bin"), "--format", "po").Should().Contain("a PO image");
        Run(1, "convert", woz, Path.Join(_folder, "disk")).Should().Contain("Use --format");
        Run(1, "convert", disk, Path.Join(_folder, "disk.d64")).Should().Contain("not written as D64");
        Run(2, "convert", disk, "--lossy");
        Run(2, "info", disk, "--format", "po");

        File.WriteAllBytes(woz, SectorDiskConverter.Convert(File.ReadAllBytes(disk), proDosOrder: false, volume: 7).Export());
        string lost = Path.Join(_folder, "lost.dsk");
        Run(0, "convert", woz).Should().Contain("DSK  .dsk  loses:").And.Contain("volume is 7");
        Run(1, "convert", woz, lost).Should().Contain("volume is 7").And.Contain("Use --lossy");
        File.Exists(lost).Should().BeFalse();
        Run(0, "convert", woz, lost, "--lossy").Should().Contain("volume is 7").And.Contain($"Wrote {lost}");
        File.ReadAllBytes(lost).Should().Equal(File.ReadAllBytes(disk));
    }

    /// <summary>
    ///  A tape becomes its sound, which lists the same files but is not changed, and the sound a tape again.
    /// </summary>
    [TestMethod]
    public void ConvertsATape()
    {
        string tape = Path.Join(_folder, "tape.cas");
        string wave = Path.Join(_folder, "tape.wav");
        string back = Path.Join(_folder, "back.cas");
        File.WriteAllBytes(tape, [.. new byte[255], 0xA5, .. SystemTape.Write("GAME", [(0x7000, [1, 2, 3])], 0x7000)]);
        Run(0, "convert", tape).Should().Contain("WAV  .wav  keeps all the data");
        Run(0, "convert", tape, wave).Should().Contain("a WAV image");
        Run(0, "ls", wave).Should().Contain("GAME");
        Run(1, "mv", wave, "GAME", "PLAY").Should().Contain("Convert it to CAS");
        Run(1, "convert", wave, back).Should().Contain("The recording itself");
        Run(0, "convert", wave, back, "--lossy");
        File.ReadAllBytes(back).Should().Equal(File.ReadAllBytes(tape));
    }

    /// <summary>
    ///  <c>new</c> makes a formatted disk, with another's system when it is given one, and lists what it makes.
    /// </summary>
    [TestMethod]
    public void MakesNewImages()
    {
        string disk = Path.Join(_folder, "new.2mg");
        Run(0, "new", disk, "ProDOS", "games", "--size", "800K").Should().Contain($"Made {disk}, a new ProDOS or SOS disk.");
        Run(0, "info", disk).Should().Contain("ProDOS \"GAMES\", 1593 of 1600 blocks free");
        Run(1, "new", disk, "prodos").Should().Contain("--overwrite");
        Run(0, "put", disk, Write("PRODOS", [1, 2]), "--type", "SYS");
        Run(0, "put", disk, Write("BASIC.SYSTEM", [3]), "--type", "SYS");
        string start = Path.Join(_folder, "start.po");
        Run(1, "new", start, "prodos", "--system", disk).Should().Contain("no system to copy");
        byte[] boots = File.ReadAllBytes(disk);
        boots[64] = 0x01;
        File.WriteAllBytes(disk, boots);
        Run(0, "new", start, "prodos", "--system", disk).Should().Contain("a startable ProDOS or SOS disk");
        Run(0, "ls", start).Should().Contain("\"BLANK\"").And.Contain("PRODOS").And.Contain("BASIC.SYSTEM");
        Run(0, "new", start, "dos33", "--overwrite");
        Run(0, "info", start).Should().Contain("DOS 3.3").And.NotContain("BLANK");

        Run(0, "new").Should().Contain("dos33 ").And.Contain(".woz .po .dsk .do .2mg .hdv, 140K to 32767K, a name, --system");
        Run(0, "new").Should().Contain("cpm-altair-minidisk  CP/M (Altair Minidisk)  ");
        Run(1, "new", Path.Join(_folder, "a.dsk"), "geos").Should().Contain("'geos' is no kind of disk");
        Run(1, "new", Path.Join(_folder, "a.dsk"), "dos33", "--system", start).Should().Contain("no system to copy");
        Run(1, "new", Path.Join(_folder, "a.dmk"), "dos33").Should().Contain("not '.dmk'");
        Run(2, "new", Path.Join(_folder, "a.dsk"));
        Run(2, "ls", disk, "--size", "140").Should().Contain("retrocore media new");
        Directory.GetFiles(_folder, "a.*").Should().BeEmpty();
    }

    /// <summary>
    ///  Directories are made and deleted on a ProDOS volume, and <c>put</c> takes one, or a path that ends in a slash, for
    ///  the place to copy to.
    /// </summary>
    [TestMethod]
    public void ChangesDirectories()
    {
        string disk = Write("work.po", MediaExplorerFixtures.ProDos(280));
        string file = Write("MAZE#062000", [1, 2, 3]);
        Run(0, "mkdir", disk, "/WORK/GAMES").Should().Contain("Made the directory /WORK/GAMES.");
        Run(1, "mkdir", disk, "GAMES").Should().Contain("already has 'GAMES'");
        Run(0, "put", disk, file, "games").Should().Contain("3 bytes, to GAMES/MAZE.");
        Run(1, "put", disk, file, "GAMES/").Should().Contain("--overwrite");
        Run(0, "put", disk, file, "GAMES/", "--overwrite");
        Run(0, "put", disk, file, "/work").Should().Contain("to MAZE.");
        Run(0, "mkdir", disk, "WORK");
        Run(0, "put", disk, file, "/WORK/", "--overwrite").Should().Contain("to MAZE.");
        Run(0, "put", disk, file, "WORK").Should().Contain("to WORK/MAZE.");
        Run(0, "rm", disk, "WORK/MAZE");
        Run(1, "rm", disk, "/WORK").Should().Contain("no file '/WORK'");
        Run(0, "rm", disk, "/WORK/WORK");
        Run(1, "put", disk, Write("GAMES", [1])).Should().Contain("'GAMES' is a directory");
        Run(0, "put", disk, file, "/work/games/other", "--type", "TXT");
        Run(1, "put", disk, file, "NONE/").Should().Contain("no directory 'NONE'");
        Run(0, "ls", disk, "GAMES").Should().Contain("$2000  GAMES/MAZE").And.Contain("GAMES/OTHER");
        Run(1, "rm", disk, "GAMES").Should().Contain("not empty");
        Run(0, "mv", disk, "GAMES", "PLAY");
        Run(0, "lock", disk, "PLAY/MAZE");
        Run(1, "rm", disk, "PLAY/MAZE").Should().Contain("'MAZE' is locked");
        Run(0, "unlock", disk, "PLAY/MAZE");
        Run(0, "rm", disk, "PLAY/MAZE");
        Run(0, "rm", disk, "PLAY/OTHER");
        Run(0, "rm", disk, "PLAY").Should().Contain("Deleted PLAY.");
        Run(0, "ls", disk).Should().NotContain("PLAY");
    }

    /// <summary>
    ///  A TRS-80 disk's files go by either mark before an extension, and an exact copy of an Apple file by its name alone.
    /// </summary>
    [TestMethod]
    public void ChangesATrs80Disk()
    {
        FloppyDisk blank = TrsdosMediaTests.Blank();
        LdosDisk.Add(blank, "FIRST", "TXT", [1]);
        string disk = Write("work.dmk", DmkFormat.Write(blank));
        Run(0, "put", disk, Write("MAZE.CMD#062000", [1, 2, 3])).Should().Contain("to MAZE/CMD.");
        Run(1, "put", disk, Write("maze.cmd", [1])).Should().Contain("--overwrite");
        Run(0, "mv", disk, "maze.cmd", "play.cmd").Should().Contain("Renamed MAZE/CMD to play.cmd.");
        Run(1, "lock", disk, "PLAY.CMD").Should().Contain("password");
        Run(0, "unlock", disk, "PLAY.CMD");
        Run(0, "rm", disk, "play.cmd").Should().Contain("Deleted PLAY/CMD.");
    }

    /// <summary>
    ///  An Atari ST's disk takes text with its line ends, and folders, and converts between its two formats.
    /// </summary>
    [TestMethod]
    public void ChangesAnAtariDisk()
    {
        string disk = Write("work.st", StFileDisk.Build([("GAME.PRG", new byte[2000])]));
        Run(0, "info", disk).Should().Contain("ST").And.Contain("FAT12");
        Run(0, "mkdir", disk, "auto").Should().Contain("Made the directory auto.");
        Run(0, "put", disk, Write("notes.txt", "One\nTwo\n"u8.ToArray()), "AUTO/", "--text").Should().Contain("to AUTO/NOTES.TXT.");
        Run(0, "view", disk, @"auto\notes.txt").Should().Be("One\nTwo\n");
        Run(0, "put", disk, Write("more", [1]), @"AUTO\").Should().Contain("to AUTO/MORE.");
        string msa = Path.Join(_folder, "work.msa");
        Run(0, "convert", disk, msa).Should().Contain("an MSA image");
        string copy = Path.Join(_folder, "copy.txt");
        Run(0, "get", msa, "AUTO/NOTES.TXT", copy);
        File.ReadAllBytes(copy).Should().Equal("One\r\nTwo\r\n"u8.ToArray());
        Run(0, "map", msa, "GAME.PRG").Should().Contain("GAME.PRG");
        Run(1, "rm", msa, "AUTO").Should().Contain("not empty");
    }

    /// <summary>
    ///  A Macintosh hard disk's partitions are made, changed, copied and deleted, and its table's faults repaired.
    /// </summary>
    [TestMethod]
    public void EditsAMacintoshDisksPartitions()
    {
        string disk = Write("disk.hda", new byte[20 * 1024 * 1024]);
        Run(1, "partitions", disk).Should().Contain("no partition table");
        Run(0, "partition", "create", disk, "apple").Should().Contain("Apple partition map, 40,960 blocks, 20 MB");
        Run(1, "partition", "create", disk, "atari").Should().Contain("--overwrite");
        Run(0, "partition", "add", disk, "5M", "hfs", "Work").Should().Contain("Apple_HFS").And.Contain("volume 1, HFS \"Work\"");
        Run(0, "partition", "add", disk, "2M", "prodos", "GAMES").Should().Contain("Apple_PRODOS").And.Contain("GAMES");
        Run(0, "put", disk, Write("notes", [1, 2, 3]), "--volume", "1");
        Run(0, "partition", "resize", disk, "2", "4M").Should().Contain("8192");
        Run(0, "partition", "move", disk, "2", "20000").Should().Contain("20000");
        Run(1, "partition", "resize", disk, "2", "15M");
        Run(1, "partition", "add", disk, "100M").Should().NotContain("Apple partition map");

        string copy = Path.Join(_folder, "work.img");
        Run(0, "partition", "get", disk, "2", copy).Should().Contain("Copied partition 2, 4 MB");
        Run(1, "partition", "get", disk, "2", copy).Should().Contain("--overwrite");
        Run(0, "ls", copy).Should().Contain("notes");
        Run(0, "partition", "format", disk, "2", "hfs", "Empty").Should().Contain("\"Empty\"");
        Run(0, "partition", "put", disk, "2", copy).Should().Contain("\"Work\"");
        Run(0, "partition", "rename", disk, "3", "Apple").Should().Contain("\"Apple\"");
        Run(0, "partition", "rm", disk, "3").Should().NotContain("GAMES");
        Run(0, "partition", "disk-size", disk, "30M").Should().Contain("61,440 blocks, 30 MB");
        string json = Run(0, "partitions", disk, "--json");
        json.Should().StartWith("{\"scheme\":\"Apple\",\"blocks\":61440,").And.Contain("\"type\":\"Apple_partition_map\"");
        json.Should().Contain("\"type\":\"Apple_HFS\"").And.Contain("\"volume\":1").And.NotContain("Apple_PRODOS");

        byte[] damaged = File.ReadAllBytes(disk);
        damaged[512 + 7]++;
        File.WriteAllBytes(disk, damaged);
        Run(1, "check", disk);
        Run(0, "repair", disk, "1").Should().Contain("Repaired");
        Run(0, "check", disk);

        // A disk with no volume has its table checked alone.
        Run(0, "partition", "rm", disk, "2");
        Run(0, "check", disk).Should().Contain("no volume").And.Contain("The partition table has no fault.");
        damaged = File.ReadAllBytes(disk);
        damaged[512 + 7]++;
        File.WriteAllBytes(disk, damaged);
        Run(1, "check", disk).Should().Contain("Repair 1");
        Run(1, "repair", disk, "2").Should().Contain("none of the 1 faults");
        Run(0, "repair", disk, "1").Should().Contain("The partition table has no fault.");
    }

    /// <summary>
    ///  New hard disks have the partitions asked for, and a Macintosh's its driver, also once it is formatted.
    /// </summary>
    [TestMethod]
    public void MakesHardDisksWithPartitions()
    {
        string disk = Path.Join(_folder, "mac.hda");
        Run(0, "new", disk, "mac-hd", "My Work", "--size", "10240").Should().Contain("Macintosh HFS (hard) disk");
        Run(0, "partitions", disk).Should().Contain("Apple_Driver43").And.Contain("HFS \"My Work\"").And.NotContain("no driver");
        byte[] made = File.ReadAllBytes(disk);
        string file = Write("a.txt", [1]);
        Run(0, "put", disk, file);
        Run(0, "format", disk).Should().Contain("Formatted");
        Run(0, "put", disk, file);
        Run(0, "format", disk, "mac-hd").Should().Contain("Formatted");
        Run(0, "partitions", disk).Should().Contain("Apple_Driver43").And.Contain("HFS \"My Work\"");
        Run(0, "partition", "driver", disk).Should().Contain("Apple_Driver43");
        Run(0, "new", disk, "mac-hd", "--size", "10240", "--partitions", "2M,rest", "--overwrite");
        Run(0, "partitions", disk).Should().Contain("4  Apple_HFS").And.Contain("HFS \"BLANK\"").And.NotContain("  free ");
        File.ReadAllBytes(disk).Should().HaveCount(made.Length);

        // Neither several partitions nor a volume without any is made such a disk unasked.
        Run(1, "format", disk).Should().Contain("Say what kind");
        string volume = Path.Join(_folder, "hd20.hda");
        Run(0, "partition", "get", disk, "4", volume);
        Run(1, "format", volume).Should().Contain("Say what kind");

        string atari = Path.Join(_folder, "atari.img");
        Run(0, "new", atari, "atarist-hd", "--partitions", "1M,2M,1M,1M,rest");
        Run(0, "partitions", atari).Should().Contain("G:").And.NotContain("H:");
        Run(1, "partition", "driver", atari).Should().Contain("Only a disk with Apple's");
        Run(1, "new", Path.Join(_folder, "b.hda"), "mac-hd", "--partitions", "90M").Should().Contain("no free run");
        Run(1, "new", Path.Join(_folder, "b.po"), "prodos", "--partitions", "rest").Should().Contain("no partitions to choose");
        Run(2, "ls", disk, "--partitions", "rest");
    }

    /// <summary>
    ///  An Atari ST hard disk's partitions show their drives, and the one it starts from can be chosen.
    /// </summary>
    [TestMethod]
    public void EditsAnAtariDisksPartitions()
    {
        string disk = Path.Join(_folder, "disk.img");
        Run(0, "new", disk, "atarist-hd", "--size", "20480");
        string before = Run(0, "partitions", disk);
        before.Should().Contain("Atari hard disk").And.Contain("C:").And.Contain("D:");
        Run(0, "partition", "rm", disk, "2").Should().NotContain("D:").And.Contain("free");
        Run(0, "partition", "add", disk, "2M").Should().Contain("GEM").And.Contain("D:");
        Run(0, "partition", "add", disk, "rest", "--unformatted").Should().Contain("E:");
        Run(0, "put", disk, Write("a.txt", [1]), "--volume", "1");
        Run(1, "partition", "start", disk, "1").Should().Contain("no start code");
        Run(1, "partition", "rm", disk, "9").Should().NotContain("Atari hard disk");
        Run(1, "partition", "resize", disk, "1", "big").Should().Contain("'big' is no size");
    }

    /// <summary>
    ///  An IBM PC's fixed disk gets a table for a Tandy 1000's drive, a primary DOS partition and a logical drive, and the
    ///  machine starts from the primary one.
    /// </summary>
    [TestMethod]
    public void EditsAnIbmPcDisksPartitions()
    {
        string disk = Write("pc.hda", new byte[612 * 4 * 17 * 512]);
        Run(0, "partition", "create", disk, "tandy1000").Should().Contain("IBM PC partition table");
        Run(0, "partition", "add", disk, "10M").Should().Contain("C:").And.Contain("01");
        Run(0, "partition", "add", disk, "rest").Should().Contain("D:");
        Run(0, "partition", "start", disk, "1").Should().Contain("starts the machine");
        Run(0, "put", disk, Write("a.txt", [1]), "--volume", "2");
        Run(1, "partition", "start", disk, "2").Should().Contain("logical drive");
        Run(0, "new", Path.Join(_folder, "dos.hda"), "msdos-hd", "--partitions", "20M,rest");
        Run(0, "partitions", Path.Join(_folder, "dos.hda")).Should().Contain("C:").And.Contain("D:").And.Contain("starts the machine");

        // One larger than an AT's drives keeps the 286 clone's shape with the partitions chosen.
        string large = Path.Join(_folder, "large.hda");
        Run(0, "new", large, "msdos-hd", "--size", "200000", "--partitions", "20M,30M");
        PcDiskGeometry.Find(File.ReadAllBytes(large).AsSpan(0, 512), 400_000).Should().Be(new PcDiskGeometry(396, 16, 63));
    }

    /// <summary>
    ///  Arguments it does not take show the usage.
    /// </summary>
    /// <param name="args">The arguments.</param>
    [TestMethod]
    [DataRow]
    [DataRow("put", "a")]
    [DataRow("put", "a", "b", "--address", "x")]
    [DataRow("rm", "a", "b", "--overwrite")]
    [DataRow("ls", "a", "--text")]
    [DataRow("mv", "a", "b")]
    [DataRow("lock", "a")]
    [DataRow("ls", "a", "--type", "B")]
    [DataRow("ls")]
    [DataRow("info", "a", "b")]
    [DataRow("ls", "a", "--volume")]
    [DataRow("get", "a")]
    [DataRow("ls", "a", "--other")]
    [DataRow("ls", "a", "--hex")]
    [DataRow("view", "a", "b", "--hex", "--text")]
    [DataRow("view", "a", "b", "--contents")]
    [DataRow("find", "a")]
    [DataRow("find", "", "b")]
    [DataRow("partitions")]
    [DataRow("partitions", "a", "--overwrite")]
    [DataRow("partition", "add", "a")]
    [DataRow("partition", "rm", "a", "1", "--at", "5")]
    [DataRow("partition", "create", "a", "gpt")]
    public void ShowsUsage(params string[] args) => Run(2, args).Should().StartWith("Usage: retrocore media");

    private static string Run(int code, params string[] args)
    {
        using StringWriter output = new() { NewLine = "\n" };
        MediaCommand.Run(args, output, output).Should().Be(code, output.ToString());
        return output.ToString();
    }

    private string Folder(string name) => Directory.CreateDirectory(Path.Join(_folder, name)).FullName;

    private string Write(string name, byte[] bytes)
    {
        string path = Path.Join(Folder("images"), name);
        File.WriteAllBytes(path, bytes);
        return path;
    }
}
