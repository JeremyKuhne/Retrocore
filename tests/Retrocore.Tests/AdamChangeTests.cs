// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Changes to the files of the Adam's disks and data packs.
/// </summary>
[TestClass]
public sealed class AdamChangeTests
{
    private const string Eos = "Adam EOS";
    private const int Block = 1024;

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-adam-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A file is written, replaced, renamed, locked and deleted.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="blocks">The blocks that the disk or pack has.</param>
    [TestMethod]
    [DataRow("adam", ".dsk", 160)]
    [DataRow("adam-320", ".dsk", 320)]
    [DataRow("adam", ".ddp", 256)]
    public void FilesChange(string kind, string extension, int blocks)
    {
        byte[] image = NewImage.Create(NewImage.Kinds.First(each => each.Id == kind), extension, "WORK");
        image.Should().HaveCount(blocks * Block);
        SectorFiles volume = Open(image);
        volume.Name.Should().Be("WORK");
        volume.List().Should().BeEmpty();
        volume.Space.Should().Be(new VolumeSpace(blocks - 2, blocks, Block, "blocks"));
        byte[] program = [0x01, 0x00, 0x02, 0x00, 0x70, .. Enumerable.Range(0, 3000).Select(value => (byte)value)];
        volume = Open(volume.Write("Game", program));
        volume = Open(volume.Write("notes", "HELLO\r"u8));
        volume = Open(volume.Write("BOOTER", [1, 2, 3], new("$02", Locked: true)));
        volume.List().Should().Equal(
            new MediaFile("Game", "Game", "H", 3005, Address: 0x7000, Sectors: 3),
            new MediaFile("notes", "notes", "A", 6, Sectors: 1),
            new MediaFile("BOOTER", "BOOTER", "$02", 3, Locked: true, Sectors: 1));

        volume.Space?.Free.Should().Be(blocks - 7);
        volume.Read("GAME").Should().Equal(program);

        // One replaced keeps its name, type and place when that holds it.
        volume.Invoking(each => each.Write("game", [1])).Should().Throw<IOException>();
        volume = Open(volume.Write("game", [1, 2], overwrite: true));
        volume.List()[0].Should().Be(new MediaFile("Game", "Game", "H", 2, Sectors: 3));
        volume = Open(volume.Write("game", program, overwrite: true));
        volume.Map().Sectors[2].Files.Should().Equal("Game");
        volume = Open(volume.Write("notes", new byte[Block + 1], overwrite: true));
        volume.List()[^1].Should().Be(new MediaFile("notes", "notes", "A", Block + 1, Sectors: 2));
        volume.Map().Sectors[5].Kind.Should().Be(SectorKind.Free);

        volume.Invoking(each => each.Delete("booter")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("booter", "MINE")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("game", "NOTES")).Should().Throw<IOException>().WithMessage("*already has*");
        volume = Open(volume.SetLocked("BOOTER", locked: false));
        volume = Open(volume.Rename("BOOTER", "mine"));
        volume.List()[1].Should().Be(new MediaFile("mine", "mine", "$02", 3, Sectors: 1));
        volume = Open(volume.Write("mine", [4], new("H"), overwrite: true));
        volume.List()[1].Type.Should().Be("H");
        foreach (string path in volume.List().Select(file => file.Path))
        {
            volume = Open(volume.Delete(path));
        }

        volume.Space?.Free.Should().Be(blocks - 2);
    }

    /// <summary>
    ///  A name goes to one that SmartBASIC takes, and what the directory does not keep is refused.
    /// </summary>
    [TestMethod]
    public void NamesAndWhatIsRefused()
    {
        SectorFiles volume = Blank();
        volume.FitName("Read-Me.1").Should().Be("Read-Me.1");
        volume.FitName("A long name of a file").Should().Be("A.long.nam");
        volume.FitName("A long name of a file", 12).Should().Be("A.long.n12");
        foreach (string name in new[] { "", "ELEVENCHARS", "A B", "A*", "A,D2", "A=B" })
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>(name);
        }

        foreach (string type in new[] { "AB", "$", "$3", "$03", "$XX", "*", " " })
        {
            volume.Invoking(each => each.Write("A", [1], new(type))).Should().Throw<ArgumentException>(type);
        }

        volume.Invoking(each => each.Write("A", [1], new(Address: 0x7000))).Should().Throw<ArgumentException>().WithMessage("*in its contents*");
        volume = Open(volume.Write("EMPTY", []));
        volume.Read("EMPTY").Should().BeEmpty();
        volume = Open(volume.Write("FULL", new byte[Block]));
        volume.List()[1].Should().Be(new MediaFile("FULL", "FULL", "H", Block, Sectors: 1));
        volume = Open(volume.Write("OLD", [1], new("$61")));
        volume.List()[2].Type.Should().Be("a");
        Action system = () => NewImage.Create(Kind, ".dsk", system: volume);
        system.Should().Throw<ArgumentException>().WithMessage("*EOS in ROM*");
    }

    /// <summary>
    ///  A new file goes where no file was while there is room, then in a deleted one's place, and nowhere when the
    ///  directory or the disk is full.
    /// </summary>
    [TestMethod]
    public void AFullDiskRefuses()
    {
        SectorFiles volume = Blank();
        for (int file = 0; file < 35; file++)
        {
            volume = Open(volume.Write($"F{file}", new byte[4 * Block]));
        }

        volume.Invoking(each => each.Write("MORE", [1])).Should().Throw<IOException>().WithMessage("*directory has no room*");
        volume.Space?.Free.Should().Be(18);

        // F3's entry and all its blocks go to the next file.
        volume = Open(volume.Delete("F3"));
        volume.Invoking(each => each.Write("MORE", new byte[5 * Block])).Should().Throw<IOException>();
        volume = Open(volume.Write("MORE", [1]));
        volume.List()[3].Should().Be(new MediaFile("MORE", "MORE", "H", 1, Sectors: 4));

        // Deleted ones at the end go back to the free blocks when they have to.
        volume = Open(volume.Delete("F33"));
        volume = Open(volume.Delete("F34"));
        volume = Open(volume.Write("BIG", new byte[26 * Block]));
        volume.List()[^1].Should().Be(new MediaFile("BIG", "BIG", "H", 26 * Block, Sectors: 26));
        volume.Space?.Free.Should().Be(0);
        volume = Open(volume.Delete("F1"));
        volume.Invoking(each => each.Write("NEXT", new byte[5 * Block])).Should().Throw<IOException>().WithMessage("*5 blocks in one piece*are 4*");

        // Only as many as the file needs.
        volume = Blank();
        volume = Open(volume.Write("A", new byte[100 * Block]));
        volume = Open(volume.Write("B", new byte[20 * Block]));
        volume = Open(volume.Write("C", new byte[20 * Block]));
        volume = Open(volume.Delete("B"));
        volume = Open(volume.Delete("C"));
        volume.Invoking(each => each.Write("D", new byte[60 * Block])).Should().Throw<IOException>().WithMessage("*are 58*");
        volume = Open(volume.Write("D", new byte[30 * Block]));
        volume.Map().Sectors[122].Files.Should().Equal("D");
        ((IRecoverableVolume)volume).Deleted().Should().ContainSingle().Which.Name.Should().Be("B");

        // A file that grows can have its own blocks again.
        volume = Blank();
        volume = Open(volume.Write("ALL", new byte[100 * Block]));
        volume = Open(volume.Write("ALL", new byte[158 * Block], overwrite: true));
        volume.Space?.Free.Should().Be(0);
    }

    /// <summary>
    ///  A deleted file comes back while its blocks are its own.
    /// </summary>
    [TestMethod]
    public void DeletedFilesComeBack()
    {
        EosFiles volume = Blank();
        volume = Open(volume.Write("ONE", "FIRST\r"u8));
        volume = Open(volume.Write("TWO", "SECOND\r"u8));
        volume = Open(volume.Delete("ONE"));
        DeletedFile deleted = volume.Deleted().Should().ContainSingle().Subject;
        (deleted.Name, deleted.Type, deleted.Length, deleted.Doubt).Should().Be(("ONE", "A", 6L, null));
        EosFiles back = Open(volume.Recover(deleted));
        back.List().Select(file => file.Path).Should().Equal("ONE", "TWO");
        back.Read("ONE").Should().Equal("FIRST\r"u8.ToArray());
        volume = Open(volume.Rename("TWO", "ONE"));
        deleted = volume.Deleted()[0];
        (deleted.Path, deleted.Name).Should().Be(("ONE", "ONE2"));
        Open(volume.Recover(deleted)).List().Select(file => file.Path).Should().Equal("ONE2", "ONE");
        Open(volume.Recover(deleted, "third")).List()[0].Path.Should().Be("third");
        volume.Invoking(each => each.Recover(deleted, "A B")).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Damage is said, and the files that share blocks are not written over.
    /// </summary>
    [TestMethod]
    public void DamageIsFound()
    {
        EosFiles volume = Blank(".ddp");
        volume = Open(volume.Write("ONE", new byte[3 * Block]));
        volume = Open(volume.Write("TWO", new byte[2 * Block]));

        // TWO from ONE's last block.
        const int Two = 4 * 26;
        byte[] directory = volume.ReadSector(1);
        directory[Two + 13].Should().Be(5);
        directory[Two + 13] = 4;
        volume = Open(volume.WriteSector(1, directory), isWhole: false);
        VolumeCheck.Check(volume).Should().ContainSingle().Which.Text.Should().Contain("ONE and TWO both have block 4");
        volume = Open(volume.Write("TWO", [7], overwrite: true));
        volume.Map().Sectors[4].Files.Should().Equal("ONE");

        // Nor does a deleted one keep what another has.
        volume = Open(volume.WriteSector(1, directory), isWhole: false);
        Open(volume.Delete("ONE")).Space?.Free.Should().Be(251);

        // One moved because of a block that it does not use.
        EosFiles shared = Open(Blank(".ddp").Write("TWO", new byte[3 * Block]));
        shared = Open(shared.Write("ONE", [1]));
        shared = Open(shared.Write("TWO", [2], overwrite: true));
        directory = shared.ReadSector(1);
        directory[Two + 13].Should().Be(5);
        directory[Two + 13] = 4;
        shared = Open(shared.WriteSector(1, directory), isWhole: false);
        VolumeRepair repair = VolumeCheck.Check(shared).Should().ContainSingle().Which.Repair ?? throw new AssertFailedException("No repair.");
        Open(repair.Apply(shared)).List().Should().HaveCount(2);

        // One that uses more than it has, and one off the end.
        directory = volume.ReadSector(1);
        int one = Two - 26;
        directory[one + 19] = 9;
        Open(volume.WriteSector(1, directory), isWhole: false).List()[0].Problem.Should().Contain("damaged");
        directory[one + 19] = 3;
        directory[one + 14] = 1;
        volume = Open(volume.WriteSector(1, directory), isWhole: false);
        volume.List()[0].Problem.Should().Contain("past the end");
        volume.Invoking(each => each.Read("ONE")).Should().Throw<InvalidDataException>();
        VolumeCheck.Check(volume).Should().NotBeEmpty();

        // One where the directory is.
        directory[one + 14] = 0;
        directory[one + 13] = 1;
        volume = Open(volume.WriteSector(1, directory), isWhole: false);
        volume.List()[0].Problem.Should().Contain("where the directory is");
        volume.KnowsEveryFile(exactly: false).Should().BeFalse();

        // BLOCKS LEFT from ONE's second block, where nothing is then written.
        volume = Open(Blank(".ddp").Write("ONE", new byte[3 * Block]));
        directory = volume.ReadSector(1);
        directory[Two + 13] = 3;
        volume = Open(volume.WriteSector(1, directory), isWhole: false);
        VolumeCheck.Check(volume).Should().ContainSingle().Which.Text.Should().Contain("which the disk says are free");
        volume.Invoking(each => each.Write("TWO", [1])).Should().Throw<IOException>().WithMessage("*directory is damaged*");

        // A deleted entry with a block that another file has is not used again.
        volume = Open(Blank(".ddp").Write("OLD", new byte[3 * Block]));
        volume = Open(volume.Write("REST", new byte[251 * Block]));
        volume = Open(volume.Delete("OLD"));
        directory = volume.ReadSector(1);
        directory[Two + 13] = 4;
        volume = Open(volume.WriteSector(1, directory), isWhole: false);
        volume.Invoking(each => each.Write("NEW", [1])).Should().Throw<IOException>().WithMessage("*directory is damaged*");

        // A file that only a program keeps from being written is locked too.
        volume = Open(Blank(".ddp").Write("ONE", [1]));
        directory = volume.ReadSector(1);
        directory[one + 12] |= 0x40;
        volume = Open(volume.WriteSector(1, directory));
        volume.List()[0].Locked.Should().BeTrue();
        Open(volume.SetLocked("ONE", locked: false)).List()[0].Locked.Should().BeFalse();

        // The first entry with more blocks for the directory than it has, as SmartLOGO's.
        directory[12] = 0x90;
        volume = Open(volume.WriteSector(1, directory));
        volume.List().Should().ContainSingle();
        Open(volume.Write("MORE", [2])).List().Should().HaveCount(2);

        // Without its mark there is no directory.
        directory[14] = 0;
        byte[] none = volume.WriteSector(1, directory);
        MediaRecognizer.Read(none, ".ddp").SelectMany(reading => reading.Volumes).Should().NotContain(each => each.FileSystem == Eos);
    }

    /// <summary>
    ///  A copy has its type for an extension, with which it goes back.
    /// </summary>
    [TestMethod]
    public void CopiesComeBackWithTheirTypes()
    {
        SectorFiles volume = Blank();
        byte[] backup = [0x31, (byte)'\r'];
        volume = Open(volume.Write("PRO`G", "10 END\r"u8));
        volume = Open(volume.Write("Saver", backup, new("a")));
        volume = Open(volume.Write("Main", [1, 2, 3], new("$02")));
        volume = Open(volume.Write("Pack.1", [1, 0, 2, 0, 0x70, 0xC9], new("H", Locked: true)));
        volume.List().Select(file => volume.Export(file.Path).Name).Should().Equal("PRO`G.A", "Saver.x61", "Main.x02", "Pack.1.H");
        HostFile.ParseAdamName("Pack.1.h").Should().Be(("Pack.1", "H"));
        HostFile.ParseAdamName("Saver.x61").Should().Be(("Saver", "$61"));
        HostFile.ParseAdamName("Pack.1").Should().Be(("Pack.1", null));
        HostFile.ParseAdamName(".A").Should().Be((".A", null));

        List<string> copies = [];
        foreach (MediaFile file in volume.List())
        {
            HostFile copy = volume.Export(file.Path);
            string path = Path.Join(_folder, copy.Name);
            File.WriteAllBytes(path, copy.Contents);
            copies.Add(path);
        }

        VolumeEditor editor = Editor("into.dsk");
        VolumeImport import = new(editor, _ => NameTaken.Refuse);
        import.Files(copies, "");
        import.Problems.Should().BeEmpty();
        editor.Volume.List().Should().Equal(volume.List().Select(file => file with { Locked = false }));

        editor = Editor("other.dsk");
        new VolumeImport(editor, _ => NameTaken.Refuse).Files(volume, volume.List(), "");
        editor.Volume.List().Should().Equal(volume.List());

        string disk = Path.Join(_folder, "disk.ddp");
        File.WriteAllBytes(disk, NewImage.Create(Kind, ".ddp"));
        using StringWriter output = new();
        MediaCommand.Run(["put", disk, copies[2]], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["put", disk, copies[2], "OTHER", "--type", "h"], output, output).Should().Be(0, output.ToString());
        MediaRecognizer.Read(File.ReadAllBytes(disk), ".ddp")[0].Volumes[0].List().Should().Equal(
            new MediaFile("Main", "Main", "$02", 3, Sectors: 1),
            new MediaFile("OTHER", "OTHER", "h", 3, Sectors: 1));
    }

    /// <summary>
    ///  Text and SmartBASIC's programs, which are text too, convert both ways, and a program in machine code is listed.
    /// </summary>
    [TestMethod]
    public void TextAndProgramsConvert()
    {
        ConvertedFile text = TextConversion.FromLocal(Eos, "notes.txt", "One\nTwo \u00A3\n"u8.ToArray()) ?? throw new AssertFailedException("No text.");
        (text.Name, text.Type).Should().Be(("notes", "A"));
        text.Contents.Should().Equal("One\rTwo ?\r"u8.ToArray());
        text.Problem.Should().Contain("line 2");
        ConvertedFile program = TextConversion.FromLocal(Eos, "sums.bas", "10 PRINT 2+2\n20 GOTO 10\n"u8.ToArray()) ?? throw new AssertFailedException("No text.");
        (program.Name, program.Type, program.Problem).Should().Be(("sums", "A", null));
        program.Contents.Should().Equal("10 PRINT 2+2\r20 GOTO 10\r"u8.ToArray());
        program = TextConversion.FromLocal(Eos, "sums.smartbasic.bas", "10 PRINT 2+2\n"u8.ToArray()) ?? throw new AssertFailedException("No text.");
        (program.Name, program.Type, program.Problem).Should().Be(("sums", "A", null));
        Encoding.ASCII.GetString(program.Contents).Should().MatchRegex(@"^ ?10 +PRINT 2\+2 ?\r$");

        SectorFiles volume = Open(Blank().Write("sums", "10 PRINT 2+2\r"u8));
        HostFile copy = TextConversion.Readable(volume, volume.List()[0]);
        copy.Name.Should().Be("sums.txt");
        copy.Contents.Should().Equal("10 PRINT 2+2\n"u8.ToArray());
        FileText edited = FileText.Open(Eos, volume.List()[0], volume.Read("sums"));
        edited.ToContents("10 END\n", out _).Should().Equal("10 END\r"u8.ToArray());

        volume = Open(volume.Write("code", [1, 0, 2, 0x00, 0x70, 0x3E, 0x01, 0xC9]));
        string listing = CodeListing.Of(Eos, volume.List()[1], volume.Read("code")).Text;
        listing.Should().Contain("7000  3E 01").And.Contain("7002  C9").And.Contain("RET");
    }

    /// <summary>
    ///  The file that a new one replaced, which has its name, is told apart from it.
    /// </summary>
    [TestMethod]
    public void ABackupHasAPathOfItsOwn()
    {
        SectorFiles volume = Blank();
        volume = Open(volume.Write("WORD", "OLD\r"u8, new("a")));
        volume.List()[0].Path.Should().Be("WORD");
        volume = Open(volume.Write("LAST", "NEW\r"u8));

        // As SAVE leaves both.
        byte[] directory = volume.ReadSector(1);
        "WORD"u8.CopyTo(directory.AsSpan(4 * 26));
        volume = Open(volume.WriteSector(1, directory));
        volume.List().Select(file => (file.Path, file.Type)).Should().Equal(("WORD (backup)", "a"), ("WORD", "A"));
        volume.Read("WORD").Should().Equal("NEW\r"u8.ToArray());
        volume = Open(volume.Delete("WORD"));
        volume = Open(volume.Rename("WORD", "KEPT"));
        volume.Read("KEPT").Should().Equal("OLD\r"u8.ToArray());
    }

    /// <summary>
    ///  The disk and the pack in a machine's drives are changed beside it, and go back in changed.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    /// <param name="device">The drive's id.</param>
    [TestMethod]
    [DataRow(".dsk", "disk0")]
    [DataRow(".ddp", "dataPack2")]
    public void AMachinesDriveIsChanged(string extension, string device)
    {
        string roms = AdamDebugTargetTests.RomFolder();
        try
        {
            using AdamDebugTarget target = AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = roms,
                ["controllers"] = false
            });

            IDevice drive = target.Devices.Installed.First(each => each.Id == device);
            string path = Path.Join(_folder, $"work{extension}");
            File.WriteAllBytes(path, Blank(extension).Write("ONE", "FIRST\r"u8));
            target.DeviceAction(drive, "insert", new JsonObject { ["path"] = path });
            DriveImage read = MediaActions.ImageOf(drive)?.Invoke() ?? throw new AssertFailedException("No image.");
            read.IsWhole.Should().BeTrue();
            read.Bytes.Should().Equal(File.ReadAllBytes(path));
            byte[] changed = Open(read.Bytes).Write("TWO", "SECOND\r"u8);
            MediaActions.Rewrite(drive, changed, read.Extension, read.Stamp, path, (action, args) => target.DeviceAction(drive, action, args))
                .String("outcome").Should().Be("rewritten");

            MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
            Open(File.ReadAllBytes(path)).List().Select(file => file.Path).Should().Equal("ONE", "TWO");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  SmartBASIC lists, runs, locks, replaces and deletes files on a disk and a data pack made here, and what it leaves
    ///  is read back.
    /// </summary>
    [TestMethod]
    public void SmartBasicUsesDisksAndPacks()
    {
        AdamMachine machine = SmartBasicMachineTests.Boot(out _, disk: true);
        ConvertedFile program = TextConversion.FromLocal(Eos, "sums.bas", "10 PRINT \"SUM \";2+2\n"u8.ToArray())
            ?? throw new AssertFailedException("No program.");

        foreach (string extension in new[] { ".dsk", ".ddp" })
        {
            EosFiles volume = Blank(extension);
            volume = Open(volume.Write("gone", new byte[5000]));
            volume = Open(volume.Write("sums", program.Contents, new(program.Type)));
            volume = Open(volume.Write("KEEP", [1, 0, 2, 0, 0x70, 0xC9], new(Locked: true)));
            volume = Open(volume.Write("WORK", "10 PRINT 1\r"u8));
            byte[] image = volume.Delete("gone");
            AdamDataPack pack = new(new byte[256 * Block]);
            int free = Open(image).Space?.Free ?? 0;
            string drive = extension == ".dsk" ? "D5" : "D2";
            if (extension == ".dsk")
            {
                (machine.Bus.Disk ?? throw new AssertFailedException("No disk drive.")).Insert(AdamDiskFormat.Read(image));
            }
            else
            {
                pack = new(image);
                (machine.Bus.DataPack ?? throw new AssertFailedException("No drive.")).Drives[1].Insert(pack);
            }

            string text = Command($"CATALOG,{drive}");
            text.Should().Contain("Volume: WORK").And.Contain("sums").And.Contain("*H").And.Contain("KEEP");
            text.Should().Contain($"{free} Blocks Free").And.NotContain("gone");
            Command($"LOAD sums,{drive}");
            Command("RUN").Should().Contain("SUM 4");
            Command($"DELETE KEEP,{drive}");
            Command($"LOCK sums,{drive}");
            Command($"DELETE WORK,{drive}");
            Command($"SAVE again,{drive}");
            byte[] saved = extension == ".dsk"
                ? AdamDiskFormat.Encode(machine.Bus.Disk?.Disk ?? throw new AssertFailedException("No disk.")).Bytes
                : pack.ToImage();

            volume = Open(saved);
            volume.List().Select(file => (file.Path, file.Type, file.Locked)).Should()
                .BeEquivalentTo([("sums", "A", true), ("KEEP", "H", true), ("again", "A", false)]);

            volume.Read("again").Should().Equal("10? \"SUM \"; 2+2\r"u8.ToArray());
        }

        string Command(string line)
        {
            SmartBasicMachineTests.Type(machine, $"HOME\r{line}\r");
            SmartBasicMachineTests.WaitForPrompt(machine, 240);
            return string.Join('\n', SmartBasicMachineTests.Window(machine.Bus.Video));
        }
    }

    private static NewImageKind Kind => NewImage.Kinds.First(kind => kind.Id == "adam");

    private static EosFiles Blank(string extension = ".dsk") => Open(NewImage.Create(Kind, extension, "WORK"));

    // Reads a disk or pack that has nothing wrong with it.
    private static EosFiles Open(byte[] image, bool isWhole = true)
    {
        EosFiles volume = MediaRecognizer.Read(image, ".dsk").SelectMany(reading => reading.Volumes)
            .Should().ContainSingle().Which.Should().BeOfType<EosFiles>().Subject;

        if (isWhole) { VolumeCheck.Check(volume).Should().BeEmpty(); }
        return volume;
    }

    // Starts changing a new disk that is a file.
    private VolumeEditor Editor(string name)
    {
        string file = Path.Join(_folder, name);
        byte[] image = NewImage.Create(Kind, Path.GetExtension(name));
        File.WriteAllBytes(file, image);
        return new(new ImageEdit(file, image), 1);
    }
}
