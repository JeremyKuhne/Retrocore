// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Tpdd;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop on machine files: a machine made in VS Code opens and runs in the app with its unsaved media, and
///  the reverse, through the shared Hosting code; a machine saved to a folder brings its disks along, wherever the
///  folder is copied; the app's machines are recent quick starts, and its settings are written into the machine's file.
/// </summary>
[TestClass]
public sealed class DesktopMachineFileTests
{
    private static string s_root = "";

    // The Disk II drive the WOZ is in.
    private const string Drive = "disk1";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-desktop-files-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Showing the same machine at startup does not rewrite identical session state.
    /// </summary>
    [TestMethod]
    public void ReopeningTheShownMachineLeavesSessionWriteTimeAlone()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using (MachineSession first = new(user.Settings, user.Machines))
        {
            first.MachineFile.Should().NotBeNull();
        }

        string state = DesktopMachines.FileFor(user.Places);
        File.SetLastWriteTimeUtc(state, new DateTime(2000, 1, 1, 0, 0, 0, DateTimeKind.Utc));
        DateTime lastWrite = File.GetLastWriteTimeUtc(state);

        using MachineSession reopened = new(user.Settings, user.Machines);
        reopened.TakeOutputNotes().Should().BeEmpty();
        File.GetLastWriteTimeUtc(state).Should().Be(lastWrite);
    }

    /// <summary>
    ///  A machine made in VS Code, in a data folder, whose debug session changed its disk and ended, opens in the app
    ///  with the disk in its drive, changed, and runs with it; stopped, its unsaved media stay in its recovery journal.
    /// </summary>
    [TestMethod]
    public void AMachineMadeInVsCodeRunsInTheDesktopWithItsUnsavedMedia()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string woz = Woz("vscode.woz");
        string path = DataFolderMachine(user, "Work", woz);

        // VS Code's debug session of the machine file: the disk is locked, a change to its image, and the session ends.
        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
            client.Request("launch", new JsonObject { ["machineFile"] = path, ["stopOnEntry"] = true });
            JsonObject protect = [];
            protect["id"] = Drive;
            protect["action"] = "writeProtect";
            protect["writeProtected"] = true;
            client.Request("retro/device", protect);
            client.Request("disconnect", []);
        }

        using (MachineSession session = Open(user, path))
        {
            session.MachineFile.Should().Be(path);
            session.Name.Should().Be("Work");
            DeviceState off = State(session);
            off.Kept.Should().BeTrue("the debug session's journal kept the disk, under the file's id");
            Media(off).Changed.Should().BeTrue();
            Media(off).WriteProtected.Should().BeTrue();

            session.Start();
            Media(State(session)).WriteProtected.Should().BeTrue("the machine runs with the disk as VS Code left it");
            session.Stop();
            session.TakeOutputNotes().Should().BeEmpty();
        }

        Directory.Exists(Path.Join(Path.GetDirectoryName(path), "Unsaved")).Should().BeFalse("unsaved media stay in local data");
        string journal = Path.Join(RecoveryJournal.Root, MachineFile.Read(path).Id, "journal.json");
        (Read(journal)["disks"] as JsonArray ?? []).Select(disk => disk?["drive"]?.GetValue<string>()).Should().Equal(Drive);
        user.Machines.MachineFile.Should().Be(path, "the app shows the machine it opened the next time it starts");
    }

    /// <summary>
    ///  A machine the app started, a recent quick start, whose disk it changed and stopped, launches in VS Code's debug
    ///  host from its file with the disk changed.
    /// </summary>
    [TestMethod]
    public void AMachineMadeInTheDesktopRunsInVsCodeWithItsUnsavedMedia()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string woz = Woz("desktop.woz");
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        configuration["diskImage"] = woz;
        string path;
        using (MachineSession session = new(user.Settings, user.Machines, named: configuration))
        {
            Quiet(session);
            path = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
            Path.GetDirectoryName(Path.GetDirectoryName(path)).Should().Be(new MachineLibrary(user.Places).RecentFolder, "the app's machine is a recent quick start");
            MachineFile file = MachineFile.Read(path);
            file.Machine.Should().Be("apple2-iie-enhanced");
            (file.Run?.Kind).Should().Be("disk");
            (file.Run?.Path).Should().Be(woz);

            session.Start();
            session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
            session.Stop();
        }

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject { ["machineFile"] = path, ["stopOnEntry"] = true });
        JsonObject media = Device(client.Request("retro/devices", []), Drive)["media"] as JsonObject ?? [];
        media.Bool("changed").Should().BeTrue("the debug host has the disk the app's journal kept: " + media.ToJsonString());
        media.Bool("writeProtected").Should().BeTrue();
        client.Request("disconnect", []);
    }

    /// <summary>
    ///  A Model 100 or Tandy 102 Start Machine disk is persisted as the machine file's run, not as a TPDD option,
    ///  and mounts when the quick start is opened.
    /// </summary>
    /// <param name="id">The catalog machine.</param>
    /// <param name="model">The disk's drive model.</param>
    /// <param name="extension">Its image's extension.</param>
    [TestMethod]
    [DataRow("trs80-model100", TpddModel.Tpdd1, "pdd1")]
    [DataRow("tandy102", TpddModel.Tpdd2, "pdd2")]
    public void APortableDiskStartIsKeptAsTheMachineFileRun(string id, TpddModel model, string extension)
    {
        DesktopUser user = DesktopUser.In(s_root);
        string image = Path.Join(s_root, $"portable-{Guid.NewGuid():N}.{extension}");
        File.WriteAllBytes(image, TpddDisk.Create(model).ToImage());
        CatalogMachine machine = MachineCatalog.ById(id) ?? throw new InvalidOperationException($"No machine {id}.");
        JsonObject configuration = MachineCatalog.Configuration(machine, StartKind.Disk, image);
        configuration["roms"] = "sdk";

        using MachineSession session = new(user.Settings, user.Machines, named: configuration);
        Quiet(session);
        string path = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        MachineFile file = MachineFile.Read(path);
        file.Machine.Should().Be(id);
        file.Run.Should().Be(new MachineRun("disk", image));
        JsonObject options = file.Options ?? throw new InvalidOperationException("No machine options.");
        options.ContainsKey("tpdd").Should().BeFalse();
        ((string?)options["roms"]).Should().Be("sdk");
        DeviceState tpdd = session.Host.DeviceStates().Single(device => device.Id == "tpdd");
        MediaState media = Media(tpdd);
        media.Label.Should().Be(image);
        media.Format.Should().Be(extension.ToUpperInvariant());
    }

    /// <summary>
    ///  A setting changed while the machine is off, a card added and a disk put in are written into its machine file,
    ///  keeping its id;
    ///  the app sets the machine up from the file the next time.
    /// </summary>
    [TestMethod]
    public void TheMachineFileKeepsTheSettingsAndMediaChanged()
    {
        DesktopUser user = DesktopUser.In(s_root);
        JsonObject plus = MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus"));
        CatalogMachine catalog = MachineCatalog.Find(plus) ?? throw new InvalidOperationException("No catalog machine.");
        MachineChoice choice = catalog.Choices.First(candidate => candidate.Option == "ramKilobytes");
        object value = choice.Values.First(candidate => !Equals(candidate.Value, choice.Default)).Value;
        string woz = Woz("kept.woz");
        string path;
        string id;
        using (MachineSession session = new(user.Settings, user.Machines, named: plus))
        {
            Quiet(session);
            path = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
            id = MachineFile.Read(path).Id;
            session.SetSetting(choice, value);
            session.Hardware("slot6", new JsonObject { ["action"] = "addDiskII", ["sectors"] = 16 });
            session.Device(Drive, "insert", new JsonObject { ["path"] = woz });
        }

        MachineFile file = MachineFile.Read(path);
        file.Id.Should().Be(id);
        JsonNode.DeepEquals(file.Options?[choice.Option], MachineCatalog.Node(value)).Should().BeTrue(file.ToText());
        (file.State?["cards"]?["6"]?.GetValue<string>()).Should().Be("diskII16", file.ToText());
        (file.State?["media"]?[Drive]?["path"]?.GetValue<string>()).Should().Be(woz, file.ToText());

        using MachineSession again = new(user.Settings, user.Machines);
        Quiet(again);
        again.MachineFile.Should().Be(path);
        MachineCatalog.Value(choice, again.Configuration).Should().Be(value);
        (Media(State(again)).Label ?? "").Should().Contain(Path.GetFileName(woz));
    }

    /// <summary>
    ///  A 128 with a double-sided disk put in a drive after it started (as one put in while it ran stays) keeps its
    ///  1571: a 1541 would read one side, so the setting is refused rather than the disk dropped for the one the
    ///  machine started with.
    /// </summary>
    [TestMethod]
    public void ADoubleSidedDiskPutInKeepsThe1571()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string single = Path.Join(s_root, $"single-{Guid.NewGuid():N}.d64");
        File.WriteAllBytes(single, new byte[D64Format.Size]);
        string doubleSided = Path.Join(s_root, $"double-{Guid.NewGuid():N}.d71");
        File.WriteAllBytes(doubleSided, new byte[D71Format.Size]);
        CatalogMachine machine = MachineCatalog.ById("c128") ?? throw new InvalidOperationException("No 128.");
        JsonObject configuration = MachineCatalog.Configuration(machine, StartKind.Disk, single);
        configuration["roms"] = "sdk";
        MachineChoice drives = machine.Choices.First(choice => choice.Option == "diskModel");

        using MachineSession session = new(user.Settings, user.Machines, named: configuration);
        Quiet(session);
        session.Device("disk8", "insert", new JsonObject { ["path"] = doubleSided });

        Action change = () => session.SetSetting(drives, "1541");
        change.Should().Throw<InvalidOperationException>()
            .WithMessage("* has a double-sided disk in a drive, so it keeps its 1571.");

        Media(session.Host.DeviceStates().Single(device => device.Id == "disk8")).Label.Should().Be(doubleSided);

        // With the single-sided disk back in, the 1541 is taken.
        session.Device("disk8", "insert", new JsonObject { ["path"] = single });
        session.SetSetting(drives, "1541");
        ((string?)session.Configuration["diskModel"]).Should().Be("1541");
        Media(session.Host.DeviceStates().Single(device => device.Id == "disk8")).Label.Should().Be(single);
    }

    /// <summary>
    ///  A machine's changed ROMs, one of them a file, are saved as a set that its machine file keeps, and a machine whose
    ///  set was deleted is there to be given another.
    /// </summary>
    [TestMethod]
    public void ChangedRomsAreSavedAsASet()
    {
        DesktopUser user = DesktopUser.In(Path.Join(s_root, $"sets-{Guid.NewGuid():N}"));
        string rom = Path.Join(s_root, $"changed-{Guid.NewGuid():N}.bin");
        File.WriteAllBytes(rom, [.. Enumerable.Repeat((byte)0xEA, 8192)]);
        string sets;
        using (MachineSession session = new(user.Settings, user.Machines))
        {
            Quiet(session);
            sets = session.RomSetsPath ?? "";
            session.SetRoms("chips", $"{session.Host.Roms[0].Key}/ef", new JsonObject { ["file"] = rom });
            session.SaveRomSet(session.Host.Roms[0], "Mine", "All NOPs");
            session.RomPlaces.Should().Contain(place => place.Path == rom, "the set finds the file by its hash");
            session.MachinesWith(session.Host.Roms[0].Set).Should().BeEmpty("only other machines are named");
        }

        using (MachineSession session = new(user.Settings, user.Machines))
        {
            Quiet(session);
            RomSelection roms = session.Host.Roms[0];
            roms.Set.Name.Should().Be("Mine");
            roms.Chips.Should().OnlyContain(chip => !chip.IsOverride && !chip.IsMissing);
            roms.Read("ef").Should().OnlyContain(value => value == 0xEA);
        }

        File.Delete(sets);
        using (MachineSession session = new(user.Settings, user.Machines))
        {
            Quiet(session);
            session.Host.MissingRoms.Should().Contain("isn't in your ROM library");
            session.SetRoms("sets", session.Host.Roms[0].Key, value: null);
            session.Host.MissingRoms.Should().BeNull();
        }
    }

    /// <summary>
    ///  Two different files of one name, saved as a set, stay two ROMs.
    /// </summary>
    [TestMethod]
    public void FilesOfOneNameAreSavedApart()
    {
        DesktopUser user = DesktopUser.In(Path.Join(s_root, $"sets-{Guid.NewGuid():N}"));
        using MachineSession session = new(user.Settings, user.Machines);
        Quiet(session);
        foreach ((string socket, byte value) in ((string, byte)[])[("cd", 0x11), ("ef", 0x22)])
        {
            string folder = Directory.CreateDirectory(Path.Join(s_root, $"rom-{Guid.NewGuid():N}")).FullName;
            string rom = Path.Join(folder, "rom.bin");
            File.WriteAllBytes(rom, [.. Enumerable.Repeat(value, 8192)]);
            session.SetRoms("chips", $"{session.Host.Roms[0].Key}/{socket}", new JsonObject { ["file"] = rom });
        }

        session.SaveRomSet(session.Host.Roms[0], "Two", description: null);
        session.Host.Roms[0].Read("cd").Should().OnlyContain(value => value == 0x11);
        session.Host.Roms[0].Read("ef").Should().OnlyContain(value => value == 0x22);
    }

    /// <summary>
    ///  A choice for the cards in any slot, as a machine file can have, can be changed for the one there is.
    /// </summary>
    [TestMethod]
    public void AChoiceForAnySlotCanBeUndone()
    {
        DesktopUser user = DesktopUser.In(Path.Join(s_root, $"slots-{Guid.NewGuid():N}"));
        using MachineSession session = new(user.Settings, user.Machines);
        Quiet(session);
        RomSelection Disk() => session.Host.Roms.Single(roms => roms.Hardware.Id == "disk2");
        session.Hardware("slot6", new JsonObject { ["action"] = "addDiskII" });
        session.SetRoms("sets", "disk2", "disk2-13");
        session.SetRoms("chips", "disk2/p6", "341-0028");
        Disk().Set.Id.Should().Be("disk2-13");
        session.SetRoms("chips", $"{Disk().Key}/p6", value: null);
        Disk().Chips.Should().OnlyContain(chip => !chip.IsOverride);
        session.SetRoms("sets", Disk().Key, value: null);
        Disk().Set.Id.Should().Be(Disk().Usual);
    }

    /// <summary>
    ///  Places ROMs come from that were changed elsewhere are used, and a file of them that can't be read is left alone and
    ///  doesn't keep the rest from being saved.
    /// </summary>
    [TestMethod]
    public void PlacesChangedElsewhereAreKept()
    {
        DesktopUser user = DesktopUser.In(Path.Join(s_root, $"places-{Guid.NewGuid():N}"));
        string first = Path.Join(s_root, "first"), second = Path.Join(s_root, "second");
        using (MachineSession session = new(user.Settings, user.Machines))
        {
            Quiet(session);
            Locations locations = Locations.Load(user.Places.LocationsFile);
            locations.RomPlaces.Insert(0, new(first));
            locations.Save(user.Places.LocationsFile);
            session.AddRomPlace(second);
            Locations.Load(user.Places.LocationsFile).RomPlaces.Select(place => place.Path).Should().Equal(first, second, null);

            // One that is switched off is switched on.
            session.SwitchRomPlace(second, on: false);
            session.AddRomPlace(second);
            Locations.Load(user.Places.LocationsFile).RomPlaces.Should().Equal(new RomPlace(first), new RomPlace(second), new RomPlace(Path: null));
        }

        File.WriteAllText(user.Places.LocationsFile, "{");
        File.Delete(DesktopMachines.FileFor(user.Places));
        DesktopMachines machines = user.Machines;
        machines.AddRecentImage(first);
        machines.RomPlaces.Insert(0, new(second));
        machines.Save(user.Machines).Should().BeFalse("the places can't be written");
        File.ReadAllText(user.Places.LocationsFile).Should().Be("{");
        user.Machines.RecentImages.Should().Equal(first);
    }

    /// <summary>
    ///  The folders of ROM files move up and down the order they are looked in, and stop at either end.
    /// </summary>
    [TestMethod]
    public void RomFoldersAreReordered()
    {
        DesktopUser user = DesktopUser.In(Path.Join(s_root, $"roms-{Guid.NewGuid():N}"));
        string a = Path.Join(s_root, "a");
        string b = Path.Join(s_root, "b");
        string c = Path.Join(s_root, "c");
        DesktopMachines machines = user.Machines;
        machines.RomPlaces.InsertRange(0, [new(a), new(b), new(c)]);
        using MachineSession session = new(user.Settings, machines);
        Quiet(session);
        session.MoveRomFolder(c, by: -1);
        session.RomFolders.Should().Equal(a, c, b);
        session.MoveRomFolder(a, by: -1);
        session.MoveRomFolder(b, by: 1);
        session.RomFolders.Should().Equal(a, c, b);
        session.MoveRomFolder(a, by: 1);
        session.RomFolders.Should().Equal(c, a, b);
        user.Machines.RomFolders.Should().Equal([c, a, b], "the order is kept");
    }

    /// <summary>
    ///  The machine the app kept in <c>settings.json</c> before machine files is not read: the app starts with a new quick
    ///  start, and its settings no longer hold the old keys once written.
    /// </summary>
    [TestMethod]
    public void TheOldDesktopKeysAreNotRead()
    {
        string root = Path.Join(s_root, $"old-{Guid.NewGuid():N}");
        DesktopUser blank = DesktopUser.In(root);
        Directory.CreateDirectory(Path.GetDirectoryName(blank.Places.Settings) ?? root);
        File.WriteAllText(blank.Places.Settings, """
            {
              "desktop": {
                "theme": "dark",
                "machine": { "name": "Old", "machine": "apple2", "model": "iiplus" },
                "recoveryId": "desktop-0123456789abcdef0123456789abcdef",
                "setAside": [ { "recoveryId": "desktop-fedcba9876543210fedcba9876543210", "machine": { "machine": "apple2" } } ]
              }
            }
            """);

        DesktopUser user = blank with { Settings = DesktopSettings.Load(blank.Places.Settings) };
        user.Settings.ThemeName.Should().Be("dark");
        using (MachineSession session = new(user.Settings, user.Machines))
        {
            Quiet(session);
            session.Name.Should().Be("Apple IIe (enhanced)", "the old machine is not carried over");
            MachineFile.Read(session.MachineFile ?? "").Id.Should().NotStartWith("desktop-");
            session.SetAside.Should().BeEmpty();
        }

        user.Settings.Save().Should().BeTrue();
        JsonObject desktop = Read(user.Places.Settings)["desktop"] as JsonObject ?? [];
        desktop.ContainsKey("machine").Should().BeFalse();
        desktop.ContainsKey("recoveryId").Should().BeFalse();
        desktop.ContainsKey("setAside").Should().BeFalse();
    }

    /// <summary>
    ///  The monitor picked for a machine stays as it starts and stops, and another machine starts on its own, which is
    ///  said as it takes the other's place.
    /// </summary>
    [TestMethod]
    public void AnotherMachineStartsOnItsOwnMonitor()
    {
        DesktopUser user = DesktopUser.In(s_root);
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        using MachineSession session = new(user.Settings, user.Machines, named: configuration);
        Quiet(session);
        string first = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        int switched = 0;
        session.Switched += (_, _) => switched++;
        string own = session.Host.Screen;
        string picked = session.Host.Screens.First(screen => screen != own);
        session.Host.Screen = picked;
        session.Start();
        session.Stop();
        session.Host.Screen.Should().Be(picked, "the same machine keeps the monitor picked for it");
        switched.Should().Be(0);

        session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines[0]));
        session.Host.Screen.Should().Be(own, "another machine starts on its own monitor");
        switched.Should().Be(1);

        session.Host.Screen = picked;
        session.Show(first);
        session.Host.Screen.Should().Be(own);
        switched.Should().Be(2);

        session.Host.Screen = picked;
        session.SaveAsMachine(first, "Monitor");
        session.Host.Screen.Should().Be(picked, "a machine saved is the same one");
        switched.Should().Be(2);
    }

    /// <summary>
    ///  Save as Machine... on the quick start shown moves it, with its journal's changed disk, into the default data
    ///  folder, where it is shown from, listed and copied beside its file; it keeps its id.
    /// </summary>
    [TestMethod]
    public void SaveAsMachineKeepsTheQuickStartShown()
    {
        DesktopUser user = DesktopUser.In(s_root);
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        configuration["diskImage"] = Woz("saved.woz");
        using MachineSession session = new(user.Settings, user.Machines, named: configuration);
        Quiet(session);
        string quick = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        string id = MachineFile.Read(quick).Id;
        session.Start();
        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
        session.Invoking(running => running.SaveAsMachine(quick, "Kept")).Should().Throw<InvalidOperationException>("a running machine's file is not moved");
        session.Stop();

        string moved = session.SaveAsMachine(quick, "Kept");
        File.Exists(quick).Should().BeFalse();
        session.MachineFile.Should().Be(moved);
        session.IsQuickStart(moved).Should().BeFalse();
        Path.GetFileName(Path.GetDirectoryName(Path.GetDirectoryName(moved))).Should().Be("Machines", "it is in the default data folder's Machines folder");
        MachineFile.Read(moved).Id.Should().Be(id);
        session.Name.Should().Be("Kept");
        Media(State(session)).WriteProtected.Should().BeTrue("the machine keeps its changed disk");
        user.Machines.MachineFile.Should().Be(moved, "the app shows it the next time");

        JsonObject list = session.ListMachines();
        (list["recent"] as JsonArray ?? []).Should().BeEmpty();
        (list["dataFolders"] as JsonArray ?? []).OfType<JsonObject>().SelectMany(folder => folder["machines"] as JsonArray ?? [])
            .Select(entry => entry?["path"]?.GetValue<string>()).Should().Contain(moved);
    }

    /// <summary>
    ///  The machine shown is saved in the location picked, renamed and moved to another, each time off, and shown from where
    ///  it is then, with its changed disk.
    /// </summary>
    [TestMethod]
    public void TheMachineShownIsRenamedAndMoved()
    {
        DesktopUser user = DesktopUser.In(s_root);
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        configuration["diskImage"] = Woz("renamed.woz");
        using MachineSession session = new(user.Settings, user.Machines, named: configuration);
        Quiet(session);
        string quick = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        string id = MachineFile.Read(quick).Id;
        session.Start();
        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
        session.Stop();

        string first = Path.Join(s_root, $"First {id}");
        string second = Path.Join(s_root, $"Second {id}");
        WhileChanged(Path.Join(Path.GetDirectoryName(quick), "Disks", "own.dsk"), () =>
            session.Invoking(changed => changed.SaveAsMachine(quick, "Kept", first)).Should().Throw<IOException>().WithMessage("own.dsk has changes*"));

        string saved = session.SaveAsMachine(quick, "Kept", first);
        saved.Should().Be(Path.Join(first, "Machines", "Kept", "Kept" + MachineFile.Extension));

        string disk = Path.Join(first, "Machines", "Kept", "Disks", "own.dsk");
        session.AddRecentImage(disk);

        session.Start();
        session.Invoking(running => running.RenameMachine(saved, "Other")).Should().Throw<InvalidOperationException>();
        session.Invoking(running => running.MoveMachine(saved, "Kept", second)).Should().Throw<InvalidOperationException>();
        session.Stop();

        WhileChanged(disk, () =>
        {
            session.Invoking(changed => changed.MoveMachine(saved, "Kept", second)).Should().Throw<IOException>().WithMessage("own.dsk has changes*");
            session.Invoking(changed => changed.DeleteMachine(saved)).Should().Throw<IOException>().WithMessage("own.dsk has changes*");
        });

        string renamed = session.RenameMachine(saved, "Other");
        renamed.Should().Be(Path.Join(first, "Machines", "Other", "Other" + MachineFile.Extension));
        session.Name.Should().Be("Other");

        string moved = session.MoveMachine(renamed, "Other", second);
        moved.Should().Be(Path.Join(second, "Machines", "Other", "Other" + MachineFile.Extension));
        File.Exists(renamed).Should().BeFalse();
        string now = Path.Join(second, "Machines", "Other", "Disks", "own.dsk");
        user.Machines.RecentImages.Should().Contain(now).And.NotContain(disk);
        session.MachineFile.Should().Be(moved);
        user.Machines.MachineFile.Should().Be(moved, "the app shows it the next time");
        MachineFile.Read(moved).Id.Should().Be(id);
        Media(State(session)).WriteProtected.Should().BeTrue("the machine keeps its changed disk");
    }

    // Does something while a disk that it makes has changes that the image explorer has not saved.
    private static void WhileChanged(string disk, Action act)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(disk) ?? s_root);
        File.WriteAllBytes(disk, new byte[143360]);
        ImageEdit edit = ImageEdits.For(MediaImage.Open(disk));
        edit.Apply("Test", [1, .. new byte[143359]]);
        try
        {
            act();
        }
        finally
        {
            ImageEdits.Undo(edit);
        }
    }

    /// <summary>
    ///  The images of a folder that moved are where they are now, in the drives that held them last too, and others stay.
    /// </summary>
    [TestMethod]
    public void ImagesMoveWithTheirFolder()
    {
        DesktopMachines machines = DesktopUser.In(s_root).Machines;
        string from = Path.Join(s_root, "Work");
        string to = Path.Join(s_root, "Office");
        string beside = Path.Join(s_root, "Workshop", "other.dsk");
        machines.AddRecentImage(beside);
        machines.AddRecentImage(Path.Join(from, "Disks", "own.dsk"));
        machines.LastMedia.Remember("id", "drive1", Path.Join(from, "Disks", "own.dsk"));
        machines.LastMedia.Remember("id", "drive2", beside);

        machines.MoveImages(from, to);
        string now = Path.Join(to, "Disks", "own.dsk");
        machines.RecentImages.Should().Equal(now, beside);
        machines.LastMedia.Find("id", "drive1").Should().Be(now);
        machines.LastMedia.Find("id", "drive2").Should().Be(beside);
    }

    /// <summary>
    ///  Save as Machine... on a quick start set aside moves it, and the app offers it from where it is now.
    /// </summary>
    [TestMethod]
    public void SaveAsMachineKeepsAQuickStartSetAside()
    {
        DesktopUser user = DesktopUser.In(s_root);
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        configuration["diskImage"] = Woz("aside.woz");
        using MachineSession session = new(user.Settings, user.Machines, named: configuration);
        Quiet(session);
        string quick = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        session.Start();
        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
        session.Stop();
        session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus")));
        session.SetAside.Should().ContainSingle();

        string moved = session.SaveAsMachine(quick, "Aside");
        File.Exists(quick).Should().BeFalse();
        user.Machines.SetAside.Should().Equal(moved);
        string id = session.SetAside.Should().ContainSingle().Subject["id"]?.GetValue<string>() ?? "";
        session.ShowSetAside(id);
        session.MachineFile.Should().Be(moved);
        Media(State(session)).WriteProtected.Should().BeTrue();
    }

    /// <summary>
    ///  A quick start whose recovery journal another process has is not moved, as its journal would move with it.
    /// </summary>
    [TestMethod]
    public void SaveAsMachineLeavesAMachineAnotherProcessRuns()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string quick;
        using (MachineSession first = new(user.Settings, user.Machines))
        {
            Quiet(first);
            quick = first.MachineFile ?? throw new InvalidOperationException("No machine file.");
        }

        RecoveryJournal other = RecoveryJournal.Open(MachineFile.Read(quick).Id, [], "Another process")
            ?? throw new InvalidOperationException("The journal was not opened.");

        try
        {
            using MachineSession session = new(user.Settings, user.Machines, open: quick);
            Quiet(session);
            session.MachineFile.Should().Be(quick);
            session.Host.HasJournal.Should().BeFalse();
            session.Invoking(shown => shown.SaveAsMachine(quick, "Taken")).Should().Throw<IOException>();
            File.Exists(quick).Should().BeTrue();
            session.MachineFile.Should().Be(quick);
        }
        finally
        {
            other.Release();
        }
    }

    /// <summary>
    ///  A <c>.retrocore</c> file that is not a machine file, as a library's <c>library.retrocore</c>, which the file
    ///  association opens too, is not opened: the app says so and shows the machine it would have.
    /// </summary>
    [TestMethod]
    public void ALibraryFileIsNotOpenedAsAMachine()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string library = Path.Join(s_root, $"library-{Guid.NewGuid():N}", "library.retrocore");
        Directory.CreateDirectory(Path.GetDirectoryName(library) ?? s_root);
        File.WriteAllText(library, "{}");
        using MachineSession session = Open(user, library);
        session.MachineFile.Should().NotBe(library);
        session.TakeOutputNotes().Should().Contain(note => note.Contains("is not a machine file", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A running machine left for another machine file is kept in its file as it was, with what changed since the app
    ///  last wrote it, as a disk the machine was given without the app's own actions.
    /// </summary>
    [TestMethod]
    public void ShowingAnotherMachineKeepsTheRunningOne()
    {
        DesktopUser user = DesktopUser.In(s_root);
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        configuration["diskImage"] = Woz("left.woz");
        string other = DataFolderMachine(user, "Other", Woz("other.woz"));
        string second = Woz("second.woz");
        using MachineSession session = new(user.Settings, user.Machines, named: configuration);
        Quiet(session);
        string quick = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        session.Start();
        session.Host.DeviceAction(Drive, "insert", new JsonObject { ["path"] = second });
        session.Show(other);
        session.MachineFile.Should().Be(other);
        MachineFile file = MachineFile.Read(quick);
        (file.State?["media"]?[Drive]?["path"]?.GetValue<string>()).Should().Be(second, file.ToText());
    }

    /// <summary>
    ///  A star, given by the machine's id, is kept in the roaming settings, and the list shows it.
    /// </summary>
    [TestMethod]
    public void AStarIsListed()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = new(user.Settings, user.Machines);
        Quiet(session);
        string id = session.Id ?? throw new InvalidOperationException("No id.");
        session.Star(id, starred: true);
        SharedSettings.Starred(user.Places.Settings).Should().Contain(id);
        (session.ListMachines()["recent"] as JsonArray ?? []).OfType<JsonObject>().Should().ContainSingle()
            .Which.Bool("starred").Should().BeTrue();

        session.Star(id, starred: false);
        SharedSettings.Starred(user.Places.Settings).Should().NotContain(id);
    }

    /// <summary>
    ///  Local data a variable names with other separators, as <c>C:/Users/...</c>, still names the machine shown as the
    ///  system names it, so the list finds it shown and the app's next start shows it.
    /// </summary>
    [TestMethod]
    public void TheMachineShownIsNamedAsTheSystemNamesIt()
    {
        string root = Path.Join(s_root, $"slashes-{Guid.NewGuid():N}").Replace('\\', '/');
        RetrocorePlaces places = new(new PlaceFolders(root + "/Roaming", root + "/Local", root + "/Documents", root, _ => null, Directory.Exists));
        DesktopUser user = new(DesktopSettings.Load(places.Settings), places);
        using MachineSession session = new(user.Settings, user.Machines);
        Quiet(session);
        string shown = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        shown.Should().Be(Path.GetFullPath(shown));
        user.Machines.MachineFile.Should().Be(shown);
        session.IsQuickStart(shown).Should().BeTrue();
    }

    /// <summary>
    ///  A Mockingboard put in is heard at once, and the machine's file keeps the sound, so the machine is heard wherever
    ///  it is opened; taken out, the machine is back to its speaker, with nothing left in its settings.
    /// </summary>
    [TestMethod]
    public void AMockingboardPutInIsHeardAndKept()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string path;
        using (MachineSession session = new(user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0])))
        {
            Quiet(session);
            path = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
            session.Host.SoundMode.Should().Be("speaker");
            session.Hardware("slot4", new JsonObject { ["action"] = "addMockingboard" });
            session.Host.SoundMode.Should().Be("mockingboard");
            session.Start();
            session.Host.SoundMode.Should().Be("mockingboard", "the machine started has the setting");
            session.Stop();
            session.TakeOutputNotes().Should().BeEmpty();
        }

        SoundOption(path).Should().Be("mockingboard");
        using MachineSession again = Open(user, path);
        again.Host.SoundModes.Should().Contain("mockingboard");
        again.Host.SoundMode.Should().Be("mockingboard");
        again.Hardware("slot4", new JsonObject { ["action"] = "removeCard" });
        again.Host.SoundMode.Should().Be("speaker");
        SoundOption(path).Should().BeNull("the speaker is the machine's own default");
        again.Start();
        again.Host.SoundModes.Should().NotContain("mockingboard", "the card taken out stays out");
        again.Stop();
    }

    /// <summary>
    ///  A sound turned off is kept with the machine and stays off as a Mockingboard goes in, and one machine's sound is
    ///  not carried to the next machine shown.
    /// </summary>
    [TestMethod]
    public void SoundTurnedOffStaysWithItsMachine()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = new(user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0]));
        Quiet(session);
        string path = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        session.SetSound("off");
        SoundOption(path).Should().Be("off");
        session.Hardware("slot4", new JsonObject { ["action"] = "addMockingboard" });
        session.Host.SoundMode.Should().Be("off");
        session.Start();
        session.Host.SoundMode.Should().Be("off");
        session.Host.SoundModes.Should().Contain("mockingboard", "the card is in though it is not heard");
        session.Stop();

        session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "c64")));
        session.Host.SoundMode.Should().Be("speaker", "the Apple's setting is its own");
        session.Show(path);
        session.Host.SoundMode.Should().Be("off");
    }

    /// <summary>
    ///  A saved machine brings its disk into its folder: the image itself is left alone, the folder copied elsewhere
    ///  starts with the copy, and the machine's file names nothing outside its folder.
    /// </summary>
    /// <param name="changed">Whether the disk has changes that are not saved, which go to the copy.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ASavedMachineBringsItsDisksAlong(bool changed)
    {
        DesktopUser user = DesktopUser.In(s_root);
        string woz = Woz("bring.woz");
        byte[] original = File.ReadAllBytes(woz);
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, woz);
        string path;
        using (MachineSession session = new(user.Settings, user.Machines, named: configuration))
        {
            Quiet(session);
            path = session.SaveAsMachine(session.MachineFile ?? throw new InvalidOperationException("No machine file."), "Brought");
            if (changed)
            {
                session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
                Media(State(session)).Changed.Should().BeTrue();
            }

            session.OutsideMedia().Should().Equal(woz);
            session.BringMedia().Should().BeEmpty();
            session.OutsideMedia().Should().BeEmpty();
            string copy = Path.Join(Path.GetDirectoryName(path), "Disks", Path.GetFileName(woz));
            Media(State(session)).Label.Should().Be(copy);
            Media(State(session)).Changed.Should().BeFalse();
            File.ReadAllBytes(woz).Should().Equal(original, "the original stays as it is");
            session.Start();
            Media(State(session)).Label.Should().Be(copy);
            session.Stop();
            session.TakeOutputNotes().Should().BeEmpty();
        }

        File.ReadAllText(path).Should().NotContain(Path.GetFileName(s_root), "nothing outside the folder is named");
        string elsewhere = Path.Join(s_root, $"Elsewhere {Guid.NewGuid():N}");
        foreach (string file in Directory.GetFiles(Path.GetDirectoryName(path) ?? "", "*", SearchOption.AllDirectories))
        {
            string to = Path.Join(elsewhere, Path.GetRelativePath(Path.GetDirectoryName(path) ?? "", file));
            Directory.CreateDirectory(Path.GetDirectoryName(to) ?? "");
            File.Copy(file, to);
        }

        File.Delete(woz);
        Directory.Delete(Path.GetDirectoryName(path) ?? "", recursive: true);
        using MachineSession moved = Open(DesktopUser.In(s_root), Path.Join(elsewhere, Path.GetFileName(path)));
        moved.Problems.Should().BeEmpty();
        moved.Missing().Should().BeEmpty();
        Media(State(moved)).Label.Should().Be(Path.Join(elsewhere, "Disks", Path.GetFileName(woz)));
        Media(State(moved)).WriteProtected.Should().Be(changed);
        moved.Start();
        moved.Stop();
    }

    /// <summary>
    ///  A disk the machine's file names with a variable, or relative to nothing in its folder, is brought along too.
    /// </summary>
    [TestMethod]
    public void ADiskNamedWithAVariableIsBrought()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string home = user.Places.Folders.UserProfile;
        Directory.CreateDirectory(home);
        string woz = Path.Join(home, $"variable-{Guid.NewGuid():N}.woz");
        File.Move(Woz("variable.woz"), woz);
        string path;
        using (MachineSession session = new(user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, woz)))
        {
            Quiet(session);
            path = session.SaveAsMachine(session.MachineFile ?? throw new InvalidOperationException("No machine file."), "Variable");
        }

        string named = File.ReadAllText(path).Replace(woz.Replace("\\", "\\\\"), "${userHome}/" + Path.GetFileName(woz), StringComparison.OrdinalIgnoreCase);
        named.Should().Contain("${userHome}");
        File.WriteAllText(path, named);
        using (MachineSession session = Open(user, path))
        {
            session.OutsideMedia().Should().Equal(woz);
            session.BringMedia().Should().BeEmpty();
            Media(State(session)).Label.Should().StartWith(Path.GetDirectoryName(path));
        }

        File.ReadAllText(path).Should().NotContain("${userHome}");
    }

    /// <summary>
    ///  An image in two drives, changed in one, stays where it is, as one copy cannot hold both.
    /// </summary>
    [TestMethod]
    public void AnImageChangedInOneOfTwoDrivesIsLeft()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string first = Woz("whole.woz");
        using MachineSession session = new(user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, first));
        Quiet(session);
        session.SaveAsMachine(session.MachineFile ?? throw new InvalidOperationException("No machine file."), "Left");
        string other = session.Host.DeviceStates().First(device => device.Kind == State(session).Kind && device.Id != Drive).Id;
        session.Device(other, "insert", new JsonObject { ["path"] = first });
        bool locked = !Second().WriteProtected;
        session.Device(other, "writeProtect", new JsonObject { ["writeProtected"] = locked });
        Second().Changed.Should().BeTrue();
        session.BringMedia().Should().Equal(first);
        session.OutsideMedia().Should().Equal(first);
        Second().Changed.Should().BeTrue("its changes are kept");

        MediaState Second() => Media(session.Host.DeviceStates().First(device => device.Id == other));
    }

    /// <summary>
    ///  When an image cannot be copied, the machine is as it was, and copying again brings them all.
    /// </summary>
    [TestMethod]
    public void AFailedCopyLeavesTheMachine()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string first = Woz("first.woz");
        string second = Woz("second.woz");
        using MachineSession session = new(user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, first));
        Quiet(session);
        string path = session.SaveAsMachine(session.MachineFile ?? throw new InvalidOperationException("No machine file."), "Partly");
        string other = session.Host.DeviceStates().First(device => device.Kind == State(session).Kind && device.Id != Drive).Id;
        session.Device(other, "insert", new JsonObject { ["path"] = second });
        using (new FileStream(second, FileMode.Open, FileAccess.Read, FileShare.None))
        {
            session.Invoking(each => each.BringMedia()).Should().Throw<IOException>();
        }

        string copies = Path.Join(Path.GetDirectoryName(path), "Disks");
        Media(State(session)).Label.Should().Be(first);
        session.OutsideMedia().Should().BeEquivalentTo(first, second);
        Directory.GetFiles(copies).Should().BeEmpty();
        session.BringMedia().Should().BeEmpty();
        session.OutsideMedia().Should().BeEmpty();
        Directory.GetFiles(copies).Should().HaveCount(2);
    }

    /// <summary>
    ///  A machine whose disk was moved says which is missing, and Locate puts it back in its drive and in the machine's
    ///  file, so the machine finds it the next time.
    /// </summary>
    /// <param name="slashes">Whether the file names the disk with forward slashes.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AMissingDiskIsLocated(bool slashes)
    {
        DesktopUser user = DesktopUser.In(s_root);
        string woz = Woz("missing.woz");
        string path;
        using (MachineSession session = new(user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, woz)))
        {
            Quiet(session);
            path = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
            session.Start();
            session.Stop();
            session.Missing().Should().BeEmpty();
        }

        string moved = Path.Join(s_root, $"Moved {Guid.NewGuid():N}", Path.GetFileName(woz));
        Directory.CreateDirectory(Path.GetDirectoryName(moved) ?? "");
        File.Move(woz, moved);
        if (slashes)
        {
            string named = File.ReadAllText(path).Replace(woz.Replace("\\", "\\\\"), woz.Replace('\\', '/'));
            named.Should().Contain(woz.Replace('\\', '/'));
            File.WriteAllText(path, named);
        }

        using (MachineSession session = Open(user, path))
        {
            State(session).Media.Should().BeNull();
            MissingMedium missing = session.Missing().Should().ContainSingle().Subject;
            missing.Device.Should().Be(Drive);
            Path.GetFullPath(missing.Path).Should().Be(woz);

            // A file that is not a disk leaves it missing.
            string wrong = Path.Join(s_root, $"wrong-{Guid.NewGuid():N}.woz");
            File.WriteAllText(wrong, "not a disk");
            session.Invoking(each => each.Locate(missing, wrong)).Should().Throw<Exception>();
            session.Missing().Should().Equal(missing);

            session.Locate(missing, moved).Should().Equal(missing);
            session.Missing().Should().BeEmpty();
            session.Problems.Should().NotContain(problem => problem.Contains(woz, StringComparison.OrdinalIgnoreCase));
            Media(State(session)).Label.Should().Be(moved);
            session.Invoking(each => each.Locate(missing, moved)).Should().Throw<InvalidOperationException>("it is not missing now");

            // Taken out, it is not missing; and the file still takes the machine's changes.
            session.Device(Drive, "eject", []);
            State(session).Media.Should().BeNull();
            session.Missing().Should().BeEmpty();
            session.Device(Drive, "insert", new JsonObject { ["path"] = moved });
            session.TakeOutputNotes().Should().BeEmpty();
        }

        using MachineSession again = Open(user, path);
        again.Problems.Should().BeEmpty();
        Media(State(again)).Label.Should().Be(moved);
    }

    /// <summary>
    ///  A drive is found by the image it holds, and reverting it reads the image as it was written since.
    /// </summary>
    /// <param name="running">Whether the machine runs.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AnImageWrittenSinceIsReadAgain(bool running)
    {
        DesktopUser user = DesktopUser.In(s_root);
        string woz = Woz("again.woz");
        string other = Woz("a different one.woz");
        using MachineSession session = new(user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, woz));
        Quiet(session);
        if (running) { session.Start(); }
        MachinePane.DrivesWith(session.Host, other).Should().BeEmpty();
        DeviceState drive = MachinePane.DrivesWith(session.Host, woz).Should().ContainSingle().Subject;
        drive.Id.Should().Be(Drive);

        File.Copy(other, woz, overwrite: true);
        session.Device(Drive, "revert", new JsonObject { ["generation"] = drive.Generation });
        DeviceState now = MachinePane.DrivesWith(session.Host, woz).Should().ContainSingle().Subject;
        now.Generation.Should().NotBe(drive.Generation, "the disk is a new mount");
        Media(now).Changed.Should().BeFalse();
        if (running) { session.Stop(); }
    }

    private static string? SoundOption(string path) => (string?)MachineFile.Read(path).Options?["sound"];

    // A new machine in the user's default data folder, as VS Code's New Machine... makes one, booting the WOZ.
    private static string DataFolderMachine(DesktopUser user, string name, string woz)
    {
        JsonObject made = new MachineLibrary(user.Places).Create(new JsonObject
        {
            ["name"] = name,
            ["machine"] = "apple2-iie-enhanced",
            ["run"] = new JsonObject { ["kind"] = "disk", ["path"] = woz },
        });

        return made["path"]?.GetValue<string>() ?? throw new InvalidOperationException("No machine made.");
    }

    // The app opening a machine file, as the file association opens it.
    private static MachineSession Open(DesktopUser user, string path)
    {
        MachineSession session = new(user.Settings, user.Machines, open: path);
        Quiet(session);
        return session;
    }

    // No sound: the tests' machines run at once, and none needs the host's audio device.
    private static void Quiet(MachineSession session)
    {
        session.Host.SoundOn = false;
        session.Changed += (_, _) => session.Host.SoundOn = false;
    }

    private static MediaState Media(DeviceState state) => state.Media ?? throw new InvalidOperationException("The drive is empty.");

    private static DeviceState State(MachineSession session) =>
        session.Host.DeviceStates().FirstOrDefault(device => device.Id == Drive) ?? throw new InvalidOperationException("The machine has no first drive.");

    // A device in retro/devices' answer.
    private static JsonObject Device(JsonObject devices, string id) =>
        (devices["devices"] as JsonArray ?? []).OfType<JsonObject>().FirstOrDefault(device => device.String("id") == id)
            ?? throw new InvalidOperationException($"No device {id}.");

    // An unlocked WOZ of random sectors.
    private static string Woz(string name)
    {
        byte[] bytes = new byte[35 * 16 * 256];
        new Random(name.Length).NextBytes(bytes);
        WozDisk disk = DiskIIImage.Load(bytes, "dsk").Disk;
        disk.IsWriteProtected = false;
        string path = Path.Join(s_root, $"{Path.GetFileNameWithoutExtension(name)}-{Guid.NewGuid():N}.woz");
        File.WriteAllBytes(path, disk.Export());
        return path;
    }

    private static JsonObject Read(string path) =>
        JsonNode.Parse(File.ReadAllText(path)) as JsonObject ?? throw new InvalidDataException($"{path} is not an object.");
}
