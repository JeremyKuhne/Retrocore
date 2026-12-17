// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A machine's <c>Unsaved\</c> folder: its recovery journal's media copied beside its machine file after a clean stop,
///  which a PC with no journal for the machine starts it with; never for a machine in a git repository.
/// </summary>
[TestClass]
public sealed class UnsavedMirrorTests
{
    private string _root = "";

    /// <summary>
    ///  Makes a folder for the test's user.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-unsaved-{Guid.NewGuid():N}");
        Directory.CreateDirectory(_root);
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_root, recursive: true);

    // The test user's folders, so its settings are its own.
    private PlaceFolders Folders => new(
        Path.Join(_root, "Roaming"),
        Path.Join(_root, "Local"),
        Path.Join(_root, "Documents"),
        _root,
        _ => null,
        Directory.Exists);

    private RetrocorePlaces Places => new(Folders);

    /// <summary>
    ///  A clean stop's changed disk is copied beside the machine file, with its image's reference; its folder copied to
    ///  a PC with no journal for it starts with the disk changed, and only once, even when the launch ended before it
    ///  kept that it took it; a copy not yet taken is left alone.
    /// </summary>
    [TestMethod]
    public void ACopiedMachineStartsWithItsUnsavedMedia()
    {
        (string path, string id) = Machine(Path.Join(_root, "Machines", "Work"));
        string dsk = Path.Join(_root, "Machines", "Work", "Disks", "game.dsk");
        Stop(id, path, Changed(dsk));

        UnsavedMirror.Mirror(path, Places).Should().Be("mirrored");
        string unsaved = Path.Join(_root, "Machines", "Work", UnsavedMirror.FolderName);
        JsonObject mirror = Read(Path.Join(unsaved, UnsavedMirror.FileName));
        JsonObject disk = (JsonObject)(mirror["disks"]?[0] ?? throw new InvalidOperationException("No disk."));
        ((string?)disk["file"]).Should().Be("disk1 game.woz");
        string snapshot = RecoveryJournal.SnapshotIdOf(disk);
        File.Exists(Path.Join(unsaved, "disk1 game.woz")).Should().BeTrue();
        (disk["source"]?["reference"]?.ToJsonString() ?? "").Should().Be("""{"path":"Disks/game.dsk"}""");
        UnsavedMirror.Mirror(path, Places).Should().Be("unchanged");

        // The folder on another PC, which has no journal for the machine.
        string other = Path.Join(_root, "Other", "Work");
        Copy(Path.Join(_root, "Machines", "Work"), other);
        Directory.Delete(RecoveryJournal.FolderFor(id), recursive: true);
        FromAnotherPc(Path.Join(other, UnsavedMirror.FolderName));
        string copied = Path.Join(other, "Work.machine.retrocore");
        UnsavedMirror.Mirror(copied, Places).Should().Be("pending", "the copy is not this PC's until it is taken");

        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = copied }, Folders);
        start.Problems.Should().Contain(problem => problem.Contains("taken from its Unsaved folder"));

        // A launch that ended before it kept that it took the copy: the next one keeps it, from the journal.
        File.Delete(Path.Join(RecoveryJournal.FolderFor(id), "shared.json"));
        MachineFileStart.From(new JsonObject { ["machineFile"] = copied }, Folders).Problems
            .Should().NotContain(problem => problem.Contains("Unsaved"));

        RecoveryJournal.Shared(id).Should().NotBeNull();
        UnsavedMirror.Mirror(copied, Places).Should().Be("unchanged", "a copy taken is not copied back until it changes");
        RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");
        try
        {
            string here = Path.Join(other, "Disks", "game.dsk");
            JsonObject adopted = journal.Kept.Should().ContainSingle().Which;
            adopted["source"]?["path"]?.GetValue<string>().Should().Be(here);
            adopted.String("file").Should().NotBe(disk.String("file"));
            RecoveryJournal.SnapshotIdOf(adopted).Should().Be(snapshot);
            Apple2FloppyDrive drive = Floppy(here);
            MediaActions.Recover([drive], journal).Should().BeEmpty();
            (drive.Media?.Changed ?? false).Should().BeTrue("the disk is still changed against its image");
            journal.Commit(MediaActions.Journal([drive], journal), close: true);
            RecoveryJournal.SnapshotIdOf(journal.Named.Should().ContainSingle().Which).Should().Be(snapshot);
        }
        finally
        {
            journal.Release();
        }

        MachineFileStart.From(new JsonObject { ["machineFile"] = copied }, Folders).Problems
            .Should().NotContain(problem => problem.Contains("Unsaved"), "the copy is taken once");

        UnsavedMirror.Mirror(copied, Places).Should().Be("mirrored", "this PC's journal is its own once it ran");
        UnsavedMirror.Mirror(copied, Places).Should().Be("unchanged");
    }

    /// <summary>
    ///  A machine in a git repository is never copied, nor one whose folder holds another machine file, nor one whose
    ///  session has not ended cleanly; a journal that keeps nothing leaves a copy of nothing, and media.mirrorUnsaved
    ///  turns the copy off.
    /// </summary>
    [TestMethod]
    public void OnlyACleanStopOutsideARepositoryIsCopied()
    {
        string repository = Path.Join(_root, "Repo");
        Directory.CreateDirectory(Path.Join(repository, ".git"));
        (string inRepository, string repositoryId) = Machine(Path.Join(repository, "machines", "Build"));
        Stop(repositoryId, inRepository, Changed(Path.Join(repository, "machines", "Build", "Disks", "game.dsk")));
        UnsavedMirror.Mirror(inRepository, Places).Should().Be("repository");
        Directory.Exists(Path.Join(repository, "machines", "Build", UnsavedMirror.FolderName)).Should().BeFalse();

        (string path, string id) = Machine(Path.Join(_root, "Machines", "Work"));
        Apple2FloppyDrive drive = Changed(Path.Join(_root, "Machines", "Work", "Disks", "game.dsk"));
        RecoveryJournal running = RecoveryJournal.Open(id, [], machineFile: path) ?? throw new InvalidOperationException();
        running.Commit(MediaActions.Journal([drive], running));
        UnsavedMirror.Mirror(path, Places).Should().Be("running");
        running.Release();
        UnsavedMirror.Mirror(path, Places).Should().Be("notClean", "a crashed session's media are offered first");
        Directory.Exists(Path.Join(_root, "Machines", "Work", UnsavedMirror.FolderName)).Should().BeFalse();

        RecoveryJournal.Resolve(new JsonObject { ["id"] = id, ["action"] = "recover" });
        SharedSettings.Set(Places.Settings, Mirroring(on: false));
        SharedSettings.MirrorUnsaved(Places.Settings).Should().BeFalse();
        UnsavedMirror.Mirror(path, Places).Should().Be("off");
        File.WriteAllText(Places.Settings, "{ // a person's note\n }");
        UnsavedMirror.TryMirror(path, Places, out string unread).Should().Contain("settings.json cannot be read");
        unread.Should().Be("settings", "settings that cannot be read may turn it off");
        File.Delete(Places.Settings);
        SharedSettings.Set(Places.Settings, Mirroring(on: true));
        UnsavedMirror.Mirror(path, Places).Should().Be("mirrored");

        // Saved, the disk leaves the journal, and the copy names nothing, so a PC that took it lets it go too.
        RecoveryJournal saved = RecoveryJournal.Open(id, [], machineFile: path) ?? throw new InvalidOperationException();
        saved.Commit([], close: true);
        UnsavedMirror.Mirror(path, Places).Should().Be("mirrored");
        string unsaved = Path.Join(_root, "Machines", "Work", UnsavedMirror.FolderName);
        (Read(Path.Join(unsaved, UnsavedMirror.FileName))["disks"]?.AsArray().Count).Should().Be(0);
        Directory.EnumerateFiles(unsaved).Should().ContainSingle();

        // Another machine file beside it: the folder is not the machine's alone.
        File.Copy(path, Path.Join(_root, "Machines", "Work", "Other.machine.retrocore"));
        Stop(id, path, Changed(Path.Join(_root, "Machines", "Work", "Disks", "game.dsk")));
        UnsavedMirror.Mirror(path, Places).Should().Be("shared");
    }

    /// <summary>
    ///  A folder there that is not the machine's copy, or one whose journal cannot be read, is left as it is; and a copy
    ///  whose entries could name a file outside the journal is not taken.
    /// </summary>
    [TestMethod]
    public void WhatCannotBeKnownIsLeftAlone()
    {
        (string path, string id) = Machine(Path.Join(_root, "Machines", "Work"));
        Stop(id, path, Changed(Path.Join(_root, "Machines", "Work", "Disks", "game.dsk")));
        string unsaved = Path.Join(_root, "Machines", "Work", UnsavedMirror.FolderName);
        Directory.CreateDirectory(unsaved);
        File.WriteAllText(Path.Join(unsaved, "disk1 game.woz"), "arriving");
        UnsavedMirror.Mirror(path, Places).Should().Be("foreign", "its unsaved.json has not arrived");
        Directory.Delete(unsaved, recursive: true);

        UnsavedMirror.Mirror(path, Places).Should().Be("mirrored");
        string journal = Path.Join(RecoveryJournal.FolderFor(id), "journal.json");
        string kept = File.ReadAllText(journal);
        File.WriteAllText(journal, "{ not json");
        UnsavedMirror.Mirror(path, Places).Should().Be("unreadable");
        File.Exists(Path.Join(unsaved, UnsavedMirror.FileName)).Should().BeTrue("a journal that cannot be read may keep it");
        File.WriteAllText(journal, kept);

        // A launch sets the unreadable journal aside and stops cleanly with nothing: the copy still holds the disk.
        File.WriteAllText(journal, "{ not json");
        List<string> problems = [];
        RecoveryJournal next = RecoveryJournal.Open(id, problems, machineFile: path) ?? throw new InvalidOperationException();
        problems.Should().ContainSingle().Which.Should().Contain("could not be read");
        next.Commit([], close: true);
        UnsavedMirror.Mirror(path, Places).Should().Be("setAside");
        UnsavedMirror.TryMirror(path, Places, out _).Should().Contain("set aside");
        UnsavedMirror.Mirror(path, Places).Should().Be("setAside", "until the set-aside journal is removed");
        File.Exists(Path.Join(unsaved, UnsavedMirror.FileName)).Should().BeTrue();

        // Removed, the copy is this PC's again: its journal keeps nothing now, so the copy names nothing.
        string held = Path.Join(_root, "Held");
        Copy(unsaved, held);
        foreach (string aside in Directory.EnumerateDirectories(RecoveryJournal.FolderFor(id), "Unreadable-*"))
        {
            Directory.Delete(aside, recursive: true);
        }

        UnsavedMirror.Mirror(path, Places).Should().Be("mirrored");
        (Read(Path.Join(unsaved, UnsavedMirror.FileName))["disks"]?.AsArray().Count).Should().Be(0);

        // A snapshot gone from the journal: nothing is copied, and the person is told.
        Stop(id, path, Changed(Path.Join(_root, "Machines", "Work", "Disks", "game.dsk")));
        foreach (string snapshot in Directory.EnumerateFiles(Path.Join(RecoveryJournal.FolderFor(id), "Media")))
        {
            File.Delete(snapshot);
        }

        UnsavedMirror.TryMirror(path, Places, out string outcome).Should().Contain("is missing");
        outcome.Should().Be("missing");
        Directory.Delete(unsaved, recursive: true);
        Copy(held, unsaved);

        // The copy on a PC with no journal, its medium id made a path.
        Directory.Delete(RecoveryJournal.FolderFor(id), recursive: true);
        FromAnotherPc(unsaved);
        string file = Path.Join(unsaved, UnsavedMirror.FileName);
        JsonObject mirror = Read(file);
        mirror["disks"]?[0]?.AsObject()["medium"] = "../../escaped";
        File.WriteAllText(file, mirror.ToJsonString());
        MachineFileStart start = MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders);
        start.Problems.Should().Contain(problem => problem.Contains("cannot be taken"));
        RecoveryJournal.Keeps(id).Should().BeFalse();
        Directory.EnumerateFiles(Path.GetDirectoryName(RecoveryJournal.Root) ?? "", "escaped*", SearchOption.AllDirectories)
            .Should().BeEmpty();
    }

    /// <summary>
    ///  Another PC's copy that this PC does not take, as it keeps unsaved media of its own or the copy has not all
    ///  arrived, stays that PC's however often this PC runs the machine.
    /// </summary>
    [TestMethod]
    public void ACopyNotTakenStaysTheOtherPcs()
    {
        (string path, string id) = Machine(Path.Join(_root, "Machines", "Work"));
        string dsk = Path.Join(_root, "Machines", "Work", "Disks", "game.dsk");
        Stop(id, path, Changed(dsk));
        UnsavedMirror.Mirror(path, Places).Should().Be("mirrored");
        string unsaved = Path.Join(_root, "Machines", "Work", UnsavedMirror.FolderName);
        FromAnotherPc(unsaved);

        MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders).Problems
            .Should().Contain(problem => problem.Contains("that the copy did not come from"));

        Stop(id, path, Changed(dsk));
        UnsavedMirror.Mirror(path, Places).Should().Be("pending", "this PC ran, but did not take the copy");

        // Saved here, this PC keeps nothing, but one of the copy's files is still an older one: nothing is taken.
        RecoveryJournal saved = RecoveryJournal.Open(id, [], machineFile: path) ?? throw new InvalidOperationException();
        saved.Commit([], close: true);
        foreach (string copy in Directory.EnumerateFiles(unsaved, "*.woz")) { File.WriteAllText(copy, "older"); }
        MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders).Problems
            .Should().Contain(problem => problem.Contains("has not all arrived"));

        RecoveryJournal.Keeps(id).Should().BeFalse();
        UnsavedMirror.Mirror(path, Places).Should().Be("pending");
        File.Exists(Path.Join(unsaved, UnsavedMirror.FileName)).Should().BeTrue();
    }

    /// <summary>
    ///  A copy another PC wrote from the one this PC wrote, after it took and ran it, replaces this PC's media when this
    ///  PC has not run the machine since; then it is this PC's own, and not copied back until it changes. A copy of
    ///  nothing, as when the other PC saved them, lets this PC's go.
    /// </summary>
    [TestMethod]
    public void ACopyGoesBackAndForth()
    {
        (string path, string id) = Machine(Path.Join(_root, "Machines", "Work"));
        string dsk = Path.Join(_root, "Machines", "Work", "Disks", "game.dsk");
        Stop(id, path, Changed(dsk));
        UnsavedMirror.Mirror(path, Places).Should().Be("mirrored");
        string unsaved = Path.Join(_root, "Machines", "Work", UnsavedMirror.FolderName);
        string file = Path.Join(unsaved, UnsavedMirror.FileName);
        string mine = (string?)Read(file)["revision"] ?? "";

        // The other PC took it and ran: its copy comes from this PC's.
        FromAnotherPc(unsaved, from: mine);
        MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders).Problems
            .Should().Contain(problem => problem.Contains("taken from its Unsaved folder"));

        Directory.EnumerateFiles(Path.Join(RecoveryJournal.FolderFor(id), "Media")).Should().ContainSingle(
            "the snapshot the copy replaced is let go");

        RecoveryJournal.Keeps(id).Should().BeTrue();
        UnsavedMirror.Mirror(path, Places).Should().Be("unchanged", "the journal is as the copy it was taken from");

        // The other PC saved them: a copy of nothing.
        string theirs = (string?)Read(file)["revision"] ?? "";
        JsonObject mirror = Read(file);
        mirror["disks"] = new JsonArray();
        mirror["revision"] = $"{Guid.NewGuid():N}";
        mirror["base"] = theirs;
        File.WriteAllText(file, mirror.ToJsonString());
        MachineFileStart.From(new JsonObject { ["machineFile"] = path }, Folders).Problems
            .Should().Contain(problem => problem.Contains("lets go of its own"));

        RecoveryJournal.Keeps(id).Should().BeFalse();
    }

    /// <summary>
    ///  This PC's id is kept in local data, and one there that cannot be read is replaced.
    /// </summary>
    [TestMethod]
    public void ThePcKeepsItsId()
    {
        string localData = Path.Join(_root, "Local");
        string id = UnsavedMirror.PcId(localData);
        UnsavedMirror.PcId(localData).Should().Be(id);
        File.WriteAllText(Path.Join(localData, "pc.json"), "");
        string made = UnsavedMirror.PcId(localData);
        made.Should().NotBe(id);
        UnsavedMirror.PcId(localData).Should().Be(made);
    }

    /// <summary>
    ///  A copy's extension is its image's where the snapshot is an image file.
    /// </summary>
    [TestMethod]
    public void CopiesHaveTheirImagesExtensions()
    {
        UnsavedMirror.ExtensionOf(WozDisk.SnapshotKind).Should().Be("woz");
        UnsavedMirror.ExtensionOf(Media.Atari.AtariDisk.SnapshotKind).Should().Be("atr");
        UnsavedMirror.ExtensionOf(Media.Acorn.AcornTape.SnapshotKind).Should().Be("uef");
        UnsavedMirror.ExtensionOf(TwoImgContainer.SnapshotKind).Should().Be("2mg");
        UnsavedMirror.ExtensionOf("").Should().Be("bin");
    }

    // A machine file in a folder of its own, with a DOS 3.3 image in its Disks folder, and its id.
    private static (string Path, string Id) Machine(string folder)
    {
        Directory.CreateDirectory(Path.Join(folder, "Disks"));
        byte[] bytes = new byte[35 * 4096];
        new Random(7).NextBytes(bytes);
        File.WriteAllBytes(Path.Join(folder, "Disks", "game.dsk"), bytes);
        MachineFile file = MachineFile.Create("Work", "apple2-iie");
        file.State = new JsonObject
        {
            ["cards"] = new JsonObject { ["6"] = "diskII16" },
            ["media"] = new JsonObject { ["disk1"] = new JsonObject { ["path"] = "Disks/game.dsk" } },
        };

        string path = Path.Join(folder, "Work.machine.retrocore");
        file.Save(path);
        return (path, file.Id);
    }

    // The image in a Disk II drive, changed as the machine would change it.
    private static Apple2FloppyDrive Changed(string dsk)
    {
        Apple2FloppyDrive drive = Floppy(dsk);
        drive.Disk?.MarkChanged();
        return drive;
    }

    // Ends a session cleanly, as the debug host does, keeping the drive's changed disk.
    private static void Stop(string id, string machineFile, Apple2FloppyDrive drive)
    {
        RecoveryJournal journal = RecoveryJournal.Open(id, [], machineFile: machineFile)
            ?? throw new InvalidOperationException("The journal is taken.");

        journal.Commit(MediaActions.Journal([drive], journal), close: true);
    }

    // A Disk II drive with a sector image in it, read and registered as the debug host does.
    private static Apple2FloppyDrive Floppy(string path)
    {
        DiskIIController controller = new();
        controller.SetFirmware(new DiskIIFirmware(new byte[256], new byte[256]));
        Apple2FloppyDrive floppy = new(controller, drive: 1, "disk1", "Drive 1", "drive", "controller");
        byte[] bytes = File.ReadAllBytes(path);
        LoadedDisk loaded = DiskIIImage.Load(bytes, ".dsk", writable: true);
        MediaActions.Register(loaded.Disk, path, loaded.Codec, bytes);
        floppy.Insert(loaded.Disk, path, "DSK");
        return floppy;
    }

    private static void Copy(string from, string to)
    {
        foreach (string file in Directory.EnumerateFiles(from, "*", SearchOption.AllDirectories))
        {
            string target = Path.Join(to, Path.GetRelativePath(from, file));
            Directory.CreateDirectory(Path.GetDirectoryName(target) ?? to);
            File.Copy(file, target);
        }
    }

    // Makes a copy as another PC wrote it, as its writer and revision say, from the copy given, if any.
    private static void FromAnotherPc(string unsaved, string? from = null)
    {
        string file = Path.Join(unsaved, UnsavedMirror.FileName);
        JsonObject mirror = Read(file);
        mirror["writer"] = $"{Guid.NewGuid():N}";
        mirror["revision"] = $"{Guid.NewGuid():N}";
        mirror["base"] = from;
        File.WriteAllText(file, mirror.ToJsonString());
    }

    private static JsonObject Mirroring(bool on) => new() { ["media"] = new JsonObject { ["mirrorUnsaved"] = on } };

    private static JsonObject Read(string path) =>
        JsonNode.Parse(File.ReadAllText(path)) as JsonObject ?? throw new InvalidDataException($"{path} is not an object.");
}
