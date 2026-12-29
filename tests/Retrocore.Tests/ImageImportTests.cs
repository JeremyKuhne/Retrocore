// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Hosting;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  Images looked at before they are added to a library: titles changed, grouped, split and left out, and files moved.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class ImageImportTests
{
    private static readonly HashSet<string> s_none = [];
    private string _root = "";

    /// <summary>
    ///  Makes a library and a folder for images.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-import-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Join(_root, "Local"));
        Directory.CreateDirectory(In);
        Directory.CreateDirectory(Path.Join(_root, "Games"));
        new LibraryFile("Games").Save(Path.Join(_root, "Games", MediaLibrary.FileName));
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_root, recursive: true);

    private string In => Path.Join(_root, "in");

    private MediaLibrary Library => MediaLibrary.Read(Path.Join(_root, "Games"), "Games", readOnly: false, []);

    /// <summary>
    ///  What someone changes is theirs, and has no source to review, while the rest keeps its own.
    /// </summary>
    /// <returns>When the test is done.</returns>
    [TestMethod]
    public async Task AChangedDetailIsThePersons()
    {
        Disk("Maze (1983)(Example)(Disk 1 of 1).d64");
        using ImageSorter sorter = Sorter();
        ImageImport import = Sort(sorter);
        ImportedTitle title = import.Titles.Single();
        title.NeedsLook.Should().BeFalse();
        import.Change(title, title.Title.With("The Maze", release: null, "Commodore 128", "Example", year: 1984));
        import.Change(title, title.Title with
        {
            Images = [title.Title.Images[0] with
            {
                Label = "Boot", LabelFrom = null
            }]
        });

        import.IsChanged.Should().BeTrue();

        (await import.AddAsync(move: false, () => s_none, CancellationToken.None)).Titles.Should().Be(1);
        import.Titles.Should().BeEmpty();
        LibraryFile file = new LibraryEditor(Library).Read();
        string text = file.Titles.Single().ToJsonString();
        text.Should().Contain("The Maze").And.Contain("1984").And.Contain("Commodore 128").And.Contain("Boot").And.Contain("file name");
        file.Titles.Single()["sources"]?.AsObject().Select(source => source.Key).Should().Equal("publisher");
    }

    /// <summary>
    ///  Titles are grouped with all of their images and split into one for each, and the labels say whether to look.
    /// </summary>
    [TestMethod]
    public void TitlesAreGroupedAndSplit()
    {
        Disk("letters.d64");
        Disk("letters backup.d64");
        Disk("Maze (1983)(Example)(Disk 1 of 2).d64");
        Disk("Maze (1983)(Example)(Disk 2 of 2).d64");
        using ImageSorter sorter = Sorter();
        ImageImport import = Sort(sorter);
        import.Titles.Select(title => title.Title.Name).Should().Equal("letters", "letters backup", "Maze");

        ImportedTitle letters = import.Group([import.Titles[0], import.Titles[1]]);
        import.Titles.Should().HaveCount(2).And.StartWith(letters);
        letters.Title.Images.Should().HaveCount(2);
        letters.Title.Look.Should().Equal(SortedTitle.NotApart);
        import.Change(letters, letters.Title with
        {
            Images = [.. letters.Title.Images.Select((image, at) => image with
            {
                Label = $"Disk {at + 1}"
            })]
        });

        letters.Title.Look.Should().BeEmpty();
        letters.NeedsLook.Should().BeTrue("a title stays where it was as it is changed");

        IReadOnlyList<ImportedTitle> parts = import.Split(import.Titles[1]);
        parts.Select(part => part.Title.Name).Should().Equal("Maze (1983)(Example)(Disk 1 of 2)", "Maze (1983)(Example)(Disk 2 of 2)");
        parts.Should().AllSatisfy(part => part.Title.Images.Single().Label.Should().BeNull());
        import.Include([import.Titles[1], import.Titles[2]], included: false);
        import.Group([import.Titles[1], import.Titles[2]]).Included.Should().BeFalse();
        import.Split(import.Titles[1]);
        import.Split(letters).Select(part => part.Title.Name).Should().Equal("letters", "letters backup");
        import.Titles.Should().HaveCount(4);
        FluentActions.Invoking(() => import.Split(import.Titles[0])).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => import.Group([import.Titles[0]])).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Moved files are gone from where they were, but for one that is in use, one left out, and an archive.
    /// </summary>
    /// <returns>When the test is done.</returns>
    [TestMethod]
    public async Task FilesAreMovedOnceTheLibraryHasThem()
    {
        string moved = Disk("Maze.d64");
        string used = Disk("Quest.d64");
        string skipped = Disk("Tower.d64");
        string zip = Path.Join(In, "Cave.zip");
        using (ZipArchive archive = ZipFile.Open(zip, ZipArchiveMode.Create))
        {
            archive.CreateEntryFromFile(Disk("../cave.d64"), "cave.d64");
        }

        using ImageSorter sorter = Sorter();
        ImageImport import = Sort(sorter);
        import.CanMove.Should().BeTrue();
        import.IsInLibrary.Should().BeFalse();
        import.Include(import.Titles.Where(title => title.Title.Name == "Tower"), included: false);
        ImportResult result = await import.AddAsync(move: true, () => new HashSet<string>
        {
            used
        }, CancellationToken.None);

        (result.Titles, result.Images, result.Failed, result.Stopped).Should().Be((3, 3, 0, false));
        result.Left.Should().ContainSingle().Which.File.Should().Be(used);
        Directory.GetFiles(In).Should().BeEquivalentTo(used, skipped, zip);
        File.Exists(moved).Should().BeFalse();
        import.Titles.Select(title => title.Title.Name).Should().Equal("Tower");
        new LibraryEditor(Library).Read().Titles.Should().HaveCount(3);
    }

    /// <summary>
    ///  The library's own file is not deleted when it is moved by another path to it, which a link in its folder's path gives.
    /// </summary>
    /// <returns>When the test is done.</returns>
    [TestMethod]
    public async Task TheLibrarysOwnFileIsNeverDeleted()
    {
        string own = Disk("../Games/Maze.d64");
        string link = Path.Join(_root, "link");
        try
        {
            Directory.CreateSymbolicLink(link, Path.Join(_root, "Games"));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Assert.Inconclusive("This account can't make links.");
        }

        using ImageSorter sorter = Sorter();
        ImageImport import = new(sorter, sorter.Sort([Path.Join(link, "Maze.d64")], [], CancellationToken.None));
        ImportResult result = await import.AddAsync(move: true, () => s_none, CancellationToken.None);
        result.Left.Should().ContainSingle().Which.Why.Should().Be("The library uses this file itself.");
        File.Exists(own).Should().BeTrue();
        Directory.GetFiles(Path.Join(_root, "Games")).Should().HaveCount(2);
    }

    /// <summary>
    ///  A file that the library only has a link to is not deleted, nor one in use or another library's by a path through a link.
    /// </summary>
    /// <returns>When the test is done.</returns>
    [TestMethod]
    public async Task ALinkedFileIsNeverDeleted()
    {
        string only = Disk("Maze.d64");
        string used = Disk("Quest.d64");
        string link = Path.Join(_root, "link");
        try
        {
            File.CreateSymbolicLink(Path.Join(_root, "Games", "Maze.d64"), only);
            Directory.CreateSymbolicLink(link, In);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Assert.Inconclusive("This account can't make links.");
        }

        using (ImageSorter sorter = Sorter())
        {
            ImageImport import = new(sorter, sorter.Sort([link], [], CancellationToken.None));
            ImportResult result = await import.AddAsync(move: true, () => new HashSet<string>
            {
                used
            }, CancellationToken.None);

            result.Left.Select(left => left.Why).Should().BeEquivalentTo(
                "The library uses this file itself.",
                "It is in a drive, or has changes that are not saved.");
        }

        File.Exists(only).Should().BeTrue();
        File.Exists(used).Should().BeTrue();
    }

    /// <summary>
    ///  A person's publisher and year take the place of the image's own, and what a change settles is no reason to look.
    /// </summary>
    /// <returns>When the test is done.</returns>
    [TestMethod]
    public async Task ACorrectionReplacesWhatTheImageSays()
    {
        string path = Path.Join(In, "maze.woz");
        File.WriteAllBytes(path, LibraryTests.Woz(compatible: 0, memory: 0, meta: "publisher\tWrong\ncopyright\t1991 Wrong\n"));
        using ImageSorter sorter = Sorter();
        SortedTitle sorted = sorter.Sort([In], [], CancellationToken.None).Titles.Single();
        sorted.Look.Should().Contain(SortedTitle.FileName);
        (sorted.Publisher, sorted.Year).Should().Be(("Wrong", 1991));
        ImageImport import = new(sorter, new([sorted with
        {
            Platform = null, Look = [SortedTitle.FileName, SortedTitle.NoPlatform]
        }], [], [], []));

        ImportedTitle title = import.Titles.Single();
        import.Change(title, title.Title.With("Maze!", release: null, "Apple II", publisher: null, year: null));
        title.Title.Look.Should().BeEmpty();
        import.Change(title, title.Title.With("Maze!", release: null, platform: null, publisher: null, year: null));
        title.Title.Look.Should().Equal(SortedTitle.NoPlatform);
        (await import.AddAsync(move: false, () => s_none, CancellationToken.None)).Titles.Should().Be(1);
        string text = new LibraryEditor(Library).Read().Titles.Single().ToJsonString();
        text.Should().NotContain("Wrong").And.NotContain("\"year\"");
    }

    /// <summary>
    ///  A version guessed from a file's name says that it is until someone gives another, whatever version the image has.
    /// </summary>
    [TestMethod]
    public void AGuessedVersionIsSettledByAnother()
    {
        Directory.CreateDirectory(In);
        byte[] maze = LibraryTests.Woz(compatible: 0, memory: 0, meta: "version\t9\ncopyright\t1991 Example\n");
        File.WriteAllBytes(Path.Join(In, "Maze 3.1 Master.woz"), maze);
        File.WriteAllBytes(Path.Join(In, "Maze 3.2 Utility.woz"), LibraryTests.Woz(compatible: 0, memory: 0, meta: "version\t9\ncopyright\t1992 Example\n"));
        using ImageSorter sorter = Sorter();
        ImageImport import = Sort(sorter);
        ImportedTitle title = import.Titles[0];
        (title.Title.Name, title.Title.Release).Should().Be(("Maze", "3.1 Master 9"));
        title.Title.Sources["release"].Should().Be("file name");
        title.Title.Look.Should().Contain(SortedTitle.GuessedVersion);

        import.Change(title, title.Title.With("Maze", title.Title.Release, title.Title.Platform, "Example", year: 1991));
        title.Title.Look.Should().Contain(SortedTitle.GuessedVersion);
        import.Change(title, title.Title.With("Maze", "3.1", title.Title.Platform, "Example", year: 1991));
        title.Title.Look.Should().NotContain(SortedTitle.GuessedVersion);
    }

    /// <summary>
    ///  Titles that would be one release say so until one is changed, and what a person says of a release that the library has is given to it.
    /// </summary>
    /// <returns>When the test is done.</returns>
    [TestMethod]
    public async Task TitlesThatWouldBeOneSaySo()
    {
        Disk("Maze (1983)(Example).d64");
        Disk("Quest (1984)(Example).d64");
        using ImageSorter sorter = Sorter();
        ImageImport import = Sort(sorter);
        ImportedTitle quest = import.Titles[1];
        import.Change(quest, quest.Title.With("maze", release: null, quest.Title.Platform, "Someone", year: 1984));
        import.Titles.Should().AllSatisfy(title => title.Title.Look.Should().Equal(SortedTitle.SameRelease));
        import.Change(quest, quest.Title.With("Quest", release: null, quest.Title.Platform, "Someone", year: 1984));
        import.Titles.Should().AllSatisfy(title => title.Title.Look.Should().BeEmpty());
        import.Change(quest, quest.Title.With("Maze", release: null, quest.Title.Platform, "Someone", year: 1984));

        (await import.AddAsync(move: false, () => s_none, CancellationToken.None)).Titles.Should().Be(2);
        string text = new LibraryEditor(Library).Read().Titles.Single().ToJsonString();
        text.Should().Contain("Someone").And.Contain("1983").And.NotContain("\"year\":1984", "a year from a file's name is not a person's");
    }

    /// <summary>
    ///  A title that can't be added says why and stays, and the others are added; stopping leaves the rest.
    /// </summary>
    /// <returns>When the test is done.</returns>
    [TestMethod]
    public async Task ATitleThatFailsStays()
    {
        Disk("Maze.d64");
        string gone = Disk("Quest.d64");
        using ImageSorter sorter = Sorter();
        ImageImport import = Sort(sorter);
        using CancellationTokenSource stopped = new();
        stopped.Cancel();
        (await import.AddAsync(move: false, () => s_none, stopped.Token)).Stopped.Should().BeTrue();
        import.Titles.Should().HaveCount(2);

        File.Delete(gone);
        ImportResult result = await import.AddAsync(move: true, () => s_none, CancellationToken.None);
        (result.Titles, result.Failed).Should().Be((1, 1));
        ImportedTitle left = import.Titles.Single();
        left.Title.Name.Should().Be("Quest");
        left.Why.Should().Be(left.Problem).And.NotBeEmpty();
        import.Change(left, left.Title.With("Quest 2", release: null, platform: null, publisher: null, year: null));
        left.Problem.Should().BeNull();
    }

    /// <summary>
    ///  A compressed image of the library itself is sorted where it is, while another's is taken out.
    /// </summary>
    [TestMethod]
    public void ALibrarysCompressedImageIsSortedInPlace()
    {
        byte[] bytes = File.ReadAllBytes(Disk("Maze.d64"));
        File.Delete(Path.Join(In, "Maze.d64"));
        Pack(Path.Join(In, "Maze.d64.gz"));
        string own = Path.Join(_root, "Games", "Maze.d64.gz");
        Pack(own);

        using ImageSorter sorter = Sorter();
        Sort(sorter).IsInLibrary.Should().BeFalse();
        ImageImport import = new(sorter, sorter.Sort([own], [], CancellationToken.None));
        import.IsInLibrary.Should().BeTrue();
        SortedTitle title = import.Titles.Single().Title;
        title.Name.Should().Be("Maze", "it is named as the image in it");
        title.Images.Single().Path.Should().Be(own);

        void Pack(string path)
        {
            using System.IO.Compression.GZipStream packed = new(File.Create(path), System.IO.Compression.CompressionLevel.Fastest);
            packed.Write(bytes);
        }
    }

    private ImageSorter Sorter() => new(Library, Path.Join(_root, "Local"));

    private ImageImport Sort(ImageSorter sorter) => new(sorter, sorter.Sort([In], [], CancellationToken.None));

    // A disk of its own contents.
    private string Disk(string name)
    {
        string path = Path.GetFullPath(Path.Join(In, name));
        CbmDosDisk disk = CbmDosDisk.Format("GAMES", "SA");
        disk.AddProgram(Path.GetFileNameWithoutExtension(name).ToUpperInvariant()[..4], [1, 8, .. System.Text.Encoding.ASCII.GetBytes(name)]);
        File.WriteAllBytes(path, disk.ToD64());
        return path;
    }
}
