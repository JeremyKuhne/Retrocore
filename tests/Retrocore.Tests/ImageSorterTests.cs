// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Media.Commodore;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Sorting files, folders and .zip files of images into titles, and adding them to a library.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class ImageSorterTests
{
    private string _root = "";
    private string? _dataBefore;
    private string? _localBefore;

    /// <summary>
    ///  Makes the test's data folder and local data, which the process's places are for the test.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-sorting-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Join(_root, "Data"));
        Directory.CreateDirectory(Path.Join(_root, "Local"));
        _dataBefore = Environment.GetEnvironmentVariable(RetrocorePlaces.DataFolderVariable);
        _localBefore = Environment.GetEnvironmentVariable(RetrocorePlaces.LocalDataVariable);
        Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, Path.Join(_root, "Data"));
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, Path.Join(_root, "Local"));
        MediaLibraries.LookAgain();
        Run("create", Library);
    }

    /// <summary>
    ///  Puts the process's places back and removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, _dataBefore);
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, _localBefore);
        MediaLibraries.LookAgain();
        Directory.Delete(_root, recursive: true);
    }

    private string Library => Path.Join(_root, "Games");

    private string In => Path.Join(_root, "in");

    /// <summary>
    ///  A file's name gives its title, version, year, publisher and which disk it is.
    /// </summary>
    /// <param name="stem">The name.</param>
    /// <param name="title">The title.</param>
    /// <param name="release">The release.</param>
    /// <param name="publisher">The publisher.</param>
    /// <param name="year">The year, or 0 for none.</param>
    /// <param name="label">The label.</param>
    [TestMethod]
    [DataRow("Maze, The v1.2 (1983)(Example Software)(Disk 1 of 2 Side A)[a]", "The Maze", "1.2 [a]", "Example Software", 1983, "Disk 1, Side A")]
    [DataRow("Maze (19xx)(-)(Side B)", "Maze", "", null, 0, "Side B")]
    [DataRow("Maze (1984-05)(Example)(Tape 2 of 2)(Levels)", "Maze", "", "Example", 1984, "Tape 2, Levels")]
    [DataRow("Maze (USA)", "Maze", "USA", null, 0, null)]
    [DataRow("space_maze_disk2", "space maze", "", null, 0, "Disk 2")]
    [DataRow("Maze - Side 1", "Maze", "", null, 0, "Side 1")]
    [DataRow("Maze Revenge (1984)(Example)", "Maze Revenge", "", "Example", 1984, null)]
    [DataRow("Maze rev B (1984)(Example)(PAL)", "Maze", "rev B PAL", "Example", 1984, null)]
    [DataRow("Maze Part 2 (1990)(Example)", "Maze Part 2", "", "Example", 1990, null)]
    [DataRow("Maze (Disk 00 of 10)", "Maze", "", null, 0, "Disk 0")]
    [DataRow("Maze (1984)(Example)(Side B - Data)", "Maze", "", "Example", 1984, "Side B, Data")]
    [DataRow("Maze Revs", "Maze Revs", "", null, 0, null)]
    [DataRow("Zork1", "Zork1", "", null, 0, null)]
    [DataRow("Inside", "Inside", "", null, 0, null)]
    [DataRow("(1983)", "(1983)", "", null, 0, null)]
    [DataRow("disk0047", "disk0047", "", null, 0, null)]
    public void ANameSaysWhatTheImageIs(string stem, string title, string release, string? publisher, int year, string? label)
    {
        ImageName name = ImageName.Of(stem);
        (name.Title, string.Join(' ', new[]
        {
            name.Version, name.Marks
        }.OfType<string>()), name.Publisher, name.Year ?? 0, name.Label).Should().Be((title, release, publisher, year, label));

        name.IsPlain.Should().Be(stem == "disk0047");
    }

    /// <summary>
    ///  Disks of one title are together, whether a folder or an archive has them, and those that are the same as another, or in
    ///  a library already, are left out.
    /// </summary>
    [TestMethod]
    public void ImagesAreSortedIntoTitles()
    {
        Disk("Maze (1983)(Example)(Disk 1 of 2).d64", "ONE");
        Disk("more/Maze (1983)(Example)(Disk 2 of 2).d64", "TWO");
        Disk("more/copy.d64", "TWO");
        Disk("qsta.d64", "A");
        Disk("qstb.d64", "B");
        Disk("Zork1.d64", "Z1");
        Disk("Zork2.d64", "Z2");
        string had = Disk("had.d64", "HAD");
        File.WriteAllText(Path.Join(In, "read.me"), "Hello");
        Run("add", Library, had, "--title", "Had");
        using (ZipArchive zip = ZipFile.Open(Path.Join(In, "Cave (1985)(Example).zip"), ZipArchiveMode.Create))
        {
            zip.CreateEntryFromFile(Disk("../cave.d64", "CAVE"), "cave.d64");
        }

        using ImageSorter sorter = new(MediaLibrary.Read(Library, "Games", readOnly: false, []), Path.Join(_root, "Local"));
        SortedImages sorted = sorter.Sort([In], [], CancellationToken.None);

        sorted.Titles.Select(title => title.Name).Should().Equal("Cave", "Maze", "qst", "Zork1", "Zork2");
        sorted.Titles.Should().AllSatisfy(title => title.Platform.Should().Be("Commodore 64"));
        SortedTitle maze = sorted.Titles[1];
        maze.Images.Select(image => image.Label).Should().Equal("Disk 1", "Disk 2");
        (maze.Year, maze.Publisher).Should().Be((1983, "Example"));
        maze.Look.Should().BeEmpty();
        sorted.Titles[0].Look.Should().BeEmpty();
        sorted.Titles[2].Images.Select(image => image.Label).Should().Equal("Side A", "Side B");
        sorted.Titles[2].Look.Should().Equal("The sides are guessed from the names", "The title is only the file's name");
        sorted.Already.Should().ContainSingle().Which.Library.Should().Be("Games");
        sorted.Twice.Should().ContainSingle().Which.Image.Should().EndWith("copy.d64");
        sorted.Others.Should().ContainSingle().Which.File.Should().EndWith("read.me");

        foreach (SortedTitle title in sorted.Titles) { sorter.Add(title); }
        MediaLibrary library = MediaLibrary.Read(Library, "Games", readOnly: false, []);
        LibraryFile file = new LibraryEditor(library).Read();
        file.Titles.Should().HaveCount(6);
        (System.Text.Json.Nodes.JsonObject added, _, _) = LibraryEditor.Find(file, "Maze");
        LibraryTitles.Text(added, "publisher").Should().Be("Example");
        added["year"]?.GetValue<int>().Should().Be(1983);
        LibraryEditor.Unreviewed(added).Select(detail => detail.Key).Should().BeEquivalentTo("name", "publisher", "year");
        LibraryTitles.Images(LibraryTitles.Releases(added).Single()).Should().HaveCount(2);
        File.Exists(had).Should().BeTrue();

        // Sorted again, there is nothing left to add.
        sorter.Sort([In], [], CancellationToken.None).Titles.Should().BeEmpty();
    }

    /// <summary>
    ///  A disk that the library has in another format is known, by the hash of its sectors, which the library's file keeps.
    /// </summary>
    [TestMethod]
    public void ADiskInAnotherFormatIsKnown()
    {
        string d64 = Disk("Maze.d64", "MAZE");
        byte[] image = File.ReadAllBytes(d64);
        byte[] g64 = ImageConverter.Convert(image, ".d64", MediaRecognizer.Read(image, ".d64")[0], "G64").Image.Bytes;
        File.WriteAllBytes(Path.Join(In, "other.g64"), g64);
        Run("add", Library, d64, "--title", "Maze");
        MediaLibrary library = MediaLibrary.Read(Library, "Games", readOnly: false, []);
        string sectors = Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(image));
        LibraryTitles.Text(LibraryTitles.All(new LibraryEditor(library).Read().Titles).Single().Image, "sectorsSha256").Should().Be(sectors);
        LibraryIndex.Refresh(library, Path.Join(_root, "Local")).Images.Values.Single().SectorsSha256.Should().Be(sectors);

        using ImageSorter sorter = new(library, Path.Join(_root, "Local"));
        SortedImages sorted = sorter.Sort([In], [], CancellationToken.None);
        sorted.Titles.Should().BeEmpty();
        sorted.Already.Select(each => (Path.GetFileName(each.Image), each.IsSameFile)).Should().BeEquivalentTo([("Maze.d64", true), ("other.g64", false)]);
    }

    /// <summary>
    ///  A disk that differs from another in a few sectors says from which and in how many, in whatever format either is, and
    ///  one that differs in many is no copy.
    /// </summary>
    [TestMethod]
    public void ANearCopySaysWhatItDiffersFrom()
    {
        byte[] first = Filled(1);
        byte[] near = [.. first];
        near[256 * 50] ^= 0xFF;
        near[256 * 51] ^= 0xFF;
        byte[] far = [.. first];
        for (int sector = 40; sector < 100; sector++) { far[256 * sector] ^= 0xFF; }
        Write("master.d64", first);
        Run("add", Library, Path.Join(In, "master.d64"), "--title", "Maze", "--release", "1.0");
        File.Delete(Path.Join(In, "master.d64"));
        Write("near.g64", ImageConverter.Convert(near, ".d64", MediaRecognizer.Read(near, ".d64")[0], "G64").Image.Bytes);
        Write("far.d64", far);
        Write("other.d64", Filled(2));
        byte[] one = Filled(3);
        Write("one.d64", one);
        one[256 * 20] ^= 0xFF;
        using (GZipStream packed = new(File.Create(Path.Join(In, "two.d64.gz")), CompressionLevel.Fastest))
        {
            packed.Write(one);
        }

        using ImageSorter sorter = new(MediaLibrary.Read(Library, "Games", readOnly: false, []), Path.Join(_root, "Local"));
        Dictionary<string, SortedTitle> titles = sorter.Sort([In], [], CancellationToken.None).Titles.ToDictionary(title => title.Name);
        titles["near"].NearCopies.Should().Equal("Differs from Maze 1.0 in 2 sectors");
        titles["near"].Look.Should().StartWith("Differs from Maze 1.0 in 2 sectors");
        titles["far"].NearCopies.Should().BeEmpty();
        titles["other"].NearCopies.Should().BeEmpty();
        titles["one"].NearCopies.Should().Equal("Differs from two.d64.gz in 1 sector");
        titles["two"].NearCopies.Should().Equal("Differs from one.d64 in 1 sector");

        new NearCopy("Maze", "maze.d64", 0).Describe("Disk 2").Should().Be("Disk 2: has the same sectors as Maze");

        void Write(string name, byte[] bytes)
        {
            Directory.CreateDirectory(In);
            File.WriteAllBytes(Path.Join(In, name), bytes);
        }

        // A disk with a hundred sectors of its own, and the empty ones that every disk has.
        static byte[] Filled(int seed)
        {
            byte[] image = CbmDosDisk.Format("DISK", "SA").ToD64();
            new Random(seed).NextBytes(image.AsSpan(0, 256 * 100));
            return image;
        }
    }

    /// <summary>
    ///  A sector that doesn't read is one that differs, and leaves the others what they are.
    /// </summary>
    [TestMethod]
    public void AMissingSectorIsTheOnlyOneThatDiffers()
    {
        byte[] image = new byte[1366 * 256];
        new Random(5).NextBytes(image);
        byte[] damaged = [.. ImageConverter.Convert(image, ".d71", MediaRecognizer.Read(image, ".d71")[0], "G71").Image.Bytes];

        // In the data of a sector near the start of the first track, where the image's table says it is.
        damaged[BinaryPrimitives.ReadInt32LittleEndian(damaged.AsSpan(12)) + 1000] ^= 0xFF;
        Directory.CreateDirectory(In);
        string whole = Path.Join(In, "whole.d71");
        string lost = Path.Join(In, "lost.g71");
        File.WriteAllBytes(whole, image);
        File.WriteAllBytes(lost, damaged);
        IReadOnlySet<ulong> all = NearCopies.Read(whole) ?? throw new AssertFailedException("The disk has no sectors.");
        IReadOnlySet<ulong> rest = NearCopies.Read(lost) ?? throw new AssertFailedException("The copy has no sectors.");
        all.Should().HaveCount(1366);
        rest.Should().HaveCount(1365);
        all.IsSupersetOf(rest).Should().BeTrue();
    }

    /// <summary>
    ///  Names that differ only from a version on are releases of one title, and a number alone is a sequel's.
    /// </summary>
    [TestMethod]
    public void VersionsAreReleasesOfOneTitle()
    {
        Disk("Sample DOS 3.1 Master.d64", "A");
        Disk("Sample DOS 3.2 Utility.d64", "B");
        Disk("Maze 2.d64", "C");
        Disk("Maze 3.d64", "D");
        Disk("Alone 1.1 Tool.d64", "E");

        using ImageSorter sorter = new(MediaLibrary.Read(Library, "Games", readOnly: false, []), Path.Join(_root, "Local"));
        SortedImages sorted = sorter.Sort([In], [], CancellationToken.None);
        sorted.Titles.Select(title => (title.Name, title.Release)).Should().Equal(
            ("Alone 1.1 Tool", null),
            ("Maze 2", null),
            ("Maze 3", null),
            ("Sample DOS", "3.1 Master"),
            ("Sample DOS", "3.2 Utility"));

        sorted.Titles[3].Look.Should().Contain(SortedTitle.GuessedVersion);
        sorted.Titles[3].Sources["release"].Should().Be("file name");
    }

    /// <summary>
    ///  With no files named, the library's own images that no title has are sorted, and are not copied.
    /// </summary>
    [TestMethod]
    public void ALibrarysOwnImagesAreSorted()
    {
        Disk("../Games/loose/Maze v2 (1983)(Example).d64", "ONE");
        Disk("../Games/loose/12.d64", "PLAIN", "TOOL DISK");

        string output = Run("sort", Library);
        output.Should().Contain("Maze (2, Commodore 64, Example, 1983)").And.Contain("2 titles, 1 ready and 1 to look at.");
        output.Should().Contain("The title is the volume's name");
        Run("sort", Library, "--add").Should().Contain("2 titles added");
        Directory.GetFiles(Library, "*.d64", SearchOption.AllDirectories).Should().HaveCount(2);
        Run("sort", Library).Should().Contain("0 titles");
    }

    /// <summary>
    ///  Images without a version are not put in a release that has one.
    /// </summary>
    [TestMethod]
    public void AReleaseIsOnlyJoinedWhenItIsTheSame()
    {
        Run("add", Library, Disk("../a.d64", "A"), "--title", "Maze", "--release", "1.0", "--platform", "Commodore 64");
        Disk("Maze (1983)(Example).d64", "B");
        Run("sort", Library, In).Should().Contain("Look at it first: The library has a title of this name");
        Run("sort", Library, In, "--add");
        Run("find", "Maze").Should().Contain("1.0");
        LibraryFile file = new LibraryEditor(MediaLibrary.Read(Library, "Games", readOnly: false, [])).Read();
        LibraryTitles.Releases(file.Titles.Single()).Should().HaveCount(2);
    }

    /// <summary>
    ///  Works of one name stay apart, disks are in the order of their numbers, and an image that cannot be taken out of an archive
    ///  doesn't lose the others.
    /// </summary>
    [TestMethod]
    public void WhatIsNotOneReleaseStaysApart()
    {
        Disk("Defender (1981)(One).d64", "A");
        Disk("Defender (1983)(Two).d64", "B");
        Disk("Tower (Disk 1 of 2).d64", "T1");
        Disk("Tower (1985)(Example)(Disk 2 of 2).d64", "T2");
        Disk("Vault (19xx)(Example)(Disk 1 of 2).d64", "V1");
        Disk("Vault (1985)(Example)(Disk 2 of 2).d64", "V2");
        foreach (int number in (int[])[10, 2, 1])
        {
            Disk($"Quest (1985)(Example)(Disk {number} of 10).d64", $"Q{number}");
        }

        string zipped = Path.Join(In, "set.zip");
        using (ZipArchive zip = ZipFile.Open(zipped, ZipArchiveMode.Create))
        {
            zip.CreateEntryFromFile(Disk("../x1.d64", "X1"), "Bad (1985)(Example).d64", CompressionLevel.NoCompression);
            zip.CreateEntryFromFile(Disk("../x2.d64", "X2"), "Good (1985)(Example).d64", CompressionLevel.NoCompression);
        }

        // Its contents are no longer those that the archive has the sum of.
        byte[] bytes = File.ReadAllBytes(zipped);
        bytes[1000] ^= 0xFF;
        File.WriteAllBytes(zipped, bytes);

        using ImageSorter sorter = new(MediaLibrary.Read(Library, "Games", readOnly: false, []), Path.Join(_root, "Local"));
        SortedImages sorted = sorter.Sort([In], [], CancellationToken.None);
        sorted.Titles.Select(title => (title.Name, title.Release)).Should()
            .Equal(("Defender", "1981 One"), ("Defender", "1983 Two"), ("Good", null), ("Quest", null), ("Tower", null), ("Vault", null));

        sorted.Titles[0].Look.Should().Equal("Others here have this name");
        sorted.Titles[3].Images.Select(image => image.Label).Should().Equal("Disk 1", "Disk 2", "Disk 10");
        sorted.Others.Should().ContainSingle().Which.File.Should().EndWith("Bad (1985)(Example).d64");
    }

    /// <summary>
    ///  The disks of ShrinkIt archives are sorted as a .zip file's images are, and one that is damaged is listed as left out.
    /// </summary>
    [TestMethod]
    public void ShrinkItDisksAreSorted()
    {
        NewImageKind proDos = NewImage.Kinds.Single(kind => kind.Id == "prodos");
        byte[] one = NewImage.Create(proDos, ".po", "ONE", kilobytes: 140);
        byte[] two = NewImage.Create(proDos, ".po", "TWO", kilobytes: 140);
        byte[] three = NewImage.Create(proDos, ".po", "THREE", kilobytes: 140);
        Directory.CreateDirectory(In);
        File.WriteAllBytes(Path.Join(In, "Maze (1983)(Example).sdk"), ShrinkItTestArchive.Archive([Packed("ONE", one)]));
        byte[] damaged = Packed("THREE", three);
        damaged[^1] ^= 0xFF;
        File.WriteAllBytes(Path.Join(In, "set.shk"), ShrinkItTestArchive.Archive([Packed("TWO", two), damaged]));

        using ImageSorter sorter = new(MediaLibrary.Read(Library, "Games", readOnly: false, []), Path.Join(_root, "Local"));
        SortedImages sorted = sorter.Sort([In], [], CancellationToken.None);
        sorted.Titles.Select(title => title.Platform).Distinct().Should().ContainSingle().Which.Should().StartWith("Apple II");
        sorted.Titles.Should().HaveCount(2).And.ContainSingle(title => title.Name == "Maze");
        sorted.Others.Should().ContainSingle().Which.File.Should().EndWith("set.shk/THREE.po");

        foreach (SortedTitle title in sorted.Titles) { sorter.Add(title); }
        Directory.EnumerateFiles(Library, "*.po", SearchOption.AllDirectories).Select(File.ReadAllBytes)
            .Should().HaveCount(2).And.ContainEquivalentOf(one).And.ContainEquivalentOf(two);

        static byte[] Packed(string name, byte[] disk) => ShrinkItTestArchive.Disk(name, disk, format: 0, version: 3);
    }

    /// <summary>
    ///  A release for another platform keeps its own publisher and year when the title has another's.
    /// </summary>
    [TestMethod]
    public void AReleaseKeepsItsPublisher()
    {
        Disk("Maze (1981)(One).d64", "A");
        File.WriteAllBytes(Path.Join(In, "Maze (1983)(Two).atr"), [0x96, 0x02, 0x80, 0x16, 0x80, 0, .. new byte[92170]]);
        Run("sort", Library, In, "--add").Should().Contain("2 titles added");
        LibraryFile file = new LibraryEditor(MediaLibrary.Read(Library, "Games", readOnly: false, [])).Read();
        file.Titles.Should().ContainSingle();
        List<System.Text.Json.Nodes.JsonObject> releases = [.. LibraryTitles.Releases(file.Titles[0])];
        releases.Select(release => LibraryTitles.Text(release, "platform")).Should().Equal("Atari 8-bit", "Commodore 64");
        releases.Select(release => LibraryTitles.Text(release, "publisher")).Should().Equal(null, "One");
        Run("sort", Library, In).Should().Contain("0 titles");
    }

    /// <summary>
    ///  A title that the library has twice is refused, and the others are added.
    /// </summary>
    [TestMethod]
    public void ARefusedTitleDoesNotStopTheOthers()
    {
        Run("add", Library, Disk("../a.d64", "A"), "--title", "Maze");
        Run("add", Library, Disk("../b.d64", "B"), "--title", "Other");
        Run("set", Library, "Other", "name=Maze");
        Disk("Maze (1983)(Example)(Disk 1 of 2).d64", "C");
        Disk("Quest (1983)(Example).d64", "D");
        using StringWriter output = new();
        using StringWriter error = new();
        LibraryCommand.Run(["sort", Library, In, "--add"], output, error).Should().Be(1);
        error.ToString().Should().Contain("Maze was not added");
        output.ToString().Should().Contain("1 title added, 1 ready and 0 to look at.");
    }

    /// <summary>
    ///  Of a file and its copy, whose name goes on from the file's, the file is the title's.
    /// </summary>
    [TestMethod]
    public void ACopyIsNotTheTitle()
    {
        Disk("letters copy.d64", "SAME");
        Disk("letters.d64", "SAME");
        using ImageSorter sorter = new(MediaLibrary.Read(Library, "Games", readOnly: false, []), Path.Join(_root, "Local"));
        sorter.Sort([In], [], CancellationToken.None).Titles.Single().Name.Should().Be("letters");
    }

    private string Disk(string path, string program, string name = "DISK")
    {
        string full = Path.GetFullPath(Path.Join(In, path));
        Directory.CreateDirectory(Path.GetDirectoryName(full) ?? In);
        CbmDosDisk disk = CbmDosDisk.Format(name, "SA");
        disk.AddProgram(program, [0x01, 0x08, 0, 0]);
        File.WriteAllBytes(full, disk.ToD64());
        return full;
    }

    private static string Run(params string[] args)
    {
        using StringWriter output = new();
        using StringWriter error = new();
        int code = LibraryCommand.Run(args, output, error);
        code.Should().Be(0, error.ToString());
        return output.ToString();
    }
}
