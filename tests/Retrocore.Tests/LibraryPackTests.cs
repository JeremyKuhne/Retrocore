// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Libraries that are .zip files: used where they are, replaced by a newer one, refused when they are not safe, and
///  extracted.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class LibraryPackTests
{
    private const string Games = """
        { "format": 2, "name": "Games", "id": "g1", "items": {}, "titles": [{ "id": "t1", "name": "Maze", "releases": [
          { "id": "r1", "images": [{ "id": "i1", "path": "Maze/maze.dsk" }] }] }] }
        """;

    private string _root = "";
    private string? _dataBefore;
    private string? _localBefore;

    /// <summary>
    ///  Makes the test's data folder and local data, which the process's places are for the test.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-packs-{Guid.NewGuid():N}");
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

    private string Unpacked => Path.Join(_root, "Local", LibraryPack.Folder);

    /// <summary>
    ///  A zip is a library where it is: an archive that nothing is written into, whose images are found by their titles
    ///  and by a machine file's reference. Taking it off the list leaves the zip.
    /// </summary>
    [TestMethod]
    public void AZipIsALibrary()
    {
        string zip = Zip("games.zip", (MediaLibrary.FileName, Games), ("Maze/maze.dsk", "maze"));
        byte[] before = File.ReadAllBytes(zip);

        MediaLibrary added = LibraryFolders.Add(Places, zip, archive: false);

        added.Name.Should().Be("Games");
        added.Archive.Should().BeTrue();
        added.Place.Should().Be(zip);
        MediaLibrary found = Found().Should().ContainSingle().Subject;
        found.Should().Be(added);
        JsonObject image = found.Browse(Places.LocalData, []).Should().ContainSingle().Subject;
        image.String("title").Should().Be("Maze");
        string file = image.String("file") ?? "";
        File.ReadAllText(file).Should().Be("maze");
        MediaLibraries.ArchiveOf(file)?.Name.Should().Be("Games");
        MediaLibraries.IsReadOnly(file).Should().BeTrue();
        LibraryFolders.IsReadOnly(found.Root).Should().BeTrue();
        new MediaReferences(Path.Join(_root, "machine.json"), [found])
            .Resolve(new() { ["library"] = "Games", ["path"] = "Maze/maze.dsk" }).Path.Should().Be(file);

        Action edit = () => new LibraryEditor(found).Remove("Maze");
        edit.Should().Throw<InvalidOperationException>().WithMessage("*read-only*");
        LibraryFolders.Remove(Places, zip);

        Found().Should().BeEmpty();
        File.ReadAllBytes(zip).Should().Equal(before);
    }

    /// <summary>
    ///  A machine that has a pack's disk still knows it as the library's after the pack is extracted, taken off the list or
    ///  gone, and saves to its own copy. What was unpacked is deleted a week later.
    /// </summary>
    /// <param name="how">What happened to the pack.</param>
    /// <param name="plain">Whether it is a zip of images, with no library file.</param>
    [TestMethod]
    [DataRow("extracted", false)]
    [DataRow("extracted", true)]
    [DataRow("removed", false)]
    [DataRow("removed", true)]
    [DataRow("gone", false)]
    public void AMachineKeepsAPacksDisk(string how, bool plain)
    {
        string zip = plain
            ? Zip("Games.zip", ("Maze/maze.dsk", "maze"))
            : Zip("games.zip", (MediaLibrary.FileName, Games), ("Maze/maze.dsk", "maze"));

        MediaLibrary pack = LibraryFolders.Add(Places, zip, archive: true);
        string image = Path.Join(pack.Root, "Maze", "maze.dsk");
        JsonObject Refer() => new MediaReferences(Path.Join(_root, "Machine", "machine.json"), Found()).Refer(image);
        JsonObject before = Refer();
        before.String("library").Should().Be("Games");

        switch (how)
        {
            case "extracted": LibraryFolders.Extract(Places, pack, Path.Join(_root, "Out")); break;
            case "removed": LibraryFolders.Remove(Places, zip); break;
            default: File.Delete(zip); break;
        }

        MediaLibraries.LookAgain();
        JsonNode.DeepEquals(Refer(), before).Should().BeTrue();
        MediaLibraries.InArchive(image).Should().NotBeNull();
        MediaLibraries.InArchive(image)?.Named.Should().BeTrue();
        MediaReferences.For(Path.Join(_root, "Machine", "machine.json"), Places.Folders, []).Resolve(before).Path
            .Should().Be(how == "extracted" ? Path.Join(_root, "Out", "Maze", "maze.dsk") : image);

        // Another library of the name is not this one.
        if (how == "removed")
        {
            string other = Path.Join(_root, "Games");
            Directory.CreateDirectory(other);
            LibraryFolders.Add(Places, other, archive: true);
            MediaLibraries.InArchive(image)?.Named.Should().BeFalse();
        }

        string stamp = pack.Root + ".stamp";
        Locations locations = Locations.Load(Places.LocationsFile);
        LibraryPack.Sweep(Places.LocalData, locations);
        File.Exists(image).Should().BeTrue();
        File.SetLastWriteTimeUtc(stamp, DateTime.UtcNow - TimeSpan.FromDays(8));
        LibraryPack.Sweep(Places.LocalData, locations);
        File.Exists(image).Should().Be(how == "gone");
        File.Exists(stamp).Should().Be(how == "gone");
    }

    /// <summary>
    ///  A pack of a library that is listed as a folder is not added, whatever each is named, as the folder is used.
    /// </summary>
    [TestMethod]
    public void APackOfAListedFolderIsRefused()
    {
        string folder = Path.Join(_root, "Mine");
        Directory.CreateDirectory(folder);
        File.WriteAllText(Path.Join(folder, MediaLibrary.FileName), """{ "format": 1, "name": "New Name", "id": "g1" }""");
        LibraryFolders.Add(Places, folder, archive: true);
        string zip = Zip("games.zip", (MediaLibrary.FileName, Games));

        Action add = () => LibraryFolders.Add(Places, zip, archive: true);

        add.Should().Throw<InvalidOperationException>().WithMessage("*same library, New Name*");
        Found().Should().ContainSingle();
    }

    /// <summary>
    ///  It is unpacked once, and again when another zip takes its place. While that one is damaged, what the zip held
    ///  before is used, and why is said.
    /// </summary>
    [TestMethod]
    public void AChangedZipIsUnpackedAgain()
    {
        string zip = Zip("games.zip", (MediaLibrary.FileName, Games), ("Maze/maze.dsk", "maze"));
        MediaLibrary added = LibraryFolders.Add(Places, zip, archive: true);
        string image = Path.Join(added.Root, "Maze", "maze.dsk");
        DateTime written = File.GetLastWriteTimeUtc(image);
        Found();
        File.GetLastWriteTimeUtc(image).Should().Be(written);

        Zip("games.zip", (MediaLibrary.FileName, Games), ("Maze/maze.dsk", "maze, version 2"), ("new.dsk", "new"));
        MediaLibrary again = Found().Should().ContainSingle().Subject;
        again.Root.Should().Be(added.Root);
        File.ReadAllText(image).Should().Be("maze, version 2");
        File.Exists(Path.Join(added.Root, "new.dsk")).Should().BeTrue();
        Directory.GetDirectories(Unpacked).Should().Equal(added.Root);

        File.WriteAllText(zip, "not a zip");
        List<string> problems = [];
        MediaLibrary.Find(Places, problems).Should().ContainSingle();
        problems.Should().ContainSingle().Which.Should().Contain("what it held before is used");
        File.ReadAllText(image).Should().Be("maze, version 2");
    }

    /// <summary>
    ///  A zip made of the folder, not of what is in it, is the same library, without the files that a Macintosh adds; one
    ///  with no library file is named for the zip.
    /// </summary>
    [TestMethod]
    public void OtherWaysToZipAFolderWork()
    {
        string folder = Zip("a.zip", ("Games/" + MediaLibrary.FileName, Games), ("Games/Maze/maze.dsk", "maze"), ("__MACOSX/Games/._x", "x"), ("Games/.DS_Store", "x"));
        string plain = Zip("Old Disks.zip", ("one.dsk", "1"), ("two/two.dsk", "2"));

        LibraryFolders.Add(Places, folder, archive: true).Name.Should().Be("Games");
        LibraryFolders.Add(Places, plain, archive: false).Name.Should().Be("Old Disks");

        Found().Select(library => library.Entries().Select(entry => entry.Path).Order(StringComparer.Ordinal)).Should().BeEquivalentTo(
            (string[][])[["Maze/maze.dsk"], ["one.dsk", "two/two.dsk"]]);
    }

    /// <summary>
    ///  A name that leads out of the folder, or is there twice, refuses the whole zip, with nothing written.
    /// </summary>
    /// <param name="name">The name.</param>
    [TestMethod]
    [DataRow("../out.dsk")]
    [DataRow("a/../../out.dsk")]
    [DataRow("/out.dsk")]
    [DataRow("C:/out.dsk")]
    [DataRow("a\\..\\..\\out.dsk")]
    [DataRow("a//out.dsk")]
    [DataRow("one.dsk")]
    public void AnUnsafeZipIsRefused(string name)
    {
        string zip = Zip("bad.zip", ("one.dsk", "1"), (name, "out"));

        Action add = () => LibraryFolders.Add(Places, zip, archive: true);

        add.Should().Throw<InvalidDataException>().WithMessage("*bad.zip cannot be used*");
        Found().Should().BeEmpty();
        Directory.EnumerateFiles(_root, "*.dsk", SearchOption.AllDirectories).Should().BeEmpty();
        Directory.Exists(Unpacked).Should().BeFalse();
    }

    /// <summary>
    ///  Extracting makes a folder that takes the zip's place in the list, keeps its name and can be changed. With both
    ///  listed, the folder is used.
    /// </summary>
    [TestMethod]
    public void AZipIsExtracted()
    {
        string zip = Zip("games.zip", (MediaLibrary.FileName, Games), ("Maze/maze.dsk", "maze"));
        MediaLibrary pack = LibraryFolders.Add(Places, zip, archive: true);
        string folder = Path.Join(_root, "Mine", "games");
        Directory.CreateDirectory(folder);
        File.WriteAllText(Path.Join(folder, "x"), "");
        Action taken = () => LibraryFolders.Extract(Places, pack, folder);
        taken.Should().Throw<IOException>().WithMessage("*with files in it*");
        File.Delete(Path.Join(folder, "x"));

        MediaLibrary extracted = LibraryFolders.Extract(Places, pack, folder);

        extracted.Root.Should().Be(folder);
        extracted.Name.Should().Be("Games");
        extracted.Archive.Should().BeTrue();
        LibraryFile.Load(Path.Join(folder, MediaLibrary.FileName))?.Id.Should().Be("g1");
        LibraryFolders.IsReadOnly(folder).Should().BeFalse();
        Found().Should().ContainSingle().Which.Root.Should().Be(folder);
        File.Exists(zip).Should().BeTrue();
        Directory.GetFileSystemEntries(Path.Join(_root, "Mine")).Should().Equal(folder);

        Locations locations = Locations.Load(Places.LocationsFile);
        locations.Libraries.Insert(0, new(zip));
        locations.Save(Places.LocationsFile);
        List<string> problems = [];
        MediaLibrary.Find(Places, problems).Should().ContainSingle().Which.Root.Should().Be(folder);
        problems.Should().BeEmpty();
    }

    /// <summary>
    ///  A plain zip of images, extracted, is an archive that machines still know by the zip's name.
    /// </summary>
    [TestMethod]
    public void AnExtractedPlainZipKeepsItsName()
    {
        MediaLibrary pack = LibraryFolders.Add(Places, Zip("Old Disks.zip", ("one.dsk", "1")), archive: true);

        MediaLibrary extracted = LibraryFolders.Extract(Places, pack, Path.Join(_root, "Elsewhere"));

        extracted.Name.Should().Be("Old Disks");
        extracted.Archive.Should().BeTrue();
        Found().Should().ContainSingle().Which.Should().Be(extracted);
    }

    /// <summary>
    ///  The command line uses, shows and extracts a zip, listed or not, and does not pack one over itself.
    /// </summary>
    [TestMethod]
    public void TheCommandLineTakesZips()
    {
        string zip = Zip("games.zip", (MediaLibrary.FileName, Games), ("Maze/maze.dsk", "maze"));

        Run("show", zip).Should().Contain("Maze/maze.dsk");
        Run("use", zip).Should().Contain($"Games is an archive at {zip}.");
        Run("list").Should().Contain($"Games (archive, read-only)  {zip}");
        Run("find", "maze").Should().Contain("Maze");
        Run("pack", "Games", zip, "--overwrite", "--details-only").Should().Contain("is the library itself");
        Run("extract", "Games", Path.Join(_root, "Out")).Should().Contain($"Games is an archive at {Path.Join(_root, "Out")}.");
        Run("extract", "Games", Path.Join(_root, "Out2")).Should().Contain("is a folder already");
        Run("use", _root).Should().Contain("library create");
    }

    /// <summary>
    ///  A newer zip of the same library takes the place of the one listed, whose file stays. What changed is said first,
    ///  without the reviews of the details.
    /// </summary>
    [TestMethod]
    public void ANewerZipTakesThePlaceOfTheOneListed()
    {
        string zip = Zip("games.zip", (MediaLibrary.FileName, Games), ("Maze/maze.dsk", "maze"));
        MediaLibrary pack = LibraryFolders.Add(Places, zip, archive: true);
        string other = Zip("games 1.1.zip", (MediaLibrary.FileName, """
            { "format": 2, "name": "Games", "id": "g1", "version": "1.1", "items": {}, "titles": [
              { "id": "t1", "name": "Maze", "year": 1984, "releases": [{ "id": "r1", "images": [{ "id": "i1", "path": "Maze/maze.dsk", "sectorsSha256": "x" }] }] },
              { "id": "t2", "name": "Trivia", "releases": [] }] }
            """), ("Maze/maze.dsk", "maze, fixed"), ("trivia.dsk", "trivia"));

        LibraryChanges changes = LibraryChanges.Between(pack, LibraryFolders.NewerVersion(Places, pack, other), Places.LocalData);

        changes.Lines().Should().Equal("Version 1.1, was none", "New: Trivia", "Changed: Maze (year)", "2 images are new", "1 image is gone");
        Found().Should().ContainSingle().Which.Zip.Should().Be(zip, "nothing is replaced yet");
        LibraryFolders.Replace(Places, pack, other).Zip.Should().Be(other);
        MediaLibrary now = Found().Should().ContainSingle().Subject;
        now.Zip.Should().Be(other);
        File.ReadAllText(Path.Join(now.Root, "Maze", "maze.dsk")).Should().Be("maze, fixed");
        File.Exists(zip).Should().BeTrue();

        // Going back works too, as when the newer one is worse.
        Run("compare", "Games", zip).Should().Contain("Gone: Trivia");
        Run("replace", "Games", zip).Should().Contain($"Games is an archive at {zip}.").And.Contain("Version none, was 1.1");
        Found().Should().ContainSingle().Which.Zip.Should().Be(zip);
    }

    /// <summary>
    ///  A newer version listed under a name of its own takes the first one's place, and what is said of it covers the
    ///  library's own details and its images in no title, on lines of their own.
    /// </summary>
    [TestMethod]
    public void AnyDetailThatDiffersIsSaid()
    {
        const string One = """{ "format": 1, "name": "Disks", "id": "d", "items": { "a.dsk": { "title": "A" } } }""";
        const string Two = """{ "format": 1, "name": "Disks 2", "id": "d", "notes": "x", "version": "2\nAll is well", "items": { "a.dsk": { "title": "B" } } }""";
        MediaLibrary pack = LibraryFolders.Add(Places, Zip("one.zip", (MediaLibrary.FileName, One), ("a.dsk", "a")), archive: true);
        string other = Zip("two.zip", (MediaLibrary.FileName, Two), ("a.dsk", "a"));
        LibraryFolders.Add(Places, other, archive: true);

        LibraryChanges.Between(pack, LibraryFolders.NewerVersion(Places, pack, other), Places.LocalData).Lines().Should().Equal(
            "Version 2 All is well, was none",
            "The library's own details that differ: name, notes",
            "Images whose own details differ: 1");

        LibraryFolders.Replace(Places, pack, other);
        Found().Should().ContainSingle().Which.Name.Should().Be("Disks 2");

        // One unpacked before that is damaged since is refused, not taken as it was.
        MediaLibrary now = Found()[0];
        File.WriteAllText(pack.Place, "PK\u0003\u0004 and nothing more");
        Action damaged = () => LibraryFolders.NewerVersion(Places, now, pack.Place);
        damaged.Should().Throw<InvalidDataException>();

        string newer = Zip("newer.zip", (MediaLibrary.FileName, """{ "format": 9, "name": "Disks", "id": "d", "items": {} }"""));
        Action later = () => LibraryChanges.Between(now, LibraryFolders.NewerVersion(Places, now, newer), Places.LocalData);
        later.Should().Throw<InvalidDataException>().WithMessage("*newer format*");
    }

    /// <summary>
    ///  Packs of a folder that has no id, or says no name, are versions of one library, named as they were asked to be.
    /// </summary>
    /// <param name="described">Whether the folder has a file, which says neither.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PacksOfAFolderAreOneLibrary(bool described)
    {
        string root = Path.Join(_root, "Plain");
        Directory.CreateDirectory(root);
        File.WriteAllText(Path.Join(root, "a.dsk"), "a");
        if (described)
        {
            File.WriteAllText(Path.Join(root, MediaLibrary.FileName), """{ "format": 1, "items": {} }""");
        }

        MediaLibrary library = MediaLibrary.Read(root, "Plain", readOnly: false, []);
        foreach (string zip in (string[])["1.zip", "2.zip"])
        {
            new LibraryEditor(library).Pack(Path.Join(_root, zip), detailsOnly: false, overwrite: false, Places.LocalData, "Plain");
        }

        MediaLibrary pack = LibraryFolders.Add(Places, Path.Join(_root, "1.zip"), archive: true);

        pack.Name.Should().Be("Plain");
        LibraryFolders.Replace(Places, pack, Path.Join(_root, "2.zip")).Name.Should().Be("Plain");
    }

    /// <summary>
    ///  Of two packs of only details, an image with another hash differs.
    /// </summary>
    [TestMethod]
    public void AnotherHashDiffers()
    {
        MediaLibrary pack = LibraryFolders.Add(Places, Zip("one.zip", (MediaLibrary.FileName, Of("01"))), archive: true);

        LibraryChanges changes = LibraryChanges.Between(
            pack,
            LibraryFolders.NewerVersion(Places, pack, Zip("two.zip", (MediaLibrary.FileName, Of("02")))),
            Places.LocalData);

        changes.Lines().Should().Equal("Images whose own details differ: 1");

        static string Of(string sha256) => $$"""{ "format": 1, "name": "Disks", "id": "d", "items": { "a.dsk": { "sha256": "{{sha256}}" } } }""";
    }

    /// <summary>
    ///  Who reviewed a detail, or where it is from, is not a change.
    /// </summary>
    [TestMethod]
    public void AReviewIsNoChange()
    {
        MediaLibrary pack = LibraryFolders.Add(Places, Zip("games.zip", (MediaLibrary.FileName, Games)), archive: true);
        string reviewed = Games.Replace("\"name\": \"Maze\"", "\"name\": \"Maze\", \"sources\": { \"name\": { \"from\": \"x\" } }", StringComparison.Ordinal);
        string other = Zip("other.zip", (MediaLibrary.FileName, reviewed));

        LibraryChanges changes = LibraryChanges.Between(pack, LibraryFolders.NewerVersion(Places, pack, other), Places.LocalData);

        changes.Lines().Should().Equal("Nothing differs.");
    }

    /// <summary>
    ///  A zip is not replaced by itself, by another library or by one that is damaged, and a folder is not replaced.
    /// </summary>
    [TestMethod]
    public void OnlyAnotherVersionReplacesAZip()
    {
        string zip = Zip("games.zip", (MediaLibrary.FileName, Games), ("Maze/maze.dsk", "maze"));
        MediaLibrary pack = LibraryFolders.Add(Places, zip, archive: true);
        string another = Zip("another.zip", (MediaLibrary.FileName, Games.Replace("g1", "g2", StringComparison.Ordinal)));
        string damaged = Path.Join(_root, "damaged.zip");
        File.WriteAllText(damaged, "PK\u0003\u0004 and nothing more");

        Refused(zip).Should().Throw<ArgumentException>().WithMessage("*is what Games is now*");
        Refused(another).Should().Throw<ArgumentException>().WithMessage("*is another library*");
        Refused(damaged).Should().Throw<InvalidDataException>();
        Refused(Path.Join(_root, "none.zip")).Should().Throw<FileNotFoundException>();
        Found().Should().ContainSingle().Which.Zip.Should().Be(zip);

        MediaLibrary folder = LibraryFolders.Extract(Places, pack, Path.Join(_root, "Mine"));
        Action ofFolder = () => LibraryFolders.Replace(Places, folder, Zip("newer.zip", (MediaLibrary.FileName, Games)));
        ofFolder.Should().Throw<ArgumentException>().WithMessage("*changes of yours*");

        Action Refused(string with) => () => LibraryFolders.Replace(Places, pack, with);
    }

    /// <summary>
    ///  The images that a library describes are found by their hashes in a folder and in a .zip file, whatever they are
    ///  called, and copied to where it says they are. Others are left.
    /// </summary>
    [TestMethod]
    public void MissingImagesAreFound()
    {
        MediaLibrary library = Described(("Maze/maze.dsk", "maze"), ("Trivia/trivia.dsk", "trivia"), ("lost.dsk", "lost"));
        string mine = Path.Join(_root, "My Disks");
        Directory.CreateDirectory(Path.Join(mine, "Old"));
        File.WriteAllText(Path.Join(mine, "Old", "DISK7.DSK"), "maze");
        File.WriteAllText(Path.Join(mine, "maze.dsk"), "another maze");
        File.Move(Zip("t.zip", ("a/b.dsk", "trivia"), ("readme.txt", "lost")), Path.Join(mine, "t.zip"));
        MissingImages missing = new(library, Places.LocalData);
        missing.Missing().Should().HaveCount(3);

        FoundMissing found = missing.Find([mine], CancellationToken.None);

        found.Copied.Should().BeEquivalentTo("Maze/maze.dsk", "Trivia/trivia.dsk");
        found.Missing.Should().Be(1);
        found.Left.Should().BeEmpty();
        File.ReadAllText(Path.Join(library.Root, "Maze", "maze.dsk")).Should().Be("maze");
        File.ReadAllText(Path.Join(library.Root, "Trivia", "trivia.dsk")).Should().Be("trivia");
        Directory.GetFiles(library.Root, "*.saving", SearchOption.AllDirectories).Should().BeEmpty();
        missing.Missing().Should().ContainSingle();
        Run("fill", library.Root, mine).Should().Contain("Found 0 images. 1 is still missing.");
    }

    /// <summary>
    ///  Nothing is copied over a file, under one, out of the library or into a pack, and a stopped search copies nothing.
    /// </summary>
    [TestMethod]
    public void MissingImagesGoNowhereElse()
    {
        MediaLibrary library = Described(("there.dsk/maze.dsk", "maze"), ("there.dsk", "trivia"));
        File.WriteAllText(Path.Join(library.Root, "there.dsk"), "changed");
        string mine = Path.Join(_root, "mine.dsk");
        File.WriteAllText(mine, "maze");
        MissingImages missing = new(library, Places.LocalData);

        FoundMissing found = missing.Find([mine], CancellationToken.None);

        found.Copied.Should().BeEmpty();
        found.Left.Should().ContainSingle().Which.File.Should().Be(mine);
        File.ReadAllText(Path.Join(library.Root, "there.dsk")).Should().Be("changed");
        missing.Find([mine], new CancellationToken(canceled: true)).Copied.Should().BeEmpty();

        MediaLibrary outside = Described(("../out.dsk", "maze"));
        Action intoOutside = () => new MissingImages(outside, Places.LocalData).Find([mine], CancellationToken.None);
        intoOutside.Should().Throw<InvalidDataException>().WithMessage("*inside the library*");

        MediaLibrary pack = LibraryFolders.Add(Places, Zip("games.zip", (MediaLibrary.FileName, Games)), archive: true);
        Action intoPack = () => new MissingImages(pack, Places.LocalData).Find([mine], CancellationToken.None);
        intoPack.Should().Throw<InvalidOperationException>().WithMessage("*read-only*");
    }

    // A library in a folder that describes images of these contents and has none.
    private MediaLibrary Described(params (string Path, string Text)[] images)
    {
        string root = Path.Join(_root, "Described");
        Directory.CreateDirectory(root);
        IEnumerable<string> entries = images.Select((image, at) =>
            $$"""{ "id": "i{{at}}", "path": "{{image.Path}}", "sha256": "{{Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(image.Text)))}}" }""");

        File.WriteAllText(Path.Join(root, MediaLibrary.FileName), $$"""
            { "format": 2, "name": "Described", "id": "d1", "items": {}, "titles": [{ "id": "t1", "name": "All", "releases": [
              { "id": "r1", "images": [{{string.Join(",", entries)}}] }] }] }
            """);

        return MediaLibrary.Read(root, "Described", readOnly: false, []);
    }

    private static List<MediaLibrary> Found()
    {
        List<string> problems = [];
        List<MediaLibrary> found = MediaLibrary.Find(Places, problems);
        problems.Should().BeEmpty();
        return found;
    }

    private static string Run(params string[] args)
    {
        using StringWriter output = new();
        if (args is ["add", ..]) { args = [.. args, "--names", "original"]; }
        LibraryCommand.Run(args, output, output);
        return output.ToString();
    }

    private string Zip(string name, params (string Name, string Text)[] files)
    {
        string path = Path.Join(_root, name);
        File.Delete(path);
        using ZipArchive archive = ZipFile.Open(path, ZipArchiveMode.Create);
        foreach ((string file, string text) in files)
        {
            using StreamWriter writer = new(archive.CreateEntry(file).Open());
            writer.Write(text);
        }

        return path;
    }
}
