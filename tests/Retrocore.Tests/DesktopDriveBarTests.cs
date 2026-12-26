// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The drives in the activity bar: which show, with which icon and short name, and what they take.
/// </summary>
[TestClass]
public sealed class DesktopDriveBarTests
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
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-desktop-drives-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Every floppy drive of the machines that start without files of their own says its disk's size, every one of
    ///  several drives of a kind has a short name no other drive has, that fits under the icon, and every icon is drawn.
    /// </summary>
    [TestMethod]
    public void EveryDriveHasAnIconAndAShortName()
    {
        int seen = 0;
        foreach (CatalogMachine machine in MachineCatalog.Machines)
        {
            MachineHost host;
            try
            {
                host = new(MachineCatalog.Configuration(machine));
            }
            catch (Exception exception) when (exception.Message.Contains("romDirectory", StringComparison.Ordinal))
            {
                continue;
            }

            using (host)
            {
                DeviceState[] drives = [.. host.DeviceStates().Where(device => device.Kind is DeviceKind.FloppyDrive or DeviceKind.TapeDrive)];
                drives.Select(drive => drive.Info.ShortName).Where(name => name is not null).Should().OnlyHaveUniqueItems(machine.Id);
                foreach (IGrouping<DeviceKind, DeviceState> kind in drives.GroupBy(drive => drive.Kind))
                {
                    // The Altos' packs are hard disks their controller handles as removable drives.
                    if (machine.Id is "alto" or "alto1")
                    {
                        kind.Should().OnlyContain(drive => !Shows(drive));
                        continue;
                    }

                    seen += kind.Count();
                    foreach (DeviceState drive in kind)
                    {
                        string? icon = DriveBar.IconOf(drive);
                        icon.Should().NotBeNull($"{machine.Id} {drive.Id}");
                        Codicon.Has(icon ?? "").Should().BeTrue(icon);
                        (drive.Info.ShortName?.Length ?? 0).Should().BeLessThanOrEqualTo(5, $"{machine.Id} {drive.Id}");
                    }

                    if (kind.Count() > 1)
                    {
                        kind.Select(drive => drive.Info.ShortName).Should().OnlyHaveUniqueItems(machine.Id).And.NotContainNulls(machine.Id);
                    }
                }
            }
        }

        seen.Should().BeGreaterThan(40);
    }

    /// <summary>
    ///  A tape drive shows only when there is no floppy drive or a tape is in it, a hard disk never, and at most four
    ///  drives.
    /// </summary>
    [TestMethod]
    public void TapesShowWithoutFloppyDrivesOrWhenLoaded()
    {
        DeviceState[] floppies = [.. Enumerable.Range(0, 4).Select(number => State(DeviceKind.FloppyDrive, $"disk{number}"))];
        DeviceState empty = State(DeviceKind.TapeDrive, "cassette");
        DeviceState loaded = empty with { Media = new("game.tap", "TAP", WriteProtected: false, Changed: false) };
        DeviceState hard = State(DeviceKind.BlockStorage, "hard");

        Ids([hard]).Should().BeEmpty();
        Ids([empty, hard]).Should().Equal("cassette");
        Ids([empty, .. floppies[..2], hard]).Should().Equal("disk0", "disk1");
        Ids([loaded, .. floppies[..2]]).Should().Equal("disk0", "disk1", "cassette");
        Ids([empty, .. floppies]).Should().Equal("disk0", "disk1", "disk2", "disk3");
        Ids([loaded, .. floppies]).Should().Equal("disk0", "disk1", "disk2", "cassette");

        static IEnumerable<string> Ids(IReadOnlyList<DeviceState> devices) => DriveBar.Shown(devices).Select(drive => drive.Id);
    }

    /// <summary>
    ///  A printer with paper shows below the drives, but not a port whose output only goes to a file.
    /// </summary>
    [TestMethod]
    public void PrintersWithPaperShow()
    {
        CatalogMachine machine = MachineCatalog.ById("coco2") ?? throw new AssertFailedException("No CoCo 2.");
        MachineChoice printer = machine.Choices.First(choice => choice.Option == "printer");
        JsonObject configuration = MachineCatalog.Configuration(machine);
        using MachineHost none = new(configuration);
        DriveBar.ShownPrinters(none.DeviceStates()).Should().BeEmpty();
        using MachineHost host = new(MachineCatalog.WithSetting(configuration, printer, "fx80"));
        DriveBar.ShownPrinters(host.DeviceStates()).Should().ContainSingle().Which.Id.Should().Be("printer");
        DriveBar.Shown(host.DeviceStates()).Should().NotContain(device => device.Id == "printer");
        Codicon.Has("printer").Should().BeTrue();
        Codicon.Has("printer-paper").Should().BeTrue();
    }

    /// <summary>
    ///  A 64 with a 1541 shows it by its device number, and takes only its own images; the Datasette appears with a tape
    ///  in it.
    /// </summary>
    [TestMethod]
    public void ACommodore64ShowsItsDriveAndALoadedTape()
    {
        string disk = Write("disk.d64", 174_848);
        CatalogMachine machine = MachineCatalog.ById("c64") ?? throw new AssertFailedException("No 64.");
        using MachineHost host = new(MachineCatalog.Configuration(machine, StartKind.Disk, disk));
        DeviceState drive = DriveBar.Shown(host.DeviceStates()).Should().ContainSingle().Subject;
        drive.Info.ShortName.Should().Be("8");
        DriveBar.IconOf(drive).Should().Be("floppy-525");
        MachinePane.Takes(drive, "other.D64").Should().BeTrue();
        MachinePane.Takes(drive, "game.tap").Should().BeFalse();
        MachinePane.Takes(drive, "disk.dsk").Should().BeFalse();
        MachinePane.Takes(drive, "folder").Should().BeFalse();

        string program = Path.Join(s_root, "program.prg");
        File.WriteAllBytes(program, [0x01, 0x08, 0x0B, 0x08, 0x0A, 0x00, 0x80, 0x00, 0x00, 0x00]);
        host.DeviceAction("cassette", "insert", new JsonObject { ["path"] = program });
        IReadOnlyList<DeviceState> shown = DriveBar.Shown(host.DeviceStates());
        shown.Select(DriveBar.IconOf).Should().Equal("floppy-525", "cassette");
        shown[1].Info.ShortName.Should().Be("1");
    }

    /// <summary>
    ///  The Altair's and the IMSAI's 8-inch drives say so, to the drive bar and to the editor.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DataRow("altair")]
    [DataRow("imsai")]
    public void AnEightInchDriveHasItsOwnPicture(string id)
    {
        using DebugTargetBase target = id == "altair"
            ? AltairDebugTarget.Launch(new JsonObject { ["diskController"] = true, ["roms"] = "sdk" })
            : ImsaiDebugTarget.Launch(new JsonObject { ["diskController"] = true });

        IDevice[] drives = [.. target.Devices.Installed.Where(device => device.Kind == DeviceKind.FloppyDrive)];
        drives.Should().HaveCount(4);
        foreach (IDevice drive in drives)
        {
            DriveBar.IconOf(DeviceState.Of(drive)).Should().Be("floppy-8");
            DeviceJson.Write(drive)["floppySize"]?.GetValue<string>().Should().Be("inch8");
        }
    }

    /// <summary>
    ///  An image of another disk with a drive's extension is refused, and the disk in the drive stays.
    /// </summary>
    [TestMethod]
    public void AnImageOfTheWrongSizeLeavesTheDisk()
    {
        string disk = Write("disk.dsk", 143_360);
        string large = Write("large.po", 819_200);
        CatalogMachine machine = MachineCatalog.ById("apple2-iie-enhanced") ?? throw new AssertFailedException("No IIe.");
        using MachineHost host = new(MachineCatalog.Configuration(machine, StartKind.Disk, disk));
        IReadOnlyList<DeviceState> drives = DriveBar.Shown(host.DeviceStates());
        drives.Select(drive => drive.Info.ShortName).Should().Equal("S6,D1", "S6,D2");
        MachinePane.Takes(drives[0], large).Should().BeTrue("the extension is a 5¼-inch disk's too");

        Action insert = () => host.DeviceAction(drives[0].Id, "insert", new JsonObject { ["path"] = large });
        insert.Should().Throw<Exception>();
        DriveBar.Shown(host.DeviceStates())[0].Media?.Label.Should().Be(disk);
    }

    private static bool Shows(DeviceState drive) => DriveBar.IconOf(drive) is not null;

    private static DeviceState State(DeviceKind kind, string id) => new(
        id,
        kind,
        new DeviceInfo
        {
            Name = id,
            Description = id,
            Controller = "none",
            FloppySize = kind == DeviceKind.FloppyDrive ? FloppySize.Inch525 : FloppySize.None,
            Operations = MediaOperations.Insert,
        },
        Media: null,
        DeviceActivity.Idle,
        Head: null,
        Transport: null,
        Blocks: null);

    private static string Write(string name, int length)
    {
        string path = Path.Join(s_root, name);
        File.WriteAllBytes(path, new byte[length]);
        return path;
    }
}
