// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop's recovery journal, as the media persistence plan's fourth phase has it: the app's machine keeps
///  its changed disks in the journal its settings name as it runs and as it stops or the app closes, puts them back,
///  still changed, the next time it is set up, finds a run that did not end cleanly as it starts and offers it, and
///  shares the journal with no other process, a debug session's among them.
/// </summary>
[TestClass]
public sealed class DesktopRecoveryTests
{
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-desktop-journal-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  A disk changed while the machine runs is kept as it stops, with no question, and is in its drive again, changed,
    ///  on the machine while off, after the app closes and starts again, and once it runs; saved, it leaves the journal.
    /// </summary>
    [TestMethod]
    public void AStoppedMachineKeepsItsChangedDiskForItsNextStart()
    {
        string woz = Woz("stopped.woz");
        DesktopSettings settings = Settings();
        using (MachineSession session = Session(woz, settings))
        {
            session.Start();
            Lock(session);
            session.KeepsChanges.Should().BeTrue("the journal keeps the changed disk, so Stop need not ask");
            session.Host.Keeps(Drive).Should().BeTrue();
            session.Stop();

            session.Running.Should().BeFalse();
            DeviceState off = State(session);
            Media(off).Changed.Should().BeTrue("the disk is still changed against its image");
            Media(off).WriteProtected.Should().BeTrue("as the machine left it");
            off.Kept.Should().BeTrue();
            off.Summary.Should().Contain("kept from the last run");
        }

        // The app closes and starts again with the same settings.
        using (MachineSession again = Session(woz, Reload(settings)))
        {
            again.Crashed.Should().BeNull("the last run ended cleanly");
            State(again).Kept.Should().BeTrue("the off machine has the disk the last run kept");
            again.Start();
            DeviceState running = State(again);
            Media(running).Changed.Should().BeTrue();
            Media(running).WriteProtected.Should().BeTrue();

            JsonObject saved = again.Device(Drive, "save", Speaking()) ?? throw new InvalidOperationException("The save gave no answer.");
            (saved["outcome"] ?? throw new InvalidOperationException("No outcome.")).GetValue<string>().Should().Be("saved");
            WozDisk.Load(File.ReadAllBytes(woz), writable: true).IsWriteProtected.Should().BeTrue("the save wrote the lock");
        }

        Disks(settings).Should().BeEmpty("a saved disk leaves the journal");
    }

    /// <summary>
    ///  A machine whose process ends while it runs, after a checkpoint, is found as the app starts, off, with its disk
    ///  back in its drive, changed; recovered, it is no longer offered and the disk stays; started, the machine has it.
    /// </summary>
    [TestMethod]
    public void AKilledMachineIsOfferedAndRecovered()
    {
        string woz = Woz("killed.woz");
        DesktopSettings settings = Settings();
        Crash(woz, settings);

        using MachineSession again = Session(woz, Reload(settings));
        JsonObject crashed = again.Crashed ?? throw new InvalidOperationException("The run that ended is not offered.");
        (crashed["disks"] ?? throw new InvalidOperationException("No disks.")).AsArray().Select(disk => disk?.GetValue<string>()).Should().Equal(woz);
        (crashed["name"] ?? throw new InvalidOperationException("No name.")).GetValue<string>().Should().Be("Apple IIe (enhanced)");
        again.Running.Should().BeFalse();
        State(again).Kept.Should().BeTrue("the off machine shows the disk the run kept");
        Media(State(again)).Changed.Should().BeTrue();

        again.ResolveCrash(recover: true).Should().BeTrue();
        again.Crashed.Should().BeNull();
        Media(State(again)).Changed.Should().BeTrue("a recovered disk stays");
        // The journal's session.json says the run ended cleanly, as recovering it marks it, so it is not offered again;
        // RecoveryJournal.Crashed cannot look while this process holds the journal.
        (Session(settings)["clean"] ?? throw new InvalidOperationException("No clean flag.")).GetValue<bool>().Should().BeTrue("a recovered run is not offered again");
        Session(settings)["recovered"].Should().NotBeNull();
        again.Start();
        Media(State(again)).WriteProtected.Should().BeTrue("the machine has the disk as the run left it");
    }

    /// <summary>
    ///  Discarding what a run that ended kept lets the disk go: the machine is set up again with its image as it is,
    ///  and the journal holds nothing.
    /// </summary>
    [TestMethod]
    public void DiscardingAKilledMachinesDiskLetsItGo()
    {
        string woz = Woz("discarded.woz");
        DesktopSettings settings = Settings();
        Crash(woz, settings);

        using (MachineSession again = Session(woz, Reload(settings)))
        {
            again.Crashed.Should().NotBeNull();
            again.ResolveCrash(recover: false).Should().BeTrue();
            DeviceState state = State(again);
            Media(state).Changed.Should().BeFalse("the disk is its image again");
            Media(state).WriteProtected.Should().BeFalse();
            state.Kept.Should().BeFalse();
            again.Invoking(session => session.ResolveCrash(recover: true)).Should().Throw<InvalidOperationException>("there is nothing left to decide");
        }

        File.Exists(Path.Join(RecoveryJournal.Root, settings.RecoveryId, "journal.json")).Should().BeFalse();
    }

    /// <summary>
    ///  A machine started without deciding takes the journal for its own session, with the kept disk in its drive, and
    ///  the run that ended is offered no more.
    /// </summary>
    [TestMethod]
    public void StartingAKilledMachineAdoptsWhatItKept()
    {
        string woz = Woz("adopted.woz");
        DesktopSettings settings = Settings();
        Crash(woz, settings);

        using MachineSession again = Session(woz, Reload(settings));
        again.Crashed.Should().NotBeNull();
        again.Start();
        again.Crashed.Should().BeNull("the machine's session has the journal now");
        Media(State(again)).Changed.Should().BeTrue();
        again.Invoking(session => session.ResolveCrash(recover: false)).Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  The stop notice's Discard lets go only of what the person was asked about: a kept disk changed since, while off,
    ///  stops it; asked again, it empties the journal and the disk is its image again.
    /// </summary>
    [TestMethod]
    public void DiscardingWhatAStopKeptNamesWhatWasAsked()
    {
        string woz = Woz("stop-discarded.woz");
        DesktopSettings settings = Settings();
        using MachineSession session = Session(woz, settings);
        session.Start();
        Lock(session);
        session.Stop();
        string asked = session.Host.JournalRevision ?? throw new InvalidOperationException("No journal.");

        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = false });
        session.Invoking(stopped => stopped.DiscardKept(asked)).Should().Throw<InvalidOperationException>();
        Disks(settings).Should().HaveCount(1, "nothing was let go");

        session.DiscardKept(session.Host.JournalRevision);
        Disks(settings).Should().BeEmpty();
        Media(State(session)).Changed.Should().BeFalse("the disk is its image again");
    }

    /// <summary>
    ///  Switching to another machine while a run that ended is offered empties the journal and ends the offer, so
    ///  nothing can recover what the switch let go.
    /// </summary>
    [TestMethod]
    public void SwitchingEndsTheOfferOfAKilledMachine()
    {
        string woz = Woz("offered.woz");
        DesktopSettings settings = Settings();
        Crash(woz, settings);

        using MachineSession again = Session(woz, Reload(settings));
        again.Crashed.Should().NotBeNull();
        again.Switch(MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus")), saved: null);
        again.Crashed.Should().BeNull();
        again.Invoking(session => session.ResolveCrash(recover: true)).Should().Throw<InvalidOperationException>();
        Disks(settings).Should().BeEmpty();
    }

    /// <summary>
    ///  A Stop whose machine cannot be built again leaves the machine in place, without the journal, which keeps its
    ///  changed disk; switching to another machine then still empties it, so the new one gets nothing of the old one's.
    /// </summary>
    [TestMethod]
    public void AMachineLeftInPlaceByAFailedStopLeavesNothingForTheNext()
    {
        string woz = Woz("left.woz");
        DesktopSettings settings = Settings();
        using MachineSession session = Session(woz, settings);
        session.Start();
        Lock(session);

        // The machine cannot be built again: its configuration now names a machine the host does not know.
        JsonNode? machine = session.Configuration["machine"]?.DeepClone();
        session.Configuration["machine"] = "no-such-machine";
        session.Invoking(stopping => stopping.Stop()).Should().Throw<ArgumentException>();
        session.Configuration["machine"] = machine;
        session.Running.Should().BeTrue("the machine left in place runs on");
        session.Host.HasJournal.Should().BeFalse("it let go of the journal as it stopped");
        session.Host.LetGoOfJournal.Should().BeTrue("so the next machine, another, empties it");
        Disks(settings).Should().HaveCount(1, "the journal keeps the changed disk");

        session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus")), saved: null);
        session.Host.HasJournal.Should().BeTrue();
        Disks(settings).Should().BeEmpty("the old machine's disk is not the new one's");
    }

    /// <summary>
    ///  Switching to another machine, after the person was asked about the changed disk, empties the journal, so the
    ///  new machine finds nothing of the old one's.
    /// </summary>
    [TestMethod]
    public void SwitchingMachinesEmptiesTheJournal()
    {
        string woz = Woz("switched.woz");
        DesktopSettings settings = Settings();
        string id;
        using (MachineSession session = Session(woz, settings))
        {
            session.Start();
            Lock(session);
            session.Stop();
            id = settings.RecoveryId ?? throw new InvalidOperationException("No recovery id.");
            Disks(settings).Should().HaveCount(1);

            session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus")), saved: null);
            session.Host.HasJournal.Should().BeTrue();
        }

        File.Exists(Path.Join(RecoveryJournal.Root, id, "journal.json")).Should().BeFalse("the old machine's disks went with it");
    }

    /// <summary>
    ///  One process has a journal at a time: a debug session launched with the app's machine's id keeps none while the
    ///  app has it, and the app keeps none while a debug session has it, asking about its changed disks as before.
    /// </summary>
    [TestMethod]
    public void TheAppAndADebugSessionNeverBothTakeAJournal()
    {
        string woz = Woz("shared.woz");
        DesktopSettings settings = Settings();
        using (MachineSession session = Session(woz, settings))
        {
            session.Start();
            session.Host.HasJournal.Should().BeTrue();
            using DapTestClient client = new();
            client.Request("initialize", Speaking());
            client.Request("launch", Launch(woz, settings));
            Said(client, "Another running session keeps this machine's recovery journal");
            (client.Request("retro/devices", [])["recovery"] ?? throw new InvalidOperationException("No recovery flag.")).GetValue<bool>().Should().BeFalse("the app has the journal");
            client.Request("disconnect", []);
        }

        using (DapTestClient client = new())
        {
            client.Request("initialize", Speaking());
            client.Request("launch", Launch(woz, settings));
            (client.Request("retro/devices", [])["recovery"] ?? throw new InvalidOperationException("No recovery flag.")).GetValue<bool>().Should().BeTrue("the debug session has the journal");

            using MachineSession second = Session(woz, Reload(settings));
            second.Host.HasJournal.Should().BeFalse();
            second.KeepsChanges.Should().BeFalse("so Stop and closing ask about its changed disks");
            second.Problems.Should().Contain(problem => problem.Contains("Another Retrocore session keeps this machine's recovery journal", StringComparison.Ordinal));
            second.Start();
            second.Host.HasJournal.Should().BeFalse();
            client.Request("disconnect", []);
        }
    }

    /// <summary>
    ///  The drive's row says how a running machine's journal keeps its changed disk: kept at a time once a checkpoint
    ///  keeps it, and behind, with why, while the journal cannot be written.
    /// </summary>
    [TestMethod]
    public void TheDriveRowSaysHowTheDiskIsKept()
    {
        // A shorter checkpoint could keep the disk before the test looks for none kept yet.
        if (int.TryParse(Environment.GetEnvironmentVariable("RETROCORE_CHECKPOINT_SECONDS"), out int seconds) && seconds > 0)
        {
            Assert.Inconclusive("RETROCORE_CHECKPOINT_SECONDS is set, so a checkpoint may come before the test looks.");
        }

        string woz = Woz("row.woz");
        DesktopSettings settings = Settings();
        using MachineSession session = Session(woz, settings);
        session.Start();
        Lock(session);
        MediumRecovery before = State(session).Recovery ?? throw new InvalidOperationException("The row says nothing of recovery.");
        before.LastCheckpoint.Should().BeNull("no checkpoint has kept it yet");
        session.Host.CheckpointNow();
        DeviceState kept = State(session);
        MediumRecovery after = kept.Recovery ?? throw new InvalidOperationException("The row says nothing of recovery.");
        after.LastCheckpoint.Should().NotBeNull();
        after.Behind.Should().BeFalse();
        kept.RecoveryLine(DateTime.Now).Should().StartWith("kept at ");
        kept.Details.Should().Contain(row => row.Detail == "Recovery");
    }

    /// <summary>
    ///  The app's checkpoint writes the Model 100's RAM image once its RAM has changed, so a crash keeps it; inconclusive
    ///  without the user's ROM.
    /// </summary>
    [TestMethod]
    public void ACheckpointWritesTheModel100sRamImage()
    {
        byte[] rom = Trs80Model100RomTests.Rom("m100.bin");
        string romFile = Path.Join(s_root, $"m100-{Guid.NewGuid():N}.bin");
        File.WriteAllBytes(romFile, rom);
        string image = Path.Join(s_root, $"m100-{Guid.NewGuid():N}.ram");
        JsonObject configuration = new()
        {
            ["machine"] = "trs80-model100",
            ["rom"] = romFile,
            ["ramImage"] = image
        };

        DesktopSettings settings = Settings();
        using MachineSession session = new(configuration, saved: null, settings, keep: true);
        session.Host.SoundOn = false;
        session.Start();
        for (int i = 0; i < 200 && session.Host.CycleCount < 2 * 2_457_600; i++) { Thread.Sleep(50); }
        File.Exists(image).Should().BeFalse("nothing is written before a checkpoint");
        session.Host.CheckpointNow();
        new FileInfo(image).Length.Should().Be(32 * 1024, "the checkpoint wrote the RAM, which the ROM has changed");
    }

    /// <summary>
    ///  A machine whose journal cannot be taken as it starts runs without one: it keeps none of its changed disks, so
    ///  Stop and closing ask about every one, and the window is told; switching to another machine still empties
    ///  the journal it let go of, which keeps what the machine's last stop kept.
    /// </summary>
    [TestMethod]
    public void AJournalThatCannotBeTakenAsTheMachineStartsKeepsNothing()
    {
        string woz = Woz("unclaimed.woz");
        DesktopSettings settings = Settings();
        using MachineSession session = Session(woz, settings);
        session.Start();
        Lock(session);
        session.Stop();
        Disks(settings).Should().HaveCount(1);

        // A folder where the journal writes its session's file, so taking it for the machine's session fails.
        string blocked = Block(settings, "session.json.tmp");
        session.Start();
        session.Host.HasJournal.Should().BeFalse("the journal could not be taken");
        session.Host.LetGoOfJournal.Should().BeTrue();
        session.KeepsChanges.Should().BeFalse("so Stop and closing ask about every changed disk");
        session.Host.Keeps(Drive).Should().BeFalse();
        session.TakeOutputNotes().Should().Contain(note => note.StartsWith("The recovery journal cannot be kept", StringComparison.Ordinal));
        Media(State(session)).Changed.Should().BeTrue("the machine has the disk the last stop kept");
        Directory.Delete(blocked);

        session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus")), saved: null);
        Disks(settings).Should().BeEmpty("the journal the old machine let go of is not the new one's");
        session.Host.HasJournal.Should().BeTrue();
    }

    /// <summary>
    ///  A journal that cannot be written while the machine runs leaves its last checkpoint standing: the drive's row is
    ///  marked behind, and a stop whose last commit fails says so, keeping the disk as that checkpoint kept it.
    /// </summary>
    [TestMethod]
    public void ALastCommitThatFailsKeepsTheLastCheckpoint()
    {
        string woz = Woz("last-commit.woz");
        DesktopSettings settings = Settings();
        using MachineSession session = Session(woz, settings);
        session.Start();
        Lock(session);
        session.Host.CheckpointNow();

        // Unlocked after the checkpoint, and a folder where the journal writes its file, so no commit goes through.
        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = false });
        string blocked = Block(settings, "journal.json.tmp");
        session.Host.CheckpointNow();
        DeviceState behind = State(session);
        (behind.Recovery?.Behind).Should().BeTrue();
        behind.Summary.Should().Contain("⚠ recovery behind", "the row is marked, as the Drives view marks it");
        behind.RecoveryLine(DateTime.Now).Should().StartWith("behind: the journal could not be written");

        session.Stop();
        session.KeptAll.Should().BeFalse("the last commit failed");
        session.TakeOutputNotes().Should().Contain(note => note.StartsWith("The recovery journal could not be written as the machine stopped", StringComparison.Ordinal));
        Directory.Delete(blocked);
        Media(State(session)).Changed.Should().BeTrue("the journal keeps the disk as of its last checkpoint");
        Media(State(session)).WriteProtected.Should().BeTrue("the change after the checkpoint is not kept");
        Disks(settings).Should().HaveCount(1);
    }

    /// <summary>
    ///  A <c>--machine</c> start of another machine sets the saved one aside with its journal, which keeps its changed
    ///  disk and is offered as the app starts; shown again, the machine has the disk back, changed, and the machine
    ///  shown is set aside in turn only while its journal keeps something.
    /// </summary>
    [TestMethod]
    public void AMachineStartSetsTheSavedMachineAside()
    {
        string woz = Woz("aside.woz");
        DesktopSettings settings = Settings();
        string id = Stopped(woz, settings);

        DesktopSettings named = Reload(settings);
        JsonObject other = MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus"));
        named.ShowNamed(other);
        named.RecoveryId.Should().BeNull("the machine named takes a journal of its own");
        named.SetAside.Select(entry => entry.RecoveryId).Should().Equal(id);

        using (MachineSession session = new(other, saved: null, named, keep: true))
        {
            session.Host.SoundOn = false;
            JsonObject offer = session.SetAside.Should().ContainSingle().Subject;
            (offer["id"] ?? throw new InvalidOperationException("No id.")).GetValue<string>().Should().Be(id);
            (offer["disks"] ?? throw new InvalidOperationException("No disks.")).AsArray().Select(disk => disk?.GetValue<string>()).Should().Equal(woz);
            (offer["name"] ?? throw new InvalidOperationException("No name.")).GetValue<string>().Should().Be("Apple IIe (enhanced)");
        }

        // The app starts again, with the named machine kept: the machine set aside is still offered.
        DesktopSettings again = Reload(named);
        again.SetAside.Select(entry => entry.RecoveryId).Should().Equal(id);
        string shown = again.RecoveryId ?? throw new InvalidOperationException("No recovery id.");
        using (MachineSession session = new(again.Machine ?? other, again.MachineState, again, keep: true))
        {
            session.Host.SoundOn = false;
            session.Changed += (_, _) => session.Host.SoundOn = false;
            session.ShowSetAside(id);
            again.RecoveryId.Should().Be(id);
            session.Name.Should().Be("Apple IIe (enhanced)");
            State(session).Kept.Should().BeTrue("the disk its journal kept is back in its drive");
            Media(State(session)).Changed.Should().BeTrue();
            session.SetAside.Should().BeEmpty("the machine shown kept nothing, so nothing is set aside");
            again.SetAside.Should().BeEmpty();
            session.Invoking(showing => showing.ShowSetAside(shown)).Should().Throw<InvalidOperationException>();
        }

        Reload(again).RecoveryId.Should().Be(id, "the settings keep the machine shown with its own id");
    }

    /// <summary>
    ///  A crash notice answers only for the journal it was about: once a machine set aside, whose own run did not end
    ///  cleanly, is put back, an answer to the shown machine's notice decides nothing, and that machine is set aside in
    ///  turn with what its run kept.
    /// </summary>
    [TestMethod]
    public void ACrashAnswerIsForTheMachineItWasAbout()
    {
        DesktopSettings settings = Settings();
        Crash(Woz("aside-crashed.woz"), settings);
        string aside = settings.RecoveryId ?? throw new InvalidOperationException("No recovery id.");

        // A --machine start of the IIe with another disk, which also ends without stopping.
        DesktopSettings named = Reload(settings);
        string woz = Woz("shown-crashed.woz");
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        configuration["diskImage"] = woz;
        named.ShowNamed(configuration);
        Crash(woz, named);
        string shown = named.RecoveryId ?? throw new InvalidOperationException("No recovery id.");

        using MachineSession session = Session(woz, Reload(named));
        (session.Crashed?["id"]?.GetValue<string>()).Should().Be(shown);
        session.ShowSetAside(aside);
        (session.Crashed?["id"]?.GetValue<string>()).Should().Be(aside, "the machine put back is offered as one found starting is");
        session.Invoking(stale => stale.ResolveCrash(recover: false, shown)).Should().Throw<InvalidOperationException>();
        Disks(aside).Should().HaveCount(1, "the answer for the other machine let nothing go");
        session.SetAside.Select(offer => offer["id"]?.GetValue<string>()).Should().Equal(shown);

        session.ResolveCrash(recover: false, aside).Should().BeTrue();
        Disks(aside).Should().BeEmpty();
        Disks(shown).Should().HaveCount(1, "the machine set aside keeps what its run kept");
    }

    /// <summary>
    ///  A machine set aside keeps its journal until the person discards it, by the revision they were asked about: a
    ///  stale one lets nothing go.
    /// </summary>
    [TestMethod]
    public void AMachineSetAsideIsDiscardedOnlyAsAsked()
    {
        string woz = Woz("aside-discarded.woz");
        DesktopSettings settings = Settings();
        string id = Stopped(woz, settings);

        DesktopSettings named = Reload(settings);
        JsonObject other = MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus"));
        named.ShowNamed(other);
        using MachineSession session = new(other, saved: null, named, keep: true);
        session.Host.SoundOn = false;
        session.DiscardSetAside(id, "0000000000000000").Should().BeFalse("the journal is not at that revision");
        Disks(id).Should().HaveCount(1, "nothing was let go");
        string revision = (session.SetAside.Single()["revision"] ?? throw new InvalidOperationException("No revision.")).GetValue<string>();
        session.DiscardSetAside(id, revision).Should().BeTrue();
        Disks(id).Should().BeEmpty();
        session.SetAside.Should().BeEmpty();
        Reload(named).SetAside.Should().BeEmpty("the settings no longer set it aside");
    }

    /// <summary>
    ///  A <c>--machine</c> start that names a machine set aside takes that machine's id back, and sets the one kept
    ///  until then aside; the settings keep both as the app starts again.
    /// </summary>
    [TestMethod]
    public void AMachineNamedAgainTakesItsIdBack()
    {
        DesktopSettings settings = Settings();
        JsonObject first = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        JsonObject other = MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus"));
        settings.Machine = first;
        settings.RecoveryId = "desktop-first";

        settings.ShowNamed(other);
        settings.RecoveryId.Should().BeNull();
        JsonNode.DeepEquals(settings.Machine, other).Should().BeTrue("the machine named is the one kept from here");
        settings.RecoveryId = "desktop-other";

        settings.MachineState = new JsonObject { ["cards"] = new JsonObject() };
        JsonObject? state = settings.ShowNamed(first);
        settings.RecoveryId.Should().Be("desktop-first", "the machine named was set aside with its own id");
        state.Should().BeNull("the first machine was set aside with no cards and media of its own");
        settings.SetAside.Select(entry => entry.RecoveryId).Should().Equal("desktop-other");

        DesktopSettings again = Reload(settings);
        again.RecoveryId.Should().Be("desktop-first");
        SetAsideMachine aside = again.SetAside.Should().ContainSingle().Subject;
        aside.RecoveryId.Should().Be("desktop-other");
        JsonNode.DeepEquals(aside.Machine, other).Should().BeTrue();
        (aside.MachineState?["cards"]).Should().NotBeNull("its cards and media are set aside with it");

        again.ShowNamed(first);
        again.SetAside.Should().ContainSingle("naming the machine kept sets nothing aside");

        // Named again, the other machine takes its id and its cards and media back, and the first is set aside.
        JsonObject? back = again.ShowNamed(other);
        (back?["cards"]).Should().NotBeNull("a machine named again is set up with its cards and media");
        again.RecoveryId.Should().Be("desktop-other");
        again.SetAside.Select(entry => entry.RecoveryId).Should().Equal("desktop-first");
    }

    /// <summary>
    ///  The shared checkpoints commit what the host's look returns, tell the host after each commit, and commit nothing
    ///  once the machine is gone or they are disposed.
    /// </summary>
    [TestMethod]
    public void CheckpointsCommitWhatTheMachineGivesUntilItIsGone()
    {
        string id = $"test-{Guid.NewGuid():N}";
        RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");
        int kept = 0;
        bool gone = false;
        using JournalCheckpoints checkpoints = new(journal, take => gone ? null : take([], arg2: false), _ => kept++);
        checkpoints.Checkpoint();
        kept.Should().Be(1, "the first look commits, even with nothing changed");
        File.Exists(Path.Join(RecoveryJournal.Root, id, "journal.json")).Should().BeTrue();

        gone = true;
        checkpoints.Checkpoint();
        kept.Should().Be(1, "a machine that is gone keeps nothing");

        gone = false;
        checkpoints.Dispose();
        checkpoints.Checkpoint();
        kept.Should().Be(1, "disposed checkpoints take no more");
        journal.Release();
    }

    // A folder in place of a file the journal writes, so writing it fails as a file system refusing it would; the
    // test deletes it to let the journal write again.
    private static string Block(DesktopSettings settings, string file)
    {
        string path = Path.Join(RecoveryJournal.Root, settings.RecoveryId, file);
        Directory.CreateDirectory(path);
        return path;
    }

    // The machine kept in the settings, with the WOZ, run, its disk changed, and stopped: its journal keeps the disk.
    private static string Stopped(string woz, DesktopSettings settings)
    {
        using MachineSession session = Session(woz, settings);
        session.Start();
        Lock(session);
        session.Stop();
        return settings.RecoveryId ?? throw new InvalidOperationException("No recovery id.");
    }

    // The Disk II drive the WOZ is in.
    private const string Drive = "disk1";

    // A run that ends as its process ends: the disk changed, kept by a checkpoint, and nothing written after.
    private static void Crash(string woz, DesktopSettings settings)
    {
        MachineSession session = Session(woz, settings);
        session.Start();
        Lock(session);
        session.Host.CheckpointNow();
        session.Host.Abandon();
    }

    // The app's machine, an enhanced IIe with the WOZ in its first drive, kept in the settings with its journal.
    private static MachineSession Session(string woz, DesktopSettings settings)
    {
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        configuration["diskImage"] = woz;
        MachineSession session = new(settings.Machine ?? configuration, settings.MachineState, settings, keep: true);

        // No sound: the tests' machines run at once, and none needs the host's audio device.
        session.Host.SoundOn = false;
        session.Changed += (_, _) => session.Host.SoundOn = false;
        return session;
    }

    // A debug launch of the same machine with the app's recovery id.
    private static JsonObject Launch(string woz, DesktopSettings settings) => new()
    {
        ["machine"] = "apple2",
        ["model"] = "iie-enhanced",
        ["diskImage"] = woz,
        ["recoveryId"] = settings.RecoveryId,
        ["stopOnEntry"] = true,
    };

    // Waits for the debug console to say something.
    private static void Said(DapTestClient client, string text)
    {
        string said = "";
        while (!said.Contains(text, StringComparison.Ordinal))
        {
            said = client.Event("output").String("output") ?? "";
        }
    }

    // Settings in a file of their own, as the app keeps them.
    private static DesktopSettings Settings()
    {
        string path = Path.Join(s_root, $"settings-{Guid.NewGuid():N}.json");
        DesktopSettings settings = DesktopSettings.Load(path);
        lock (s_paths) { s_paths[settings] = path; }
        return settings;
    }

    // The same settings read again, as the app's next start reads them.
    private static DesktopSettings Reload(DesktopSettings settings)
    {
        settings.Save().Should().BeTrue();
        string path;
        lock (s_paths) { path = s_paths[settings]; }
        DesktopSettings again = DesktopSettings.Load(path);
        lock (s_paths) { s_paths[again] = path; }
        return again;
    }

    // Each test's settings file.
    private static readonly Dictionary<DesktopSettings, string> s_paths = [];

    // Changes the disk as the person does, through the app: the lock, which a WOZ keeps, is a change to save.
    private static void Lock(MachineSession session)
    {
        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
        Media(State(session)).Changed.Should().BeTrue("a WOZ's lock is a change to its image");
    }

    // A drive's media, which must be there.
    private static MediaState Media(DeviceState state) => state.Media ?? throw new InvalidOperationException("The drive is empty.");

    private static DeviceState State(MachineSession session) =>
        session.Host.DeviceStates().FirstOrDefault(device => device.Id == Drive) ?? throw new InvalidOperationException("The machine has no first drive.");

    // The journal's session.json, as its last session or a decision left it.
    private static JsonObject Session(DesktopSettings settings) =>
        JsonNode.Parse(File.ReadAllText(Path.Join(RecoveryJournal.Root, settings.RecoveryId, "session.json")))?.AsObject()
            ?? throw new InvalidOperationException("No session.");

    // The disks the journal names.
    private static JsonArray Disks(DesktopSettings settings) =>
        Disks(settings.RecoveryId ?? throw new InvalidOperationException("No recovery id."));

    // The disks a journal names, by its id.
    private static JsonArray Disks(string id)
    {
        string journal = Path.Join(RecoveryJournal.Root, id, "journal.json");
        return File.Exists(journal) ? JsonNode.Parse(File.ReadAllText(journal))?["disks"]?.AsArray() ?? [] : [];
    }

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

    // A client that speaks media's answers.
    private static JsonObject Speaking() => new() { ["supportsRetrocoreMedia"] = 1 };
}
