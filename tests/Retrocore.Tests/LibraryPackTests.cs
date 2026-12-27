// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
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
