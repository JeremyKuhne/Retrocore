// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Basic;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Acorn;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Changes to the files of Acorn DFS disks, which the BBC Micro's own DFS then uses.
/// </summary>
[TestClass]
public sealed class AcornChangeTests
{
    private static readonly Lazy<BbcRoms> s_roms =
        new(() => BbcSdkModules.Build(Path.Join(AppContext.BaseDirectory, "Inputs", "Acorn"), filingSystem: true));

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-acorn-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A file is written, replaced, renamed, locked and deleted on either side, and the other side stays as it was.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    /// <param name="side">The side.</param>
    [TestMethod]
    [DataRow(".ssd", 0)]
    [DataRow(".dsd", 0)]
    [DataRow(".dsd", 1)]
    public void FilesChange(string extension, int side)
    {
        byte[] blank = NewImage.Create(Kind, extension, "WORK");
        SectorFiles volume = Open(blank, extension, side);
        volume.Name.Should().Be("WORK");
        volume.Space.Should().Be(new VolumeSpace(798, 800, 256, "sectors"));
        byte[] game = [.. Enumerable.Range(0, 1000).Select(value => (byte)value)];
        volume = Open(volume.Write("Game", game, new(Address: 0xFF1900, ExecutionAddress: 0x8023)), extension, side);
        volume = Open(volume.Write("$.NOTES", "HELLO\r"u8), extension, side);
        volume = Open(volume.Write("B.OWN", [1, 2, 3], new(Address: 0x2000, Locked: true)), extension, side);
        volume.List().Should().Equal(
            new MediaFile("B.OWN", "B.OWN", "", 3, Locked: true, Address: 0x2000, ExecutionAddress: 0x2000, Sectors: 1),
            new MediaFile("$.NOTES", "$.NOTES", "", 6, Address: 0, ExecutionAddress: 0, Sectors: 1),
            new MediaFile("$.Game", "$.Game", "", 1000, Address: 0xFFFF1900, ExecutionAddress: 0x8023, Sectors: 4));

        volume.Space?.Free.Should().Be(792);
        volume.Read("GAME").Should().Equal(game);

        // One replaced keeps its name and addresses, and goes in the first gap.
        volume.Invoking(each => each.Write("game", [1])).Should().Throw<IOException>();
        volume = Open(volume.Write("game", [1, 2], overwrite: true), extension, side);
        volume.List()[2].Should().Be(new MediaFile("$.Game", "$.Game", "", 2, Address: 0xFFFF1900, ExecutionAddress: 0x8023, Sectors: 1));
        volume.Map().Sectors[2].Files.Should().Equal("$.Game");

        volume.Invoking(each => each.Delete("B.OWN")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("B.OWN", "MINE")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("GAME", "notes")).Should().Throw<IOException>().WithMessage("*already has*");
        volume = Open(volume.SetLocked("b.own", locked: false), extension, side);
        volume = Open(volume.Rename("B.OWN", "MINE"), extension, side);
        volume.List()[0].Path.Should().Be("B.MINE");
        volume = Open(volume.Rename("B.MINE", "$.MINE"), extension, side);
        foreach (string path in volume.List().Select(file => file.Path))
        {
            volume = Open(volume.Delete(path), extension, side);
        }

        volume.Space?.Free.Should().Be(798);
        if (extension == ".dsd")
        {
            byte[] changed = volume.Write("LAST", [1]);
            Open(changed, extension, side).List().Should().ContainSingle();
            AcornVolumes.Sides(changed, doubleSided: true)[1 - side].Should().Equal(AcornVolumes.Sides(blank, doubleSided: true)[1 - side]);
        }
    }

    /// <summary>
    ///  A name goes to one that the DFS takes, and what the catalogue does not keep is refused.
    /// </summary>
    [TestMethod]
    public void NamesAndWhatIsRefused()
    {
        SectorFiles volume = Blank();
        volume.FitName("README").Should().Be("README");
        volume.FitName("B.README").Should().Be("B.README");
        volume.FitName("README.TXT").Should().Be("README");
        volume.FitName("$.A Long Name.txt").Should().Be("$.ALongNa");
        volume.FitName("$.A Long Name.txt", 12).Should().Be("$.ALong12");
        volume.FitName("README", 2).Should().Be("README2");
        volume.FitName("...").Should().Be("A");
        foreach (string name in new[] { "", "B.", "EIGHTLET", "A B", "A*", "\"" })
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>(name);
        }

        volume.Invoking(each => each.Write("A", [1], new("PRG"))).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("A", [1], new(Address: 0x30000))).Should().Throw<ArgumentException>().WithMessage("*$30000*");
        volume.Invoking(each => each.Write("A", [1], new(Address: -1))).Should().Throw<ArgumentException>();
        volume = Open(volume.Write("EMPTY", []));
        volume.Read("EMPTY").Should().BeEmpty();
    }

    /// <summary>
    ///  A disk takes 31 files, and none that no gap holds, and a refusal leaves it as it is.
    /// </summary>
    [TestMethod]
    public void AFullDiskRefuses()
    {
        SectorFiles volume = Blank();
        for (int file = 0; file < 31; file++)
        {
            volume = Open(volume.Write($"F{file}", new byte[25 * 256]));
        }

        volume.Invoking(each => each.Write("MORE", [1])).Should().Throw<IOException>().WithMessage("*31 files*");
        volume = Open(volume.Delete("F3"));
        volume = Open(volume.Delete("F7"));
        volume.Invoking(each => each.Write("MORE", new byte[26 * 256])).Should().Throw<IOException>().WithMessage("*no gap holds*73 are free*");
        volume = Open(volume.Write("MORE", new byte[25 * 256]));
        volume.Map().Sectors[2 + (3 * 25)].Files.Should().Equal("$.MORE");
    }

    /// <summary>
    ///  An image that leaves off the sectors at its end has only as many more as a change needs.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    /// <param name="side">The side that is changed.</param>
    /// <param name="expected">The bytes that the image then has.</param>
    [TestMethod]
    [DataRow(".ssd", 0, 13 * 256)]
    [DataRow(".dsd", 0, (20 + 3) * 256)]
    [DataRow(".dsd", 1, (30 + 3) * 256)]
    public void AShortImageStaysShort(string extension, int side, int expected)
    {
        byte[] image = NewImage.Create(Kind, extension, "WORK")[..((extension == ".ssd" ? 2 : 12) * 256)];
        SectorFiles volume = Open(image, extension, side);
        volume = Open(volume.Write("A", new byte[11 * 256]), extension, side);
        volume.SetLocked("A", locked: true).Should().HaveCount(expected);
        volume.Delete("A").Should().HaveCount(expected);
        volume.ReadSector(799).Should().OnlyContain(value => value == 0);
        byte[] last = [.. Enumerable.Repeat((byte)7, 256)];
        SectorFiles whole = Open(volume.WriteSector(799, last), extension, side);
        whole.ReadSector(799).Should().Equal(last);
        whole.Read("A").Should().Equal(new byte[11 * 256]);
    }

    /// <summary>
    ///  Files that share sectors are told apart, and files out of order are not written over.
    /// </summary>
    [TestMethod]
    public void DamageIsFoundAndRepaired()
    {
        SectorFiles volume = Blank();
        volume = Open(volume.Write("ONE", [.. Enumerable.Repeat((byte)1, 600)]));
        volume = Open(volume.Write("TWO", [.. Enumerable.Repeat((byte)2, 600)]));
        byte[] catalogue = volume.ReadSector(1);

        // TWO, the first in the catalogue, from ONE's last sector.
        catalogue[15] = 4;
        volume = Open(volume.WriteSector(1, catalogue), isWhole: false);
        VolumeFault fault = VolumeCheck.Check(volume).Should().ContainSingle().Subject;
        fault.Text.Should().Contain("$.TWO and $.ONE both have track 0, sector 4");
        byte[] one = volume.Read("ONE");
        byte[] two = volume.Read("TWO");
        volume = Open((fault.Repair ?? throw new AssertFailedException("No repair.")).Apply(volume));
        volume.Read("ONE").Should().Equal(one);
        volume.Read("TWO").Should().Equal(two);

        // ONE moved past TWO, so that the catalogue's order is not the disk's.
        volume = Blank();
        volume = Open(volume.Write("ONE", new byte[256]));
        volume = Open(volume.Write("TWO", new byte[256]));
        catalogue = volume.ReadSector(1);
        catalogue[23] = 6;
        volume = Open(volume.WriteSector(1, catalogue));
        volume.Invoking(each => each.Write("BIG", new byte[3 * 256])).Should().Throw<IOException>().WithMessage("*no gap*");
        volume = Open(volume.Write("FITS", new byte[2 * 256]));
        volume.Map().Sectors[4].Files.Should().Equal("$.FITS");

        // An entry off the disk, and a second catalogue, as Watford's DFS makes.
        catalogue = volume.ReadSector(1);
        catalogue[14] |= 3;
        catalogue[15] = 0xFF;
        volume = Open(volume.WriteSector(1, catalogue), isWhole: false);
        volume.Invoking(each => each.Write("A", [1])).Should().Throw<InvalidDataException>().WithMessage("*outside the disk*");
        VolumeCheck.Check(volume).Should().NotBeEmpty();
        byte[] watford = Blank().WriteSector(2, [.. Enumerable.Repeat((byte)0xAA, 8), .. new byte[248]]);
        watford.AsSpan(256, 256).CopyTo(watford.AsSpan(3 * 256));
        volume = Open(watford, isWhole: false);
        volume.Problems.Should().ContainSingle().Which.Should().Contain("Watford");
        volume.Map().Sectors[3].Kind.Should().Be(SectorKind.Directory);
        volume.Invoking(each => each.Write("A", [1])).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A name that is only on the disk already, as with a space in it, does not keep its file from a change or a copy.
    /// </summary>
    [TestMethod]
    public void ANameThatIsNotTakenIsKept()
    {
        SectorFiles volume = Blank();
        volume = Open(volume.Write("AxBAD", [1, 2, 3], new(Address: 0xFF1900, ExecutionAddress: 0xFF8023, Locked: true)));
        byte[] catalogue = volume.ReadSector(0);
        catalogue[9] = (byte)' ';
        volume = Open(volume.WriteSector(0, catalogue));
        const string Spaced = "$.A BAD";
        MediaFile file = volume.List().Should().ContainSingle().Subject;
        file.Path.Should().Be(Spaced);
        HostFile copy = volume.Export(Spaced);
        (string name, MediaFileOptions options) = HostFile.ParseInf(copy.Inf ?? "");
        (name, options.Address, options.ExecutionAddress, options.Locked).Should().Be((Spaced, 0xFFFF1900, 0xFFFF8023, true));
        AcornTapeFile.FromInf(copy.Inf ?? "", []).Name.Should().Be("A BAD");
        volume = Open(volume.SetLocked(Spaced, locked: false));
        volume = Open(volume.Write(Spaced, [4], overwrite: true));
        volume.List()[0].Should().Be(file with { Length = 1, Locked = false });
        VolumeEditor editor = Editor("other.ssd");
        new VolumeImport(editor, _ => NameTaken.Refuse).Files(volume, volume.List(), "");
        editor.Volume.List()[0].Should().Be(volume.List()[0] with { Path = "$.ABAD", Name = "$.ABAD" });
        volume = Open(volume.Rename(Spaced, "GOOD"));
        volume.List()[0].Path.Should().Be("$.GOOD");
    }

    /// <summary>
    ///  A file that the image cuts short is not made to seem whole.
    /// </summary>
    [TestMethod]
    public void ACutFileStaysCut()
    {
        byte[] image = Blank().Write("CUT", new byte[10 * 256])[..(6 * 256)];
        SectorFiles volume = Open(image, isWhole: false);
        volume.Invoking(each => each.Write("B", [1])).Should().Throw<InvalidDataException>().WithMessage("*ends before $.CUT*");
        Open(volume.SetLocked("CUT", locked: true), isWhole: false).List()[0].Problem.Should().Contain("ends before");
        Open(volume.Write("CUT", new byte[10 * 256], overwrite: true)).List()[0].Problem.Should().BeNull();
        volume.Invoking(each => each.WriteSector(20, new byte[256])).Should().Throw<InvalidDataException>();

        // Nor when the disk's other side makes the image longer.
        image = Open(NewImage.Create(Kind, ".dsd"), ".dsd").Write("CUT", new byte[17 * 256])[..(25 * 256)];
        Open(image, ".dsd", isWhole: false).List()[0].Problem.Should().Contain("ends before");
        volume = Open(image, ".dsd", side: 1);
        volume.Invoking(each => each.Write("B", new byte[9 * 256])).Should().Throw<InvalidDataException>().WithMessage("*ends before $.CUT*");
        Open(volume.Write("B", [1]), ".dsd", side: 1).Read("B").Should().Equal(1);
    }

    /// <summary>
    ///  A disk in a format for any machine's changes too, but not where it lacks the sectors.
    /// </summary>
    [TestMethod]
    public void ADmkChanges()
    {
        FloppyDisk disk = AcornDiskImage.Blank(80, doubleSided: true);
        byte[] image = DmkFormat.Write(disk);
        for (int side = 0; side < 2; side++)
        {
            SectorFiles volume = Files(image, ".dmk", side);
            image = volume.Write($"SIDE{side}", [.. Enumerable.Range(0, 3000).Select(value => (byte)(value + side))]);
        }

        for (int side = 0; side < 2; side++)
        {
            Files(image, ".dmk", side).Read($"SIDE{side}").Should().Equal(Enumerable.Range(0, 3000).Select(value => (byte)(value + side)));
        }

        // The first 40 tracks of the disk are enough for a change that needs no more.
        FloppyDisk half = AcornDiskImage.Blank(40);
        half.Write(half.Track(0, 0).First(sector => sector.Sector == 1), Blank().ReadSector(1), 0xFB);
        image = DmkFormat.Write(half);
        Files(Files(image, ".dmk", 0).Write("A", [1]), ".dmk", 0).Read("A").Should().Equal(1);
        Files(image, ".dmk", 0).Invoking(each => each.Write("A", [.. Enumerable.Repeat((byte)1, 500 * 256)]))
            .Should().Throw<InvalidDataException>().WithMessage("*track 40*");

        disk.Format(1, 0, []);
        Files(DmkFormat.Write(disk), ".dmk", 0).Invoking(each => each.Write("LONG", [.. Enumerable.Repeat((byte)1, 3000)]))
            .Should().Throw<InvalidDataException>().WithMessage("*sector 0 of track 1,*lacks*");

        // Zeros too, which is how a sector that is not there reads.
        Files(DmkFormat.Write(disk), ".dmk", 0).Invoking(each => each.Write("LONG", new byte[3000])).Should().Throw<InvalidDataException>();
        Files(image, ".dmk", 0).Invoking(each => each.Write("A", new byte[500 * 256])).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A copy goes back with the addresses and the lock that the <c>.inf</c> file beside it has, which is no file itself.
    /// </summary>
    [TestMethod]
    public void CopiesComeBackWithTheirAddresses()
    {
        SectorFiles volume = Blank();
        volume = Open(volume.Write("B.PRO/G", [1, 2, 3], new(Address: 0xFF1900, ExecutionAddress: 0xFF8023, Locked: true)));
        HostFile copy = volume.Export("B.PRO/G");
        string path = Path.Join(_folder, copy.Name);
        File.WriteAllBytes(path, copy.Contents);
        File.WriteAllText($"{path}.inf", copy.Inf);

        VolumeEditor editor = Editor("into.ssd");
        VolumeImport import = new(editor, _ => NameTaken.Refuse);
        import.Files([_folder], "");
        import.Problems.Should().ContainSingle().Which.Problem.Should().Contain("directory");
        import = new(editor, _ => NameTaken.Refuse);
        import.Files([path, $"{path}.inf"], "");
        import.Problems.Should().BeEmpty();
        import.Copies.Should().Be(1);
        editor.Volume.List().Should().Equal(volume.List());

        // From disk to disk, and to another system, which has no directories.
        editor = Editor("other.ssd");
        import = new(editor, _ => NameTaken.Refuse);
        import.Files(volume, volume.List(), "");
        editor.Volume.List().Should().Equal(volume.List());
        string disk = Path.Join(_folder, "disk.ssd");
        File.WriteAllBytes(disk, NewImage.Create(Kind, ".ssd"));
        using StringWriter output = new();
        MediaCommand.Run(["put", disk, path], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["put", disk, path, "OTHER", "--address", "$2000"], output, output).Should().Be(0, output.ToString());
        MediaRecognizer.Read(File.ReadAllBytes(disk), ".ssd")[0].Volumes[0].List().Should().Equal(
            new MediaFile("$.OTHER", "$.OTHER", "", 3, Locked: true, Address: 0x2000, ExecutionAddress: 0xFFFF8023, Sectors: 1),
            volume.List()[0]);
    }

    /// <summary>
    ///  Text and programs convert both ways, with the pound sign that a BBC Micro has for the grave accent, and are edited
    ///  in place.
    /// </summary>
    [TestMethod]
    public void TextAndProgramsConvert()
    {
        const string Dfs = "Acorn DFS";
        ConvertedFile text = TextConversion.FromLocal(Dfs, "notes.txt", Encoding.UTF8.GetBytes("Cost \u00A35\nEnd\n"))
            ?? throw new AssertFailedException("No text.");

        text.Contents.Should().Equal("Cost `5\rEnd\r"u8.ToArray());
        text.Problem.Should().BeNull();
        FileText edited = FileText.Open(Dfs, new("$.NOTES", "$.NOTES", ""), text.Contents);
        edited.Text.Should().Be("Cost \u00A35\nEnd\n");
        edited.ToContents("\u00A3`\n", out _).Should().Equal("``\r"u8.ToArray());
        ConvertedFile pounds = TextConversion.FromLocal(Dfs, "a.bas", Encoding.UTF8.GetBytes("10 PRINT \"\u00A35\"\n20 END\n"))
            ?? throw new AssertFailedException("No program.");

        edited = FileText.Open(Dfs, new("$.A", "$.A", ""), pounds.Contents);
        edited.Text.Should().Contain("\"\u00A35\"");
        byte[] more = edited.ToContents(edited.Text.Replace("20 END", "20 PRINT \"\u00A36\"", StringComparison.Ordinal), out _)
            ?? throw new AssertFailedException("Not stored.");

        FileText.Open(Dfs, new("$.A", "$.A", ""), more).Text.Should().Contain("\"\u00A35\"").And.Contain("\"\u00A36\"");
        ConvertedFile program = TextConversion.FromLocal(Dfs, "sums.bas", "10 PRINT 2+2\n20 GOTO 10\n"u8.ToArray())
            ?? throw new AssertFailedException("No program.");

        (program.Name, program.Address, program.Problem).Should().Be(("sums", 0xFF1900, null));
        MediaFile file = new("$.sums", "$.sums", "", Address: 0xFFFF1900);
        FileText.Open(Dfs, file, program.Contents).Dialect.Should().Be(BasicDialect.BbcBasic.DisplayName);
        SectorFiles volume = Open(Blank().Write("sums", program.Contents, new(Address: program.Address)));
        HostFile listing = TextConversion.Readable(volume, volume.List()[0]);
        listing.Name.Should().Be("$.sums.bas");
        Encoding.UTF8.GetString(listing.Contents).Should().Contain("PRINT 2+2");
    }

    /// <summary>
    ///  The BBC Micro's DFS lists, runs, types and locks what was written, and what it saves and deletes is read back.
    /// </summary>
    [TestMethod]
    public void TheBbcMicroUsesTheDisk()
    {
        SectorFiles volume = Blank();
        ConvertedFile program = TextConversion.FromLocal("Acorn DFS", "sums.bas", "10 PRINT \"SUM \";2+2\n"u8.ToArray())
            ?? throw new AssertFailedException("No program.");

        volume = Open(volume.Write("GONE", new byte[700]));
        volume = Open(volume.Write("SUMS", program.Contents, new(Address: program.Address)));
        volume = Open(volume.Write("NOTES", "TYPED OUT\r"u8));
        volume = Open(volume.Write("B.KEEP", [1, 2, 3], new(Address: 0x2000, Locked: true)));
        volume = Open(volume.Delete("GONE"));
        byte[] image = volume.Rename("NOTES", "TEXT");
        volume = Open(image);

        BbcMachine machine = new(s_roms.Value);
        machine.Drives[0].Insert(AcornDiskImage.Read(image, doubleSided: false), "built", "SSD");
        BbcMachineTests.RunToPrompt(machine);
        string text = string.Join('\n', BbcDiskTests.Command(machine, "CHAIN \"SUMS\"\r*TYPE TEXT\r*INFO *.*\r", 6));
        text.Should().Contain("SUM ").And.Contain("TYPED OUT");
        foreach (MediaFile file in volume.List())
        {
            text.Should().Contain($"{file.Name,-11}{(file.Locked ? "L" : " ")}  {file.Address & 0xFFFFFF:X6} {file.ExecutionAddress & 0xFFFFFF:X6} {file.Length:X6}");
        }

        text = string.Join('\n', BbcDiskTests.Command(machine, "*DELETE B.KEEP\r*DELETE TEXT\rSAVE \"AGAIN\"\r*COMPACT\r", 10));
        text.Should().Contain("Locked");
        FloppyDisk saved = machine.Drives[0].Disk ?? throw new AssertFailedException("Drive 0 is empty.");
        volume = Open(AcornDiskImage.Encode(saved, doubleSided: false).Bytes);
        volume.List().Select(file => file.Path).Should().BeEquivalentTo("$.SUMS", "B.KEEP", "$.AGAIN");
        volume.Read("AGAIN").Should().Equal(program.Contents);
    }

    // Starts changing a new disk that is a file.
    private VolumeEditor Editor(string name)
    {
        string file = Path.Join(_folder, name);
        byte[] image = NewImage.Create(Kind, ".ssd");
        File.WriteAllBytes(file, image);
        return new(new ImageEdit(file, image), 1);
    }

    private static NewImageKind Kind => NewImage.Kinds.First(kind => kind.Id == "acorn");

    private static SectorFiles Blank() => Open(NewImage.Create(Kind, ".ssd", "WORK"));

    private static SectorFiles Files(byte[] image, string extension, int side) =>
        MediaRecognizer.Read(image, extension).SelectMany(reading => reading.Volumes).ElementAt(side).Should().BeAssignableTo<SectorFiles>().Subject;

    // Reads a disk that has nothing wrong with it.
    private static SectorFiles Open(byte[] image, string extension = ".ssd", int side = 0, bool isWhole = true)
    {
        SectorFiles volume = Files(image, extension, side);
        if (isWhole) { VolumeCheck.Check(volume).Should().BeEmpty(); }
        return volume;
    }
}
