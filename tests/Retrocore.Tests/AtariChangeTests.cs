// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Basic;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Atari;
using Retrocore.Media;
using Retrocore.Media.Atari;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Changes to the files of Atari DOS 2.0 and 2.5 disks, which the Atari's own DOS then uses.
/// </summary>
[TestClass]
public sealed class AtariChangeTests
{
    private const string Dos = "Atari DOS 2";

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-atari-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A file is written, replaced, renamed, locked and deleted in each density.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="system">The file system's name.</param>
    /// <param name="total">How many sectors files can have.</param>
    /// <param name="data">How many bytes go in each.</param>
    [TestMethod]
    [DataRow("atari", ".atr", "Atari DOS 2", 707, 125)]
    [DataRow("atari", ".xfd", "Atari DOS 2", 707, 125)]
    [DataRow("atari-enhanced", ".atr", "Atari DOS 2.5", 1010, 125)]
    [DataRow("atari-enhanced", ".xfd", "Atari DOS 2.5", 1010, 125)]
    [DataRow("atari-double", ".atr", "Atari DOS 2", 707, 253)]
    public void FilesChange(string kind, string extension, string system, int total, int data)
    {
        AtariFiles volume = Open(New(kind, extension), extension);
        (volume.FileSystem, volume.Name).Should().Be((system, ""));
        volume.Space.Should().Be(new VolumeSpace(total, total, data, "sectors"));
        byte[] game = [.. Enumerable.Range(0, (data * 3) + 1).Select(value => (byte)value)];
        volume = Open(volume.Write("game.com", game), extension);
        volume = Open(volume.Write("NOTES", new byte[data * 2]), extension);
        volume = Open(volume.Write("EMPTY.001", [], new(Locked: true)), extension);
        volume.List().Should().Equal(
            new MediaFile("GAME.COM", "GAME.COM", "", game.Length, Sectors: 4),
            new MediaFile("NOTES", "NOTES", "", data * 2, Sectors: 2),
            new MediaFile("EMPTY.001", "EMPTY.001", "", 0, Locked: true, Sectors: 1));

        volume.Space?.Free.Should().Be(total - 7);
        volume.Read("game.com").Should().Equal(game);
        volume.Map().Sectors[3].Files.Should().Equal("GAME.COM");
        volume.Map().NameOf(3).Should().Be("sector 4");

        volume.Invoking(each => each.Write("GAME.COM", [1])).Should().Throw<IOException>();
        volume = Open(volume.Write("Game.com", [1, 2], overwrite: true), extension);
        volume.List()[0].Should().Be(new MediaFile("GAME.COM", "GAME.COM", "", 2, Sectors: 1));
        volume.Invoking(each => each.Delete("EMPTY.001")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("EMPTY.001", "MINE")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("NOTES", "game.com")).Should().Throw<IOException>().WithMessage("*already has*");
        volume = Open(volume.SetLocked("EMPTY.001", locked: false), extension);
        volume = Open(volume.Rename("EMPTY.001", "MINE.1"), extension);
        foreach (string path in volume.List().Select(file => file.Path))
        {
            volume = Open(volume.Delete(path), extension);
        }

        volume.Space?.Free.Should().Be(total);

        // The deleted files come back: the first one's entry has only the second contents that it had.
        IReadOnlyList<DeletedFile> deleted = volume.Deleted();
        deleted.Select(file => file.Path).Should().Equal("GAME.COM", "NOTES", "MINE.1");
        volume = Open(volume.Recover(deleted[1], "BACK"), extension);
        volume.Read("BACK").Should().Equal(new byte[data * 2]);
        volume.Space?.Free.Should().Be(total - 2);
    }

    /// <summary>
    ///  A name goes to one that DOS takes, and what the directory does not keep is refused.
    /// </summary>
    [TestMethod]
    public void NamesAndWhatIsRefused()
    {
        AtariFiles volume = Open(New("atari"));
        volume.FitName("README.TXT").Should().Be("README.TXT");
        volume.FitName("Read me first.text").Should().Be("READMEFI.TEX");
        volume.FitName("Read me first.text", 12).Should().Be("README12.TEX");
        volume.FitName("1ST.001").Should().Be("A1ST.001");
        volume.FitName("...").Should().Be("A");
        foreach (string name in new[] { "", "1ST", ".TXT", "NINELETTE", "A.TEXT", "A B", "A.B.C", "A*", "A_B" })
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>(name);
        }

        // With a period and no extension it is the same name.
        volume = Open(volume.Write("NOTES", [1]));
        volume.Invoking(each => each.Write("NOTES.", [2])).Should().Throw<IOException>();
        volume.Read("notes.").Should().Equal(1);
        Open(volume.Write("NEW.", [2])).List().Select(file => file.Path).Should().Equal("NOTES", "NEW");

        volume.Invoking(each => each.Write("A", [1], new("PRG"))).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("A", [1], new(Address: 0x600))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A disk takes 64 files and as many bytes as it has sectors for, and a file never goes over another's.
    /// </summary>
    [TestMethod]
    public void AFullDiskRefuses()
    {
        AtariFiles volume = Open(New("atari"));
        byte[] most = new byte[707 * 125];
        volume.Invoking(each => each.Write("BIG", new byte[most.Length + 1])).Should().Throw<IOException>().WithMessage("*needs 708*707*");
        volume = Open(volume.Write("BIG", most));
        volume.Space?.Free.Should().Be(0);
        volume.Invoking(each => each.Write("MORE", [])).Should().Throw<IOException>();
        volume = Open(volume.Write("BIG", [1], overwrite: true));
        volume.List().Should().ContainSingle();
        for (int index = 1; index < 64; index++) { volume = Files(volume.Write($"F{index}", [1])); }
        volume.Invoking(each => each.Write("LAST", [1])).Should().Throw<IOException>().WithMessage("*64 files*");
        Open(volume.Write("F9", [2], overwrite: true)).Read("F9").Should().Equal(2);
    }

    /// <summary>
    ///  DOS 2.5's files past sector 719 have the flags that hide them from DOS 2.0, and its two tables agree.
    /// </summary>
    [TestMethod]
    public void EnhancedFilesPastSector719AreHidden()
    {
        AtariFiles volume = Open(New("atari-enhanced"));
        volume = Open(volume.Write("LOW", new byte[700 * 125]));
        volume = Open(volume.Write("CROSS", new byte[20 * 125]));
        byte[] image = volume.Write("HIGH", new byte[290 * 125], new(Locked: true));
        volume = Open(image);
        volume.Space?.Free.Should().Be(0);
        AtariDosDisk disk = AtariDosDisk.Read(AtariDisk.Load(image)) ?? throw new AssertFailedException("Not DOS 2.5's.");
        disk.Files.Select(file => (int)file.Flags).Should().Equal(0x42, 0x03, 0x23);
        disk.SectorsOf(disk.Files[1]).Sectors.Should().Contain([719, 721]).And.NotContain(720);
        byte[] sector = new byte[128];
        disk.Disk.ReadSector(360, sector);
        sector[..5].Should().Equal(2, 0xF2, 0x03, 0, 0);
        volume = Open(volume.Delete("CROSS"));
        image = volume.Write("SMALL", [1]);
        AtariDisk raw = AtariDisk.Load(image);
        raw.ReadSector(360, sector);
        byte[] second = new byte[128];
        raw.ReadSector(1024, second);
        second[..84].Should().Equal(sector[16..100]);
        ((sector[3] | (sector[4] << 8)) + (second[122] | (second[123] << 8))).Should().Be(19);
    }

    /// <summary>
    ///  A change keeps all else of an image: a header's flags, padded boot sectors and what follows the disk.
    /// </summary>
    [TestMethod]
    public void TheImageKeepsItsForm()
    {
        byte[] image = New("atari-double");
        byte[] padded = new byte[16 + (720 * 256) + 5];
        image.AsSpan(0, 16).CopyTo(padded);
        (padded[2], padded[3], padded[8], padded[^1]) = (0x00, 0x2D, 0x77, 0x99);
        for (int sector = 0; sector < 3; sector++)
        {
            image.AsSpan(16 + (sector * 128), 128).CopyTo(padded.AsSpan(16 + (sector * 256)));
        }

        image.AsSpan(16 + 384).CopyTo(padded.AsSpan(16 + 768));
        AtariFiles volume = Open(padded);
        byte[] changed = volume.Write("HELLO", "HI"u8);
        changed.Length.Should().Be(padded.Length);
        changed[..16].Should().Equal(padded[..16]);
        changed[^5..].Should().Equal(padded[^5..]);
        Open(changed).Read("HELLO").Should().Equal("HI"u8.ToArray());

        // The boot sectors have 128 bytes.
        byte[] boot = volume.ReadSector(1);
        boot.Length.Should().Be(256);
        boot[127] = 1;
        Files(volume.WriteSector(1, boot)).ReadSector(1).Should().Equal(boot);
        boot[128] = 1;
        volume.Invoking(each => each.WriteSector(1, boot)).Should().Throw<InvalidDataException>().WithMessage("*128 bytes*");

        padded[15] = 1;
        Files(padded).Invoking(each => each.Write("HELLO", [1])).Should().Throw<IOException>().WithMessage("*locked*");
    }

    /// <summary>
    ///  Lines of text among the files read as empty ones, and damage and other systems' kinds of file are told.
    /// </summary>
    [TestMethod]
    public void OtherEntriesAreRead()
    {
        AtariFiles volume = Open(New("atari"));
        byte[] image = Open(volume.Write("ONE", new byte[300])).Write("TWO", new byte[300]);
        byte[] lines = [.. image];
        const int Directory = 16 + (360 * 128);
        (lines[Directory + 32], lines[Directory + 48]) = (0x62, 0x62);
        "-----------"u8.CopyTo(lines.AsSpan(Directory + 32 + 5));
        "           "u8.CopyTo(lines.AsSpan(Directory + 48 + 5));
        volume = Open(lines);
        volume.List().Select(file => file.Path).Should().Equal("ONE", "TWO", "--------.---", " ");
        volume.List()[2].Should().Be(new MediaFile("--------.---", "--------.---", "", 0, Locked: true, Sectors: 0));
        Open(volume.Write("THREE", [1])).List().Should().HaveCount(5);

        // A sector of ONE's says that it is TWO's.
        byte[] damaged = [.. image];
        const int Second = 16 + (4 * 128);
        damaged[Second + 125] = 1 << 2;
        volume = Open(damaged, isWhole: false);
        volume.List()[0].Problem.Should().Contain("sector 5");
        volume.List()[1].Problem.Should().BeNull();
        volume.Invoking(each => each.Read("ONE")).Should().Throw<InvalidDataException>();
        VolumeCheck.Check(volume).Should().NotBeEmpty();

        // What MyDOS calls a directory, but not of its eight sectors.
        byte[] other = [.. image];
        other[Directory] = 0x10;
        volume = Open(other, isWhole: false);
        volume.Problems.Should().ContainSingle();
        volume.Invoking(each => each.Write("NEW", [1])).Should().Throw<InvalidDataException>();
        volume.Read("TWO").Should().HaveCount(300);

        // One being written when the machine stopped, and a disk that is no DOS 2's.
        byte[] open = [.. image];
        open[Directory] = 0x43;
        Open(open, isWhole: false).List()[0].Problem.Should().Contain("never closed");
        image[16 + (359 * 128)] = 3;
        MediaRecognizer.Read(image, ".atr").Should().ContainSingle().Which.Volumes.Should().BeEmpty();
        MediaRecognizer.Read(image[16..], ".xfd").Should().ContainSingle().Which.Volumes.Should().BeEmpty();
    }

    /// <summary>
    ///  A disk of DOS 1, whose full sectors have no count, is read, and not changed.
    /// </summary>
    [TestMethod]
    public void ADiskOfDos1IsRead()
    {
        byte[] image = Open(New("atari")).Write("OLD", [.. Enumerable.Range(0, 130).Select(value => (byte)value)]);
        (image[16 + (359 * 128)], image[16 + (359 * 128) + 1]) = (1, 0xC5);
        image[16 + (360 * 128)] = 0x40;
        (image[16 + (3 * 128) + 127], image[16 + (4 * 128) + 127]) = (0, 0x85);
        IMediaVolume volume = MediaRecognizer.Read(image, ".atr")[0].Volumes.Should().ContainSingle().Subject;
        volume.Should().NotBeAssignableTo<IEditableVolume>();
        volume.FileSystem.Should().Be("Atari DOS 1");
        volume.Read("OLD").Should().HaveCount(130).And.EndWith(129);
    }

    /// <summary>
    ///  An ATX, whose sectors have places on their tracks, is read, with a warning of a file that has a bad one.
    /// </summary>
    [TestMethod]
    public void AnAtxIsRead()
    {
        byte[] image = Open(New("atari")).Write("ONE", new byte[300]);
        image = Open(image).Write("TWO", [1, 2]);
        const int Sectors = 18;
        const int Data = 32 + 8 + (Sectors * 8) + 8;
        const int Record = Data + (Sectors * 128) + 8;
        byte[] atx = AtariTracksTests.Image(
            0,
            0,
            [.. from track in Enumerable.Range(0, 40)
                select (track, (AtxTestSector[])[.. from sector in Enumerable.Range(0, Sectors)
                    select new AtxTestSector((byte)(sector + 1), 0, sector * 1400, 0)])]);

        for (int track = 0; track < 40; track++)
        {
            image.AsSpan(16 + (track * Sectors * 128), Sectors * 128).CopyTo(atx.AsSpan(48 + (track * Record) + Data));
        }

        IMediaVolume volume = MediaRecognizer.Read(atx, ".atx")[0].Volumes.Should().ContainSingle().Subject;
        volume.Should().NotBeAssignableTo<IEditableVolume>();
        volume.Problems.Should().BeEmpty();
        ((Action)(() => NewImage.Create(Kind("atari"), ".atr", system: volume))).Should().Throw<ArgumentException>().WithMessage("*only reads*");
        volume.List().Select(file => (file.Path, file.Problem)).Should().Equal(("ONE", null), ("TWO", null));
        volume.Read("ONE").Should().HaveCount(300);

        // Sector 5 has a bad checksum.
        atx[48 + 32 + 8 + (4 * 8) + 1] = 0x08;
        volume = MediaRecognizer.Read(atx, ".atx")[0].Volumes[0];
        volume.List()[0].Problem.Should().Contain("did not read");
        volume.List()[1].Problem.Should().BeNull();
    }

    /// <summary>
    ///  Text converts both ways, with the Atari's line ends, tabs and characters, and is edited in place.
    /// </summary>
    [TestMethod]
    public void TextConverts()
    {
        ConvertedFile text = TextConversion.FromLocal(Dos, "notes.txt", Encoding.UTF8.GetBytes("One\ttwo ♦\n{End}\n"))
            ?? throw new AssertFailedException("No text.");

        text.Contents.Should().Equal([.. "One"u8, 0x7F, .. "two `"u8, 0x9B, .. "?End?"u8, 0x9B]);
        text.Problem.Should().Contain("2 characters");
        MediaFile file = new("NOTES.TXT", "NOTES.TXT", "");
        FilePreview.Of(Dos, file, text.Contents).Text.Should().Be("One\ttwo ♦\n?End?\n");

        // In inverse video, and with a heart, whose code is a graphic's.
        byte[] stored = [0xC8, 0xE9, (byte)'!', 0x01, 0x9B, .. new string('x', 80).Select(character => (byte)character), 0x9B];
        FilePreview.Of(Dos, file, stored).Text.Should().StartWith("Hi!\\x01\n");
        FileText edited = FileText.Open(Dos, file, stored);
        edited.Text.Should().StartWith("\\xC8\\xE9!\\x01\nx");
        edited.ToContents(edited.Text, out _).Should().Equal(stored);
        edited.ToContents("♠\t|\\\n", out _).Should().Equal((byte)'{', 0x7F, (byte)'|', (byte)'\\', 0x9B);
        edited.ToContents("a}", out IReadOnlyList<BasicDiagnostic> problems).Should().BeNull();
        problems.Should().ContainSingle();
        AtariFiles volume = Open(Open(New("atari")).Write("NOTES.TXT", stored));
        HostFile copy = TextConversion.Readable(volume, volume.List()[0]);
        copy.Name.Should().Be("NOTES.TXT");
        copy.Problem.Should().Contain("2 characters in inverse video").And.Contain("\\x");
        ConvertedFile other = TextConversion.Between(Dos, file, stored, "CP/M", "NOTES.TXT") ?? throw new AssertFailedException("No text.");
        other.Problem.Should().Contain("inverse video");
        Encoding.ASCII.GetString(other.Contents).Should().StartWith("Hi!?\r\nxxx");

        // ASCII that another computer left there is edited as that.
        byte[] ascii = "{One}\r\n\tTwo\r\n"u8.ToArray();
        FilePreview.Of(Dos, file, ascii).Text.Should().Be("{One}\n\tTwo\n");
        FileText.Open(Dos, file, ascii).ToContents("{1}\n", out _).Should().Equal("{1}\r\n"u8.ToArray());
    }

    /// <summary>
    ///  A listing becomes the file that Atari BASIC loads and back, and a line that is not changed keeps its tokens and
    ///  the numbers of its variables.
    /// </summary>
    [TestMethod]
    public void ProgramsConvert()
    {
        ConvertedFile program = TextConversion.FromLocal(Dos, "sums.bas", "10 A=2:BB=3\n20 PRINT A+BB\n30 GOTO 20\n"u8.ToArray())
            ?? throw new AssertFailedException("No program.");

        (program.Name, program.Type, program.Address, program.Problem).Should().Be(("sums.BAS", null, null, null));
        MediaFile file = new("SUMS.BAS", "SUMS.BAS", "");
        FileText text = FileText.Open(Dos, file, program.Contents);
        text.Dialect.Should().Be("Atari BASIC");
        text.Warning.Should().BeNull();
        text.Text.Should().Be("10 A=2:BB=3\n20 PRINT A+BB\n30 GOTO 20\n");
        text.ToContents("20 PRINT A+BB\n5 CC=1:BB=9\n", out _).Should().NotBeNull();
        byte[] changed = text.ToContents("5 CC=1:BB=9\n20 PRINT A+BB\n", out _) ?? throw new AssertFailedException("Not stored.");
        FileText.Open(Dos, file, changed).Text.Should().Be("5 CC=1:BB=9\n20 PRINT A+BB\n");
        text.ToContents("10 PRINT (\n", out IReadOnlyList<BasicDiagnostic> problems).Should().BeNull();
        problems.Should().NotBeEmpty();
        AtariFiles volume = Open(Open(New("atari")).Write("SUMS.BAS", program.Contents));
        HostFile listing = TextConversion.Readable(volume, volume.List()[0]);
        (listing.Name, listing.Problem).Should().Be(("SUMS.BAS", null));
        Encoding.UTF8.GetString(listing.Contents).Should().Contain("20 PRINT A+BB");

        // The debugger's copy into a machine has the names of the variables.
        string disk = Path.Join(_folder, "sums.atr");
        File.WriteAllBytes(disk, Open(New("atari")).Write("SUMS.BAS", program.Contents));
        BasicProgram loaded = BasicDiskFiles.Read(disk, number: null, "SUMS.BAS", BasicDialect.AtariBasic);
        loaded.ToImage().Should().Equal(program.Contents);

        // A protected one's names are all one character, or none, and the lines that are kept would have others' types.
        byte[] secret = TextConversion.FromLocal(Dos, "a.bas", "10 DIM A$(5):BC=1\n"u8.ToArray())?.Contents ?? [];
        secret.AsSpan(14, 4).Fill(0x9B);
        FilePreview.Of(Dos, file, secret).Dialect.Should().Be("Atari BASIC");
        Action open = () => FileText.Open(Dos, file, secret);
        open.Should().Throw<NotSupportedException>().WithMessage("*protected*");
        secret.AsSpan(14, 4).Clear();
        open.Should().Throw<NotSupportedException>().WithMessage("*protected*");
        File.WriteAllBytes(disk, Open(New("atari")).Write("SECRET", secret));
        ((Action)(() => BasicDiskFiles.Read(disk, number: null, "SECRET", BasicDialect.AtariBasic)))
            .Should().Throw<InvalidOperationException>().WithMessage("*protected*");

        // Two variables with the same name, or with characters that no name has.
        secret = TextConversion.FromLocal(Dos, "a.bas", "10 A=1:B=2\n20 PRINT B\n"u8.ToArray())?.Contents ?? [];
        foreach (byte name in new byte[] { 'A' + 0x80, 0x9B })
        {
            secret.AsSpan(14, 2).Fill(name);
            open.Should().Throw<NotSupportedException>().WithMessage("*protected*");
        }

        // One of Turbo-BASIC XL's, whose statements have more tokens, is its bytes.
        int statement = program.Contents.AsSpan().LastIndexOf(new byte[] { 0x1E, 0x00 }) + 4;
        program.Contents[statement] = 0x40;
        FilePreview.Of(Dos, file, program.Contents).Kind.Should().Be(FilePreviewKind.Bytes);
    }

    /// <summary>
    ///  A binary file's parts are shown as instructions at their own addresses.
    /// </summary>
    [TestMethod]
    public void BinaryFilesShowTheirParts()
    {
        byte[] program = [0xFF, 0xFF, 0x00, 0x06, 0x02, 0x06, 0xEE, 0xC8, 0x02, 0xFF, 0xFF, 0x00, 0x40, 0x00, 0x40, 0x60, 0xE0, 0x02, 0xE1, 0x02, 0x00, 0x06];
        string code = CodeListing.Of(Dos, new("RUN.COM", "RUN.COM", ""), program).Text;
        code.Should().Contain("0600").And.Contain("INC $02C8").And.Contain("4000").And.Contain("RTS");
    }

    /// <summary>
    ///  The command line makes a disk, puts text and a file on it, and lists it.
    /// </summary>
    [TestMethod]
    public void TheCommandLineChangesADisk()
    {
        string disk = Path.Join(_folder, "work.atr");
        string notes = Path.Join(_folder, "notes.txt");
        File.WriteAllText(notes, "Hello\n");
        using StringWriter output = new();
        MediaCommand.Run(["new", disk, "atari"], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["put", disk, notes, "--text"], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["ls", disk], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["map", disk], output, output).Should().Be(0, output.ToString());
        output.ToString().Should().Contain("NOTES.TXT").And.Contain("Atari DOS 2").And.Contain("SSS#");
        Open(File.ReadAllBytes(disk)).Read("NOTES.TXT").Should().Equal([.. "Hello"u8, 0x9B]);
        ImageConverter.All(File.ReadAllBytes(disk), ".atr", MediaRecognizer.Read(File.ReadAllBytes(disk), ".atr")[0])
            .Select(image => image.Format).Should().Equal("XFD");
    }

    /// <summary>
    ///  The Atari starts from a disk that was made with DOS 2.0S's system, runs and lists what was written, and what it
    ///  saves and deletes is read back.
    /// </summary>
    [TestMethod]
    public void TheAtariUsesTheDisk()
    {
        IMediaVolume master = MediaRecognizer.Read(AtariDiskTests.MasterDisk(), ".atr")[0].Volumes[0];
        AtariFiles volume = Open(NewImage.Create(Kind("atari"), ".atr", system: master));
        volume.List().Select(file => file.Path).Should().Equal("DOS.SYS", "DUP.SYS");
        ConvertedFile program = TextConversion.FromLocal(Dos, "sums.bas", "10 PRINT \"SUM \";2+2\n"u8.ToArray())
            ?? throw new AssertFailedException("No program.");

        volume = Open(volume.Write("GONE.DAT", new byte[700]));
        volume = Open(volume.Write("SUMS.BAS", program.Contents));
        volume = Open(volume.Write("KEEP.DAT", [1, 2, 3], new(Locked: true)));
        volume = Open(volume.Delete("GONE.DAT"));

        // DOS.SYS goes elsewhere, and the boot sectors follow it.
        volume = Open(volume.Write("DOS.SYS", volume.Read("DOS.SYS"), overwrite: true));
        volume = Open(volume.Rename("DOS.SYS", "OLD.SYS"));
        volume.ReadSector(0)[14].Should().Be(0);
        volume = Open(volume.Write("FILLER", new byte[100]));
        volume = Open(volume.Write("DOS.SYS", volume.Read("OLD.SYS")));
        volume = Open(volume.Delete("OLD.SYS"));

        AtariMachine machine = new(
            AtariMachineTests.Roms(),
            left: AtariMachineTests.Basic('C'),
            diskDrives: 1,
            driveKind: AtariDiskDriveKind.CommandLevel);

        machine.Drives[0].Insert(AtariDisk.Load(volume.Write("LAST", [1])), "built.atr");
        AtariMachineTests.RunToReady(machine);
        AtariMachineTests.Type(machine, "RUN \"D:SUMS.BAS\"\r");
        Wait("SUM 4");
        AtariMachineTests.Type(machine, "DIM A$(30):OPEN #1,6,0,\"D:*.*\":FOR I=1 TO 7:INPUT #1,A$:? A$:NEXT I:CLOSE #1\r");
        string text = Wait("FREE SECTORS");
        text.Should().Contain("  DOS     SYS 039").And.Contain("  SUMS    BAS 001").And.Contain("* KEEP    DAT 001");
        AtariMachineTests.Type(machine, "SAVE \"D:AGAIN.BAS\":XIO 33,#1,0,0,\"D:LAST\":? 6*7;\"X\"\r");
        Wait("42X");
        AtariMachineTests.Type(machine, "XIO 33,#1,0,0,\"D:KEEP.DAT\"\r");
        Wait("ERROR-   167");
        AtariDisk disk = (AtariDisk?)machine.Drives[0].Disk ?? throw new AssertFailedException("Drive 1 is empty.");
        AtariFiles after = Open(disk.ToAtr());
        after.List().Select(file => file.Path).Should().Contain(["AGAIN.BAS", "KEEP.DAT"]).And.NotContain("LAST");
        FileText.Open(Dos, after.List().First(file => file.Path == "AGAIN.BAS"), after.Read("AGAIN.BAS")).Warning.Should().BeNull();
        after.Deleted().Select(file => file.Path).Should().Contain("LAST");

        string Wait(string line)
        {
            string[] screen = AtariMachineTests.RunUntil(machine, shown => shown.Contains(line, StringComparison.Ordinal), seconds: 60);
            string shown = string.Join('\n', screen);
            shown.Should().Contain(line);
            return shown;
        }
    }

    private static NewImageKind Kind(string id) => NewImage.Kinds.First(kind => kind.Id == id);

    private static byte[] New(string kind, string extension = ".atr") => NewImage.Create(Kind(kind), extension);

    private static AtariFiles Files(byte[] image, string extension = ".atr") =>
        MediaRecognizer.Read(image, extension)[0].Volumes.Should().ContainSingle().Which.Should().BeOfType<AtariFiles>().Subject;

    // Reads a disk that has nothing wrong with it.
    private static AtariFiles Open(byte[] image, string extension = ".atr", bool isWhole = true)
    {
        AtariFiles volume = Files(image, extension);
        if (isWhole) { VolumeCheck.Check(volume).Should().BeEmpty(); }
        return volume;
    }
}
