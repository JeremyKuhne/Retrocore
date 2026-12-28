// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Project;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media.Commodore;
using Retrocore.Media.Tpdd;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Launching a machine file: the launch's own options go over the file's, a launch that disagrees with the file is
///  refused, the machine writes its cards and media back into the file as they change, off and running, keeping what the
///  file says where it is the same, and its journal is kept under the file's id and names the file.
/// </summary>
[TestClass]
public sealed class MachineFileLaunchTests
{
    private string _folder = "";

    /// <summary>
    ///  Makes a folder for the test's files.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), $"retrocore-machine-launch-{Guid.NewGuid():N}");
        Directory.CreateDirectory(_folder);
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  The file gives the machine, its id as the recovery id and its cards and media as the saved machine; the launch's
    ///  debugger options go over it, and the file's path comes back full.
    /// </summary>
    [TestMethod]
    public void TheFileGivesTheMachine()
    {
        MachineFile file = MachineFile.Create("Work", "apple2-iiplus", "work-id");
        file.Options = new JsonObject { ["sound"] = "mockingboard" };
        file.State = new JsonObject { ["cards"] = new JsonObject { ["4"] = "mockingboard" } };
        string path = Write(file, "Work");

        MachineFileStart start = MachineFileStart.From(new JsonObject
        {
            ["machineFile"] = "Work" + MachineFile.Extension,
            ["workspaceFolder"] = _folder,
            ["name"] = "Work (launch)",
            ["stopOnEntry"] = true,
            ["source"] = "main.s",
            ["machine"] = "apple2",
            ["sound"] = "mockingboard",
            ["mediaSpeedDefaults"] = new JsonObject { ["disk"] = "fast" },
            ["retrocoreOrigin"] = "startMachine",
            ["speed"] = "max",
            ["ioMode"] = "fast",
        }, Folders());

        start.Path.Should().Be(path, "a relative path is the workspace's");
        start.Overrides.Should().BeEmpty("the launch gives the file's own values, and the extension's own options");
        start.Writes.Should().BeTrue();
        start.NotWritten().Should().BeNull();
        JsonObject launch = start.Arguments;
        ((string?)launch["machine"]).Should().Be("apple2");
        ((string?)launch["model"]).Should().Be("iiplus");
        ((string?)launch["recoveryId"]).Should().Be("work-id");
        ((string?)launch["name"]).Should().Be("Work (launch)");
        ((bool?)launch["stopOnEntry"]).Should().BeTrue();
        JsonObject withSource = new() { ["machineFile"] = path, ["source"] = "main.s" };
        JsonObject debugged = MachineFileStart.From(withSource, Folders()).Arguments;
        debugged.ContainsKey("stopOnEntry").Should().BeFalse("a program to debug stops at its entry, as in any launch");
        ((string?)launch["source"]).Should().Be("main.s");
        ((string?)launch["machineFile"]).Should().Be(path);
        ((string?)launch["machineState"]?["cards"]?["4"]).Should().Be("mockingboard");
        launch.ContainsKey("workspaceFolder").Should().BeFalse("it says where the file is, not what the machine is");
    }

    /// <summary>
    ///  An option that shapes the machine other than the file does wins for that launch, which then does not write the
    ///  file: one the file sets otherwise, and one it does not set at all; the debugger's options are not such.
    /// </summary>
    [TestMethod]
    public void ALaunchsOwnSettingWinsAndTheFileIsLeft()
    {
        MachineFile file = MachineFile.Create("Work", "apple2-iiplus");
        file.Options = new JsonObject { ["sound"] = "mockingboard" };
        string path = Write(file, "Work");

        MachineFileStart start = MachineFileStart.From(new JsonObject
        {
            ["machineFile"] = path,
            ["sound"] = "off",
            ["model"] = "ii",
            ["ramKilobytes"] = 32,
        }, Folders());

        ((string?)start.Arguments["sound"]).Should().Be("off");
        ((string?)start.Arguments["model"]).Should().Be("ii");
        start.Overrides.Should().Equal(["sound", "model", "ramKilobytes"]);
        start.Writes.Should().BeFalse();
        start.NotWritten().Should().Contain("sound, model");
        start.Keep(new JsonObject { ["cards"] = new JsonObject { ["4"] = "empty" } }, Folders()).Should().BeFalse();
        MachineFile.Read(path).State.Should().BeNull("the file is as it was");
    }

    /// <summary>
    ///  A launch's <c>bcpl</c> puts the pack it builds in the file's first drive, so the file isn't written.
    /// </summary>
    [TestMethod]
    public void AnAltoProgramLeavesTheFileAsItIs()
    {
        string path = Write(MachineFile.Create("Work", "alto"), "Work");
        MachineFileStart start = MachineFileStart.From(
            new JsonObject { ["machineFile"] = path, ["bcpl"] = new JsonArray("/work/hello.bcpl") },
            Folders());

        start.Overrides.Should().Equal(["bcpl"]);
        start.Writes.Should().BeFalse();
    }

    /// <summary>
    ///  A project launch leaves out the file's run, its build giving what runs; a launch of the file alone has it.
    /// </summary>
    [TestMethod]
    public void AProjectLaunchLeavesOutTheFilesRun()
    {
        MachineFile file = MachineFile.Create("Work", "apple2-iiplus");
        file.Run = new MachineRun("disk", "/home/pat/Disks/game.dsk");
        string path = Write(file, "Work");

        JsonObject alone = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders()).Arguments;
        ((string?)alone["diskImage"]).Should().Be("/home/pat/Disks/game.dsk");
        ((bool?)alone["stopOnEntry"]).Should().BeFalse("a machine is started, not debugged");

        JsonObject projectLaunch = new() { ["machineFile"] = path, ["project"] = _folder, ["target"] = "apple2" };
        MachineFileStart project = MachineFileStart.From(projectLaunch, Folders(), project: true);

        project.Arguments.ContainsKey("diskImage").Should().BeFalse();
        project.Arguments.ContainsKey("stopOnEntry").Should().BeFalse("the project launch stops at the entry as it says");
        project.Overrides.Should().BeEmpty("project and target say what to build, not what the machine is");
    }

    /// <summary>
    ///  A machine-file disk run mounts its TPDD image on either host, not a generic disk list: a PDD1 or PDD2 is
    ///  selected by the file's format, and the SDK ROMs need no fixture.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="model">The disk's drive model.</param>
    /// <param name="extension">Its image's extension.</param>
    [TestMethod]
    [DataRow("trs80-model100", TpddModel.Tpdd1, "pdd1")]
    [DataRow("trs80-model100", TpddModel.Tpdd2, "pdd2")]
    [DataRow("tandy102", TpddModel.Tpdd1, "pdd1")]
    [DataRow("tandy102", TpddModel.Tpdd2, "pdd2")]
    public void AMachineFileDiskRunMountsItsTpdd(string machine, TpddModel model, string extension)
    {
        string image = Path.Join(_folder, $"work.{extension}");
        File.WriteAllBytes(image, TpddDisk.Create(model).ToImage());
        MachineFile file = MachineFile.Create("Portable", machine);
        file.Options = new JsonObject { ["roms"] = "sdk" };
        file.Run = new MachineRun("disk", image);
        string path = Write(file, "Portable");

        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders());
        ((string?)start.Arguments["tpdd"]).Should().Be(image);
        start.Arguments.ContainsKey("disks").Should().BeFalse();
        IDebugTarget target = OffMachine.Build(start.Arguments);
        Trs80Model100DiskDrive drive = target.Devices.Installed.OfType<Trs80Model100DiskDrive>().Single();
        drive.Connected.Should().BeTrue();
        drive.Disk?.Model.Should().Be(model);
        drive.Media?.Label.Should().Be(image);
        drive.Media?.Format.Should().Be(extension.ToUpperInvariant());
    }

    /// <summary>
    ///  The PET 4032's machine-file disk run mounts D67 in its default 4040, which reads D67 though it saves D64.
    /// </summary>
    [TestMethod]
    public void APet4032MachineFileDiskRunMountsD67()
    {
        string image = Path.Join(_folder, "work.d67");
        File.WriteAllBytes(image, new byte[D67Format.Size]);
        MachineFile file = MachineFile.Create("PET", "pet4032");
        file.Options = new JsonObject { ["roms"] = "sdk" };
        file.Run = new MachineRun("disk", image);
        string path = Write(file, "PET");

        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders());
        JsonArray disks = start.Arguments["disks"] as JsonArray ?? throw new AssertFailedException("No disks.");
        disks.Should().ContainSingle();
        ((string?)disks[0]).Should().Be(image);
        IDebugTarget target = OffMachine.Build(start.Arguments);
        CommodoreFloppyDrive drive = target.Devices.Installed.OfType<CommodoreFloppyDrive>().Single(device => device.Id == "disk8-0");
        drive.Media?.Label.Should().Be(image);
        drive.Media?.Format.Should().Be("D67");
        drive.Info.SaveFormats.Should().Equal("g64", "d64");
    }

    /// <summary>
    ///  A launch that disagrees with its file, or names one that cannot be launched, is refused, saying why.
    /// </summary>
    [TestMethod]
    public void ALaunchThatDisagreesIsRefused()
    {
        string path = Write(MachineFile.Create("Work", "c64", "work-id"), "Work");
        JsonObject otherMachine = new() { ["machineFile"] = path, ["machine"] = "vic20" };
        Refusal(otherMachine).Should().Contain("leave machine out");
        Refusal(new JsonObject { ["machineFile"] = path, ["recoveryId"] = "other" }).Should().Contain("'work-id'");
        JsonObject withState = new() { ["machineFile"] = path, ["machineState"] = new JsonObject() };
        Refusal(withState).Should().Contain("machineState");
        string gone = Path.Join(_folder, "Gone" + MachineFile.Extension);
        Refusal(new JsonObject { ["machineFile"] = gone }).Should().Contain("cannot be launched");
        string future = Path.Join(_folder, "Future" + MachineFile.Extension);
        File.WriteAllText(future, """{ "format": 1, "id": "f", "name": "F", "machine": "holodeck" }""");
        Refusal(new JsonObject { ["machineFile"] = future }).Should().Contain("holodeck");

        // The same machine and id are no disagreement.
        JsonObject agreeing = new() { ["machineFile"] = path, ["machine"] = "c64", ["recoveryId"] = "work-id" };
        MachineFileStart.From(agreeing, Folders()).Overrides.Should().BeEmpty();
    }

    /// <summary>
    ///  The machine's captured cards and media go into the file, which keeps its own words where they are the same: a
    ///  drive's path with its variables, and what a later version wrote in its entry.
    /// </summary>
    [TestMethod]
    public void KeepingKeepsTheFilesOwnWords()
    {
        MachineFile file = MachineFile.Create("Work", "apple2-iie");
        file.State = new JsonObject
        {
            ["cards"] = new JsonObject { ["6"] = "diskII16" },
            ["media"] = new JsonObject
            {
                ["disk1"] = new JsonObject { ["path"] = "${userHome}/Disks/a.dsk", ["library"] = "Software" },
                ["disk2"] = new JsonObject { ["path"] = "${userHome}/Disks/b.dsk" },
            },
        };

        string path = Write(file, "Work");
        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders());
        ((string?)start.Arguments["machineState"]?["media"]?["disk1"]?["path"]).Should().Be("/home/pat/Disks/a.dsk");

        // Drive 1 holds what it did; drive 2 holds another disk, now locked.
        start.Keep(new JsonObject
        {
            ["cards"] = new JsonObject { ["6"] = "diskII16" },
            ["media"] = new JsonObject
            {
                ["disk1"] = new JsonObject { ["path"] = "/home/pat/Disks/a.dsk" },
                ["disk2"] = new JsonObject { ["path"] = "/home/pat/Disks/c.dsk", ["lock"] = true },
            },
        }, Folders()).Should().BeTrue();

        JsonObject media = MachineFile.Read(path).State?["media"]?.AsObject() ?? throw new AssertFailedException("No media.");
        JsonNode.DeepEquals(media["disk1"], JsonNode.Parse("""{ "path": "${userHome}/Disks/a.dsk", "library": "Software" }""")).Should().BeTrue();
        JsonNode.DeepEquals(media["disk2"], JsonNode.Parse("""{ "path": "/home/pat/Disks/c.dsk", "lock": true }""")).Should().BeTrue();

        // The same again writes nothing.
        start.Keep(new JsonObject
        {
            ["cards"] = new JsonObject { ["6"] = "diskII16" },
            ["media"] = new JsonObject
            {
                ["disk1"] = new JsonObject { ["path"] = "/home/pat/Disks/a.dsk" },
                ["disk2"] = new JsonObject { ["path"] = "/home/pat/Disks/c.dsk", ["lock"] = true },
            },
        }, Folders()).Should().BeFalse();
    }

    /// <summary>
    ///  A drive's entry whose image cannot be found now stays in the file though the machine has the drive empty or did
    ///  not capture it, while one whose image is there and that the machine emptied goes; a lock changed keeps the
    ///  entry's own path.
    /// </summary>
    [TestMethod]
    public void KeepingKeepsWhatTheMachineCouldNotHave()
    {
        string here = Path.Join(_folder, "here.dsk");
        File.WriteAllBytes(here, new byte[16]);
        MachineFile file = MachineFile.Create("Work", "apple2-iie");
        file.State = new JsonObject
        {
            ["media"] = new JsonObject
            {
                ["disk1"] = new JsonObject { ["path"] = "${env:RETROCORE_NOT_SET}/a.dsk" },
                ["disk2"] = new JsonObject { ["path"] = Path.Join(_folder, "gone.dsk") },
                ["disk3"] = new JsonObject { ["path"] = here },
                ["disk4"] = new JsonObject
                {
                    ["path"] = "${workspaceFolder}/here.dsk",
                    ["lock"] = false,
                    ["note"] = "mine"
                },
                ["disk5"] = new JsonObject { ["path"] = here, ["writeProtected"] = true },
            },
        };

        string path = Write(file, "Work");
        JsonObject launch = new() { ["machineFile"] = path, ["workspaceFolder"] = _folder };
        MachineFileStart start = MachineFileStart.From(launch, Folders());
        start.Keep(new JsonObject
        {
            ["media"] = new JsonObject
            {
                ["disk1"] = null,
                ["disk3"] = null,
                ["disk4"] = new JsonObject { ["path"] = here, ["lock"] = true },
                ["disk5"] = new JsonObject { ["path"] = here },
            },
        }, Folders()).Should().BeTrue();

        JsonObject media = MachineFile.Read(path).State?["media"]?.AsObject() ?? throw new AssertFailedException("No media.");
        ((string?)media["disk1"]?["path"]).Should().Be("${env:RETROCORE_NOT_SET}/a.dsk", "its image cannot be found here");
        ((string?)media["disk2"]?["path"]).Should().Be(Path.Join(_folder, "gone.dsk"), "nor can this one's");
        media.ContainsKey("disk3").Should().BeTrue();
        media["disk3"].Should().BeNull("the machine emptied the drive");
        JsonNode.DeepEquals(media["disk4"], JsonNode.Parse("""{ "path": "${workspaceFolder}/here.dsk", "lock": true, "note": "mine" }"""))
            .Should().BeTrue();

        JsonObject unlocked = new() { ["path"] = here };
        JsonNode.DeepEquals(media["disk5"], unlocked).Should().BeTrue("unlocked, its old writeProtected goes");
    }

    /// <summary>
    ///  Keeping reads the file again, so what was changed in it while the machine ran stays; a file that is now another
    ///  machine's is not written.
    /// </summary>
    [TestMethod]
    public void KeepingKeepsWhatWasChangedSince()
    {
        string path = Write(MachineFile.Create("Work", "apple2-iie", "work-id"), "Work");
        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders());
        MachineFile renamed = MachineFile.Read(path);
        renamed.Name = "Renamed";
        renamed.Description = "Changed while it ran";
        renamed.Save(path);

        JsonObject captured = new() { ["cards"] = new JsonObject { ["6"] = "diskII16" } };
        start.Keep(captured, Folders()).Should().BeTrue();
        MachineFile now = MachineFile.Read(path);
        (now.Name, now.Description).Should().Be(("Renamed", "Changed while it ran"));
        ((string?)now.State?["cards"]?["6"]).Should().Be("diskII16");

        Write(MachineFile.Create("Other", "apple2-iie", "other-id"), "Work");
        string other = File.ReadAllText(path);
        Action keep = () => start.Keep(captured, Folders());
        keep.Should().Throw<IOException>().WithMessage("*changed since*");
        File.ReadAllText(path).Should().Be(other);
    }

    /// <summary>
    ///  A file of a newer format launches, and is not written.
    /// </summary>
    [TestMethod]
    public void ANewerFileLaunchesAndIsLeft()
    {
        string path = Path.Join(_folder, "Newer" + MachineFile.Extension);
        File.WriteAllText(path, """{ "format": 2, "id": "newer", "name": "Newer", "machine": "c64" }""");
        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders());
        ((string?)start.Arguments["machine"]).Should().Be("c64");
        start.Writes.Should().BeFalse();
        start.NotWritten().Should().Contain("newer format");
        start.Keep(new JsonObject { ["media"] = new JsonObject() }, Folders()).Should().BeFalse();
    }

    /// <summary>
    ///  The off machine describes a machine file as its launch builds it, and a change to it, such as a card added,
    ///  is written into the file; a request that gives a saved machine as well is refused.
    /// </summary>
    [TestMethod]
    public void TheOffMachineKeepsChangesInTheFile()
    {
        string path = Write(MachineFile.Create("Off", "apple2-iie-enhanced"), "Off");
        JsonObject configuration = new() { ["machineFile"] = path };

        JsonObject described = OffMachine.Describe(new JsonObject { ["configuration"] = configuration.DeepClone() });
        (described["problems"] as JsonArray).Should().BeEmpty();
        JsonObject plainConfiguration = new() { ["machine"] = "apple2" };
        JsonObject plain = OffMachine.Describe(new JsonObject { ["configuration"] = plainConfiguration });
        Rows(described).Should().Equal(Rows(plain), "the file's machine is the catalog machine's");

        JsonObject changed = OffMachine.Change(new JsonObject
        {
            ["configuration"] = configuration.DeepClone(),
            ["request"] = "hardware",
            ["arguments"] = new JsonObject { ["id"] = "slot5", ["action"] = "addDiskII", ["sectors"] = 16 },
        });

        (changed["problems"] as JsonArray).Should().BeEmpty();
        ((string?)MachineFile.Read(path).State?["cards"]?["5"]).Should().Be("diskII16");

        JsonObject both = new() { ["configuration"] = configuration.DeepClone(), ["machineState"] = new JsonObject() };
        Action describe = () => OffMachine.Describe(both);
        describe.Should().Throw<ArgumentException>().WithMessage("*machineState*");
    }

    /// <summary>
    ///  A running machine launched from its file writes a card added to it into the file, and keeps its journal under
    ///  the file's id, naming the file; running it changes nothing in the file.
    /// </summary>
    [TestMethod]
    public void ARunningMachineKeepsChangesInTheFile()
    {
        string id = $"test-{Guid.NewGuid():N}";
        string path = Write(MachineFile.Create("Running", "apple2-iie-enhanced", id), "Running");
        string written = File.ReadAllText(path);

        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = new() { ["machineFile"] = path, ["stopOnEntry"] = true, ["name"] = "Running" };
        client.Request("launch", launch);
        client.Request("configurationDone", []);
        client.Event("stopped");
        File.ReadAllText(path).Should().Be(written, "running the machine writes nothing");

        JsonObject session = JsonNode.Parse(File.ReadAllText(Path.Join(RecoveryJournal.Root, id, "session.json"))) as JsonObject
            ?? throw new AssertFailedException("No session.");

        ((string?)session["machineFile"]).Should().Be(path);
        ((string?)session["name"]).Should().Be("Running");

        JsonObject addCard = new() { ["id"] = "slot5", ["action"] = "addDiskII", ["sectors"] = 16 };
        client.Request("retro/hardware", addCard);
        SpinWait.SpinUntil(() => File.ReadAllText(path) != written, TimeSpan.FromSeconds(10)).Should().BeTrue("the card is written");
        ((string?)MachineFile.Read(path).State?["cards"]?["5"]).Should().Be("diskII16");
    }

    /// <summary>
    ///  A project target's <c>machineFile</c> is relative to the project's folder.
    /// </summary>
    [TestMethod]
    public void AProjectTargetNamesItsMachineFile()
    {
        File.WriteAllText(Path.Join(_folder, "retrocore.json"), """
            { "sdk": "1", "cpu": "6502", "targets": {
                "plain": { "machine": "apple2-iiplus", "environment": "bare" },
                "filed": { "machine": "apple2-iiplus", "environment": "bare", "machineFile": "machines/Work.machine.retrocore" } } }
            """);

        RetrocoreProject project = RetrocoreProject.Load(_folder);
        project.Target("plain").MachineFile.Should().BeNull();
        project.Target("filed").MachineFile.Should().Be(Path.Join(_folder, "machines", "Work.machine.retrocore"));
    }

    // The launch's refusal.
    private static string Refusal(JsonObject args)
    {
        try
        {
            MachineFileStart.From(args, Folders());
        }
        catch (ArgumentException exception)
        {
            return exception.Message;
        }

        throw new AssertFailedException("The launch was not refused.");
    }

    // Each hardware row's id, name and value.
    private static List<string> Rows(JsonObject body) =>
        [.. (body["hardware"] as JsonArray ?? []).OfType<JsonObject>().Select(row => $"{row["id"]}: {row["name"]} = {row["value"]}")];

    // Writes a machine file in the test's folder.
    private string Write(MachineFile file, string name)
    {
        string path = Path.Join(_folder, name + MachineFile.Extension);
        file.Save(path);
        return path;
    }

    // A Linux user's folders.
    private static PlaceFolders Folders() => new(
        "/home/pat/.config",
        "/home/pat/.local/share",
        "/home/pat/Documents",
        "/home/pat",
        _ => null,
        _ => true);
}
