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
        DesktopUser settings = Settings();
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
        using (MachineSession again = Session(woz, settings))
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
        DesktopUser settings = Settings();
        Crash(woz, settings);

        using MachineSession again = Session(woz, settings);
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
        DesktopUser settings = Settings();
        Crash(woz, settings);

        using (MachineSession again = Session(woz, settings))
        {
            again.Crashed.Should().NotBeNull();
            again.ResolveCrash(recover: false).Should().BeTrue();
            DeviceState state = State(again);
            Media(state).Changed.Should().BeFalse("the disk is its image again");
            Media(state).WriteProtected.Should().BeFalse();
            state.Kept.Should().BeFalse();
            again.Invoking(session => session.ResolveCrash(recover: true)).Should().Throw<InvalidOperationException>("there is nothing left to decide");
        }

        File.Exists(Path.Join(RecoveryJournal.Root, Id(settings), "journal.json")).Should().BeFalse();
    }

    /// <summary>
    ///  A machine started without deciding takes the journal for its own session, with the kept disk in its drive, and
    ///  the run that ended is offered no more.
    /// </summary>
    [TestMethod]
    public void StartingAKilledMachineAdoptsWhatItKept()
    {
        string woz = Woz("adopted.woz");
        DesktopUser settings = Settings();
        Crash(woz, settings);

        using MachineSession again = Session(woz, settings);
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
        DesktopUser settings = Settings();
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
    ///  Switching to another machine while a run that ended is offered sets that machine aside with its journal, as it
    ///  was left, rather than emptying it: the new machine, a quick start of its own, has nothing to decide, and the
    ///  machine set aside is offered with what its run kept.
    /// </summary>
    [TestMethod]
    public void SwitchingSetsAKilledMachineAside()
    {
        string woz = Woz("offered.woz");
        DesktopUser settings = Settings();
        Crash(woz, settings);
        string id = Id(settings);

        using MachineSession again = Session(woz, settings);
        again.Crashed.Should().NotBeNull();
        again.Switch(IIPlus());
        again.Crashed.Should().BeNull("the machine shown now is another, with a journal of its own");
        again.Invoking(session => session.ResolveCrash(recover: true)).Should().Throw<InvalidOperationException>();
        Disks(id).Should().HaveCount(1, "the machine set aside keeps what its run kept");
        again.SetAside.Select(offer => offer["id"]?.GetValue<string>()).Should().Equal(id);
        Id(settings).Should().NotBe(id);
    }

    /// <summary>
    ///  A Stop whose machine cannot be built again, as its file cannot be read, leaves the machine in place, without
    ///  the journal, which keeps its changed disk; switching to another machine then sets it aside with that journal, and
    ///  the new one, a quick start of its own, gets nothing of the old one's.
    /// </summary>
    [TestMethod]
    public void AMachineLeftInPlaceByAFailedStopKeepsItsJournal()
    {
        string woz = Woz("left.woz");
        DesktopUser settings = Settings();
        using MachineSession session = Session(woz, settings);
        string id = Id(settings);
        session.Start();
        Lock(session);

        // The machine cannot be built again: its file is not a machine file for a moment.
        string file = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        string text = File.ReadAllText(file);
        File.WriteAllText(file, "not a machine");
        session.Invoking(stopping => stopping.Stop()).Should().Throw<ArgumentException>();
        File.WriteAllText(file, text);
        session.Running.Should().BeTrue("the machine left in place runs on");
        session.Host.HasJournal.Should().BeFalse("it let go of the journal as it stopped");
        session.Host.LetGoOfJournal.Should().BeTrue();
        Disks(id).Should().HaveCount(1, "the journal keeps the changed disk");

        session.Switch(IIPlus());
        session.Host.HasJournal.Should().BeTrue();
        Disks(Id(settings)).Should().BeEmpty("the new machine's journal is its own");
        Disks(id).Should().HaveCount(1, "the old machine's disk stays in its journal");
        session.SetAside.Select(offer => offer["id"]?.GetValue<string>()).Should().Equal(id);
    }

    /// <summary>
    ///  Switching to another machine keeps the machine shown, with its changed disk in its journal, as a recent quick
    ///  start set aside: offered as the app starts, and shown again with the disk back, changed, setting the other aside
    ///  only while its journal keeps something.
    /// </summary>
    [TestMethod]
    public void SwitchingMachinesSetsTheOldOneAside()
    {
        string woz = Woz("switched.woz");
        DesktopUser settings = Settings();
        string id = Stopped(woz, settings);
        string other;
        using (MachineSession session = Session(woz, settings))
        {
            Disks(id).Should().HaveCount(1);
            session.Switch(IIPlus());
            session.Host.HasJournal.Should().BeTrue();
            other = Id(settings);
            other.Should().NotBe(id, "the machine switched to is a quick start of its own");
        }

        Disks(id).Should().HaveCount(1, "the old machine's disk stays with it");
        using (MachineSession session = Session(woz, settings))
        {
            session.Name.Should().Be("Apple II Plus", "the app starts with the machine shown last");
            JsonObject offer = session.SetAside.Should().ContainSingle().Subject;
            (offer["id"]?.GetValue<string>()).Should().Be(id);
            (offer["name"]?.GetValue<string>()).Should().Be("Apple IIe (enhanced)");
            session.ShowSetAside(id);
            Id(settings).Should().Be(id);
            State(session).Kept.Should().BeTrue("the disk its journal kept is back in its drive");
            Media(State(session)).Changed.Should().BeTrue();
            session.SetAside.Should().BeEmpty("the machine shown before kept nothing, so nothing is set aside");
            session.Invoking(showing => showing.ShowSetAside(other)).Should().Throw<InvalidOperationException>();
        }

        (new MachineLibrary(settings.Places).List([])["recent"] as JsonArray ?? []).Select(entry => entry?["id"]?.GetValue<string>())
            .Should().Contain([id, other], "both are recent quick starts");
    }

    /// <summary>
    ///  One process has a journal at a time: a debug session launched with the app's machine's id keeps none while the
    ///  app has it, and the app keeps none while a debug session has it, asking about its changed disks as before.
    /// </summary>
    [TestMethod]
    public void TheAppAndADebugSessionNeverBothTakeAJournal()
    {
        string woz = Woz("shared.woz");
        DesktopUser settings = Settings();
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

            using MachineSession second = Session(woz, settings);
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
        DesktopUser settings = Settings();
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

        configuration["model"] = "100";
        DesktopUser settings = Settings();
        using MachineSession session = new(settings.Settings, DesktopMachines.Load(settings.Places), named: configuration);
        session.Host.SoundOn = false;
        session.Start();
        for (int i = 0; i < 200 && session.Host.CycleCount < 2 * 2_457_600; i++) { Thread.Sleep(50); }
        File.Exists(image).Should().BeFalse("nothing is written before a checkpoint");
        session.Host.CheckpointNow();
        new FileInfo(image).Length.Should().Be(32 * 1024, "the checkpoint wrote the RAM, which the ROM has changed");
    }

    /// <summary>
    ///  A machine whose journal cannot be taken as it starts runs without one: it keeps none of its changed disks, so
    ///  Stop and closing ask about every one, and the window is told; switching to another machine sets it aside with
    ///  the journal it let go of, which keeps what the machine's last stop kept.
    /// </summary>
    [TestMethod]
    public void AJournalThatCannotBeTakenAsTheMachineStartsKeepsNothing()
    {
        string woz = Woz("unclaimed.woz");
        DesktopUser settings = Settings();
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

        string id = Id(settings);
        session.Switch(IIPlus());
        Disks(settings).Should().BeEmpty("the new machine's journal is its own");
        Disks(id).Should().HaveCount(1, "the old machine keeps what its last stop kept");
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
        DesktopUser settings = Settings();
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
    ///  A <c>--machine</c> start of another machine is a new quick start, and sets the machine shown aside with its
    ///  journal, which keeps its changed disk and is offered as the app starts, the next time too, until the person
    ///  decides.
    /// </summary>
    [TestMethod]
    public void AMachineStartSetsTheShownMachineAside()
    {
        string woz = Woz("aside.woz");
        DesktopUser settings = Settings();
        string id = Stopped(woz, settings);

        using (MachineSession session = new(settings.Settings, DesktopMachines.Load(settings.Places), named: IIPlus()))
        {
            session.Host.SoundOn = false;
            Id(settings).Should().NotBe(id, "the machine named takes a journal of its own");
            JsonObject offer = session.SetAside.Should().ContainSingle().Subject;
            (offer["id"] ?? throw new InvalidOperationException("No id.")).GetValue<string>().Should().Be(id);
            (offer["disks"] ?? throw new InvalidOperationException("No disks.")).AsArray().Select(disk => disk?.GetValue<string>()).Should().Equal(woz);
            (offer["name"] ?? throw new InvalidOperationException("No name.")).GetValue<string>().Should().Be("Apple IIe (enhanced)");
        }

        // The app starts again, with the named machine shown: the machine set aside is still offered.
        using MachineSession again = Session(woz, settings);
        again.Name.Should().Be("Apple II Plus");
        again.SetAside.Select(offer => offer["id"]?.GetValue<string>()).Should().Equal(id);
    }

    /// <summary>
    ///  A crash notice answers only for the journal it was about: once a machine set aside, whose own run did not end
    ///  cleanly, is put back, an answer to the shown machine's notice decides nothing, and that machine is set aside in
    ///  turn with what its run kept.
    /// </summary>
    [TestMethod]
    public void ACrashAnswerIsForTheMachineItWasAbout()
    {
        DesktopUser settings = Settings();
        Crash(Woz("aside-crashed.woz"), settings);
        string aside = Id(settings);

        // A --machine start of the IIe with another disk, which also ends without stopping.
        string woz = Woz("shown-crashed.woz");
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        configuration["diskImage"] = woz;
        new MachineSession(settings.Settings, DesktopMachines.Load(settings.Places), named: configuration).Dispose();
        Crash(woz, settings);
        string shown = Id(settings);

        using MachineSession session = Session(woz, settings);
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
        DesktopUser settings = Settings();
        string id = Stopped(woz, settings);

        using MachineSession session = new(settings.Settings, DesktopMachines.Load(settings.Places), named: IIPlus());
        session.Host.SoundOn = false;
        session.DiscardSetAside(id, "0000000000000000").Should().BeFalse("the journal is not at that revision");
        Disks(id).Should().HaveCount(1, "nothing was let go");
        string revision = (session.SetAside.Single()["revision"] ?? throw new InvalidOperationException("No revision.")).GetValue<string>();
        session.DiscardSetAside(id, revision).Should().BeTrue();
        Disks(id).Should().BeEmpty();
        session.SetAside.Should().BeEmpty();
        DesktopMachines.Load(settings.Places).SetAside.Should().BeEmpty("the app no longer sets it aside");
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

    /// <summary>
    ///  The shared shutdown reports a history write failure separately from a successful journal close.
    /// </summary>
    [TestMethod]
    public void ShutdownReportsAHistoryFailureSeparately()
    {
        string id = $"test-{Guid.NewGuid():N}";
        RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");
        MediaHistory store = new(Path.Join(s_root, $"history-failure-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ => throw new IOException("history unavailable"),
        };

        using HistoryKeeper keeper = new(id, "Apple IIe", store);
        using JournalCheckpoints checkpoints = new(journal, take => take([], arg2: false), _ => { }, keeper);
        WozDisk disk = DiskIIImage.Load(new byte[35 * 16 * 256], "dsk").Disk;
        keeper.Saved(OutputDevice.Printer("printer", "test"), disk, "disk", disk.Snapshot(), source: null);
        keeper.Flush();
        checkpoints.FinishHistory(TimeSpan.FromSeconds(1)).Should().Contain("media history").And.Contain("history unavailable");
        checkpoints.HistoryFailure.Should().Be(checkpoints.FinishHistory());
        journal.Failure.Should().BeNull("the journal is independent of the history failure");
        journal.Release();
    }

    /// <summary>
    ///  A history writer still held at shutdown is reported as a timeout rather than a journal failure.
    /// </summary>
    [TestMethod]
    public void ShutdownReportsAHistoryTimeout()
    {
        string id = $"test-{Guid.NewGuid():N}";
        RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");
        using ManualResetEventSlim entered = new();
        using ManualResetEventSlim release = new();
        MediaHistory store = new(Path.Join(s_root, $"history-timeout-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                entered.Set();
                if (!release.Wait(TimeSpan.FromSeconds(15))) { throw new IOException("history barrier timed out"); }
            },
        };

        using HistoryKeeper keeper = new(id, "Apple IIe", store);
        using JournalCheckpoints checkpoints = new(journal, take => take([], arg2: false), _ => { }, keeper);
        WozDisk disk = DiskIIImage.Load(new byte[35 * 16 * 256], "dsk").Disk;
        keeper.Saved(OutputDevice.Printer("printer", "test"), disk, "disk", disk.Snapshot(), source: null);
        try
        {
            entered.Wait(TimeSpan.FromSeconds(15)).Should().BeTrue();
            checkpoints.FinishHistory(TimeSpan.Zero).Should().Contain("did not finish writing");
            journal.Failure.Should().BeNull();
        }
        finally
        {
            release.Set();
            keeper.Flush();
            journal.Release();
        }
    }

    /// <summary>
    ///  Desktop queues a history shutdown failure separately from its successful journal close.
    /// </summary>
    [TestMethod]
    public void DesktopQueuesAHistoryShutdownFailureSeparately()
    {
        string woz = Woz("history-shutdown.woz");
        string id = $"test-{Guid.NewGuid():N}";
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        configuration["diskImage"] = woz;
        MediaHistory store = new(Path.Join(s_root, $"desktop-history-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ => throw new IOException("desktop history unavailable"),
        };

        using MachineHost host = new(configuration, recoveryId: id, historyFactory: journal => new(journal.Id, journal.Name, store));
        host.SoundOn = false;
        host.Start();
        host.CloseJournal().Should().BeNull("the journal itself closed successfully");
        host.TakeJournalNotes().Should().Contain(note => note.Contains("media history", StringComparison.Ordinal)
            && note.Contains("desktop history unavailable", StringComparison.Ordinal));
    }

    // A folder in place of a file the journal writes, so writing it fails as a file system refusing it would; the
    // test deletes it to let the journal write again.
    private static string Block(DesktopUser settings, string file)
    {
        string path = Path.Join(RecoveryJournal.Root, Id(settings), file);
        Directory.CreateDirectory(path);
        return path;
    }

    // The machine kept in the settings, with the WOZ, run, its disk changed, and stopped: its journal keeps the disk.
    private static string Stopped(string woz, DesktopUser settings)
    {
        using MachineSession session = Session(woz, settings);
        session.Start();
        Lock(session);
        session.Stop();
        return Id(settings);
    }

    // The Disk II drive the WOZ is in.
    private const string Drive = "disk1";

    // A run that ends as its process ends: the disk changed, kept by a checkpoint, and nothing written after.
    private static void Crash(string woz, DesktopUser settings)
    {
        MachineSession session = Session(woz, settings);
        session.Start();
        Lock(session);
        session.Host.CheckpointNow();
        session.Host.Abandon();
    }

    // The app's machine, the one it showed last, or an enhanced IIe with the WOZ in its first drive, made a quick start,
    // with its journal.
    private static MachineSession Session(string woz, DesktopUser settings)
    {
        DesktopMachines machines = DesktopMachines.Load(settings.Places);
        JsonObject? named = null;
        if (machines.MachineFile is null)
        {
            named = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
            named["diskImage"] = woz;
        }

        MachineSession session = new(settings.Settings, machines, named: named);

        // No sound: the tests' machines run at once, and none needs the host's audio device.
        session.Host.SoundOn = false;
        session.Changed += (_, _) => session.Host.SoundOn = false;
        return session;
    }

    // The Apple II Plus, as Switch Machine sets it up.
    private static JsonObject IIPlus() => MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iiplus"));

    // The recovery id of the machine the app shows, its machine file's id.
    private static string Id(DesktopUser settings) =>
        MachineFile.Read(DesktopMachines.Load(settings.Places).MachineFile ?? throw new InvalidOperationException("No machine shown.")).Id;

    // A debug launch of the same machine with the app's recovery id.
    private static JsonObject Launch(string woz, DesktopUser settings) => new()
    {
        ["machine"] = "apple2",
        ["model"] = "iie-enhanced",
        ["diskImage"] = woz,
        ["recoveryId"] = Id(settings),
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

    // A user of the app of their own.
    private static DesktopUser Settings() => DesktopUser.In(s_root);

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
    private static JsonObject Session(DesktopUser settings) =>
        JsonNode.Parse(File.ReadAllText(Path.Join(RecoveryJournal.Root, Id(settings), "session.json")))?.AsObject()
            ?? throw new InvalidOperationException("No session.");

    // The disks the journal names.
    private static JsonArray Disks(DesktopUser settings) => Disks(Id(settings));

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
