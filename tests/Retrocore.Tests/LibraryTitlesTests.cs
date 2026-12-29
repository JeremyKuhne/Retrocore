// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  A library's titles, and <c>retrocore library</c>, which builds, searches, checks and packs one.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class LibraryTitlesTests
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

    private string Library => Path.Join(_root, "OS Disks");

    private string FilePath => Path.Join(Library, MediaLibrary.FileName);

    /// <summary>
    ///  Cheat sheets, manuals and pictures are copied into the title's folder, listed with it and not as images, packed, and
    ///  moved with it.
    /// </summary>
    [TestMethod]
    public void FilesGoWithATitle()
    {
        Run("create", Library);
        Run("add", Library, Image("in/maze.dsk", 1), "--title", "Maze", "--release", "1.0");
        Run("add", Library, Image("in/other.dsk", 2), "--title", "Other");
        string sheet = Written("in/keys.md", "| N | North |"u8);
        string manual = Written("in/manual.pdf", "%PDF-1.4"u8);
        string screen = Written("in/screen.png", LibraryExtras.ToPng(new byte[4], 1, 1));

        Run("attach", Library, "Maze", sheet, manual).Should().Contain("Cheat sheet: Maze/keys.md").And.Contain("Manual: Maze/manual.pdf");
        Fail("attach", Library, "Maze", screen).Should().Contain("Say which kind");
        Run("attach", Library, "Maze", screen, "--kind", "screenshot", "--name", "Title screen", "--from", "a test").Should().Contain("Title screen: Maze/screen.png");
        // A path that goes through the library to a file outside it.
        Run("attach", Library, "Maze", Path.Join(Library, "..", "in", "keys.md"));

        // One that is listed stays the kind it was, unless it is said to be another.
        Run("attach", Library, "Maze", Path.Join(Library, "Maze", "screen.png"));
        Run("attach", Library, "Maze", manual, "--kind", "map");
        Run("attach", Library, "Maze", manual, "--name", "World").Should().Contain("World: Maze/manual.pdf");

        JsonObject title = Titles().Single(title => LibraryTitles.Text(title, "name") == "Maze");
        LibraryTitles.Extras(title).Select(extra => LibraryTitles.Text(extra, "kind")).Should().Equal("cheat-sheet", "map", "screenshot");
        MediaLibrary library = MediaLibrary.Read(Library, "OS Disks", readOnly: false, []);
        library.Entries().Select(entry => entry.Path).Should().BeEquivalentTo("Maze/maze.dsk", "Other/other.dsk");
        Run("check", Library).Should().Contain("0 problems, 1 detail to review, 0 images in no title.");
        Run("accept", Library, "Maze").Should().Contain("1 detail");

        foreach ((string zip, string[] files) in (ReadOnlySpan<(string, string[])>)
            [
                ("all.zip", ["Maze/keys.md", "Maze/manual.pdf", "Maze/maze.dsk", "Maze/screen.png", "Other/other.dsk", MediaLibrary.FileName]),
                ("details.zip", ["Maze/keys.md", MediaLibrary.FileName])
            ])
        {
            string path = Path.Join(_root, zip);
            Run(["pack", Library, path, .. zip == "details.zip" ? (string[])["--details-only"] : []]);
            using ZipArchive archive = ZipFile.OpenRead(path);
            archive.Entries.Select(entry => entry.FullName).Should().BeEquivalentTo(files);
        }

        string into = LibraryTitles.Text(Titles().Single(each => LibraryTitles.Text(each, "name") == "Other"), "id") ?? "";
        new LibraryArranger(library).MoveTitles([LibraryTitles.Text(title, "id") ?? ""], into);
        LibraryTitles.Extras(Titles().Should().ContainSingle().Subject).Should().HaveCount(3);
        Run("remove", Library, "Maze/keys.md").Should().Contain("Maze/keys.md out of");
        File.Exists(Path.Join(Library, "Maze", "keys.md")).Should().BeTrue();
    }

    /// <summary>
    ///  A file that is not what its name says does not go with a title, nor is one opened that the library says is.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <param name="kind">Its kind, or null.</param>
    /// <param name="text">What is in it.</param>
    [TestMethod]
    [DataRow("a.pdf", null, "MZ not a PDF")]
    [DataRow("a.png", "box", "<html>")]
    [DataRow("a.md", null, "zero \0 byte")]
    [DataRow("a.md", "box", "text")]
    [DataRow("a.exe", "manual", "MZ")]
    [DataRow("a.md", "novel", "text")]
    public void OnlyWhatItSaysGoesWithATitle(string name, string? kind, string text)
    {
        Run("create", Library);
        Run("add", Library, Image("in/maze.dsk", 1), "--title", "Maze");
        string file = Written($"in/{name}", Encoding.UTF8.GetBytes(text));

        Fail(["attach", Library, "Maze", file, .. kind is null ? (string[])[] : ["--kind", kind]]);

        LibraryTitles.Extras(Titles()[0]).Should().BeEmpty();
        File.Exists(Path.Join(Library, "Maze", name)).Should().BeFalse();

        File.Copy(file, Path.Join(Library, "Maze", name));
        JsonObject extra = new() { ["id"] = "e", ["kind"] = kind ?? "manual", ["path"] = $"Maze/{name}" };
        if (name == "a.md" && kind is null) { extra["kind"] = LibraryExtras.CheatSheet; }
        Action open = () => new LibraryExtras(MediaLibrary.Read(Library, "OS Disks", readOnly: false, [])).FileOf(extra);
        open.Should().Throw<IOException>();
    }

    /// <summary>
    ///  A small file that says it is a picture of more memory than there is does not open.
    /// </summary>
    [TestMethod]
    public void APictureThatIsTooLargeIsRefused()
    {
        Run("create", Library);
        Run("add", Library, Image("in/maze.dsk", 1), "--title", "Maze");
        byte[] png = LibraryExtras.ToPng(new byte[4], 1, 1);
        png[17] = png[21] = 1;
        Fail("attach", Library, "Maze", Written("in/box.png", png), "--kind", "box").Should().Contain("is too large a picture, 65,537 by 65,537.");
    }

    /// <summary>
    ///  Images are copied into the library under their title, and Insert's list then says what each is.
    /// </summary>
    [TestMethod]
    public void AddedImagesAreListedByTheirTitle()
    {
        string master = Image("in/master.dsk", 1);
        Run("create", Library);
        Run("add", Library, master, "--title", "Apple DOS", "--kind", "system", "--release", "3.3", "--platform", "Apple II", "--label", "Master", "--side", "A");
        Run("add", Library, Image("in/more.dsk", 2), "--title", "apple dos", "--label", "Utilities");
        Run("set", Library, "Apple DOS", "publisher=Apple Computer", "year=1980", "tags=dos, system");

        JsonObject images = MediaLibraries.Images([]);

        JsonObject first = (JsonObject)At(images, "images", 0);
        File.Exists(master).Should().BeTrue();
        first.String("path").Should().Be("Apple DOS/master.dsk");
        first.String("title").Should().Be("Apple DOS");
        first.String("subtitle").Should().Be("3.3");
        first.String("sideName").Should().Be("Master, side A");
        first.String("publisher").Should().Be("Apple Computer");
        At(first, "year").GetValue<int>().Should().Be(1980);
        LibraryTitles.Texts(first["tags"]).Should().Equal("dos", "system");
        LibraryFile file = Load();
        file.Format.Should().Be(2);
        file.Titles.Should().ContainSingle();
        LibraryTitles.Releases(file.Titles[0]).Should().ContainSingle();
    }

    /// <summary>
    ///  An image the library has already is not copied again, though another release can have it too, and is not added
    ///  twice to one release.
    /// </summary>
    [TestMethod]
    public void AnImageIsKeptOnce()
    {
        string master = Image("in/master.dsk", 1);
        string same = Image("in/same.dsk", 1);
        Run("create", Library);
        Run("add", Library, master, same, "--title", "Apple DOS", "--release", "3.3");
        Run("add", Library, same, "--title", "Apple DOS", "--release", "3.2");

        Directory.GetFiles(Library, "*.dsk", SearchOption.AllDirectories).Should().ContainSingle();
        List<JsonObject> titles = Load().Titles;
        LibraryTitles.All(titles).Select(each => LibraryTitles.Text(each.Image, "path")).Should().Equal("Apple DOS/master.dsk", "Apple DOS/master.dsk");
        LibraryTitles.Releases(titles[0]).Should().HaveCount(2);
    }

    /// <summary>
    ///  Two different images with one name both go in.
    /// </summary>
    [TestMethod]
    public void AnotherImageOfOneNameIsNumbered()
    {
        Run("create", Library);
        Run("add", Library, Image("a/disk.dsk", 1), Image("b/disk.dsk", 2), "--title", "Game");

        Paths().Should().Equal("Game/disk.dsk", "Game/disk 2.dsk");
    }

    /// <summary>
    ///  What an agent fills in waits to be reviewed until it is accepted, waits again once an agent changes it, and
    ///  does not wait when a person sets it.
    /// </summary>
    [TestMethod]
    public void AgentsDetailsAreReviewed()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "ProDOS", "--from", "https://example.com/a");
        ToReview().Should().Be(1);
        Run("set", Library, "ProDOS", "year=1983", "--from", "the manual, page 2");
        ToReview().Should().Be(2);
        Run("accept", Library, "ProDOS");
        ToReview().Should().Be(0);
        Run("set", Library, "ProDOS", "year=1984", "--from", "https://example.com/b");
        ToReview().Should().Be(1);
        Run("set", Library, "ProDOS", "year=1983");
        ToReview().Should().Be(0);

        JsonObject title = Load().Titles[0];
        At(title, "sources")["year"].Should().BeNull();
        At(title, "sources", "name", "from").GetValue<string>().Should().Be("https://example.com/a");
    }

    /// <summary>
    ///  Details to review are listed, and one is accepted, corrected or cleared and put back just as it was. One that
    ///  changed since it was seen is left as it is.
    /// </summary>
    [TestMethod]
    public void DetailsAreReplacedAndPutBack()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "ProDOS", "--release", "8");
        Run("set", Library, "ProDOS", "year=1983", "tags=dos, system", "--from", "the manual");
        LibraryEditor editor = new(MediaLibrary.Read(Library, "OS Disks", readOnly: false, []));
        string? id = LibraryTitles.Text(Load().Titles[0], "id");
        string before = Load().Titles[0].ToJsonString();
        LibraryDetail year = Detail("year");
        LibraryDetail tags = Detail("tags");
        (year.Text, year.From, tags.Text).Should().Be(("1983", "the manual", "dos, system"));
        ReviewLocation.Count([MediaLibrary.Read(Library, "OS Disks", readOnly: false, [])]).Should().Be(2);

        IReadOnlyList<(LibraryDetail Was, LibraryDetail Now)> done = editor.Replace(
        [
            (year, year.Accepted()),
            (tags, tags with { Value = JsonValue.Create("prodos, , system"), Source = null })
        ]);

        ToReview().Should().Be(0);
        Detail("year").From.Should().Be("the manual");
        Detail("tags").Text.Should().Be("prodos, system");
        Detail("tags").Source.Should().BeNull();
        editor.Replace([(year, year with { Value = null, Source = null })]).Should().BeEmpty();
        Detail("year").Text.Should().Be("1983");

        editor.Replace([.. done.Select(change => (change.Now, change.Was))], restore: true).Should().HaveCount(2);
        JsonNode.DeepEquals(JsonNode.Parse(before), Load().Titles[0]).Should().BeTrue();

        done = editor.Replace([(year, year with { Value = null, Source = null })]);
        Load().Titles[0].ContainsKey("year").Should().BeFalse();
        ToReview().Should().Be(1);
        editor.Replace([.. done.Select(change => (change.Now, change.Was))], restore: true);
        ToReview().Should().Be(2);

        LibraryDetail name = Detail("name");
        Action clear = () => editor.Replace([(tags, tags.Accepted()), (name, name with { Value = null })]);
        clear.Should().Throw<ArgumentException>().WithMessage("*name*");
        Action wrong = () => editor.Replace([(year, year with { Value = JsonValue.Create("soon"), Source = null })]);
        wrong.Should().Throw<ArgumentException>().WithMessage("*number*");
        ToReview().Should().Be(2);

        // What an editor of the file wrote goes back as it was, though it is no year.
        File.WriteAllText(FilePath, File.ReadAllText(FilePath).Replace(": 1983", ": \"c. 1983\"", StringComparison.Ordinal));
        year = Detail("year") with { Source = null };
        LibraryFile file = Load();
        file.Titles[0].Remove("sources");
        file.Save(FilePath);
        done = editor.Replace([(year, year with { Value = JsonValue.Create("1984") })]);
        Detail("year").Text.Should().Be("1984");
        editor.Replace([.. done.Select(change => (change.Now, change.Was))], restore: true).Should().ContainSingle();
        Detail("year").Text.Should().Be("c. 1983");
        editor.Replace([(year with { Entry = "gone" }, year with { Entry = "gone", Value = null })]).Should().BeEmpty();

        LibraryDetail Detail(string key) => LibraryEditor.DetailOf(Load().Titles[0], id, key);
    }

    /// <summary>
    ///  Two disks taken for two titles become one, a release keeps what it had of its title when it leaves it, images go
    ///  with their start, and each change is taken back whole.
    /// </summary>
    [TestMethod]
    public void TitlesAreMergedAndSplit()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "Castle", "--platform", "Apple II");
        Run("add", Library, Image("in/b.dsk", 2), "--title", "Castle B", "--platform", "Apple II");
        Run("add", Library, Image("in/c.dsk", 3), "--title", "Castle B", "--platform", "Commodore 64", "--release", "2.0");
        Run("set", Library, "Castle B", "publisher=Example", "--from", "the box");
        string other = LibraryTitles.Text(LibraryTitles.Releases(Load().Titles[1]).Last(), "id") ?? "";
        Run("start", Library, other, "--image", "c.dsk");
        LibraryArranger arranger = new(MediaLibrary.Read(Library, "OS Disks", readOnly: false, []));
        List<JsonObject> before = Load().Titles;

        TitlesChange merged = arranger.MoveTitles([Id("Castle B")], Id("Castle"));
        JsonObject castle = Load().Titles.Single();
        LibraryTitles.Text(castle, "publisher").Should().Be("Example");
        At(castle, "sources", "publisher", "from").GetValue<string>().Should().Be("the box");
        List<JsonObject> releases = [.. LibraryTitles.Releases(castle)];
        releases.Select(release => LibraryTitles.Images(release).Count()).Should().Equal(2, 1);

        string c64 = LibraryTitles.Text(releases[1], "id") ?? "";
        TitlesChange split = arranger.MoveReleases([c64], into: null, "Castle 64");
        JsonObject made = Load().Titles.Single(title => LibraryTitles.Text(title, "name") == "Castle 64");
        LibraryTitles.Text(made, "publisher").Should().Be("Example");
        LibraryTitles.Starts(LibraryTitles.Releases(made).Single()).Should().ContainSingle();

        string image = LibraryTitles.Text(LibraryTitles.Images(LibraryTitles.Releases(made).Single()).Single(), "id") ?? "";
        string apple = LibraryTitles.Text(LibraryTitles.Releases(Load().Titles.Single(title => LibraryTitles.Text(title, "name") == "Castle")).Single(), "id") ?? "";
        TitlesChange moved = arranger.MoveImages([image], apple, name: null);
        JsonObject release = LibraryTitles.Releases(Load().Titles.Single()).Single();
        LibraryTitles.Images(release).Should().HaveCount(3);
        LibraryTitles.Starts(release).Should().ContainSingle();
        arranger.Invoking(each => each.MoveImages([image], apple, name: null)).Should().Throw<ArgumentException>();

        arranger.Put(split.Back).Should().BeFalse();
        arranger.Put(moved.Back).Should().BeTrue();
        arranger.Put(split.Back).Should().BeTrue();
        arranger.Put(merged.Back).Should().BeTrue();
        List<JsonObject> after = Load().Titles;
        after.Should().HaveCount(2);
        before.All(title => after.Exists(each => JsonNode.DeepEquals(each, title))).Should().BeTrue();
        arranger.Put(merged).Should().BeTrue();
        Load().Titles.Should().ContainSingle();

        string Id(string name) => LibraryTitles.Text(Load().Titles.Single(title => LibraryTitles.Text(title, "name") == name), "id") ?? "";
    }

    /// <summary>
    ///  A start that names no image goes with the one it starts, and is told from another of its name. What an emptied
    ///  title said is kept, and undo puts the titles back in their order.
    /// </summary>
    [TestMethod]
    public void AStartGoesWithTheImageItStarts()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "One");
        Run("add", Library, Image("in/b.dsk", 2), "--title", "Two");
        Run("set", Library, "One", "developer=Example", "notes=From a box");
        Run("set", Library, LibraryTitles.Text(LibraryTitles.Releases(Load().Titles[0]).Single(), "id") ?? "", "machines=apple2-iie", "version=1.1");
        Run("start", Library, "One", "--type", "RUN ONE");
        Run("start", Library, "Two", "--machine", "apple2-iie", "--type", "RUN TWO");
        string before = new JsonArray([.. Load().Titles]).ToJsonString();
        JsonObject one = LibraryTitles.Releases(Load().Titles[0]).Single();
        JsonObject two = LibraryTitles.Releases(Load().Titles[1]).Single();
        string first = LibraryTitles.Text(LibraryTitles.Images(one).Single(), "id") ?? "";
        LibraryArranger arranger = new(MediaLibrary.Read(Library, "OS Disks", readOnly: false, []));

        TitlesChange moved = arranger.MoveImages([first], LibraryTitles.Text(two, "id"), name: null);

        JsonObject title = Load().Titles.Single();
        LibraryTitles.Text(title, "developer").Should().Be("Example");
        LibraryTitles.Text(title, "notes").Should().Be("From a box");
        List<JsonObject> starts = [.. LibraryTitles.Starts(LibraryTitles.Releases(title).Single())];
        starts.Select(start => LibraryTitles.Text(start, "name")).Should().Equal("Start", "Start 2");
        LibraryTitles.Texts(starts[1]["images"]).Should().Equal(first);
        LibraryTitles.Text(starts[1], "machine").Should().Be("apple2-iie");
        LibraryTitles.Releases(title).Single().ContainsKey("version").Should().BeFalse();
        arranger.Put(moved.Back).Should().BeTrue();
        new JsonArray([.. Load().Titles]).ToJsonString().Should().Be(before);
    }

    /// <summary>
    ///  To Review lists what waits in each library that can be changed, or in one title, and says what it is of.
    /// </summary>
    [TestMethod]
    public void ToReviewListsWhatWaits()
    {
        string library = Path.Join(_root, "Data", "Libraries", "Disks");
        Run("create", library);
        Run("add", library, Image("in/a.dsk", 1), "--title", "ProDOS", "--release", "8");
        Run("add", library, Image("in/b.dsk", 2), "--title", "Pascal", "--release", "1.1");
        Run("set", library, "ProDOS", "year=1983", "--from", "the manual");
        Run("set", library, "ProDOS/a.dsk", "label=Startup", "--from", "the disk");
        Run("set", library, "Pascal", "publisher=Apple", "--from", "the box");
        MediaLibraries.LookAgain();

        MediaListing all = new ReviewLocation().List(CancellationToken.None);
        all.Items.Select(item => (item.Name, item.Detail)).Should().BeEquivalentTo([("ProDOS 8", "2"), ("Pascal 1.1", "1")]);
        all.Items.SelectMany(item => item.Reviews).Select(item => (item.Part, item.Heading, item.Says, item.Detail.From)).Should().BeEquivalentTo(
        [
            (null, "Year", "1983", "the manual"),
            ("a.dsk", "Label", "Startup", "the disk"),
            (null, "Publisher", "Apple", "the box")
        ]);

        all.Summary.Should().Be("3 details of 2 titles");
        MediaLibrary read = MediaLibrary.Read(library, "Disks", readOnly: false, []);
        string? id = LibraryTitles.Text(new LibraryEditor(read).Read().Titles.Single(title => LibraryTitles.Text(title, "name") == "Pascal"), "id");
        new ReviewLocation(library, id, "Pascal").List(CancellationToken.None).Items.Select(item => item.Name).Should().Equal("Pascal 1.1");
    }

    /// <summary>
    ///  A title's releases that have details to review are a row each, and one that was begun says how many are left.
    /// </summary>
    [TestMethod]
    public void ToReviewHasARowForEachRelease()
    {
        string library = Path.Join(_root, "Data", "Libraries", "Disks");
        Run("create", library);
        Run("add", library, Image("in/a.dsk", 1), "--title", "ProDOS", "--release", "8");
        Run("add", library, Image("in/b.dsk", 2), "--title", "ProDOS", "--release", "16");
        Run("set", library, "ProDOS", "publisher=Apple", "--from", "the box");
        JsonObject title = new LibraryEditor(MediaLibrary.Read(library, "Disks", readOnly: false, [])).Read().Titles.Single();
        string id = LibraryTitles.Text(LibraryTitles.Releases(title).Last(), "id") ?? "";
        Run("set", library, id, "year=1986", "--from", "the manual");
        Run("set", library, "ProDOS/b.dsk", "label=Startup", "--from", "the disk");
        MediaLibraries.LookAgain();
        Rows().Should().BeEquivalentTo([("ProDOS", "The title itself", "1"), ("ProDOS 16", "", "2")]);

        Run("accept", library, "ProDOS/b.dsk");
        Rows().Should().BeEquivalentTo([("ProDOS", "The title itself", "1"), ("ProDOS 16", "", "1 left")]);

        // A title must keep its name, and a manual need not.
        Run("add", library, Image("in/c.dsk", 3), "--title", "SOS", "--from", "the label");
        File.WriteAllText(Path.Join(_root, "manual.md"), "Manual");
        Run("attach", library, "SOS", Path.Join(_root, "manual.md"), "--kind", "manual", "--name", "Guide", "--from", "the cover");
        MediaLibraries.LookAgain();
        new ReviewLocation().List(CancellationToken.None).Items.Single(item => item.Name == "SOS").Reviews
            .Where(item => item.Detail.Key == "name")
            .Select(item => (item.Detail.Text, item.MustStay))
            .Should().BeEquivalentTo([("SOS", true), ("Guide", false)]);

        Run("accept", library, "SOS");
        ReviewLocation.Count([MediaLibrary.Read(library, "Disks", readOnly: false, [])]).Should().Be(2);

        static IEnumerable<(string, string, string)> Rows() =>
            new ReviewLocation().List(CancellationToken.None).Items.Select(item => (item.Name, item.Type, item.Detail));
    }

    /// <summary>
    ///  An archive's files are named after their titles, releases and disks, and keep the names they had as a detail. A shared
    ///  library's keep their names, unless either is told otherwise.
    /// </summary>
    [TestMethod]
    public void AnArchivesFilesAreNamedAfterTheirTitles()
    {
        Run("create", Library);
        Add("Apple DOS", "3.3", Image("in/master.dsk", 1), "--names", "title");
        Files().Should().Equal("Apple DOS/Apple DOS 3.3.dsk");
        LibraryEditor editor = new(MediaLibrary.Read(Library, "OS Disks", readOnly: false, []));
        LibraryTitles.Text(LibraryTitles.All(editor.Read().Titles).Single().Image, "originalName").Should().Be("master.dsk");
        Add("Apple DOS", "3.3", Image("in/tools.dsk", 2), "--label", "Disk 2", "--side", "A", "--names", "title");
        Add("Apple DOS", "3.3", Image("in/more.dsk", 3), "--label", "Disk 2", "--side", "A", "--names", "title");
        Add("Apple DOS", "3.2", Image("in/kept.dsk", 4), "--names", "original");
        Files().Should().Equal(
            "Apple DOS/Apple DOS 3.3 (Disk 2, Side A) (2).dsk",
            "Apple DOS/Apple DOS 3.3 (Disk 2, Side A).dsk",
            "Apple DOS/Apple DOS 3.3.dsk",
            "Apple DOS/kept.dsk");

        // A KryoFlux capture's tracks are only told by their names.
        Run("add", Library, Image("in/track00.0.raw", 8), Image("in/track00.1.raw", 9), "--title", "Maze", "--names", "title");
        Directory.GetFiles(Path.Join(Library, "Maze")).Select(Path.GetFileName).Should().BeEquivalentTo("track00.0.raw", "track00.1.raw");
        Run("add", Library, Image("in/SPACE.PRG", 10), "--title", "Space Duel", "--names", "title");
        File.Exists(Path.Join(Library, "Space Duel", "SPACE.PRG")).Should().BeTrue("an Atari ST program finds files by its name");

        Run("find", "tools", "--json").Should().Contain("tools.dsk");
        editor.Add([Image("in/game.dsk", 5)], new ImageOf("Game"), Path.Join(_root, "Local"));
        Files().Should().Contain("Game/Game.dsk");

        string shared = Path.Join(_root, "Shared");
        Run("create", shared, "--shared");
        new LibraryEditor(MediaLibrary.Read(shared, "Shared", readOnly: false, [])).Add([Image("in/disk.dsk", 6)], new ImageOf("Game"), Path.Join(_root, "Local"));
        File.Exists(Path.Join(shared, "Game", "disk.dsk")).Should().BeTrue();
        Fail("add", Library, Image("in/x.dsk", 7), "--names", "some").Should().Contain("--names");

        void Add(string title, string release, string image, params string[] more) =>
            Run(["add", Library, image, "--title", title, "--release", release, .. more]);

        IEnumerable<string> Files() => Directory.GetFiles(Library, "*.dsk", SearchOption.AllDirectories)
            .Select(file => Path.GetRelativePath(Library, file).Replace('\\', '/'))
            .Order(StringComparer.Ordinal);
    }

    /// <summary>
    ///  A detail an entry cannot have, a year that is no number, and an entry that is not there change nothing.
    /// </summary>
    [TestMethod]
    public void WrongDetailsAreRefused()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "ProDOS");
        string before = File.ReadAllText(FilePath);

        Fail("set", Library, "ProDOS", "yaer=1983").Should().Contain("publisher");
        Fail("set", Library, "ProDOS", "year=soon").Should().Contain("number");
        Fail("set", Library, "ProDOS", "name=").Should().Contain("name");
        Fail("set", Library, "Nothing", "year=1983").Should().Contain("Nothing");
        Fail("remove", Library, "Nothing");
        Fail("add", Library, Path.Join(_root, "gone.dsk"));

        File.ReadAllText(FilePath).Should().Be(before);
    }

    /// <summary>
    ///  The check says what is missing, changed, moved and repeated.
    /// </summary>
    [TestMethod]
    public void CheckSaysWhatIsWrong()
    {
        Run("create", Library);
        foreach ((string name, byte seed) in ((string, byte)[])[("gone", 1), ("changed", 2), ("moved", 3), ("right", 4)])
        {
            Run("add", Library, Image($"in/{name}.dsk", seed), "--title", name);
        }

        Run("check", Library).Should().StartWith("0 problems");
        File.Delete(Path.Join(Library, "gone", "gone.dsk"));
        File.WriteAllBytes(Path.Join(Library, "changed", "changed.dsk"), new byte[1000]);
        File.Move(Path.Join(Library, "moved", "moved.dsk"), Path.Join(Library, "moved", "here.dsk"));
        File.Copy(Path.Join(Library, "right", "right.dsk"), Path.Join(Library, "right", "again.dsk"));

        LibraryCheck check = new LibraryEditor(Read()).Check(Path.Join(_root, "Local"));

        check.Problems.Should().HaveCount(4);
        check.Problems[0].Should().Contain("gone.dsk is missing");
        check.Problems[1].Should().Contain("changed.dsk is not the image it was");
        check.Problems[2].Should().Contain("moved.dsk is now at moved/here.dsk");
        check.Problems[3].Should().Contain("right/again.dsk, right/right.dsk");
        check.Untitled.Should().Be(1);
        Command("check", Library).Code.Should().Be(1);
    }

    /// <summary>
    ///  An image that moved within the library keeps its title, and one a machine saved in place keeps its new hash.
    /// </summary>
    [TestMethod]
    public void ATitleFollowsItsImage()
    {
        Run("create", Library, "--shared");
        Run("add", Library, Image("in/a.dsk", 1), "--title", "Work");
        string moved = Path.Join(Library, "b.dsk");
        File.Move(Path.Join(Library, "Work", "a.dsk"), moved);
        At(MediaLibraries.Images([]), "images", 0, "title").GetValue<string>().Should().Be("Work");

        string? was = ImageHashes.Of(moved);
        MediaLibraries.Saved(moved, was, new string('a', 64)).Should().BeNull();

        LibraryTitles.All(Load().Titles).Single().Image.String("sha256").Should().Be(new string('a', 64));
    }

    /// <summary>
    ///  Words, a platform and a kind find titles; words alone also find images in no title.
    /// </summary>
    [TestMethod]
    public void FindSearchesTitlesAndImages()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "ProDOS", "--kind", "system", "--platform", "Apple II", "--use", "startup");
        Run("add", Library, Image("in/b.dsk", 2), "--title", "Zork", "--kind", "game", "--platform", "Apple II");
        File.Copy(Image("in/c.dsk", 3), Path.Join(Library, "loose.dsk"));

        Run("find", "startup", "PRODOS").Should().Contain("ProDOS").And.NotContain("Zork");
        Run("find", "--kind", "game").Should().Contain("Zork").And.NotContain("loose");
        Run("find", "--platform", "apple ii").Should().Contain("Zork").And.Contain("ProDOS");
        Run("find", "loose").Should().Contain("in no title");
        Command("find", "Lisa").Code.Should().Be(1);
        JsonNode? found = JsonNode.Parse(Run("find", "prodos", "--json"));
        At(found, "titles", 0, "releases", 0, "images", 0, "file").GetValue<string>().Should().Be(Path.Join(Library, "ProDOS", "a.dsk"));
    }

    /// <summary>
    ///  A pack is a zip of the library, without another library inside it; one of only details has no images but knows
    ///  them all by their hashes. Neither changes the library.
    /// </summary>
    [TestMethod]
    public void APackIsAZipOfTheLibrary()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "ProDOS");
        File.Copy(Image("in/b.dsk", 2), Path.Join(Library, "loose.dsk"));
        Directory.CreateDirectory(Path.Join(Library, "Mine"));
        File.WriteAllText(Path.Join(Library, "Mine", MediaLibrary.FileName), """{ "format": 1, "name": "Mine" }""");
        File.Copy(Image("in/c.dsk", 3), Path.Join(Library, "Mine", "c.dsk"));
        string before = File.ReadAllText(FilePath);
        string whole = Path.Join(_root, "whole.zip");
        string details = Path.Join(_root, "details.zip");

        Run("pack", Library, whole);
        Run("pack", Library, details, "--details-only");

        Names(whole).Should().Equal(MediaLibrary.FileName, "ProDOS/a.dsk", "loose.dsk");
        Names(details).Should().Equal(MediaLibrary.FileName);
        File.ReadAllText(FilePath).Should().Be(before);
        string there = Path.Join(_root, "There");
        ZipFile.ExtractToDirectory(details, there);
        LibraryFile file = Load(there);
        file.Titles.Should().ContainSingle();
        file.Archive.Should().BeTrue();
        file.Items["loose.dsk"].String("sha256").Should().Be(ImageHashes.Of(Path.Join(Library, "loose.dsk")));
        file.Items.Should().ContainSingle();

        PackContents contents = new LibraryEditor(MediaLibrary.Read(Library, "Games", readOnly: false, [])).Contents(RetrocorePlaces.Current.LocalData);
        contents.Should().Be(new PackContents(1, 2, Missing: 0, contents.Length, ToReview: 0, Version: null));
        File.Delete(Path.Join(Library, "ProDOS", "a.dsk"));
        new LibraryEditor(MediaLibrary.Read(Library, "Games", readOnly: false, [])).Contents(RetrocorePlaces.Current.LocalData).Missing.Should().Be(1);

        Fail("pack", Library, whole).Should().Contain("already");
        Fail("pack", Library, Path.Join(Library, "in.zip"));
        Run("pack", Library, whole, "--overwrite", "--name", "Other Name", "--version", "1.2");
        string named = Path.Join(_root, "Named");
        ZipFile.ExtractToDirectory(whole, named);
        LibraryFile renamed = Load(named);
        renamed.Name.Should().Be("Other Name");
        renamed.Id.Should().Be(file.Id);
        renamed.Details.String("version").Should().Be("1.2");
        File.ReadAllText(FilePath).Should().Be(before);
    }

    /// <summary>
    ///  Making a pack that is stopped leaves the one that was there, and nothing else.
    /// </summary>
    [TestMethod]
    public void AStoppedPackChangesNothing()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), Image("in/b.dsk", 2), "--title", "ProDOS");
        string zip = Path.Join(_root, "one", "whole.zip");
        Directory.CreateDirectory(Path.Join(_root, "one"));
        File.WriteAllText(zip, "before");
        using CancellationTokenSource stop = new();

        Action pack = () => new LibraryEditor(MediaLibrary.Read(Library, "Games", readOnly: false, [])).Pack(
            zip,
            detailsOnly: false,
            overwrite: true,
            RetrocorePlaces.Current.LocalData,
            cancellation: stop.Token,
            progress: (done, _) => { if (done == 1) { stop.Cancel(); } });

        pack.Should().Throw<OperationCanceledException>();
        File.ReadAllText(zip).Should().Be("before");
        Directory.GetFiles(Path.Join(_root, "one")).Should().Equal(zip);
    }

    /// <summary>
    ///  What would leave a library that cannot be read, or images it does not list, is refused, with nothing left behind.
    /// </summary>
    [TestMethod]
    public void WhatALibraryCannotSayIsRefused()
    {
        string image = Image("in/a.dsk", 1);
        Run("create", Library);
        string inner = Path.Join(Library, "Inner");
        Directory.CreateDirectory(inner);
        File.WriteAllText(Path.Join(inner, MediaLibrary.FileName), """{ "format": 1, "name": "Inner" }""");
        string theirs = Path.Join(inner, "theirs.dsk");
        File.Copy(image, theirs);
        string before = File.ReadAllText(FilePath);

        Fail("add", Library, image, "--title", " ").Should().Contain("name");
        Fail("add", Library, image, "--title", "A", "--folder", "Inner");
        Fail("add", Library, image, "--title", "A", "--folder", ".hidden");
        Fail("add", Library, image, "--title", "A", "--folder", "../out");
        Fail("add", Library, theirs, "--title", "A");
        Fail("add", Library, FilePath, "--title", "A");
        if (!OperatingSystem.IsWindows())
        {
            string odd = Path.Join(Library, "a\\b.dsk");
            File.Copy(image, odd);
            Fail("add", Library, odd, "--title", "A");
        }

        File.ReadAllText(FilePath).Should().Be(before);
        Directory.GetFiles(inner).Should().HaveCount(2);
        Run("add", Library, image, "--title", "..con");
        Paths().Should().Equal("con-/a.dsk");
    }

    /// <summary>
    ///  The start of an id names a title to add to, and a name with an equals sign is not taken for a detail.
    /// </summary>
    [TestMethod]
    public void EntriesAreNamedByIdOrName()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "E=mc2");
        string id = LibraryTitles.Text(Load().Titles[0], "id") ?? "";
        Run("add", Library, Image("in/b.dsk", 2), "--title", id[..8]);

        Run("set", Library, "E=mc2", "year=1905");

        JsonObject title = Load().Titles.Should().ContainSingle().Subject;
        At(title, "year").GetValue<int>().Should().Be(1905);
        Paths().Should().HaveCount(2);
    }

    /// <summary>
    ///  A disk that two releases share is listed for the machines of both, and found in both once it moves.
    /// </summary>
    [TestMethod]
    public void ASharedDiskIsBothReleases()
    {
        string image = Image("in/a.dsk", 1);
        Run("create", Library);
        Run("add", Library, image, "--title", "Game", "--platform", "Apple II");
        Run("add", Library, image, "--title", "Game", "--platform", "Apple III");
        List<string?> releases = [.. LibraryTitles.Releases(Load().Titles[0]).Select(release => LibraryTitles.Text(release, "id"))];
        Run("set", Library, releases[0] ?? "", "machines=apple2-iie");
        Run("set", Library, releases[1] ?? "", "machines=apple3");
        File.Move(Path.Join(Library, "Game", "a.dsk"), Path.Join(Library, "moved.dsk"));

        foreach (string machine in (string[])["apple2-iie", "apple3"])
        {
            MediaLibraries.Images(new JsonObject
            {
                ["machine"] = machine
            })["images"]?.AsArray().Count.Should().Be(1, machine);
        }

        MediaLibraries.Images(new JsonObject { ["machine"] = "apple2-ii" })["images"]?.AsArray().Count.Should().Be(0);
        Run("find", "game").Should().NotContain("missing");
    }

    /// <summary>
    ///  The library's own details can be an agent's too; and the pack of a library's details keeps what was said of an
    ///  image that moved since.
    /// </summary>
    [TestMethod]
    public void ThePackKeepsWhatWasSaid()
    {
        Directory.CreateDirectory(Library);
        File.Copy(Image("in/a.dsk", 1), Path.Join(Library, "new.dsk"));
        string? sha256 = ImageHashes.Of(Path.Join(Library, "new.dsk"));
        File.WriteAllText(FilePath, $$"""{ "format": 1, "name": "OS Disks", "items": { "old.dsk": { "title": "Mine", "sha256": "{{sha256}}" } } }""");
        Run("set", Library, "origin=https://example.com", "--from", "https://example.com");
        ToReview().Should().Be(1);
        Run("accept", Library);
        ToReview().Should().Be(0);
        string zip = Path.Join(_root, "details.zip");

        Run("pack", Library, zip, "--details-only");

        string there = Path.Join(_root, "There");
        ZipFile.ExtractToDirectory(zip, there);
        LibraryFile file = Load(there);
        file.Items.Should().ContainSingle();
        file.Items["new.dsk"].String("title").Should().Be("Mine");
        LibraryTitles.Text(file.Details, "origin").Should().Be("https://example.com");
    }

    /// <summary>
    ///  An image that was moved is not added to its release again, and another image does not take its old place.
    /// </summary>
    [TestMethod]
    public void AMovedImageIsNotAddedAgain()
    {
        string image = Image("in/disk.dsk", 1);
        Run("create", Library);
        Run("add", Library, image, "--title", "Game", "--label", "First");
        File.Move(Path.Join(Library, "Game", "disk.dsk"), Path.Join(Library, "moved.dsk"));

        Run("add", Library, Image("other/disk.dsk", 2), "--title", "Game");
        LibraryTitles.All(Load().Titles).Select(each => LibraryTitles.Text(each.Image, "path")).Should().Equal("Game/disk.dsk", "Game/disk 2.dsk");
        Run("add", Library, image, "--title", "Game").Should().Contain("moved.dsk was there already");

        Paths().Should().Equal("moved.dsk", "Game/disk 2.dsk");
        Run("check", Library).Should().StartWith("0 problems");
    }

    /// <summary>
    ///  Of two copies in the library the one a release has stays its image, and a missing image comes back where it was.
    /// </summary>
    [TestMethod]
    public void ACopyIsNotTakenForAnother()
    {
        string image = Image("in/b.dsk", 1);
        Run("create", Library);
        Run("add", Library, image, "--title", "Game");
        string first = Path.Join(Library, "Game", "b.dsk");
        string copy = Path.Join(Library, "a.dsk");
        File.Copy(first, copy);

        Run("add", Library, image, "--title", "Game");
        Paths().Should().Equal("Game/b.dsk");

        Run("add", Library, copy, "--title", "Game");
        File.Delete(first);
        Run("add", Library, copy, "--title", "Game");
        LibraryTitles.All(Load().Titles).Select(each => LibraryTitles.Text(each.Image, "path")).Should().Equal("Game/b.dsk", "a.dsk");

        File.Delete(copy);
        Run("add", Library, image, "--title", "Game");
        Paths().Should().Contain("Game/b.dsk");
    }

    /// <summary>
    ///  An image of a library inside this one does not stand for one that is missing.
    /// </summary>
    [TestMethod]
    public void AnInnerLibrarysImageDoesNotStandForAMissingOne()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "Game");
        string inner = Path.Join(Library, "Inner");
        Directory.CreateDirectory(inner);
        File.WriteAllText(Path.Join(inner, MediaLibrary.FileName), """{ "format": 1, "name": "Inner" }""");
        File.Move(Path.Join(Library, "Game", "a.dsk"), Path.Join(inner, "a.dsk"));

        Run("find", "game").Should().Contain("missing");
        Command("check", Library).Output.Should().Contain("is missing");
    }

    /// <summary>
    ///  Taking a title out leaves its images in the library.
    /// </summary>
    [TestMethod]
    public void RemoveKeepsTheImages()
    {
        Run("create", Library);
        Run("add", Library, Image("in/a.dsk", 1), "--title", "ProDOS");

        Run("remove", Library, "ProDOS");

        Load().Titles.Should().BeEmpty();
        Load().Format.Should().Be(1);
        File.Exists(Path.Join(Library, "ProDOS", "a.dsk")).Should().BeTrue();
    }

    /// <summary>
    ///  Keys a later version writes in a title stay as they are, and a file with no titles stays format 1.
    /// </summary>
    [TestMethod]
    public void WhatIsNotKnownIsKept()
    {
        Directory.CreateDirectory(Library);
        File.WriteAllText(FilePath, """{ "format": 1, "name": "OS Disks", "items": { "x.dsk": { "title": "X" } } }""");
        LibraryFile old = Load();
        old.Save(FilePath);
        Load().Format.Should().Be(1);

        File.WriteAllText(FilePath, """
            { "format": 2, "name": "OS Disks", "titles": [ { "id": "t1", "name": "ProDOS", "starts": [ 1 ],
              "releases": [ { "id": "r1", "later": true, "images": [ { "id": "i1", "path": "a/b.dsk", "newer": {} } ] } ] } ] }
            """);

        Run("set", Library, "t1", "year=1983");

        JsonObject title = Load().Titles[0];
        At(title, "starts", 0).GetValue<int>().Should().Be(1);
        At(title, "releases", 0, "later").GetValue<bool>().Should().BeTrue();
        At(title, "releases", 0, "images", 0, "newer").Should().NotBeNull();
    }

    /// <summary>
    ///  A file whose titles are not of the shape they must be is refused, and stays as it is.
    /// </summary>
    /// <param name="titles">The titles.</param>
    [TestMethod]
    [DataRow("""{}""")]
    [DataRow("""[1]""")]
    [DataRow("""[{ "name": "No id" }]""")]
    [DataRow("""[{ "id": "a" }]""")]
    [DataRow("""[{ "id": "a", "name": "A" }, { "id": "a", "name": "B" }]""")]
    [DataRow("""[{ "id": "a", "name": "A", "releases": [{ "id": "b", "images": [{ "id": "c", "path": "../x.dsk" }] }] }]""")]
    [DataRow("""[{ "id": "a", "name": "A", "releases": [{ "id": "b", "images": [{ "id": "c", "path": "/x.dsk" }] }] }]""")]
    public void TitlesOfAnotherShapeAreRefused(string titles)
    {
        Directory.CreateDirectory(Library);
        File.WriteAllText(FilePath, $$"""{ "format": 2, "titles": {{titles}} }""");

        Action load = () => LibraryFile.Load(FilePath);

        load.Should().Throw<InvalidDataException>();
    }

    private LibraryFile Load(string? folder = null) =>
        LibraryFile.Load(Path.Join(folder ?? Library, MediaLibrary.FileName)) ?? throw new FileNotFoundException("There is no library.retrocore.");

    /// <summary>
    ///  A title's disk starts without a window on the machine it is for, and the library's own image is not touched.
    /// </summary>
    [TestMethod]
    public void ATitleIsTested()
    {
        AddGame();
        byte[] before = File.ReadAllBytes(Path.Join(Library, "Hello", "hello.d64"));
        string picture = Path.Join(_root, "hello.png");

        JsonNode result = JsonNode.Parse(Run("test", Library, "Hello", "--seconds", "2", "--picture", picture, "--json")) ?? new JsonObject();

        At(result, "machine").ToString().Should().Be("c64");
        LibraryTitles.Texts(result["screen"]).Should().Contain("HELLO FROM DISK");
        result["problem"].Should().BeNull();
        File.ReadAllBytes(picture)[..4].Should().Equal(0x89, (byte)'P', (byte)'N', (byte)'G');
        File.ReadAllBytes(Path.Join(Library, "Hello", "hello.d64")).Should().Equal(before);
    }

    /// <summary>
    ///  A release's own start gives the machine, its settings and what to type.
    /// </summary>
    [TestMethod]
    public void AStartSaysWhatToType()
    {
        AddGame();
        Run("start", Library, "Hello", "--name", "List", "--machine", "c64", "--setting", "video=pal", "--setting", "diskSpeed=normal",
            "--type", "LOAD\"GAME\",8", "--type", "LIST");

        string screen = Run("test", Library, "Hello", "--name", "list", "--seconds", "1");

        screen.Should().Contain("10 PRINT\"HELLO FROM DISK\"").And.NotContain("RUN");
        LibraryStart start = new LibraryEditor(Read()).Starting("Hello", name: null, Path.Join(_root, "Local"), file => file);
        start.Configuration.String("video").Should().Be("pal");
        start.Configuration.String("diskSpeed").Should().Be("normal");
        Run("show", Library).Should().Contain("starts: List on Commodore 64");
        Run("check", Library).Should().NotContain("cannot start");
    }

    /// <summary>
    ///  A start is tried before the library has it, with the picture's own dots, and can be stopped.
    /// </summary>
    [TestMethod]
    public void AStartIsTriedBeforeItIsKept()
    {
        AddGame();
        string release = LibraryTitles.Text(LibraryTitles.Releases(Titles().Single()).Single(), "id") ?? "";
        JsonObject start = new()
        {
            ["id"] = "s1",
            ["name"] = "List",
            ["machine"] = "c64",
            ["settings"] = new JsonObject { ["video"] = "pal" },
            ["startup"] = new JsonObject { ["type"] = new JsonArray("LOAD\"GAME\",8", "LIST") },
        };

        LibraryStart Starting(Func<string, string> use) => new LibraryEditor(Read()).Starting(release, start, Path.Join(_root, "Local"), use);
        (LibraryStart started, HeadlessRun run) = LibraryTest.Run(Starting, romFolders: null, after: 1);

        started.Configuration.String("video").Should().Be("pal");
        run.Problem.Should().BeNull();
        run.Screen.Should().Contain("10 PRINT\"HELLO FROM DISK\"");
        HeadlessFrame frame = run.Frame ?? throw new InvalidOperationException("There is no picture.");
        frame.Pixels.Should().HaveCount(frame.Width * frame.Height * 4);
        frame.IsFiftyHertz.Should().BeTrue();
        frame.IsOther.Should().BeFalse();
        LibraryTitles.Starts(LibraryTitles.Releases(Titles().Single()).Single()).Should().BeEmpty();

        // One that the library stores compressed is tried from an unpacked copy.
        new LibraryCompression(Read(), Path.Join(_root, "Local")).Store(compress: true, CancellationToken.None).Images.Should().Be(1);
        LibraryTest.Run(Starting, romFolders: null, after: 1).Run.Screen.Should().Contain("10 PRINT\"HELLO FROM DISK\"");

        using CancellationTokenSource stopped = new();
        stopped.Cancel();
        FluentActions.Invoking(() => LibraryTest.Run(Starting, romFolders: null, cancellation: stopped.Token))
            .Should().Throw<OperationCanceledException>();
    }

    /// <summary>
    ///  A release's starts are replaced all at once, by none too, and stay as they were when one cannot be.
    /// </summary>
    [TestMethod]
    public void AReleasesStartsAreReplaced()
    {
        AddGame();
        Run("start", Library, "Hello", "--name", "Old", "--machine", "c64", "--type", "RUN");
        string release = LibraryTitles.Text(LibraryTitles.Releases(Titles().Single()).Single(), "id") ?? "";

        Put("""[{ "id": "p1", "name": "First", "machine": "c64" }, { "id": "p2", "name": "Second", "machine": "c64", "settings": { "video": "pal" } }]""");
        Names().Should().Equal("First", "Second");

        foreach (string bad in (string[])
        [
            """[{ "id": "p3", "name": "Same" }, { "id": "p4", "name": "same" }]""",
            """[{ "id": "p5", "machine": "c64" }]""",
            """[{ "id": "p6", "name": "Bad", "machine": "c65" }]""",
            """[{ "id": "p7", "name": "Bad", "machine": "c64", "settings": { "hardDisk": "a" } }]""",
            """[{ "id": "p8", "name": "Bad", "machine": "c64", "images": ["gone"] }]"""
        ])
        {
            FluentActions.Invoking(() => Put(bad)).Should().Throw<ArgumentException>(bad);
            Names().Should().Equal("First", "Second");
        }

        Put("[]");
        Names().Should().BeEmpty();
        LibraryTitles.Releases(Titles().Single()).Single().ContainsKey("starts").Should().BeFalse();

        // One added elsewhere since the starts were read is not lost.
        JsonObject was = LibraryTitles.Releases(Titles().Single()).Single();
        Put("""[{ "id": "p9", "name": "Mine", "machine": "c64" }]""", was);
        FluentActions.Invoking(() => Put("[]", was)).Should().Throw<ArgumentException>().WithMessage("*changed elsewhere*");
        Names().Should().Equal("Mine");

        IEnumerable<string?> Names() =>
            LibraryTitles.Starts(LibraryTitles.Releases(Titles().Single()).Single()).Select(start => LibraryTitles.Text(start, "name"));

        void Put(string starts, JsonObject? read = null)
        {
            LibraryIndex index = LibraryIndex.Refresh(Read(), Path.Join(_root, "Local"));
            JsonObject[] given = [.. (JsonNode.Parse(starts) as JsonArray ?? []).OfType<JsonObject>()];
            new LibraryArranger(Read()).Change(file => new LibraryEditor(Read()).PutStarts(file, release, given, index, read));
        }
    }

    /// <summary>
    ///  A script that waits for what never comes fails the test, and says what it waits for.
    /// </summary>
    [TestMethod]
    public void AScriptThatWaitsInVainFails()
    {
        AddGame();
        string steps = Path.Join(_root, "steps.json");
        File.WriteAllText(steps, """[{ "screen": "NEVER", "limit": 5 }, { "type": "RUN" }]""");
        Run("start", Library, "Hello", "--machine", "c64", "--steps", steps);

        (int code, string output, string error) = Command("test", Library, "Hello");

        code.Should().Be(1);
        output.Should().Contain("READY.");
        error.Should().Contain("NEVER");
    }

    /// <summary>
    ///  Naming a start again changes it, an empty value takes a setting back, and a start can be reviewed and removed.
    /// </summary>
    [TestMethod]
    public void AStartIsChangedByItsName()
    {
        AddGame();
        Run("start", Library, "Hello", "--name", "Two", "--machine", "c64", "--setting", "video=pal", "--from", "https://example.com/manual");
        Run("start", Library, "Hello", "--name", "two", "--setting", "video=", "--setting", "speed=max", "--type", "RUN");

        JsonObject start = LibraryTitles.Starts(LibraryTitles.Releases(Load().Titles[0]).First()).Should().ContainSingle().Subject;
        At(start, "settings").ToJsonString().Should().Be("""{"speed":"max"}""");
        LibraryTitles.Texts(At(start, "startup", "type")).Should().Equal("RUN");
        ToReview().Should().Be(1);
        Run("start", Library, "Hello", "--name", "Three", "--from", "the manual");
        ToReview().Should().Be(2);
        Run("accept", Library);
        ToReview().Should().Be(0);
        Run("remove", Library, start.String("id") ?? "");
        LibraryTitles.Starts(LibraryTitles.Releases(Load().Titles[0]).First()).Should().ContainSingle().Which.String("name").Should().Be("Three");
    }

    /// <summary>
    ///  A start that no machine could follow is refused with what is wrong, and changes nothing.
    /// </summary>
    /// <param name="why">What the refusal says.</param>
    /// <param name="args">What the start is given.</param>
    [TestMethod]
    [DataRow("no machine c65", "--machine", "c65")]
    [DataRow("no setting romDirectory", "--machine", "c64", "--setting", "romDirectory=/etc")]
    [DataRow("one of", "--machine", "c64", "--setting", "video=secam")]
    [DataRow("does not start with hello.d64", "--machine", "apple2-iie")]
    [DataRow("not an image of the release", "--image", "other.d64")]
    [DataRow("nothing to wait for", "--steps", "bad.json")]
    [DataRow("either --type or --steps", "--machine", "c64", "--type", "RUN", "--steps", "x.json")]
    public void ABadStartIsRefused(string why, params string[] args)
    {
        AddGame();
        byte[] before = File.ReadAllBytes(FilePath);
        args = [.. args.Select(arg => arg == "bad.json" ? Path.Join(_root, arg) : arg)];
        File.WriteAllText(Path.Join(_root, "bad.json"), "[{}]");

        Fail(["start", Library, "Hello", .. args]).Should().Contain(why);

        File.ReadAllBytes(FilePath).Should().Equal(before);
    }

    /// <summary>
    ///  An image that is named is the one that starts, not the image of the release's first start.
    /// </summary>
    [TestMethod]
    public void ANamedImageIsTheOneThatStarts()
    {
        AddGame();
        File.WriteAllBytes(Path.Join(_root, "second.d64"), CbmDosDisk.Format("SECOND", "SE").ToD64());
        Run("add", Library, Path.Join(_root, "second.d64"), "--title", "Hello", "--label", "Side 2");
        Run("start", Library, "Hello", "--name", "Both", "--image", "hello.d64", "--image", "side 2", "--type", "RUN");
        LibraryEditor editor = new(Read());

        Disks("Hello").Should().Equal("hello.d64", "second.d64");
        Disks("Hello/hello.d64").Should().Equal("hello.d64", "second.d64");
        Disks("Hello/second.d64").Should().Equal("second.d64");
        File.WriteAllBytes(Path.Join(_root, "tape.tap"), new byte[100]);
        Run("add", Library, Path.Join(_root, "tape.tap"), "--title", "Hello");
        Fail("start", Library, "Hello", "--image", "hello.d64", "--image", "tape.tap").Should().Contain("tape.tap is not a disk for");
        Fail("start", Library, "Hello/second.d64", "--type", "RUN").Should().Contain("Name its release");

        IEnumerable<string> Disks(string what) => LibraryTitles
            .Texts(editor.Starting(what, name: null, Path.Join(_root, "Local"), file => file).Configuration["disks"])
            .Select(path => Path.GetFileName(path));
    }

    /// <summary>
    ///  What a start had for one machine must suit the machine it is changed to.
    /// </summary>
    [TestMethod]
    public void AnotherMachineTakesTheSettings()
    {
        AddGame();
        Run("start", Library, "Hello", "--machine", "c64", "--setting", "sid=8580");

        Fail("start", Library, "Hello", "--machine", "vic20").Should().Contain("no setting sid");
        Run("start", Library, "Hello", "--machine", "vic20", "--setting", "sid=");

        Run("show", Library).Should().Contain("Start on Commodore VIC-20");
    }

    /// <summary>
    ///  An image that is a link could be any file of the user's, so it does not start.
    /// </summary>
    [TestMethod]
    [OSCondition(ConditionMode.Exclude, OperatingSystems.Windows)]
    public void ALinkedImageDoesNotStart()
    {
        AddGame();
        string image = Path.Join(Library, "Hello", "hello.d64");
        File.Delete(image);
        File.CreateSymbolicLink(image, Path.Join(_root, "hello.d64"));
        MediaLibraries.LookAgain();

        Fail("test", Library, "Hello").Should().Contain("is a link");
    }

    /// <summary>
    ///  A start written into the file by hand reaches no file through its settings, and the library's check says so.
    /// </summary>
    [TestMethod]
    public void AStartCannotNameAFile()
    {
        AddGame();
        JsonObject file = JsonNode.Parse(File.ReadAllText(FilePath)) as JsonObject ?? [];
        JsonObject release = (JsonObject)At(file, "titles", 0, "releases", 0);
        release["starts"] = JsonNode.Parse("""[{ "id": "s1", "name": "Bad", "settings": { "hardDisk": "/etc/passwd" } }]""");
        File.WriteAllText(FilePath, file.ToJsonString());
        MediaLibraries.LookAgain();

        Fail("test", Library, "Hello").Should().Contain("no setting hardDisk");
        Command("check", Library).Output.Should().Contain("Bad cannot start");
    }

    /// <summary>
    ///  The machines and what each can be set to are listed, for an agent to choose from.
    /// </summary>
    [TestMethod]
    public void MachinesAreListed()
    {
        Run("machines").Should().Contain("c64  Commodore 64");
        Run("machines", "c64").Should().Contain("video:").And.Contain("diskSpeed: normal, fast, skip");
        At(JsonNode.Parse(Run("machines", "c64", "--json")), "settings").AsArray().Should().NotBeEmpty();
        Run("machines", "macplus").Should().NotContain("network");
        Fail("machines", "c65").Should().Contain("no machine c65");
    }

    // A library with a Commodore 64 disk that has 10 PRINT "HELLO FROM DISK".
    private void AddGame()
    {
        byte[] text = Encoding.ASCII.GetBytes("\"HELLO FROM DISK\"");
        int next = 0x0801 + 5 + text.Length + 1;
        CbmDosDisk disk = CbmDosDisk.Format("GAME", "GA");
        disk.AddProgram("GAME", [0x01, 0x08, (byte)next, (byte)(next >> 8), 10, 0, 0x99, .. text, 0, 0, 0]);
        string path = Path.Join(_root, "hello.d64");
        File.WriteAllBytes(path, disk.ToD64());
        Run("create", Library);
        Run("add", Library, path, "--title", "Hello");
    }

    // What is at a path of keys and numbers, which must be there.
    private static JsonNode At(JsonNode? node, params object[] path)
    {
        foreach (object step in path) { node = step is int index ? node?[index] : node?[(string)step]; }
        return node ?? throw new InvalidDataException($"Nothing is at {string.Join('/', path)}.");
    }

    private MediaLibrary Read() => MediaLibrary.Read(Library, "OS Disks", readOnly: false, []);

    private int ToReview() => new LibraryEditor(Read()).Check(Path.Join(_root, "Local")).ToReview;

    private IEnumerable<string?> Paths() =>
        LibraryTitles.All(Load().Titles).Select(each => LibraryTitles.Text(each.Image, "path"));

    private static List<string> Names(string zip)
    {
        using ZipArchive archive = ZipFile.OpenRead(zip);
        return [.. archive.Entries.Select(entry => entry.FullName)];
    }

    private string Written(string name, ReadOnlySpan<byte> bytes)
    {
        string path = Path.Join(_root, name);
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? _root);
        File.WriteAllBytes(path, bytes);
        return path;
    }

    private List<JsonObject> Titles() => LibraryFile.Load(FilePath)?.Titles ?? [];

    private LibraryCompressible Counted(bool compress) =>
        new LibraryCompression(MediaLibrary.Read(Library, "OS Disks", readOnly: false, []), RetrocorePlaces.Current.LocalData)
            .Count(compress, path => Path.GetFileName(path) == "used.dsk", CancellationToken.None);

    /// <summary>
    ///  An archive stores its images compressed when it is told to, with the hashes that they had, and as they were again;
    ///  a machine's reference still finds one.
    /// </summary>
    [TestMethod]
    public void AnArchivesImagesAreCompressed()
    {
        Run("create", Library);
        string disk = Image("in/maze.dsk", 1);
        byte[] bytes = File.ReadAllBytes(disk);
        Run("add", Library, disk, "--title", "Maze");
        File.WriteAllBytes(Path.Join(Library, "noise.dsk"), RandomBytes(143360));
        using (FileStream large = File.Create(Path.Join(Library, "large.hdv")))
        {
            large.SetLength(LibraryIndex.MostRead + 512);
        }

        File.WriteAllBytes(Path.Join(Library, "hard.chd"), RandomBytes(100));
        string used = Image("in/used.dsk", 4);
        File.Move(used, Path.Join(Library, "used.dsk"));
        LibraryCompressible found = Counted(compress: true);
        (found.Images, found.Kept, found.Large, found.InCloud).Should().Be((2, 1, 1, 0));
        found.Formats.Should().Equal(new Dictionary<string, int> { ["CHD"] = 1 });
        File.Delete(Path.Join(Library, "used.dsk"));
        JsonObject image = Only();
        string? sha256 = LibraryTitles.Text(image, "sha256");
        JsonObject reference = new() { ["library"] = "OS Disks", ["path"] = "Maze/maze.dsk", ["sha256"] = sha256 };

        Run("compress", Library).Should().Contain("1 image is compressed, from 143,360 bytes to ");
        string stored = Path.Join(Library, "Maze", "maze.dsk.gz");
        File.Exists(stored).Should().BeTrue();
        Counted(compress: true).Formats.Should().Equal(new Dictionary<string, int> { ["CHD"] = 1, ["GZ"] = 1 });
        (Counted(compress: false).Images, Counted(compress: false).Formats.Count).Should().Be((1, 0));
        File.Delete(Path.Join(Library, "large.hdv"));
        File.Delete(Path.Join(Library, "hard.chd"));
        new FileInfo(stored).Length.Should().BeLessThan(2000);
        File.Exists(Path.Join(Library, "Maze", "maze.dsk")).Should().BeFalse();
        File.Exists(Path.Join(Library, "noise.dsk")).Should().BeTrue("it would be no smaller");
        (LibraryTitles.Text(Only(), "path"), LibraryTitles.Text(Only(), "sha256")).Should().Be(("Maze/maze.dsk.gz", sha256));
        LibraryTitles.Text(Only(), "id").Should().Be(LibraryTitles.Text(image, "id"));
        Run("list").Should().Contain("(archive, compressed)");

        // How a title starts is worked out without a copy of its image on this PC.
        string local = RetrocorePlaces.Current.LocalData;
        MediaLibrary library = MediaLibrary.Read(Library, "OS Disks", readOnly: false, []);
        LibraryStart? start = new LibraryEditor(library).EveryStart(local).Values.Single().Start;
        start?.Files.Should().Equal(stored);
        Directory.Exists(ArchivedImages.CopiesIn(RetrocorePlaces.Current)).Should().BeFalse();
        FluentActions.Invoking(() => LibraryFolders.SetArchive(library, archive: false)).Should().Throw<InvalidOperationException>().WithMessage("*Decompress them first*");
        Run("check", Library).Should().Contain("0 problems");
        MediaReferences references = new(Path.Join(_root, "machine.json"), [MediaLibrary.Read(Library, "OS Disks", readOnly: false, [])]);
        references.Resolve(reference).Path.Should().Be(stored);
        references.Resolve(reference, search: false).Path.Should().Be(stored);

        // What is added next is compressed too, unless the library has it, and is told apart by the image.
        Run("add", Library, disk, "--title", "Maze").Should().Contain("maze.dsk.gz");
        Run("add", Library, Image("in/other.dsk", 2), Image("more/other.dsk", 3), "--title", "Other");
        Directory.GetFiles(Path.Join(Library, "Other")).Select(Path.GetFileName).Should().BeEquivalentTo("other.dsk.gz", "other 2.dsk.gz");
        MediaLibraries.Images(new() { ["formats"] = new JsonArray("dsk") })["images"]?.AsArray().Count.Should().Be(4);

        LibraryCompression compression = new(MediaLibrary.Read(Library, "OS Disks", readOnly: false, []), local);
        LibraryCompressed kept = compression.Store(compress: false, CancellationToken.None, keep: _ => "It is in a drive.");
        (kept.Images, kept.Left.Count).Should().Be((0, 3));
        Run("compress", Library, "--undo").Should().Contain("3 images are unpacked");
        File.ReadAllBytes(Path.Join(Library, "Maze", "maze.dsk")).Should().Equal(bytes);
        Run("check", Library).Should().Contain("0 problems");
        references.Resolve(reference).Path.Should().Be(Path.Join(Library, "Maze", "maze.dsk"));

        string shared = Path.Join(_root, "Shared");
        Run("create", shared, "--shared");
        Fail("compress", shared).Should().Contain("is shared");
        Fail("create", Path.Join(_root, "Both"), "--shared", "--compress").Should().Contain("as machines write them");

        // A shared library gets the image unpacked.
        Run("compress", Library);
        Run("add", shared, stored, "--title", "Maze");
        File.ReadAllBytes(Path.Join(shared, "Maze", "maze.dsk")).Should().Equal(bytes);

        JsonObject Only() => LibraryTitles.Images(LibraryTitles.Releases(Titles().Single(title => LibraryTitles.Text(title, "name") == "Maze")).Single()).Single();

        static byte[] RandomBytes(int length)
        {
            byte[] random = new byte[length];
            new Random(1).NextBytes(random);
            return random;
        }
    }

    /// <summary>
    ///  Titles copied between libraries have their images as each library stores them, and one that a compressed library
    ///  misses is stored compressed when it is found.
    /// </summary>
    [TestMethod]
    public void TitlesAreCopiedAsEachLibraryStoresThem()
    {
        Run("create", Library, "--compress");
        string disk = Image("in/maze.dsk", 1);
        byte[] bytes = File.ReadAllBytes(disk);
        Run("add", Library, disk, "--title", "Maze");
        string shared = Path.Join(_root, "Shared");
        Run("create", shared, "--shared");
        MediaLibrary from = MediaLibrary.Read(Library, "OS Disks", readOnly: false, []);
        MediaLibrary to = MediaLibrary.Read(shared, "Shared", readOnly: false, []);
        string id = LibraryTitles.Text(Titles().Single(), "id") ?? "";
        LibraryCopier copier = new(from, to, RetrocorePlaces.Current.LocalData);
        copier.Copy(copier.Plan([id]), CancellationToken.None);
        File.ReadAllBytes(Path.Join(shared, "Maze", "maze.dsk")).Should().Equal(bytes);

        string stored = Path.Join(Library, "Maze", "maze.dsk.gz");
        File.Delete(stored);
        Run("fill", Library, disk);
        PackedImage.ReadFile(stored).Bytes.Should().Equal(bytes);
        File.Delete(stored);
        string packed = Path.Join(_root, "in", "found.dsk.gz");
        PackedImage.CopyAs(disk, packed);
        Run("fill", Library, packed);
        PackedImage.ReadFile(stored).Bytes.Should().Equal(bytes);

        // In a .zip file too, as a pack of a compressed library has it.
        File.Delete(stored);
        string zip = Path.Join(_root, "in", "pack.zip");
        using (ZipArchive archive = ZipFile.Open(zip, ZipArchiveMode.Create))
        {
            archive.CreateEntryFromFile(packed, "Maze/maze.dsk.gz");
        }

        Run("fill", Library, zip);
        PackedImage.ReadFile(stored).Bytes.Should().Equal(bytes);

        // A damaged one is said to be.
        File.WriteAllBytes(stored, [1, 2, 3]);
        Command("check", Library).Output.Should().Contain("maze.dsk.gz cannot be unpacked");
    }

    private string Image(string name, byte seed)
    {
        string path = Path.Join(_root, name.Replace('/', Path.DirectorySeparatorChar));
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? _root);
        byte[] bytes = new byte[143360];
        bytes[70000] = seed;
        File.WriteAllBytes(path, bytes);
        return path;
    }

    private static string Run(params string[] args)
    {
        (int code, string output, string error) = Command(args);
        code.Should().Be(0, error);
        return output;
    }

    private static string Fail(params string[] args)
    {
        (int code, _, string error) = Command(args);
        code.Should().Be(1);
        return error;
    }

    private static (int Code, string Output, string Error) Command(params string[] args)
    {
        using StringWriter output = new();
        using StringWriter error = new();

        // The files keep their names, but in the tests of how they are named.
        if (args is ["add", ..] && !args.Contains("--names")) { args = [.. args, "--names", "original"]; }
        int code = LibraryCommand.Run(args, output, error);
        return (code, output.ToString(), error.ToString());
    }
}
