// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Tests the machines of games started from a launcher: each game goes back to its own, with what was saved on its
///  copies of the game's disks, and the game's files stay as they were.
/// </summary>
[TestClass]
public sealed class DesktopLauncherTests
{
    private const string Drive = "disk1";
    private const string Model = "apple2-iie-enhanced";

    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-launcher-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  A game started again has the disk as it was saved when its window closed, in the same machine, and its own file
    ///  is unchanged.
    /// </summary>
    [TestMethod]
    public void AGameComesBackWithWhatItSaved()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("saved.woz");
        byte[] original = File.ReadAllBytes(game);
        string machine = Play(user, game, change: true);

        using MachineSession again = Start(user, game, out string second);
        second.Should().Be(machine);
        Label(again).Should().StartWith(Path.GetDirectoryName(machine));
        Media(again).WriteProtected.Should().BeTrue();
        Media(again).Changed.Should().BeFalse("it was saved to the machine's own copy");
        File.ReadAllBytes(game).Should().Equal(original);
    }

    /// <summary>
    ///  A game started from a launcher leaves the app's own state alone: the machine shown last and the recent ones.
    /// </summary>
    [TestMethod]
    public void AGameLeavesTheAppAsItWas()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string shown;
        using (MachineSession session = new(user.Settings, user.Machines)) { shown = session.MachineFile ?? ""; }

        Play(user, Woz("apart.woz"), change: true);
        user.Machines.MachineFile.Should().Be(shown);
        user.Machines.SetAside.Should().BeEmpty();
        user.Machines.LastMedia.Paths().Should().BeEmpty();
        JsonObject list = new MachineLibrary(user.Places).List([]);
        (list["recent"] as JsonArray ?? []).Should().ContainSingle();
        JsonObject entry = (list["launched"] as JsonArray ?? []).OfType<JsonObject>().Should().ContainSingle().Subject;
        LaunchedGame.Read(entry[LaunchedGame.Key]).Should().NotBeNull();
    }

    /// <summary>
    ///  Another disk left in the drive is saved, and the game's first disk is back in it the next time.
    /// </summary>
    [TestMethod]
    public void TheFirstDiskIsBackInTheDrive()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("first.woz");
        string first;
        using (MachineSession session = Start(user, game, out _))
        {
            first = Label(session);
            session.Device(Drive, "insert", new JsonObject { ["path"] = Woz("second.woz") });
            Label(session).Should().NotBe(first);
        }

        using MachineSession again = Start(user, game, out _);
        Label(again).Should().Be(first);
    }

    /// <summary>
    ///  A disk elsewhere, that the person put in, is never saved to without being asked: its changes stay in the
    ///  recovery journal and in the drive.
    /// </summary>
    [TestMethod]
    public void ADiskFromElsewhereIsNotSaved()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("game.woz");
        string other = Woz("other.woz");
        byte[] original = File.ReadAllBytes(other);
        using (MachineSession session = Start(user, game, out _))
        {
            session.Device(Drive, "insert", new JsonObject { ["path"] = other });
            Lock(session);
            session.SaveLaunched();
            Media(session).Changed.Should().BeTrue();
        }

        File.ReadAllBytes(other).Should().Equal(original);
    }

    /// <summary>
    ///  When the machine's copy cannot be written, the changes stay in the recovery journal and are there the next time.
    /// </summary>
    [TestMethod]
    public void AFailedSaveKeepsTheChanges()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("failed.woz");
        string copy;
        using (MachineSession session = Start(user, game, out _))
        {
            copy = Label(session);
            Lock(session);

            // Written by something else meanwhile, so saving over it would lose that.
            File.WriteAllBytes(copy, File.ReadAllBytes(Woz("elsewhere, longer.woz")));
            session.SaveLaunched();
            Media(session).Changed.Should().BeTrue();
        }

        using MachineSession again = Start(user, game, out _);
        Media(again).WriteProtected.Should().BeTrue();
    }

    /// <summary>
    ///  A game whose file moved goes back to its machine, which has the new path; a second file with the same contents
    ///  beside the first has a machine of its own, and so does another model.
    /// </summary>
    [TestMethod]
    public void AMovedGameGoesBackToItsMachine()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("moved.woz");
        string machine = Play(user, game, change: true);
        LaunchedMachines launched = new(user.Places);

        string twin = Path.Join(s_root, $"twin-{Guid.NewGuid():N}.woz");
        File.Copy(game, twin);
        launched.Find(twin, Model).Should().BeNull();
        launched.Find(game, "apple2-iic").Should().BeNull();
        File.Delete(game);
        launched.Find(twin, Model).Should().Be((machine, false));
        (MachineFile.Read(machine).Launched?.Image).Should().Be(twin);
        launched.Find(twin, Model).Should().Be((machine, false));
    }

    /// <summary>
    ///  A game whose file has other contents is said to have changed, until it starts fresh in another machine; the one
    ///  from before can be used again in its place.
    /// </summary>
    [TestMethod]
    public void AChangedGameCanStartFreshAndGoBack()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("changed.woz");
        string machine = Play(user, game, change: true);
        LaunchedMachines launched = new(user.Places);
        File.WriteAllBytes(game, File.ReadAllBytes(Woz("a newer version.woz")));
        launched.Find(game, Model).Should().Be((machine, true));

        LaunchedMachines.Retire(machine);
        launched.Find(game, Model).Should().BeNull();
        string fresh = Play(user, game, change: false);
        fresh.Should().NotBe(machine);
        launched.Find(game, Model).Should().Be((fresh, false));

        launched.Restore(machine);
        launched.Find(game, Model).Should().Be((machine, true));
        (MachineFile.Read(fresh).Launched?.Retired).Should().BeTrue();
    }

    /// <summary>
    ///  A game whose window is still open does not start a second time over it.
    /// </summary>
    [TestMethod]
    public void AGameOpenAlreadyDoesNotStartAgain()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("open.woz");
        string machine = Play(user, game, change: false);
        RecoveryJournal other = RecoveryJournal.Open(MachineFile.Read(machine).Id, [], "Another process")
            ?? throw new InvalidOperationException("The journal was not opened.");

        try
        {
            using MachineSession session = new(user.Settings, DesktopMachines.ForLauncher(user.Places));
            session.Host.SoundOn = false;
            session.Invoking(each => each.ShowLaunched(machine)).Should().Throw<InvalidOperationException>().WithMessage("*already open*");
            session.AwaitsGame.Should().BeTrue();
        }
        finally
        {
            other.Release();
        }
    }

    /// <summary>
    ///  When the game's disk cannot be copied, the machine is not shown as ready, and is the next time.
    /// </summary>
    [TestMethod]
    public void AFailedCopyIsSaid()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("copy.woz");
        string machine = Create(user, game);
        string folder = Path.GetDirectoryName(machine) ?? "";

        // A file where the copies' folder goes.
        File.WriteAllText(Path.Join(folder, "Disks"), "");
        using (MachineSession session = new(user.Settings, DesktopMachines.ForLauncher(user.Places)))
        {
            session.Host.SoundOn = false;
            session.Invoking(each => each.ShowLaunched(machine)).Should().Throw<IOException>();
            session.AwaitsGame.Should().BeTrue("the machine with the original disk is not there to start");
            session.Host.HasJournal.Should().BeFalse();
        }

        (MachineFile.Read(machine).Launched?.Media).Should().BeNull();
        string moved = $"{game}.moved.woz";
        File.Move(game, moved);
        new LaunchedMachines(user.Places).Find(moved, Model).Should().BeNull("it has nothing of the game's to go back to");
        File.Move(moved, game);
        File.Delete(Path.Join(folder, "Disks"));
        using MachineSession again = Start(user, game, out string second);
        second.Should().Be(machine);
        Label(again).Should().StartWith(folder);
    }

    /// <summary>
    ///  A changed disk that the machine ejected, which is in no drive as the window closes, is saved too, and is back in
    ///  its drive the next time.
    /// </summary>
    [TestMethod]
    public void AnEjectedDiskIsSaved()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("ejected.woz");
        byte[] original = File.ReadAllBytes(game);
        using (MachineSession session = Start(user, game, out _))
        {
            Lock(session);

            // As a drive that the machine can eject from leaves it.
            IDevice drive = Target(session.Host).Devices.Installed.Single(device => device.Id == Drive);
            MediaActions.KeepReplaced(drive, "ejected");
            Replace(session, Woz("another.woz"));
            Media(session).WriteProtected.Should().BeFalse();
            session.Host.UnsavedEjected().Should().NotBeEmpty();
            session.SaveLaunched();
            session.Host.UnsavedEjected().Should().BeEmpty();
        }

        using MachineSession again = Start(user, game, out _);
        Media(again).WriteProtected.Should().BeTrue();
        File.ReadAllBytes(game).Should().Equal(original);
    }

    /// <summary>
    ///  What a disk had when the machine ejected it, found in the recovery journal as the game starts, is in the drive
    ///  then, though the drive had been given the disk as it was before.
    /// </summary>
    [TestMethod]
    public void ARecoveredEjectedDiskIsReadAgain()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("reread.woz");
        string machine;
        using (MachineSession session = Start(user, game, out machine))
        {
            string copy = Label(session);
            Lock(session);
            MediaActions.KeepReplaced(Target(session.Host).Devices.Installed.Single(device => device.Id == Drive), "ejected");
            Replace(session, copy);
            Media(session).WriteProtected.Should().BeFalse();
        }

        using MachineSession again = Start(user, game, out string second);
        second.Should().Be(machine);
        Media(again).WriteProtected.Should().BeTrue();
    }

    /// <summary>
    ///  A machine renamed in a launcher's window is still the one the app shows the next time.
    /// </summary>
    [TestMethod]
    public void AMachineRenamedMeanwhileIsStillTheOneShown()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string shown;
        using (MachineSession session = new(user.Settings, user.Machines))
        {
            shown = session.SaveAsMachine(session.MachineFile ?? "", "Before");
        }

        string renamed;
        using (MachineSession session = Start(user, Woz("renaming.woz"), out _))
        {
            renamed = session.RenameMachine(shown, "After");
        }

        renamed.Should().NotBe(shown);
        user.Machines.MachineFile.Should().Be(renamed);
    }

    /// <summary>
    ///  A disk from elsewhere left in the drive with changes that are not saved does not stop the game from starting.
    /// </summary>
    [TestMethod]
    public void AChangedDiskFromElsewhereStaysInTheDrive()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("stays.woz");
        string other = Woz("own disk.woz");
        using (MachineSession session = Start(user, game, out _))
        {
            session.Device(Drive, "insert", new JsonObject { ["path"] = other });
            Lock(session);
            session.SaveLaunched();
        }

        using MachineSession again = Start(user, game, out _);
        Label(again).Should().Be(other);
        Media(again).Changed.Should().BeTrue();
    }

    /// <summary>
    ///  Choosing to keep playing with a newer file is remembered, and that file moved still leads to the machine; one
    ///  started fresh from goes with it.
    /// </summary>
    [TestMethod]
    public void KeepingPlayingIsRemembered()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string game = Woz("patched.woz");
        LaunchedMachines launched = new(user.Places);
        string before = Play(user, game, change: false);
        LaunchedMachines.Retire(before);
        string machine = Play(user, game, change: false);
        File.WriteAllBytes(game, File.ReadAllBytes(Woz("the patched version.woz")));
        launched.Find(game, Model).Should().Be((machine, true));
        LaunchedMachines.KeepPlaying(machine, game);
        launched.Find(game, Model).Should().Be((machine, false));

        string moved = Path.Join(s_root, $"elsewhere-{Guid.NewGuid():N}.woz");
        File.Move(game, moved);
        launched.Find(moved, Model).Should().Be((machine, false));
        launched.Restore(before);
        launched.Find(moved, Model)?.Path.Should().Be(before);
    }

    /// <summary>
    ///  Each image of an archive with several has a machine of its own.
    /// </summary>
    [TestMethod]
    public void EachImageOfAnArchiveHasItsMachine()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string archive = Woz("several.zip");
        LaunchedMachines launched = new(user.Places);
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, Woz("a.woz"));
        string a = launched.Create(archive, Model, configuration, "Side/A.woz");
        string b = launched.Create(archive, Model, configuration, "Side/B.woz");
        launched.Find(archive, Model, "Side/A.woz").Should().Be((a, false));
        launched.Find(archive, Model, "Side/B.woz").Should().Be((b, false));
        launched.Find(archive, Model).Should().BeNull();
        MachineFile.Read(a).Name.Should().Be("A");
    }

    /// <summary>
    ///  A game on several disks has them all in its machine's folder, and the next one goes in the drive, after the last
    ///  the first. What the game wrote on each is there when it comes back, with the first disk in the drive.
    /// </summary>
    [TestMethod]
    public void TheNextDiskGoesInTheDrive()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string list = List("one.woz", "second.woz", "the third.woz");
        IReadOnlyList<string> originals = DiskList.Read(list);
        byte[][] before = [.. originals.Select(File.ReadAllBytes)];
        string first;
        string machine;
        using (MachineSession session = Start(user, list, out machine))
        {
            first = Label(session);
            Path.GetFileName(first).Should().Be(Path.GetFileName(originals[0]));
            session.NextDisk().Should().Be($"Disk 2 of 3: {Path.GetFileName(originals[1])}");
            Label(session).Should().StartWith(Path.GetDirectoryName(machine)).And.EndWith(Path.GetFileName(originals[1]));
            Lock(session);
            session.NextDisk().Should().StartWith("Disk 3 of 3");
            Media(session).WriteProtected.Should().BeFalse();
            session.NextDisk().Should().StartWith("Disk 1 of 3");
            Label(session).Should().Be(first);
            session.NextDisk();
            Media(session).WriteProtected.Should().BeTrue("it was saved as it left the drive");
            session.SaveLaunched();
        }

        originals.Select(File.ReadAllBytes).Zip(before).Should().OnlyContain(pair => pair.First.SequenceEqual(pair.Second));
        using MachineSession again = Start(user, list, out string second);
        second.Should().Be(machine);
        Label(again).Should().Be(first);
        again.NextDisk().Should().StartWith("Disk 2 of 3");
        Media(again).WriteProtected.Should().BeTrue();
    }

    /// <summary>
    ///  With the drive empty, as a machine that ejects its disks leaves it, the next disk is the one after the last, and
    ///  has what the machine wrote on it before.
    /// </summary>
    [TestMethod]
    public void TheNextDiskFollowsAnEjectedOne()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Start(user, List("one.woz", "second.woz"), out _);
        string first = Label(session);
        Lock(session);
        MediaActions.KeepReplaced(Target(session.Host).Devices.Installed.Single(device => device.Id == Drive), "ejected");
        session.Host.DeviceAction(Drive, "eject", new JsonObject { ["discard"] = true });
        session.NextDisk().Should().StartWith("Disk 2 of 2");
        session.NextDisk().Should().StartWith("Disk 1 of 2");
        Label(session).Should().Be(first);
        Media(session).WriteProtected.Should().BeTrue();
    }

    /// <summary>
    ///  A disk whose changes cannot be saved stays in the drive, with them.
    /// </summary>
    [TestMethod]
    public void ADiskThatCannotBeSavedStays()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Start(user, List("one.woz", "second.woz"), out _);
        string first = Label(session);
        Lock(session);

        // Written by something else meanwhile, so saving over it would lose that.
        File.WriteAllBytes(first, File.ReadAllBytes(Woz("elsewhere, longer.woz")));
        session.Invoking(each => each.NextDisk()).Should().Throw<InvalidOperationException>().WithMessage("*aren't saved*");
        Label(session).Should().Be(first);
        Media(session).Changed.Should().BeTrue();
    }

    /// <summary>
    ///  When a later disk cannot be copied, no copy is left and the machine is not ready; the next start copies them all.
    /// </summary>
    [TestMethod]
    public void AFailedCopyOfALaterDiskIsSaid()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string list = List("one.woz", "second.woz", "the third.woz");
        string third = DiskList.Read(list)[2];
        string machine = Create(user, list);
        File.Move(third, $"{third}.away");
        using (MachineSession session = new(user.Settings, DesktopMachines.ForLauncher(user.Places)))
        {
            session.Host.SoundOn = false;
            session.Invoking(each => each.ShowLaunched(machine)).Should().Throw<IOException>();
            session.AwaitsGame.Should().BeTrue();
        }

        (MachineFile.Read(machine).Launched?.Media).Should().BeNull();
        IReadOnlyList<string> disks = MachineFile.Read(machine).Launched?.Disks ?? [];
        LaunchedMachines.IsOutdated(machine, disks).Should().BeFalse();
        LaunchedMachines.IsOutdated(machine, [disks[0], disks[1], $"{third}.away"]).Should().BeTrue("the list was corrected");
        File.Move($"{third}.away", third);
        using MachineSession again = Start(user, list, out string second);
        second.Should().Be(machine);
        Directory.GetFiles(Path.GetDirectoryName(Label(again)) ?? "").Should().HaveCount(3);
        again.NextDisk().Should().StartWith("Disk 2 of 3");
        LaunchedMachines.IsOutdated(machine, [disks[0], "elsewhere.woz"]).Should().BeFalse("it has its copies");
    }

    /// <summary>
    ///  The next disk is the one after the last that was in the drive, also when the person put that in.
    /// </summary>
    [TestMethod]
    public void TheNextDiskFollowsOneThePersonPutIn()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using MachineSession session = Start(user, List("one.woz", "second.woz", "the third.woz"), out string machine);
        IReadOnlyList<string> disks = MachineFile.Read(machine).Launched?.Disks ?? [];
        JsonObject insert = [];
        insert["path"] = Path.Join(Path.GetDirectoryName(machine), disks[1]);
        session.Device(Drive, "insert", insert);
        session.Host.DeviceAction(Drive, "eject", []);
        session.NextDisk().Should().StartWith("Disk 3 of 3");
    }

    /// <summary>
    ///  A game with one disk has no next one, and neither has a list of one.
    /// </summary>
    [TestMethod]
    public void OneDiskHasNoNext()
    {
        DesktopUser user = DesktopUser.In(s_root);
        using (MachineSession session = Start(user, Woz("alone.woz"), out _)) { session.NextDisk().Should().BeNull(); }
        using MachineSession listed = Start(user, List("listed alone.woz"), out _);
        listed.NextDisk().Should().BeNull();
    }

    /// <summary>
    ///  A list is the same game while its disks are, whatever its remarks and folder, and another when a disk changes.
    /// </summary>
    [TestMethod]
    public void AListIsKnownByItsDisks()
    {
        DesktopUser user = DesktopUser.In(s_root);
        string list = List("one.woz", "second.woz");
        string machine = Play(user, list, change: false);
        LaunchedMachines launched = new(user.Places);
        File.AppendAllText(list, "\n# A remark\n");
        launched.Find(list, Model).Should().Be((machine, false));

        string folder = Path.GetDirectoryName(list) ?? "";
        Directory.Move(folder, $"{folder}-moved");
        string moved = Path.Join($"{folder}-moved", Path.GetFileName(list));
        launched.Find(moved, Model).Should().Be((machine, false));
        File.WriteAllBytes(DiskList.Read(moved)[1], File.ReadAllBytes(Woz("a newer version.woz")));
        launched.Find(moved, Model).Should().Be((machine, true));
    }

    // Starts a game as a launcher does, but for the window, changes its disk if asked, and closes it.
    private static string Play(DesktopUser user, string game, bool change)
    {
        using MachineSession session = Start(user, game, out string machine);
        if (change) { Lock(session); }
        session.SaveLaunched();
        return machine;
    }

    private static MachineSession Start(DesktopUser user, string game, out string machine)
    {
        LaunchedMachines launched = new(user.Places);
        machine = launched.Find(game, Model)?.Path ?? Create(user, game);
        MachineSession session = new(user.Settings, DesktopMachines.ForLauncher(user.Places));
        session.Host.SoundOn = false;
        session.Changed += (_, _) => session.Host.SoundOn = false;
        session.ShowLaunched(machine);
        session.Start();
        return session;
    }

    private static string Create(DesktopUser user, string game)
    {
        IReadOnlyList<string>? disks = DiskList.IsList(game) ? DiskList.Read(game) : null;
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, disks?[0] ?? game);
        return new LaunchedMachines(user.Places).Create(game, Model, configuration, part: null, disks);
    }

    // A list of new disks, in a folder of its own with them.
    private static string List(params ReadOnlySpan<string> names)
    {
        string folder = Path.Join(s_root, $"{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        List<string> lines = ["#EXTM3U"];
        foreach (string name in names)
        {
            string disk = Woz(name);
            File.Move(disk, Path.Join(folder, Path.GetFileName(disk)));
            lines.Add(Path.GetFileName(disk));
        }

        string list = Path.Join(folder, "Game.m3u");
        File.WriteAllLines(list, lines);
        return list;
    }

    private static void Lock(MachineSession session)
    {
        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
        Media(session).Changed.Should().BeTrue();
    }

    [UnsafeAccessor(UnsafeAccessorKind.Field, Name = "_target")]
    private static extern ref IDebugTarget Target(MachineHost host);

    // Puts a disk in without asking about the one there.
    private static void Replace(MachineSession session, string path)
    {
        JsonObject insert = [];
        insert["path"] = path;
        insert["discard"] = true;
        session.Host.DeviceAction(Drive, "insert", insert);
    }

    private static string Label(MachineSession session) => Media(session).Label ?? "";

    private static MediaState Media(MachineSession session) =>
        session.Host.DeviceStates().Single(device => device.Id == Drive).Media ?? throw new InvalidOperationException("The drive is empty.");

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
}
