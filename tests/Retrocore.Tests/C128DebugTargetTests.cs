// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The 128 under the debugger, on the ROMs the host chooses (MAME's <c>c128</c> set, or the SDK's build of the same
///  chips): its launch options, its start-up with the Z80 holding the 8502, the 8502's steps at 2 MHz, the banks and
///  areas the MMU maps, the chips' registers, the keys that type nothing and what the Machine view says.
/// </summary>
[TestClass]
public sealed class C128DebugTargetTests
{
    /// <summary>
    ///  A launch refuses a year or display it does not know, and says what the ROM folder needs when it has none.
    /// </summary>
    [TestMethod]
    public void LaunchRefusesWhatItDoesNotKnow()
    {
        Refuses(new() { ["romYear"] = 1987 }, "romYear must be 1985 or 1986.");
        Refuses(new() { ["video"] = "secam" }, "video must be ntsc or pal.");
        Refuses(new() { ["display"] = "60" }, "display must be 40 or 80.");
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-c128-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            Refuses(
                new() { ["romDirectory"] = empty },
                "318018-04.u33 is missing; romDirectory needs MAME's c128 ROM set.");
        }
        finally
        {
            Directory.Delete(empty);
        }

        DebugMachines.Require("c128").Should().Be(DebugMachines.C128);
    }

    /// <summary>
    ///  At power-on the Z80 holds the bus: the 8502's steps fetch nothing until the Z80 hands it the bus, after which
    ///  it stops at its reset entry, where a launch starts, then at the kernal's START, and boots BASIC 7.0.
    /// </summary>
    [TestMethod]
    public void TheEightyFiveOhTwoStartsWhenTheZ80HandsOver()
    {
        using C128DebugTarget target = new(new C128Machine(C128MachineTests.Roms()));
        target.Machine.Mmu.Z80Enabled.Should().BeTrue();
        target.IsHeld.Should().BeTrue("the Z80 has the bus");
        target.Hardware().Single(row => row.Id == "cpu").Value.Should().Be("The Z80, with the bus");
        target.StepCycle();
        target.LastCycle.IsStalled.Should().BeTrue("the 8502 ran no cycle in the Z80's step");
        target.IsInstructionBoundary.Should().BeFalse("the 8502 has yet to run its reset sequence");

        // The Z80's start-up: no 8502 fetch, until the 8502's first instruction, the BIOS's code at $1100.
        int steps = 0;
        while (!target.IsInstructionBoundary)
        {
            target.StepCycle().Should().BeFalse();
            (++steps).Should().BeLessThan(100_000);
        }

        target.Machine.ProcessorStarted.Should().BeTrue();
        target.ProgramCounter.Should().Be(0x1100u);
        target.IsHeld.Should().BeFalse();
        using (C128DebugTarget launched = Launch([]))
        {
            launched.ProgramCounter.Should().Be(0x1100u);
            launched.IsInstructionBoundary.Should().BeTrue();
        }

        ((IMachineLifecycle)target.Machine).AtResetEntry.Should().BeTrue("the 8502 is at its reset entry");

        // On to the kernal's START, where its reset vector points, as a breakpoint in the kernal stops.
        DebugMemoryBank kernal = target.Banks.Single(bank => bank.Name == "kernal");
        uint start = (uint)((kernal.Peek(0xFFFC) ?? 0) | ((kernal.Peek(0xFFFD) ?? 0) << 8));
        start.Should().Be(KernalStart);
        RunTo(target, start).Should().BeTrue();
        target.ReadArea(start).Should().Be(C128MemoryArea.Kernal);
        kernal.ReadBy(target, (ushort)start).Should().BeTrue();

        target.Boot(3);
        target.ShowsReady.Should().BeTrue();
        Rows(target).Select(row => row.Trim()).Should().Contain("COMMODORE BASIC V7.0 122365 BYTES FREE");
        target.DisplayState(running: false)["columns"]?.GetValue<int>().Should().Be(40);
    }

    /// <summary>
    ///  At 2 MHz each step is one of the 8502's cycles, as the debugger needs to see every opcode fetch; a step that
    ///  ends a 1 MHz cycle runs the other devices' part of it.
    /// </summary>
    [TestMethod]
    public void EachStepIsOneOfTheEightyFiveOhTwosCycles()
    {
        using C128DebugTarget target = Launch([]);
        target.Boot(3);
        C128Machine machine = target.Machine;
        machine.Bus.Write(0xD030, 1);
        machine.Bus.FastClock.Should().BeTrue();
        ulong cycles = machine.Cycles;
        int fetches = 0;
        for (int step = 0; step < 20_000; step++)
        {
            ulong before = machine.Processor.CycleCount;
            if (target.StepCycle()) { fetches++; }
            machine.Processor.CycleCount.Should().Be(before + 1);
        }

        fetches.Should().BeGreaterThan(1000);
        (machine.Cycles - cycles).Should().BeInRange(10_000UL, 19_999UL, "two steps a cycle, but for refresh and I/O");
    }

    /// <summary>
    ///  Each bank reads its own bytes wherever the MMU maps them, and the CPU's view, its areas and the Memory view's
    ///  regions follow the configuration; C64 mode has the 64's map.
    /// </summary>
    [TestMethod]
    public void BanksFollowTheMmu()
    {
        using C128DebugTarget target = Launch([]);
        target.Boot(3);
        C128Bus bus = target.Machine.Bus;
        Dictionary<string, DebugMemoryBank> banks = target.Banks.ToDictionary(bank => bank.Name);
        banks.Keys.Should().Equal(
            "ram0", "ram1", "basic", "kernal", "char", "function", "expansion", "basic64", "kernal64", "vdc", "io",
            "z80");

        // The system configuration, $00: BASIC, the kernal and the I/O over bank 0.
        bus.Write(0xFF00, 0x00);
        target.ReadArea(0x4000).Should().Be(C128MemoryArea.Basic);
        target.ReadArea(0xB000).Should().Be(C128MemoryArea.Basic);
        target.ReadArea(0xD000).Should().Be(C128MemoryArea.Vic);
        target.ReadArea(0xD500).Should().Be(C128MemoryArea.Mmu);
        target.ReadArea(0xD600).Should().Be(C128MemoryArea.Vdc);
        target.ReadArea(0xFF00).Should().Be(C128MemoryArea.Mmu);
        target.WriteArea(0x4000).Should().Be(C128MemoryArea.Ram0, "a write under ROM reaches RAM");
        Region(0x4000).Should().Be("BASIC 7.0 ROM");
        Region(0xB000).Should().Be("Monitor ROM");
        Region(0xC000).Should().Be("Screen editor ROM");
        Region(0xD000).Should().StartWith("I/O");
        Region(0xE000).Should().Be("Kernal ROM");
        banks["basic"].ReadBy(target, 0x4000).Should().BeTrue();
        banks["ram0"].ReadBy(target, 0x4000).Should().BeFalse();
        banks["ram0"].WrittenBy(target, 0x4000).Should().BeTrue();
        banks["ram0"].Poke?.Invoke(0x4000, 0x42).Should().BeTrue();
        banks["ram0"].Peek(0x4000).Should().Be(0x42);
        banks["basic"].Peek(0x4000).Should().Be(target.Peek(0x4000));

        // $3F: all RAM, of bank 0; the ROMs' banks still read their bytes.
        bus.Write(0xFF00, 0x3F);
        target.ReadArea(0x4000).Should().Be(C128MemoryArea.Ram0);
        target.Peek(0x4000).Should().Be(0x42);
        Region(0x8000).Should().Be("RAM bank 0");
        banks["ram0"].ReadBy(target, 0x4000).Should().BeTrue();

        // $7F: all RAM, of bank 1, but for the common RAM the kernal keeps at the bottom.
        bus.Write(0xFF00, 0x7F);
        target.ReadArea(0x4000).Should().Be(C128MemoryArea.Ram1);
        target.ReadArea(0x0200).Should().Be(C128MemoryArea.Ram0, "the bottom 1K is common");
        banks["ram1"].Poke?.Invoke(0x4000, 0x99).Should().BeTrue();
        target.Peek(0x4000).Should().Be(0x99);
        target.CanPoke(0x4000).Should().BeTrue();
        target.Poke(0x4001, 0x77);
        banks["ram1"].Peek(0x4001).Should().Be(0x77);
        banks["ram1"].ReadBy(target, 0x4000).Should().BeTrue();
        banks["ram0"].ReadBy(target, 0x4000).Should().BeFalse();
        Region(0x4000).Should().Be("RAM bank 1");
        target.Hardware().Single(row => row.Id == "memory").Value.Should().StartWith("C128 mode, configuration $7F");

        // In bank 0, with the I/O, page 0 moved to $20: the 8502's $2050 is bank 0's $0050, not its $2050.
        bus.Write(0xFF00, 0x3E);
        bus.Write(0xD507, 0x20);
        target.ReadArea(0x2050).Should().Be(C128MemoryArea.Ram0);
        banks["ram0"].ReadBy(target, 0x2050).Should().BeFalse("bank 0's $2050 is not what the 8502 reads there");
        banks["ram0"].WrittenBy(target, 0x2050).Should().BeFalse();
        bus.Write(0xD507, 0x00);

        // $01: the character ROM at $D000, as the I/O is off; the kernal's ROM above.
        bus.Write(0xFF00, 0x01);
        target.ReadArea(0xD000).Should().Be(C128MemoryArea.CharacterRom);
        target.ReadArea(0xC000).Should().Be(C128MemoryArea.Kernal);
        banks["char"].ReadBy(target, 0xD000).Should().BeTrue();
        banks["ram0"].ReadBy(target, 0xD000).Should().BeFalse();
        banks["ram0"].WrittenBy(target, 0xD000).Should().BeTrue("a write under the character ROM reaches RAM");
        banks["io"].Peek(0xD020).Should().NotBeNull("the I/O bank reads the chips whatever is mapped");

        // C64 mode: the 64's map, without the MMU's registers.
        bus.Write(0xFF00, 0x00);
        bus.Write(0xD505, 0xF1);
        bus.Write(0x01, 0x37);
        target.ReadArea(0xA000).Should().Be(C128MemoryArea.C64Basic);
        target.ReadArea(0xE000).Should().Be(C128MemoryArea.C64Kernal);
        target.ReadArea(0xD500).Should().Be(C128MemoryArea.None);
        target.ReadArea(0x4000).Should().Be(C128MemoryArea.Ram0);
        Region(0xA000).Should().Be("C64 mode's BASIC ROM");
        Region(0xE000).Should().Be("C64 mode's kernal ROM");
        banks["kernal64"].ReadBy(target, 0xE000).Should().BeTrue();
        banks["kernal64"].Peek(0xE000).Should().Be(target.Peek(0xE000));
        bus.Write(0x01, 0x33);
        target.ReadArea(0xD000).Should().Be(C128MemoryArea.CharacterRom);
        banks["char"].Peek(0xD008).Should().Be(target.Peek(0xD008), "the 64's set, as the 8502 reads it");

        // The MMU's banks are the 8502's and the VIC-IIe's, for BASIC and the chips too.
        target.Machine.Mmu.WriteIo(0, 0x40);
        target.Machine.Mmu.WriteIo(6, 0x40);
        bus.Write(0x4000, 0x5A);
        target.ReadArea(0x4000).Should().Be(C128MemoryArea.Ram1);
        bus.Ram[0x14000].Should().Be(0x5A);
        target.BasicPeek(0x4000).Should().Be(0x5A);
        target.BasicPoke(0x4000, 0xA5);
        target.Peek(0x4000).Should().Be(0xA5);
        target.Chips[0].Summary().Should().Contain("bank $1");

        string? Region(ushort address) => DebugRegion.At(target.Regions, address)?.Name;
    }

    /// <summary>
    ///  The Chips scope lists the VIC-IIe, SID and CIAs as the 64's, and the MMU's and VDC's registers, with the
    ///  VDC's RAM as its bank.
    /// </summary>
    [TestMethod]
    public void ChipsShowTheirRegisters()
    {
        using C128DebugTarget target = Launch([]);
        target.Boot(3);
        target.Chips.Select(chip => chip.Name).Should().Equal("VIC-IIe", "SID", "CIA 1", "CIA 2", "MMU", "VDC");

        Dictionary<string, string> mmu = Registers("MMU");
        mmu["$D500 Configuration (CR)"].Should().Be(
            "$00: bank 0, BASIC at $4000, BASIC at $8000, the kernal at $C000, I/O at $D000");

        mmu["$D505 Mode configuration (MCR)"].Should().StartWith("$").And.Contain("8502, C128 mode");
        mmu["$D506 RAM configuration (RCR)"].Should().Contain("common RAM 1K at the bottom");
        mmu["$D50B Version (VR)"].Should().Be("$20");
        target.Chips.Single(chip => chip.Name == "MMU").Summary().Should().Be(
            "C128 mode, the 8502 has the bus, configuration $00");

        // The screen editor sets the VDC up for 80 columns of 25 rows at boot.
        Dictionary<string, string> vdc = Registers("VDC");
        vdc["R1 Horizontal displayed"].Should().Be("$50");
        vdc["R6 Vertical displayed"].Should().Be("$19");
        target.Chips.Single(chip => chip.Name == "VDC").Summary().Should().StartWith("80x25 text");
        DebugChip chip = target.Chips.Single(each => each.Name == "VDC");
        DebugMemoryBank ram = chip.Bank ?? throw new InvalidOperationException("The VDC has no bank.");
        ram.Name.Should().Be("vdc");
        ram.Poke?.Invoke(0x3FFF, 0x5A).Should().BeTrue();
        target.Machine.Vdc.Ram[0x3FFF].Should().Be(0x5A);
        ram.ReadBy(target, 0x3FFF).Should().BeFalse("the 8502 reaches it only through the VDC");

        // The 128's kernal takes its IRQ from the VIC-IIe's raster, not CIA 1's timer as the 64's does.
        Registers("VIC-IIe")["$D01A Interrupt mask (IRQMSK)"].Should().Contain("raster");

        Dictionary<string, string> Registers(string chip) =>
            target.Chips.Single(each => each.Name == chip).Registers()
                .ToDictionary(register => register.Name, register => register.Value);
    }

    /// <summary>
    ///  Above PETSCII, RESTORE, the 128's own keys and the rest are held for a tenth of a second and let go; CAPS LOCK
    ///  and 40/80 DISPLAY lock until pressed again; nothing past them is a key.
    /// </summary>
    [TestMethod]
    public void KeysThatTypeNothingAreHeldBriefly()
    {
        using C128DebugTarget target = Launch([]);
        C128Keyboard keyboard = target.Machine.Bus.Keyboard;
        target.MaximumKey.Should().Be(C128DebugTarget.Key4080);
        target.Key(C128DebugTarget.Key4080 + 1).Should().BeFalse("past the keys the 128 has");
        target.Key(C128DebugTarget.CommodoreShiftKey + 1).Should().BeFalse("no key between");

        target.Key(C128DebugTarget.StopRestoreKey).Should().BeTrue();
        keyboard.Main.IsPressed(CommodoreKey.Stop).Should().BeTrue();
        keyboard.Main.Restore.Should().BeTrue();
        target.RunCycles((target.ClockHertz / 10) + 1);
        keyboard.Main.IsPressed(CommodoreKey.Stop).Should().BeFalse();
        keyboard.Main.Restore.Should().BeFalse();

        target.Key(C128DebugTarget.ExtraKeyBase + (int)C128Key.Help).Should().BeTrue();
        keyboard.IsPressed(C128Key.Help).Should().BeTrue();
        target.RunCycles((target.ClockHertz / 10) + 1);
        keyboard.IsPressed(C128Key.Help).Should().BeFalse();

        target.Key(C128DebugTarget.CapsLockKey).Should().BeTrue();
        keyboard.CapsLock.Should().BeTrue();
        target.RunCycles(target.ClockHertz / 5);
        keyboard.CapsLock.Should().BeTrue("CAPS LOCK stays down");
        target.Key(C128DebugTarget.CapsLockKey).Should().BeTrue();
        keyboard.CapsLock.Should().BeFalse();

        target.Key(C128DebugTarget.Key4080).Should().BeTrue();
        target.Machine.Mmu.Key4080Down.Should().BeTrue();
    }

    /// <summary>
    ///  The launch's <c>video</c> gives the 128 a PAL VIC-IIe, which the kernal finds (<c>PAL_NTSC</c>, <c>$0A03</c>,
    ///  <c>$FF</c> for PAL), and then sets the VDC for 50 pictures a second too; the
    ///  screens leave out the NTSC television.
    /// </summary>
    [TestMethod]
    public void VideoPicksThePalMachine()
    {
        using C128DebugTarget target = Launch(new() { ["video"] = "pal" });
        C128Machine machine = target.Machine;
        machine.Vic.Model.Should().Be(VicIIModel.Mos6569);
        target.VideoSize.Should().Be((384, 272));
        target.MachineState()["standard"]?.GetValue<string>().Should().Be("pal");
        target.Screens.Should().Equal(DebugScreens.WithColor);
        Dictionary<string, string> rows = target.Hardware().ToDictionary(row => row.Id, row => row.Value);
        rows["video"].Should().Be("PAL, the VIC-IIe 8566 and the VDC 8563");
        rows["cpu"].Should().Be("The 8502 at 0.99 MHz");

        target.Boot(3);
        target.ShowsReady.Should().BeTrue();
        machine.Bus.Ram[0x0A03].Should().Be(0xFF);
        long frames = machine.Vdc.Frames;
        target.Boot(1);
        (machine.Vdc.Frames - frames).Should().BeInRange(49, 51);

        using C128DebugTarget ntsc = Launch([]);
        ntsc.MachineState()["standard"]?.GetValue<string>().Should().Be("ntsc");
        ntsc.Boot(3);
        ntsc.Machine.Bus.Ram[0x0A03].Should().Be(0);
    }

    /// <summary>
    ///  The launch's <c>cartridge</c> goes in the expansion port: a 128 cartridge, by its file, starts in C128 mode,
    ///  and any other is a 64's, which starts C64 mode and whose freezer's button Freeze presses. Its
    ///  <c>functionRom</c> goes in the socket inside. The Machine view names them.
    /// </summary>
    [TestMethod]
    public void CartridgeAndFunctionRomComeFromTheLaunch()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-c128-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string file = Path.Join(folder, "counter.bin");
        string freezer = Path.Join(folder, "replay.crt");
        try
        {
            // The 128's header with ID 1, which starts it, and a loop at $800A.
            byte[] own = new byte[0x2000];
            byte[] header = [0x4C, 0x0A, 0x80, 0x4C, 0x0A, 0x80, 0x01, 0x43, 0x42, 0x4D, 0x4C, 0x0A, 0x80];
            header.CopyTo(own, 0);
            File.WriteAllBytes(file, own);
            string image = Path.Join(folder, "counter.crt");
            File.WriteAllBytes(image, C128FunctionRomTests.Crt(hardware: 0, (0, 0x8000, own)));
            (StartFile.Best(image)?.Machine.Id).Should().Be("c128");
            using (C128DebugTarget target = Launch(new() { ["cartridge"] = image, ["cartridgeUltimax"] = true }))
            {
                target.Machine.Bus.FunctionCartridge.Should().NotBeNull("cartridgeUltimax says nothing of a .crt");
            }

            using (C128DebugTarget target = Launch(new() { ["cartridge"] = file }))
            {
                target.Boot(1);
                target.ProgramCounter.Should().BeInRange(0x800A, 0x800C, "the kernal started the cartridge");
                target.Machine.Mmu.C64Mode.Should().BeFalse();
                Row(target, "cartridge").Should().Be("counter.bin");
                Row(target, "functionRom").Should().Be("empty");
                target.Key(CommodoreCartridge.FreezeKey).Should().BeFalse("a 128 cartridge has no freeze button");
            }

            string inside = Path.Join(folder, "inside.rom");
            File.WriteAllBytes(inside, [.. own, .. new byte[0x6000]]);
            using (C128DebugTarget target = Launch(new() { ["functionRom"] = inside }))
            {
                target.Boot(1);
                target.ProgramCounter.Should().BeInRange(0x800A, 0x800C, "the kernal started the function ROM");
                target.Machine.Bus.Ram[0x0AC2].Should().Be(1, "it is the internal low ROM");
                Row(target, "functionRom").Should().Be("inside.rom");
                Row(target, "cartridge").Should().Be("empty");
            }

            // A 64 cartridge: CBM80 at $8004 and a loop at $8009.
            byte[] sixtyFour = new byte[0x2000];
            header = [0x09, 0x80, 0x09, 0x80, 0xC3, 0xC2, 0xCD, 0x38, 0x30, 0x4C, 0x09, 0x80];
            header.CopyTo(sixtyFour, 0);
            File.WriteAllBytes(file, sixtyFour);
            using (C128DebugTarget target = Launch(new() { ["cartridge"] = file }))
            {
                target.Boot(1);
                target.ProgramCounter.Should().BeInRange(0x8009, 0x800B);
                target.Machine.Mmu.C64Mode.Should().BeTrue();
                Row(target, "cartridge").Should().Be("counter.bin, in C64 mode");
            }

            byte[] replay = C64Cartridge.FromImages(
                C64CartridgeType.ActionReplay,
                exrom: false,
                game: false,
                new byte[0x8000],
                romH: null,
                "ACTION REPLAY").ToCrt();

            File.WriteAllBytes(freezer, replay);
            using (C128DebugTarget target = Launch(new() { ["cartridge"] = freezer }))
            {
                Row(target, "cartridge").Should().Be("ACTION REPLAY, Action Replay, which Freeze stops, in C64 mode");
                target.Key(CommodoreCartridge.FreezeKey).Should().BeTrue("an Action Replay has the button");
            }

            Refuses(
                new() { ["cartridge"] = file, ["ramExpansion"] = "1750" },
                "The expansion port takes a cartridge or a ramExpansion, not both.");

            Refuses(new() { ["cartridge"] = new JsonArray(file) }, "cartridge is one file's path on the 128.");
            Refuses(new() { ["cartridgeUltimax"] = true }, "cartridgeUltimax needs a cartridge.");
            Refuses(
                new() { ["functionRom"] = file },
                "functionRom cannot be loaded: A function ROM is 32K; this one is 8192 bytes.");

            File.WriteAllBytes(file, []);
            Refuses(new() { ["functionRom"] = file }, "functionRom cannot be loaded: The file is empty.");
            Refuses(new() { ["cartridge"] = file }, "The cartridge cannot be loaded: *");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static string Row(C128DebugTarget target, string id) => target.Hardware().Single(row => row.Id == id).Value;
    }

    /// <summary>
    ///  The launch's <c>display</c> 80 starts with 40/80 DISPLAY down, so the screen editor starts on the VDC; the
    ///  Machine view names the chips, the processor that has the bus and the ROMs' year.
    /// </summary>
    [TestMethod]
    public void MachineViewDescribesTheMachine()
    {
        using C128DebugTarget target = Launch(new() { ["romYear"] = 1985, ["display"] = "80", ["sound"] = "off" });
        target.Machine.Mmu.Key4080Down.Should().BeTrue();
        Dictionary<string, string> rows = target.Hardware().ToDictionary(row => row.Id, row => row.Value);
        string[] serial = ["cartridge", "functionRom", "ramExpansion", "printer", "userPort", "serial8", "serial9", "serial10", "serial11"];
        rows.Keys.Should().Equal(["video", "cpu", "rom", "memory", "sound", "cassette", .. serial]);
        rows["serial8"].Should().Be("empty");
        rows["cpu"].Should().Be("The 8502 at 1.02 MHz");
        rows["rom"].Should().StartWith("ROMs of 1985: 318018-02, 318019-02, 318020-03, 390059-01, 251913-01");
        rows["sound"].Should().Be("off");
        target.ThreadName.Should().Be("C128 8502");
        target.MachineState()["machine"]?.GetValue<string>().Should().Be("c128");

        target.Boot(3);
        target.Machine.Vdc.ReadTextScreen().Select(row => row.Trim())
            .Should().Contain("COMMODORE BASIC V7.0 122365 BYTES FREE");

        // Off, the same machine describes itself.
        JsonObject off = OffMachine.Describe(new() { ["configuration"] = new JsonObject { ["machine"] = "c128" } });
        (off["hardware"] as JsonArray ?? []).Should().NotBeEmpty();
    }

    /// <summary>
    ///  Through the debugger: a <c>c128</c> launch stops at entry once the 8502 has the bus, and a continue stops at a
    ///  breakpoint on the kernal's START, the done criterion's breakpoint in the kernal.
    /// </summary>
    [TestMethod]
    public void DebuggerStopsInTheKernal()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject { ["machine"] = "c128", ["sound"] = "off", ["stopOnEntry"] = true });
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        ProgramCounter().Should().Be(0x1100u, "the 8502 starts in the code the Z80's BIOS left at $1100");

        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{KernalStart:X4}" })
        });

        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        ProgramCounter().Should().Be(KernalStart);

        uint ProgramCounter()
        {
            JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
            string? pc = (trace["stackFrames"] as JsonArray)?[0]?["instructionPointerReference"]?.GetValue<string>();
            return Convert.ToUInt32(pc, 16);
        }
    }

    /// <summary>
    ///  The Z80 is a thread of its own, which the session steps while it has the bus: its T-states one step each, its
    ///  memory the BIOS ROM at <c>$0000</c> of bank 0, and its instructions counted until it hands the 8502 the bus.
    /// </summary>
    [TestMethod]
    public void TheZ80IsAThreadOfItsOwn()
    {
        using C128DebugTarget target = new(new C128Machine(C128MachineTests.Roms()));
        C128Z80DebugProcessor z80 = target.Z80;
        target.Processors.Should().Equal(target, z80);
        target.ActiveProcessor.Should().BeSameAs(z80);
        z80.ThreadName.Should().Be("C128 Z80");
        z80.OwnsBus.Should().BeTrue();
        z80.IsHeld.Should().BeFalse();
        z80.IsInstructionBoundary.Should().BeTrue("the Z80 starts at zero");
        z80.ProgramCounter.Should().Be(0u);

        // The BIOS is the kernal chip's $D000-$DFFF, and the bank names the Z80's view of it.
        DebugMemoryBank kernal = target.Banks.Single(bank => bank.Name == "kernal");
        DebugMemoryBank bank = target.Banks.Single(bank => bank.Name == "z80");
        bank.Should().BeSameAs(z80.Bank);
        bank.Peek(0).Should().Be(kernal.Peek(0xD000));
        z80.Peek(0).Should().Be(kernal.Peek(0xD000));
        z80.CanPoke(0).Should().BeFalse("the Z80 reads the BIOS ROM there");
        z80.KindAt(0).Should().Be("rom");

        // One T-state a step: the first fetch's first T-state leaves the boundary.
        ulong cycles = z80.OwnCycles;
        z80.StepCycle();
        z80.Stepped.Should().BeTrue();
        z80.OwnCycles.Should().Be(cycles + 1);
        z80.IsInstructionBoundary.Should().BeFalse();

        // Its fetch from the BIOS is a read of the kernal chip's $D000 in the 8502's addresses, for data breakpoints.
        for (int step = 0; step < 4 && z80.OwnLastCycle.Operation != BusOperation.Read; step++) { z80.StepCycle(); }
        z80.OwnLastCycle.Operation.Should().Be(BusOperation.Read);
        z80.OwnLastCycle.Address.Should().Be(0u);
        z80.LastCycle.Address.Should().Be(0xD000u);

        int steps = 0;
        while (target.ActiveProcessor == z80)
        {
            z80.StepCycle();
            (++steps).Should().BeLessThan(200_000);
        }

        z80.Instructions.Should().BeGreaterThan(10, "the BIOS's start-up ran");
        z80.OwnsBus.Should().BeFalse();
        z80.Running.Should().BeFalse();
        z80.IsHeld.Should().BeTrue("the 8502 has the bus");

        // The Z80's memory above the BIOS is RAM it can poke, as the 8502 reads it.
        z80.CanPoke(0x3000).Should().BeTrue();
        z80.Poke(0x3000, 0x5A);
        target.Peek(0x3000).Should().Be(0x5A);
        z80.KindAt(0x3000).Should().Be("ram");
    }

    /// <summary>
    ///  A Z80 program launches on the Z80's thread, which takes the bus from the 8502, and a breakpoint in it stops
    ///  with the Z80's call stack.
    /// </summary>
    [TestMethod]
    public void BreakpointInAZ80ProgramStops()
    {
        string folder = Directory.CreateTempSubdirectory("c128z80").FullName;
        try
        {
            string source = Path.Join(folder, "z80.asm");
            File.WriteAllLines(source,
            [
                ".cpu Z80",
                "Start:",
                "    call Routine",
                "Loop:",
                "    jr Loop",
                "Routine:",
                "    ld a,1",
                "    ret"
            ]);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "c128",
                ["sound"] = "off",
                ["source"] = source,
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            });

            JsonObject set = client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = source },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 7 })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>() ?? false).Should().BeTrue();
            client.Request("configurationDone", []);
            JsonObject entry = client.Event("stopped");
            JsonArray threads = client.Request("threads", [])["threads"] as JsonArray ?? [];
            JsonObject z80 = threads.OfType<JsonObject>().Single(thread => thread.String("name") == "C128 Z80");
            int z80Thread = z80.Int("id") ?? 0;
            entry.String("reason").Should().Be("entry");
            entry.Int("threadId").Should().Be(z80Thread);
            Frames(client, z80Thread)[0].Int("line").Should().Be(3);

            client.Request("continue", new() { ["threadId"] = z80Thread });
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("breakpoint");
            stopped.Int("threadId").Should().Be(z80Thread);
            JsonObject[] frames = Frames(client, z80Thread);
            frames[0].Int("line").Should().Be(7);
            frames.Should().HaveCountGreaterThan(1, "the call to Routine is on the stack");
            frames[1].Int("line").Should().Be(3);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static JsonObject[] Frames(DapTestClient client, int thread) =>
            [.. (client.Request("stackTrace", new() { ["threadId"] = thread })["stackFrames"] as JsonArray ?? [])
                .OfType<JsonObject>()];
    }

    /// <summary>
    ///  A data breakpoint on a bank sees the Z80's accesses where its own map sends them: its read of the BIOS at
    ///  <c>$0005</c> of bank 0 is a read of the kernal chip at <c>$D005</c>, not of the I/O the 8502 has there.
    /// </summary>
    [TestMethod]
    public void DataBreakpointSeesWhereTheZ80Reads()
    {
        string folder = Directory.CreateTempSubdirectory("c128z80").FullName;
        try
        {
            string source = Path.Join(folder, "z80.asm");
            File.WriteAllLines(source, [".cpu Z80", "Start:", "    ld a,[$0005]", "Loop:", "    jr Loop"]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "c128", ["sound"] = "off", ["source"] = source, ["bootSeconds"] = 0, ["stopOnEntry"] = true
            });

            JsonObject watch = client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(
                    new JsonObject { ["dataId"] = "bank:io:D005:1", ["accessType"] = "read" },
                    new JsonObject { ["dataId"] = "bank:kernal:D005:1", ["accessType"] = "read" })
            });

            (watch["breakpoints"] as JsonArray ?? []).Should().AllSatisfy(
                breakpoint => breakpoint?["verified"]?.GetValue<bool>().Should().BeTrue());

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("data breakpoint");
            stopped.String("description").Should().Contain("kernal").And.NotContain("io");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Each ROM's source applies while the MMU maps its chip: BASIC 7.0 and the monitor, the screen editor and the
    ///  kernal in C128 mode for either year's chips, the BIOS on the Z80's thread, and the 64's BASIC and kernal in C64
    ///  mode.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    [TestMethod]
    [DataRow(1985)]
    [DataRow(1986)]
    public void RomSourcesFollowTheChipsMapped(int year)
    {
        using C128DebugTarget target = Launch(new() { ["romYear"] = year });
        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Modules.Select(module => module.Area).Should().Equal(
            C128MemoryArea.Basic,
            C128MemoryArea.Basic,
            C128MemoryArea.Kernal,
            C128MemoryArea.Kernal,
            C128Z80MemoryArea.Bios,
            C128MemoryArea.C64Basic,
            C128MemoryArea.C64Kernal,
            C128MemoryArea.C64Kernal);

        target.Boot(3);
        Source(target, KernalStart).Should().EndWith("Kernal.asm");
        Source(target, 0xC000).Should().EndWith("ScreenEditor.asm");
        target.ReadArea(0x4000).Should().Be(C128MemoryArea.Basic);
        Source(target, 0x4000).Should().Contain("Basic7", "BASIC 7.0 is mapped");
        target.ReadArea(0xB000).Should().Be(C128MemoryArea.Basic);
        Source(target, 0xB000).Should().EndWith("MachineLanguageMonitor.asm");

        // The Z80 reads the BIOS at $0000 of bank 0; the 8502's RAM at $1000 has no source.
        C128Z80DebugProcessor z80 = target.Z80;
        target.Machine.Bus.Write(0xFF00, 0x3E);
        z80.ReadArea(0).Should().Be(C128Z80MemoryArea.Bios);
        Source(z80, 0).Should().EndWith("Z80Bios.asm");
        z80.ReadArea(0x3000).Should().Be(C128Z80MemoryArea.Z80);
        z80.Bank.AreaOf(0).Should().Be(C128Z80MemoryArea.Bios, "the bank's views follow the Z80's map");
        z80.Bank.AreaOf(0x3000).Should().Be(C128Z80MemoryArea.Z80);
        target.Machine.Bus.Write(0xFF00, 0x7E);
        z80.ReadArea(0).Should().Be(C128Z80MemoryArea.Z80, "bank 1's RAM, CP/M's page zero");
        z80.Bank.AreaOf(0).Should().Be(C128Z80MemoryArea.Z80);
        Source(z80, 0).Should().BeNull();
        target.Machine.Bus.Write(0xFF00, 0x3E);
        Source(target, 0x1000).Should().BeNull("bank 0's RAM");

        // C64 mode: the 64's sources, and none of the 128's.
        target.Machine.Bus.Write(0xD505, (byte)(target.Machine.Mmu.ModeLatches | C128Mmu.McrC64));
        target.Machine.Mmu.C64Mode.Should().BeTrue();
        target.ReadArea(0xFF48).Should().Be(C128MemoryArea.C64Kernal);
        Source(target, 0xFF48).Should().Contain("C64", "the 64's kernal");
        target.ReadArea(0xA000).Should().Be(C128MemoryArea.C64Basic);
        Source(target, 0xA000).Should().NotBeNull("the 64's BASIC");
        Source(target, 0xE000).Should().NotBeNull("BASIC goes on in the kernal's half");
        Source(target, 0xC000).Should().BeNull("the 128's screen editor is not mapped in C64 mode");

        string? Source(IDebugMemory memory, uint address) =>
            debug.Position(memory, address)?.Chain[^1].Path;
    }

    /// <summary>
    ///  Through the debug adapter, a breakpoint on BASIC 7.0's source stops where the kernal starts BASIC, and one on
    ///  the 64's kernal's source stops where C64 mode starts it, after a program calls the kernal's C64MODE.
    /// </summary>
    [TestMethod]
    public void BreakpointsInTheRomSourcesStop()
    {
        // Where the sources' lines are, from the same build the session uses.
        SourceLine basicStart;
        SourceLine c64Reset;
        uint c64ResetAddress;
        using (C128DebugTarget sources = Launch([]))
        {
            DebugInfo debug = new();
            sources.AddSdkModules(debug, directory: null);
            sources.Boot(3);
            basicStart = debug.Modules[0].Position(sources, BasicColdStart)?.Chain[0]
                ?? throw new AssertFailedException("No source at BASIC's cold start.");

            C128Bus bus = sources.Machine.Bus;
            int low = bus.PeekRom(C128MemoryArea.C64Kernal, 0xFFFC) ?? 0;
            int high = bus.PeekRom(C128MemoryArea.C64Kernal, 0xFFFD) ?? 0;
            c64ResetAddress = (uint)(low | (high << 8));
            bus.Write(0xD505, (byte)(sources.Machine.Mmu.ModeLatches | C128Mmu.McrC64));
            c64Reset = debug.Modules[^1].Position(sources, c64ResetAddress)?.Chain[0]
                ?? throw new AssertFailedException("No source at the 64's reset.");
        }

        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
            client.Request("launch", new() { ["machine"] = "c128", ["sound"] = "off", ["stopOnEntry"] = true });
            SetBreakpoint(client, basicStart);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            ProgramCounter(client).Should().Be(BasicColdStart);
        }

        string folder = Directory.CreateTempSubdirectory("c128go64").FullName;
        try
        {
            // The system configuration, $00, with the kernal mapped, then its C64MODE through the jump table.
            string source = Path.Join(folder, "go64.asm");
            File.WriteAllLines(source, ["    lda #0", "    sta $FF00", "    jmp $FF4D"]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "c128", ["sound"] = "off", ["source"] = source, ["stopOnEntry"] = true
            });

            SetBreakpoint(client, c64Reset);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            ProgramCounter(client).Should().Be(c64ResetAddress);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static void SetBreakpoint(DapTestClient client, SourceLine line)
        {
            JsonObject set = client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = line.Path },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line.Line })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>() ?? false).Should().BeTrue();
        }

        static uint ProgramCounter(DapTestClient client)
        {
            JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
            string? pc = (trace["stackFrames"] as JsonArray)?[0]?["instructionPointerReference"]?.GetValue<string>();
            return Convert.ToUInt32(pc, 16);
        }
    }

    /// <summary>
    ///  After a reset the Z80 starts the machine from the BIOS ROM, and a breakpoint at a BIOS address in the bank
    ///  <c>z80</c> stops there: the reset's jump at <c>$0005</c> goes to the BIOS's START at <c>$003B</c>.
    /// </summary>
    [TestMethod]
    public void BreakpointInTheBiosStops()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new() { ["machine"] = "c128", ["sound"] = "off", ["stopOnEntry"] = true });
        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "z80:0x003B" })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("retro/reset", []);
        client.Request("continue", new() { ["threadId"] = 1 });
        JsonObject stopped = client.Event("stopped");
        stopped.String("reason").Should().Be("instruction breakpoint");
        JsonArray threads = client.Request("threads", [])["threads"] as JsonArray ?? [];
        JsonObject z80 = threads.OfType<JsonObject>().Single(thread => thread.String("name") == "C128 Z80");
        stopped.Int("threadId").Should().Be(z80.Int("id"));
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = z80.Int("id") ?? 0 });
        string? pc = (trace["stackFrames"] as JsonArray)?[0]?["instructionPointerReference"]?.GetValue<string>();
        pc.Should().EndWith("0x003B", "the reference is in the bank z80");
    }

    // BASIC 7.0's cold start, the jump at the start of its ROM, which the kernal calls once it has set up.
    private const uint BasicColdStart = 0x4000;

    /// <summary>
    ///  The launch's disks go in 1571s, or 1541s as diskModel asks, which the Machine view lists and the hardware
    ///  actions add and remove as the 64's; the Datasette and the drives report their media.
    /// </summary>
    [TestMethod]
    public void LaunchConnectsTheDrives()
    {
        string image = Path.Join(Path.GetTempPath(), $"retrocore-c128-{Guid.NewGuid():N}.d64");
        File.WriteAllBytes(image, new byte[174848]);
        try
        {
            using C128DebugTarget target = Launch(new() { ["sound"] = "off", ["disks"] = new JsonArray(image) });
            target.Machine.Disks.Should().ContainSingle().Which.Should().BeOfType<Cbm1571>();
            target.Cards()?["8"]?.GetValue<string>().Should().Be("1571");
            target.Hardware().Single(row => row.Id == "serial8").Value.Should().Be("1571 disk drive");
            JsonArray disks = target.DeviceState()["media"]?["disks"] as JsonArray ?? [];
            disks.Should().ContainSingle();
            disks[0]?["device"]?.GetValue<string>().Should().Be("disk8");
            disks[0]?["mounted"]?.GetValue<bool>().Should().BeTrue();
            target.DeviceState()["media"]?["cassette"].Should().NotBeNull();
            target.DeviceAction(target.Machine.Cassette, "record", []);
            target.Machine.Cassette.Tape.Should().NotBeNull("RECORD puts a blank tape in");
            target.DeviceAction(target.Machine.Cassette, "stop", []);

            target.HardwareAction("serial9", "add1541", []);
            target.Machine.Disks.Single(unit => unit.Address == 9).Should().BeOfType<Cbm1541>();
            target.Cards()?["9"]?.GetValue<string>().Should().Be("1541");
            target.HardwareAction("serial9", "removeCard", []);
            target.Machine.Disks.Should().ContainSingle();
            target.Invoking(t => t.HardwareAction("serial8", "add1571", [])).Should().Throw<ArgumentException>();

            // Restoring saved cards swaps a drive of another model.
            target.RestoreCards(new() { ["8"] = "1541", ["10"] = "1571" }).Should().BeEmpty();
            target.Cards()?["8"]?.GetValue<string>().Should().Be("1541");
            target.Cards()?["10"]?.GetValue<string>().Should().Be("1571");

            using C128DebugTarget with1541 = Launch(new()
            {
                ["sound"] = "off", ["diskModel"] = "1541", ["diskUnits"] = new JsonArray(8)
            });

            with1541.Machine.Disks.Should().ContainSingle().Which.Should().BeOfType<Cbm1541>();
            FluentActions.Invoking(() => Launch(new() { ["diskModel"] = "1540" })).Should().Throw<ArgumentException>();
        }
        finally
        {
            File.Delete(image);
        }
    }

    /// <summary>
    ///  A <c>.d81</c> brings a 1581, which the hardware actions and saved cards connect too.
    /// </summary>
    [TestMethod]
    public void ADiskOfA1581BringsTheDrive()
    {
        string image = Path.Join(Path.GetTempPath(), $"retrocore-c128-{Guid.NewGuid():N}.d81");
        File.WriteAllBytes(image, new byte[819200]);
        try
        {
            using C128DebugTarget target = Launch(new()
            {
                ["sound"] = "off", ["disks"] = new JsonArray(null, image)
            });

            target.Machine.Disks.Select(unit => unit.Model).Should().Equal("1571", "1581");
            target.HardwareAction("serial11", "add1581", []);
            target.Cards()?["11"]?.GetValue<string>().Should().Be("1581");
            target.RestoreCards(new() { ["8"] = "1581", ["11"] = "empty" }).Should().BeEmpty();
            target.Hardware().Single(row => row.Id == "serial8").Value.Should().Be("1581 disk drive");
        }
        finally
        {
            File.Delete(image);
        }
    }

    /// <summary>
    ///  CP/M boots from its disk in a 1571, and a breakpoint on the Z80's thread at BDOS's entry, <c>$0005</c>, stops
    ///  when CP/M calls BDOS.
    /// </summary>
    [TestMethod]
    public void BreakpointInCpmStops()
    {
        string image = Path.Join(Path.GetTempPath(), $"retrocore-c128-cpm-{Guid.NewGuid():N}.d64");
        File.WriteAllBytes(image, C128CpmTests.Image("cpm.system.622-580745.d64"));
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "c128", ["sound"] = "off", ["disks"] = new JsonArray(image), ["stopOnEntry"] = true
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "z80:0x0005" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");

            // The BIOS ROM is at $0000 of bank 0 while the Z80 starts CP/M; BDOS's entry is the jump in bank 1's page
            // zero.
            for (int stops = 0; ; stops++)
            {
                stops.Should().BeLessThan(20, "CP/M calls BDOS");
                // Booting CP/M is some 40 million cycles, which a loaded test machine can take minutes over.
                client.Request("continue", new() { ["threadId"] = 1 });
                JsonObject stopped = client.Event("stopped", TimeSpan.FromMinutes(3));
                stopped.String("reason").Should().Be("instruction breakpoint");
                JsonArray threads = client.Request("threads", [])["threads"] as JsonArray ?? [];
                JsonObject thread = threads.OfType<JsonObject>().Single(entry => entry.String("name") == "C128 Z80");
                int z80 = thread.Int("id") ?? 0;

                stopped.Int("threadId").Should().Be(z80);
                JsonObject read = client.Request("readMemory", new()
                {
                    ["memoryReference"] = "z80:0x0005", ["count"] = 3
                });

                // The BIOS ROM has a jump at $0005 too, to its own $003B; BDOS's is in bank 1's RAM, higher up.
                byte[] bytes = Convert.FromBase64String(read.String("data") ?? "");
                if (bytes is [0xC3, _, >= 0x10])
                {
                    JsonObject ram = client.Request("readMemory", new()
                    {
                        ["memoryReference"] = "ram1:0x0005", ["count"] = 3
                    });

                    Convert.FromBase64String(ram.String("data") ?? "").Should().Equal(bytes);
                    break;
                }
            }
        }
        finally
        {
            File.Delete(image);
        }
    }

    /// <summary>
    ///  The BASIC thread's addresses come from the SDK's source of BASIC 7.0 for each year's ROMs: statements start at
    ///  XEQCM, and errors stop where NERROR records them, past READY's way through ERROR. Errors read their messages
    ///  from BASIC's ROM by number, and BASIC's variables are read from RAM bank 1, but for the common RAM.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    [TestMethod]
    [DataRow(1985)]
    [DataRow(1986)]
    public void BasicComesFromItsOwnSource(int year)
    {
        using C128DebugTarget target = Launch(new() { ["romYear"] = year, ["sound"] = "off" });
        target.Basic.Should().BeSameAs(BasicDialect.Basic7);
        target.HasBasicSource.Should().BeTrue($"C128/Basic7.asm builds BASIC 7.0 for {year}");
        IReadOnlyDictionary<string, long> symbols = C128SdkModules
            .AssembleBasicSource(C128SdkModules.RomDirectory, year == 1985 ? 2 : 4)
            .SymbolsWithHistoricalNames;

        target.Boot(3);
        target.BasicPagedIn.Should().BeTrue();
        BasicRom rom = target.BasicRom ?? throw new InvalidOperationException("No BASIC ROM.");
        rom.Gone.Should().Be((ushort)symbols["XEQCM"]);
        rom.Error.Should().Be((ushort)(symbols["NERROR"] + 6), "NERROR's STX ERRNUM, past READY's BMI");
        target.InRom((uint)symbols["CHRGET"]).Should().BeTrue("CHRGET is BASIC's, in common RAM");

        SetX(11);
        target.BasicError().Should().Be((11, "?SYNTAX ERROR", false));
        SetX(30);
        target.BasicError().Message.Should().Be("?BREAK ERROR", "BREAK's NUL and shifted space print nothing");
        SetX(41);
        target.BasicError().Message.Should().Be("?FILE READ ERROR", "the last message");

        // Bank 1 above the common RAM, bank 0's below it.
        Span<byte> ram = target.Machine.Bus.Ram;
        ram[0x12000] = 0x5A;
        ram[0x2000] = 0xA5;
        target.BasicPeekBank(1, 0x2000).Should().Be(0x5A);
        target.BasicPeek(0x2000).Should().Be(0xA5);
        ram[0x0300] = 0x33;
        target.BasicPeekBank(1, 0x0300).Should().Be(0x33, "the bottom 1K is common RAM");

        // The prompt, as READYX and STKINI leave it: the kernal's messages on, BITS clear, BASIC's stack empty.
        ram[0x9D] = 0;
        ram[(int)symbols["BITS"]] = 0xFF;
        target.EnterBasicPrompt(rom);
        ram[0x9D].Should().Be(0x80, "READYX turns the kernal's messages on");
        ram[(int)symbols["BITS"]].Should().Be(0);
        (ram[0x7D] | (ram[0x7E] << 8)).Should().Be(0x09FF, "TOS is STKBOT");
        target.ProgramCounter.Should().Be((uint)symbols["MAIN"]);

        void SetX(byte x)
        {
            ProcessorRegisters registers = target.Machine.Processor.Registers;
            registers.X = x;
            target.Machine.Processor.Registers = registers;
        }
    }

    /// <summary>
    ///  After GO64, the BASIC thread follows the 64's BASIC, from the SDK's C64/Basic.asm for C64 mode's kernal: each
    ///  statement starts at GONE, with GOSUB's entry above the 8502's stack pointer, and an error stops where the 64's
    ///  BASIC reports it, with its message from ERRTAB. BASIC 7.0's addresses stay for C128 mode.
    /// </summary>
    [TestMethod]
    public void C64ModeFollowsTheSixtyFoursBasic()
    {
        using C128DebugTarget target = Launch(new() { ["sound"] = "off" });
        IReadOnlyDictionary<string, long> symbols = C64SdkModules
            .AssembleBasic(C64SdkModules.RomDirectory, revision: 3)
            .SymbolsWithHistoricalNames;

        target.Boot(3);
        BasicRom basic7 = target.BasicRom ?? throw new InvalidOperationException("No BASIC 7.0.");
        foreach (char key in "GO64\rY\r") { target.Key(key); }
        for (int tenth = 0; tenth < 100 && !SixtyFourReady(); tenth++) { target.Boot(0.1); }
        SixtyFourReady().Should().BeTrue(string.Join('\n', Rows(target)));
        target.Machine.Mmu.C64Mode.Should().BeTrue(string.Join('\n', Rows(target)));
        target.Basic.Should().BeSameAs(BasicDialect.C64Basic);
        target.HasBasicSource.Should().BeTrue("C64/Basic.asm builds C64 mode's BASIC");
        target.BasicPagedIn.Should().BeTrue();
        BasicRom rom = target.BasicRom ?? throw new InvalidOperationException("No BASIC in C64 mode.");
        rom.Gone.Should().Be((ushort)symbols["GONE"]).And.NotBe(basic7.Gone);
        target.BasicForSize.Should().Be(18);
        target.BasicGosubSize.Should().Be(7);
        target.InRom((uint)symbols["CHRGET"]).Should().BeTrue("the 64's CHRGET, in page zero, is BASIC's");
        target.InRom((uint)symbols["CHRRTS"]).Should().BeTrue();
        target.InRom((uint)symbols["CHRRTS"] + 1).Should().BeFalse();

        // 10 GOSUB 20, 20 PRINT 1/0: line 20 starts inside the GOSUB, then stops on the error.
        foreach (char key in "10 GOSUB 20\r20 PRINT 1/0\rRUN\r") { target.Key(key); }
        RunTo(target, Line20).Should().BeTrue(string.Join('\n', Rows(target)));
        int stack = target.BasicLiveStack;
        target.BasicPeek((ushort)stack).Should().Be((byte)BasicDialect.C64Basic.StackGosubToken, "GOSUB's entry");
        int line = target.BasicPeek((ushort)(stack + 1)) | (target.BasicPeek((ushort)(stack + 2)) << 8);
        line.Should().Be(10, "the GOSUB's line");
        target.BasicTextPointer.Should().BeGreaterThan(0x0801);

        RunTo(target, rom.Error).Should().BeTrue(string.Join('\n', Rows(target)));
        target.BasicError().Should().Be((20, "?DIVISION BY ZERO ERROR", false));
        target.BasicCurrentLine.Should().Be(20);

        // Back at the prompt as the 64's STKINI leaves it.
        target.EnterBasicPrompt(rom);
        target.ProgramCounter.Should().Be((uint)symbols["MAIN"]);
        (target.Machine.Processor.Registers.StackPointer + 0x0101).Should().Be((int)symbols["STKEND"]);
        target.BasicPeek((ushort)(symbols["CURLIN"] + 1)).Should().Be(0xFF, "direct mode");

        bool SixtyFourReady() => Rows(target).Any(row => row.Contains("COMMODORE 64 BASIC V2", StringComparison.Ordinal))
            && Rows(target).Any(row => row.TrimEnd() == "READY.");

        bool Line20(C128DebugTarget machine) => machine.BasicStatementStart((ushort)machine.ProgramCounter)?.Line == 20;
    }

    /// <summary>
    ///  A <c>.prg</c> saved from BASIC's start goes where BASIC's program starts, linked again there, with TEXT_TOP
    ///  after it, and RUN typed; machine code goes at its own address and starts there.
    /// </summary>
    [TestMethod]
    public void PrgLoadsAsBasicLoadsIt()
    {
        using C128DebugTarget target = Launch(new() { ["sound"] = "off" });
        target.Boot(3);

        // 10 POKE 4864,7, with a link that the load puts right.
        byte[] basic = [0x01, 0x1C, 0xFF, 0xFF, 0x0A, 0x00, 0x97, .. "4864,7"u8, 0x00, 0x00, 0x00];
        target.LoadPrg(basic, run: true, entry: null);
        Span<byte> ram = target.Machine.Bus.Ram;
        (ram[0x1C01] | (ram[0x1C02] << 8)).Should().Be(0x1C0D, "the next line's link, after the zero ending this one");
        (ram[0x1210] | (ram[0x1211] << 8)).Should().Be(0x1C0F, "TEXT_TOP is after the program's two zeros");
        target.Boot(2);
        target.Machine.Bus.Ram[0x1300].Should().Be(7, "RUN ran the program");

        // One saved with a graphics screen, from $4001, goes where the program starts now too.
        basic[0] = 0x01;
        basic[1] = 0x40;
        basic[^4] = (byte)'8';
        target.LoadPrg(basic, run: true, entry: null);
        target.Boot(2);
        target.Machine.Bus.Ram[0x1300].Should().Be(8, "RUN ran the program from $1C01");

        target.LoadPrg([0x00, 0x30, 0xEA, 0x60], run: true, entry: null);
        target.ProgramCounter.Should().Be(0x3000u);
        target.Machine.Bus.Ram[0x3001].Should().Be(0x60);
    }

    /// <summary>
    ///  The VDC is the 128's second display: a launch with 80 columns starts the panel on it, its frame carries the
    ///  VDC's text and RGBI picture, and a monitor change reaches it as it does the 40-column screen.
    /// </summary>
    [TestMethod]
    public void TheVdcIsASecondDisplay()
    {
        using C128DebugTarget target = Launch(new() { ["display"] = "80", ["sound"] = "off" });
        target.Displays.Select(display => (display.Id, display.Name)).Should().Equal([("main", "40 columns"), ("vdc", "80 columns")]);
        target.MachineState()["startDisplay"]?.GetValue<string>().Should().Be("vdc");
        ((IDebugTarget)target).StartDisplay.Id.Should().Be("vdc");

        // Before the kernal programs the VDC, whose registers power up as 0, its picture is a blank 80 by 25.
        target.Machine.Vdc.Width.Should().Be(0);
        target.Displays[1].Size.Should().Be((640, 200));
        target.Displays[1].Render().ToArray().Chunk(4).Should().OnlyContain(dot => dot[0] == 0 && dot[1] == 0 && dot[2] == 0);

        target.Boot(3);
        target.Displays[1].ReadTextSurface("visibleText")?.Rows.Select(row => row.Trim())
            .Should().Contain("COMMODORE BASIC V7.0 122365 BYTES FREE");

        JsonObject frame = target.DisplayFrame(running: false);
        JsonObject vdc = frame["displays"]?[1] as JsonObject ?? throw new AssertFailedException("The frame has no second display.");
        vdc["columns"]?.GetValue<int>().Should().Be(80);
        (vdc["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>().Trim())
            .Should().Contain("COMMODORE BASIC V7.0 122365 BYTES FREE");

        vdc["video"]?["width"]?.GetValue<int>().Should().Be(640);
        vdc["video"]?["height"]?.GetValue<int>().Should().Be(200);
        byte[] pixels = Convert.FromBase64String(vdc["video"]?["pixels"]?.GetValue<string>() ?? "");
        pixels.Should().HaveCount(640 * 200 * 4);

        // The editor's light cyan text (RGBI 0111, green, blue and intensity) on black.
        HashSet<(byte, byte, byte)> colours = [];
        for (int i = 0; i < pixels.Length; i += 4)
        {
            colours.Add((pixels[i], pixels[i + 1], pixels[i + 2]));
        }

        colours.Should().BeEquivalentTo([((byte)0, (byte)0, (byte)0), ((byte)0x55, (byte)0xFF, (byte)0xFF)]);

        target.ShowOn(DebugScreens.Green);
        target.ShowOn(DebugScreens.Television);
        target.Displays.Select(static display => display.Monitor).Should().Equal(DebugScreens.Television, DebugScreens.Color);
        target.ShowOn(DebugScreens.Green);
        target.Displays[1].Monitor.Should().Be(DebugScreens.Green);
        target.Displays[1].Render().ToArray().Chunk(4).Where(dot => dot[1] != 0)
            .Should().NotBeEmpty().And.OnlyContain(dot => dot[0] < dot[1], "a green phosphor lights green most");

        using C128DebugTarget forty = Launch(new() { ["sound"] = "off" });
        forty.MachineState()["startDisplay"]?.GetValue<string>().Should().Be("main");
        ((IDebugTarget)forty).StartDisplay.Id.Should().Be("main");
    }

    // The kernal's START, where its reset vector points in both years' kernals.
    private const uint KernalStart = 0xFF3D;

    private static void Refuses(JsonObject args, string message)
    {
        Action launch = () => C128DebugTarget.Launch(args).Dispose();
        launch.Should().Throw<ArgumentException>().WithMessage(message);
    }

    private static C128DebugTarget Launch(JsonObject args) => C128DebugTarget.Launch(args);

    // Steps until the 8502 is at an address between instructions, as a breakpoint there stops.
    private static bool RunTo(C128DebugTarget target, uint address)
    {
        for (int step = 0; step < 1_000_000; step++)
        {
            target.StepCycle();
            if (target.IsInstructionBoundary && target.ProgramCounter == address) { return true; }
        }

        return false;
    }

    // Steps until the 8502 is between instructions where a condition holds, for at most 20 million of its cycles.
    private static bool RunTo(C128DebugTarget target, Func<C128DebugTarget, bool> stop)
    {
        for (int step = 0; step < 20_000_000; step++)
        {
            target.StepCycle();
            if (target.IsInstructionBoundary && stop(target)) { return true; }
        }

        return false;
    }

    private static IEnumerable<string> Rows(C128DebugTarget target) =>
        (target.DisplayState(running: false)["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>() ?? "");
}
