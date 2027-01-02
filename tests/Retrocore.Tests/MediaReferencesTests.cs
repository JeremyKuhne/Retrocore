// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A machine file's references to its media: in a library, by its name, path and hash, found through
///  <c>locations.json</c> on any PC and again by its hash when it moved within the library; relative to the machine's
///  folder or within its git repository; and absolute, reported when gone.
/// </summary>
[TestClass]
public sealed class MediaReferencesTests
{
    private string _root = "";

    /// <summary>
    ///  Makes a folder for the test's user.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-references-{Guid.NewGuid():N}");
        Directory.CreateDirectory(_root);
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_root, recursive: true);

    // The test user's folders: their data folder is Documents\Retrocore, local data is Local\Retrocore.
    private PlaceFolders Folders => new(
        Path.Join(_root, "Roaming"),
        Path.Join(_root, "Local"),
        Path.Join(_root, "Documents"),
        _root,
        _ => null,
        Directory.Exists);

    private string DataFolder => Path.Join(_root, "Documents", "Retrocore");

    private string Software => Path.Join(DataFolder, "Software");

    private string LocationsFile => Path.Join(_root, "Local", "Retrocore", "locations.json");

    /// <summary>
    ///  The default data folder's library is Software; another data folder's is named for it, and one locations.json
    ///  adds for its folder, unless its library.retrocore names it; two of one name are reported, the second not used.
    /// </summary>
    [TestMethod]
    public void LibrariesAreNamed()
    {
        Directory.CreateDirectory(Software);
        string nas = Path.Join(_root, "nas", "retro");
        Directory.CreateDirectory(Path.Join(nas, "Software"));
        string mirror = Path.Join(_root, "Mirrors", "asimov");
        Directory.CreateDirectory(mirror);
        string named = Path.Join(_root, "Named");
        Directory.CreateDirectory(named);
        File.WriteAllText(Path.Join(named, MediaLibrary.FileName), """{ "format": 1, "name": "Masters", "id": "5d2c" }""");
        string twin = Path.Join(_root, "Twin", "Software");
        Directory.CreateDirectory(twin);
        WriteLocations(dataFolders: [nas, Path.Join(_root, "Twin")], libraries: [(mirror, true), (named, false)]);

        List<string> problems = [];
        List<MediaLibrary> libraries = MediaLibrary.Find(new RetrocorePlaces(Folders), problems);

        libraries.Select(library => $"{library.Name}: {library.Root}").Should().Equal(
            $"Software: {Software}",
            $"retro: {Path.Join(nas, "Software")}",
            $"Twin: {twin}",
            $"asimov: {mirror}",
            $"Masters: {named}");

        libraries.Single(library => library.Name == "asimov").ReadOnly.Should().BeTrue();
        libraries.Single(library => library.Name == "Masters").Id.Should().Be("5d2c");
        problems.Should().BeEmpty();

        File.WriteAllText(Path.Join(mirror, MediaLibrary.FileName), """{ "name": "software" }""");
        libraries = MediaLibrary.Find(new RetrocorePlaces(Folders), problems);
        libraries.Select(library => library.Name).Should().Equal("Software", "retro", "Twin", "Masters");
        problems.Should().ContainSingle().Which.Should().Contain("Two libraries are named software");
    }

    /// <summary>
    ///  An image the machine puts in a drive is referred to as its own in the machine's folder, by its library's name,
    ///  path and hash in a library, relative in the machine's git repository, and by its full path otherwise.
    /// </summary>
    [TestMethod]
    public void ImagesAreReferredTo()
    {
        string machine = Path.Join(_root, "Repo", "Machines", "Work", "Work.machine.retrocore");
        Directory.CreateDirectory(Path.Join(_root, "Repo", ".git"));
        string own = Image(Path.Join(_root, "Repo", "Machines", "Work", "Disks", "Scratch.woz"), 1);
        string built = Image(Path.Join(_root, "Repo", "disks", "build.dsk"), 2);
        string library = Image(Path.Join(Software, "Apple II", "DOS 3.3", "dos33.dsk"), 3);
        string elsewhere = Image(Path.Join(_root, "Elsewhere", "other.dsk"), 4);

        MediaReferences references = MediaReferences.For(machine, Folders, []);
        references.Repository.Should().Be(Path.Join(_root, "Repo"));
        Json(references.Refer(own)).Should().Be("""{"path":"Disks/Scratch.woz"}""");
        Json(references.Refer(built)).Should().Be("""{"path":"../../disks/build.dsk"}""");
        Json(references.Refer(library)).Should().Be(
            $$"""{"library":"Software","path":"Apple II/DOS 3.3/dos33.dsk","sha256":"{{Sha256(library)}}"}""");

        references.Refer(elsewhere)["path"]?.GetValue<string>().Should().Be(elsewhere);

        // Outside a repository, an image beside it is by its full path.
        Directory.Delete(Path.Join(_root, "Repo", ".git"));
        MediaReferences.For(machine, Folders, []).Refer(built)["path"]?.GetValue<string>().Should().Be(built);
    }

    /// <summary>
    ///  A library moved to another drive resolves through locations.json, so the machine works on a PC whose library is
    ///  elsewhere.
    /// </summary>
    [TestMethod]
    public void ALibraryResolvesThroughLocations()
    {
        string first = Path.Join(_root, "D", "Library");
        string second = Path.Join(_root, "E", "Library");
        Image(Path.Join(first, "Games", "game.dsk"), 5);
        Image(Path.Join(second, "Games", "game.dsk"), 5);
        File.WriteAllText(Path.Join(first, MediaLibrary.FileName), """{ "name": "Games" }""");
        File.WriteAllText(Path.Join(second, MediaLibrary.FileName), """{ "name": "Games" }""");
        string path = Machine(new JsonObject { ["library"] = "Games", ["path"] = "Games/game.dsk" });

        WriteLocations(dataFolders: [], libraries: [(first, false)]);
        Launched(path, out _).Should().Be(Path.Join(first, "Games", "game.dsk"));

        WriteLocations(dataFolders: [], libraries: [(second, false)]);
        Launched(path, out _).Should().Be(Path.Join(second, "Games", "game.dsk"));

        WriteLocations(dataFolders: [], libraries: []);
        Launched(path, out List<string> problems).Should().BeNull("the drive is as the launch gives it");
        problems.Should().ContainSingle().Which.Should().Contain("library Games, which is not on this PC");
    }

    /// <summary>
    ///  An image moved within its library is found by its hash and the machine file is updated; several with its hash
    ///  are named and none is chosen; an image of another kind with the hash is not read.
    /// </summary>
    [TestMethod]
    public void AMovedImageIsFoundByItsHash()
    {
        string image = Image(Path.Join(Software, "Games", "game.dsk"), 6);
        string sha256 = Sha256(image);
        string path = Machine(new JsonObject
        {
            ["library"] = "Software",
            ["path"] = "Games/game.dsk",
            ["sha256"] = sha256,
            ["lock"] = true,
        });

        Directory.CreateDirectory(Path.Join(Software, "Sorted", "Arcade"));
        string moved = Path.Join(Software, "Sorted", "Arcade", "Game (1983).dsk");
        File.Move(image, moved);
        File.Copy(moved, Path.Join(Software, "Sorted", "game.po"));

        // A launch that is refused, or that shapes the machine its own way, does not write the file.
        string before = File.ReadAllText(path);
        JsonObject otherMachine = new() { ["machineFile"] = path, ["machine"] = "c64" };
        Action refused = () => MachineFileStart.From(otherMachine, Folders);
        refused.Should().Throw<ArgumentException>();
        JsonObject withSound = new() { ["machineFile"] = path, ["sound"] = "mockingboard" };
        MachineFileStart overriding = MachineFileStart.From(withSound, Folders);
        ((string?)overriding.Arguments["machineState"]?["media"]?["disk1"]?["path"]).Should().Be(moved);
        overriding.Problems.Should().Contain(problem => problem.Contains("not kept in Work.machine.retrocore"));
        JsonObject described = OffMachine.Describe(new JsonObject { ["configuration"] = withSound });
        List<string> said = [.. (described["problems"] as JsonArray ?? []).Select(problem => (string?)problem ?? "")];
        said.Should().ContainSingle(problem => problem.Contains("gives its own"), "the off machine says why once");
        File.ReadAllText(path).Should().Be(before);

        Launched(path, out List<string> problems).Should().Be(moved);
        problems.Should().ContainSingle().Which.Should().Contain("found by its hash at Sorted/Arcade/Game (1983).dsk");
        JsonNode? entry = MachineFile.Read(path).State?["media"]?["disk1"];
        Json(entry).Should().Be($$"""{"library":"Software","path":"Sorted/Arcade/Game (1983).dsk","sha256":"{{sha256}}","lock":true}""");

        // Found by its path from then on.
        Launched(path, out problems).Should().Be(moved);
        problems.Should().BeEmpty();

        // Two with its hash: neither is chosen.
        File.Copy(moved, Path.Join(Software, "copy.dsk"));
        File.Delete(moved);
        File.Copy(Path.Join(Software, "copy.dsk"), Path.Join(Software, "Sorted", "again.dsk"));
        Launched(path, out problems).Should().BeNull();
        problems.Should().ContainSingle().Which.Should().Contain("2 images there have its hash: Sorted/again.dsk, copy.dsk");
        ((string?)MachineFile.Read(path).State?["media"]?["disk1"]?["path"]).Should().Be("Sorted/Arcade/Game (1983).dsk");
    }

    /// <summary>
    ///  How the picture looks doesn't shape the machine, so a launch that gives it still keeps the file up to date.
    /// </summary>
    [TestMethod]
    public void TheScreenOptionsDoNotOverrideTheMachine()
    {
        string image = Image(Path.Join(Software, "game.dsk"), 6);
        string path = Machine(new JsonObject
        {
            ["library"] = "Software",
            ["path"] = "game.dsk",
            ["sha256"] = Sha256(image)
        });

        File.Move(image, Path.Join(Software, "moved.dsk"));
        JsonObject launch = new() { ["machineFile"] = path, ["screen"] = "composite", ["hiresColors"] = "iie" };
        MachineFileStart.From(launch, Folders).Problems.Should().NotContain(problem => problem.Contains("gives its own"));
        ((string?)MachineFile.Read(path).State?["media"]?["disk1"]?["path"]).Should().Be("moved.dsk");
    }

    /// <summary>
    ///  A relative reference is to the machine's folder, wherever it is copied; an absolute one stays as it is, and the
    ///  off machine reports it gone, keeping the drive as its launch gave it.
    /// </summary>
    [TestMethod]
    public void RelativeAndAbsoluteReferences()
    {
        string path = Machine(new JsonObject { ["path"] = "Disks/Scratch.dsk" });
        string folder = Path.GetDirectoryName(path) ?? "";
        Image(Path.Join(folder, "Disks", "Scratch.dsk"), 7);
        Launched(path, out _).Should().Be(Path.Join(folder, "Disks", "Scratch.dsk"));

        string copied = Path.Join(_root, "Elsewhere", "Work");
        Directory.CreateDirectory(Path.Join(_root, "Elsewhere"));
        Directory.Move(folder, copied);
        string copiedFile = Path.Join(copied, Path.GetFileName(path));
        Launched(copiedFile, out _).Should().Be(Path.Join(copied, "Disks", "Scratch.dsk"));

        string gone = Path.Join(_root, "Gone", "gone.dsk");
        MachineFile file = MachineFile.Read(copiedFile);
        file.State = new JsonObject
        {
            ["cards"] = new JsonObject { ["6"] = "diskII16" },
            ["media"] = new JsonObject { ["disk1"] = new JsonObject { ["path"] = gone } },
        };

        file.Save(copiedFile);
        Launched(copiedFile, out List<string> problems).Should().Be(gone);
        problems.Should().BeEmpty("the machine says it is gone as it puts it in");

        JsonObject configuration = new() { ["machineFile"] = copiedFile };
        JsonObject described = OffMachine.Describe(new JsonObject { ["configuration"] = configuration });
        List<string> said = [.. (described["problems"] as JsonArray ?? []).Select(problem => (string?)problem ?? "")];
        said.Should().Contain(problem => problem.Contains("no longer exists"));
        ((string?)MachineFile.Read(copiedFile).State?["media"]?["disk1"]?["path"]).Should().Be(gone, "the file keeps what the machine could not have");
    }

    /// <summary>
    ///  The machine writes a library image it is given by reference, and keeps a library image's hash as a save changes
    ///  it, though the configuration is the same; a machine saved from a launch refers to its images as it would.
    /// </summary>
    [TestMethod]
    public void KeepingRefersToImages()
    {
        string image = Image(Path.Join(Software, "Work", "work.dsk"), 8);
        string path = Machine(media: null);
        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders);
        JsonObject captured = new()
        {
            ["cards"] = new JsonObject { ["6"] = "diskII16" },
            ["media"] = new JsonObject { ["disk1"] = new JsonObject { ["path"] = image, ["lock"] = false } },
        };

        start.Keep(captured, Folders).Should().BeTrue();
        Json(MachineFile.Read(path).State?["media"]?["disk1"]).Should().Be(
            $$"""{"library":"Software","path":"Work/work.dsk","sha256":"{{Sha256(image)}}","lock":false}""");

        // A save rewrites the image: the same configuration keeps the image's new hash.
        start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders);
        start.LibraryImagesChanged().Should().BeFalse();
        File.WriteAllBytes(image, Bytes(9));
        File.SetLastWriteTimeUtc(image, DateTime.UtcNow.AddMinutes(1));
        start.LibraryImagesChanged().Should().BeTrue();
        start.LibraryImagesChanged().Should().BeTrue("until the file keeps its hash");

        // A write that fails, as to a file now another machine's, leaves the change to be kept.
        string kept = File.ReadAllText(path);
        MachineFile other = MachineFile.Create("Other", "apple2-iie");
        other.Save(path);
        Action failing = () => start.Keep(captured, Folders);
        failing.Should().Throw<IOException>();
        start.LibraryImagesChanged().Should().BeTrue("the file did not keep its hash");
        File.WriteAllText(path, kept);
        start.Keep(captured, Folders).Should().BeTrue();
        start.LibraryImagesChanged().Should().BeFalse("the file keeps its hash");
        ((string?)MachineFile.Read(path).State?["media"]?["disk1"]?["sha256"]).Should().Be(Sha256(image));

        MachineLibrary library = new(new RetrocorePlaces(Folders), _ => false, _ => false);
        JsonObject made = library.Create(new JsonObject
        {
            ["name"] = "Saved",
            ["machine"] = "apple2-iie",
            ["machineState"] = captured.DeepClone(),
        });

        Json(MachineFile.Read((string?)made["path"] ?? "").State?["media"]?["disk1"]).Should().Be(
            $$"""{"library":"Software","path":"Work/work.dsk","sha256":"{{Sha256(image)}}","lock":false}""");

        // A machine's state as a machine file has it keeps its references.
        JsonObject asFiled = new()
        {
            ["media"] = new JsonObject
            {
                ["disk1"] = new JsonObject
                {
                    ["library"] = "Software",
                    ["path"] = "Work/work.dsk",
                    ["sha256"] = Sha256(image),
                },
            },
        };

        JsonObject copied = library.Create(new JsonObject
        {
            ["name"] = "Copied",
            ["machine"] = "apple2-iie",
            ["machineState"] = asFiled,
        });

        Json(MachineFile.Read((string?)copied["path"] ?? "").State?["media"]?["disk1"]).Should().Be(
            $$"""{"library":"Software","path":"Work/work.dsk","sha256":"{{Sha256(image)}}"}""");
    }

    /// <summary>
    ///  Finding a moved library image updates the guard baseline only for that internal path rewrite, so the first
    ///  guarded save succeeds but a concurrent state change is still rejected.
    /// </summary>
    [TestMethod]
    public void FindingAMovedLibraryImageRefreshesTheExpectedState()
    {
        string found = Image(Path.Join(Software, "Found", "work.dsk"), 17);
        string path = Machine(new JsonObject
        {
            ["path"] = "Work/work.dsk",
            ["library"] = "Software",
            ["sha256"] = Sha256(found)
        });

        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders);
        ((string?)start.Arguments["machineState"]?["media"]?["disk1"]?["path"]).Should().Be(found);
        JsonObject captured = new()
        {
            ["cards"] = new JsonObject { ["6"] = "diskII16" },
            ["media"] = new JsonObject { ["disk1"] = new JsonObject { ["path"] = found } }
        };

        start.Keep(captured, Folders, requireSameState: true).Should().BeFalse("KeepFound already wrote this state while locating the library image");
        ((string?)MachineFile.Read(path).State?["media"]?["disk1"]?["path"]).Should().Be("Found/work.dsk");

        MachineFile newer = MachineFile.Read(path);
        newer.State?["media"]?["disk1"]?.AsObject()["lock"] = true;
        newer.Save(path);
        Action stale = () => start.Keep(captured, Folders, requireSameState: true);
        stale.Should().Throw<IOException>().WithMessage("*newer saved machine state*");
    }

    /// <summary>
    ///  A library at a drive's root holds what is on the drive; a Windows path, with a drive or a share, is no path
    ///  relative to the machine on any system, and a relative path written with <c>\</c> is one on every system.
    /// </summary>
    [TestMethod]
    public void PathsReadAlikeOnEverySystem()
    {
        string root = Path.GetPathRoot(_root) ?? "";
        MediaLibrary.Inside(root, Path.Join(root, "Games", "game.dsk")).Should().Be("Games/game.dsk");
        new MediaLibrary("Stick", Id: null, root).FullPathOf("Games/game.dsk").Should().Be(Path.Join(root, "Games", "game.dsk"));

        MediaReferences.IsRelative(@"C:\Disks\a.dsk").Should().BeFalse();
        MediaReferences.IsRelative(@"\\nas\retro\a.dsk").Should().BeFalse();
        MediaReferences.IsRelative("/home/pat/a.dsk").Should().BeFalse();
        MediaReferences.IsRelative("Disks/a.dsk").Should().BeTrue();

        MediaReferences references = new(Path.Join(_root, "Work", "Work.machine.retrocore"), []);
        JsonObject written = new() { ["path"] = @"Disks\Scratch.dsk" };
        references.Resolve(written).Path.Should().Be(Path.Join(_root, "Work", "Disks", "Scratch.dsk"));
    }

    /// <summary>
    ///  A search by hash does not follow a link in the library, so a link back to it ends.
    /// </summary>
    [TestMethod]
    public void ASearchDoesNotFollowLinks()
    {
        string image = Image(Path.Join(Software, "Games", "game.dsk"), 10);
        string loop = Path.Join(Software, "Loop");
        try
        {
            Directory.CreateSymbolicLink(loop, Software);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Assert.Inconclusive($"A link cannot be made here: {exception.Message}");
        }

        try
        {
            new MediaLibrary("Software", Id: null, Software).FindByHash(Sha256(image), ".dsk").Should().Equal("Games/game.dsk");
        }
        finally
        {
            Directory.Delete(loop);
        }
    }

    // The path the launch gives drive 1, or null when it leaves the drive out.
    private string? Launched(string path, out List<string> problems)
    {
        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders);
        problems = [.. start.Problems];
        return (string?)start.Arguments["machineState"]?["media"]?["disk1"]?["path"];
    }

    // A machine in the data folder with drive 1's entry.
    private string Machine(JsonObject? media)
    {
        MachineFile file = MachineFile.Create("Work", "apple2-iie");
        file.State = new JsonObject
        {
            ["cards"] = new JsonObject { ["6"] = "diskII16" },
            ["media"] = new JsonObject { ["disk1"] = media },
        };

        string path = Path.Join(DataFolder, "Machines", "Work", "Work" + MachineFile.Extension);
        file.Save(path);
        return path;
    }

    private void WriteLocations(string[] dataFolders, (string Path, bool ReadOnly)[] libraries)
    {
        Locations locations = new();
        locations.DataFolders.AddRange(dataFolders.Select(folder => new DataFolderLocation(folder)));
        locations.Libraries.AddRange(libraries.Select(library => new LibraryLocation(library.Path, library.ReadOnly)));
        locations.Save(LocationsFile);
    }

    // A 140K image whose bytes are a seed's, so two of one seed have one hash.
    private static string Image(string path, int seed)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        File.WriteAllBytes(path, Bytes(seed));
        return path;
    }

    private static byte[] Bytes(int seed)
    {
        byte[] bytes = new byte[143360];
        new Random(seed).NextBytes(bytes);
        return bytes;
    }

    private static string Sha256(string path) => Convert.ToHexStringLower(SHA256.HashData(File.ReadAllBytes(path)));

    private static string Json(JsonNode? node) => node?.ToJsonString() ?? "null";
}
