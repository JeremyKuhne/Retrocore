// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The machines the Machines view lists and keeps: new machines in a data folder, one folder each; recent quick starts
///  in local data, the last ten and any whose journals keep something; renaming, saving a quick start as a machine,
///  and stars in the roaming settings.
/// </summary>
[TestClass]
public sealed class MachineLibraryTests
{
    private string _root = "";

    /// <summary>
    ///  Makes a user's places under a folder of the test's own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-machine-library-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Join(_root, "Documents"));
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_root, recursive: true);

    private RetrocorePlaces Places => new(new PlaceFolders(
        Path.Join(_root, "Roaming"),
        Path.Join(_root, "Local"),
        Path.Join(_root, "Documents"),
        _root,
        _ => null,
        Directory.Exists));

    // A machine made in the default data folder.
    private static JsonObject Made(MachineLibrary library, string name) => library.Create(new JsonObject
    {
        ["name"] = name,
        ["machine"] = "apple2-iiplus",
    });

    // A JSON array, or an empty one.
    private static JsonArray Array(JsonNode? node) => node as JsonArray ?? [];

    // A JSON string, or an empty one.
    private static string Text(JsonNode? node) => (string?)node ?? "";

    private string Machines => Path.Join(_root, "Documents", "Retrocore", "Machines");

    /// <summary>
    ///  A new machine is a folder of its own in the default data folder, numbered when its name is taken, and the list
    ///  gives it there with what its file holds.
    /// </summary>
    [TestMethod]
    public void ANewMachineIsAFolderOfItsOwn()
    {
        MachineLibrary library = new(Places);
        JsonObject made = library.Create(new JsonObject
        {
            ["name"] = "Work",
            ["machine"] = "apple2-iiplus",
            ["description"] = "For work",
            ["options"] = new JsonObject { ["sound"] = "mockingboard" },
            ["run"] = new JsonObject { ["kind"] = "basic", ["path"] = "C:\\hello.bas" },
            ["machineState"] = new JsonObject { ["cards"] = new JsonObject { ["4"] = "mockingboard" } },
        });

        Assert.AreEqual(Path.Join(Machines, "Work", "Work.machine.retrocore"), (string?)made["path"]);
        Assert.AreEqual("For work", (string?)made["description"]);
        Assert.AreEqual("mockingboard", (string?)made["cards"]?["4"]);
        Assert.IsFalse((bool?)made["starred"]);
        Assert.IsNull(made["format"]);

        JsonObject again = library.Create(new JsonObject
        {
            ["name"] = "Work",
            ["machine"] = "apple2-iiplus",
        });

        Assert.AreEqual(Path.Join(Machines, "Work 2", "Work 2.machine.retrocore"), (string?)again["path"]);

        JsonObject list = library.List([]);
        JsonObject folder = list["dataFolders"]?[0] as JsonObject ?? [];
        Assert.AreEqual(Path.Join(_root, "Documents", "Retrocore"), (string?)folder["path"]);
        Assert.IsTrue((bool?)folder["default"]);
        Assert.AreEqual(2, Array(folder["machines"]).Count);
        Assert.AreEqual(1, Array(folder["machines"]).Count(entry => (string?)entry?["run"]?["kind"] == "basic"));
    }

    /// <summary>
    ///  A quick start is in local data under its id, the newest listed first; past the last ten the oldest goes, but not
    ///  one whose journal keeps something, which does not count among the ten.
    /// </summary>
    [TestMethod]
    public void RecentQuickStartsKeepTheLastTen()
    {
        HashSet<string> keeping = [];
        MachineLibrary library = new(Places, keeping.Contains);
        List<string> ids = [];
        for (int count = 0; count < MachineLibrary.RecentCount; count++)
        {
            JsonObject made = library.Create(new JsonObject
            {
                ["name"] = $"Start {count}",
                ["machine"] = "apple2-iiplus",
                ["recent"] = true,
            });

            string id = Text(made["id"]);
            ids.Add(id);
            Assert.AreEqual(Path.Join(library.RecentFolder, id, $"Start {count}.machine.retrocore"), (string?)made["path"]);
            Directory.SetLastWriteTimeUtc(Path.Join(library.RecentFolder, id), DateTime.UtcNow.AddMinutes(count - 100));
        }

        // The oldest's journal keeps a disk, so it waits and does not count: the eleventh lets none go, and the twelfth
        // lets the next oldest go.
        keeping.Add(ids[0]);
        string tenth = Text(library.Create(new JsonObject
        {
            ["name"] = "Start 10",
            ["machine"] = "apple2-iiplus",
            ["recent"] = true,
        })["id"]);

        // The next is made within the clock's tick of it.
        Directory.SetLastWriteTimeUtc(Path.Join(library.RecentFolder, tenth), DateTime.UtcNow.AddMinutes(-1));

        Assert.AreEqual(MachineLibrary.RecentCount + 1, Array(library.List([])["recent"]).Count);
        library.Create(new JsonObject
        {
            ["name"] = "Start 11",
            ["machine"] = "apple2-iiplus",
            ["recent"] = true,
        });

        JsonArray recent = Array(library.List([])["recent"]);
        Assert.AreEqual(MachineLibrary.RecentCount + 1, recent.Count);
        Assert.AreEqual("Start 11", (string?)recent[0]?["name"]);
        Assert.IsFalse(recent.Any(entry => (string?)entry?["id"] == ids[1]));
        Assert.IsTrue(recent.Any(entry => (string?)entry?["id"] == ids[0]));

        // Starting the oldest again makes it the newest.
        library.Used(new JsonObject { ["path"] = (string?)recent[^1]?["path"] });
        Assert.AreEqual(ids[0], (string?)library.List([])["recent"]?[0]?["id"]);
    }

    /// <summary>
    ///  Renaming a machine renames its file and its folder, named as the file was; a taken name is refused and changes
    ///  nothing; and a quick start's folder, named by its id, stays.
    /// </summary>
    [TestMethod]
    public void RenamingRenamesTheFileAndItsFolder()
    {
        MachineLibrary library = new(Places);
        string path = Text(library.Create(new JsonObject
        {
            ["name"] = "Work",
            ["machine"] = "apple2-iiplus",
            ["description"] = "Old",
        })["path"]);

        string other = Text(library.Create(new JsonObject
        {
            ["name"] = "Play",
            ["machine"] = "apple2-iiplus",
        })["path"]);

        File.WriteAllText(Path.Join(Machines, "Work", "notes.txt"), "kept");

        JsonObject renamed = library.Update(new JsonObject
        {
            ["path"] = path,
            ["name"] = "Office",
            ["description"] = "",
        });

        string moved = Path.Join(Machines, "Office", "Office.machine.retrocore");
        Assert.AreEqual(moved, (string?)renamed["path"]);
        Assert.IsNull(renamed["description"]);
        Assert.IsTrue(File.Exists(Path.Join(Machines, "Office", "notes.txt")));
        Assert.IsFalse(Directory.Exists(Path.Join(Machines, "Work")));

        Assert.ThrowsExactly<ArgumentException>(() => library.Update(new JsonObject
        {
            ["path"] = moved,
            ["name"] = "Play",
        }));

        Assert.AreEqual("Office", MachineFile.Read(moved).Name);
        Assert.IsTrue(File.Exists(other));

        JsonObject quick = library.Create(new JsonObject
        {
            ["name"] = "Quick",
            ["machine"] = "apple2-iiplus",
            ["recent"] = true,
        });

        JsonObject quickRenamed = library.Update(new JsonObject
        {
            ["path"] = (string?)quick["path"],
            ["name"] = "Faster",
        });

        Assert.AreEqual(Path.Join(library.RecentFolder, Text(quick["id"]), "Faster.machine.retrocore"), (string?)quickRenamed["path"]);

        // A name changed only in case renames the file and folder too.
        JsonObject cased = library.Update(new JsonObject { ["path"] = moved, ["name"] = "office" });
        Assert.AreEqual(Path.Join(Machines, "office", "office.machine.retrocore"), (string?)cased["path"]);
        Assert.AreEqual("office", new DirectoryInfo(Machines).GetDirectories("office").Single().Name);
        Assert.AreEqual("office.machine.retrocore", new DirectoryInfo(Path.Join(Machines, "office")).GetFiles().Single(file => file.Name.EndsWith(MachineFile.Extension, StringComparison.Ordinal)).Name);
    }

    /// <summary>
    ///  A machine file outside a Machines folder, as a workspace's beside its sources, renames only itself, even in a
    ///  folder named as it is.
    /// </summary>
    [TestMethod]
    public void AWorkspaceMachineRenamesOnlyItsFile()
    {
        MachineLibrary library = new(Places);
        string repository = Path.Join(_root, "Game");
        string path = Path.Join(repository, "Game" + MachineFile.Extension);
        MachineFile.Create("Game", "apple2-iiplus").Save(path);
        File.WriteAllText(Path.Join(repository, "main.s"), "source");

        JsonObject renamed = library.Update(new JsonObject { ["path"] = path, ["name"] = "Arcade" });
        Assert.AreEqual(Path.Join(repository, "Arcade" + MachineFile.Extension), (string?)renamed["path"]);
        Assert.IsTrue(File.Exists(Path.Join(repository, "main.s")));
        Assert.IsFalse(File.Exists(path));
    }

    /// <summary>
    ///  A machine whose folder holds another machine file renames only its file, so the other stays where it is.
    /// </summary>
    [TestMethod]
    public void ASharedFolderIsNotRenamed()
    {
        MachineLibrary library = new(Places);
        string path = Text(library.Create(new JsonObject { ["name"] = "Work", ["machine"] = "apple2-iiplus" })["path"]);
        string other = Path.Join(Machines, "Work", "Other" + MachineFile.Extension);
        MachineFile.Create("Other", "apple2-iiplus").Save(other);

        JsonObject renamed = library.Update(new JsonObject { ["path"] = path, ["name"] = "Office" });
        Assert.AreEqual(Path.Join(Machines, "Work", "Office" + MachineFile.Extension), (string?)renamed["path"]);
        Assert.IsTrue(File.Exists(other));

        JsonObject rename = new() { ["path"] = (string?)renamed["path"], ["name"] = "Other" };
        Assert.ThrowsExactly<ArgumentException>(() => library.Update(rename));
    }

    /// <summary>
    ///  A machine file of a newer format is read but not renamed, and stays where it was.
    /// </summary>
    [TestMethod]
    public void ANewerFormatIsNotRenamed()
    {
        MachineLibrary library = new(Places);
        string path = Text(library.Create(new JsonObject { ["name"] = "Work", ["machine"] = "apple2-iiplus" })["path"]);
        File.WriteAllText(path, File.ReadAllText(path).Replace("\"format\": 1", "\"format\": 9", StringComparison.Ordinal));

        JsonObject rename = new() { ["path"] = path, ["name"] = "Other" };
        Assert.ThrowsExactly<InvalidOperationException>(() => library.Update(rename));
        Assert.IsTrue(File.Exists(path));
        Assert.IsFalse(Directory.Exists(Path.Join(Machines, "Other")));
    }

    /// <summary>
    ///  A running machine, whose host holds its journal, is neither renamed nor saved as a machine, and is left as it
    ///  was; its description can still change.
    /// </summary>
    [TestMethod]
    public void ARunningMachineIsNotRenamedOrMoved()
    {
        HashSet<string> running = [];
        MachineLibrary library = new(Places, inUse: running.Contains);
        JsonObject quick = library.Create(new JsonObject
        {
            ["name"] = "Quick",
            ["machine"] = "apple2-iiplus",
            ["recent"] = true,
        });

        running.Add(Text(quick["id"]));

        Assert.ThrowsExactly<IOException>(() => library.Update(new JsonObject
        {
            ["path"] = (string?)quick["path"],
            ["name"] = "Other",
        }));

        Assert.ThrowsExactly<IOException>(() => library.Keep(new JsonObject
        {
            ["path"] = (string?)quick["path"],
        }));

        Assert.AreEqual("Quick", MachineFile.Read(Text(quick["path"])).Name);

        JsonObject described = library.Update(new JsonObject
        {
            ["path"] = (string?)quick["path"],
            ["description"] = "Still running",
        });

        Assert.AreEqual("Still running", (string?)described["description"]);
    }

    /// <summary>
    ///  A saved machine moves to another data folder with all its folder holds, and keeps its id. One is not moved over
    ///  another of its name, while it runs, or out of a folder that it shares.
    /// </summary>
    [TestMethod]
    public void MovingTakesTheMachinesFolder()
    {
        HashSet<string> running = [];
        MachineLibrary library = new(Places, inUse: running.Contains);
        JsonObject made = library.Create(new JsonObject { ["name"] = "Work", ["machine"] = "apple2-iiplus" });
        string path = Text(made["path"]);
        Directory.CreateDirectory(Path.Join(Machines, "Work", "Disks"));
        File.WriteAllText(Path.Join(Machines, "Work", "Disks", "blank.dsk"), "disk");
        string other = Path.Join(_root, "Other", "Machines");

        running.Add(Text(made["id"]));
        Assert.ThrowsExactly<IOException>(() => library.MoveTo(Move(path)));
        running.Clear();

        JsonObject moved = library.MoveTo(Move(path));
        Assert.AreEqual(Path.Join(other, "Work", "Work" + MachineFile.Extension), (string?)moved["path"]);
        Assert.AreEqual((string?)made["id"], (string?)moved["id"]);
        Assert.AreEqual("disk", File.ReadAllText(Path.Join(other, "Work", "Disks", "blank.dsk")));
        Assert.IsFalse(Directory.Exists(Path.Join(Machines, "Work")));

        string second = Text(Made(library, "Work")["path"]);
        Assert.ThrowsExactly<ArgumentException>(() => library.MoveTo(Move(second)));
        Assert.IsTrue(File.Exists(second));

        string shared = Text(Made(library, "Shared")["path"]);
        MachineFile.Create("Guest", "apple2-iiplus").Save(Path.Join(Machines, "Shared", "Guest" + MachineFile.Extension));
        Assert.IsFalse(MachineLibrary.HasOwnFolder(shared));
        Assert.ThrowsExactly<ArgumentException>(() => library.MoveTo(Move(shared)));

        JsonObject Move(string from) => new()
        {
            ["path"] = from, ["folder"] = other
        };
    }

    /// <summary>
    ///  A machine moved keeps the disks in its repository that its file names by relative paths, by their full paths once
    ///  it is outside the repository, and its own by their paths in its folder.
    /// </summary>
    [TestMethod]
    public void MovingKeepsWhatIsOutsideTheFolder()
    {
        MachineLibrary library = new(Places);
        string path = Text(Made(library, "Work")["path"]);
        string repository = Path.Join(_root, "Documents", "Retrocore");
        Directory.CreateDirectory(Path.Join(repository, ".git"));
        Directory.CreateDirectory(Path.Join(repository, "disks"));
        string built = Path.Join(repository, "disks", "build.dsk");
        File.WriteAllText(built, "disk");
        MachineFile file = MachineFile.Read(path);
        file.Options = new JsonObject { ["diskImage"] = "../../disks/build.dsk", ["cassette"] = "../../gone.wav" };
        file.State = new JsonObject
        {
            ["media"] = new JsonObject
            {
                ["one"] = new JsonObject { ["path"] = "../../disks/build.dsk" },
                ["two"] = new JsonObject { ["path"] = "Disks/own.dsk" },
            },
        };

        file.Save(path);

        string inside = Path.Join(repository, "More", "Kept", "Machines");
        MachineFile moved = Moved(inside);
        Assert.AreEqual("../../../../disks/build.dsk", (string?)moved.Options?["diskImage"]);
        Assert.AreEqual("../../gone.wav", (string?)moved.Options?["cassette"]);
        Assert.AreEqual("../../../../disks/build.dsk", (string?)moved.State?["media"]?["one"]?["path"]);
        Assert.AreEqual("Disks/own.dsk", (string?)moved.State?["media"]?["two"]?["path"]);

        moved = Moved(Path.Join(_root, "Other", "Machines"));
        Assert.AreEqual(built, (string?)moved.Options?["diskImage"]);
        Assert.AreEqual(built, (string?)moved.State?["media"]?["one"]?["path"]);

        MachineFile Moved(string folder)
        {
            path = Text(library.MoveTo(new JsonObject { ["path"] = path, ["folder"] = folder })["path"]);
            return MachineFile.Read(path);
        }
    }

    /// <summary>
    ///  A machine file straight in the <c>Machines</c> folder of a location that is itself named so, or with another
    ///  machine further in, has no folder of its own.
    /// </summary>
    [TestMethod]
    public void AFolderOfMachinesIsNoMachines()
    {
        string machines = Path.Join(_root, "Machines", "Machines");
        string loose = Path.Join(machines, "Loose" + MachineFile.Extension);
        string outer = Path.Join(machines, "Outer", "Outer" + MachineFile.Extension);
        MachineFile.Create("Loose", "apple2-iiplus").Save(loose);
        MachineFile.Create("Outer", "apple2-iiplus").Save(outer);
        Assert.IsFalse(MachineLibrary.HasOwnFolder(loose));
        Assert.IsTrue(MachineLibrary.HasOwnFolder(outer));

        MachineFile.Create("Inner", "apple2-iiplus").Save(Path.Join(machines, "Outer", "More", "Inner" + MachineFile.Extension));
        Assert.IsFalse(MachineLibrary.HasOwnFolder(outer));
    }

    /// <summary>
    ///  Removing a machine removes its folder, or its file alone where another machine is in the folder too, and one that
    ///  runs stays.
    /// </summary>
    [TestMethod]
    public void RemovingLeavesWhatIsNotTheMachines()
    {
        HashSet<string> running = [];
        MachineLibrary library = new(Places, inUse: running.Contains);
        JsonObject own = library.Create(new JsonObject { ["name"] = "Own", ["machine"] = "apple2-iiplus" });
        string shared = Text(Made(library, "Shared")["path"]);
        MachineFile.Create("Guest", "apple2-iiplus").Save(Path.Join(Machines, "Shared", "Guest" + MachineFile.Extension));
        List<string> removed = [];

        running.Add(Text(own["id"]));
        Assert.ThrowsExactly<IOException>(() => library.Remove(Text(own["path"]), removed.Add));
        Assert.IsEmpty(removed);
        running.Clear();

        library.Remove(Text(own["path"]), removed.Add);
        library.Remove(shared, removed.Add);
        CollectionAssert.AreEqual(new[] { Path.Join(Machines, "Own"), shared }, removed);

        // One that can't be read can still go.
        File.WriteAllText(Text(own["path"]), "no JSON");
        library.Remove(Text(own["path"]), removed.Add);
        Assert.HasCount(3, removed);
    }

    /// <summary>
    ///  Adding a folder keeps the default listed, and takes the folder its Machines folder is in; another made the default
    ///  gets the new machines; and one taken off the list keeps its files.
    /// </summary>
    [TestMethod]
    public void DataFoldersAreAddedChosenAndRemoved()
    {
        MachineLibrary library = new(Places);
        string standard = Path.Join(_root, "Documents", "Retrocore");
        string work = Path.Join(_root, "Work");
        Directory.CreateDirectory(Path.Join(work, "Machines"));
        string[] Listed() =>
        [
            .. Array(library.List([])["dataFolders"])
                .Select(folder => $"{Text(folder?["path"])} {(bool?)folder?["default"]}")
        ];

        Assert.AreEqual(work, library.AddDataFolder(Path.Join(work, "Machines")));
        library.AddDataFolder(work);
        CollectionAssert.AreEqual(new[] { $"{standard} True", $"{work} False" }, Listed());
        Assert.IsFalse((bool?)library.List([])["dataFolders"]?[0]?["missing"], "the built-in folder is made with its first machine");

        library.SetDefaultDataFolder(work);
        CollectionAssert.AreEqual(new[] { $"{work} True", $"{standard} False" }, Listed());
        string made = Text(library.Create(new JsonObject { ["name"] = "Game", ["machine"] = "apple2-iiplus" })["path"]);
        Assert.AreEqual(Path.Join(work, "Machines", "Game", "Game.machine.retrocore"), made);

        library.SetDefaultDataFolder(standard);
        library.RemoveDataFolder(work);
        CollectionAssert.AreEqual(new[] { $"{standard} True" }, Listed());
        Assert.IsTrue(File.Exists(made), "the folder's machines stay");
    }

    /// <summary>
    ///  A folder's library of disks keeps its name when another folder becomes the default one, so the machines that name
    ///  it still find their disks, and the new default's never takes it.
    /// </summary>
    [TestMethod]
    public void LibrariesKeepTheirNamesWhenTheDefaultChanges()
    {
        MachineLibrary library = new(Places);
        string standard = Path.Join(_root, "Documents", "Retrocore", "Software");
        string work = Path.Join(_root, "Work");
        Directory.CreateDirectory(standard);
        Directory.CreateDirectory(work);
        string[] Named()
        {
            List<string> problems = [];
            string[] named = [.. MediaLibrary.Find(Places, problems).Select(found => $"{found.Name} {found.Root}").Order(StringComparer.Ordinal)];
            Assert.IsEmpty(problems);
            return named;
        }

        library.AddDataFolder(work);
        CollectionAssert.AreEqual(new[] { $"Software {standard}" }, Named());
        library.SetDefaultDataFolder(work);
        CollectionAssert.AreEqual(new[] { $"Software {standard}" }, Named());

        // One made in the new default later.
        string later = Path.Join(work, "Software");
        Directory.CreateDirectory(later);
        CollectionAssert.AreEqual(new[] { $"Software {standard}", $"Work {later}" }, Named());

        library.SetDefaultDataFolder(Path.Join(_root, "Documents", "Retrocore"));
        CollectionAssert.AreEqual(new[] { $"Software {standard}", $"Work {later}" }, Named());
    }

    /// <summary>
    ///  A data folder whose library would take another's name does not take it by becoming the default one: it is refused
    ///  when its library is there, and one made in it later goes by its full path.
    /// </summary>
    /// <param name="first">
    ///  The folder whose name the other has too, or null where that is the name of the built-in one's library.
    /// </param>
    /// <param name="second">The folder that becomes the default.</param>
    [TestMethod]
    [DataRow(null, "Software")]
    [DataRow("One/Work", "Two/Work")]
    public void ANewDefaultTakesNoOtherLibrarysName(string? first, string second)
    {
        MachineLibrary library = new(Places);
        string standard = Path.Join(_root, "Documents", "Retrocore", "Software");
        Directory.CreateDirectory(standard);
        List<string> expected = [$"Software {standard}"];
        if (first is not null)
        {
            string other = Path.GetFullPath(Path.Join(_root, first));
            Directory.CreateDirectory(Path.Join(other, "Software"));
            library.AddDataFolder(other);
            expected.Add($"Work {Path.Join(other, "Software")}");
        }

        string folder = Path.GetFullPath(Path.Join(_root, second));
        string later = Path.Join(folder, "Software");
        Directory.CreateDirectory(later);
        library.AddDataFolder(folder);
        Assert.ThrowsExactly<IOException>(() => library.SetDefaultDataFolder(folder));
        Assert.AreEqual(Path.Join(_root, "Documents", "Retrocore"), Places.DefaultDataFolder(Locations.Load(Places.LocationsFile)));

        Directory.Delete(later);
        library.SetDefaultDataFolder(folder);
        Directory.CreateDirectory(later);
        expected.Add($"{folder} {later}");
        List<string> problems = [];
        CollectionAssert.AreEquivalent(expected, MediaLibrary.Find(Places, problems).Select(found => $"{found.Name} {found.Root}").ToList());
        Assert.IsEmpty(problems);
    }

    /// <summary>
    ///  A new machine is not made when locations.json, which names the default data folder, cannot be read, rather than
    ///  going to the built-in folder.
    /// </summary>
    [TestMethod]
    public void AnUnreadableLocationsFileMakesNoMachine()
    {
        RetrocorePlaces places = Places;
        MachineLibrary library = new(places);
        Directory.CreateDirectory(places.LocalData);
        File.WriteAllText(places.LocationsFile, "not json");

        Assert.ThrowsExactly<IOException>(() => library.Create(new JsonObject
        {
            ["name"] = "Work",
            ["machine"] = "apple2-iiplus",
        }));

        Assert.IsFalse(Directory.Exists(Machines));
        Assert.IsNotNull((string?)library.List([])["locationsError"]);
    }

    /// <summary>
    ///  The machines opened last are the quick starts and the last ten others that were opened, the last opened first,
    ///  while a machine never opened is only in its folder, and <c>recent</c> stays the quick starts.
    /// </summary>
    [TestMethod]
    public void OpenedListsSavedMachinesAndQuickStarts()
    {
        MachineLibrary library = new(Places);
        List<string> paths = [];
        for (int count = 0; count <= MachineLibrary.RecentCount; count++)
        {
            JsonObject made = library.Create(new JsonObject
            {
                ["name"] = $"Saved {count:00}",
                ["machine"] = "apple2-iiplus",
            });

            paths.Add(Text(made["path"]));
        }

        Assert.AreEqual(0, Array(library.List([])["opened"]).Count, "none was opened yet");
        JsonObject quick = library.Create(new JsonObject
        {
            ["name"] = "Quick",
            ["machine"] = "apple2-iiplus",
            ["recent"] = true,
        });

        Directory.SetLastWriteTimeUtc(Path.Join(library.RecentFolder, Text(quick["id"])), DateTime.UtcNow.AddDays(-1));
        foreach (string path in paths.Take(2))
        {
            library.Used(new JsonObject { ["path"] = path });
            Thread.Sleep(20);
        }

        CollectionAssert.AreEqual(new[] { "Saved 01", "Saved 00", "Quick" }, Names("opened"));
        CollectionAssert.AreEqual(new[] { "Quick" }, Names("recent"));

        // The quick start is listed however many were opened since, and of the others the first opened is left out.
        foreach (string path in paths)
        {
            library.Used(new JsonObject { ["path"] = path });
            Thread.Sleep(20);
        }

        string[] opened = Names("opened");
        Assert.AreEqual(MachineLibrary.RecentCount + 1, opened.Length);
        Assert.AreEqual($"Saved {MachineLibrary.RecentCount:00}", opened[0]);
        Assert.AreEqual("Quick", opened[^1]);
        Assert.IsFalse(opened.Contains("Saved 00"));

        string[] Names(string list) => [.. Array(library.List([])[list]).Select(entry => Text(entry?["name"]))];
    }

    /// <summary>
    ///  Saving a quick start as a machine moves its folder, with what it holds, into the default data folder, keeping its
    ///  id and so its journal; a file that is no quick start is refused.
    /// </summary>
    [TestMethod]
    public void SaveAsMachineMovesAQuickStart()
    {
        MachineLibrary library = new(Places);
        JsonObject quick = library.Create(new JsonObject
        {
            ["name"] = "Quick",
            ["machine"] = "apple2-iiplus",
            ["recent"] = true,
        });

        string id = Text(quick["id"]);
        Directory.CreateDirectory(Path.Join(library.RecentFolder, id, "Disks"));
        File.WriteAllText(Path.Join(library.RecentFolder, id, "Disks", "blank.dsk"), "disk");

        JsonObject kept = library.Keep(new JsonObject
        {
            ["path"] = (string?)quick["path"],
            ["name"] = "Kept",
        });

        Assert.AreEqual(Path.Join(Machines, "Kept", "Kept.machine.retrocore"), (string?)kept["path"]);
        Assert.AreEqual(id, (string?)kept["id"]);
        Assert.AreEqual("disk", File.ReadAllText(Path.Join(Machines, "Kept", "Disks", "blank.dsk")));
        Assert.IsFalse(Directory.Exists(Path.Join(library.RecentFolder, id)));
        Assert.AreEqual(0, Array(library.List([])["recent"]).Count);

        Assert.ThrowsExactly<ArgumentException>(() => library.Keep(new JsonObject
        {
            ["path"] = (string?)kept["path"],
        }));

    }

    /// <summary>
    ///  A star is kept by the machine's id in the roaming settings, keeping what else they hold; a settings file that is
    ///  not JSON is left alone.
    /// </summary>
    [TestMethod]
    public void StarsAreKeptInTheRoamingSettings()
    {
        RetrocorePlaces places = Places;
        MachineLibrary library = new(places);
        Directory.CreateDirectory(Path.GetDirectoryName(places.Settings) ?? _root);
        File.WriteAllText(places.Settings, """{ "desktop": { "theme": "dark" } }""");
        JsonObject made = library.Create(new JsonObject { ["name"] = "Work", ["machine"] = "apple2-iiplus" });

        library.Star(new JsonObject { ["id"] = (string?)made["id"], ["starred"] = true });
        Assert.IsTrue((bool?)library.List([])["dataFolders"]?[0]?["machines"]?[0]?["starred"]);
        JsonNode? settings = JsonNode.Parse(File.ReadAllText(places.Settings));
        Assert.AreEqual("dark", (string?)settings?["desktop"]?["theme"]);

        library.Star(new JsonObject { ["id"] = (string?)made["id"], ["starred"] = false });
        Assert.IsFalse((bool?)library.List([])["dataFolders"]?[0]?["machines"]?[0]?["starred"]);

        // Machines that are not an object star none, and a star replaces them.
        File.WriteAllText(places.Settings, """{ "machines": 5 }""");
        Assert.IsFalse((bool?)library.List([])["dataFolders"]?[0]?["machines"]?[0]?["starred"]);
        library.Star(new JsonObject { ["id"] = (string?)made["id"], ["starred"] = true });
        Assert.IsTrue((bool?)library.List([])["dataFolders"]?[0]?["machines"]?[0]?["starred"]);

        File.WriteAllText(places.Settings, "not json");
        Assert.ThrowsExactly<InvalidDataException>(() => library.Star(new JsonObject
        {
            ["id"] = (string?)made["id"],
        }));

        Assert.AreEqual("not json", File.ReadAllText(places.Settings));
    }

    /// <summary>
    ///  Given files are listed once, apart from the data folders' and the quick starts'; one that cannot be read says
    ///  why; and a data folder locations.json names that is not there is listed as missing.
    /// </summary>
    [TestMethod]
    public void TheListGivesEachMachineOnce()
    {
        RetrocorePlaces places = Places;
        MachineLibrary library = new(places);
        string inFolder = Text(library.Create(new JsonObject
        {
            ["name"] = "Work",
            ["machine"] = "apple2-iiplus",
        })["path"]);

        string workspace = Path.Join(_root, "Repo");
        string own = Path.Join(workspace, "Boot" + MachineFile.Extension);
        MachineFile.Create("Boot", "apple2-iiplus").Save(own);
        string broken = Path.Join(workspace, "Broken" + MachineFile.Extension);
        File.WriteAllText(broken, "{");
        Locations locations = new();
        locations.DataFolders.Add(new DataFolderLocation(Path.Join(_root, "NAS")));
        Directory.CreateDirectory(places.LocalData);
        locations.Save(places.LocationsFile);

        JsonObject list = library.List(new JsonObject
        {
            ["files"] = new JsonArray(own, inFolder, broken, own),
        });

        JsonArray files = Array(list["files"]);
        Assert.AreEqual(2, files.Count);
        Assert.AreEqual("Boot", (string?)files[0]?["name"]);
        Assert.IsNotNull((string?)files[1]?["problem"]);
        Assert.AreEqual(2, Array(list["dataFolders"]).Count);
        Assert.IsTrue((bool?)list["dataFolders"]?[1]?["missing"]);

        // A default locations.json names that is not there, as a NAS offline, is missing too.
        Locations offline = new();
        offline.DataFolders.Add(new DataFolderLocation(Path.Join(_root, "Offline"), IsDefault: true));
        offline.Save(places.LocationsFile);
        JsonObject withDefault = library.List([]);
        Assert.AreEqual(Path.Join(_root, "Offline"), (string?)withDefault["dataFolders"]?[0]?["path"]);
        Assert.IsTrue((bool?)withDefault["dataFolders"]?[0]?["missing"]);
    }

    /// <summary>
    ///  A machine's name becomes a file name every system takes.
    /// </summary>
    /// <param name="name">The machine's name.</param>
    /// <param name="expected">Its file name.</param>
    [TestMethod]
    [DataRow("Work", "Work")]
    [DataRow("A/B: C?", "A_B_ C_")]
    [DataRow("Trailing. ", "Trailing")]
    [DataRow("Maze ${file} $5 {x}", "Maze $_file} $5 {x}")]
    [DataRow("con", "con_")]
    [DataRow("COM1.disk", "COM1_.disk")]
    [DataRow("lpt²", "lpt²_")]
    [DataRow("COM0", "COM0_")]
    [DataRow("LPT0.x", "LPT0_.x")]
    [DataRow("Console", "Console")]
    [DataRow("...", "Machine")]
    public void NamesBecomeFileNames(string name, string expected) => Assert.AreEqual(expected, MachineLibrary.FileName(name));
}
