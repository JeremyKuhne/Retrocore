// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Avalonia.Controls;
using System.Collections.Concurrent;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop's History picker: a drive's disk's versions, and its damaged versions among them by time, each
///  with what can be done with it; a damaged version can only be deleted.
/// </summary>
[TestClass]
public sealed class DesktopHistoryTests
{
    /// <summary>
    ///  Window samples competing with a machine at Max do not change where an exact-cycle hold stops.
    /// </summary>
    [TestMethod]
    public void MaxSpeedHoldIsExactWhileTheWindowSamples()
    {
        const ulong Limit = 4_000_003;
        using MachineHost host = new(new() { ["machine"] = "apple2", ["roms"] = "sdk", ["controllers"] = false })
        {
            Speed = 0,
            SoundOn = false,
        };

        using ManualResetEventSlim sampled = new();
        using CancellationTokenSource stop = new();
        bool sampledWhileRunning = false;
        Thread window = new(() =>
        {
            while (!stop.IsCancellationRequested)
            {
                ulong cycles = host.Sample().Cycles;
                sampledWhileRunning |= cycles is > 0 and < Limit;
                sampled.Set();
                Thread.Sleep(1);
            }
        });

        host.HoldAt(0);
        host.Start();
        window.Start();
        try
        {
            sampled.Wait(TimeSpan.FromSeconds(5)).Should().BeTrue();
            host.HoldAt(Limit);
            SpinWait.SpinUntil(() => host.CycleCount >= Limit, TimeSpan.FromSeconds(10)).Should().BeTrue();
            host.WaitHeld();
            host.Sample().Cycles.Should().Be(Limit);
        }
        finally
        {
            stop.Cancel();
            window.Join();
        }

        sampledWhileRunning.Should().BeTrue();
    }

    /// <summary>
    ///  Fast paste unthrottles the queue without changing what is on screen at the same guest cycle.
    /// </summary>
    [TestMethod]
    public void AFastPasteKeepsTheGuestResult()
    {
        Paste(fast: true).Should().Be(Paste(fast: false));

        static string Paste(bool fast)
        {
            JsonObject configuration = new() { ["machine"] = "apple2", ["roms"] = "sdk", ["controllers"] = false };
            if (fast) { configuration["pasteSpeed"] = "fast"; }
            using MachineHost host = new(configuration) { Speed = 0, SoundOn = false };
            host.HoldAt(1_000_000);
            host.Start();
            WaitForCycle(1_000_000);
            host.Speed = 1;
            host.FastPaste.Should().Be(fast);
            host.Type("10 PRINT 1\r20 PRINT 2\r").Should().Be((22, 0));
            if (fast) { SpinWait.SpinUntil(() => host.Accelerated, TimeSpan.FromSeconds(5)).Should().BeTrue(); }
            host.HoldAt(2_100_000);
            WaitForCycle(2_100_000);
            (host.Basic()?.Lines).Should().Be(2);
            return host.ScreenText();

            void WaitForCycle(ulong limit)
            {
                SpinWait.SpinUntil(() => host.CycleCount == limit, TimeSpan.FromSeconds(10)).Should().BeTrue();
                host.WaitHeld();
            }
        }
    }

    /// <summary>
    ///  Paste (fast) unthrottles its own text with the setting at Normal, and the paste after it is at the machine's
    ///  speed again.
    /// </summary>
    /// <param name="interrupted">Whether Ctrl+C drops the fast text before it is all typed.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PasteFastIsForThatPasteAlone(bool interrupted)
    {
        JsonObject configuration = new() { ["machine"] = "apple2", ["roms"] = "sdk", ["controllers"] = false };
        using MachineHost host = new(configuration) { Speed = 0, SoundOn = false };
        host.HoldAt(1_000_000);
        host.Start();
        host.WaitHeld();
        host.Speed = 1;
        host.FastPaste.Should().BeFalse();

        host.Type(new string('A', interrupted ? 5_000 : 200), fast: true);
        host.HoldAt(ulong.MaxValue);
        SpinWait.SpinUntil(() => host.Accelerated, TimeSpan.FromSeconds(30)).Should().BeTrue();
        if (interrupted) { host.Key(3); }
        SpinWait.SpinUntil(() => !host.Accelerated, TimeSpan.FromSeconds(30)).Should().BeTrue();

        host.Type(new string('B', 200));
        SpinWait.SpinUntil(() => host.Accelerated, TimeSpan.FromMilliseconds(500)).Should().BeFalse();
        host.FastPaste.Should().BeFalse();
    }

    /// <summary>
    ///  Dismissing the final warning does not change its retained failure state; only its explicit action allows close.
    /// </summary>
    [TestMethod]
    public void AFinalHistoryWarningRequiresAcknowledgementAfterDismissal()
    {
        FinalHistoryCloseState state = new();
        long first = state.Fail("The media history could not be written: timed out");

        state.Closed.Should().BeFalse();
        state.Warning.Should().NotBeNull("a repeated close attempt can show the warning again");
        state.Complete();
        state.Closed.Should().BeFalse("dismissal cannot complete a failed close");
        state.Warning.Should().NotBeNull();
        state.TryShowWarning(first).Should().BeTrue();
        state.TryShowWarning(first).Should().BeFalse("a repeated close request must not stack another warning");

        state.KeepOpen(first).Should().BeTrue();
        state.Closed.Should().BeFalse();
        state.Warning.Should().BeNull();
        long second = state.Fail("The machine's output could not be finalized before close: disk full", canKeepOpen: true);
        state.CanKeepOpen.Should().BeTrue();
        state.Acknowledge(first).Should().BeFalse("an older close warning cannot authorize the new attempt");
        state.KeepOpen(first).Should().BeFalse();
        state.Acknowledge(second).Should().BeTrue();
        state.Closed.Should().BeTrue();
        state.Warning.Should().BeNull();

        state.Fail("The recovery journal could not be written as the machine stopped; disk full").Should().BeGreaterThan(second);
        state.Closed.Should().BeFalse("a later close failure needs its own acknowledgement");
        state.Warning.Should().Contain("recovery journal");
        state.TryShowWarning(state.Attempt).Should().BeTrue("the later failure is a new close attempt");
    }

    /// <summary>
    ///  Dismissing a non-recoverable final warning lets the next close request show its acknowledgement again.
    /// </summary>
    [TestMethod]
    public void DismissedFinalWarningCanBeShownAgain()
    {
        FinalHistoryCloseState state = new();
        long attempt = state.Fail("The media history could not be written: timed out");

        state.TryShowWarning(attempt).Should().BeTrue();
        state.ReleaseWarningDisplay(attempt);
        state.TryShowWarning(attempt).Should().BeTrue();
        state.TryShowWarning(attempt).Should().BeFalse("only one warning for the attempt may be visible at a time");
    }

    /// <summary>
    ///  Dismissing or evicting a recoverable close warning takes the same Keep Open action.
    /// </summary>
    [TestMethod]
    public void DismissingOrEvictingARecoverableCloseWarningKeepsTheWindowOpen()
    {
        StackPanel layer = new();
        int keptOpen = 0;
        Border dismissedWarning = new();
        Notification.RegisterDismissal(dismissedWarning, () => keptOpen++);
        layer.Children.Add(dismissedWarning);

        Notification.Dismiss(layer, dismissedWarning);
        keptOpen.Should().Be(1);

        Border evictedWarning = new();
        Notification.RegisterDismissal(evictedWarning, () => keptOpen++);
        layer.Children.Add(evictedWarning);
        layer.Children.Add(new Border());
        layer.Children.Add(new Border());
        layer.Children.Add(new Border());
        Notification.Trim(layer);

        keptOpen.Should().Be(2, "the oldest warning was evicted from the three-notification stack");
        layer.Children.Count.Should().Be(3);
    }

    /// <summary>
    ///  As another machine takes a machine's place, what was said of the one before goes, and what is about a third
    ///  machine stays, unless that is the one shown now.
    /// </summary>
    [TestMethod]
    public void SwitchingMachinesClearsWhatWasSaidOfTheOneBefore()
    {
        StackPanel layer = new();
        Border before = new();
        Border third = new() { Tag = "third" };
        Border now = new() { Tag = "now" };
        layer.Children.AddRange([before, third, now]);

        Notification.ClearForSwitch(layer, "now");
        layer.Children.Should().Equal(third);

        Notification.ClearForSwitch(layer, shown: null);
        layer.Children.Should().Equal(third);
    }

    /// <summary>
    ///  A released journal's final warning remains the close work on the next attempt instead of starting preflight.
    /// </summary>
    [TestMethod]
    public void AFinalWarningIsPendingAfterTheJournalIsReleased()
    {
        string root = Path.Join(AppContext.BaseDirectory, $"retrocore-close-state-{Guid.NewGuid():N}");
        try
        {
            DesktopUser user = DesktopUser.In(root);
            CatalogMachine altair = MachineCatalog.ById("altair") ?? throw new AssertFailedException("Altair is not in the catalog.");
#pragma warning disable TOUKI0027 // Keep the persisted session's named configuration together.
            using MachineSession session = new(
                user.Settings,
                user.Machines,
                named: MachineCatalog.Configuration(altair));
#pragma warning restore TOUKI0027
            session.Start();
            session.Host.Pause();
            session.Host.WaitHeld();
            session.Host.HasJournal.Should().BeTrue();

            session.CloseJournalForExit().Should().BeEmpty();
            session.Host.HasJournal.Should().BeFalse();
            session.Host.LetGoOfJournal.Should().BeTrue();
            FinalHistoryCloseState state = new();
            long attempt = state.Fail("The media history could not be written as the machine stopped: timed out");

            state.Pending.Should().BeTrue("the second close must return to this acknowledgement");
            state.Fail("new preflight warning").Should().Be(attempt, "pending close work is not replaced");
            state.Warning.Should().Contain("timed out");
            state.Acknowledge(attempt).Should().BeTrue();
            state.Pending.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }

    /// <summary>
    ///  A close action from a replaced host cannot authorize the host now shown.
    /// </summary>
    [TestMethod]
    public void AFinalCloseActionIsScopedToItsHost()
    {
        object first = new();
        object second = new();
        FinalHistoryCloseState state = new();
        long attempt = state.Fail(
            "The machine's output could not be finalized before close: disk full",
            canKeepOpen: true,
            host: first);

        state.InvalidateFor(second).Should().BeTrue();
        state.Pending.Should().BeFalse();
        state.Acknowledge(attempt, second).Should().BeFalse();
        state.Closed.Should().BeFalse("stale acknowledgement cannot close a different host");
        state.Fail("The new host's warning", host: second).Should().NotBe(attempt);
        state.Pending.Should().BeTrue();
    }

    /// <summary>
    ///  Replacing a host invalidates a stale close action before the replacement's changed media are reviewed.
    /// </summary>
    [TestMethod]
    public void AHostReplacementMustRestartClosePreflight()
    {
        object first = new();
        object second = new();
        FinalHistoryCloseState state = new();
        long stale = state.Fail("old host output failure", canKeepOpen: true, host: first);

        state.InvalidateFor(second).Should().BeTrue();
        state.Pending.Should().BeFalse("the replacement follows normal Hold and dirty-media review");
        state.Acknowledge(stale, first).Should().BeFalse();
        state.Acknowledge(stale, second).Should().BeFalse();
        state.Closed.Should().BeFalse("only the replacement's own preflight may authorize close");
    }

    /// <summary>
    ///  The immutable final outcome restores a warning even when its earlier live-status note was already consumed.
    /// </summary>
    [TestMethod]
    public void FinalHistoryFailureIsReportedWithoutDuplicatingLiveStatus()
    {
        string[] recovery = ["The media history can be written again."];
        MachineSession.FinalCloseNotes(recovery, historyFailure: null).Should().BeEmpty();
        MachineSession.FinalCloseNotes([], historyFailure: "history writes timed out").Should().ContainSingle();
        MachineSession.FinalCloseNotes(
            ["The media history could not be written: old failure"],
            historyFailure: null).Should().BeEmpty();

#pragma warning disable TOUKI0027
        string[] queued = ["The media history could not be written: history writes timed out", "The recovery journal was closed."];
        string[] expected = ["The recovery journal was closed.", "The media history could not be written as the machine stopped: history writes timed out"];
#pragma warning restore TOUKI0027
        MachineSession.FinalCloseNotes(queued, "history writes timed out").Should().Equal(expected);
    }

    /// <summary>
    ///  A replacement keeps the old host's immutable final failure after its live failure was already displayed.
    /// </summary>
    [TestMethod]
    public void AFinalHistoryFailureSurvivesReplacementAfterItsLiveStatusWasDrained()
    {
        using MachineSession session = Session();
        MachineHost replaced = session.Host;
        ConcurrentQueue<string> journalNotes = Private<ConcurrentQueue<string>>(replaced, "_journalNotes");
        journalNotes.Enqueue("The media history could not be written: store full");
        session.TakeOutputNotes().Should().ContainSingle();

        string failure = "history writes did not finish";
        Field(replaced, "_finalHistoryFailure").SetValue(replaced, failure);
        CatalogMachine altair = MachineCatalog.ById("altair") ?? throw new AssertFailedException("Altair is not in the catalog.");
        session.Switch(MachineCatalog.Configuration(altair));

        session.TakeOutputNotes().Should().Equal(
            $"The media history could not be written as the machine stopped: {failure}");
    }

    /// <summary>
    ///  Exit consumes queued session notes before deciding which warning needs acknowledgement.
    /// </summary>
    [TestMethod]
    public void QueuedCloseWarningsAreTakenBeforeRefresh()
    {
        using MachineSession session = Session();
        string final = "The media history could not be written as the machine stopped: timed out";
        Private<List<string>>(session, "_outputNotes").Add(final);

        List<string> notes = session.CloseJournalForExit();

        notes.Should().Equal(final);
        MainWindow.DurableCloseWarning(notes[0]).Should().BeTrue();
        session.TakeOutputNotes().Should().BeEmpty();
    }

    /// <summary>
    ///  A final output flush failure is shown before close and leaves the output binding and held bytes available.
    /// </summary>
    [TestMethod]
    public void OutputFailureIsPresentedBeforeCloseIsAccepted()
    {
        CatalogMachine kaypro = MachineCatalog.ById("kaypro2") ?? throw new AssertFailedException("Kaypro II is not in the catalog.");
        JsonObject configuration = MachineCatalog.Configuration(kaypro);
        configuration["roms"] = "sdk";
        using MachineSession session = new(configuration, DesktopSettings.Load(path: null));
        IDebugTarget target = Private<IDebugTarget>(session.Host, "_target");
        OutputDevice output = target.Devices.Installed.OfType<OutputDevice>().First();
        output.Attach(new FailingStream(), "output.txt", "TXT");
        output.Send((byte)'A');

        string warning = session.CloseJournalForExit().Should().ContainSingle().Which;

        warning.Should().StartWith("The machine's output could not be finalized before close:");
        MainWindow.DurableCloseWarning(warning).Should().BeTrue();
        output.Media?.Label.Should().Be("output.txt");
        output.Media?.Warning.Should().Contain("disk full");
        output.Held.ToArray().Should().Equal((byte)'A');
    }

    /// <summary>
    ///  Acknowledging an output preflight failure still finalizes the recovery journal.
    /// </summary>
    [TestMethod]
    public void AcknowledgedOutputFailureDoesNotSkipJournalClose()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-close-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(root);
        try
        {
            CatalogMachine kaypro = MachineCatalog.ById("kaypro2") ?? throw new AssertFailedException("Kaypro II is not in the catalog.");
            JsonObject configuration = MachineCatalog.Configuration(kaypro);
            configuration["roms"] = "sdk";
            DesktopUser user = DesktopUser.In(root);
            using MachineSession session = new(user.Settings, user.Machines, named: configuration);
            session.Start();
            session.Host.Pause();
            session.Host.WaitHeld();
            IDebugTarget target = Private<IDebugTarget>(session.Host, "_target");
            OutputDevice output = target.Devices.Installed.OfType<OutputDevice>().First();
            output.Attach(new FailingStream(), "output.txt", "TXT");
            output.Send((byte)'A');

            session.CloseJournalForExit().Should().ContainSingle();
            session.Host.HasJournal.Should().BeTrue("the first attempt leaves the journal while the warning is undecided");

            session.CloseJournalForExit(preflightAcknowledged: true);

            session.Host.HasJournal.Should().BeFalse("Close Anyway still completes final journal work");
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }

    /// <summary>
    ///  A final recording save failure is shown before close and can still be written after the destination is fixed.
    /// </summary>
    [TestMethod]
    public void RecordingFailureIsPresentedBeforeCloseIsAccepted()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-close-recording-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            string rom = Path.Join(folder, "m100.bin");
            string ram = Path.Join(folder, "ram.bin");
            File.WriteAllBytes(rom, new byte[32 * 1024]);
            Directory.CreateDirectory(ram);
            CatalogMachine model100 = MachineCatalog.ById("trs80-model100") ?? throw new AssertFailedException("TRS-80 Model 100 is not in the catalog.");
            JsonObject configuration = MachineCatalog.Configuration(model100);
            configuration["rom"] = rom;
            configuration["ramImage"] = ram;
            configuration["sound"] = "off";
            using MachineSession session = new(configuration, DesktopSettings.Load(path: null));
            session.Start();
            session.Host.Pause();
            session.Host.WaitHeld();
            OutputDevice output = Private<IDebugTarget>(session.Host, "_target").Devices.Installed.OfType<OutputDevice>().First();
            MemoryStream file = new();
            output.Attach(file, "printer.txt", "TXT");
            output.Send((byte)'X');

            string warning = session.CloseJournalForExit().Should().ContainSingle().Which;

            warning.Should().StartWith("The machine's recording file could not be written before close:");
            MainWindow.DurableCloseWarning(warning).Should().BeTrue();
            output.Media?.Label.Should().Be("printer.txt");
            output.Held.IsEmpty.Should().BeTrue("the output was validated and flushed");
            file.ToArray().Should().Equal((byte)'X');
            Directory.Delete(ram, recursive: true);
            session.Host.SaveRecordings();
            new FileInfo(ram).Length.Should().Be(32 * 1024, "the failed preflight did not let go of the recording state");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Only authoritative final close failures require acknowledgement; stale recovery status remains transient.
    /// </summary>
    [TestMethod]
    public void AFinalJournalCommitFailureBlocksCloseAcknowledgement()
    {
        string final = "The recovery journal could not be written as the machine stopped; it keeps the disks and tapes as of its last checkpoint: full";
        MainWindow.DurableCloseWarning(final).Should().BeTrue();
        MainWindow.DurableCloseWarning("The recovery journal can be written again.").Should().BeFalse();
        MainWindow.DurableCloseWarning("The recovery journal could not be written at a checkpoint: full").Should().BeFalse();
        string output = "The machine's output could not be finalized before close: Printer: disk full";
        string recording = "The machine's recording file could not be written before close: The RAM image: access denied";
        MainWindow.DurableCloseWarning(output).Should().BeTrue();
        MainWindow.DurableCloseWarning(recording).Should().BeTrue();
        MainWindow.RecoverableCloseWarning(output).Should().BeTrue();
        MainWindow.RecoverableCloseWarning(recording).Should().BeTrue();
        MainWindow.RecoverableCloseWarning(final).Should().BeFalse();

        FinalHistoryCloseState state = new();
        long attempt = state.Fail(final);
        state.Closed.Should().BeFalse();
        state.Complete();
        state.Closed.Should().BeFalse();
        state.Acknowledge(attempt).Should().BeTrue();
        state.Closed.Should().BeTrue();
    }

    /// <summary>
    ///  The picker lists the versions and the damaged versions newest first; a damaged one says why, and offers Delete
    ///  alone, while a readable one offers restore, pin and delete.
    /// </summary>
    [TestMethod]
    public void ADamagedVersionIsListedByTimeWithDeleteAlone()
    {
        JsonObject list = new()
        {
            ["versions"] = new JsonArray(
                Version("20261204T105230000-00000003", "2026-12-04T10:52:30.0000000Z", "checkpoint", pinned: true),
                Version("20261204T100000000-00000001", "2026-12-04T10:00:00.0000000Z", "inserted", pinned: false)),
            ["damaged"] = new JsonArray(
                Damaged("20261204T110000000-00000004", "2026-12-04T11:00:00.0000000Z", "It names no chunks."),
                Damaged("20261204T106000000-00000002", when: null, "It is torn.")),
        };

        List<QuickPickItem<JsonObject>> items = MachinePane.HistoryItems(list);
        string[] newestFirst = ["20261204T110000000-00000004", "20261204T106000000-00000002", "20261204T105230000-00000003", "20261204T100000000-00000001"];
        items.Select(item => item.Value?["id"]?.GetValue<string>()).Should().Equal(newestFirst);
        items[0].Description.Should().Be("damaged · It names no chunks.");
        items[0].Icon.Should().Be("error");
        items[1].Label.Should().Be("20261204T106000000-00000002", "a damaged version whose id says no time, as minute 60, shows its id");
        items[2].Description.Should().Be("checkpoint · pinned");

        MachinePane.VersionActions(items[0].Value ?? []).Select(action => action.Value).Should().Equal("delete");
        MachinePane.VersionActions(items[1].Value ?? []).Select(action => action.Value).Should().Equal("delete");
        MachinePane.VersionActions(items[2].Value ?? []).Select(action => action.Label).Should().Equal("Restore to Drive", "Unpin", "Delete");
        MachinePane.VersionActions(items[3].Value ?? []).Select(action => action.Label).Should().Equal("Restore to Drive", "Pin", "Delete");
    }

    /// <summary>
    ///  A history with only damaged versions still lists them, so each can be deleted; one with none lists nothing.
    /// </summary>
    [TestMethod]
    public void AHistoryOfOnlyDamagedVersionsListsThem()
    {
        MachinePane.HistoryItems(new JsonObject { ["versions"] = new JsonArray() }).Should().BeEmpty();
        MachinePane.HistoryItems(new JsonObject
        {
            ["versions"] = new JsonArray(),
            ["damaged"] = new JsonArray(Damaged("20261204T110000000-00000004", when: null, "It is torn.")),
        }).Should().ContainSingle().Which.Description.Should().Be("damaged · It is torn.");
    }

    private static JsonObject Version(string id, string when, string why, bool pinned) => new()
    {
        ["id"] = id,
        ["when"] = when,
        ["why"] = why,
        ["pinned"] = pinned,
    };

    private static JsonObject Damaged(string id, string? when, string reason) => new()
    {
        ["id"] = id,
        ["when"] = when,
        ["reason"] = reason,
    };

    private static MachineSession Session()
    {
        CatalogMachine altair = MachineCatalog.ById("altair") ?? throw new AssertFailedException("Altair is not in the catalog.");
        return new MachineSession(MachineCatalog.Configuration(altair), DesktopSettings.Load(path: null));
    }

    private static T Private<T>(object instance, string name) => Field(instance, name).GetValue(instance) is T value
        ? value
        : throw new AssertFailedException($"{instance.GetType().Name}.{name} has another type.");

    private static FieldInfo Field(object instance, string name) =>
        instance.GetType().GetField(name, BindingFlags.Instance | BindingFlags.NonPublic)
            ?? throw new AssertFailedException($"{instance.GetType().Name}.{name} was not found.");
}
