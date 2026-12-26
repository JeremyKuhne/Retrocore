// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Adding folders to the libraries and taking them off, and what a drive's Insert then lists.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class LibraryFoldersTests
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
        _root = Path.Join(Path.GetTempPath(), $"retrocore-folders-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Join(_root, "Data"));
        Directory.CreateDirectory(Path.Join(_root, "Local"));
        _dataBefore = Environment.GetEnvironmentVariable(RetrocorePlaces.DataFolderVariable);
        _localBefore = Environment.GetEnvironmentVariable(RetrocorePlaces.LocalDataVariable);
        Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, Path.Join(_root, "Data"));
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, Path.Join(_root, "Local"));
        MediaLibraries.LookAgain();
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

    private static RetrocorePlaces Places => RetrocorePlaces.Current;

    private static List<string> Listed => [.. MediaLibrary.Find(Places, []).Select(library => library.Root)];

    /// <summary>
    ///  A plain folder becomes the kind of library asked for, and its images are known to be in it at once.
    /// </summary>
    /// <param name="archive">Whether it becomes an archive.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void AFolderBecomesALibrary(bool archive)
    {
        string folder = Folder("System Disks");
        string image = Image(folder, "DOS/Master.dsk");
        MediaLibraries.ArchiveOf(image).Should().BeNull();
        LibraryFolders.IsLibrary(folder).Should().BeFalse();

        MediaLibrary added = LibraryFolders.Add(Places, folder + Path.DirectorySeparatorChar, archive);

        added.Name.Should().Be("System Disks");
        added.Archive.Should().Be(archive);
        added.Root.Should().Be(folder);
        LibraryFolders.IsLibrary(folder).Should().BeTrue();
        Listed.Should().Equal(folder);
        (MediaLibraries.ArchiveOf(image) is not null).Should().Be(archive);
    }

    /// <summary>
    ///  A folder that says what it is keeps saying so, whatever was asked for, and none of its file changes.
    /// </summary>
    [TestMethod]
    public void AFolderThatIsALibraryStaysAsItIs()
    {
        string folder = Folder("Pack");
        string file = Path.Join(folder, MediaLibrary.FileName);
        const string Text = """{ "format": 1, "name": "Someone's Games", "archive": true, "theirs": 5 }""";
        File.WriteAllText(file, Text);

        MediaLibrary added = LibraryFolders.Add(Places, folder, archive: false);

        added.Name.Should().Be("Someone's Games");
        added.Archive.Should().BeTrue();
        File.ReadAllText(file).Should().Be(Text);
    }

    /// <summary>
    ///  Two folders with one name become two libraries, as machine files refer to a library by its name; a library that
    ///  has another's name by its own file is refused, with nothing listed.
    /// </summary>
    [TestMethod]
    public void NamesStayTheirOwn()
    {
        LibraryFolders.Add(Places, Folder("a/Disks"), archive: true);
        LibraryFolders.Add(Places, Folder("b/Disks"), archive: true).Name.Should().Be("Disks 2");
        string pack = Folder("Pack");
        File.WriteAllText(Path.Join(pack, MediaLibrary.FileName), """{ "format": 1, "name": "disks" }""");

        Action add = () => LibraryFolders.Add(Places, pack, archive: true);

        add.Should().Throw<InvalidOperationException>().WithMessage("*named disks*");
        Listed.Should().NotContain(pack);
    }

    /// <summary>
    ///  A folder is listed once, and one that is not there is not listed.
    /// </summary>
    [TestMethod]
    public void WhatCannotBeAddedIsSaid()
    {
        string folder = Folder("Disks");
        LibraryFolders.Add(Places, folder, archive: true);
        Action again = () => LibraryFolders.Add(Places, folder, archive: false);
        Action missing = () => LibraryFolders.Add(Places, Path.Join(_root, "Gone"), archive: true);

        again.Should().Throw<InvalidOperationException>().WithMessage("*already the library Disks*");
        missing.Should().Throw<DirectoryNotFoundException>();
        Listed.Should().Equal(folder);
    }

    /// <summary>
    ///  Taking a library off the list leaves its folder and its file, so adding it again finds it as it was.
    /// </summary>
    [TestMethod]
    public void ALibraryTakenOffKeepsItsFolder()
    {
        string folder = Folder("Disks");
        string image = Image(folder, "Master.dsk");
        LibraryFolders.Add(Places, folder, archive: true);
        LibraryFolders.IsListed(Locations.Load(Places.LocationsFile), folder).Should().BeTrue();

        LibraryFolders.Remove(Places, folder);

        LibraryFolders.IsListed(Locations.Load(Places.LocationsFile), folder).Should().BeFalse();
        Listed.Should().BeEmpty();
        File.Exists(image).Should().BeTrue();
        MediaLibraries.ArchiveOf(image).Should().BeNull();
        LibraryFolders.Add(Places, folder, archive: false).Archive.Should().BeTrue();
    }

    /// <summary>
    ///  A library changes between an archive and shared, with the rest of its file kept.
    /// </summary>
    [TestMethod]
    public void ALibraryChangesItsKind()
    {
        string folder = Folder("Disks");
        string image = Image(folder, "Master.dsk");
        File.WriteAllText(Path.Join(folder, MediaLibrary.FileName), """{ "format": 1, "name": "Mine", "theirs": 5 }""");
        MediaLibrary library = LibraryFolders.Add(Places, folder, archive: false);

        LibraryFolders.SetArchive(library, archive: true);

        MediaLibraries.ArchiveOf(image).Should().NotBeNull();
        JsonNode? file = JsonNode.Parse(File.ReadAllText(Path.Join(folder, MediaLibrary.FileName)));
        file?["theirs"]?.GetValue<int>().Should().Be(5);
        file?["name"]?.GetValue<string>().Should().Be("Mine");

        LibraryFolders.SetArchive(library, archive: false);
        MediaLibraries.ArchiveOf(image).Should().BeNull();
    }

    /// <summary>
    ///  Nothing is written into a read-only library, or into a library or a folder inside it.
    /// </summary>
    [TestMethod]
    public void AReadOnlyLibraryIsNotWritten()
    {
        string outer = Folder("Outer");
        string inner = Folder("Outer/Inner");
        string file = Path.Join(inner, MediaLibrary.FileName);
        Locations locations = new();
        locations.Libraries.Add(new LibraryLocation(outer, ReadOnly: true, Read: null));
        locations.Save(Places.LocationsFile);
        MediaLibraries.LookAgain();
        Action add = () => LibraryFolders.Add(Places, inner, archive: true);

        add.Should().Throw<InvalidOperationException>().WithMessage("*read-only*");
        File.Exists(file).Should().BeFalse();

        const string Text = """{ "format": 1, "name": "Inner" }""";
        File.WriteAllText(file, Text);
        MediaLibrary library = LibraryFolders.Add(Places, inner, archive: true);
        Action change = () => LibraryFolders.SetArchive(library, archive: true);

        change.Should().Throw<InvalidOperationException>().WithMessage("*read-only*");
        File.ReadAllText(file).Should().Be(Text);
    }

    /// <summary>
    ///  Insert lists the images the drive takes, between a file to open and a library to add, and nothing when there are
    ///  none.
    /// </summary>
    [TestMethod]
    public void InsertListsWhatTheDriveTakes()
    {
        string folder = Folder("System Disks");
        string image = Image(folder, "DOS 3.3/Master.dsk");
        InsertChoice.All(["dsk"], "apple2-iiplus").Should().BeEmpty();
        LibraryFolders.Add(Places, folder, archive: true);

        IReadOnlyList<QuickPickItem<InsertChoice>> items = InsertChoice.All(["dsk"], "apple2-iiplus");

        items.Should().HaveCount(3);
        items[0].Should().BeSameAs(InsertChoice.OpenFile);
        items[1].Label.Should().Be("Master");
        items[1].Description.Should().Be("System Disks · DOS 3.3");
        items[1].Value?.File.Should().Be(image);
        items[2].Should().BeSameAs(InsertChoice.AddLibrary);
        InsertChoice.All(["d64"], "c64").Should().BeEmpty();
    }

    /// <summary>
    ///  An image's item has what its library says about it; keys with values of other kinds are left out.
    /// </summary>
    [TestMethod]
    public void AnItemShowsWhatTheLibrarySays()
    {
        QuickPickItem<InsertChoice>? item = InsertChoice.Item(new JsonObject
        {
            ["library"] = "Games",
            ["path"] = "Quest/side2.dsk",
            ["file"] = "/games/Quest/side2.dsk",
            ["title"] = "Quest",
            ["subtitle"] = "The Return",
            ["side"] = 2,
            ["publisher"] = new JsonArray(),
            ["developer"] = "Someone",
            ["year"] = 1984,
            ["tags"] = new JsonArray("adventure", null, "text"),
            ["inCloud"] = true,
        });

        item?.Label.Should().Be("Quest: The Return (Side 2)");
        item?.Description.Should().Be("Games · Quest");
        item?.Detail.Should().Be("Someone · 1984 · adventure · text · Quest/side2.dsk");
        item?.Icon.Should().Be("cloud");
        InsertChoice.Item(new JsonObject { ["path"] = "a.dsk" }).Should().BeNull();
    }

    private string Folder(string name) => Directory.CreateDirectory(Path.Join(_root, name)).FullName;

    private static string Image(string folder, string name)
    {
        string path = Path.GetFullPath(Path.Join(folder, name));
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? folder);
        File.WriteAllBytes(path, new byte[143360]);
        return path;
    }
}
