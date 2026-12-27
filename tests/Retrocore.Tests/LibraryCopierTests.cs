// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Copying and moving titles between libraries (<see cref="LibraryCopier"/>), and taking that back.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class LibraryCopierTests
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
        _root = Path.Join(Path.GetTempPath(), $"retrocore-copier-{Guid.NewGuid():N}");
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

    private MediaLibrary Pack => MediaLibrary.Read(Path.Join(_root, "Pack"), "Pack", readOnly: false, []);

    private MediaLibrary Mine => MediaLibrary.Read(Path.Join(_root, "Mine"), "Mine", readOnly: false, []);

    private LibraryCopier Copier => new(Pack, Mine, Local);

    private string Local => Path.Join(_root, "Local");

    /// <summary>
    ///  A new title is copied with its ids, details, start and image, and is known when it is copied again. Undo leaves
    ///  neither the title nor its file.
    /// </summary>
    [TestMethod]
    public void ANewTitleIsCopiedWhole()
    {
        Add(Pack, "maze.dsk", 1, "Maze", "Apple II", publisher: "Example");
        Start(Pack, "Maze");
        string before = Text(Pack);

        TitleCopy plan = Copier.Plan(Ids(Pack)).Single();
        (plan.Same, plan.NewReleases).Should().Be((null, 1));
        LibraryCopy copy = Copier.Copy([plan], CancellationToken.None);

        (copy.Titles, copy.Missing, copy.Left.Count, copy.Copied.Count).Should().Be((1, 0, 0, 1));
        JsonNode.DeepEquals(Titles(Pack)[0], Titles(Mine)[0]).Should().BeTrue();
        ImageHashes.Of(copy.Copied[0].File).Should().Be(copy.Copied[0].Sha256);
        Text(Pack).Should().Be(before);

        plan = Copier.Plan(Ids(Pack)).Single();
        (plan.Same, plan.NewReleases, plan.Differences.Count).Should().Be((plan.Id, 0, 0));
        Copier.Copy([plan], CancellationToken.None).Copied.Should().BeEmpty();
        Titles(Mine).Should().ContainSingle();

        Copier.TakeBack(copy, _ => null).Should().BeTrue();
        Titles(Mine).Should().BeEmpty();
        Files(Mine).Should().BeEmpty();
    }

    /// <summary>
    ///  The files that go with a title are copied with it, once, to a title that is there too, and moved with it. Undo takes
    ///  them back.
    /// </summary>
    [TestMethod]
    public void WhatGoesWithATitleGoesToo()
    {
        Add(Pack, "maze.dsk", 1, "Maze", "Apple II");
        string sheet = Path.Join(_root, "keys.md");
        File.WriteAllText(sheet, "| N | North |");
        new LibraryExtras(Pack).Add("Maze", [sheet], kind: null, "Keys", origin: null, from: null);

        LibraryCopy copy = Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);

        JsonObject extra = LibraryTitles.Extras(Titles(Mine).Single()).Single();
        LibraryTitles.Text(extra, "name").Should().Be("Keys");
        File.ReadAllText(new LibraryExtras(Mine).FileOf(extra)).Should().Be("| N | North |");
        Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None).Copied.Should().BeEmpty();
        LibraryTitles.Extras(Titles(Mine).Single()).Should().ContainSingle();
        Copier.TakeBack(copy, _ => null).Should().BeTrue();
        Files(Mine).Should().BeEmpty();

        // One written in since comes as another, so that a move leaves none behind.
        Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
        File.WriteAllText(Path.Join(Pack.Root, "Maze", "keys.md"), "| S | South |");
        LibraryCopy newer = Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
        LibraryTitles.Extras(Titles(Mine).Single()).Select(each => LibraryTitles.Text(each, "path")).Should().Equal("Maze/keys.md", "Maze/keys 2.md");
        Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None).Copied.Should().BeEmpty();
        Copier.TakeBack(newer, _ => null).Should().BeTrue();
        new LibraryEditor(Mine).Remove("Maze");
        foreach (string file in Files(Mine)) { File.Delete(file); }
        File.WriteAllText(Path.Join(Pack.Root, "Maze", "keys.md"), "| N | North |");

        // Another of its name there is not written over.
        Add(Mine, "maze.dsk", 1, "Maze", "Apple II");
        File.WriteAllText(sheet, "mine");
        new LibraryExtras(Mine).Add("Maze", [sheet], kind: null, name: null, origin: null, from: null);
        LibraryCopy move = Copier.Move(Copier.Plan(Ids(Pack)), _ => null, CancellationToken.None);
        LibraryTitles.Extras(Titles(Mine).Single()).Select(each => File.ReadAllText(new LibraryExtras(Mine).FileOf(each)))
            .Should().Equal("mine", "| N | North |");

        Files(Pack).Should().BeEmpty();
        Copier.TakeBack(move, _ => null).Should().BeTrue();
        Files(Pack).Should().HaveCount(2);
        Files(Mine).Should().HaveCount(2);
    }

    /// <summary>
    ///  A manual that the library only describes, as after a pack without images, gets its file, and another file does not take its
    ///  place. One that is not what it says leaves its title where it is.
    /// </summary>
    [TestMethod]
    public void AMissingManualIsSupplied()
    {
        Add(Pack, "maze.dsk", 1, "Maze", "Apple II");
        string manual = Path.Join(_root, "manual.pdf");
        File.WriteAllText(manual, "%PDF-1 first");
        new LibraryExtras(Pack).Add("Maze", [manual], kind: null, "The manual", origin: null, from: null);
        Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
        string there = Path.Join(Mine.Root, "Maze", "manual.pdf");
        File.Delete(there);

        LibraryCopy copy = Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
        File.ReadAllText(there).Should().Be("%PDF-1 first");
        Copier.TakeBack(copy, _ => null).Should().BeTrue();
        File.Exists(there).Should().BeFalse();
        LibraryTitles.Extras(Titles(Mine).Single()).Should().ContainSingle();

        // What each says of it is compared, and chosen, as a title's own details are.
        new LibraryEditor(Mine).Set(LibraryCopier.Id(LibraryTitles.Extras(Titles(Mine).Single()).Single()), new Dictionary<string, JsonNode?>
        {
            ["name"] = "Mine"
        }, from: null);

        TitleCopy plan = Copier.Plan(Ids(Pack)).Single();
        plan.Differences.Should().Equal(new DetailDifference("name", "The manual", "Mine"));
        Copier.Copy([plan with { TakeDetails = true }], CancellationToken.None);
        LibraryExtras.NameOf(LibraryTitles.Extras(Titles(Mine).Single()).Single()).Should().Be("The manual");
        File.Delete(there);

        File.WriteAllText(manual, "%PDF-1 second");
        new LibraryExtras(Mine).Add("Maze", [manual], kind: null, name: null, origin: null, from: null);
        LibraryTitles.Extras(Titles(Mine).Single()).Select(each => (LibraryTitles.Text(each, "path"), LibraryExtras.NameOf(each)))
            .Should().Equal(("Maze/manual.pdf", "The manual"), ("Maze/manual 2.pdf", "Manual"));

        File.WriteAllText(Path.Join(Pack.Root, "Maze", "manual.pdf"), "MZ");
        LibraryCopy move = Copier.Move(Copier.Plan(Ids(Pack)), _ => null, CancellationToken.None);
        move.Left.Should().ContainSingle().Which.Why.Should().Contain("is not the PDF");
        Titles(Pack).Should().ContainSingle();
    }

    /// <summary>
    ///  One file that a title has as a manual and as a map stays both.
    /// </summary>
    [TestMethod]
    public void AFileOfTwoKindsStaysBoth()
    {
        Add(Pack, "maze.dsk", 1, "Maze", "Apple II");
        string manual = Path.Join(_root, "manual.pdf");
        File.WriteAllText(manual, "%PDF-1 first");
        new LibraryExtras(Pack).Add("Maze", [manual], kind: null, name: null, origin: null, from: null);
        Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
        string map = Path.Join(Pack.Root, "Maze", "map.pdf");
        File.Copy(manual, map);
        new LibraryExtras(Pack).Add("Maze", [map], kind: "map", name: null, origin: null, from: null);
        for (int time = 0; time < 2; time++)
        {
            Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
            LibraryTitles.Extras(Titles(Mine).Single()).Select(each => LibraryTitles.Text(each, "kind")).Should().Equal("manual", "map");
        }
    }

    /// <summary>
    ///  A title that both have gets the releases and details it lacks, and keeps what it says unless the other's is chosen.
    /// </summary>
    [TestMethod]
    public void ATitleInBothGetsWhatItLacks()
    {
        Add(Mine, "a.dsk", 1, "MAZE", "Apple II", year: 1984);
        Add(Pack, "b.dsk", 1, "Maze", "Apple II", publisher: "Example", year: 1983);
        Add(Pack, "c.d64", 2, "Maze", "Commodore 64");
        string before = Text(Mine);

        TitleCopy plan = Copier.Plan(Ids(Pack)).Single();
        plan.Same.Should().Be(Ids(Mine).Single());
        plan.NewReleases.Should().Be(1);
        plan.Differences.Should().Equal(new DetailDifference("name", "Maze", "MAZE"), new DetailDifference("year", "1983", "1984"));

        LibraryCopy kept = Copier.Copy([plan], CancellationToken.None);
        JsonObject title = Titles(Mine).Single();
        LibraryTitles.Releases(title).Should().HaveCount(2);
        LibraryTitles.Text(title, "name").Should().Be("MAZE");
        LibraryTitles.Text(title, "publisher").Should().Be("Example");
        title["year"]?.ToString().Should().Be("1984");
        LibraryTitles.Text(LibraryTitles.Releases(title).Last(), "platform").Should().Be("Commodore 64");
        LibraryTitles.Releases(title).Last()["year"]?.ToString().Should().Be("1983");
        Files(Mine).Should().HaveCount(2);
        Copier.TakeBack(kept, _ => null).Should().BeTrue();
        Text(Mine).Should().Be(before);
        Files(Mine).Should().ContainSingle();

        Copier.Copy([plan with { TakeDetails = true }], CancellationToken.None);
        Titles(Mine).Single()["year"]?.ToString().Should().Be("1983");
    }

    /// <summary>
    ///  A title that both have can stay as it is, or be copied beside the one there with ids of its own, and an image that is
    ///  the same is kept once.
    /// </summary>
    [TestMethod]
    public void ATitleInBothCanBeLeftOrAddedBesideIt()
    {
        Add(Pack, "maze.dsk", 1, "Maze", "Apple II");
        Start(Pack, "Maze");
        Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
        string before = Text(Mine);
        TitleCopy plan = Copier.Plan(Ids(Pack)).Single();

        Copier.Copy([plan with { Choice = TitleChoice.Leave }], CancellationToken.None).Titles.Should().Be(0);
        Text(Mine).Should().Be(before);

        LibraryCopy separate = Copier.Copy([plan with { Choice = TitleChoice.Separate }], CancellationToken.None);
        separate.Copied.Should().BeEmpty();
        string after = Text(Mine);
        Copier.TakeBack(separate, _ => null).Should().BeTrue();
        Text(Mine).Should().Be(before);
        Copier.Copy([plan with { Choice = TitleChoice.Separate }], CancellationToken.None);
        Text(Mine).Should().Be(after);
        JsonObject[] titles = [.. Titles(Mine)];
        titles.Should().HaveCount(2);
        JsonObject release = LibraryTitles.Releases(titles[1]).Single();
        LibraryTitles.Text(titles[1], "id").Should().NotBe(plan.Id);
        LibraryTitles.Texts(LibraryTitles.Starts(release).Single()["images"])
            .Should().Equal(LibraryTitles.Text(LibraryTitles.Images(release).Single(), "id"));

        Files(Mine).Should().ContainSingle();
    }

    /// <summary>
    ///  Two images of one name both go in, the second in a folder of its own, and a missing one is described.
    ///  A missing one that the other library described is there once a library that has it is copied.
    /// </summary>
    [TestMethod]
    public void ImagesKeepApartAndTogether()
    {
        Add(Mine, "maze.dsk", 9, "Other", "Apple II", folder: "Maze");
        Add(Pack, "maze.dsk", 1, "Maze", "Apple II", folder: "Maze");
        string file = Path.Join(Pack.Root, "Maze", "maze.dsk");
        byte[] bytes = File.ReadAllBytes(file);
        File.Delete(file);

        LibraryCopy described = Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
        (described.Missing, described.Copied.Count).Should().Be((1, 0));
        PathOf("Maze").Should().Be("Maze 2/maze.dsk");

        File.WriteAllBytes(file, bytes);
        LibraryCopy supplied = Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
        supplied.Copied.Should().ContainSingle();
        new LibraryEditor(Mine).Check(Local).Problems.Should().BeEmpty();
        File.ReadAllBytes(Path.Join(Mine.Root, PathOf("Maze"))).Should().Equal(bytes);
        Copier.TakeBack(supplied, _ => null).Should().BeTrue();
        Files(Mine).Should().ContainSingle();

        string PathOf(string name) => LibraryTitles.Text(
            LibraryTitles.All(Titles(Mine)).Single(each => LibraryTitles.Text(each.Title, "name") == name).Image,
            "path") ?? "";
    }

    /// <summary>
    ///  A title moved goes with its file, but for one that another title has or that has to stay, and comes back.
    /// </summary>
    [TestMethod]
    public void ATitleMovedComesBack()
    {
        Add(Pack, "one.dsk", 1, "One", "Apple II");
        Add(Pack, "two.dsk", 2, "Two", "Apple II");
        Add(Pack, "two.dsk", 2, "Three", "Apple II");
        Add(Pack, "four.dsk", 4, "Four", "Apple II");
        string pack = Text(Pack);
        string[] files = [.. Files(Pack)];
        files.Should().HaveCount(3);
        IReadOnlyList<TitleCopy> plan = [.. Copier.Plan(Ids(Pack)).Where(title => title.Name != "Three")];

        LibraryCopy moved = Copier.Move(plan, path => path.EndsWith("four.dsk", StringComparison.Ordinal) ? "A machine uses it." : null, CancellationToken.None);

        moved.Titles.Should().Be(3);
        moved.Left.Should().ContainSingle(left => left.Why == "A machine uses it.");
        Titles(Pack).Select(title => LibraryTitles.Text(title, "name")).Should().Equal("Three");
        Files(Pack).Select(Path.GetFileName).Should().BeEquivalentTo("two.dsk", "four.dsk");
        Files(Mine).Should().HaveCount(3);
        new LibraryEditor(Pack).Check(Local).Problems.Should().BeEmpty();

        Copier.TakeBack(moved, _ => null).Should().BeTrue();
        Text(Pack).Should().Be(pack);
        Files(Pack).Should().BeEquivalentTo(files);
        Titles(Mine).Should().BeEmpty();
        Files(Mine).Should().BeEmpty();
    }

    /// <summary>
    ///  Taking a copy back leaves a title changed since, and a file that a machine wrote. Stopping leaves nothing.
    /// </summary>
    [TestMethod]
    public void WhatChangedSinceIsLeft()
    {
        Add(Pack, "one.dsk", 1, "One", "Apple II");
        IReadOnlyList<TitleCopy> plan = Copier.Plan(Ids(Pack));
        using CancellationTokenSource stop = new();
        stop.Cancel();
        Copier.Invoking(copier => copier.Copy(plan, stop.Token)).Should().Throw<OperationCanceledException>();
        Files(Mine).Should().BeEmpty();

        LibraryCopy copy = Copier.Copy(plan, CancellationToken.None);
        File.WriteAllBytes(copy.Copied[0].File, [1, 2, 3]);
        Copier.TakeBack(copy, _ => null).Should().BeTrue();
        Files(Mine).Should().ContainSingle();
        File.Delete(copy.Copied[0].File);

        copy = Copier.Copy(plan, CancellationToken.None);
        new LibraryEditor(Mine).Set("One", new Dictionary<string, JsonNode?> { ["year"] = "1983" }, from: null);
        Copier.TakeBack(copy, _ => null).Should().BeFalse();
        Titles(Mine).Should().ContainSingle();
    }

    /// <summary>
    ///  The tracks of a disk that is kept as a file for each are copied and kept once together, and go or stay together.
    /// </summary>
    [TestMethod]
    public void TheTracksOfADiskStayTogether()
    {
        string folder = Path.Join(Pack.Root, "Disk");
        Directory.CreateDirectory(folder);
        string[] tracks = [.. Enumerable.Range(0, 3).Select(track => Path.Join(folder, $"disk{track:00}.0.raw"))];
        foreach (string track in tracks) { File.WriteAllText(track, Path.GetFileName(track)); }
        new LibraryEditor(Pack).Add([tracks[0]], new ImageOf("Disk"), Local);

        LibraryCopy copy = Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);
        copy.Copied.Should().HaveCount(3);
        Copier.TakeBack(copy, path => path.EndsWith("00.0.raw", StringComparison.Ordinal) ? "A machine uses it." : null).Should().BeTrue();
        Files(Mine).Should().HaveCount(3);

        IReadOnlyList<TitleCopy> plan = Copier.Plan(Ids(Pack));
        LibraryCopy kept = Copier.Move(plan, path => path.EndsWith("01.0.raw", StringComparison.Ordinal) ? "A machine uses it." : null, CancellationToken.None);
        kept.Copied.Should().BeEmpty();
        kept.Left.Should().ContainSingle();
        Files(Pack).Should().HaveCount(3);
        Copier.TakeBack(kept, _ => null).Should().BeTrue();

        LibraryCopy moved = Copier.Move(plan, _ => null, CancellationToken.None);
        moved.Left.Should().BeEmpty();
        Files(Pack).Should().BeEmpty();
        Copier.TakeBack(moved, _ => null).Should().BeTrue();
        Files(Pack).Should().BeEquivalentTo(tracks);
    }

    /// <summary>
    ///  A move leaves the files of a library inside the one it moves from, and a link in the other library is not its image.
    /// </summary>
    [TestMethod]
    public void WhatIsNotTheLibrarysIsLeft()
    {
        Add(Pack, "one.dsk", 1, "One", "Apple II", folder: "Inner");
        string inner = Path.Join(Pack.Root, "Inner", MediaLibrary.FileName);
        new LibraryFile("Inner").Save(inner);

        LibraryCopy moved = Copier.Move(Copier.Plan(Ids(Pack)), _ => null, CancellationToken.None);
        moved.Left.Should().ContainSingle();
        File.Exists(Path.Join(Pack.Root, "Inner", "one.dsk")).Should().BeTrue();
        Copier.TakeBack(moved, _ => null).Should().BeTrue();
        File.Delete(inner);

        if (OperatingSystem.IsWindows()) { return; }
        File.CreateSymbolicLink(Path.Join(Mine.Root, "link.dsk"), Path.Join(Pack.Root, "Inner", "one.dsk"));
        Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None).Copied.Should().ContainSingle();
    }

    /// <summary>
    ///  A start that names no image starts the same one once its release has more, and its machine.
    /// </summary>
    [TestMethod]
    public void AJoinedStartStartsItsOwnImage()
    {
        Add(Mine, "boot.dsk", 1, "Game", "Apple II");
        Add(Pack, "game.dsk", 2, "Game", "Apple II");
        string release = LibraryTitles.Text(LibraryTitles.Releases(Titles(Mine)[0]).Single(), "id") ?? "";
        new LibraryEditor(Mine).Set(release, new Dictionary<string, JsonNode?>
        {
            ["machines"] = "apple2-iie"
        }, from: null);

        new LibraryEditor(Pack).Change(file =>
        {
            JsonObject theirs = LibraryTitles.Releases(file.Titles[0]).Single();
            theirs["id"] = release;
            theirs["machines"] = new JsonArray("apple2-iiplus");
            theirs["starts"] = new JsonArray(new JsonObject { ["id"] = LibraryTitles.NewId(), ["name"] = "Start" });
            return true;
        });

        Copier.Copy(Copier.Plan(Ids(Pack)), CancellationToken.None);

        JsonObject has = LibraryTitles.Releases(Titles(Mine).Single()).Single();
        JsonObject start = LibraryTitles.Starts(has).Single();
        LibraryTitles.Images(has).Should().HaveCount(2);
        LibraryTitles.Texts(start["images"]).Should().Equal(LibraryTitles.Text(LibraryTitles.Images(has).Last(), "id"));
        LibraryTitles.Text(start, "machine").Should().Be("apple2-iiplus");
    }

    private static List<JsonObject> Titles(MediaLibrary library) => new LibraryEditor(library).Read().Titles;

    private static string Text(MediaLibrary library) => new JsonArray([.. Titles(library)]).ToJsonString();

    private static string[] Ids(MediaLibrary library) => [.. Titles(library).Select(title => LibraryTitles.Text(title, "id")).OfType<string>()];

    private static string[] Files(MediaLibrary library) => !Directory.Exists(library.Root)
        ? []
        : [.. Directory.EnumerateFiles(library.Root, "*", SearchOption.AllDirectories).Where(file => Path.GetFileName(file) != MediaLibrary.FileName)];

    private void Add(MediaLibrary library, string name, byte seed, string title, string platform, string? publisher = null, int? year = null, string? folder = null)
    {
        Directory.CreateDirectory(library.Root);
        string path = Path.Join(_root, name);
        byte[] bytes = new byte[143360];
        bytes[70000] = seed;
        File.WriteAllBytes(path, bytes);
        new LibraryEditor(library).Add([path], new ImageOf(title, Release: null, Platform: platform)
        {
            Publisher = publisher, Year = year, Folder = folder
        }, Local);
    }

    // Has a title's first release start with its image named.
    private static void Start(MediaLibrary library, string title) => new LibraryEditor(library).Change(file =>
    {
        JsonObject release = LibraryTitles.Releases(file.Titles.Single(each => LibraryTitles.Text(each, "name") == title)).First();
        release["starts"] = new JsonArray(new JsonObject
        {
            ["id"] = LibraryTitles.NewId(),
            ["name"] = "Start",
            ["images"] = new JsonArray(LibraryTitles.Text(LibraryTitles.Images(release).First(), "id"))
        });

        return true;
    });
}
