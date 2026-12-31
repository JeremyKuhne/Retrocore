// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  The libraries' titles in the media library.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class DesktopLibraryTests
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
        _root = Path.Join(Path.GetTempPath(), $"retrocore-titles-{Guid.NewGuid():N}");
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

    /// <summary>
    ///  Every library's titles are listed together, by name, with what a person chooses one by.
    /// </summary>
    [TestMethod]
    public void EveryLibrarysTitlesAreListed()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "1.0" });
        LibraryEditor systems = Add("Systems", "dos.d64", new ImageOf
        {
            Title = "A System", Platform = "Commodore 64"
        });

        systems.Set("A System", new Dictionary<string, JsonNode?>
        {
            ["publisher"] = "Example", ["year"] = "1983"
        }, from: null);

        File.WriteAllBytes(Path.Join(_root, "Data", "Systems", "loose.d64"), Disk("LOOSE"));

        MediaListing listing = new TitlesLocation().List(CancellationToken.None);

        listing.Items.Select(row => row.Name).Should().Equal("A System", "Maze");
        MediaItem system = listing.Items[0];
        (system.Type, system.Amount, system.Detail).Should().Be(("Example", "1983", "Commodore 64"));
        listing.Summary.Should().Be("2 titles, and 1 image in no title");
        listing.Header.Should().BeNull();
        system.Preview(kind: null)?.Text.Should().Contain("Library: Systems").And.Contain("A System/dos.d64");
    }

    /// <summary>
    ///  A filter finds a title by every word a library says of it.
    /// </summary>
    [TestMethod]
    public void AFilterTakesTheTitlesWords()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64" });
        Add("Games", "cave.d64", new ImageOf { Title = "Cave", Platform = "VIC-20" });
        MediaTab tab = new(new TitlesLocation());
        tab.Listing = tab.Location.List(CancellationToken.None);

        tab.Filter = "commodore maz";
        tab.Rows.Select(row => row.Name).Should().Equal("Maze");
        tab.Filter = "64 maze";
        tab.Rows.Should().ContainSingle();
        tab.Filter = "commodore cave";
        tab.Rows.Should().BeEmpty();
    }

    /// <summary>
    ///  A title lists its releases with the machine each starts on, or why one cannot, and a release its images.
    /// </summary>
    [TestMethod]
    public void ATitleSaysWhatItStartsOn()
    {
        LibraryEditor games = Add("Games", "maze.d64", new ImageOf
        {
            Title = "Maze", Platform = "Commodore 64", Release = "1.0"
        });

        Add("Games", "maze2.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "2.0" });
        File.Delete(Path.Join(_root, "Data", "Games", "Maze", "maze2.d64"));
        MediaItem title = new TitlesLocation().List(CancellationToken.None).Items.Should().ContainSingle().Subject;
        title.Entry?.Startable.Should().BeNull("a title with two releases asks which");

        MediaLocation place = title.Open?.Invoke() ?? throw new AssertFailedException("The title does not open.");
        MediaListing listing = place.List(CancellationToken.None);

        listing.Header?.Starts.Should().BeTrue();
        listing.Items.Select(row => (row.Name, row.Type, row.Detail)).Should().Equal(
            ("Commodore 64, 1.0", "1 image", "Commodore 64"),
            ("Commodore 64, 2.0", "1 image", "Can't start"));

        listing.Items[0].Preview(kind: null)?.Text.Should().Contain("Types: LOAD\"*\",8,1, RUN");
        listing.Items[1].Problem.Should().Contain("is not in the library");
        place.Parent?.Location.Key.Should().Be(new TitlesLocation(Path.Join(_root, "Data", "Games")).Key);

        MediaItem image = Images(0);
        (image.Name, image.Kind).Should().Be(("maze.d64", MediaItemKind.Image));
        image.Open?.Invoke().Should().BeOfType<ImageLocation>();
        MediaLocation release = listing.Items[0].Open?.Invoke() ?? throw new AssertFailedException("The release does not open.");
        MediaTab tab = new(release);
        tab.Go(image.Open?.Invoke() ?? throw new AssertFailedException("The image does not open."));
        tab.Back();
        tab.Select.Should().Equal((image.Name, image.Key));

        // A release open already is read again from the library.
        File.Delete(image.LocalPath ?? "");
        release.List(CancellationToken.None).Items.Should().ContainSingle().Which.Problem.Should().NotBeNull();
        MediaItem missing = Images(1);
        missing.Problem.Should().NotBeNull();
        missing.Preview(kind: null)?.Text.Should().Contain("(missing)");
        games.Read().Titles.Should().ContainSingle();

        MediaItem Images(int release) =>
            listing.Items[release].Open?.Invoke().List(CancellationToken.None).Items.Should().ContainSingle().Subject
                ?? throw new AssertFailedException("The release does not open.");
    }

    /// <summary>
    ///  A library opens as its titles, and one with none as its folder.
    /// </summary>
    [TestMethod]
    public void ALibraryOpensAsItsTitles()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze" });
        string empty = Directory.CreateDirectory(Path.Join(_root, "Data", "Empty")).FullName;
        LibraryFolders.Add(RetrocorePlaces.Current, empty, archive: true);

        TitlesLocation.Open(Path.Join(_root, "Data", "Games")).Should().BeOfType<TitlesLocation>().Which.Title.Should().Be("Games");
        TitlesLocation.Open(empty).Should().BeOfType<LocalLocation>();

        // One whose file is damaged still shows its images.
        File.WriteAllText(Path.Join(empty, MediaLibrary.FileName), "{ no");
        MediaLibraries.LookAgain();
        TitlesLocation.Open(empty).Should().BeOfType<LocalLocation>();
        Action gone = () => new TitlesLocation(Path.Join(_root, "Nowhere"), "Nowhere").List(CancellationToken.None);
        gone.Should().Throw<IOException>();
    }

    /// <summary>
    ///  Two libraries can have a title of one name, and going back from one selects that one.
    /// </summary>
    [TestMethod]
    public void BackSelectsTheTitleItCameFrom()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze" });
        Add("Others", "maze2.d64", new ImageOf { Title = "Maze" });
        TitlesLocation all = new();
        IReadOnlyList<MediaItem> rows = all.List(CancellationToken.None).Items;
        rows.Select(row => row.Key).Should().OnlyHaveUniqueItems();
        MediaTab tab = new(all);

        tab.Go(rows[1].Open?.Invoke() ?? throw new AssertFailedException("The title does not open."));
        tab.Back();

        tab.Select.Should().Equal(("Maze", rows[1].Key));
    }

    /// <summary>
    ///  A library's list says what is wrong with that library, and not with another.
    /// </summary>
    [TestMethod]
    public void AListSaysOnlyItsOwnLibrarysProblems()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze" });
        Add("Others", "cave.d64", new ImageOf { Title = "Cave" });
        string others = Path.Join(_root, "Data", "Others");
        File.WriteAllText(Path.Join(others, MediaLibrary.FileName), "{ no");
        MediaLibraries.LookAgain();

        new TitlesLocation(Path.Join(_root, "Data", "Games"), "Games").List(CancellationToken.None).Problems.Should().BeEmpty();
        new TitlesLocation(others, "Others").List(CancellationToken.None).Problems.Should().NotBeEmpty();
        new TitlesLocation().List(CancellationToken.None).Problems.Should().NotBeEmpty();
    }

    /// <summary>
    ///  Another person's library cannot say where an image is on this PC.
    /// </summary>
    [TestMethod]
    public void AnImagesFileIsNotTakenFromTheLibrary()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze" });
        string root = Path.Join(_root, "Data", "Games");
        string elsewhere = Path.Join(_root, "maze.d64");
        File.Delete(Path.Join(root, "Maze", "maze.d64"));
        string file = Path.Join(root, MediaLibrary.FileName);
        JsonObject written = JsonNode.Parse(File.ReadAllText(file)) as JsonObject ?? throw new AssertFailedException("No library.");
        JsonObject image = written["titles"]?[0]?["releases"]?[0]?["images"]?[0] as JsonObject ?? throw new AssertFailedException("No image.");
        image["file"] = elsewhere;
        File.WriteAllText(file, written.ToJsonString());
        MediaLibraries.LookAgain();

        MediaItem title = new TitlesLocation(root, "Games").List(CancellationToken.None).Items.Should().ContainSingle().Subject;
        MediaItem? release = title.Open?.Invoke().List(CancellationToken.None).Items[0];
        MediaItem? row = release?.Open?.Invoke().List(CancellationToken.None).Items[0];

        row.Should().NotBeNull();
        (row?.LocalPath, row?.Open, row?.Entry).Should().Be((null, null, null));
        row?.Problem.Should().NotBeNull();
    }

    /// <summary>
    ///  A title knows the machines started from it, by the ids its machine file keeps, also once the machine is saved.
    /// </summary>
    [TestMethod]
    public void ATitleLeadsBackToItsMachines()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "1.0" });
        Add("Games", "maze2.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "2.0" });
        TitleEntry before = Title();
        before.Machines.Should().BeEmpty();
        string second = LibraryTitles.Text(LibraryTitles.Releases(before.Title).Last(), "id") ?? "";
        LibraryStart start = before.ReleaseOf(second)?.Starting(start: null) ?? throw new AssertFailedException("There is no release.");
        start.Files.Should().ContainSingle().Which.Should().EndWith("maze2.d64");
        MachineLibrary machines = new(RetrocorePlaces.Current, keeps: _ => false, inUse: _ => false);
        JsonObject made = machines.Create(new JsonObject
        {
            ["name"] = "Maze on Commodore 64", ["machine"] = "c64", ["recent"] = true, ["title"] = start.Title?.ToJson()
        });

        machines.Create(new JsonObject { ["name"] = "Another", ["machine"] = "c64", ["recent"] = true });

        TitleEntry title = Title();
        title.Machines.Select(machine => machine.Name).Should().Equal("Maze on Commodore 64");
        title.ReleaseOf(second)?.Machines.Should().ContainSingle();
        title.ReleaseOf(LibraryTitles.Text(LibraryTitles.Releases(title.Title).First(), "id") ?? "")?.Machines.Should().BeEmpty();
        PlaceHeader? header = title.Open().List(CancellationToken.None).Header;
        header?.Entry?.Machines.Should().Equal(title.Machines);

        machines.Keep(new JsonObject { ["path"] = made["path"]?.GetValue<string>(), ["name"] = "Mine" });
        Title().Machines.Select(machine => machine.Name).Should().Equal("Mine");

        // The last used leads, whether it is saved or not, and a title that is none doesn't hide the others.
        machines.Create(new JsonObject { ["name"] = "Alpha", ["machine"] = "c64", ["title"] = start.Title?.ToJson() });
        JsonObject odd = machines.Create(new JsonObject { ["name"] = "Odd", ["machine"] = "c64" });
        string oddPath = odd["path"]?.GetValue<string>() ?? "";
        JsonObject text = JsonNode.Parse(File.ReadAllText(oddPath)) as JsonObject ?? [];
        text["title"] = new JsonObject { ["id"] = new JsonObject(), ["later"] = 1 };
        File.WriteAllText(oddPath, text.ToJsonString());
        MachineFile.Read(oddPath).ToJson()["title"]?.ToJsonString().Should().Be("""{"id":{},"later":1}""");
        foreach (string last in (string[])["Mine", "Alpha", "Mine"])
        {
            string path = Title().Machines.Single(machine => machine.Name == last).Path;
            machines.Used(new JsonObject { ["path"] = path });
            Title().Machines.Select(machine => machine.Name).First().Should().Be(last);
            Thread.Sleep(20);
        }

        // Saving a machine is not using it.
        JsonObject older = machines.Create(new JsonObject
        {
            ["name"] = "Older", ["machine"] = "c64", ["recent"] = true, ["title"] = start.Title?.ToJson()
        });

        Thread.Sleep(20);
        machines.Used(new JsonObject { ["path"] = Title().Machines.Single(machine => machine.Name == "Alpha").Path });
        machines.Keep(new JsonObject { ["path"] = older["path"]?.GetValue<string>(), ["name"] = "Older, Saved" });
        Title().Machines.Select(machine => machine.Name).Should().Equal("Alpha", "Older, Saved", "Mine");

        TitleEntry Title() => new TitlesLocation().List(CancellationToken.None).Items.Single().Entry
            ?? throw new AssertFailedException("The row is no title.");
    }

    /// <summary>
    ///  A machine finds the cheat sheet and the pictures of the title and the release it was started from, and adds its
    ///  screen to them.
    /// </summary>
    [TestMethod]
    public void AMachineFindsWhatGoesWithItsTitle()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "1.0" });
        Add("Games", "maze2.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "2.0" });
        TitleEntry title = new TitlesLocation().List(CancellationToken.None).Items.Single().Entry ?? throw new AssertFailedException("The row is no title.");
        string[] releases = [.. LibraryTitles.Releases(title.Title).Select(release => LibraryTitles.Text(release, "id") ?? "")];
        LibraryExtras extras = new(title.Library);
        string sheet = Path.Join(_root, "keys.md");
        File.WriteAllText(sheet, "# Keys");
        string picture = Path.Join(_root, "box.png");
        File.WriteAllBytes(picture, LibraryExtras.ToPng(new byte[4], 1, 1));
        extras.Add(LibraryTitles.Text(title.Title, "id") ?? "", [sheet], kind: null, name: null, origin: null, from: null);
        extras.Add(releases[0], [picture], "box", "First box", origin: null, from: null);
        extras.Add(releases[1], [picture], "label", name: null, origin: null, from: null);
        LibraryStart start = title.ReleaseOf(releases[1])?.Starting(start: null) ?? throw new AssertFailedException("There is no release.");
        MachineLibrary machines = new(RetrocorePlaces.Current, keeps: _ => false, inUse: _ => false);
        string machine = machines.Create(new JsonObject
        {
            ["name"] = "Maze", ["machine"] = "c64", ["title"] = start.Title?.ToJson()
        })["path"]?.GetValue<string>() ?? "";

        string other = machines.Create(new JsonObject
        {
            ["name"] = "Other", ["machine"] = "c64"
        })["path"]?.GetValue<string>() ?? "";

        PlayedTitle.Find(other).Should().BeNull();
        PlayedTitle.Find(Path.Join(_root, "gone.retrocore")).Should().BeNull();
        PlayedTitle played = PlayedTitle.Find(machine) ?? throw new AssertFailedException("The title was not found.");
        played.Name.Should().Be("Maze");
        played.Sheets.Should().Equal(("Cheat sheet", "# Keys"));
        played.Extras.Select(extra => extra.Kind).Should().Equal("cheat-sheet", "label");

        played.AddScreenshot(LibraryExtras.ToPng(new byte[8], 2, 1));
        played.AddScreenshot(LibraryExtras.ToPng(new byte[16], 2, 2));
        played = PlayedTitle.Find(machine) ?? throw new AssertFailedException("The title was not found.");
        played.Extras.Where(extra => extra.Kind == "screenshot").Select(extra => extra.Path).Should().Equal("Maze/Screen.png", "Maze/Screen 2.png");

        IReadOnlyList<TitleExtra>? page = title.Open().List(CancellationToken.None).Header?.Extras;
        page?.Select(extra => extra.Name).Should().Equal(
            "Cheat sheet",
            "Screenshot",
            "Screenshot",
            "First box, Commodore 64, 1.0",
            "Label, Commodore 64, 2.0");

        TitleExtra.PictureOf(page ?? [])?.Name.Should().Be("First box, Commodore 64, 1.0");
        ExtraLink.Of(page ?? []).Select(link => link.Text).Should().Equal(
            "Cheat sheet",
            "2 screenshots",
            "First box, Commodore 64, 1.0",
            "Label, Commodore 64, 2.0");

        // One that is gone says so in the cheat sheet's place.
        File.Delete(Path.Join(title.Library.Root, "Maze", "keys.md"));
        PlayedTitle.Find(machine)?.Sheets.Single().Text.Should().Contain("read");
    }

    /// <summary>
    ///  A title's pictures can be of another kind, of a release or of all, first, or gone, and each keeps its file.
    /// </summary>
    [TestMethod]
    public void ATitlesPicturesAreChanged()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "1.0" });
        Add("Games", "maze2.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "2.0" });
        TitleEntry entry = new TitlesLocation().List(CancellationToken.None).Items.Single().Entry ?? throw new AssertFailedException("The row is no title.");
        string title = LibraryTitles.Text(entry.Title, "id") ?? "";
        string release = LibraryTitles.Text(LibraryTitles.Releases(entry.Title).First(), "id") ?? "";
        LibraryExtras extras = new(entry.Library);
        foreach (string kind in (string[])["map", "screenshot", "box"])
        {
            string picture = Path.Join(_root, $"{kind}.png");
            File.WriteAllBytes(picture, LibraryExtras.ToPng(new byte[4 * kind.Length], kind.Length, 1));
            extras.Add(title, [picture], kind, name: null, origin: null, from: null);
        }

        Kinds().Should().Equal(["box", "screenshot", "map"], "the box is what a title is known by");
        Change((file, id) => ExtraEdits.ShowFirst(file, id), "map");
        Kinds().Should().Equal("map", "box", "screenshot");
        Change((file, id) => ExtraEdits.ShowFirst(file, id), "screenshot");
        Kinds().Should().Equal(["screenshot", "box", "map"], "one is first at a time");

        Change((file, id) => ExtraEdits.SetKind(file, id, "label"), "map");
        Change((file, id) => ExtraEdits.SetNotes(file, id, "Front"), "label");
        Change((file, id) => ExtraEdits.Move(file, id, release), "label");
        TitleExtra label = Pictures().Single(each => each.Kind == "label");
        LibraryTitles.Text(label.Extra, "notes").Should().Be("Front");
        label.Edition.Should().NotBeNull("it is of the release");
        Change((file, id) => ExtraEdits.SetNotes(file, id, notes: null), "label");
        Change((file, id) => ExtraEdits.Move(file, id, release: null), "label");
        label = Pictures().Single(each => each.Kind == "label");
        label.Extra["notes"].Should().BeNull();
        label.Edition.Should().BeNull("it is of the title again");

        string kept = Path.Join(entry.Library.Root, label.Path);
        Change((file, id) => ExtraEdits.Remove(file, id), "label");
        Kinds().Should().Equal("screenshot", "box");
        File.Exists(kept).Should().BeTrue("its file stays");
        string gone = LibraryTitles.Text(label.Extra, "id") ?? "";
        FluentActions.Invoking(() => new LibraryArranger(entry.Library).Change(file => ExtraEdits.Remove(file, gone))).Should().Throw<ArgumentException>();

        IReadOnlyList<TitleExtra> Pictures() => TitleExtra.PicturesOf(TitleExtra.Of(entry.Library, new LibraryEditor(entry.Library).Read().Titles.Single()));
        IEnumerable<string> Kinds() => Pictures().Select(each => each.Kind);
        void Change(Action<LibraryFile, string> change, string kind)
        {
            string id = LibraryTitles.Text(Pictures().Single(each => each.Kind == kind).Extra, "id") ?? "";
            new LibraryArranger(entry.Library).Change(file => change(file, id));
        }
    }

    /// <summary>
    ///  The images that are in no title are listed for every library, with the platform each is for, and no other files.
    /// </summary>
    [TestMethod]
    public void ImagesInNoTitleAreListed()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64" });
        Add("Systems", "dos.d64", new ImageOf { Title = "A System", Platform = "Commodore 64" });
        Directory.CreateDirectory(Path.Join(_root, "Data", "Games", "New"));
        File.WriteAllBytes(Path.Join(_root, "Data", "Games", "New", "loose.d64"), Disk("LOOSE"));
        File.WriteAllBytes(Path.Join(_root, "Data", "Systems", "also.d64"), Disk("ALSO"));
        File.WriteAllText(Path.Join(_root, "Data", "Systems", "notes.txt"), "Not an image");

        MediaListing listing = new UntitledLocation().List(CancellationToken.None);

        listing.Items.Select(row => row.Name).Should().Equal("also.d64", "loose.d64");
        listing.Summary.Should().Be("2 images");
        listing.Items.Select(row => row.Detail).Should().Equal("Commodore 64", "Commodore 64");
        listing.Items.Select(row => row.Untitled?.CanSort).Should().Equal(true, true);
        listing.Items.Select(row => row.Untitled?.Library.Name).Should().Equal("Systems", "Games");
        new TitlesLocation().List(CancellationToken.None).Summary.Should().Be("2 titles, and 2 images in no title");
        UntitledImages.Among(["A/track00.0.raw"], ["A/track01.0.raw", "B/track01.0.raw", "B/track00.0.raw"]).Should().Equal("B/track00.0.raw");

        // Why the first that can't be sorted is not.
        UntitledImage loose = listing.Items[1].Untitled ?? throw new AssertFailedException("The row is no image.");
        UntitledImage clouded = loose with
        {
            Image = new() { ["inCloud"] = true }
        };

        UntitledImage.WhyNot([loose]).Should().BeNull();
        UntitledImage.WhyNot([loose, clouded]).Should().Be("Only the cloud has the image. Download it first");
        UntitledImage.WhyNot([clouded with { IsReadOnly = true }]).Should().Be("Games is read-only");
        new TitleFilter("Commodore 64", Kind: null, CanStart: false).TakesPlatform("commodore 64").Should().BeTrue();
        new TitleFilter("Commodore 64", Kind: null, CanStart: false).TakesPlatform(platform: null).Should().BeFalse();
        TitleFilter.Every.TakesPlatform(platform: null).Should().BeTrue();
    }

    /// <summary>
    ///  A title has the images of all of its releases to explore, and a release its own.
    /// </summary>
    [TestMethod]
    public void ATitleHasItsReleasesImages()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "1.0" });
        Add("Games", "maze2.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "2.0" });
        TitleEntry title = new TitlesLocation().List(CancellationToken.None).Items.Single().Entry ?? throw new AssertFailedException("The row is no title.");
        title.Images.Select(image => Path.GetFileName(image.File)).Should().Equal("maze.d64", "maze2.d64");
        (title with { Release = LibraryTitles.Releases(title.Title).Last() }).Images.Should().ContainSingle();
        File.Delete(title.Images[0].File);
        new TitlesLocation().List(CancellationToken.None).Items.Single().Entry?.Images.Should().ContainSingle("one is not there any more");
    }

    /// <summary>
    ///  Titles are chosen by platform, kind and whether they start, all of one release, and Back gives the choice again.
    /// </summary>
    [TestMethod]
    public void TitlesAreChosenByPlatformKindAndStart()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Kind = "game" });
        Add("Games", "maze2.d64", new ImageOf { Title = "Maze", Platform = "Nonesuch 1", Kind = "game" });
        Add("Games", "lost.d64", new ImageOf { Title = "Lost", Platform = "Nonesuch 1", Kind = "game" });
        Add("Games", "tool.d64", new ImageOf { Title = "Tool", Platform = "Commodore 64", Kind = "system" });
        foreach (string gone in (string[])["Maze/maze2.d64", "Lost/lost.d64"])
        {
            File.Delete(Path.Join(_root, "Data", "Games", gone));
        }

        MediaTab tab = new(new TitlesLocation());
        MediaListing listing = tab.Location.List(CancellationToken.None);
        tab.Listing = listing;

        Shown(TitleFilter.Every).Should().Equal("Lost", "Maze", "Tool");
        Shown(new("commodore 64", Kind: null, CanStart: false)).Should().Equal("Maze", "Tool");
        Shown(new("Nonesuch 1", "Game", CanStart: false)).Should().Equal("Lost", "Maze");
        Shown(new(Platform: null, "System", CanStart: false)).Should().Equal("Tool");

        // Until it is known what starts, nothing does.
        Shown(new(Platform: null, Kind: null, CanStart: true)).Should().BeEmpty();
        tab.Startable = Task.FromResult(listing.Startable?.Invoke([]) ?? throw new AssertFailedException("It lists no titles."));
        Shown(new(Platform: null, Kind: null, CanStart: true)).Should().Equal("Maze", "Tool");
        Shown(new("Nonesuch 1", Kind: null, CanStart: true)).Should().BeEmpty();

        TitleFilter games = new("Commodore 64", "Game", CanStart: false);
        tab.Titles = games;
        tab.Filter = "maz";
        tab.Go(tab.Rows.Single().Entry?.Open() ?? throw new AssertFailedException("The row is no title."));
        (tab.Titles, tab.Filter).Should().Be((TitleFilter.Every, ""));
        tab.Back();
        (tab.Titles, tab.Filter).Should().Be((games, "maz"));

        // Each visit to a list has its own, and what could start is shown until it is found again.
        tab.Listing = listing;
        tab.Startable = Task.FromResult(listing.Startable.Invoke([]));
        tab.Titles = new(Platform: null, Kind: null, CanStart: true);
        tab.Go(tab.Rows.First().Entry?.Open() ?? throw new AssertFailedException("The row is no title."));
        tab.Go(new TitlesLocation());
        tab.Back();
        tab.Back();
        tab.Titles.CanStart.Should().BeTrue();
        tab.Listing = listing;
        tab.Rows.Should().ContainSingle();

        IEnumerable<string> Shown(TitleFilter titles)
        {
            tab.Titles = titles;
            return [.. tab.Rows.Select(row => row.Name)];
        }
    }

    /// <summary>
    ///  A release to edit has its images with the machines that take them, and the one that starts it says its machine
    ///  until a start names another.
    /// </summary>
    [TestMethod]
    public void AReleaseSaysWhatItsStartsCanUse()
    {
        LibraryEditor editor = Add("Games", "maze.d64", new ImageOf { Title = "Maze" });
        Add("Games", "maze2.d64", new ImageOf { Title = "Maze", Use = "startup" });
        JsonObject release = LibraryTitles.Releases(editor.Read().Titles.Single()).Single();
        JsonObject[] images = [.. LibraryTitles.Images(release)];
        images.Should().HaveCount(2);

        MediaLibrary library = MediaLibrary.Read(Path.Join(_root, "Data", "Games"), "Games", readOnly: false, []);
        StartupRelease read = StartupRelease.Read(library, LibraryTitles.Text(release, "id") ?? "");
        read.Images.Should().HaveCount(2);
        read.First?.Id.Should().Be(LibraryTitles.Text(images[1], "id"));
        read.First?.Machines.Select(machine => machine.Id).Should().Contain("c64");
        read.MachineOf([])?.Id.Should().Be("c64");
        read.MachineOf(new() { ["machine"] = "c128" })?.Id.Should().Be("c128");
        read.MachineOf(new() { ["images"] = new JsonArray("gone") }).Should().BeNull();
    }

    /// <summary>
    ///  What a start needs ROMs for is its machine with the drives its disks go in, but not the disks.
    /// </summary>
    [TestMethod]
    public void AStartsMachineIsBuiltWithItsDrivesEmpty()
    {
        string folder = Path.Join(_root, "Data");
        CatalogMachine msx = LibraryStart.MachineNamed("msx");
        JsonObject configuration = MachineCatalog.Configuration(msx, StartKind.Disk, Path.Join(folder, "a.dsk"));
        JsonObject other = MachineCatalog.Configuration(msx, StartKind.Disk, Path.Join(folder, "b.dsk"));
        JsonObject bare = MachineRoms.Bare(new(msx, configuration, Script: null));
        bare["disks"]?.ToJsonString().Should().Be("[null]");
        MachineRoms.Bare(new(msx, other, Script: null)).ToJsonString().Should().Be(bare.ToJsonString());

        // These sources have the machine's own ROM, but not the disk interface's.
        string sources = Path.Join(_root, "Sources");
        foreach (string source in Directory.EnumerateFiles(MsxSdkModules.RomDirectory, "*.asm", SearchOption.AllDirectories))
        {
            string copy = Path.Join(sources, Path.GetRelativePath(MsxSdkModules.RomDirectory, source));
            Directory.CreateDirectory(Path.GetDirectoryName(copy) ?? sources);
            if (Path.GetFileName(source) != MsxSdkModules.DiskSource) { File.Copy(source, copy); }
        }

        bare["roms"] = "sdk";
        bare["sdkRoms"] = sources;
        bare["romDirectory"] = folder;
        MachineRoms.Has(bare, []).Should().BeFalse();
        bare.Remove("disks");
        MachineRoms.Has(bare, []).Should().BeTrue();
    }

    /// <summary>
    ///  A release's images are found to check out, with why the others are not, and are copied into a folder
    ///  under names of their own.
    /// </summary>
    [TestMethod]
    public void AReleasesImagesAreCopiedIntoAFolder()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "1.0" });
        Add("Games", "maze2.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64", Release = "1.0" });
        TitleEntry title = new TitlesLocation().List(CancellationToken.None).Items.Single().Entry
            ?? throw new AssertFailedException("The row is no title.");

        title.Label.Should().Be("Maze, Commodore 64, 1.0");
        LibraryEditor editor = new(title.Library);
        string release = title.Startable ?? "";
        (IReadOnlyList<string> files, IReadOnlyList<string> problems) = editor.ImagesOf(release, RetrocorePlaces.Current.LocalData);
        files.Select(Path.GetFileName).Should().Equal("maze.d64", "maze2.d64");
        problems.Should().BeEmpty();

        string folder = Path.Join(Path.GetDirectoryName(title.Library.Root), "Checked out");
        MachinePane.CopyTo(folder, files);
        MachinePane.CopyTo(folder, [files[0]]);
        Directory.GetFiles(folder).Select(Path.GetFileName).Order(StringComparer.Ordinal).Should().Equal("maze 2.d64", "maze.d64", "maze2.d64");

        File.Delete(files[1]);
        (files, problems) = editor.ImagesOf(release, RetrocorePlaces.Current.LocalData);
        files.Should().ContainSingle();
        problems.Should().Equal("Maze/maze2.d64 is not in the library.");
    }

    /// <summary>
    ///  A disk of KryoFlux streams is copied whole, into a folder of its own, and deleted whole.
    /// </summary>
    [TestMethod]
    public void ADiskOfStreamsIsCopiedWhole()
    {
        string disk = Path.Join(_root, "Maze Disk");
        Directory.CreateDirectory(disk);
        foreach (string track in (string[])["track00.0.raw", "track01.0.raw"])
        {
            File.WriteAllText(Path.Join(disk, track), track);
        }

        string folder = Path.Join(_root, "Copies");
        ImageCopy copy = ImageCopy.To(folder, Path.Join(disk, "track00.0.raw"));
        copy.Path.Should().Be(Path.Join(folder, "Maze Disk", "track00.0.raw"));
        File.ReadAllText(Path.Join(folder, "Maze Disk", "track01.0.raw")).Should().Be("track01.0.raw");
        ImageCopy.To(folder, Path.Join(disk, "track00.0.raw")).Path.Should().Contain("Maze Disk 2");
        copy.Delete();
        Directory.GetDirectories(folder).Select(Path.GetFileName).Should().Equal("Maze Disk 2");

        // A lone track goes in the folder itself, and is deleted without those it is beside.
        File.Delete(Path.Join(disk, "track01.0.raw"));
        File.WriteAllText(Path.Join(folder, "track02.0.raw"), "Another disk's");
        ImageCopy lone = ImageCopy.To(folder, Path.Join(disk, "track00.0.raw"));
        lone.Path.Should().Be(Path.Join(folder, "track00.0.raw"));
        lone.Delete();
        Directory.GetFiles(folder).Select(Path.GetFileName).Should().Equal("track02.0.raw");
    }

    /// <summary>
    ///  Go To lists the machines, the titles and the images in no title, each found by any words of it.
    /// </summary>
    [TestMethod]
    public void GoToListsMachinesTitlesAndImages()
    {
        LibraryEditor games = Add("Games", "maze.d64", new ImageOf
        {
            Title = "Maze", Platform = "Commodore 64", Release = "1.0"
        });

        Add("Games", "maze2.d64", new ImageOf { Title = "Maze", Platform = "Apple II", Release = "1.1" });
        Add("Games", "maze3.d64", new ImageOf { Title = "Maze", Platform = "VIC-20", Release = "1.2" });
        games.Set("Maze", new Dictionary<string, JsonNode?>
        {
            ["publisher"] = "Example", ["year"] = "1983"
        }, from: null);

        string loose = Path.Join(_root, "Data", "Games", "loose.d64");
        File.WriteAllBytes(loose, Disk("LOOSE"));
        string recent = Path.Join(_root, "maze.d64");
        JsonObject machines = new()
        {
            ["recent"] = new JsonArray(new JsonObject
            {
                ["path"] = "/m/a.retrocore", ["name"] = "My Machine", ["machine"] = "c64"
            }),
            ["dataFolders"] = new JsonArray(new JsonObject
            {
                ["machines"] = new JsonArray(
                    new JsonObject { ["path"] = "/m/a.retrocore", ["name"] = "My Machine" },
                    new JsonObject { ["path"] = "/m/b.retrocore", ["problem"] = "It cannot be read." })
            })
        };

        IReadOnlyList<QuickPickItem<GoToChoice>> items = GoTo.Items(() => machines, [], [recent, loose, Path.Join(_root, "gone.d64")]);

        items.Select(item => (item.Label, item.Trailing)).Should().Equal(
            ("Your machines", null),
            ("My Machine", "Commodore 64"),
            ("Titles", null),
            ("Maze", "Commodore 64, Apple II and 1 more"),
            ("Images", null),
            ("loose.d64", ""),
            ("maze.d64", "Opened lately"),
            ("Media library", null),
            (TitlesLocation.All, null));

        LibrarySearch.HasWords(items[3].Words ?? "", "vic-20 example maz").Should().BeTrue();
        items[3].Value?.Entry?.Open().Title.Should().Be("Maze");
        items[^1].Typed?.Invoke("zork").Should().Contain("zork");

        // Machines that cannot be listed leave the rest.
        GoTo.Items(() => throw new IOException("Gone."), [], []).Select(item => item.Label).Should().NotContain("Your machines").And.Contain("Maze");
    }

    /// <summary>
    ///  VS Code's Libraries view lists a title with what goes with it, and its Start makes a machine that the debug adapter
    ///  types the load command of.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void VisualStudioCodeStartsATitle()
    {
        Add("Games", "maze.d64", new ImageOf
        {
            Title = "Maze", Platform = "Commodore 64", Release = "1.0"
        });

        string root = Path.Join(_root, "Data", "Games");
        File.WriteAllBytes(Path.Join(root, "loose.d64"), Disk("LOOSE"));
        string sheet = Path.Join(_root, "keys.md");
        File.WriteAllText(sheet, "| N | North |");
        new LibraryExtras(MediaLibrary.Read(root, "Games", readOnly: false, [])).Add("Maze", [sheet], kind: null, name: null, origin: null, from: null);

        JsonObject titles = TitleRequests.Titles([]);
        titles["titles"].Should().BeOfType<JsonArray>().Which.Should().ContainSingle();
        (At(titles, "titles", 0, "name"), At(titles, "titles", 0, "libraryName"), At(titles, "titles", 0, "releases")).Should().Be(("Maze", "Games", "1"));
        At(titles, "images", 0, "file").Should().Be(Path.Join(root, "loose.d64"));
        At(titles, "images", 0, "medium").Should().Be("disk525");

        JsonObject of = new()
        {
            ["library"] = root, ["title"] = At(titles, "titles", 0, "id")
        };

        JsonObject title = TitleRequests.Title(of);
        (At(title, "releases", 0, "name"), At(title, "releases", 0, "machine")).Should().Be(("Commodore 64, 1.0", "Commodore 64"));
        At(title, "releases", 0, "images", 0, "file").Should().Be(Path.Join(root, "Maze", "maze.d64"));
        At(title, "releases", 0, "images", 0, "medium").Should().Be("disk525");
        of["extra"] = At(title, "extras", 0, "id");
        JsonObject extra = TitleRequests.Extra(of);
        (At(extra, "file"), At(extra, "type")).Should().Be((Path.Join(root, "Maze", "keys.md"), "text"));

        of["release"] = At(title, "releases", 0, "id");
        JsonObject machine = TitleRequests.Start(of);
        At(machine, "name").Should().Be("Maze on Commodore 64");
        At(TitleRequests.Title(of), "machines", 0, "path").Should().Be(At(machine, "path"));

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machineFile"] = At(machine, "path"), ["speed"] = "max", ["sound"] = "off", ["controllers"] = false, ["stopOnEntry"] = false
        });

        client.Request("configurationDone", []);
        string text = "";
        for (long end = Environment.TickCount64 + 60000; Environment.TickCount64 < end && !text.Contains("RUN", StringComparison.Ordinal); Thread.Sleep(50))
        {
            text = Text(client);
        }

        text.Should().Contain("LOAD\"*\",8,1").And.Contain("RUN");
        client.Request("disconnect", []);

        // With the disk taken out, nothing is typed for it.
        MachineFile file = MachineFile.Read(At(machine, "path") ?? "");
        file.State = new() { ["media"] = new JsonObject { ["disk8"] = null } };
        file.Save(At(machine, "path") ?? "");
        using (DapTestClient empty = new())
        {
            empty.Request("initialize", []);
            empty.Request("launch", new JsonObject
            {
                ["machineFile"] = At(machine, "path"), ["speed"] = "max", ["sound"] = "off", ["controllers"] = false, ["stopOnEntry"] = false
            });

            empty.Request("configurationDone", []);
            for (long end = Environment.TickCount64 + 60000; Environment.TickCount64 < end && !Text(empty).Contains("READY.", StringComparison.Ordinal);)
            {
                Thread.Sleep(50);
            }

            Thread.Sleep(1000);
            Text(empty).Should().Contain("READY.").And.NotContain("LOAD");
        }

        // An image that was moved is still found, and a link in its place is not followed.
        string moved = Path.Join(root, "moved.d64");
        File.Move(Path.Join(root, "Maze", "maze.d64"), moved);
        At(TitleRequests.Title(of), "releases", 0, "images", 0, "file").Should().Be(moved);
        if (!OperatingSystem.IsWindows())
        {
            File.Move(moved, Path.Join(_root, "outside.d64"));
            File.CreateSymbolicLink(Path.Join(root, "Maze", "maze.d64"), Path.Join(_root, "outside.d64"));
            At(TitleRequests.Title(of), "releases", 0, "images", 0, "file").Should().BeNull();
        }

        // One that is not in the list of libraries any more has nothing to start.
        of["library"] = Path.Join(_root, "Data", "Gone");
        FluentActions.Invoking(() => TitleRequests.Start(of)).Should().Throw<ArgumentException>().WithMessage("*not in the list*");
    }

    private static string? At(JsonNode? node, params object[] path)
    {
        foreach (object step in path)
        {
            node = step is int index ? node?[index] : node?[(string)step];
        }

        return node?.ToString();
    }

    private static string Text(DapTestClient client) =>
        string.Join('\n', (client.Request("retro/text", [])["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>()));

    /// <summary>
    ///  A drive is offered the other disks of its disk's title, then those used lately, then the libraries' others, and
    ///  a search looks through all of them.
    /// </summary>
    [TestMethod]
    public void ADriveIsOfferedItsTitlesDisksAndTheLibraries()
    {
        Add("Games", "quest1.d64", new ImageOf { Title = "Quest", Platform = "Commodore 64", Label = "Disk 1" });
        Add("Games", "quest2.d64", new ImageOf { Title = "Quest", Platform = "Commodore 64", Label = "Disk 2" });
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64" });
        Add("Games", "farm.d64", new ImageOf { Title = "Farm", Platform = "Commodore 64" });
        string own = Path.Join(_root, "mine.d64");
        File.WriteAllBytes(own, Disk("MINE"));
        DriveFit fit = new("machine", "drive8", "Drive 8", ["d64"], "c64");

        DriveOffers empty = DriveOffers.Find(fit, held: null, originalOf: _ => null, own: [], recent: []);
        empty.Held.Should().BeNull();
        empty.SameTitle.Should().BeEmpty();
        empty.Library.Should().HaveCount(4);
        string Of(string label) => empty.Library.Single(offer => offer.Label.Contains(label, StringComparison.Ordinal)).File;

        // One of another machine's, in no library, is not offered: its kind of file can be this drive's by chance.
        string[] recent = [Path.Join(_root, "other.d64"), Of("Maze")];
        DriveOffers offers = DriveOffers.Find(fit, Of("Disk 1"), originalOf: _ => null, own: [Of("Disk 1"), own, "gone.d64", "tape.tap"], recent);
        string held = offers.Held?.Label ?? "";
        held.Should().Contain("Quest").And.Contain("Disk 1");
        offers.SameTitle.Select(offer => offer.File).Should().Equal(Of("Disk 2"));
        offers.Recent.Select(offer => offer.File).Should().Equal(own, Of("Maze"));
        offers.Suggested(words: null).Select(offer => offer.File).Should().Equal(own, Of("Maze"), Of("Farm"));
        offers.Suggested("quest games").Select(offer => offer.File).Should().Equal(Of("Disk 2"));
        offers.Suggested("nothing").Should().BeEmpty();

        // The machine's copy of an archive's image has that image's title.
        string inside = Path.GetRelativePath(Path.Join(_root, "Data", "Games"), Of("Disk 1")).Replace('\\', '/');
        JsonObject original = new()
        {
            ["library"] = "Games",
            ["path"] = inside,
        };

        DriveOffers copied = DriveOffers.Find(fit, own, path => path == own ? original : null, own: [own], recent: []);
        (copied.Held?.File == Of("Disk 1")).Should().BeTrue("a copy has its original's title");
        copied.SameTitle.Select(offer => offer.File).Should().Equal(Of("Disk 2"));
        copied.Recent.Should().BeEmpty();

        // So has a copy that is in no drive now, which is not offered beside its original.
        DriveOffers ejected = DriveOffers.Find(fit, held: null, path => path == own ? original : null, own: [own], recent: []);
        ejected.Recent.Select(offer => offer.File).Should().Equal(Of("Disk 1"));

        DriveFit other = fit with { Formats = ["dsk"] };
        DriveOffers.Find(other, held: null, originalOf: _ => null, own: [own], recent: []).Suggested(words: null).Should().BeEmpty();
    }

    /// <summary>
    ///  The media library lists for a drive only the titles with an image that the drive takes and its machine runs.
    /// </summary>
    [TestMethod]
    public void TitlesAreListedForADrive()
    {
        Add("Games", "maze.d64", new ImageOf { Title = "Maze", Platform = "Commodore 64" });
        File.WriteAllBytes(Path.Join(_root, "Data", "Games", "loose.d64"), Disk("LOOSE"));
        DriveFit fit = new("machine", "drive8", "Drive 8", ["d64"], "c64");

        MediaListing listing = new TitlesLocation { Fit = fit }.List(CancellationToken.None);
        listing.Items.Select(row => row.Name).Should().Equal("Maze");
        (listing.Header?.InsertsIn == fit).Should().BeTrue("the list has the drive's button");
        fit.IsSame(fit with { Formats = ["d64"] }).Should().BeTrue();
        fit.IsSame(fit with { Owner = "another" }).Should().BeFalse();
        listing.Summary.Should().Be("1 title, and 1 image in no title");
        TitleEntry maze = listing.Items[0].Entry ?? throw new InvalidOperationException("No title.");
        fit.ImagesOf(maze).Should().ContainSingle();

        LibraryTitles.Releases(maze.Title).First()["machines"] = new JsonArray("apple2-iie");
        fit.ImagesOf(maze).Should().BeEmpty();
        (fit with { Machine = null }).ImagesOf(maze).Should().ContainSingle();
        DriveFit other = fit with { Formats = ["dsk"] };
        new TitlesLocation { Fit = other }.List(CancellationToken.None).Summary.Should().Be("0 titles");
    }

    private LibraryEditor Add(string library, string file, ImageOf to)
    {
        string root = Path.Join(_root, "Data", library);
        if (!LibraryFolders.IsLibrary(root))
        {
            Directory.CreateDirectory(root);
            LibraryFolders.Add(RetrocorePlaces.Current, root, archive: true);
        }

        string path = Path.Join(_root, file);
        File.WriteAllBytes(path, Disk(Path.GetFileNameWithoutExtension(file).ToUpperInvariant()));
        LibraryEditor editor = new(MediaLibrary.Read(root, library, readOnly: false, []));
        editor.Add([path], to with { NamesFiles = to.NamesFiles ?? false }, Path.Join(_root, "Local"));
        MediaLibraries.LookAgain();
        return editor;
    }

    private static byte[] Disk(string name)
    {
        CbmDosDisk disk = CbmDosDisk.Format(name, "RC");
        disk.AddProgram(name, [0x01, 0x08, 0x07, 0x08, 10, 0, 0x99, 0, 0, 0]);
        return disk.ToD64();
    }
}
