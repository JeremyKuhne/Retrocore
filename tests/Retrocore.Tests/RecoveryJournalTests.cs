// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Alto;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Altair;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Diagnostics;
using System.Globalization;
using System.IO.Compression;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The recovery journal: a machine's changed disks, in its
///  drives and ejected from them, are kept in local data as they change and as it stops, and go back in their drives,
///  still changed against their images, when it starts again; a disk saved leaves it, and one that cannot go back
///  stays in it.
/// </summary>
[TestClass]
public sealed class RecoveryJournalTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly Lazy<Apple2Roms> s_roms = new(() => SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-journal-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  A changed disk kept as the machine stops goes back in its drive in the next machine, as the machine left it and
    ///  changed against its image as it was read; saved, it leaves the journal with its snapshot.
    /// </summary>
    [TestMethod]
    public void AKeptDiskComesBackChangedAndLeavesOnceSaved()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, string image) = Drive("kept.po");
        Write(drive, block: 7, 0x42);
        Stop(Open(id), drive);

        Apple2SimpleDisk35Drive next = Again(image);
        RecoveryJournal journal = Open(id);
        journal.Kept.Should().HaveCount(1);
        MediaActions.Recover([next], journal).Should().BeEmpty();
        next.Media?.Changed.Should().BeTrue("the disk is still changed against its image");
        Block(next, 7).Should().AllSatisfy(value => value.Should().Be(0x42));
        MediaActions.Source(next.Medium ?? throw new InvalidOperationException("The drive is empty."))?.Path.Should().Be(image);
        MediaActions.Device(next, "differences", [])?["differences"]?["summary"]?.GetValue<string>().Should().Be("block 7");

        MediaActions.Device(next, "save", [])?.String("outcome").Should().Be("saved");
        Stop(journal, next);
        Disks(id).Should().BeEmpty();
        Snapshots(id).Should().BeEmpty("a saved disk's snapshots go with it");
    }

    /// <summary>
    ///  A Disk II disk is kept as WOZ2 and comes back with the codec its image was read with, so it saves to its
    ///  <c>.dsk</c> in the same sector order, or to its <c>.d13</c>.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    /// <param name="sectors">Its sectors a track.</param>
    [TestMethod]
    [DataRow("dsk", 16)]
    [DataRow("d13", 13)]
    public void ADiskIIDiskComesBackWithItsImagesCodec(string extension, int sectors)
    {
        string id = Id();
        string dsk = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.{extension}");
        byte[] bytes = new byte[35 * sectors * 256];
        new Random(5).NextBytes(bytes);
        File.WriteAllBytes(dsk, bytes);
        Apple2FloppyDrive floppy = Floppy(dsk);
        floppy.Disk?.MarkChanged();
        Stop(Open(id), floppy);
        Disks(id).Single()?["kind"]?.GetValue<string>().Should().Be(WozDisk.SnapshotKind);

        Apple2FloppyDrive next = Floppy(dsk);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next], journal).Should().BeEmpty();
        next.Media?.Changed.Should().BeTrue();
        MediaActions.Source(next.Disk ?? throw new InvalidOperationException("The drive is empty."))?.Codec
            .Should().BeOfType<SectorImageCodec>().Which.Format.Should().Be(extension.ToUpperInvariant());

        MediaActions.Device(next, "save", [])?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(dsk).Should().Equal(bytes, "the disk is the image it was read from, in its order");
        Stop(journal, next);
    }

    /// <summary>
    ///  A checkpoint writes a disk's snapshot only when it changed since the last, and keeps one snapshot of each.
    /// </summary>
    [TestMethod]
    public void ACheckpointCopiesOnlyWhatChanged()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("checkpoint.po");
        RecoveryJournal journal = Open(id);
        Write(drive, block: 3, 0x11);
        journal.Commit(MediaActions.Journal([drive], journal));
        string[] first = Snapshots(id);
        first.Should().HaveCount(1);

        journal.Commit(MediaActions.Journal([drive], journal));
        Snapshots(id).Should().Equal(first, "the disk did not change");

        Write(drive, block: 4, 0x22);
        journal.Commit(MediaActions.Journal([drive], journal));
        string[] second = Snapshots(id);
        second.Should().HaveCount(1).And.NotEqual(first, "a new snapshot replaces the old once the journal names it");
        Stop(journal, drive);
    }

    /// <summary>
    ///  A changed disk the machine ejected is kept under its drive, by its ejected id, and comes back there.
    /// </summary>
    [TestMethod]
    public void AnEjectedDiskComesBackUnderItsDrive()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, string image) = Drive("ejected.po");
        Write(drive, block: 9, 0x33);
        drive.EjectByProgram();
        string ejected = MediaActions.Ejected(drive).Single().Id;
        Stop(Open(id), drive);
        Disks(id).Single()?["ejected"]?["id"]?.GetValue<string>().Should().Be(ejected);

        Apple2SimpleDisk35Drive next = Again(image);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next], journal).Should().BeEmpty();
        KeptDisk kept = MediaActions.Ejected(next).Single();
        kept.Id.Should().Be(ejected);
        kept.Medium.IsDirty.Should().BeTrue();
        next.Media?.Changed.Should().BeFalse("the drive has its image, unchanged");
        Stop(journal, next);
    }

    /// <summary>
    ///  A kept disk that cannot go back, as when the machine has no drive for it now, stays in the journal as it was.
    /// </summary>
    [TestMethod]
    public void ADiskThatCannotGoBackStays()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("stays.po");
        Write(drive, block: 2, 0x44);
        Stop(Open(id), drive);
        string[] snapshots = Snapshots(id);

        RecoveryJournal journal = Open(id);
        MediaActions.Recover([], journal).Should().ContainSingle().Which.Should().Contain("could not be put back");
        Stop(journal);
        Disks(id).Should().HaveCount(1);
        Snapshots(id).Should().Equal(snapshots);
    }

    /// <summary>
    ///  A running session keeps its journal: another session of the same machine gets none until it stops.
    /// </summary>
    [TestMethod]
    public void ARunningSessionKeepsItsJournal()
    {
        string id = Id();
        RecoveryJournal first = Open(id);
        RecoveryJournal.Open(id, []).Should().BeNull();
        first.Commit([], close: true);
        Open(id).Commit([], close: true);
    }

    /// <summary>
    ///  A journal that cannot be read is set aside with its snapshots, which no later commit removes.
    /// </summary>
    [TestMethod]
    public void AnUnreadableJournalIsSetAsideWithItsDisks()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("unreadable.po");
        Write(drive, block: 1, 0x55);
        Stop(Open(id), drive);
        string snapshot = Snapshots(id).Single();
        string folder = Path.Join(RecoveryJournal.Root, id);
        File.WriteAllText(Path.Join(folder, "journal.json"), "{ not json");

        List<string> problems = [];
        RecoveryJournal journal = RecoveryJournal.Open(id, problems) ?? throw new InvalidOperationException("The journal is taken.");
        problems.Should().ContainSingle().Which.Should().Contain("could not be read");
        journal.Kept.Should().BeEmpty();
        Stop(journal);

        string aside = Directory.EnumerateDirectories(folder, "Unreadable-*").Single();
        File.Exists(Path.Join(aside, "Media", snapshot)).Should().BeTrue("the disk is kept beside the journal it was in");
        File.ReadAllText(Path.Join(aside, "journal.json")).Should().Be("{ not json");
    }

    /// <summary>
    ///  Setting a journal aside that was interrupted, its snapshots moved and its journal not yet, is set aside again by
    ///  the next open, into a folder of its own; neither is deleted.
    /// </summary>
    [TestMethod]
    public void AnInterruptedSetAsideKeepsBoth()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("interrupted.po");
        Write(drive, block: 1, 0x5A);
        Stop(Open(id), drive);
        string snapshot = Snapshots(id).Single();
        string folder = Path.Join(RecoveryJournal.Root, id);
        File.WriteAllText(Path.Join(folder, "journal.json"), "{ not json");
        string first = Path.Join(folder, "Unreadable-00000000000000000000");
        Directory.CreateDirectory(first);
        Directory.Move(Path.Join(folder, "Media"), Path.Join(first, "Media"));

        List<string> problems = [];
        RecoveryJournal journal = RecoveryJournal.Open(id, problems) ?? throw new InvalidOperationException("The journal is taken.");
        problems.Should().ContainSingle().Which.Should().Contain("could not be read");
        Stop(journal);
        File.Exists(Path.Join(first, "Media", snapshot)).Should().BeTrue();
        string[] asides = [.. Directory.EnumerateDirectories(folder, "Unreadable-*")];
        asides.Should().HaveCount(2);
        string second = asides.Single(aside => aside != first);
        File.ReadAllText(Path.Join(second, "journal.json")).Should().Be("{ not json");
    }

    /// <summary>
    ///  A commit removes only snapshots it wrote or put back, never a file no entry it knows names, as the snapshot of
    ///  an entry kept as it was.
    /// </summary>
    [TestMethod]
    public void ACommitLeavesSnapshotsItDoesNotKnow()
    {
        string id = Id();
        RecoveryJournal journal = Open(id);
        string stray = Path.Join(RecoveryJournal.Root, id, "Media", "stray.woz");
        File.WriteAllText(stray, "a disk");
        Stop(journal);
        File.Exists(stray).Should().BeTrue();
    }

    /// <summary>
    ///  A journal that reads as JSON but not as a journal is set aside too, never taken for an empty one.
    /// </summary>
    /// <param name="text">The journal's text.</param>
    [TestMethod]
    [DataRow("{}")]
    [DataRow("""{ "disks": {} }""")]
    [DataRow("""{ "disks": [1] }""")]
    public void AJournalOfTheWrongShapeIsSetAside(string text)
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("shape.po");
        Write(drive, block: 1, 0x66);
        Stop(Open(id), drive);
        File.WriteAllText(Path.Join(RecoveryJournal.Root, id, "journal.json"), text);

        List<string> problems = [];
        RecoveryJournal journal = RecoveryJournal.Open(id, problems) ?? throw new InvalidOperationException("The journal is taken.");
        problems.Should().ContainSingle().Which.Should().Contain("could not be read");
        Stop(journal);
        Directory.EnumerateDirectories(Path.Join(RecoveryJournal.Root, id), "Unreadable-*").Should().ContainSingle();
    }

    /// <summary>
    ///  Two disks kept for one drive, as when one could not go back and another changed there since, never replace
    ///  each other: the first goes back, and the second stays in the journal.
    /// </summary>
    [TestMethod]
    public void TwoDisksKeptForOneDriveBothStay()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, string image) = Drive("twice.po");
        Write(drive, block: 1, 0x77);
        Stop(Open(id), drive);

        // The drive is gone for a launch, then back with another changed disk.
        RecoveryJournal without = Open(id);
        MediaActions.Recover([], without).Should().ContainSingle();
        Apple2SimpleDisk35Drive other = Again(image);
        Write(other, block: 2, 0x88);
        Stop(without, other);
        Disks(id).Should().HaveCount(2);

        Apple2SimpleDisk35Drive next = Again(image);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next], journal).Should().ContainSingle().Which.Should().Contain("went back in it");
        Stop(journal, next);
        Disks(id).Should().HaveCount(2, "neither disk is dropped");
        Snapshots(id).Should().HaveCount(2);
    }

    /// <summary>
    ///  An entry with a field of the wrong type stays in the journal, the disk going nowhere, and the entries after it
    ///  still go back.
    /// </summary>
    [TestMethod]
    public void ABadEntryStaysAndTheRestGoBack()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, string image) = Drive("bad.po");
        Write(drive, block: 1, 0x99);
        Stop(Open(id), drive);
        string journalPath = Path.Join(RecoveryJournal.Root, id, "journal.json");
        JsonObject root = JsonNode.Parse(File.ReadAllText(journalPath))?.AsObject() ?? throw new InvalidOperationException("No journal.");
        JsonArray disks = root["disks"]?.AsArray() ?? throw new InvalidOperationException("No disks.");
        JsonObject good = disks[0]?.AsObject() ?? throw new InvalidOperationException("No disk.");
        JsonObject badLabel = (JsonObject)good.DeepClone();
        badLabel["label"] = new JsonObject();
        JsonObject badBaseline = (JsonObject)good.DeepClone();
        badBaseline["drive"] = "nowhere";
        (badBaseline["source"]?["baseline"]?.AsObject() ?? throw new InvalidOperationException("No baseline."))["length"] = "long";
        // A snapshot named by a number, which no commit can take for a file name.
        JsonObject badFile = (JsonObject)good.DeepClone();
        badFile["file"] = 5;
        disks.Insert(0, badFile);
        disks.Insert(0, badLabel);
        disks.Insert(1, badBaseline);
        File.WriteAllText(journalPath, root.ToJsonString());

        Apple2SimpleDisk35Drive next = Again(image);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next], journal).Should().HaveCount(3);
        next.Media?.Changed.Should().BeTrue("the good entry went back");
        Stop(journal, next);
        Disks(id).Should().HaveCount(4, "the bad entries stay as they were");
        Snapshots(id).Should().NotBeEmpty();
    }

    /// <summary>
    ///  A journal whose session did not end cleanly, with no process holding it, is found with its machine's name and
    ///  disks; recovering it keeps the disks and stops offering it, and a clean or running one is never offered.
    /// </summary>
    [TestMethod]
    public void AnUncleanSessionIsFoundAndRecovered()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, string image) = Drive("crashed.po");
        Write(drive, block: 1, 0x21);
        RecoveryJournal running = RecoveryJournal.Open(id, [], "Apple IIe for Work") ?? throw new InvalidOperationException("The journal is taken.");
        running.Commit(MediaActions.Journal([drive], running));
        Offered(id).Should().BeNull("a running session keeps its journal");

        // The process ends without closing it: the system lets go of its lock, and its session says it did not end.
        Crash(running);
        JsonObject offered = Offered(id) ?? throw new InvalidOperationException("The session is not offered.");
        offered.String("name").Should().Be("Apple IIe for Work");
        offered["disks"]?.AsArray().Select(disk => disk?.GetValue<string>()).Should().Equal(image);
        offered.String("kept").Should().NotBeNull();
        (offered["tapes"]?.GetValue<int>()).Should().Be(0, "a disk is not a tape");

        RecoveryJournal.Resolve(new JsonObject { ["id"] = id, ["action"] = "recover" });
        Offered(id).Should().BeNull("a recovered session is not offered again");
        Disks(id).Should().HaveCount(1, "its disk is kept for the next launch");
    }

    /// <summary>
    ///  Discarding a session's disks removes its journal and the snapshots it names, and no other file.
    /// </summary>
    [TestMethod]
    public void DiscardingAnUncleanSessionLetsItsDisksGo()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("discarded.po");
        Write(drive, block: 1, 0x31);
        RecoveryJournal running = Open(id);
        running.Commit(MediaActions.Journal([drive], running));
        Crash(running);
        string stray = Path.Join(RecoveryJournal.Root, id, "Media", "stray.woz");
        File.WriteAllText(stray, "a disk");

        RecoveryJournal.Resolve(new JsonObject { ["id"] = id, ["action"] = "discard" });
        Offered(id).Should().BeNull();
        File.Exists(Path.Join(RecoveryJournal.Root, id, "journal.json")).Should().BeFalse();
        Snapshots(id).Should().Equal("stray.woz");
    }

    /// <summary>
    ///  A discard names the journal it asked about: once the machine kept its disks again, the discard lets nothing
    ///  go and says so, and the journal as it is now, found by its id, can be asked about again.
    /// </summary>
    [TestMethod]
    public void ADiscardAskedAboutAnEarlierJournalLetsNothingGo()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("asked.po");
        Write(drive, block: 1, 0x51);
        RecoveryJournal running = Open(id);
        running.Commit(MediaActions.Journal([drive], running));
        Crash(running);
        string asked = Offered(id)?.String("revision") ?? throw new InvalidOperationException("Not offered.");

        // The machine runs again, changes its disk, and stops cleanly.
        RecoveryJournal again = Open(id);
        Write(drive, block: 2, 0x52);
        Stop(again, drive);
        Offered(id).Should().BeNull("a clean stop is not offered as a crash");
        JsonObject now = RecoveryJournal.Unclean(new JsonObject
        {
            ["id"] = id
        }).OfType<JsonObject>().Single();

        now.String("revision").Should().NotBe(asked);

        JsonObject stale = new() { ["id"] = id, ["action"] = "discard", ["revision"] = asked };
        RecoveryJournal.Resolve(stale).String("outcome").Should().Be("changed");
        Disks(id).Should().HaveCount(1, "the disk kept since stays");
        JsonObject current = new() { ["id"] = id, ["action"] = "discard", ["revision"] = now.String("revision") };
        RecoveryJournal.Resolve(current).String("outcome").Should().BeNull();
        File.Exists(Path.Join(RecoveryJournal.Root, id, "journal.json")).Should().BeFalse();
    }

    /// <summary>
    ///  The off machine opens a journal without taking it for a session: what its last session said stays, so a
    ///  session that did not end cleanly is still offered after the off machine showed its disks.
    /// </summary>
    [TestMethod]
    public void TheOffMachineLeavesTheSessionAsItWas()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, string image) = Drive("looked.po");
        Write(drive, block: 1, 0x41);
        RecoveryJournal running = Open(id);
        running.Commit(MediaActions.Journal([drive], running));
        Crash(running);

        RecoveryJournal looking = RecoveryJournal.Open(id, [], claim: false) ?? throw new InvalidOperationException("The journal is taken.");
        Apple2SimpleDisk35Drive off = Again(image);
        MediaActions.Recover([off], looking).Should().BeEmpty();
        off.Media?.Changed.Should().BeTrue();
        MediaActions.IsKept(off.Medium ?? throw new InvalidOperationException("The drive is empty.")).Should().BeTrue();
        looking.Commit(MediaActions.Journal([off], looking), close: true);
        Offered(id).Should().NotBeNull("only a person's choice, or a session, ends the offer");
    }

    /// <summary>
    ///  A disk the journal kept whose launch image is gone shows in its drive on the machine while off, which is built
    ///  with the drive empty for it, and saves over where its image was once asked; a gone image the journal keeps no
    ///  disk of still fails the machine.
    /// </summary>
    [TestMethod]
    public void AKeptDiskWhoseImageIsGoneShowsAndSavesWhileOff()
    {
        string id = Id();
        FloppyDisk blank = new();
        foreach (int number in Enumerable.Range(1, 10))
        {
            blank.Add(0, 0, new FloppySector(0, 0, (byte)number, new byte[256], doubleDensity: false));
        }

        string image = Path.Join(s_root, $"gone-{Guid.NewGuid():N}.dmk");
        File.WriteAllBytes(image, DmkFormat.Write(blank));
        JsonObject configuration = new()
        {
            ["machine"] = "trs80-model1",
            ["disks"] = new JsonArray(image),
            ["recoveryId"] = id,
        };

        Trs80DebugTarget running = Trs80DebugTarget.Launch((JsonObject)configuration.DeepClone());
        FloppyDisk disk = running.Machine.Drives[0].Disk ?? throw new InvalidOperationException("The drive is empty.");
        disk.Write(disk.Track(0, 0)[4], [.. Enumerable.Repeat((byte)0x42, 256)], 0xFB);
        Stop(Open(id), running.Machine.Drives[0]);
        File.Delete(image);

        JsonObject describe = new() { ["configuration"] = configuration.DeepClone() };
        JsonObject off = OffMachine.Describe(describe);
        JsonObject media = Device(off, "disk0").Object("media") ?? throw new InvalidOperationException("The drive is empty while off.");
        media.Bool("changed").Should().BeTrue();
        media.Bool("kept").Should().BeTrue();
        (media.Object("source")?.Bool("stale")).Should().BeTrue("its image is gone");
        string problems = string.Join(" | ", off.Array("problems")?.Select(problem => problem?.GetValue<string>()) ?? []);
        problems.Should().Contain($"{image} is gone", "the problems say the image is gone");

        // Save asks first, as the file is not the one the disk was read from; agreeing writes it where it was.
        JsonObject conflict = OffMachine.Change(Save(configuration, media.Int("generation")));
        conflict.String("outcome").Should().Be("conflict");
        conflict["current"].Should().BeNull("there is no file there now");
        JsonObject again = Save(configuration, Device(conflict, "disk0").Object("media")?.Int("generation"));
        (again["arguments"] as JsonObject)?.Add("overwrite", new JsonObject { ["sha256"] = null });
        OffMachine.Change(again).String("outcome").Should().Be("saved");
        DmkFormat.ReadSnapshot(File.ReadAllBytes(image)).Track(0, 0)[4].Data.ToArray().Should().AllBeEquivalentTo((byte)0x42);
        Disks(id).Should().BeEmpty("a saved disk leaves the journal");

        // With nothing kept of it, a gone image is the launch's to fail.
        File.Delete(image);
        JsonObject failing = new() { ["configuration"] = configuration.DeepClone() };
        Action without = () => OffMachine.Describe(failing);
        without.Should().Throw<IOException>();
    }

    /// <summary>
    ///  A launch whose image is gone, of a disk the journal kept, starts with the kept disk in its drive and says the
    ///  image is gone; with nothing kept of it, the launch fails as before.
    /// </summary>
    [TestMethod]
    public void ALaunchWhoseImageIsGoneStartsWithTheKeptDisk()
    {
        string id = Id();
        FloppyDisk blank = new();
        foreach (int number in Enumerable.Range(1, 10))
        {
            blank.Add(0, 0, new FloppySector(0, 0, (byte)number, new byte[256], doubleDensity: false));
        }

        string image = Path.Join(s_root, $"gone-{Guid.NewGuid():N}.dmk");
        File.WriteAllBytes(image, DmkFormat.Write(blank));
        JsonObject configuration = new()
        {
            ["machine"] = "trs80-model1",
            ["disks"] = new JsonArray(image),
            ["recoveryId"] = id,
            ["stopOnEntry"] = true,
        };

        Trs80DebugTarget running = Trs80DebugTarget.Launch((JsonObject)configuration.DeepClone());
        FloppyDisk disk = running.Machine.Drives[0].Disk ?? throw new InvalidOperationException("The drive is empty.");
        disk.Write(disk.Track(0, 0)[4], [.. Enumerable.Repeat((byte)0x42, 256)], 0xFB);
        Stop(Open(id), running.Machine.Drives[0]);
        configuration["romDirectory"] = s_root;
        OffMachine.WithoutGoneImages(configuration, [], out RecoveryJournal? untouched).Should().BeSameAs(configuration);
        untouched.Should().BeNull("a launch whose files and folders are all there does not open the journal");
        configuration.Remove("romDirectory");
        File.Delete(image);

        // The launch holds the journal it looked at until it claims it, so no other session takes it meanwhile.
        JsonObject without = OffMachine.WithoutGoneImages(configuration, [], out RecoveryJournal? looked);
        JsonArray left = without.Array("disks") ?? throw new InvalidOperationException("The launch lost its disks.");
        left[0].Should().BeNull("the gone image leaves its drive empty");
        RecoveryJournal held = looked ?? throw new InvalidOperationException("The journal was not looked at.");
        RecoveryJournal.Open(id, [], claim: false).Should().BeNull("the launch holds it");
        held.Release();

        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
            client.Request("launch", (JsonObject)configuration.DeepClone());
            string said = "";
            while (!said.Contains($"{image} is gone", StringComparison.Ordinal))
            {
                said = client.Event("output").String("output") ?? "";
            }

            JsonObject media = Device(client.Request("retro/devices", []), "disk0").Object("media") ?? throw new InvalidOperationException("The drive is empty.");
            media.Bool("changed").Should().BeTrue("the kept disk is back in its drive");
            (media.Object("source")?.Bool("stale")).Should().BeTrue("its image is gone");
            client.Request("disconnect", []);
        }

        // A journal that keeps nothing of it leaves the gone image to fail the launch, which lets the journal go.
        string empty = Id();
        configuration["recoveryId"] = empty;
        using DapTestClient failing = new();
        failing.Request("initialize", []);
        failing.Fails("launch", (JsonObject)configuration.DeepClone()).Should().Contain(Path.GetFileName(image));
        RecoveryJournal? free = RecoveryJournal.Open(empty, [], claim: false);
        free.Should().NotBeNull("the failed launch let go of the journal it looked at");
        free?.Release();
    }

    /// <summary>
    ///  A gone image is left out only where that empties a drive: null in a list; an Apple II's floppy
    ///  <c>diskImage</c>, by either of the machine's names, keeping its Disk II and a <c>.d13</c>'s 13-sector card; its
    ///  block <c>diskImage</c>, keeping the Retrocore Block Controller empty, or the Disk II its ROM dumps ask for; not
    ///  a floppy the launch gives the Block Controller, nor an Atari's <c>executable</c>, nor an image still there.
    /// </summary>
    [TestMethod]
    public void AGoneImageIsLeftOutOnlyWhereThatEmptiesADrive()
    {
        string gone = Path.Join(s_root, $"gone-{Guid.NewGuid():N}");
        string here = Path.Join(s_root, $"here-{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(here, []);
        string[] kept = [gone + ".dsk", gone + ".d13", gone + ".po", gone + ".atr", here];

        List<string> problems = [];
        JsonObject listedLaunch = Launch("coco", "disks", new JsonArray(here, gone + ".dsk"));
        JsonObject listed = OffMachine.WithoutGoneImages(listedLaunch, kept, problems);
        JsonArray disks = listed["disks"] as JsonArray ?? [];
        disks.Count.Should().Be(2);
        disks[0]?.GetValue<string>().Should().Be(here);
        disks[1].Should().BeNull("the drive is empty for the kept disk");
        problems.Should().ContainSingle();

        JsonObject floppyLaunch = Launch("apple2e", "diskImage", gone + ".dsk");
        JsonObject floppy = OffMachine.WithoutGoneImages(floppyLaunch, kept, []);
        floppy.ContainsKey("diskImage").Should().BeFalse();
        floppy.String("diskController").Should().Be("diskII");
        floppy.ContainsKey("diskSectors").Should().BeFalse();

        JsonObject thirteenLaunch = Launch("apple2", "diskImage", gone + ".d13");
        JsonObject thirteen = OffMachine.WithoutGoneImages(thirteenLaunch, kept, []);
        thirteen.Int("diskSectors").Should().Be(13);

        JsonObject blockLaunch = Launch("apple2", "diskImage", gone + ".po");
        JsonObject block = OffMachine.WithoutGoneImages(blockLaunch, kept, []);
        block.ContainsKey("diskImage").Should().BeFalse();
        block.String("diskController").Should().Be("blockController", "slot 7's card stays, empty");
        block.ContainsKey("diskSectors").Should().BeFalse();

        JsonObject dumpsLaunch = Launch("apple2e", "diskImage", gone + ".po");
        dumpsLaunch["diskBootRom"] = here;
        JsonObject dumps = OffMachine.WithoutGoneImages(dumpsLaunch, kept, []);
        dumps.ContainsKey("diskImage").Should().BeFalse();
        dumps.String("diskController").Should().Be("diskII", "the launch's ROM dumps make the Disk II");

        JsonObject atariLaunch = Launch("atari800", "executable", gone + ".atr");
        JsonObject atari = OffMachine.WithoutGoneImages(atariLaunch, kept, []);
        atari.String("executable").Should().Be(gone + ".atr", "the executable makes its drive");

        JsonObject controllerLaunch = Launch("apple2", "diskImage", gone + ".dsk");
        controllerLaunch["diskController"] = "blockController";
        JsonObject controller = OffMachine.WithoutGoneImages(controllerLaunch, kept, []);
        controller.String("diskImage").Should().Be(gone + ".dsk", "the launch names its controller");
        controller.String("diskController").Should().Be("blockController");

        JsonObject sharedLaunch = Launch("atari800", "disks", new JsonArray(gone + ".dsk"));
        sharedLaunch["executable"] = here;
        JsonObject shared = OffMachine.WithoutGoneImages(sharedLaunch, kept, []);
        ((shared["disks"] as JsonArray)?[0]?.GetValue<string>()).Should().Be(gone + ".dsk", "drive 1 is the executable's to refuse");
    }

    // A launch of a machine that names one image or list of them.
    private static JsonObject Launch(string machine, string name, JsonNode media)
    {
        JsonObject launch = new() { ["machine"] = machine };
        launch[name] = media;
        return launch;
    }

    // A save of a drive's disk on the machine while off.
    private static JsonObject Save(JsonObject configuration, int? generation) => new()
    {
        ["configuration"] = configuration.DeepClone(),
        ["request"] = "device",
        ["arguments"] = new JsonObject
        {
            ["id"] = "disk0",
            ["action"] = "save",
            ["generation"] = generation,
        },
    };

    // A device of a machine described while off.
    private static JsonObject Device(JsonObject machine, string id)
    {
        foreach (JsonObject device in (machine.Array("devices") ?? []).OfType<JsonObject>())
        {
            if (device.String("id") == id) { return device; }
        }

        throw new InvalidOperationException($"The machine has no {id}.");
    }

    // What the host offers for a journal whose session did not end cleanly, or null.
    private static JsonObject? Offered(string id) =>
        RecoveryJournal.Unclean().OfType<JsonObject>().FirstOrDefault(journal => journal.String("id") == id);

    // Ends a session as a process that stops without closing its journal does: its lock goes, and its session still
    // says it has not ended.
    private static void Crash(RecoveryJournal journal)
    {
        journal.Release();
        string session = Path.Join(RecoveryJournal.Root, journal.Id, "session.json");
        JsonObject json = JsonNode.Parse(File.ReadAllText(session))?.AsObject() ?? throw new InvalidOperationException("No session.");
        json["clean"].Should().NotBeNull();
        json["clean"]?.GetValue<bool>().Should().BeFalse();
    }

    /// <summary>
    ///  A checkpoint waits for a drive that is writing: the Disk II in its write mode is not snapshotted while the
    ///  checkpoint can wait, and the journal keeps the version it held; once it cannot wait, the disk is taken as it is
    ///  and marked as caught mid-write, in the journal and in the drive's row; once the drive stops, it is kept whole.
    /// </summary>
    [TestMethod]
    public void ACheckpointWaitsForADriveThatIsWriting()
    {
        string id = Id();
        string dsk = Path.Join(s_root, $"writing-{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(dsk, new byte[35 * 4096]);
        DiskIIController controller = new();
        Apple2FloppyDrive floppy = Floppy(dsk, controller);
        WozDisk disk = floppy.Disk ?? throw new InvalidOperationException("The drive is empty.");
        Guid medium = MediaActions.Source(disk)?.Id ?? throw new InvalidOperationException("The disk has no source.");
        RecoveryJournal journal = Open(id);
        Change(disk);
        journal.Commit(MediaActions.Journal([floppy], journal, idle: true));
        long first = journal.KeptOf(medium)?.Version ?? throw new InvalidOperationException("Not kept.");

        // The motor on and the card in its write mode: the drive is writing.
        controller.Read(0x9, 0);
        controller.Read(0xF, 0);
        floppy.Activity.Should().Be(DeviceActivity.Writing);
        Change(disk);
        List<JournalDisk> waiting = MediaActions.Journal([floppy], journal, idle: true);
        waiting.Single().Waiting.Should().BeTrue();
        waiting.Single().Snapshot.Should().BeNull();
        journal.Commit(waiting);
        journal.KeptOf(medium)?.Version.Should().Be(first, "the journal keeps the version it held");
        Disks(id).Single()?["midWrite"].Should().BeNull();

        // It can wait no longer: taken as it is, and said so.
        journal.Commit(MediaActions.Journal([floppy], journal, idle: false));
        JournalKept caught = journal.KeptOf(medium) ?? throw new InvalidOperationException("Not kept.");
        caught.Version.Should().Be(disk.Version);
        caught.MidWrite.Should().BeTrue();
        Disks(id).Single()?["midWrite"]?.GetValue<bool>().Should().BeTrue();
        JsonObject body = DeviceJson.Write([floppy]);
        MediaActions.Recovery(body, [floppy], journal, TimeSpan.FromSeconds(30));
        JsonNode? recovery = body["devices"]?[0]?["media"]?["recovery"];
        recovery?["midWrite"]?.GetValue<bool>().Should().BeTrue();
        recovery?["behind"]?.GetValue<bool>().Should().BeFalse();

        // The card out of its write mode: the next change is kept whole.
        controller.Read(0xE, 0);
        floppy.Activity.Should().NotBe(DeviceActivity.Writing);
        Change(disk);
        journal.Commit(MediaActions.Journal([floppy], journal, idle: true));
        journal.KeptOf(medium)?.MidWrite.Should().BeFalse();
        Disks(id).Single()?["midWrite"].Should().BeNull();
        Stop(journal, floppy);
    }

    /// <summary>
    ///  A tick takes a busy drive on its first look, including when it joins a pending request; a manual request
    ///  without a tick still waits for the drive to finish writing.
    /// </summary>
    /// <param name="tickFirst">Whether the timer starts the checkpoint.</param>
    /// <param name="tickWhileWaiting">Whether a tick and another request arrive during a manual checkpoint.</param>
    [TestMethod]
    [DataRow(true, false)]
    [DataRow(false, true)]
    [DataRow(false, false)]
    public void APeriodicCheckpointDoesNotWaitForAWritingDrive(bool tickFirst, bool tickWhileWaiting)
    {
        string id = Id();
        string dsk = Path.Join(s_root, $"tick-{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(dsk, new byte[35 * 4096]);
        DiskIIController controller = new();
        Apple2FloppyDrive floppy = Floppy(dsk, controller);
        WozDisk disk = floppy.Disk ?? throw new InvalidOperationException("The drive is empty.");
        Guid medium = MediaActions.Source(disk)?.Id ?? throw new InvalidOperationException("The disk has no source.");
        controller.Read(0x9, 0);
        controller.Read(0xF, 0);
        floppy.Activity.Should().Be(DeviceActivity.Writing);
        Change(disk);

        RecoveryJournal journal = Open(id);
        int looks = 0;
        Action? queueWhileWaiting = null;
        using JournalCheckpoints checkpoints = new(journal, take =>
        {
            JournalDisk taken = take([floppy], arg2: true).Single();
            bool waits = ++looks == 1 && !tickFirst;
            taken.Waiting.Should().Be(waits);
            if (waits)
            {
                taken.Snapshot.Should().BeNull();
                if (queueWhileWaiting is { } queue) { queue(); }
                else { controller.Read(0xE, 0); }
            }

            return [taken];
        }, kept: _ => { }, startTimer: false);

        if (tickWhileWaiting)
        {
            queueWhileWaiting = () =>
            {
                Thread queued = new(QueueRequests);
                queued.Start();
                queued.Join();
            };
        }

        if (tickFirst) { checkpoints.PeriodicCheckpoint(); }
        else { checkpoints.CheckpointAndWait(); }

        looks.Should().Be(tickFirst ? 1 : 2);
        JournalKept kept = journal.KeptOf(medium) ?? throw new InvalidOperationException("Not kept.");
        kept.Version.Should().Be(disk.Version);
        bool midWrite = tickFirst || tickWhileWaiting;
        kept.MidWrite.Should().Be(midWrite);
        JsonNode? mark = Disks(id).Single()?["midWrite"];
        if (midWrite) { (mark?.GetValue<bool>()).Should().BeTrue(); }
        else { mark.Should().BeNull(); }

        checkpoints.Close([floppy]);

        void QueueRequests()
        {
            checkpoints.PeriodicCheckpoint();
            checkpoints.Checkpoint();
        }
    }

    /// <summary>
    ///  A failed commit leaves a separately queued request to run, but does not retry the original request.
    /// </summary>
    /// <param name="queueTick">Whether a timer tick joins the in-flight checkpoint before capture.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void AFailedCheckpointPreservesOnlyNewDemand(bool queueTick)
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("failed-attempt.po");
        Write(drive, block: 1, 0x61);
        RecoveryJournal journal = Open(id);
        string index = Path.Join(RecoveryJournal.Root, id, "journal.json.tmp");
        using FileStream blocked = new(index, FileMode.Create, FileAccess.ReadWrite, FileShare.None);
        List<bool> failures = [];
        Action? queue = null;
        using JournalCheckpoints checkpoints = new(journal, take =>
        {
            if (failures.Count == 0) { queue?.Invoke(); }
            return take([drive], arg2: true);
        }, kept: attempt =>
        {
            failures.Add(attempt.Failure is not null);
            blocked.Dispose();
        }, startTimer: false);

        if (queueTick)
        {
            queue = () =>
            {
                Thread queued = new(checkpoints.PeriodicCheckpoint);
                queued.Start();
                queued.Join();
            };
        }

        checkpoints.Checkpoint();

        if (queueTick)
        {
            failures.Should().Equal(true, false);
            Disks(id).Should().ContainSingle();
        }
        else
        {
            failures.Should().Equal(true);
        }

        checkpoints.Close([drive]);
    }

    /// <summary>
    ///  A checkpoint that cannot capture a medium reports it as a failed journal checkpoint and reports recovery when
    ///  a later capture commits.
    /// </summary>
    [TestMethod]
    public void AFailedSnapshotIsReportedAndCanRecover()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("failed-snapshot.po");
        Write(drive, block: 1, 0x61);
        RecoveryJournal journal = Open(id);
        bool fail = true;
        List<string?> failures = [];
        using JournalCheckpoints checkpoints = new(
            journal,
            take =>
            {
                if (Volatile.Read(ref fail)) { throw new IOException("snapshot unavailable"); }
                return take([drive], arg2: true);
            },
            kept => failures.Add(kept.Failure),
            startTimer: false);

        checkpoints.CheckpointAndWait();
        journal.Failure.Should().Be("snapshot unavailable");
        failures.Should().Equal("snapshot unavailable");
        journal.Named.Should().BeEmpty();

        Volatile.Write(ref fail, value: false);
        checkpoints.CheckpointAndWait();
        journal.Failure.Should().BeNull();
        failures.Should().Equal("snapshot unavailable", null);
        Disks(id).Should().ContainSingle();
        checkpoints.Close([drive]);
    }

    /// <summary>
    ///  A commit that cannot be written leaves the previous one standing, says why, and the drive's row says recovery
    ///  is behind, until a commit goes through again.
    /// </summary>
    [TestMethod]
    public void AJournalThatCannotBeWrittenIsBehindUntilItCanAgain()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, _) = Drive("failing.po");
        Write(drive, block: 1, 0x61);
        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal([drive], journal));
        string before = File.ReadAllText(Path.Join(RecoveryJournal.Root, id, "journal.json"));
        Recovery(drive, journal)?["behind"]?.GetValue<bool>().Should().BeFalse();

        // The journal's next version cannot be written, as when the disk is full or access is denied.
        Write(drive, block: 2, 0x62);
        using (new FileStream(Path.Join(RecoveryJournal.Root, id, "journal.json.tmp"), FileMode.Create, FileAccess.ReadWrite, FileShare.None))
        {
            Action commit = () => journal.Commit(MediaActions.Journal([drive], journal));
            commit.Should().Throw<IOException>();
        }

        journal.Failure.Should().NotBeNull();
        File.ReadAllText(Path.Join(RecoveryJournal.Root, id, "journal.json")).Should().Be(before, "the previous commit stands");
        JsonNode? behind = Recovery(drive, journal);
        behind?["behind"]?.GetValue<bool>().Should().BeTrue();
        behind?["problem"]?.GetValue<string>().Should().Be(journal.Failure);
        behind?["lastCheckpoint"].Should().NotBeNull("the changes up to the last commit are kept");

        // Written again: the journal keeps the disk as it is now.
        journal.Commit(MediaActions.Journal([drive], journal));
        journal.Failure.Should().BeNull();
        Recovery(drive, journal)?["behind"]?.GetValue<bool>().Should().BeFalse();
        Stop(journal, drive);
        Disks(id).Single().Should().NotBeNull();
    }

    /// <summary>
    ///  A disk the journal held keeps when it was kept, and whether mid-write, as it goes back in its drive.
    /// </summary>
    [TestMethod]
    public void ADiskPutBackKeepsWhenItWasKept()
    {
        string id = Id();
        (Apple2SimpleDisk35Drive drive, string image) = Drive("when.po");
        Write(drive, block: 3, 0x71);
        Stop(Open(id), drive);
        string kept = Disks(id).Single()?["kept"]?.GetValue<string>() ?? throw new InvalidOperationException("Not kept.");

        Apple2SimpleDisk35Drive next = Again(image);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next], journal).Should().BeEmpty();
        Guid medium = MediaActions.Source(next.Disk ?? throw new InvalidOperationException("The drive is empty."))?.Id
            ?? throw new InvalidOperationException("The disk has no source.");

        journal.KeptOf(medium)?.When.Should().Be(DateTime.Parse(kept, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind).ToUniversalTime());
        Recovery(next, journal)?["lastCheckpoint"]?.GetValue<string>().Should().Be(kept);
        Stop(journal, next);
    }

    /// <summary>
    ///  The 3.5 drive says it has a disk the machine ejected until the host takes it, so the host can keep it at once.
    /// </summary>
    [TestMethod]
    public void TheDriveSaysItHasAnEjectedDiskUntilItIsTaken()
    {
        (Apple2SimpleDisk35Drive drive, _) = Drive("taken.po");
        drive.HasEjected.Should().BeFalse();
        Write(drive, block: 4, 0x81);
        drive.EjectByProgram();
        drive.HasEjected.Should().BeTrue();
        MediaActions.Ejected(drive).Should().ContainSingle();
        drive.HasEjected.Should().BeFalse();
    }

    /// <summary>
    ///  A disk a running program changes and ejects, with SmartPort's CONTROL eject, is kept in the journal while the
    ///  machine runs, rather than at the next checkpoint, and the next launch puts it back under its drive, changed.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void ADiskTheProgramEjectsIsKeptAsTheMachineRuns()
    {
        // A shorter checkpoint would keep the disk in time without the eject's own, and prove nothing.
        if (int.TryParse(Environment.GetEnvironmentVariable("RETROCORE_CHECKPOINT_SECONDS"), out int seconds) && seconds > 0)
        {
            Assert.Inconclusive("RETROCORE_CHECKPOINT_SECONDS is set, so the checkpoint is not 30 seconds away.");
        }

        string id = Id();
        string image = Path.Join(s_root, $"program-ejects-{Guid.NewGuid():N}.po");
        File.WriteAllBytes(image, new byte[1600 * 512]);
        const int Entry = 0x0300;
        const int Results = 0x0340;
        // The program, its lists, and the two errors it stores, $FF until it stores them.
        byte[] program = new byte[0x42];
        program[0x40] = program[0x41] = 0xFF;
        byte[] code =
        [
            0xA9, 0x5A,             // lda #$5A
            0x8D, 0x00, 0x20,       // sta $2000, the block's first byte
            0x20, 0x1F, 0xC5,       // jsr $C51F, slot 5's SmartPort entry
            0x02, 0x20, 0x03,       //   WRITE BLOCK, with its list at $0320
            0x8D, 0x40, 0x03,       // sta $0340, its error
            0x20, 0x1F, 0xC5,       // jsr $C51F
            0x04, 0x28, 0x03,       //   CONTROL, with its list at $0328
            0x8D, 0x41, 0x03,       // sta $0341, its error
            0x4C, 0x17, 0x03        // jmp $0317, waiting
        ];

        code.CopyTo(program, 0);
        byte[] write = [3, 1, 0x00, 0x20, 5, 0, 0];      // unit 1, the buffer at $2000, block 5
        write.CopyTo(program, 0x20);
        byte[] control = [3, 1, 0x30, 0x03, 4];          // unit 1, the control list at $0330, code 4: eject
        control.CopyTo(program, 0x28);
        string binary = Path.Join(s_root, $"program-ejects-{Guid.NewGuid():N}.bin");
        File.WriteAllBytes(binary, program);

        JsonObject configuration = new()
        {
            ["machine"] = "apple2",
            ["model"] = "iie-enhanced",
            ["sdkRoms"] = s_inputs,
            ["controllers"] = false,
            ["sound"] = "off",
            ["speed"] = "max",
            ["disk35"] = 5,
            ["disk35Images"] = new JsonArray(image),
            ["recoveryId"] = id,
        };

        string? keptId;
        using (DapTestClient client = new())
        {
            JsonObject running = (JsonObject)configuration.DeepClone();
            running["program"] = binary;
            running["loadAddress"] = Entry;
            running["stopOnEntry"] = false;
            client.Request("initialize", []);

            // The checkpoint is 30 seconds after the launch, so a disk kept within 20 was kept as the machine ejected it.
            Stopwatch waiting = Stopwatch.StartNew();
            client.Request("launch", running);
            client.Request("configurationDone", []);
            JsonNode? kept = null;
            while (kept is null && waiting.Elapsed < TimeSpan.FromSeconds(20))
            {
                // Read sharing delete, so a checkpoint can replace the journal meanwhile: one that could not would fail,
                // and keep the disk only at the next checkpoint.
                string journal = Path.Join(RecoveryJournal.Root, id, "journal.json");
                try
                {
                    using FileStream stream = new(journal, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
                    kept = (JsonNode.Parse(stream)?["disks"] as JsonArray)?.FirstOrDefault(disk => disk?["ejected"] is not null);
                }
                catch (Exception missing) when (missing is IOException or UnauthorizedAccessException)
                {
                    // Not written yet, or being replaced as the reader opens it; the next look finds it.
                }

                if (kept is null)
                {
                    Thread.Sleep(100);
                }
            }

            // The eject's error is stored just after it, so the program may not have stored it yet.
            JsonObject read = new()
            {
                ["memoryReference"] = $"0x{Results:X4}",
                ["count"] = 2,
            };

            byte[] errors = Convert.FromBase64String(client.Request("readMemory", read).String("data") ?? "");
            kept.Should().NotBeNull(
                "the journal keeps the ejected disk while the machine runs (the program's errors: {0}, after {1})",
                Convert.ToHexString(errors),
                waiting.Elapsed);

            keptId = (string?)kept?["ejected"]?["id"];
            keptId.Should().NotBeNullOrEmpty();
            waiting.Restart();
            while (errors is not [_, not 0xFF] && waiting.Elapsed < TimeSpan.FromSeconds(5))
            {
                errors = Convert.FromBase64String(client.Request("readMemory", read).String("data") ?? "");
                if (errors is not [_, not 0xFF])
                {
                    Thread.Sleep(50);
                }
            }

            errors.Should().Equal([0, 0], "the program's WRITE BLOCK and CONTROL eject both succeed");
            ((string?)kept?["drive"]).Should().Be("disk35d1");
            ((string?)kept?["ejected"]?["why"]).Should().Be("ejected");

            JsonObject drive = Device(client.Request("retro/devices", []), "disk35d1");
            drive["media"].Should().BeNull("the program ejected the disk");
            drive.Array("ejected").Should().ContainSingle("the host keeps the changed disk it ejected under its drive");
            client.Request("disconnect", []);
        }

        // The next launch puts the kept disk back among the drive's ejected disks, and the drive has its image as it was.
        File.ReadAllBytes(image).Should().AllBeEquivalentTo((byte)0, "nothing saved the disk to its image");
        using DapTestClient next = new();
        next.Request("initialize", []);
        JsonObject again = (JsonObject)configuration.DeepClone();
        again["stopOnEntry"] = true;
        next.Request("launch", again);
        JsonObject back = Device(next.Request("retro/devices", []), "disk35d1");
        (back.Object("media")?.Bool("changed")).Should().BeFalse("the drive has its image again");
        JsonNode? ejected = back.Array("ejected").Should().ContainSingle("the disk the program ejected is back under its drive").Subject;
        ejected.Should().NotBeNull();
        ((string?)ejected?["id"]).Should().Be(keptId, "it keeps its ejected id");
        ((bool?)ejected?["changed"]).Should().BeTrue("it is changed against its image");
        next.Request("disconnect", []);
    }

    // Changes a Disk II disk, as a write does: a new version, changed against its image.
    private static void Change(WozDisk disk)
    {
        disk.IsWriteProtected = !disk.IsWriteProtected;
        disk.IsWriteProtected = !disk.IsWriteProtected;
        disk.MarkChanged();
    }

    /// <summary>
    ///  Slot 7's disk, written by the running machine through its port, is kept by a checkpoint, and its row says so; the
    ///  session ending without closing the journal, as a crash does, offers it, and the next machine gets it back in
    ///  slot 7, changed against its image, reading as the machine left it; saved, it leaves the journal.
    /// </summary>
    [TestMethod]
    public void ARunningBlockControllerDiskIsKeptAcrossACrash()
    {
        string id = Id();
        byte[] bytes = new byte[280 * 512];
        new Random(7).NextBytes(bytes);
        string path = Path.Join(s_root, $"controller-{Guid.NewGuid():N}.po");
        File.WriteAllBytes(path, bytes);
        Apple2Machine machine = Apple2Loader.Load(Apple2Model.IIeEnhanced, s_roms.Value, path);
        RetrocoreBlockController storage = machine.BlockController ?? throw new InvalidOperationException("Slot 7 is empty.");
        machine.Run(1000);
        SlotCommand(machine, command: 2, block: 5, fill: 0x55).Should().Be(0);
        storage.Media?.Changed.Should().BeTrue();

        RecoveryJournal running = RecoveryJournal.Open(id, [], "Apple IIe with slot 7") ?? throw new InvalidOperationException("The journal is taken.");
        running.Commit(MediaActions.Journal([storage], running));
        Recovery(storage, running).Should().NotBeNull("the journal keeps slot 7's disk");
        Crash(running);
        Offered(id)?["disks"]?.AsArray().Select(disk => disk?.GetValue<string>()).Should().Equal(path);

        Apple2Machine next = Apple2Loader.Load(Apple2Model.IIeEnhanced, s_roms.Value, path);
        RetrocoreBlockController again = next.BlockController ?? throw new InvalidOperationException("Slot 7 is empty.");
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([again], journal).Should().BeEmpty();
        again.Media?.Changed.Should().BeTrue("the disk is still changed against its image");
        again.Media?.Label.Should().Be(path);
        next.Run(1000);
        SlotCommand(next, command: 1, block: 5, fill: 0).Should().Be(0);
        Enumerable.Range(0, 512).Select(i => next.Bus.Peek((ushort)(0x2000 + i))).Should().AllBeEquivalentTo((byte)0x55);

        MediaActions.Device(again, "save", [])?.String("outcome").Should().Be("saved");
        Stop(journal, again);
        Disks(id).Should().BeEmpty();
        File.ReadAllBytes(path).AsSpan(5 * 512, 512).ToArray().Should().AllBeEquivalentTo((byte)0x55);
    }

    /// <summary>
    ///  A launch whose block image is gone, of a disk the journal kept, is built with the Retrocore Block Controller
    ///  empty for it, so the machine while off shows the kept disk in slot 7, changed, and says the image is gone.
    /// </summary>
    [TestMethod]
    public void ABlockControllerDiskWhoseImageIsGoneShowsWhileOff()
    {
        string id = Id();
        string path = Path.Join(s_root, $"gone-controller-{Guid.NewGuid():N}.po");
        File.WriteAllBytes(path, new byte[280 * 512]);
        Apple2Machine machine = Apple2Loader.Load(Apple2Model.IIeEnhanced, s_roms.Value, path);
        RetrocoreBlockController storage = machine.BlockController ?? throw new InvalidOperationException("Slot 7 is empty.");
        machine.Run(1000);
        SlotCommand(machine, command: 2, block: 5, fill: 0x55).Should().Be(0);
        RecoveryJournal running = RecoveryJournal.Open(id, [], "Apple IIe with slot 7") ?? throw new InvalidOperationException("The journal is taken.");
        running.Commit(MediaActions.Journal([storage], running));
        Crash(running);
        File.Delete(path);

        JsonObject configuration = new()
        {
            ["machine"] = "apple2",
            ["model"] = "iie-enhanced",
            ["sdkRoms"] = s_inputs,
            ["diskImage"] = path,
            ["recoveryId"] = id,
        };

        JsonObject off = OffMachine.Describe(new JsonObject { ["configuration"] = configuration.DeepClone() });
        JsonObject media = Device(off, "blockController").Object("media") ?? throw new InvalidOperationException("Slot 7 is empty while off.");
        media.Bool("changed").Should().BeTrue();
        media.Bool("kept").Should().BeTrue();
        (media.Object("source")?.Bool("stale")).Should().BeTrue("its image is gone");
        string problems = string.Join(" | ", off.Array("problems")?.Select(problem => problem?.GetValue<string>()) ?? []);
        problems.Should().Contain($"{path} is gone");
    }

    // Performs a ProDOS command for slot 7's drive 1 through its port, as its driver does, with the buffer at $2000
    // filled first; returns the error.
    private static byte SlotCommand(Apple2Machine machine, byte command, ushort block, byte fill)
    {
        for (int i = 0; i < 512; i++) { machine.Bus.SetRam(auxiliary: false, (ushort)(0x2000 + i), fill); }
        machine.Bus.SetRam(auxiliary: false, address: 0x42, command);
        machine.Bus.SetRam(auxiliary: false, address: 0x43, value: 0x70);
        machine.Bus.SetRam(auxiliary: false, address: 0x44, value: 0x00);
        machine.Bus.SetRam(auxiliary: false, address: 0x45, value: 0x20);
        machine.Bus.SetRam(auxiliary: false, address: 0x46, value: (byte)block);
        machine.Bus.SetRam(auxiliary: false, address: 0x47, value: (byte)(block >> 8));
        return machine.Bus.Read(0xC0F0);
    }

    // How the journal keeps a drive's disk, as its row in retro/devices says.
    private static JsonNode? Recovery(IDevice drive, RecoveryJournal journal)
    {
        JsonObject body = DeviceJson.Write([drive]);
        MediaActions.Recovery(body, [drive], journal, TimeSpan.FromSeconds(30));
        return body["devices"]?[0]?["media"]?["recovery"];
    }

    /// <summary>
    ///  A recovery id is letters, digits, dashes and underscores, so it cannot name a folder elsewhere.
    /// </summary>
    [TestMethod]
    public void ARecoveryIdNamesOnlyAJournal()
    {
        Action open = () => RecoveryJournal.Open(@"..\elsewhere", []);
        open.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A BBC Micro's SSD disk and UEF tape are kept and come back with their images' codecs, so each saves to its
    ///  image in its own format.
    /// </summary>
    [TestMethod]
    public void BbcMediaComeBackWithTheirImagesCodecs()
    {
        string id = Id();
        string ssd = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.ssd");
        byte[] disk = AcornDiskImage.Encode(AcornDiskImage.Blank(tracks: 40), doubleSided: false).Bytes;
        File.WriteAllBytes(ssd, disk);
        string uef = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.uef");
        byte[] tape = UefFormat.Write([.. Enumerable.Repeat(1, 4800)]);
        File.WriteAllBytes(uef, tape);

        (BbcFloppyDrive floppy, BbcCassette cassette) = BbcDrives(ssd, uef);
        floppy.Disk?.MarkChanged();
        AcornTape recorded = cassette.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        recorded.Record(recorded.HalfCycles.Count, 2);
        Stop(Open(id), floppy, cassette);
        Disks(id).Select(entry => entry?["kind"]?.GetValue<string>()).Should().BeEquivalentTo([DmkFormat.SnapshotKind, AcornTape.SnapshotKind]);

        (BbcFloppyDrive nextFloppy, BbcCassette nextCassette) = BbcDrives(ssd, uef);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([nextFloppy, nextCassette], journal).Should().BeEmpty();
        nextFloppy.Media?.Changed.Should().BeTrue();
        nextCassette.Media?.Changed.Should().BeTrue();
        nextCassette.Mode.Should().Be(TapeMode.Playing, "a recovered tape plays, as LOAD and CHAIN need");
        FloppyDisk backDisk = nextFloppy.Disk ?? throw new InvalidOperationException("The drive is empty.");
        MediaActions.Source(backDisk)?.Codec.Should().BeOfType<AcornDiskCodec>().Which.Format.Should().Be("SSD");
        AcornTape back = nextCassette.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        MediaActions.Source(back)?.Codec.Should().BeOfType<AcornTapeCodec>();
        back.HalfCycles.Should().HaveCount(4801);

        MediaActions.Device(nextFloppy, "save", [])?.String("outcome").Should().Be("saved");
        MediaActions.Device(nextCassette, "save", [])?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(ssd).Should().Equal(disk);
        UefFormat.Read(File.ReadAllBytes(uef)).HalfCycles.Should().Equal(back.HalfCycles);
        Stop(journal, nextFloppy, nextCassette);
        Disks(id).Should().BeEmpty();
    }

    /// <summary>
    ///  A TRS-80 disk read from IMD and from DMK is kept and comes back with its image's layout, so a disk written
    ///  while it was kept saves to its image in its own format, with the sector it wrote.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(".imd")]
    [DataRow(".dmk")]
    public void ATrs80DiskComesBackWithItsImagesLayout(string extension)
    {
        string id = Id();
        string path = Path.Join(s_root, $"kept-{Guid.NewGuid():N}{extension}");
        FloppyDisk blank = new();
        foreach (int number in Enumerable.Range(1, 18))
        {
            blank.Add(0, 0, new FloppySector(0, 0, (byte)number, new byte[256], doubleDensity: true));
        }

        byte[] image = extension == ".imd" ? ImdFormat.Encode(blank).Bytes : DmkFormat.Write(blank);
        File.WriteAllBytes(path, image);
        Trs80Machine machine = Trs80MachineTests.Create(new());
        FloppyMedia.Insert(machine.Drives[0], path, FloppyFamily.Trs80);
        FloppyDisk disk = machine.Drives[0].Disk ?? throw new InvalidOperationException("The drive is empty.");
        disk.Write(disk.Track(0, 0)[4], [.. Enumerable.Repeat((byte)0x42, 256)], 0xFB);
        Stop(Open(id), machine.Drives[0]);

        Trs80Machine next = Trs80MachineTests.Create(new());
        FloppyMedia.Insert(next.Drives[0], path, FloppyFamily.Trs80);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next.Drives[0]], journal).Should().BeEmpty();
        FloppyDisk back = next.Drives[0].Disk ?? throw new InvalidOperationException("The drive is empty.");
        MediaActions.Source(back)?.Codec.Should().BeOfType<FloppyImageCodec>().Which.Layout.Should().NotBeNull();

        MediaActions.Device(next.Drives[0], "save", [])?.String("outcome").Should().Be("saved");
        byte[] saved = File.ReadAllBytes(path);
        saved.Length.Should().Be(image.Length, "each sector is stored as it was");
        Trs80DiskImage.Read(saved, extension).Disk.Track(0, 0)[4].Data.ToArray().Should().AllBeEquivalentTo((byte)0x42);
        Stop(journal, next.Drives[0]);
    }

    /// <summary>
    ///  An Altair 8-inch disk changed by a write is kept, comes back into a new machine's drive with its image's codec,
    ///  and saves to its image with the write and the image's trailer.
    /// </summary>
    [TestMethod]
    public void AltairDiskComesBackWithItsCodec()
    {
        string id = Id();
        string dsk = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.dsk");
        byte[] image = new byte[AltairDisk.ImageBytes + AltairDisk.TrailerBytes];
        image[0] = 0x80;
        image[^AltairDisk.TrailerBytes] = 0xAA;
        File.WriteAllBytes(dsk, image);

        AltairDiskDrive drive = AltairDrive(dsk);
        byte[] sector = new byte[AltairDisk.SectorBytes];
        sector[0] = 0x85;
        sector[1] = 0x42;
        (drive.Disk ?? throw new InvalidOperationException("The drive is empty.")).WriteSector(5, 9, sector);
        Stop(Open(id), drive);
        Disks(id).Select(entry => entry?["kind"]?.GetValue<string>()).Should().Equal(AltairDisk.SnapshotKind);

        AltairDiskDrive next = AltairDrive(dsk);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next], journal).Should().BeEmpty();
        next.Media?.Changed.Should().BeTrue();
        AltairDisk back = next.Disk ?? throw new InvalidOperationException("The drive is empty.");
        MediaActions.Source(back)?.Codec.Should().BeOfType<AltairDiskCodec>();
        MediaActions.Device(next, "save", [])?.String("outcome").Should().Be("saved");

        byte[] saved = File.ReadAllBytes(dsk);
        saved.Length.Should().Be(image.Length);
        saved[^AltairDisk.TrailerBytes].Should().Be(0xAA, "the trailer is kept");
        int offset = ((5 * AltairDisk.SectorsPerTrack) + 9) * AltairDisk.SectorBytes;
        saved.AsSpan(offset, 2).ToArray().Should().Equal(0x85, 0x42);
        Stop(journal, next);
        Disks(id).Should().BeEmpty();
    }

    /// <summary>
    ///  An Altair whose changed Minidisk's image is gone still gets the 88-MDS, by the size the journal has, and the
    ///  kept disk goes back in its drive.
    /// </summary>
    /// <param name="compressed">Whether the image is a .gz file, whose copy the drive has.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AGoneMinidiskLeavesItsController(bool compressed)
    {
        string id = Id();
        string dsk = Path.Join(s_root, $"gone-{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(dsk, new byte[AltairDiskLayout.Minidisk.ImageBytes]);
        if (compressed)
        {
            string plain = dsk;
            dsk += ".gz";
            using GZipStream to = new(File.Create(dsk), CompressionLevel.Fastest);
            to.Write(File.ReadAllBytes(plain));
            File.Delete(plain);
        }

        JsonObject configuration = new()
        {
            ["machine"] = "altair",
            ["disks"] = new JsonArray(null, dsk),
            ["recoveryId"] = id,
            ["roms"] = "sdk",
        };

        using (AltairDebugTarget running = AltairDebugTarget.Launch((JsonObject)LaunchMedia.Unpacked(configuration).DeepClone()))
        {
            AltairDiskDrive drive = (running.Machine.Bus.Disk ?? throw new InvalidOperationException("The 88-MDS is missing.")).Drives[1];
            byte[] sector = new byte[AltairDisk.SectorBytes];
            sector[0] = 0x85;
            (drive.Disk ?? throw new InvalidOperationException("The drive is empty.")).WriteSector(5, 9, sector);
            Stop(Open(id), drive);
        }

        File.Delete(dsk);
        configuration = LaunchMedia.Unpacked(configuration);
        JsonObject without = OffMachine.WithoutGoneImages(configuration, [], out RecoveryJournal? looked);
        without.String("diskController").Should().Be("minidisk");
        RecoveryJournal journal = looked ?? throw new InvalidOperationException("The journal was not looked at.");
        journal.Release();

        // Another disk that is gone too, which the journal doesn't have, says nothing.
        JsonObject both = (JsonObject)configuration.DeepClone();
        both["disks"] = new JsonArray(dsk + ".other", dsk);
        OffMachine.WithoutGoneImages(LaunchMedia.Unpacked(both), [], out looked).String("diskController").Should().Be("minidisk");
        looked?.Release();

        using AltairDebugTarget next = AltairDebugTarget.Launch(without);
        AltairDiskDrive empty = (next.Machine.Bus.Disk ?? throw new InvalidOperationException("The 88-MDS is missing.")).Drives[1];
        journal = Open(id);
        MediaActions.Recover([empty], journal).Should().BeEmpty();
        empty.Media?.Changed.Should().BeTrue();
        Stop(journal, empty);
    }

    /// <summary>
    ///  An Alto's Diablo pack with a changed sector is kept, comes back into a new drive with its image's codec and its
    ///  write protection, and saves to its image with the write.
    /// </summary>
    [TestMethod]
    public void DiabloPackComesBackWithItsCodec()
    {
        string id = Id();
        string dsk = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(dsk, new DiabloPack().ToImage());

        DiabloDrive drive = AltoDrive(dsk);
        DiabloPack pack = drive.Pack ?? throw new InvalidOperationException("The drive is empty.");
        ushort[] words = new ushort[DiabloPack.ImageSectorWords - 1];
        words[^1] = 0x1234;
        pack.SetWords(DiabloPack.Index(5, 1, 9), words);
        pack.IsWriteProtected = true;
        Stop(Open(id), drive);
        Disks(id).Select(entry => entry?["kind"]?.GetValue<string>()).Should().Equal(DiabloPack.SnapshotKind);

        DiabloDrive next = AltoDrive(dsk);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next], journal).Should().BeEmpty();
        next.Media?.Changed.Should().BeTrue();
        DiabloPack back = next.Pack ?? throw new InvalidOperationException("The drive is empty.");
        back.IsWriteProtected.Should().BeTrue("the kept pack keeps its write protection");
        MediaActions.Source(back)?.Codec.Should().BeOfType<DiabloPackCodec>();
        MediaActions.Device(next, "save", [])?.String("outcome").Should().Be("saved");

        DiabloPack saved = DiabloPack.FromImage(File.ReadAllBytes(dsk));
        saved.Words(DiabloPack.Index(5, 1, 9))[^1].Should().Be(0x1234);
        Stop(journal, next);
        Disks(id).Should().BeEmpty();
    }

    /// <summary>
    ///  A Model 44's kept packs come back into a new Alto that has none, as when their images are gone, whose drives
    ///  follow them.
    /// </summary>
    [TestMethod]
    public void Model44PacksComeBackIntoEmptyDrives()
    {
        string id = Id();
        AltoDiskController disk = new();
        List<string> images = [];
        foreach (DiabloDrive drive in disk.Drives)
        {
            string image = Path.Join(s_root, $"gone-{Guid.NewGuid():N}.dsk44");
            images.Add(image);
            DiabloPack pack = new(DiabloModel.Model44);
            byte[] bytes = pack.ToImage();
            File.WriteAllBytes(image, bytes);
            drive.Insert(pack, image, DiabloPackCodec.Name);
            MediaActions.Register(pack, image, new DiabloPackCodec(), bytes);
            ushort[] words = new ushort[DiabloPack.ImageSectorWords - 1];
            words[^1] = (ushort)(0x1234 + drive.Number);
            pack.SetWords(DiabloPack.Index(405, 1, 11), words);
        }

        Stop(Open(id), disk.Drives);
        images.ForEach(File.Delete);

        AltoDiskController next = new();
        RecoveryJournal journal = Open(id);
        MediaActions.Recover(next.Drives, journal).Should().BeEmpty();
        next.Model.Should().Be(DiabloModel.Model44);
        foreach (DiabloDrive drive in next.Drives)
        {
            DiabloPack back = drive.Pack ?? throw new AssertFailedException($"Drive {drive.Number} is empty.");
            back.Words(DiabloPack.Index(405, 1, 11))[^1].Should().Be((ushort)(0x1234 + drive.Number));
        }

        Stop(journal, next.Drives);
    }

    /// <summary>
    ///  A VIC-20's TAP image is kept and comes back with its codec's machine and video, so it saves as the VIC-20's
    ///  image it was, even into a Datasette whose own images are the PET's.
    /// </summary>
    [TestMethod]
    public void ACommodoreTapeComesBackForItsMachine()
    {
        string id = Id();
        string tap = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.tap");
        byte[] image = TapFormat.Write([352, 512, 672, 3000], TapFormat.Vic20Machine, TapFormat.Ntsc);
        File.WriteAllBytes(tap, image);

        CommodoreDatasette deck = Datasette(tap);
        deck.Tape?.MarkChanged();
        Stop(Open(id), deck);
        Disks(id).Single()?["source"]?["codec"]?["machine"]?.GetValue<int>().Should().Be(TapFormat.Vic20Machine);

        CommodoreDatasette next = Datasette(tap);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next], journal).Should().BeEmpty();
        CommodoreTape back = next.Tape ?? throw new InvalidOperationException("The Datasette is empty.");
        CommodoreTapeCodec codec = MediaActions.Source(back)?.Codec as CommodoreTapeCodec
            ?? throw new InvalidOperationException("The tape came back without its TAP codec.");

        codec.Machine.Should().Be(TapFormat.Vic20Machine);
        codec.Video.Should().Be(TapFormat.Ntsc);

        MediaActions.Device(next, "save", [])?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(tap).Should().Equal(image);
        Stop(journal, next);
        Disks(id).Should().BeEmpty();
    }

    /// <summary>
    ///  A changed T64 import is recovered from its pulses, even with no source file, and can only be saved as a new image.
    /// </summary>
    [TestMethod]
    public void AT64ImportRecoversWithoutItsArchive()
    {
        string id = Id();
        string archive = Path.Join(s_root, $"{id}.t64");
        string output = Path.Join(s_root, $"{id}.tap");
        File.WriteAllBytes(archive, T64Tests.TapeImage(0x04));
        CommodoreDatasette deck = new("cassette1", "Cassette #1", "A PET's port 1", cpuHertz: 1_000_000);
        CommodoreTapeMedia.Insert(deck, archive);
        CommodoreTape tape = deck.Tape ?? throw new InvalidOperationException("The Datasette is empty.");
        tape.Record(tape.Pulses.Count, 352);
        Stop(Open(id), deck);
        File.Delete(archive);

        CommodoreDatasette next = new("cassette1", "Cassette #1", "A PET's port 1", cpuHertz: 1_000_000);
        RecoveryJournal journal = Open(id);
        MediaActions.Recover([next], journal).Should().BeEmpty();
        CommodoreTape back = next.Tape ?? throw new InvalidOperationException("The Datasette is empty.");
        back.Pulses.Should().Equal(tape.Pulses);
        next.Media.Should().Be(new MediaState(archive, "T64", WriteProtected: false, Changed: true));
        MediaActions.Save(next, []).String("outcome").Should().Be("readOnly");
        File.Exists(archive).Should().BeFalse();

        MediaActions.Save(next, new() { ["path"] = output }).String("outcome").Should().Be("saved");
        TapFormat.Read(File.ReadAllBytes(output)).Pulses.Should().Equal(tape.Pulses);
        Stop(journal, next);
        Disks(id).Should().BeEmpty();
    }

    private static string Id() => $"test-{Guid.NewGuid():N}";

    private static RecoveryJournal Open(string id) => RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");

    // Ends a session as the debug host does: a last checkpoint, closing the journal.
    private static void Stop(RecoveryJournal journal, params IDevice[] devices) =>
        journal.Commit(MediaActions.Journal(devices, journal), close: true);

    // The disks the journal names.
    private static JsonArray Disks(string id) =>
        JsonNode.Parse(File.ReadAllText(Path.Join(RecoveryJournal.Root, id, "journal.json")))?["disks"]?.AsArray() ?? [];

    // The snapshots in the journal, by name.
    private static string[] Snapshots(string id) =>
        [.. Directory.EnumerateFiles(Path.Join(RecoveryJournal.Root, id, "Media")).Select(file => Path.GetFileName(file)).Order()];

    // A 3.5 drive on a IIe with a block image in it, inserted as the debug host inserts one.
    private static (Apple2SimpleDisk35Drive Drive, string Image) Drive(string name)
    {
        byte[] bytes = new byte[1600 * 512];
        new Random(name.Length).NextBytes(bytes);
        string image = Path.Join(s_root, $"{Path.GetFileNameWithoutExtension(name)}-{Guid.NewGuid():N}{Path.GetExtension(name)}");
        File.WriteAllBytes(image, bytes);
        return (Again(image), image);
    }

    // A new machine's 3.5 drive with an image in it, as the next launch's saved machine inserts it.
    private static Apple2SimpleDisk35Drive Again(string image)
    {
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2SimpleDisk35Drive drive = machine.Bus.Disk35.Drives[0];
        Apple2Loader.Insert(drive, image);
        return drive;
    }

    // A Disk II drive with a sector image in it, read and registered as the debug host does.
    private static Apple2FloppyDrive Floppy(string path, DiskIIController? card = null)
    {
        DiskIIController controller = card ?? new();
        controller.SetFirmware(new DiskIIFirmware(new byte[256], new byte[256]));
        Apple2FloppyDrive floppy = new(controller, drive: 1, "disk1", "Drive 1", "D1", "drive", "controller");
        byte[] bytes = File.ReadAllBytes(path);
        LoadedDisk loaded = DiskIIImage.Load(bytes, Path.GetExtension(path), writable: true);
        MediaActions.Register(loaded.Disk, path, loaded.Codec, bytes);
        floppy.Insert(loaded.Disk, path, loaded.Format);
        return floppy;
    }

    // A PET's Datasette with a TAP image in it, read and registered as the debug host does.
    private static CommodoreDatasette Datasette(string tap)
    {
        CommodoreDatasette deck = new("cassette1", "Cassette #1", "A PET's port 1", cpuHertz: 1_000_000);
        byte[] bytes = File.ReadAllBytes(tap);
        (CommodoreTape tape, CommodoreTapeCodec codec) = CommodoreTapeCodec.Load(bytes);
        MediaActions.Register(tape, tap, codec, bytes);
        deck.Insert(tape, tap, "TAP");
        return deck;
    }

    // A BBC Micro's first disk drive and cassette with images in them, read and registered as the debug host does.
    private static (BbcFloppyDrive Floppy, BbcCassette Cassette) BbcDrives(string ssd, string uef)
    {
        BbcFloppyDrive floppy = new(new Intel8271(), drive: 0);
        byte[] disk = File.ReadAllBytes(ssd);
        FloppyDisk read = AcornDiskImage.Read(disk, doubleSided: false);
        MediaActions.Register(read, ssd, new AcornDiskCodec("SSD"), disk);
        floppy.Insert(read, ssd, "SSD");

        BbcCassette cassette = new();
        byte[] tape = File.ReadAllBytes(uef);
        AcornTape loaded = UefFormat.Read(tape);
        MediaActions.Register(loaded, uef, new AcornTapeCodec(), tape);
        cassette.Insert(loaded, uef);
        return (floppy, cassette);
    }

    // Drive 0 of a new Altair's 88-DCDD with an image in it, registered with the host as a launch registers it.
    private static AltairDiskDrive AltairDrive(string dsk)
    {
        AltairMachine machine = new(new AltairConfiguration { DiskDrives = 1 });
        AltairDiskDrive drive = (machine.Bus.Disk ?? throw new InvalidOperationException("The 88-DCDD is missing.")).Drives[0];
        byte[] bytes = File.ReadAllBytes(dsk);
        (AltairDisk disk, AltairDiskCodec codec) = AltairDiskCodec.Load(bytes);
        drive.Insert(disk, dsk, codec.Format);
        MediaActions.Register(disk, dsk, codec, bytes);
        return drive;
    }

    // Drive 0 of a new Alto with a pack image in it, registered with the host as a launch registers it.
    private static DiabloDrive AltoDrive(string dsk)
    {
        DiabloDrive drive = new AltoDiskController().Drives[0];
        byte[] bytes = File.ReadAllBytes(dsk);
        (DiabloPack pack, DiabloPackCodec codec) = DiabloPackCodec.Load(bytes);
        drive.Insert(pack, dsk, codec.Format);
        MediaActions.Register(pack, dsk, codec, bytes);
        return drive;
    }

    // Writes a block of one byte, as the machine would, unlocking the disk first.
    private static void Write(Apple2SimpleDisk35Drive drive, uint block, byte value)
    {
        Disk35Disk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
        disk.IsWriteProtected = false;
        byte[] bytes = new byte[512];
        bytes.AsSpan().Fill(value);
        disk.WriteBlock(block, bytes);
    }

    private static byte[] Block(Apple2SimpleDisk35Drive drive, uint block)
    {
        byte[] bytes = new byte[512];
        (drive.Disk ?? throw new InvalidOperationException("The drive is empty.")).ReadBlock(block, bytes);
        return bytes;
    }
}
