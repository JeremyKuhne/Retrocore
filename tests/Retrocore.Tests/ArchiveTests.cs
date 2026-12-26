// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Archive and shared libraries: a machine that saves an archive's disk gets a copy of its own, which it takes from
///  then on when the disk is put in again, and never writes the archive; a shared library's disk is written in place.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class ArchiveTests
{
    // The Disk II drive the disks go in.
    private const string Drive = "disk1";

    private string _root = "";
    private string? _dataBefore;
    private string? _localBefore;

    /// <summary>
    ///  Makes the test's data folder and local data, which the process's places are for the test, and an archive and a
    ///  shared library.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-archive-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Join(_root, "Data", "Software"));
        Directory.CreateDirectory(Path.Join(_root, "Local"));
        Directory.CreateDirectory(Path.Join(Archive, "Quest"));
        Directory.CreateDirectory(Shared);
        File.WriteAllText(Path.Join(Archive, MediaLibrary.FileName), """{ "format": 1, "name": "Games", "archive": true }""");
        Locations locations = new();
        locations.Libraries.Add(new LibraryLocation(Archive, ReadOnly: false, Read: null));
        locations.Libraries.Add(new LibraryLocation(Shared, ReadOnly: false, Read: null));
        locations.Save(Path.Join(_root, "Local", "locations.json"));
        _dataBefore = Environment.GetEnvironmentVariable(RetrocorePlaces.DataFolderVariable);
        _localBefore = Environment.GetEnvironmentVariable(RetrocorePlaces.LocalDataVariable);
        Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, Path.Join(_root, "Data"));
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, Path.Join(_root, "Local"));
    }

    /// <summary>
    ///  Puts the process's places back and removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, _dataBefore);
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, _localBefore);
        foreach (string file in Directory.EnumerateFiles(_root, "*", SearchOption.AllDirectories))
        {
            File.SetAttributes(file, FileAttributes.Normal);
        }

        Directory.Delete(_root, recursive: true);
    }

    private string Archive => Path.Join(_root, "Games");

    private string Shared => Path.Join(_root, "Work disks");

    /// <summary>
    ///  In the desktop app, a quick start's disk from an archive loads unlocked though its file is marked read-only; its
    ///  save makes the machine's own copy and leaves the original; and the original put in again is the copy, in this
    ///  session and the next, after a reset too, unless the original itself is asked for.
    /// </summary>
    [TestMethod]
    public void AQuickStartSavesItsOwnCopy()
    {
        string original = Woz(Path.Join(Archive, "Quest", "side 1.woz"));
        File.SetAttributes(original, FileAttributes.ReadOnly);
        byte[] bytes = File.ReadAllBytes(original);
        DesktopUser user = new(DesktopSettings.Load(Path.Join(_root, "settings.json")), RetrocorePlaces.Current);
        string file;
        string copy;
        using (MachineSession session = new(
            user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, original)))
        {
            Quiet(session);
            file = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
            copy = Path.Join(Path.GetDirectoryName(file), "Disks", "side 1.woz");
            DeviceState loaded = State(session);
            (loaded.Media?.WriteProtected).Should().BeFalse("its changes have somewhere to go");
            (loaded.Archive, loaded.KeepsCopies).Should().Be(("Games", true));

            Change(session);
            JsonObject saved = session.Device(Drive, "save", []) ?? throw new InvalidOperationException("No answer.");
            (saved.String("outcome"), saved.String("copy")).Should().Be(("saved", copy));
            (saved["notes"]?[0]?.GetValue<string>()).Should().Contain("own copy").And.Contain("Games");
            (State(session).Media?.Label, State(session).Media?.Changed).Should().Be((copy, false));
            File.ReadAllBytes(original).Should().Equal(bytes);
            File.ReadAllBytes(copy).Should().NotEqual(bytes);

            // Later saves write the copy.
            Change(session);
            session.Device(Drive, "save", [])?.String("outcome").Should().Be("saved");
            Directory.GetFiles(Path.GetDirectoryName(copy) ?? "").Should().Equal(copy);

            session.Device(Drive, "eject", []);
            Insert(session, original);
            State(session).Media?.Label.Should().Be(copy);
            Insert(session, original, itself: true);
            State(session).Media?.Label.Should().Be(original);

            // The original changed again is another copy, which is then the one put in.
            Change(session);
            string second = Path.Join(Path.GetDirectoryName(file), "Disks", "side 1 2.woz");
            session.Device(Drive, "save", [])?.String("copy").Should().Be(second);
            Insert(session, original);
            State(session).Media?.Label.Should().Be(second);
            File.Delete(second);
            Insert(session, original);
            State(session).Media?.Label.Should().Be(copy, "the newest copy that is there");
            session.TakeOutputNotes().Should().BeEmpty();
        }

        JsonNode? of = MachineFile.Read(file).State?["copies"]?[0]?["of"];
        (of?["library"]?.GetValue<string>(), of?["path"]?.GetValue<string>()).Should().Be(("Games", "Quest/side 1.woz"));
        (MachineFile.Read(file).State?.ToJsonString()).Should().NotContain(
            Path.GetFileName(_root), "its copies are named in its folder and the library");

        using (MachineSession next = new(user.Settings, user.Machines, open: file))
        {
            Quiet(next);
            State(next).Media?.Label.Should().Be(copy);
            Insert(next, original);
            State(next).Media?.Label.Should().Be(copy);
            next.ResetSaved();
            Insert(next, original);
            State(next).Media?.Label.Should().Be(copy, "a reset forgets no saved game");
        }

        // Ten newer quick starts leave it, as its copies are the only ones.
        MachineLibrary machines = new(RetrocorePlaces.Current, _ => false);
        for (int count = 0; count <= MachineLibrary.RecentCount; count++)
        {
            machines.Create(new JsonObject
            {
                ["name"] = $"Start {count}",
                ["machine"] = "apple2-iiplus",
                ["recent"] = true,
            });
        }

        File.Exists(copy).Should().BeTrue();
        File.Exists(file).Should().BeTrue();
    }

    /// <summary>
    ///  Under the debug adapter, a machine file's machine saves an archive's disk as its own copy, named in its file;
    ///  and a launch with no machine file, which has nowhere for one, is refused and offered Save As.
    /// </summary>
    [TestMethod]
    public void ADebugSessionSavesItsOwnCopy()
    {
        string original = Woz(Path.Join(Archive, "Quest", "boot.woz"));
        byte[] bytes = File.ReadAllBytes(original);
        string file = new MachineLibrary(RetrocorePlaces.Current).Create(new JsonObject
        {
            ["name"] = "Quest",
            ["machine"] = "apple2-iie-enhanced",
            ["run"] = new JsonObject { ["kind"] = "disk", ["path"] = original },
        }).String("path") ?? throw new InvalidOperationException("No machine made.");

        string copy = Path.Join(Path.GetDirectoryName(file), "Disks", "boot.woz");
        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
            client.Request("launch", new JsonObject { ["machineFile"] = file, ["stopOnEntry"] = true });
            JsonObject source = Source(client.Request("retro/devices", []));
            (source.String("archive"), source.String("readOnly")).Should().Be(("Games", null));
            client.Request("retro/device", Request("writeProtect", ("writeProtected", true)));
            client.Request("retro/device", Request("save")).String("outcome").Should().Be("saved");
            JsonObject back = client.Request("retro/device", Request("insert", ("path", original)));
            Source(back).String("path").Should().Be(copy);
            client.Request("disconnect", []);
        }

        File.ReadAllBytes(original).Should().Equal(bytes);
        JsonObject state = MachineFile.Read(file).State ?? throw new InvalidOperationException("No state.");
        (state["media"]?[Drive]?["path"]?.GetValue<string>()).Should().Be("Disks/boot.woz");
        (state["copies"]?[0]?["path"]?.GetValue<string>()).Should().Be("Disks/boot.woz");

        // Off, as the Drives view changes it: the copy is put in again, and the original only when asked for.
        JsonObject configuration = new() { ["machineFile"] = file };
        JsonObject off = OffMachine.Change(new JsonObject
        {
            ["configuration"] = configuration.DeepClone(),
            ["request"] = "device",
            ["arguments"] = Request("insert", ("path", original), ("original", true)),
        });

        Source(off).String("path").Should().Be(original);
        off = OffMachine.Change(new JsonObject
        {
            ["configuration"] = configuration.DeepClone(),
            ["request"] = "device",
            ["arguments"] = Request("insert", ("path", original)),
        });

        Source(off).String("path").Should().Be(copy);

        using DapTestClient plain = new();
        plain.Request("initialize", []);
        plain.Request("launch", new JsonObject { ["machine"] = "apple2", ["diskImage"] = original });
        Source(plain.Request("retro/devices", [])).String("readOnly").Should().Be("archive");
        plain.Request("retro/device", Request("writeProtect", ("writeProtected", true)));
        JsonObject refused = plain.Request("retro/device", Request("save"));
        (refused.String("outcome"), refused.String("reason")).Should().Be(("readOnly", "archive"));
        plain.Request("disconnect", []);
        File.ReadAllBytes(original).Should().Equal(bytes);
    }

    /// <summary>
    ///  Checking out copies the drives' disks into the machine's folder, an archive's and a shared library's; the
    ///  archive's put in again is the copy, while the shared library's is the one its machines share, and is saved in
    ///  place.
    /// </summary>
    [TestMethod]
    public void CheckingOutMakesTheCopiesAtOnce()
    {
        string original = Woz(Path.Join(Archive, "quest.woz"));
        string shared = Woz(Path.Join(Shared, "work.woz"));
        byte[] before = File.ReadAllBytes(shared);
        DesktopUser user = new(DesktopSettings.Load(Path.Join(_root, "settings.json")), RetrocorePlaces.Current);
        using MachineSession session = new(
            user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, original));

        Quiet(session);
        string folder = Path.Join(Path.GetDirectoryName(session.MachineFile), "Disks");
        session.BringMedia().Should().BeEmpty();
        State(session).Media?.Label.Should().Be(Path.Join(folder, "quest.woz"));
        Insert(session, shared);
        session.BringMedia().Should().BeEmpty();
        State(session).Media?.Label.Should().Be(Path.Join(folder, "work.woz"));

        Insert(session, original);
        State(session).Media?.Label.Should().Be(Path.Join(folder, "quest.woz"));
        Insert(session, shared);
        State(session).Media?.Label.Should().Be(shared);
        Change(session);
        JsonObject saved = session.Device(Drive, "save", []) ?? throw new InvalidOperationException("No answer.");
        (saved.String("outcome"), saved.String("copy")).Should().Be(("saved", null));
        File.ReadAllBytes(shared).Should().NotEqual(before);
    }

    /// <summary>
    ///  A machine makes no recording, blank disk or Save As in an archive, and serves no folder of one; an archive whose
    ///  name another library has, or whose items cannot be understood, is still one; and an archive in a shared library
    ///  is one, as a shared library in an archive is shared.
    /// </summary>
    [TestMethod]
    public void NothingOfAMachinesGoesIntoAnArchive()
    {
        string inside = Path.Join(Archive, "new.woz");
        Action record = () => MediaLibraries.RefuseNew(inside, "record somewhere else");
        record.Should().Throw<ArgumentException>().WithMessage("*Games, an archive*record somewhere else*");
        MediaLibraries.RefuseNew(Path.Join(Shared, "new.woz"), "record somewhere else");

        Directory.CreateDirectory(Path.Join(Archive, "Mine"));
        Directory.CreateDirectory(Path.Join(Shared, "Old"));
        File.WriteAllText(Path.Join(Archive, "Mine", MediaLibrary.FileName), """{ "format": 1, "name": "Mine" }""");
        File.WriteAllText(Path.Join(Shared, "Old", MediaLibrary.FileName), """{ "format": 1, "name": "games", "archive": true, "items": [] }""");
        Locations locations = new();
        locations.Libraries.Add(new LibraryLocation(Archive, ReadOnly: false, Read: null));
        locations.Libraries.Add(new LibraryLocation(Shared, ReadOnly: false, Read: null));
        locations.Libraries.Add(new LibraryLocation(Path.Join(Archive, "Mine"), ReadOnly: false, Read: null));
        locations.Libraries.Add(new LibraryLocation(Path.Join(Shared, "Old"), ReadOnly: false, Read: null));
        locations.Save(RetrocorePlaces.Current.LocationsFile);

        MediaLibraries.ArchiveOf(inside)?.Name.Should().Be("Games");
        MediaLibraries.ArchiveOf(Path.Join(Archive, "Mine", "a.woz")).Should().BeNull();
        MediaLibraries.ArchiveOf(Path.Join(Shared, "a.woz")).Should().BeNull();
        MediaLibraries.ArchiveOf(Path.Join(Shared, "Old", "a.woz"))?.Name.Should().Be("games", "it is an archive though its name is taken");
        MediaLibraries.List([])["libraries"]?.AsArray()
            .Select(library => (library.String("name"), library.Bool("archive")))
            .Should().Equal(("Software", false), ("Games", true), ("Work disks", false), ("Mine", false));
    }

    private static void Quiet(MachineSession session)
    {
        session.Host.SoundOn = false;
        session.Changed += (_, _) => session.Host.SoundOn = false;
    }

    private static DeviceState State(MachineSession session) =>
        session.Host.DeviceStates().FirstOrDefault(device => device.Id == Drive) ?? throw new InvalidOperationException("No first drive.");

    // A WOZ keeps its lock, so turning it is a change to save.
    private static void Change(MachineSession session)
    {
        bool locked = State(session).Media?.WriteProtected == true;
        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = !locked });
        (State(session).Media?.Changed).Should().BeTrue();
    }

    private static void Insert(MachineSession session, string path, bool itself = false)
    {
        JsonObject args = new() { ["path"] = path };
        if (itself) { args["original"] = true; }
        session.Device(Drive, "insert", args);
    }

    private static JsonObject Request(string action, params (string Key, JsonNode? Value)[] args)
    {
        JsonObject request = new() { ["id"] = Drive, ["action"] = action };
        foreach ((string key, JsonNode? value) in args) { request[key] = value; }
        return request;
    }

    private static JsonObject Source(JsonObject devices) =>
        (devices["devices"] as JsonArray ?? []).OfType<JsonObject>().First(device => device.String("id") == Drive)["media"]?["source"] as JsonObject
            ?? throw new InvalidOperationException("The drive is empty.");

    private static string Woz(string path)
    {
        byte[] bytes = new byte[35 * 16 * 256];
        new Random(path.Length).NextBytes(bytes);
        WozDisk disk = DiskIIImage.Load(bytes, "dsk").Disk;
        disk.IsWriteProtected = false;
        File.WriteAllBytes(path, disk.Export());
        return path;
    }
}
