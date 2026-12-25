// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Trs80;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Text and BASIC programs converted as they are copied to an image, from one, and between two.
/// </summary>
[TestClass]
public class TextConversionTests
{
    private const string Program = "10 PRINT \"HELLO\"\n20 GOTO 10\n";

    private const string Sum = "10 A=6:B=7\n20 PRINT \"SUM IS\";A*B\n";
    private const string Answer = "SUM IS 42";

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-text-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A listing becomes a program of the system's BASIC, which reads as one there and comes back as the same listing,
    ///  and so does text.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="program">The program's path on it.</param>
    /// <param name="dialect">The dialect the listing says it is in when it comes back.</param>
    /// <param name="text">The text file's path on it.</param>
    [TestMethod]
    [DataRow("dos33", ".dsk", "HELLO", "applesoft", "NOTES.TXT")]
    [DataRow("dos32", ".d13", "HELLO", "applesoft", "NOTES.TXT")]
    [DataRow("prodos", ".po", "HELLO", "applesoft", "NOTES.TXT")]
    [DataRow("rsdos", ".dsk", "HELLO.BAS", "colorbasic", "NOTES.TXT")]
    [DataRow("ldos", ".dmk", "HELLO/BAS", "level2", "NOTES/TXT")]
    [DataRow("trsdos6", ".dmk", "HELLO/BAS", null, "NOTES/TXT")]
    [DataRow("cpm-altair", ".dsk", "HELLO.BAS", "mbasic", "NOTES.TXT")]
    [DataRow("msx", ".dsk", "HELLO.BAS", "msx", "NOTES.TXT")]
    [DataRow("pascal", ".po", "HELLO.BAS.TEXT", null, "NOTES.TEXT")]
    [DataRow("alto", ".dsk", "hello.bas", null, "notes.txt")]
    [DataRow("commodore", ".d64", "HELLO", "cbmbasic", "NOTES.TXT")]
    public void LocalFilesComeBack(string kind, string extension, string program, string? dialect, string text)
    {
        const string Notes = "Two lines,\n  and a tab\there\n";
        ImageEdit edit = New(kind, extension);
        VolumeImport import = Import(edit, copy => copy.Files([Write("hello.bas", Program), Write("notes.txt", Notes.ReplaceLineEndings("\r\n"))], ""));
        import.Problems.Should().BeEmpty();
        import.Conversions.Should().Be(2);
        IMediaVolume volume = Volume(edit);
        volume.List().Select(file => file.Path).Should().Contain([program, text]);
        FilePreview.Of(volume.FileSystem, Find(volume, program), volume.Read(program)).Kind
            .Should().Be(dialect is null ? FilePreviewKind.Text : FilePreviewKind.Listing);

        if (kind == "commodore") { Find(volume, program).Address.Should().Be(0x0801); }
        HostFile copy = TextConversion.Readable(volume, Find(volume, program));
        string listing = Encoding.UTF8.GetString(copy.Contents);
        (dialect is null ? listing : listing[(listing.IndexOf('\n', StringComparison.Ordinal) + 1)..]).Should().Be(Program);
        if (dialect is not null)
        {
            listing.Should().Contain($"retrocore {dialect}\n");
            copy.Name.ToUpperInvariant().Should().Be("HELLO.BAS");
        }

        HostFile notes = TextConversion.Readable(volume, Find(volume, text));
        Encoding.UTF8.GetString(notes.Contents).Should().Be(Notes);
        notes.Name.ToUpperInvariant().Should().Be("NOTES.TXT");

        // The listing says its own dialect now.
        ConvertedFile again = Converted(volume.FileSystem, "HELLO.bas", copy.Contents);
        volume.Read(program)[..again.Contents.Length].Should().Equal(again.Contents);
        again.Problem.Should().BeNull();
    }

    /// <summary>
    ///  Text has each system's own line ends and characters.
    /// </summary>
    /// <param name="fileSystem">The system.</param>
    /// <param name="stored">The bytes of A, a line's end and B, in hex.</param>
    [TestMethod]
    [DataRow("DOS 3.3", "C18DC2")]
    [DataRow("SOS", "410D42")]
    [DataRow("LS-DOS 6.3", "410D42")]
    [DataRow("Alto", "410D42")]
    [DataRow("HFS", "410D42")]
    [DataRow("Commodore DOS 2", "410D42")]
    [DataRow("CP/M (SoftCard)", "410D0A421A1A1A")]
    [DataRow("FAT12", "410D0A42")]
    [DataRow("MSX-DOS", "410D0A421A")]
    public void TextIsTheSystemsOwn(string fileSystem, string stored)
    {
        byte[] contents = Converted(fileSystem, "a.txt", [0xEF, 0xBB, 0xBF, .. "A\nB"u8]).Contents;
        Convert.ToHexString(contents).Should().StartWith(stored);
        if (fileSystem.StartsWith("CP/M", StringComparison.Ordinal)) { contents.Length.Should().Be(128); }
    }

    /// <summary>
    ///  A listing that names another of the system's BASICs is a program in that.
    /// </summary>
    [TestMethod]
    public void AListingNamesItsBasic()
    {
        const string Integer = "10 PRINT 5 MOD 2\n";
        ConvertedFile named = Converted("DOS 3.3", "SUMS.integer.bas", Encoding.UTF8.GetBytes(Integer));
        named.Name.Should().Be("SUMS");
        named.Type.Should().Be("$FA");
        ConvertedFile pragma = Converted("DOS 3.3", "SUMS.bas", Encoding.UTF8.GetBytes($"REM retrocore integer\n{Integer}"));
        pragma.Contents.Should().Equal(named.Contents);

        // A dot in a name is not a dialect's.
        Converted("ProDOS", "GAME.V2.bas", Encoding.UTF8.GetBytes(Program)).Name.Should().Be("GAME.V2");
        Converted("SOS", "GAME.bas", Encoding.UTF8.GetBytes(Program)).Type.Should().Be("$09");
    }

    /// <summary>
    ///  A listing that is no program there is copied as text, and why is said.
    /// </summary>
    /// <param name="fileSystem">The system.</param>
    /// <param name="listing">The listing.</param>
    /// <param name="problem">What is said.</param>
    [TestMethod]
    [DataRow("DOS 3.3", "10 PRINT 1\n10 PRINT 2\n", "Line 2:*copied as text.")]
    [DataRow("DOS 3.3", "10 ' retrocore level2\n20 PRINT 1\n", "*Level II BASIC, which DOS 3.3 does not have*")]
    [DataRow("CP/M (SoftCard)", "PRINT 1\nEND\n", "*lines without numbers*")]
    public void AListingThatDoesNotConvertIsText(string fileSystem, string listing, string problem)
    {
        ConvertedFile file = Converted(fileSystem, "A.bas", Encoding.UTF8.GetBytes(listing));
        file.Problem.Should().Match(problem);
        file.Type.Should().Be(fileSystem == "DOS 3.3" ? "TXT" : null);
    }

    /// <summary>
    ///  Characters that the system does not have are marked, and files that are not text are copied as they are.
    /// </summary>
    [TestMethod]
    public void WhatDoesNotConvertIsSaid()
    {
        ConvertedFile file = Converted("ProDOS", "a.txt", "one\n“two”"u8.ToArray());
        file.Problem.Should().Be("2 characters, the first on line 2, are not in ProDOS's text, and became '?'.");
        file.Contents.Should().Equal("one\r?two?"u8.ToArray());
        TextConversion.FromLocal("ProDOS", "a.txt", [0x41, 0xFF]).Should().BeNull();
        TextConversion.FromLocal("ProDOS", "a.bas", [0x41, 0]).Should().BeNull();
        TextConversion.FromLocal("CP/M (SoftCard)", "a.txt", [0x41, 0x1A]).Should().BeNull();
        TextConversion.FromLocal("Macintosh HFS", "a.txt", [0x41]).Should().BeNull();
    }

    /// <summary>
    ///  Between systems text converts, and a program becomes a listing where its BASIC is not; when it is not asked for,
    ///  or both keep a file the same way, it is copied as it is stored.
    /// </summary>
    [TestMethod]
    public void FilesConvertBetweenImages()
    {
        ImageEdit dos = New("dos33", ".dsk");
        Import(dos, copy => copy.Files([Write("hello.bas", Program), Write("notes.txt", "One\nTwo\n")], ""));
        IMediaVolume from = Volume(dos);

        ImageEdit cpm = New("cpm-altair", ".dsk");
        List<string> asked = [];
        VolumeImport import = Import(
            cpm,
            copy => copy.Files(from, from.List(), ""),
            path =>
            {
                asked.Add(path);
                return true;
            });

        asked.Should().ContainSingle();
        import.Conversions.Should().Be(2);
        import.Untyped.Should().Be(0);
        IMediaVolume to = Volume(cpm);
        Encoding.ASCII.GetString(to.Read("HELLO")).TrimEnd('\x1A').Should().Be(Program.ReplaceLineEndings("\r\n"));
        Encoding.ASCII.GetString(to.Read("NOTES.TXT")).TrimEnd('\x1A').Should().Be("One\r\nTwo\r\n");

        ImageEdit stored = New("cpm-altair", ".dsk");
        Import(stored, copy => copy.Files(from, from.List(), ""), _ => false).Conversions.Should().Be(0);
        Volume(stored).Read("HELLO")[..from.Read("HELLO").Length].Should().Equal(from.Read("HELLO"));

        // ProDOS has AppleSoft too, but not DOS's high bits.
        ImageEdit proDos = New("prodos", ".po");
        Import(proDos, copy => copy.Files(from, from.List(), ""), _ => true).Conversions.Should().Be(1);
        Volume(proDos).Read("HELLO").Should().Equal(from.Read("HELLO"));
        Volume(proDos).Read("NOTES.TXT").Should().Equal("One\rTwo\r"u8.ToArray());

        ImageEdit same = New("dos33", ".dsk");
        Import(same, copy => copy.Files(from, from.List(), ""), _ => throw new InvalidOperationException()).Copies.Should().Be(2);
    }

    /// <summary>
    ///  Page breaks stay, and what a CP/M file's last records held before does not count.
    /// </summary>
    [TestMethod]
    public void TextKeepsItsPages()
    {
        MediaFile file = new("A.DOC", "A.DOC", "DOC", 128);
        byte[] contents = [.. "One\r\n\fTwo\r\n\x1A"u8, 0, 0, 0x41, 0x1A];
        ConvertedFile copy = TextConversion.Between("CP/M (SoftCard)", file, contents, "RS-DOS", "A.DOC") ?? throw new AssertFailedException("It was not converted.");
        copy.Contents.Should().Equal("One\r\fTwo\r"u8.ToArray());
        copy.Problem.Should().BeNull();
    }

    /// <summary>
    ///  Bytes that are no characters are said, and a move leaves the original of a file that lost some.
    /// </summary>
    [TestMethod]
    public void WhatAnotherSystemLacksIsSaid()
    {
        ImageEdit coco = New("rsdos", ".dsk");
        VolumeEditor editor = new(coco, 1);
        editor.Change(volume => volume.Write("BOX.TXT", [0x8F, 0x41, 0x0D], new("TEXT ASCII")));
        editor.Change(volume => volume.Write("PLAIN.TXT", [0x41, 0x0D], new("TEXT ASCII")));
        editor.Commit("Files");
        IMediaVolume from = Volume(coco);
        HostFile readable = TextConversion.Readable(from, Find(from, "BOX.TXT"));
        Encoding.UTF8.GetString(readable.Contents).Should().Be("\\x8FA\n");
        readable.Problem.Should().StartWith("A byte that is no character");

        VolumeImport import = Import(New("cpm-altair", ".dsk"), copy => copy.Files(from, from.List(), ""), _ => true);
        import.Conversions.Should().Be(2);
        import.Copied.Select(file => file.Name).Should().Equal("PLAIN.TXT");
        import.Problems.Should().ContainSingle().Which.Problem.Should().Contain("became '?'");
    }

    /// <summary>
    ///  A program that becomes text has its own characters there, not the escapes of the text form.
    /// </summary>
    [TestMethod]
    public void AListingHasTheProgramsOwnCharacters()
    {
        byte[] listing = Encoding.UTF8.GetBytes("' retrocore level2\n10 PRINT \"{{{$8F}\"\n");
        ConvertedFile text = Converted("LS-DOS 6.3", "A.bas", listing);
        text.Contents.Should().Equal("10 PRINT \"{?\"\r"u8.ToArray());
        text.Problem.Should().Be("It is Level II BASIC, which LS-DOS 6.3 does not have, so it was copied as text. A character on line 1 is not in LS-DOS 6.3's text, and became '?'.");
        Converted("LS-DOS 6.3", "A.bas", Encoding.UTF8.GetBytes("PRINT 1\n")).Problem.Should().Contain("without numbers");
    }

    /// <summary>
    ///  Machine code after a program's end is said to be missing from its listing, and a move leaves the original.
    /// </summary>
    [TestMethod]
    public void WhatFollowsAProgramIsSaid()
    {
        ImageEdit dos = New("dos33", ".dsk");
        Import(dos, copy => copy.Files([Write("plain.bas", Program)], ""));
        byte[] program = Volume(dos).Read("PLAIN");
        VolumeEditor editor = new(dos, 1);
        editor.Change(volume => volume.Write("CODE", [.. program, .. "machine code"u8, 0, 0], new("A")));
        editor.Change(volume => volume.Write("STRAY", [.. program, 0x41], new("A")));
        editor.Commit("Files");
        IMediaVolume from = Volume(dos);
        TextConversion.Readable(from, Find(from, "CODE")).Problem.Should().Be("The 12 bytes after the program's end are not in its listing.");
        VolumeImport import = Import(New("rsdos", ".dsk"), copy => copy.Files(from, from.List(), ""), _ => true);
        import.Copied.Select(file => file.Name).Should().BeEquivalentTo("PLAIN", "STRAY");
    }

    /// <summary>
    ///  A Commodore file's type is its copy's extension, on the way out and in, and goes with it to another disk.
    /// </summary>
    [TestMethod]
    public void CommodoreTypesAreExtensions()
    {
        ImageEdit edit = New("commodore", ".g64");
        string[] names = ["game.prg", "DATA.Seq", "own.usr", "read.me", "a%2Fb.prg"];
        VolumeImport import = Import(edit, copy => copy.Files([.. names.Select(name => Write(name, "ONE\r"))], ""));
        import.Problems.Should().BeEmpty();
        IMediaVolume from = Volume(edit);
        (string, string)[] expected = [("GAME", "PRG"), ("DATA", "SEQ"), ("OWN", "USR"), ("READ.ME", "SEQ"), ("A/B", "PRG")];
        from.List().Select(file => (file.Name, file.Type)).Should().Equal(expected);
        from.List().Select(file => from.Export(file.Path).Name).Should().Equal("GAME.prg", "DATA.seq", "OWN.usr", "READ.ME.seq", "A%2FB.prg");

        ImageEdit other = New("commodore", ".d64");
        Import(other, copy => copy.Files(from, from.List(), "")).Untyped.Should().Be(0);
        Volume(other).List().Select(file => (file.Name, file.Type)).Should().Equal(expected);
    }

    /// <summary>
    ///  Text that both systems keep the same way gets the other's type for it, with nothing to ask; and a name of LDOS's
    ///  gives the type that its extension does.
    /// </summary>
    [TestMethod]
    public void TextKeepsItsType()
    {
        ImageEdit ldos = New("ldos", ".dmk");
        Import(ldos, copy => copy.Files([Write("notes.txt", "A\nB\n"), Write("sum.bas", Sum)], ""));
        IMediaVolume from = Volume(ldos);
        ImageEdit proDos = New("prodos", ".po");
        Import(proDos, copy => copy.Files(from, [Find(from, "NOTES/TXT")], ""), _ => throw new InvalidOperationException()).Conversions.Should().Be(0);
        Volume(proDos).List().Single().Type.Should().Be("TXT");
        ImageEdit coco = New("rsdos", ".dsk");
        Import(coco, copy => copy.Files(from, [Find(from, "SUM/BAS")], ""), _ => true);
        Volume(coco).List().Single().Type.Should().Be("BASIC ASCII");
    }

    /// <summary>
    ///  Spaces and page breaks at a line's end stay in Pascal's text, and CP/M's end mark within text is said.
    /// </summary>
    [TestMethod]
    public void ControlCodesAreKeptOrSaid()
    {
        MediaFile file = new("A", "A", "T", 8);
        byte[] contents = [.. "A  \r\f\rB\x1A,C\r"u8];
        ConvertedFile pascal = TextConversion.Between("DOS 3.3", file, contents, "Apple Pascal", "A") ?? throw new AssertFailedException("It was not converted.");
        PascalTextFile.Read(pascal.Contents).Should().Be("A  \n\f\nB\x1A,C\n");
        ConvertedFile cpm = TextConversion.Between("DOS 3.3", file, contents, "CP/M (SoftCard)", "A") ?? throw new AssertFailedException("It was not converted.");
        cpm.Problem.Should().StartWith("A character on line 3");
    }

    /// <summary>
    ///  Every warning about a listing is said, and one that the system's file cannot hold is refused.
    /// </summary>
    [TestMethod]
    public void WhatAListingLacksIsSaid()
    {
        Converted("DOS 3.3", "A.bas", "20 PRINT\n10 PRINT\n30\n"u8.ToArray()).Problem.Should().Contain("Line 2:").And.Contain("Line 3:");
        byte[] tooLong = Encoding.ASCII.GetBytes($"10 REM {new string('A', 260)}\n");
        FluentActions.Invoking(() => TextConversion.FromLocal("SOS", "A.bas", tooLong)).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A line too long for Pascal's pages leaves the file as it is stored, and a name that changes is said.
    /// </summary>
    [TestMethod]
    public void PascalTakesNoLongLines()
    {
        ImageEdit dos = New("dos33", ".dsk");
        Import(dos, copy => copy.Files([Write("LONG#040000", new string('A', 2000)), Write("NOTES#040000", "A\r")], ""));
        IMediaVolume from = Volume(dos);
        ImageEdit pascal = New("pascal", ".po");
        VolumeImport import = Import(pascal, copy => copy.Files(from, from.List(), ""), _ => true);
        import.Copies.Should().Be(2);
        import.Problems.Select(problem => problem.Problem).Should().ContainMatch("*1,022 characters*copied as it is stored.");
        import.Renamed.Should().Contain(("NOTES", "NOTES.TEXT"));
    }

    /// <summary>
    ///  A file that is neither text nor a program keeps its exact copy, and so does a text file of records.
    /// </summary>
    [TestMethod]
    public void OtherFilesAreCopiedExactly()
    {
        ImageEdit edit = New("dos33", ".dsk");
        Import(
            edit,
            copy => copy.Files(
                [Write("DATA#062000", "\x01\x02\x03"), Write("RECORDS#040000", "A\0\0B")],
                ""));

        IMediaVolume volume = Volume(edit);
        VolumeCopy copy = new(volume) { Readable = true };
        copy.Directory("", Path.Join(_folder, "out"));
        copy.Copies.Select(Path.GetFileName).Should().BeEquivalentTo("DATA#062000", "RECORDS#040000");
    }

    /// <summary>
    ///  An Apple II's DOS runs a converted program.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void AppleIIRunsAConvertedProgram()
    {
        byte[] master = Real("iie-disks/DOS 3.3 System Master - 680-0210-A (1982).dsk");
        IMediaVolume system = MediaRecognizer.Read(master, ".dsk")[0].Volumes[0];
        byte[] made = NewImage.Create(NewImage.Kinds.Single(each => each.Id == "dos33"), ".dsk", system: system);
        Apple2Machine machine = Apple2CpmTests.Boot(WithSum(made, ".dsk"), "sum", Apple2Model.IIeEnhanced);
        Apple2CpmTests.RunUntil(machine, "]", seconds: 60);
        Apple2CpmTests.Type(machine, "NEW\rRUN SUM\r");

        // AppleSoft puts no space before a number.
        Apple2CpmTests.RunUntil(machine, "SUM IS42", seconds: 30);
    }

    /// <summary>
    ///  A Color Computer's Disk BASIC runs a converted program, and loads the text of one.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void ColorComputerRunsAConvertedProgram()
    {
        byte[] image = WithSum(JvcFormat.Write(JvcFormat.Formatted()), ".dsk");
        ConvertedFile text = TextConversion.Between("CP/M (SoftCard)", new("T.TXT", "T.TXT", "TXT", 1), Encoding.ASCII.GetBytes(Sum), "RS-DOS", "TEXT.BAS")
            ?? throw new AssertFailedException("The text was not converted.");

        text.Type.Should().Be("BASIC ASCII");
        image = ((IEditableVolume)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0]).Write(text.Name, text.Contents, new(text.Type));
        CocoMachine machine = CocoDiskTests.Create(CocoModel.Coco2);
        machine.Bus.DiskController?.Drives[0].Insert(JvcFormat.Read(image), "sum", "dsk");
        foreach (string name in (string[])["sum", "text"])
        {
            CocoMachineTests.Type(machine, $"cls:run \"{name}\"\r");
            CocoDiskTests.WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
            CocoMachineTests.Screen(machine).Should().Contain(Answer);
        }
    }

    /// <summary>
    ///  MBASIC under CP/M runs a converted program.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void MbasicRunsAConvertedProgram()
    {
        AltairMachine machine = AltairDiskTests.Booted(WithSum(Real("altair-disk/cpm22b-56k.dsk"), ".dsk"), "sum");
        AltairDiskTests.Type(machine, "MBASIC SUM");
        machine.Run(10 * AltairTiming.ClockHertz);
        AltairDiskTests.Screen(machine).Should().Contain(Answer);
    }

    /// <summary>
    ///  LDOS's Disk BASIC runs a converted program, and TRSDOS 6's the text of one.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="system">The system's disk.</param>
    /// <param name="kind">The kind of disk the program is on.</param>
    /// <param name="basic">The command that starts BASIC.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk", "ldos", "LBASIC")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "trsdos6", "BASIC")]
    public void DiskBasicRunsAConvertedProgram(Trs80Model3Variant variant, string system, string kind, string basic)
    {
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(Real($"trs80-disks/{system}"), Path.GetExtension(system));
        Trs80Model3Machine machine = Trs80Model3OracleTests.Create(variant, disk, system, format);
        byte[] made = NewImage.Create(NewImage.Kinds.Single(each => each.Id == kind), ".dmk", "WORK");
        machine.Drives[1].Insert(DmkFormat.Read(WithSum(made, ".dmk")), "sum.dmk", "DMK");
        Trs80Model3OracleTests.Run(machine, [(15, "11/14/86\r"), (18, "\r"), (22, $"{basic}\r"), (40, "RUN \"SUM/BAS:1\"\r")], finish: 50);
        int cells = (machine.Bus.Video.Eighty ? 80 : 64) * machine.Bus.Video.Rows;
        string.Concat(Enumerable.Range(0, cells).Select(cell => (char)(machine.Bus.Video.Read(cell) & 0x7F))).Should().Contain(Answer);
    }

    // An image with the program SUM converted on it.
    private static byte[] WithSum(byte[] image, string extension)
    {
        IEditableVolume volume = (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
        ConvertedFile file = Converted(volume.FileSystem, "SUM.bas", Encoding.ASCII.GetBytes($"REM retrocore {Dialect(volume.FileSystem)}\n{Sum}"));
        bool trsdos = volume.FileSystem.StartsWith("TRSDOS", StringComparison.Ordinal);
        (file.Problem?[..20] ?? "").Should().Be(trsdos ? "It is Level II BASIC" : "");
        return volume.Write(file.Name, file.Contents, new(file.Type, file.Address));
    }

    private static string Dialect(string fileSystem) => fileSystem switch
    {
        "RS-DOS" => "colorbasic",
        "DOS 3.3" => "applesoft",
        _ when fileSystem.StartsWith("CP/M", StringComparison.Ordinal) => "mbasic",
        _ => "level2"
    };

    private static byte[] Real(string name)
    {
        string path = Path.Join(ExternalTestData.Root, name);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        return File.ReadAllBytes(path);
    }

    private static ConvertedFile Converted(string fileSystem, string name, byte[] contents) =>
        TextConversion.FromLocal(fileSystem, name, contents) ?? throw new AssertFailedException("It was not converted.");

    private string Write(string name, string text)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllText(path, text);
        return path;
    }

    /// <summary>
    ///  A program and a text file that are edited keep their types and addresses on every system, and read as edited.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="program">The program's path on it.</param>
    /// <param name="text">The text file's path on it.</param>
    [TestMethod]
    [DataRow("dos33", ".dsk", "HELLO", "NOTES.TXT")]
    [DataRow("dos32", ".d13", "HELLO", "NOTES.TXT")]
    [DataRow("prodos", ".po", "HELLO", "NOTES.TXT")]
    [DataRow("rsdos", ".dsk", "HELLO.BAS", "NOTES.TXT")]
    [DataRow("ldos", ".dmk", "HELLO/BAS", "NOTES/TXT")]
    [DataRow("trsdos6", ".dmk", "HELLO/BAS", "NOTES/TXT")]
    [DataRow("cpm-altair", ".dsk", "HELLO.BAS", "NOTES.TXT")]
    [DataRow("pascal", ".po", "HELLO.BAS.TEXT", "NOTES.TEXT")]
    public void EditedFilesKeepTheirTypes(string kind, string extension, string program, string text)
    {
        ImageEdit edit = New(kind, extension);
        Import(edit, copy => copy.Files([Write("hello.bas", Program), Write("notes.txt", "One\nTwo\n")], ""));
        foreach ((string path, string added) in new[] { (program, "30 END\n"), (text, "Three\n") })
        {
            VolumeEditor editor = new(edit, 1);
            MediaFile before = Find(editor.Volume, path);
            FileText open = FileText.Open(editor.Volume.FileSystem, before, editor.Volume.Read(path));
            byte[] contents = open.ToContents(open.Text + added, out _) ?? [];
            editor.Change(volume => volume.Write(path, contents, overwrite: true));
            editor.Commit("Edit").Should().BeTrue();
            IMediaVolume volume = Volume(edit);
            MediaFile after = Find(volume, path);
            (after.Type, after.TypeCode, after.Address).Should().Be((before.Type, before.TypeCode, before.Address));
            FileText.Open(volume.FileSystem, after, volume.Read(path)).Text.Should().Be(open.Text + added);
            FilePreview.Of(volume.FileSystem, after, volume.Read(path)).Text.Should().EndWith(added);
        }
    }

    private ImageEdit New(string kind, string extension)
    {
        byte[] image = NewImage.Create(NewImage.Kinds.Single(each => each.Id == kind), extension, name: null);
        string path = Path.Join(_folder, $"{Guid.NewGuid():N}{extension}");
        File.WriteAllBytes(path, image);
        return new(path, image);
    }

    private static IMediaVolume Volume(ImageEdit edit) => MediaRecognizer.Read(edit.Bytes, Path.GetExtension(edit.Path))[0].Volumes[0];

    private static MediaFile Find(IMediaVolume volume, string path) => volume.List().Single(file => file.Path == path);

    private static VolumeImport Import(ImageEdit edit, Action<VolumeImport> copy, Func<string, bool>? convert = null)
    {
        VolumeEditor editor = new(edit, 1);
        VolumeImport import = new(editor, _ => NameTaken.Refuse, convert);
        copy(import);
        editor.Commit("Copy");
        return import;
    }
}
