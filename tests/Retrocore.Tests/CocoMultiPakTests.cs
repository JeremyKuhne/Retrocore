// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Multi-Pak Interface (26-3024): its switch and slot-select register, and what it routes to each slot, as its
///  service manual describes them.
/// </summary>
[TestClass]
public class CocoMultiPakTests
{
    /// <summary>
    ///  Before software writes it, <c>$FF7F</c> reads the switch, 204, 221, 238 and 255 for slots 1 to 4, as the service
    ///  manual's preliminary checks expect, and a switch moved selects at once. The first write latches all eight bits,
    ///  which read back at <c>$FF7F</c> and, on a CoCo 1 or 2, <c>$FF9F</c>; from then the switch does nothing until
    ///  RESET.
    /// </summary>
    [TestMethod]
    public void SelectRegisterReadsTheSwitchUntilWritten()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        CocoMultiPak multiPak = new(1);
        machine.Bus.CartridgePort = multiPak;
        int[] expected = [204, 221, 238, 255];
        for (int slot = 1; slot <= CocoMultiPak.SlotCount; slot++)
        {
            multiPak.Switch = slot;
            machine.Bus.Read(CocoMultiPak.SelectAddress).Should().Be((byte)expected[slot - 1]);
            multiPak.ScsSlot.Should().Be(slot);
            multiPak.CtsSlot.Should().Be(slot);
        }

        // The service manual's four values check every bit, at either address.
        foreach (byte value in (byte[])[0, 255, 85, 170])
        {
            machine.Bus.Write(CocoMultiPak.SelectAddress, value);
            machine.Bus.Read(CocoMultiPak.SelectAlias).Should().Be(value);
            machine.Bus.Write(CocoMultiPak.SelectAlias, value);
            machine.Bus.Read(CocoMultiPak.SelectAddress).Should().Be(value);
        }

        multiPak.Latched.Should().BeTrue();
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x21);
        multiPak.ScsSlot.Should().Be(2);
        multiPak.CtsSlot.Should().Be(3);
        multiPak.Switch = 1;
        multiPak.CtsSlot.Should().Be(3, "the switch does nothing once software has selected");
        machine.Bus.Area(CocoMultiPak.SelectAddress).Should().Be(CocoMemoryArea.Io);

        machine.Reset();
        multiPak.Latched.Should().BeFalse();
        machine.Bus.Read(CocoMultiPak.SelectAddress).Should().Be(204, "RESET hands the selection back to the switch");

        FluentActions.Invoking(() => multiPak.Switch = 0).Should().Throw<ArgumentOutOfRangeException>();
        FluentActions.Invoking(() => multiPak.Switch = 5).Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  On a CoCo 3, <c>$FF9F</c> is the GIME's: writing it leaves the Multi-Pak's selection alone, as a Multi-Pak with
    ///  the PAL Tandy fitted for the CoCo 3 does, and <c>$FF7F</c> still selects.
    /// </summary>
    [TestMethod]
    public void Coco3LeavesFf9fToTheGime()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco3, 0, 0, 128);
        CocoMultiPak multiPak = new(4);
        machine.Bus.CartridgePort = multiPak;
        machine.Bus.Write(CocoMultiPak.SelectAlias, 0x00);
        multiPak.Latched.Should().BeFalse();
        multiPak.CtsSlot.Should().Be(4);
        CocoCartridge pack = new([0x12], autostart: false);
        multiPak.Fit(2, pack);
        machine.Bus.CartridgeRom.Should().BeNull("slot 4 is empty");
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x11);
        multiPak.CtsSlot.Should().Be(2);
        machine.Bus.Read(CocoMultiPak.SelectAddress).Should().Be(0x11);
        machine.Bus.CartridgeRom.Should().BeSameAs(pack);
    }

    /// <summary>
    ///  Software selects each slot's ROM with <c>POKE 65407</c> 0, 17, 34 and 51, as the owner's manual has it, and the
    ///  window at <c>$C000</c> shows that slot's pack.
    /// </summary>
    [TestMethod]
    public void SoftwareSelectsEachSlot()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);

        CocoMultiPak multiPak = new(1);
        for (int slot = 1; slot <= CocoMultiPak.SlotCount; slot++)
        {
            multiPak.Fit(slot, new CocoCartridge([(byte)(0x10 * slot), 0x55], autostart: false));
        }

        machine.Bus.CartridgePort = multiPak;
        machine.Run(3 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain("OK");

        int[] pokes = [0, 17, 34, 51];
        for (int slot = 1; slot <= CocoMultiPak.SlotCount; slot++)
        {
            CocoMachineTests.Type(machine, $"poke 65407,{pokes[slot - 1]}:print \"slot\";peek(&hc000)\r");
            CocoMachineTests.Screen(machine).Should().Contain($"SLOT {0x10 * slot} ");
            multiPak.CtsSlot.Should().Be(slot);
            multiPak.ScsSlot.Should().Be(slot);
        }
    }

    /// <summary>
    ///  CART reaches PIA 1 from the CTS slot alone: an RS-232 Pak in slot 1 interrupting while the disk controller's
    ///  slot 4 is selected pulls nothing low, sets no flag and raises no GIME interrupt, until software selects slot 1.
    ///  Without a Multi-Pak the pak's interrupt reached CART beside the disk controller, which a real Multi-Pak does not
    ///  let it.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void CartComesFromTheCtsSlotAlone(CocoModel model)
    {
        CocoMachine machine = model == CocoModel.Coco3
            ? CocoMachineTests.Create(model, 0, 0, 128)
            : CocoMachineTests.Create(model, 12, 11, 64);

        CocoRs232Pak pak = new();
        CocoMultiPak multiPak = new(4);
        multiPak.Fit(1, pak);
        multiPak.Fit(4, new CocoDiskController(CocoTestRoms.DiskBasic()));
        machine.Bus.CartridgePort = multiPak;

        // Slot 1's idle pak holds CART high, which stays there as slot 4's disk controller does not drive it.
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x03);
        machine.StepCycle();
        machine.Bus.Pia1.CB1.Should().BeTrue();
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x33);

        // CB1 on the falling edge, its flag clear; the GIME's cartridge interrupt enabled.
        machine.Bus.Write(0xFF23, 0x34);
        machine.Bus.Read(0xFF22);
        if (machine.Bus.Gime is not null) { machine.Bus.Write(0xFF92, CocoGime.CartridgeInterrupt); }

        // The ACIA's receiver interrupts, from slot 1, while slot 4 is selected.
        machine.Bus.Write(0xFF6B, 0x18);
        machine.Bus.Write(0xFF6A, 0x09);
        pak.Receive(0x41);
        machine.StepCycle();
        pak.Acia.Interrupt.Should().BeTrue();
        machine.Bus.Pia1.CB1.Should().BeTrue("slot 1 does not have CART");
        (machine.Bus.Pia1.ControlB & 0x80).Should().Be(0);
        if (machine.Bus.Gime is { } gime) { (gime.PendingIrq & CocoGime.CartridgeInterrupt).Should().Be(0); }

        // CTS and CART to slot 1, SCS left on slot 4.
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x03);
        machine.StepCycle();
        machine.Bus.Pia1.CB1.Should().BeFalse("the pak's interrupt pulls CART low");
        (machine.Bus.Pia1.ControlB & 0x80).Should().NotBe(0, "CART fell");
        if (machine.Bus.Gime is { } coco3) { (coco3.PendingIrq & CocoGime.CartridgeInterrupt).Should().NotBe(0); }

        // The pak answers $FF68 from whichever slot it is in.
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x33);
        machine.Bus.Read(0xFF68).Should().Be(0x41);
    }

    /// <summary>
    ///  SCS reaches the SCS slot alone: the disk controller in slot 4 answers <c>$FF40-$FF5F</c> only while it is
    ///  selected. Its NMI and HALT reach the CPU whichever slot is selected.
    /// </summary>
    [TestMethod]
    public void ScsGoesToTheSelectedSlotAndNmiAndHaltFromAny()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        CocoDiskController disk = new(CocoTestRoms.DiskBasic());
        CocoMultiPak multiPak = new(4);
        multiPak.Fit(4, disk);
        machine.Bus.CartridgePort = multiPak;
        machine.Bus.DiskController.Should().BeSameAs(disk);

        machine.Bus.Write(0xFF49, 0x27);
        disk.Chip.Peek(1).Should().Be(0x27, "SCS goes to slot 4");
        machine.Bus.Area(0xFF48).Should().Be(CocoMemoryArea.Io);

        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x30);
        byte floating = machine.Bus.Peek(0xFF60);
        machine.Bus.Peek(0xFF49).Should().Be(floating, "slot 1 is empty");
        machine.Bus.Area(0xFF48).Should().Be(CocoMemoryArea.None);
        machine.Bus.Write(0xFF49, 0x13);
        disk.Chip.Peek(1).Should().Be(0x27, "the write went to slot 1");

        // HALT from slot 4, with slot 1 selected.
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x33);
        machine.Bus.Write(0xFF40, 0x80);
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x00);
        disk.Halt.Should().BeTrue();
        machine.Bus.HaltRequested.Should().BeTrue();

        // NMI from slot 4: a forced interrupt's INTRQ, with bit 5 letting it through.
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x33);
        machine.Bus.Write(0xFF40, 0x20);
        machine.Bus.Write(0xFF48, 0xD8);
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x00);
        disk.NonMaskableInterrupt.Should().BeTrue();
        machine.Bus.NonMaskableInterruptRequested.Should().BeTrue();
        machine.Bus.HaltRequested.Should().BeFalse("$FF40 was written without bit 7, HALT's enable");

        // The lines follow the slots and the chip between cycles, without a Tick: a direct read of the status clears
        // INTRQ, and a slot emptied drives nothing.
        disk.Chip.Read(0);
        machine.Bus.NonMaskableInterruptRequested.Should().BeFalse("the WD1793 clears INTRQ as its status is read");
        machine.Bus.Write(CocoMultiPak.SelectAddress, 0x33);
        machine.Bus.Write(0xFF40, 0x80);
        machine.Bus.HaltRequested.Should().BeTrue();
        multiPak.Fit(4, pak: null);
        machine.Bus.HaltRequested.Should().BeFalse("slot 4 is empty");
        machine.Bus.DiskController.Should().BeNull();
    }

    /// <summary>
    ///  A launch with two or more paks puts them in a Multi-Pak: the RS-232 Pak in slot 1, the ROM pack in slot 3 and the
    ///  disk controller in slot 4, its switch on the ROM pack's slot, or else the disk controller's; one pak alone goes
    ///  in the port.
    /// </summary>
    [TestMethod]
    public void LaunchFitsPaksToSlots()
    {
        string pack = Path.Join(Path.GetTempPath(), $"retrocore-multipak-{Guid.NewGuid():N}.rom");
        File.WriteAllBytes(pack, [0x12, 0x34]);
        try
        {
            CocoBus all = CocoDebugTarget.Launch(new()
            {
                ["cartridge"] = pack,
                ["diskController"] = true,
                ["rs232Pak"] = true
            }).Machine.Bus;

            CocoMultiPak multiPak = all.MultiPak ?? throw new AssertFailedException("No Multi-Pak.");
            multiPak.Slots[0].Should().BeSameAs(all.Rs232Pak);
            multiPak.Slots[1].Should().BeNull();
            multiPak.Slots[2].Should().BeSameAs(all.Cartridge);
            multiPak.Slots[3].Should().BeSameAs(all.DiskController);
            multiPak.Switch.Should().Be(3);
            all.CartridgeRom.Should().BeSameAs(all.Cartridge);

            CocoBus diskAndPak = CocoDebugTarget.Launch(new()
            {
                ["diskController"] = true,
                ["rs232Pak"] = true
            }).Machine.Bus;

            (diskAndPak.MultiPak ?? throw new AssertFailedException("No Multi-Pak.")).Switch.Should().Be(4);
            diskAndPak.CartridgeRom.Should().BeSameAs(diskAndPak.DiskController?.Rom);

            CocoBus packAlone = CocoDebugTarget.Launch(new() { ["cartridge"] = pack }).Machine.Bus;
            packAlone.MultiPak.Should().BeNull();
            packAlone.CartridgePort.Should().BeSameAs(packAlone.Cartridge);
        }
        finally
        {
            File.Delete(pack);
        }
    }

    /// <summary>
    ///  Disk BASIC saves and loads with the RS-232 Pak in slot 1 and the switch on the disk controller's slot 4, where
    ///  the owner's manual puts it; the pak answers <c>$FF68</c> from its slot, and a character it receives with its
    ///  interrupt on does not reach CART, so BASIC goes on rather than taking an FIRQ to <c>$C000</c>.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void DiskBasicRunsWithTheRs232PakInAnotherSlot(CocoModel model)
    {
        CocoRs232Pak pak = new(CocoTestRoms.Rs232Pak());
        CocoDiskController disk = new(CocoTestRoms.DiskBasic());
        CocoMultiPak multiPak = new(4);
        multiPak.Fit(1, pak);
        multiPak.Fit(4, disk);
        CocoMachine machine = new(
            new() { Model = model, RamKilobytes = model == CocoModel.Coco3 ? 128 : 64 },
            CocoTestRoms.Load(model));

        machine.Bus.CartridgePort = multiPak;
        machine.Reset();
        machine.Run(3 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain("DISK EXTENDED COLOR BASIC");
        disk.Drives[0].Insert(JvcFormat.Formatted(), "formatted", "dsk");

        CocoMachineTests.Type(machine, "poke &hff6b,24:poke &hff6a,9\r");
        pak.Receive(0x41);
        CocoDiskTests.WaitForOk(machine, limit: 2);
        pak.Acia.Interrupt.Should().BeTrue();
        // Reading the status ends the interrupt, which would raise CART and send BASIC's FIRQ to $C000 if slot 1 had it.
        CocoMachineTests.Type(machine, "print \"got\";peek(&hff68);peek(&hff69) and 0\r");
        CocoDiskTests.WaitForOk(machine, limit: 2);
        pak.Acia.Interrupt.Should().BeFalse();
        CocoMachineTests.Screen(machine).Should().Contain("GOT 65  0");

        CocoMachineTests.Type(machine, "10 print \"saved\";6*7\rsave \"hello\"\rnew\rload \"hello\"\r");
        CocoDiskTests.WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Type(machine, "run\r");
        string screen = CocoMachineTests.Screen(machine);
        screen.Should().Contain("SAVED 42").And.NotContain("ERROR");
    }

    /// <summary>
    ///  A ROM pack that starts itself does so through the switch: at power-on when the switch has its slot, once
    ///  software selects it with the switch on an empty slot, and at RESET after the switch moves to it, which does
    ///  nothing until then once software has selected.
    /// </summary>
    [TestMethod]
    public void RomPackStartsItselfThroughTheSwitch()
    {
        // At power-on, from slot 2.
        CocoMachine machine = WithPackInSlot2(switchSlot: 2);
        RunSeconds(machine, 4);
        Started(machine).Should().BeTrue();

        // With the switch on slot 1, BASIC comes up; POKE 65407,17 selects slot 2 and the pack starts.
        machine = WithPackInSlot2(switchSlot: 1);
        RunSeconds(machine, 3);
        CocoMachineTests.Screen(machine).Should().Contain("OK");
        Started(machine).Should().BeFalse();
        CocoMachineTests.Type(machine, "poke 65407,17\r");
        RunSeconds(machine, 3);
        Started(machine).Should().BeTrue();

        // Selected by software, slot 1 stays while the switch moves to slot 2, until RESET.
        machine = WithPackInSlot2(switchSlot: 1);
        RunSeconds(machine, 3);
        CocoMachineTests.Type(machine, "poke 65407,0\r");
        (machine.Bus.MultiPak ?? throw new AssertFailedException("No Multi-Pak.")).Switch = 2;
        RunSeconds(machine, 3);
        Started(machine).Should().BeFalse();
        machine.Reset();
        RunSeconds(machine, 4);
        Started(machine).Should().BeTrue();
    }

    /// <summary>
    ///  A Multi-Pak takes one disk controller and one RS-232 Pak, and no Multi-Pak or pak twice; the bus's properties
    ///  fit each kind in its slot.
    /// </summary>
    [TestMethod]
    public void SlotsTakeOneOfEachDevice()
    {
        CocoMultiPak multiPak = new();
        multiPak.Switch.Should().Be(4);
        CocoRs232Pak pak = new();
        multiPak.Fit(1, pak);
        multiPak.Fit(4, new CocoDiskController(new byte[CocoRoms.BasicSize]));
        FluentActions.Invoking(() => multiPak.Fit(2, new CocoRs232Pak())).Should().Throw<ArgumentException>();
        CocoDiskController another = new(new byte[CocoRoms.BasicSize]);
        FluentActions.Invoking(() => multiPak.Fit(2, another)).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => multiPak.Fit(2, pak)).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => multiPak.Fit(2, new CocoMultiPak())).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => multiPak.Fit(0, pak: null)).Should().Throw<ArgumentOutOfRangeException>();
        multiPak.Fit(1, new CocoRs232Pak());
        multiPak.SlotOf(pak).Should().Be(0);

        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        CocoMultiPak fitted = new();
        machine.Bus.CartridgePort = fitted;
        machine.Bus.MultiPak.Should().BeSameAs(fitted);
        CocoCartridge first = new([1], autostart: false);
        machine.Bus.Cartridge = first;
        fitted.SlotOf(first).Should().Be(3);
        CocoDiskController disk = new(new byte[CocoRoms.BasicSize]);
        machine.Bus.DiskController = disk;
        fitted.SlotOf(disk).Should().Be(4);
        machine.Bus.Rs232Pak = pak;
        fitted.SlotOf(pak).Should().Be(1);
        CocoCartridge second = new([2], autostart: false);
        machine.Bus.Cartridge = second;
        fitted.SlotOf(second).Should().Be(3, "it replaces the pack there");
        machine.Bus.Rs232Pak = null;
        fitted.Slots[0].Should().BeNull();
        machine.Devices.Should().Contain(disk.Drives);
    }

    /// <summary>
    ///  The launch's <c>multiPak</c> fits each slot and sets the switch: a ROM pack by path or with its own
    ///  <c>autostart</c>, the disk controller with <c>disks</c> and <c>diskBasic</c>, and the RS-232 Pak. The Machine
    ///  view's rows show the Multi-Pak and each slot, with the drives on the disk controller's slot and the pak's output on
    ///  its own.
    /// </summary>
    [TestMethod]
    public void LaunchOptionFitsSlotsAndSetsTheSwitch()
    {
        string pack = Path.Join(Path.GetTempPath(), $"retrocore-multipak-{Guid.NewGuid():N}.rom");
        string image = Path.ChangeExtension(pack, ".dsk");
        byte[] rom = new byte[0x800];
        rom[0] = 0x12;
        rom[1] = 0x34;
        File.WriteAllBytes(pack, rom);
        File.WriteAllBytes(image, JvcFormat.Write(JvcFormat.Formatted()));
        try
        {
            CocoDebugTarget target = CocoDebugTarget.Launch(new()
            {
                ["multiPak"] = new JsonObject
                {
                    ["slots"] = new JsonArray(
                        "rs232Pak",
                        new JsonObject { ["path"] = pack, ["autostart"] = false },
                        pack,
                        "diskController"),
                    ["switch"] = 2
                },
                ["diskBasic"] = "1.0",
                ["disks"] = new JsonArray(image)
            });

            CocoBus bus = target.Machine.Bus;
            CocoMultiPak multiPak = bus.MultiPak ?? throw new AssertFailedException("No Multi-Pak.");
            multiPak.Switch.Should().Be(2);
            multiPak.Slots[0].Should().BeSameAs(bus.Rs232Pak);
            multiPak.Slots[1].Should().BeOfType<CocoCartridge>().Which.Autostart.Should().BeFalse();
            multiPak.Slots[2].Should().BeOfType<CocoCartridge>().Which.Autostart.Should().BeTrue();
            multiPak.Slots[3].Should().BeSameAs(bus.DiskController);
            CocoDiskController disk = bus.DiskController ?? throw new AssertFailedException("No disk controller.");
            disk.Drives[0].Disk.Should().NotBeNull("disks go in the drives of the Multi-Pak's controller");
            bus.CartridgeRom.Should().BeSameAs(multiPak.Slots[1]);
            bus.Peek(0xC001).Should().Be(0x34);

            IReadOnlyList<HardwareRow> rows = target.Hardware();
            rows.Single(row => row.Id == "multiPak").Value.Should().Be("Switch on slot 2, slot 2 selected");
            rows.Single(row => row.Id == "multiPakSlot1").Devices.Should().Equal("rs232", "multiPakSlot1");
            rows.Single(row => row.Id == "multiPakSlot2").Value.Should().Be("ROM pack, 2 KB");
            rows.Single(row => row.Id == "multiPakSlot3").Value.Should().EndWith("starts itself");
            rows.Single(row => row.Id == "multiPakSlot2").Devices.Should().Equal("multiPakSlot2");
            rows.Single(row => row.Id == "multiPakSlot3").Devices.Should().Equal("multiPakSlot3");
            HardwareRow diskSlot = rows.Single(row => row.Id == "multiPakSlot4");
            diskSlot.Value.Should().Be("Disk controller, WD1793, Disk Extended Color BASIC 1.0");
            diskSlot.Devices.Should().Equal([.. disk.Drives.Select(drive => drive.Id), "multiPakSlot4"]);
            rows.Single(row => row.Id == "disk").Devices.Should().BeNull("its slot's row lists the drives");
            rows.Single(row => row.Id == "serial").Devices.Should().Equal("serial");

            bus.Write(CocoMultiPak.SelectAddress, 0x23);
            target.Hardware().Single(row => row.Id == "multiPak").Value
                .Should().Be("Switch on slot 2, SCS to slot 4, CTS and CART to slot 3 by software");

            // An empty slot, and the switch's default, slot 4.
            JsonObject sparseSlots = new() { ["slots"] = new JsonArray(null, pack) };
            JsonObject sparseArgs = new() { ["multiPak"] = sparseSlots };
            CocoMultiPak? sparse = CocoDebugTarget.Launch(sparseArgs).Machine.Bus.MultiPak;
            sparse.Should().NotBeNull();
            sparse.Switch.Should().Be(4);
            sparse.Slots.Count(slot => slot is not null).Should().Be(1);
        }
        finally
        {
            File.Delete(pack);
            File.Delete(image);
        }
    }

    /// <summary>
    ///  A malformed <c>multiPak</c>, or one given with an option it replaces, is refused with what is wrong.
    /// </summary>
    /// <param name="json">The launch's arguments.</param>
    /// <param name="message">What the message says.</param>
    [TestMethod]
    [DataRow("""{ "multiPak": [] }""", "*must be an object*")]
    [DataRow("""{ "multiPak": { "switch": 1 } }""", "*needs slots*")]
    [DataRow("""{ "multiPak": { "slots": [], "switch": 5 } }""", "*switch must be 1 to 4*")]
    [DataRow("""{ "multiPak": { "slots": [null, null, null, null, null] } }""", "*four slots*")]
    [DataRow("""{ "multiPak": { "slots": [1] } }""", "*slot 1 must be*")]
    [DataRow("""{ "multiPak": { "slots": ["rs232Pak", "rs232Pak"] } }""", "*one rs232Pak*")]
    [DataRow("""{ "multiPak": { "slots": [] }, "cartridge": "game.ccc" }""", "*cartridge does not go with multiPak*")]
    [DataRow("""{ "multiPak": { "slots": [] }, "rs232Pak": true }""", "*rs232Pak does not go with multiPak*")]
    [DataRow("""{ "multiPak": { "slots": [] }, "disks": ["game.dsk"] }""", "*disks need a disk controller*")]
    public void LaunchOptionRefusesWhatIsWrong(string json, string message)
    {
        JsonObject args = JsonNode.Parse(json)?.AsObject() ?? throw new AssertFailedException("Not an object.");
        FluentActions.Invoking(() => CocoDebugTarget.Launch(args)).Should().Throw<ArgumentException>().WithMessage(message);
    }

    // A CoCo 2 with a Multi-Pak whose slot 2 has a pack that starts itself: LDA #$2A, STA $0400, BRA *.
    private static CocoMachine WithPackInSlot2(int switchSlot)
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        CocoMultiPak multiPak = new(switchSlot);
        multiPak.Fit(2, new CocoCartridge([0x86, 0x2A, 0xB7, 0x04, 0x00, 0x20, 0xFE]));
        machine.Bus.CartridgePort = multiPak;
        machine.Reset();
        return machine;
    }

    // Whether the pack has run: its glyph is at the screen's first byte and the CPU loops in its BRA *, whichever of
    // the branch's cycles it is in.
    private static bool Started(CocoMachine machine) =>
        machine.Bus.Peek(0x0400) == 0x2A && machine.Processor.Registers.PC is >= 0xC005 and <= 0xC007;

    private static void RunSeconds(CocoMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * CocoTiming.ClockHertz));
}
