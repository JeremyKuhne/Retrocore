// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices.Documents;
using Retrocore.Machines.States;
using System.IO.Compression;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Save State, Load State and its Undo in Retrocore Desktop, and the place a running machine is kept in as it closes.
/// </summary>
[TestClass]
public sealed class DesktopStateTests
{
    private const string Drive = "disk1";
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-desktop-states-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  A load goes back to the saved state, with its disk as it was then, and Undo to the machine as it was before.
    /// </summary>
    [TestMethod]
    public void ALoadGoesBackAndUndoReturns()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Session(user, Disk());
        session.Invoking(one => one.SaveState()).Should().Throw<InvalidOperationException>("the machine is off");
        session.Start();
        session.SaveState();
        ulong saved = session.Host.CycleCount;
        Lock(session, locked: true);
        RunPast(session, saved + 2_000_000);

        (string path, SavedState state) = session.States.Single();
        state.Media.Should().ContainSingle();
        session.LoadState(path);
        session.Running.Should().BeTrue();
        IsLocked(session).Should().BeFalse("the disk is back as it was then");
        session.States.Should().HaveCount(2).And.Contain(one => one.State.IsBeforeLoad);

        session.UndoLoad();
        IsLocked(session).Should().BeTrue();
        session.Host.CycleCount.Should().BeGreaterThan(saved + 2_000_000);
    }

    /// <summary>
    ///  A load while the machine is off starts it from the state, and Undo has it off again with its unsaved disk.
    /// </summary>
    [TestMethod]
    public void UndoOfALoadWhileOffBringsBackTheUnsavedDisk()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Session(user, Disk());
        session.Start();
        session.SaveState();
        string path = session.States.Single().Path;
        Lock(session, locked: true);
        session.Stop();
        session.LoadState(path);
        session.Running.Should().BeTrue();
        IsLocked(session).Should().BeFalse();

        session.UndoLoad();
        session.Running.Should().BeFalse();
        IsLocked(session).Should().BeTrue();
        session.Host.Keeps(Drive).Should().BeTrue("the journal has the unsaved disk again");
    }

    /// <summary>
    ///  Two machine files in one folder each have their own way back from a load.
    /// </summary>
    [TestMethod]
    public void MachinesInOneFolderKeepTheirOwnWayBack()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Session(user, Disk());
        session.Start();
        session.SaveState();
        session.LoadState(session.States[0].Path);
        string state = session.States.Single(one => one.State.IsBeforeLoad).Path;
        Path.GetFileName(state).Should().Contain(session.Id);
    }

    /// <summary>
    ///  A machine that runs on, as the one chosen in its place can't be opened, has no place left that a later start
    ///  would go back to.
    /// </summary>
    [TestMethod]
    public void AFailedSwitchLeavesNoPlace()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Session(user, Disk());
        session.Start();
        string other = Path.Join(s_root, "Other" + MachineFile.Extension);
        File.WriteAllText(other, "Not a machine");
        session.Invoking(one => one.Show(other)).Should().Throw<Exception>();
        session.Running.Should().BeTrue();
        session.Host.Resume();
        session.Stop();
        session.HasPlace.Should().BeFalse();
    }

    /// <summary>
    ///  A state that can't be loaded, found out once its disks are in the drives, leaves the machine as it was: running,
    ///  or off with its unsaved disk.
    /// </summary>
    /// <param name="off">Whether the machine is off.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AStateThatCannotBeLoadedLeavesTheMachineAsItWas(bool off)
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Session(user, Disk());
        session.Start();
        session.SaveState();
        string path = session.States.Single().Path;
        session.LoadState(path);
        string before = session.States.Single(one => one.State.IsBeforeLoad).Path;
        byte[] wayBack = File.ReadAllBytes(before);
        using (ZipArchive zip = ZipFile.Open(path, ZipArchiveMode.Update))
        {
            using Stream values = (zip.GetEntry("values") ?? throw new InvalidOperationException("No values.")).Open();
            values.SetLength(values.Length / 2);
        }

        Lock(session, locked: true);
        if (off) { session.Stop(); }
        session.Invoking(one => one.LoadState(path)).Should().Throw<SaveStateException>();
        session.Running.Should().Be(!off);
        File.ReadAllBytes(before).Should().Equal(wayBack, "the last load can still be undone");
        IsLocked(session).Should().BeTrue();
        if (!off) { RunPast(session, session.Host.CycleCount + 100_000); }
    }

    /// <summary>
    ///  A running machine that is closed carries on from there, with its changed disk, once: stopped after that, it
    ///  starts afresh.
    /// </summary>
    [TestMethod]
    public void AClosedMachineCarriesOnOnce()
    {
        DesktopUser user = DesktopUser.In(s_root);
        ulong closed;
        using (MachineSession session = Session(user, Disk()))
        {
            session.Start();
            Lock(session, locked: true);
            RunPast(session, 2_000_000);
            session.CloseJournalForExit().Should().BeEmpty();
            closed = session.Host.CycleCount;
        }

        using MachineSession again = Session(user, image: null);
        again.HasPlace.Should().BeTrue();
        again.Start();
        again.TakeCarriedOn().Should().NotBeNull();
        again.TakeCarriedOn().Should().BeNull("it is said once");
        again.Host.CycleCount.Should().BeGreaterThanOrEqualTo(closed);
        IsLocked(again).Should().BeTrue();

        again.Stop();
        again.HasPlace.Should().BeFalse();
        again.Start();
        again.TakeCarriedOn().Should().BeNull();
        again.Host.CycleCount.Should().BeLessThan(2_000_000);
    }

    /// <summary>
    ///  What a printer holds for no file is in the place of a machine that is closed, so nothing is asked about it. When
    ///  the place can't be written, it is.
    /// </summary>
    [TestMethod]
    public void WhatAPrinterHoldsIsAskedAboutOnlyWithoutAPlace()
    {
        string root = Path.Join(s_root, $"{Guid.NewGuid():N}");
        Directory.CreateDirectory(root);
        DesktopUser user = DesktopUser.In(root);
        JsonObject named = MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iie"));
        named["grapplerCards"] = new JsonArray(new JsonObject { ["slot"] = 1, ["printer"] = "mx80" });
        using MachineSession session = new(user.Settings, user.Machines, named: named);
        session.Start();
        session.Host.Pause();
        session.Host.WaitHeld();
        PrinterJob job = session.Host.PagePrinters.Select(device => device.Job).OfType<PrinterJob>().Single();
        job.Add((byte)'A');

        // A file is where the places' folder would be.
        string places = Path.Join(user.Machines.Places.LocalData, "Places");
        File.WriteAllText(places, "");
        string warning = session.CloseJournalForExit().Should().ContainSingle().Which;
        MainWindow.DurableCloseWarning(warning).Should().BeTrue();
        session.Host.HasJournal.Should().BeTrue("the machine can be kept open");

        File.Delete(places);
        session.TakeOutputNotes();
        session.CloseJournalForExit().Should().BeEmpty();
    }

    /// <summary>
    ///  A disk whose image changed since the machine was closed is the newer one: the machine starts afresh with it,
    ///  and says why.
    /// </summary>
    [TestMethod]
    public void ADiskChangedSinceIsNotReplaced()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string image = Disk();
        using (MachineSession session = Session(user, image))
        {
            session.Start();
            session.CloseJournalForExit();
        }

        byte[] bytes = File.ReadAllBytes(image);
        bytes[0] ^= 0xFF;
        File.WriteAllBytes(image, bytes);
        using MachineSession again = Session(user, image: null);
        again.Start();
        again.Running.Should().BeTrue();
        again.TakeCarriedOn().Should().BeNull();
        again.TakeOutputNotes().Should().ContainSingle(note => note.Contains("changed since the machine was closed", StringComparison.Ordinal));
        File.ReadAllBytes(image).Should().Equal(bytes);
    }

    /// <summary>
    ///  With the setting off, a closed machine keeps no place, and one kept before is not gone back to later.
    /// </summary>
    [TestMethod]
    public void TheSettingTurnsItOff()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using (MachineSession session = Session(user, Disk()))
        {
            session.Start();
            session.CloseJournalForExit();
        }

        user.Settings.KeepPlace = false;
        using (MachineSession session = Session(user, image: null))
        {
            session.HasPlace.Should().BeFalse();
            session.Start();
            session.CloseJournalForExit();
        }

        user.Settings.KeepPlace = true;
        using MachineSession again = Session(user, image: null);
        again.HasPlace.Should().BeFalse();
    }

    /// <summary>
    ///  A state has the name it is given, until it is taken away again, and still loads.
    /// </summary>
    [TestMethod]
    public void AStateCanBeNamed()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Session(user, Disk());
        session.Start();
        (string path, SavedState state) = session.SaveState();
        state.Name.Should().BeNull();
        SavedState.Rename(path, "Before the dragon");
        session.States.Single().State.Name.Should().Be("Before the dragon");
        session.LoadState(path).Name.Should().Be("Before the dragon");
        SavedState.Rename(path, "");
        session.States.Single(one => !one.State.IsBeforeLoad).State.Name.Should().BeNull();
    }

    /// <summary>
    ///  A deleted state comes back with Undo, and is gone for good once the machine is closed.
    /// </summary>
    [TestMethod]
    public void ADeletedStateCanComeBackUntilTheMachineCloses()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Session(user, Disk());
        session.Start();
        string path = session.SaveState().Path;
        session.DeleteState(path);
        session.States.Should().BeEmpty();
        session.RestoreState(path);
        session.States.Should().ContainSingle();
        session.DeleteState(path);
        session.CloseJournalForExit();
        Directory.EnumerateFiles(Path.GetDirectoryName(path) ?? "").Should().BeEmpty();
        session.Invoking(one => one.RestoreState(path)).Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  A state's hard disk is kept in this PC's media history while a state needs it. An exported state has the hard
    ///  disk in it, and loads in another machine of a PC that has neither the history nor the images.
    /// </summary>
    [TestMethod]
    public void AnExportedStateHasItsHardDisk()
    {
        string hard = Path.Join(s_root, $"{Guid.NewGuid():N}.hdv");
        byte[] blocks = new byte[8 * 1024 * 1024];
        new Random(2).NextBytes(blocks);
        File.WriteAllBytes(hard, blocks);
        string exported = Path.Join(s_root, "Exported" + SavedState.Extension);
        using (MachineSession session = Session(DesktopUser.In(s_root), hard))
        {
            session.Start();
            (string path, SavedState state) = session.SaveState();
            string other = session.SaveState().Path;
            state.HardDisks.Should().Equal(Path.GetFileName(hard));
            SavedState.Export(path, exported);
            Kept().Should().BeTrue();
            SavedState.Delete(path);
            Kept().Should().BeTrue("another state has the same hard disk");
            SavedState.Delete(other);
            Kept().Should().BeFalse();

            bool Kept()
            {
                JsonObject drive = state.Drives().Single(drive => drive["version"] is not null);
                return new MediaHistory().Version(Guid.ParseExact(drive.String("history") ?? "", "N"), drive.String("version")).States.Count != 0;
            }
        }

        SavedState.Read(exported, whole: false).HardDisks.Should().BeEmpty();
        File.Delete(hard);
        using MachineSession another = Session(DesktopUser.In(s_root), Disk());
        another.LoadState(exported).Media.Should().Equal(Path.GetFileName(hard));
        another.Running.Should().BeTrue();
        another.Problems.Should().BeEmpty();
        another.SaveState().State.HardDisks.Should().Equal(Path.GetFileName(hard));
    }

    // The machine the app showed last, or a new IIe with the image in its first drive.
    private static MachineSession Session(DesktopUser user, string? image)
    {
        JsonObject? named = null;
        if (image is not null)
        {
            named = MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iie"));
            named["diskImage"] = image;
        }

        MachineSession session = new(user.Settings, user.Machines, named: named);
        session.Host.SoundOn = false;
        session.Changed += (_, _) => session.Host.SoundOn = false;
        return session;
    }

    private static string Disk()
    {
        byte[] bytes = new byte[35 * 16 * 256];
        new Random(1).NextBytes(bytes);
        string path = Path.Join(s_root, $"{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(path, bytes);
        return path;
    }

    private static void Lock(MachineSession session, bool locked) =>
        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = locked });

    private static bool IsLocked(MachineSession session) =>
        session.Host.DeviceStates().First(device => device.Id == Drive).Media?.WriteProtected
            ?? throw new InvalidOperationException("The drive is empty.");

    // Waits for the machine to run so far.
    private static void RunPast(MachineSession session, ulong cycles) =>
        SpinWait.SpinUntil(() => session.Host.CycleCount >= cycles, TimeSpan.FromSeconds(30)).Should().BeTrue();
}
