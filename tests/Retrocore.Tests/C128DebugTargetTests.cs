// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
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

        static void Refuses(JsonObject args, string message)
        {
            Action launch = () => C128DebugTarget.Launch(args).Dispose();
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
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
            "ram0", "ram1", "basic", "kernal", "char", "function", "expansion", "basic64", "kernal64", "vdc", "io");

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

        // C64 mode: the 64's map over bank 0, with no MMU.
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
    ///  The launch's <c>display</c> 80 starts with 40/80 DISPLAY down, so the screen editor starts on the VDC; the
    ///  Machine view names the chips, the processor that has the bus and the ROMs' year.
    /// </summary>
    [TestMethod]
    public void MachineViewDescribesTheMachine()
    {
        using C128DebugTarget target = Launch(new() { ["romYear"] = 1985, ["display"] = "80", ["sound"] = "off" });
        target.Machine.Mmu.Key4080Down.Should().BeTrue();
        Dictionary<string, string> rows = target.Hardware().ToDictionary(row => row.Id, row => row.Value);
        rows.Keys.Should().Equal("video", "cpu", "rom", "memory", "sound", "cassette");
        rows["cpu"].Should().Be("The 8502 at 1.02 MHz");
        rows["rom"].Should().StartWith("1985's: BASIC 318018-02 and 318019-02, kernal 318020-03");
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

    // The kernal's START, where its reset vector points in both years' kernals.
    private const uint KernalStart = 0xFF3D;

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

    private static IEnumerable<string> Rows(C128DebugTarget target) =>
        (target.DisplayState(running: false)["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>() ?? "");
}
