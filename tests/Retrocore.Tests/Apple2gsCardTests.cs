// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Devices;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's slot cards under the debugger: from the launch, from Add Card, and from a saved machine.
/// </summary>
[TestClass]
public sealed class Apple2gsCardTests
{
    private const string Added = "addCard";
    private const string Removed = "removeCard";

    private static readonly string[] s_actions = ["addDiskII", "addGrappler", "addMockingboard", "addProFile", "addScsi", "addSuperDrive", "addSuperSerial", "addSuperSerialImageWriter", "addSuperSerialImageWriter2"];

    // The offset of slot 0's setting in the battery RAM.
    private const int SlotSettings = 0x20;

    /// <summary>
    ///  Cards go in and come out, but for slot 7's block controller, which is the launch's; their drives take disks, and
    ///  the battery RAM's settings follow.
    /// </summary>
    [TestMethod]
    public void CardsGoInAndOut() => WithSettings(args =>
    {
        args["diskController"] = "blockController";
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        Actions(6).Should().Equal(Added);
        Actions(7).Should().BeEmpty();
        target.HardwareAction("slot6", "addDiskII", new JsonObject { ["sectors"] = 13 });
        target.HardwareAction("slot2", "addMockingboard", []);
        target.HardwareAction("slot4", "addProFile", []);
        Cards().Should().Equal("empty", "mockingboard", "empty", "proFile", "empty", "diskII13", "blockController");
        Setting(6).Should().Be(1);
        Setting(4).Should().Be(1);
        Setting(5).Should().Be(0);
        Actions(6).Should().Equal(Removed);
        Row(6).Devices.Should().Equal("disk1", "disk2");
        Row(4).Devices.Should().Equal("slot4profile");

        string image = Path.Join(args["romDirectory"]?.GetValue<string>(), "disk.po");
        File.WriteAllBytes(image, new byte[140 * 1024]);
        foreach (string id in (string[])["disk2", "slot4profile"])
        {
            IDevice drive = target.InstalledDevices.Single(device => device.Id == id);
            target.DeviceAction(drive, "insert", new JsonObject { ["path"] = image });
            drive.Media?.Label.Should().Be(image);
            target.DeviceAction(drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
            drive.Media?.WriteProtected.Should().BeTrue();
            target.DeviceAction(drive, "eject", []);
            drive.Media.Should().BeNull();
        }

        target.HardwareAction("slot6", Removed, []);
        target.InstalledDevices.Should().NotContain(device => device.Id == "disk1");
        Setting(6).Should().Be(0);
        Setting(4).Should().Be(1);
        ((Action)(() => target.HardwareAction("slot7", Removed, []))).Should().Throw<ArgumentException>();
        ((Action)(() => target.HardwareAction("slot6", Removed, []))).Should().Throw<ArgumentException>();
        ((Action)(() => target.HardwareAction("slot4", "addDiskII", []))).Should().Throw<ArgumentException>();
        ((Action)(() => target.HardwareAction("slot0", "addProFile", []))).Should().Throw<ArgumentException>();

        HardwareRow Row(int slot) => target.Hardware().Single(row => row.Id == $"slot{slot}");
        IReadOnlyList<string> Actions(int slot) => Row(slot).Actions ?? [];
        IEnumerable<string?> Cards() => (target.Cards() ?? []).Select(card => card.Value?.GetValue<string>());
        byte Setting(int slot) => target.Machine.Bus.MegaII.Vgc.RealTimeClock.Ram[SlotSettings + slot];
    });

    /// <summary>
    ///  Two 3.5 controllers with Apple's firmware go in, whose drives have names that differ from each other's and from
    ///  the disk port's, and take a disk that the disk port's drives don't.
    /// </summary>
    [TestMethod]
    public void SuperDriveCardsNameTheirSlots() => WithSettings(args =>
    {
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        target.HardwareAction("slot5", "addSuperDrive", []);
        target.HardwareAction("slot7", "addSuperDrive", []);
        string[] ids = ["disk35d1", "disk35d2", "slot5disk35d1", "slot5disk35d2", "slot7disk35d1", "slot7disk35d2"];
        IDevice[] drives = [.. target.InstalledDevices.Where(device => device.Id.Contains("disk35", StringComparison.Ordinal))];
        drives.Select(drive => drive.Id).Should().Equal(ids);
        drives.Select(drive => drive.Info.Name).Should().OnlyHaveUniqueItems();
        drives.Select(drive => drive.Info.ShortName).Should().Equal("S5,D1", "S5,D2", "S5,D1", "S5,D2", "S7,D1", "S7,D2");
        target.Hardware().Single(row => row.Id == "slot7").Devices.Should().Equal(ids[4..]);
        target.Cards()?.ToJsonString().Should().Be(
            """{"1":"empty","2":"empty","3":"empty","4":"empty","5":"superDrive","6":"empty","7":"superDrive"}""");

        // A 1440K disk, for a SuperDrive only.
        string image = Path.Join(args["romDirectory"]?.GetValue<string>(), "disk.po");
        File.WriteAllBytes(image, new byte[1440 * 1024]);
        JsonObject insert = new() { ["path"] = image };
        ((Action)(() => target.DeviceAction(drives[0], "insert", insert))).Should().Throw<ArgumentException>();
        target.DeviceAction(drives[4], "insert", insert);
        drives[4].Media?.Label.Should().Be(image);
        target.DeviceAction(drives[4], "writeProtect", new JsonObject { ["writeProtected"] = true });
        drives[4].Media?.WriteProtected.Should().BeTrue();
        target.DeviceAction(drives[4], "eject", []);
        drives[4].Media.Should().BeNull();

        JsonObject saved = target.Cards() ?? [];
        using Apple2gsDebugTarget next = Apple2gsDebugTarget.Launch(args);
        next.RestoreCards(saved).Should().BeEmpty();
        next.InstalledDevices.Should().Contain(device => device.Id == "slot7disk35d2");
    });

    /// <summary>
    ///  Every slot takes each card, and coming out leaves it its standard setting: slot 7 a card's, the others built in.
    /// </summary>
    [TestMethod]
    public void EverySlotTakesEachCard() => WithSettings(args =>
    {
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        for (int slot = 1; slot <= 7; slot++)
        {
            foreach (string action in s_actions)
            {
                target.HardwareAction($"slot{slot}", action, []);
                Setting(slot).Should().Be(1);
                target.HardwareAction($"slot{slot}", Removed, []);
                Setting(slot).Should().Be(slot == 7 ? (byte)1 : (byte)0);
            }
        }

        byte Setting(int slot) => target.Machine.Bus.MegaII.Vgc.RealTimeClock.Ram[SlotSettings + slot];
    });

    /// <summary>
    ///  A card that comes out while the machine is off gives its slot back in the battery RAM's file, and looking at
    ///  the machine writes nothing.
    /// </summary>
    [TestMethod]
    public void CardsComeOutWhileTheMachineIsOff() => WithSettings(args =>
    {
        string file = args["batteryRam"]?.GetValue<string>() ?? "";
        args["machine"] = "apple2gs";
        JsonObject saved = Change("addDiskII", state: null);
        File.ReadAllBytes(file)[SlotSettings + 5].Should().Be(1);
        DateTime written = File.GetLastWriteTimeUtc(file);
        OffMachine.Describe(new JsonObject
        {
            ["configuration"] = args.DeepClone(),
            ["machineState"] = saved.DeepClone()
        });

        File.GetLastWriteTimeUtc(file).Should().Be(written);
        Change(Removed, saved);
        File.ReadAllBytes(file)[SlotSettings + 5].Should().Be(0);

        JsonObject Change(string action, JsonObject? state)
        {
            JsonObject request = new()
            {
                ["configuration"] = args.DeepClone(),
                ["machineState"] = state?.DeepClone(),
                ["request"] = "hardware",
                ["arguments"] = new JsonObject { ["id"] = "slot5", ["action"] = action }
            };

            return OffMachine.Change(request)["configuration"]?.DeepClone().AsObject() ?? [];
        }
    });

    /// <summary>
    ///  The desktop app saves the slot's setting too, of a machine that is off.
    /// </summary>
    [TestMethod]
    public void DesktopSavesTheSlotsOfAMachineThatIsOff() => WithSettings(args =>
    {
        string file = args["batteryRam"]?.GetValue<string>() ?? "";
        args["machine"] = "apple2gs";
        using MachineSession session = new(args, DesktopSettings.Load(path: null));
        session.Hardware("slot5", new JsonObject { ["action"] = "addDiskII" });
        File.ReadAllBytes(file)[SlotSettings + 5].Should().Be(1);
        session.Hardware("slot5", new JsonObject { ["action"] = Removed });
        File.ReadAllBytes(file)[SlotSettings + 5].Should().Be(0);
    });

    /// <summary>
    ///  The launch's options put cards in, with a ProFile's image, and a slot that is taken is refused.
    /// </summary>
    [TestMethod]
    public void LaunchOptionsPutCardsIn() => WithSettings(args =>
    {
        string image = Path.Join(args["romDirectory"]?.GetValue<string>(), "profile.po");
        File.WriteAllBytes(image, new byte[5000 * 1024]);
        args["mockingboard"] = true;
        args["proFiles"] = new JsonArray(
            new JsonObject { ["slot"] = 2, ["image"] = image },
            new JsonObject { ["slot"] = 7 });

        using (Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args))
        {
            target.Cards()?.ToJsonString().Should().Be(
                """{"1":"empty","2":"proFile","3":"empty","4":"mockingboard","5":"empty","6":"empty","7":"proFile"}""");

            target.InstalledDevices.Single(device => device.Id == "slot2profile").Media?.Label.Should().Be(image);
        }

        args["proFiles"] = null;
        args["superSerialCards"] = new JsonArray(
            new JsonObject { ["slot"] = 1, ["imageWriter"] = true },
            new JsonObject { ["slot"] = 2, ["baud"] = 1200 });

        using (Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args))
        {
            target.Cards()?.ToJsonString().Should().Be(
                """{"1":"superSerialImageWriter","2":"superSerial","3":"empty","4":"mockingboard","5":"empty","6":"empty","7":"empty"}""");

            target.InstalledDevices.Select(device => device.Id).Should().Contain(["slot1printer", "slot2serial"]);
            target.Hardware().Single(row => row.Id == "slot2").Value.Should().Be("Super Serial Card, 1200 baud");
            JsonObject setting = new() { ["setting"] = "communications", ["value"] = false };
            target.HardwareAction("slot2", "setSetting", setting);
            target.Hardware().Single(row => row.Id == "slot2").Settings?[0].Value.Should().BeFalse();
        }

        args["superSerialCards"] = null;
        args["grapplerCards"] = new JsonArray(new JsonObject { ["slot"] = 1, ["printer"] = "cItoh" });
        using (Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args))
        {
            target.Cards()?.ToJsonString().Should().Contain("\"1\":\"grappler\"");
            target.InstalledDevices.Select(device => device.Id).Should().Contain("slot1printer");
            target.Hardware().Single(row => row.Id == "slot1").Value.Should().Be("Grappler+ for a C.Itoh or NEC 8023");
            target.HardwareAction("slot1", "setSetting", new() { ["setting"] = "switch4", ["value"] = true });
            target.Hardware().Single(row => row.Id == "slot1").Value.Should().Be("Grappler+ for an Epson");
        }

        args["grapplerCards"] = null;
        string folder = args["romDirectory"]?.GetValue<string>() ?? "";
        string rom = Path.Join(folder, "scsi.bin");
        string disk = Path.Join(folder, "scsi.hda");
        File.WriteAllBytes(rom, Apple2ScsiTests.MarkedRom());
        File.WriteAllBytes(disk, new byte[1024]);
        args["scsiCards"] = new JsonArray(new JsonObject
        {
            ["slot"] = 7,
            ["rom"] = rom,
            ["disks"] = new JsonArray(disk)
        });

        using (Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args))
        {
            target.Cards()?.ToJsonString().Should().Contain("\"7\":\"scsi\"");
            target.Hardware().Single(row => row.Id == "slot7").Devices.Should().Equal("slot7scsi6", "slot7scsi5");
            IDevice place = target.InstalledDevices.Single(device => device.Id == "slot7scsi6");
            place.Media?.Label.Should().Be(disk);
            target.DeviceAction(place, "eject", []);
            target.DeviceAction(place, "insert", new JsonObject { ["path"] = disk });
            place.Media?.Label.Should().Be(disk);
            target.HardwareAction("slot7", Removed, []);
            JsonObject saved = new() { ["7"] = "scsi" };
            target.RestoreCards(saved).Should().BeEmpty("the SDK has the card's firmware");
            target.Cards()?.ToJsonString().Should().Contain("\"7\":\"scsi\"");
        }

        args["proFiles"] = new JsonArray(new JsonObject { ["slot"] = 4 });
        ((Action)(() => Apple2gsDebugTarget.Launch(args))).Should().Throw<ArgumentException>().WithMessage("*slot4*addProFile*");
    });

    /// <summary>
    ///  A saved machine's cards replace the launch's, except for the block controller, and one the Apple IIgs does not
    ///  take is reported.
    /// </summary>
    [TestMethod]
    public void SavedCardsReplaceTheLaunchs() => WithSettings(args =>
    {
        args["diskController"] = "blockController";
        args["mockingboard"] = true;
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        JsonObject saved = new()
        {
            ["1"] = "softCard",
            ["4"] = "empty",
            ["5"] = "diskII16",
            ["6"] = "blockController",
            ["7"] = "proFile",
            ["8"] = "proFile"
        };

        target.RestoreCards(saved).Should().Equal(
            "Slot 1 cannot take the saved card 'softCard'.",
            "Slot 8 cannot take the saved card 'proFile'.");

        target.Cards()?.ToJsonString().Should().Be(
            """{"1":"empty","2":"empty","3":"empty","4":"empty","5":"diskII16","6":"empty","7":"blockController"}""");
    });

    /// <summary>
    ///  Apple's firmware gives a slot to its card at the machine's first start, with no settings kept from before, and
    ///  one added while it runs at the machine's next start.
    /// </summary>
    /// <param name="model">The ROM.</param>
    /// <param name="version">The same, as the ROMs have it.</param>
    [TestMethod]
    [DataRow("rom01", Apple2gsRomVersion.Rom01)]
    [DataRow("rom03", Apple2gsRomVersion.Rom03)]
    public void TheFirmwareGivesACardItsSlot(string model, Apple2gsRomVersion version)
    {
        JsonObject args = new() { ["controllers"] = false, ["model"] = model, ["mockingboard"] = true };
        Apple2gsRoms.GiveOrSkip(args, version);

        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        MegaII megaII = target.Machine.Bus.MegaII;
        Apple2gsBatteryRam.IsValid(megaII.Vgc.RealTimeClock.Ram).Should().BeTrue();
        target.Machine.RunUntil("Check startup device", seconds: 30);
        HasCard(4).Should().BeTrue();
        HasCard(6).Should().BeFalse();

        target.HardwareAction("slot6", "addDiskII", []);
        target.Machine.Run(seconds: 1);
        HasCard(6).Should().BeFalse("the firmware reads the setting as the power comes on");
        JsonObject saved = target.Cards() ?? [];

        // The saved machine's next start, whose launch gives no cards.
        args.Remove("mockingboard");
        using Apple2gsDebugTarget next = Apple2gsDebugTarget.Launch(args);
        next.RestoreCards(saved).Should().BeEmpty();
        megaII = next.Machine.Bus.MegaII;
        next.Machine.Run(seconds: 5);
        HasCard(4).Should().BeTrue();
        HasCard(6).Should().BeTrue();

        // The slot stays a card's while the machine runs, whichever card is in it.
        next.HardwareAction("slot6", Removed, []);
        next.HardwareAction("slot6", "addMockingboard", []);
        next.Machine.Run(seconds: 1);
        HasCard(6).Should().BeTrue();

        bool HasCard(int slot) => (megaII.SlotSelect & (1 << slot)) != 0;
    }

    /// <summary>
    ///  A program's launch puts the saved machine's cards in before the firmware runs, so they have their slots when the
    ///  program starts.
    /// </summary>
    [TestMethod]
    public void SavedCardsAreInBeforeAProgramStarts()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-iigs-").FullName;
        try
        {
            string source = Path.Join(folder, "main.asm");
            File.WriteAllText(source, """
                            .cpu W65C816
                            .org $2000
                    Main:   bra Main
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = "apple2gs",
                ["controllers"] = false,
                ["source"] = source,
                ["stopOnEntry"] = true,
                ["machineState"] = new JsonObject { ["cards"] = new JsonObject { ["5"] = "mockingboard" } }
            };

            Apple2gsRoms.GiveOrSkip(launch, Apple2gsRomVersion.Rom01);
            client.Request("launch", launch);

            Apple2gsDebugTarget target = (Apple2gsDebugTarget)(typeof(DebugSession)
                .GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
                ?.GetValue(client.Session) ?? throw new AssertFailedException("No target field."));

            target.ProgramCounter.Should().Be(0x2000u);
            (target.Machine.Bus.MegaII.SlotSelect & (1 << 5)).Should().NotBe(0);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // Runs a test with synthetic ROMs and a battery RAM with valid settings: slot 7 a card's, and the others built in.
    private static void WithSettings(Action<JsonObject> test)
    {
        string folder = Apple2gsDebugTargetTests.RomFolder();
        try
        {
            byte[] ram = new byte[Apple2gsBatteryRam.Size];
            ram[0xFE] = 0xAA;
            ram[0xFF] = 0xAA;
            Apple2gsBatteryRam.SetSlot(ram, slot: 7, card: true);
            string battery = Path.Join(folder, "battery.bin");
            File.WriteAllBytes(battery, ram);
            test(new JsonObject { ["romDirectory"] = folder, ["controllers"] = false, ["batteryRam"] = battery });
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
