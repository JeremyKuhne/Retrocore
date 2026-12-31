// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.S100;
using Retrocore.Machines.Sol;
using System.Runtime.InteropServices;

namespace Retrocore.Tests;

/// <summary>
///  Unit and integration tests for <see cref="SolMachine"/> (Sol-20 and Sol-10), covering wait-state timing, the
///  4-<c>DBIN</c> <c>PHANTOM</c> boot overlay, memory and port decoding, the 1 KB personality module, SOLOS 1.3 and
///  CONSOL execution, video display scanout and contention, on-demand parity, and the capacitive keyboard
///  (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, Table 7-4, §8.3–§8.6; schematics <c>102002</c> and
///  <c>104002</c>).
/// </summary>
[TestClass]
public sealed class SolMachineTests
{
    private const ushort SolosRomAddress = SolBus.PersonalityBase;
    private const int SolosRomSize = SolBus.PersonalitySize;
    private const string DumpHeaderLine = "C000  00 C3 AF C1 C3 C9 C1 C3 E0 C5 C3 03 C6 C3 46 C6";

    private static readonly uint s_pixelOff = 0xFF101010u;

    private static readonly Lazy<AssemblyResult> s_solos = new(AssembleSolos);

    /// <summary>
    ///  Verifies onboard and S-100 RAM <c>NOP</c> state counts, including during the post-reset <c>PHANTOM</c> window
    ///  (§8.5.2 p. VIII-16; schematic <c>102002</c> Sheet 2, <c>U53/U54/U70/U71</c>, p. X-15).
    /// </summary>
    [TestMethod]
    public void WaitStatesNopTimingForPhantomOnboardAndS100Ram()
    {
        SolMachine phantom = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0x01));
        ProcessorExecutionResult phantomNop = phantom.StepInstruction();
        phantomNop.Stop.Should().Be(StepStop.InstructionRetired);
        phantomNop.Cycles.Should().Be(5, "PHANTOM maps $0000 to onboard ROM, adding one wait state");
        phantom.Bus.PhantomReadsRemaining.Should().Be(3);

        ProcessorExecutionResult jump = phantom.StepInstruction();
        jump.Cycles.Should().Be(13, "JMP $0100 fetches three bytes from onboard ROM during PHANTOM");
        phantom.Processor.Registers.PC.Should().Be(0x0100);
        phantom.Bus.IsPhantomActive.Should().BeFalse();

        WriteBytes(phantom, 0x0100, [0x00]);
        ProcessorExecutionResult s100Nop = phantom.StepInstruction();
        s100Nop.Cycles.Should().Be(4, "S-100 RAM executes at full 8080A speed with zero wait states");

        SolMachine onboard = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0xC8));
        onboard.StepInstruction();
        onboard.StepInstruction();
        onboard.Processor.Registers.PC.Should().Be(0xC800);
        onboard.Bus.IsPhantomActive.Should().BeFalse();

        WriteBytes(onboard, 0xC800, [0x00]);
        ProcessorExecutionResult onboardNop = onboard.StepInstruction();
        onboardNop.Cycles.Should().Be(5, "onboard $C000-$CFFF memory asserts MEM SEL for one wait state");
    }

    /// <summary>
    ///  Verifies SOLOS's reset entry sequence <c>NOP; JMP $C1AF</c> (<c>00 C3 AF C1</c>) takes <c>5 + 13 = 18</c>
    ///  states and drops <c>PHANTOM</c> exactly upon reaching <c>$C1AF</c> (§8.5.1–§8.5.2; <c>102002</c> Sheets 1–2).
    /// </summary>
    [TestMethod]
    public void WaitStatesSolosResetJumpTakesEighteenStates()
    {
        SolMachine sol = CreateSol20(MakeRom(0x00, 0xC3, 0xAF, 0xC1));
        sol.Bus.PhantomReadsRemaining.Should().Be(4);

        ProcessorExecutionResult nop = sol.StepInstruction();
        ProcessorExecutionResult jmp = sol.StepInstruction();

        nop.Cycles.Should().Be(5);
        jmp.Cycles.Should().Be(13);
        (nop.Cycles + jmp.Cycles).Should().Be(18);
        sol.Processor.Registers.PC.Should().Be(0xC1AF);
        sol.Bus.PhantomReadsRemaining.Should().Be(0);
        sol.Bus.IsPhantomActive.Should().BeFalse();
    }

    /// <summary>
    ///  Verifies each pass of SOLOS <c>Display::Wait</c> (<c>DCX H; CMP H; JNZ Wait</c> in <c>$C000</c>–<c>$C7FF</c>,
    ///  <c>SolosDisplay.asm</c>) takes <c>6 + 5 + 13 = 24</c> states (19 base + 5 onboard wait states).
    /// </summary>
    [TestMethod]
    public void WaitStatesDisplayWaitLoopPassTakesTwentyFourStates()
    {
        byte[] rom = new byte[SolosRomSize];
        // $C000: NOP; JMP $C010 (consumes all 4 PHANTOM DBIN reads before entering the loop).
        byte[] boot = [0x00, 0xC3, 0x10, 0xC0];
        boot.CopyTo(rom, 0);

        // $C010: LXI H,$0201; XRA A; $C014: DCX H; CMP H; JNZ $C014.
        byte[] loop = [0x21, 0x01, 0x02, 0xAF, 0x2B, 0xBC, 0xC2, 0x14, 0xC0];
        loop.CopyTo(rom, 0x10);

        SolMachine sol = CreateSol20(rom);
        sol.StepInstruction();
        sol.StepInstruction();
        sol.Bus.IsPhantomActive.Should().BeFalse();
        sol.Processor.Registers.PC.Should().Be(0xC010);

        // Run LXI H,$0201 and XRA A.
        sol.StepInstruction();
        sol.StepInstruction();
        sol.Processor.Registers.PC.Should().Be(0xC014);

        ProcessorExecutionResult dcx = sol.StepInstruction();
        ProcessorExecutionResult cmp = sol.StepInstruction();
        ProcessorExecutionResult jnz = sol.StepInstruction();

        dcx.Cycles.Should().Be(6);
        cmp.Cycles.Should().Be(5);
        jnz.Cycles.Should().Be(13);
        (dcx.Cycles + cmp.Cycles + jnz.Cycles).Should().Be(24);
        sol.Processor.Registers.PC.Should().Be(0xC014);
    }

    /// <summary>
    ///  Verifies every <c>IN</c> and <c>OUT</c> cycle inserts one wait state regardless of port address, giving 11
    ///  states from S-100 RAM and 13 states for <c>IN $FE</c> from onboard memory (§8.5.2 p. VIII-16; <c>102002</c>
    ///  Sheet 2, p. X-15).
    /// </summary>
    [TestMethod]
    public void WaitStatesIoCyclesAddOneWaitStateForAllPorts()
    {
        SolMachine sol = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0x01));
        sol.StepInstruction();
        sol.StepInstruction();

        WriteBytes(sol, 0x0100, [0xDB, 0xFE, 0xD3, 0xFE, 0xDB, 0x10, 0xD3, 0x10]);

        sol.StepInstruction().Cycles.Should().Be(11, "IN $FE from S-100 RAM = 10 base + 1 I/O wait");
        sol.StepInstruction().Cycles.Should().Be(11, "OUT $FE from S-100 RAM = 10 base + 1 I/O wait");
        sol.StepInstruction().Cycles.Should().Be(11, "IN $10 (S-100 port) from S-100 RAM = 10 base + 1 I/O wait");
        sol.StepInstruction().Cycles.Should().Be(11, "OUT $10 (S-100 port) from S-100 RAM = 10 base + 1 I/O wait");

        SolMachine onboard = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0xC8));
        onboard.StepInstruction();
        onboard.StepInstruction();
        WriteBytes(onboard, 0xC800, [0xDB, 0xFE]);

        onboard.StepInstruction().Cycles.Should().Be(13, "IN $FE from onboard RAM = 10 base + 2 fetch + 1 I/O wait");
    }

    /// <summary>
    ///  Verifies <c>STA $CC00</c> and <c>LDA $CC00</c> running from S-100 RAM take 14 states (13 base + 1 onboard
    ///  display RAM wait state) (§8.5.2 p. VIII-16).
    /// </summary>
    [TestMethod]
    public void WaitStatesS100CodeAccessingDisplayRamTakesFourteenStates()
    {
        SolMachine sol = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0x01));
        sol.StepInstruction();
        sol.StepInstruction();

        WriteBytes(sol, 0x0100, [0x3E, 0x5A, 0x32, 0x00, 0xCC, 0x3A, 0x00, 0xCC]);

        sol.StepInstruction(); // MVI A,$5A
        sol.StepInstruction().Cycles.Should().Be(14, "STA $CC00 from S-100 RAM adds 1 onboard write wait");
        sol.StepInstruction().Cycles.Should().Be(14, "LDA $CC00 from S-100 RAM adds 1 onboard read wait");
        sol.Processor.Registers.A.Should().Be(0x5A);
    }

    /// <summary>
    ///  Verifies an S-100 card asserting <see cref="IS100Card.Holds"/> stretches a read cycle by the exact held count
    ///  and does not exhaust <see cref="SolMachine.StepInstruction"/>'s 32-cycle budget.
    /// </summary>
    [TestMethod]
    public void WaitStatesS100CardReadyHoldStretchesReadWithoutExhaustingBudget()
    {
        StubS100Card card = new(page: 0xE8, kind: MemoryKind.Rom, value: 0xA7, holdCycles: 5);
        SolMachine sol = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0x01), cards: [card]);
        sol.StepInstruction();
        sol.StepInstruction();

        WriteBytes(sol, 0x0100, [0x3A, 0x00, 0xE8]);
        ProcessorExecutionResult shortHold = sol.StepInstruction(32);

        shortHold.Stop.Should().Be(StepStop.InstructionRetired);
        shortHold.Cycles.Should().Be(18, "LDA $E800 from S-100 RAM (13) + 5 card READY wait states");
        sol.Processor.Registers.A.Should().Be(0xA7);

        StubS100Card longCard = new(page: 0xE8, kind: MemoryKind.Rom, value: 0x3C, holdCycles: 40);
        SolMachine solLong = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0x01), cards: [longCard]);
        solLong.StepInstruction();
        solLong.StepInstruction();

        WriteBytes(solLong, 0x0100, [0x3A, 0x00, 0xE8]);
        ProcessorExecutionResult longHold = solLong.StepInstruction(32);

        longHold.Stop.Should().Be(StepStop.InstructionRetired);
        longHold.Cycles.Should().Be(53, "40 held cycles must not consume the 32-cycle instruction budget");
        solLong.Processor.Registers.A.Should().Be(0x3C);

        // During PHANTOM, a card outside $0000-$0FFF (e.g. $E800) still asserts READY on its 4th DBIN read, while a
        // card at page $00 is masked by PHANTOM.
        StubS100Card phantomHighCard = new(page: 0xE8, kind: MemoryKind.Rom, value: 0x5E, holdCycles: 5);
        StubS100Card phantomPage0Card = new(page: 0x00, kind: MemoryKind.Rom, value: 0x99, holdCycles: 20);
        SolMachine solPhantom = CreateSol20(MakeRom(0x3A, 0x00, 0xE8), cards: [phantomHighCard, phantomPage0Card]);
        ProcessorExecutionResult phantomHold = solPhantom.StepInstruction(32);

        phantomHold.Stop.Should().Be(StepStop.InstructionRetired);
        phantomHold.Cycles.Should().Be(21, "LDA $E800 in PHANTOM ROM (13 + 3 onboard waits) + 5 card READY waits");
        solPhantom.Processor.Registers.A.Should().Be(0x5E);
        solPhantom.Bus.IsPhantomActive.Should().BeFalse();
    }

    /// <summary>
    ///  Verifies the 4-<c>DBIN</c> <c>PHANTOM</c> overlay swaps <c>$0000</c>–<c>$0FFF</c> and
    ///  <c>$C000</c>–<c>$CFFF</c>, <c>Peek</c> does not decrement the counter, and both <c>Read</c> and <c>In</c> do
    ///  (§8.5.1 p. VIII-13; <c>102002</c> Sheet 1, <c>U76</c>/<c>U22</c>, p. X-14).
    /// </summary>
    [TestMethod]
    public void PhantomOverlayMapsFirstFourDbinReadsAndRevertsAfterFourth()
    {
        byte[] rom = MakeRom(0xAA, 0xBB, 0xCC, 0xDD);
        SolMachine sol20 = new(new() { Model = SolModel.Sol20, SenseSwitches = 0xA5 }, new() { Personality = rom });

        sol20.Bus.PhantomReadsRemaining.Should().Be(4);
        sol20.Bus.IsPhantomActive.Should().BeTrue();
        sol20.Bus.Area(0x0000).Should().Be(SolMemoryArea.PersonalityRom);
        sol20.Bus.Area(0x07FF).Should().Be(SolMemoryArea.PersonalityRom);
        sol20.Bus.Area(0x0800).Should().Be(SolMemoryArea.SystemRam);
        sol20.Bus.Area(0x0BFF).Should().Be(SolMemoryArea.SystemRam);
        sol20.Bus.Area(0x0C00).Should().Be(SolMemoryArea.DisplayRam);
        sol20.Bus.Area(0x0FFF).Should().Be(SolMemoryArea.DisplayRam);
        sol20.Bus.Area(0xC000).Should().Be(SolMemoryArea.None);
        sol20.Bus.Area(0xCFFF).Should().Be(SolMemoryArea.None);

        sol20.Bus.Peek(0x0000).Should().Be(0xAA);
        sol20.Bus.Peek(0xC000).Should().Be(0xFF);
        sol20.Bus.PhantomReadsRemaining.Should().Be(4, "Peek must not clock U76");

        // Memory writes and OUT cycles during PHANTOM do not assert DBIN (do not clock U76), route $0800-$0FFF to
        // onboard System/Display RAM without clobbering S-100 RAM, and XOR port ADR14-15 via U22->U23 ($F8-$FF <-> $38-$3F).
        sol20.Bus.Write(0x0800, 0x5A);
        sol20.Bus.Write(0x0C00, 0x33);
        sol20.Bus.Write(0xC800, 0x99);
        sol20.Bus.Out(SolBus.DisplayControlPort, 0x12);
        sol20.Display.ScrollTimerRunning.Should().BeFalse("$FE decodes as $3E while PHANTOM XORs ADR14-15");
        sol20.Bus.Out(0x3E, 0x21);
        sol20.Display.ScrollTimerRunning.Should().BeTrue("$3E XOR $C0 decodes onboard port $FE during PHANTOM");
        sol20.Bus.PhantomReadsRemaining.Should().Be(4, "Write and Out must not clock U76");

        sol20.Bus.Read(0x0000).Should().Be(0xAA);
        sol20.Bus.PhantomReadsRemaining.Should().Be(3);

        // U22->U23 swaps $FF and $3F during PHANTOM: IN $FF floats $FF, while IN $3F reads SenseSwitches ($A5).
        sol20.Bus.PeekPort(SolBus.SenseSwitchPort).Should().Be(0xFF);
        sol20.Bus.PeekPort(0x3F).Should().Be(0xA5);
        sol20.Bus.In(SolBus.SenseSwitchPort).Should().Be(0xFF);
        sol20.Bus.PhantomReadsRemaining.Should().Be(2, "IN cycles also assert DBIN and clock U76");

        sol20.Bus.In(0x3F).Should().Be(0xA5);
        sol20.Bus.PhantomReadsRemaining.Should().Be(1);

        sol20.Bus.Read(0x0001).Should().Be(0xBB);
        sol20.Bus.PhantomReadsRemaining.Should().Be(0);
        sol20.Bus.IsPhantomActive.Should().BeFalse();

        // Verify onboard RAM received the PHANTOM writes while S-100 RAM at $0800/$0C00 remained untouched.
        sol20.Bus.Peek(0xC800).Should().Be(0x5A);
        sol20.Bus.Peek(0xCC00).Should().Be(0x33);
        sol20.Bus.Peek(0x0800).Should().Be(0x00);
        sol20.Bus.Peek(0x0C00).Should().Be(0x00);

        sol20.Bus.Area(0x0000).Should().Be(SolMemoryArea.Ram);
        sol20.Bus.Area(0x0FFF).Should().Be(SolMemoryArea.Ram);
        sol20.Bus.Area(0xC000).Should().Be(SolMemoryArea.PersonalityRom);
        sol20.Bus.Area(0xC800).Should().Be(SolMemoryArea.SystemRam);
        sol20.Bus.Area(0xCC00).Should().Be(SolMemoryArea.DisplayRam);
        sol20.Bus.Peek(0xC000).Should().Be(0xAA);

        SolMachine sol10 = CreateSol10(rom);
        for (int index = 0; index < 4; index++)
        {
            sol10.Bus.Read(0x0000);
        }

        sol10.Bus.Area(0x0000).Should().Be(SolMemoryArea.None);
        sol10.Bus.Area(0x0FFF).Should().Be(SolMemoryArea.None);
        sol10.Bus.Peek(0x0000).Should().Be(0xFF);
        sol10.Bus.Area(0xC000).Should().Be(SolMemoryArea.PersonalityRom);
    }

    /// <summary>
    ///  Verifies Sol-20 S-100 RAM size bounds (<c>0</c>, <c>16</c>, <c>32</c>, <c>48</c> KB) and rejection of
    ///  out-of-range sizes (§8.3.3 p. VIII-12).
    /// </summary>
    /// <param name="ramKilobytes">The configured S-100 RAM size in KB.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(16)]
    [DataRow(32)]
    [DataRow(48)]
    public void MemoryMapSol20ValidRamSizes(int ramKilobytes)
    {
        SolConfiguration config = new() { Model = SolModel.Sol20, RamKilobytes = ramKilobytes };
        SolMachine sol = new(config, new() { Personality = MakeRom(0x00) });
        ExpirePhantom(sol);

        int boundary = ramKilobytes * 1024;
        if (boundary > 0)
        {
            ushort lastRam = (ushort)(boundary - 1);
            sol.Bus.Area(0x0000).Should().Be(SolMemoryArea.Ram);
            sol.Bus.Area(lastRam).Should().Be(SolMemoryArea.Ram);
            sol.Bus.Write(lastRam, 0x5C);
            sol.Bus.Peek(lastRam).Should().Be(0x5C);
        }

        if (boundary < 0xC000)
        {
            ushort firstMissing = (ushort)boundary;
            sol.Bus.Area(firstMissing).Should().Be(SolMemoryArea.None);
            sol.Bus.Peek(firstMissing).Should().Be(0xFF);
            sol.Bus.Write(firstMissing, 0x12);
            sol.Bus.Peek(firstMissing).Should().Be(0xFF);
        }

        sol.Bus.Area(0xD000).Should().Be(SolMemoryArea.None);
        sol.Bus.Peek(0xD000).Should().Be(0xFF);
        sol.Bus.Write(0xFFFF, 0x34);
        sol.Bus.Peek(0xFFFF).Should().Be(0xFF);
    }

    /// <summary>
    ///  Verifies invalid Sol-20 RAM sizes throw <see cref="ArgumentException"/>.
    /// </summary>
    /// <param name="ramKilobytes">The invalid RAM size in KB.</param>
    [TestMethod]
    [DataRow(-1)]
    [DataRow(49)]
    [DataRow(64)]
    public void ConfigurationSol20RejectsOutOfRangeRamSizes(int ramKilobytes)
    {
        SolConfiguration config = new() { Model = SolModel.Sol20, RamKilobytes = ramKilobytes };
        Action create = () => _ = new SolMachine(config, new() { Personality = MakeRom(0x00) });
        create.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Verifies Sol-10 defaults (0 KB S-100 RAM, 0 slots), rejects S-100 RAM or cards, floats
    ///  <c>$0000</c>–<c>$BFFF</c> and <c>$D000</c>–<c>$FFFF</c> high, and keeps onboard System RAM and Display RAM
    ///  writable.
    /// </summary>
    [TestMethod]
    public void ConfigurationSol10HasNoS100SlotsOrRam()
    {
        SolConfiguration config = new() { Model = SolModel.Sol10 };
        config.EffectiveRamKilobytes.Should().Be(0);
        config.SlotCount.Should().Be(0);

        SolMachine sol = new(config, new() { Personality = MakeRom(0x00) });
        ExpirePhantom(sol);

        sol.Bus.Area(0x0000).Should().Be(SolMemoryArea.None);
        sol.Bus.Peek(0x0000).Should().Be(0xFF);
        sol.Bus.Area(0xBFFF).Should().Be(SolMemoryArea.None);
        sol.Bus.Peek(0xBFFF).Should().Be(0xFF);
        sol.Bus.Area(0xD000).Should().Be(SolMemoryArea.None);
        sol.Bus.Peek(0xD000).Should().Be(0xFF);

        sol.Bus.Area(0xC800).Should().Be(SolMemoryArea.SystemRam);
        sol.Bus.Write(0xC800, 0x99);
        sol.Bus.Peek(0xC800).Should().Be(0x99);

        sol.Bus.Area(0xCC00).Should().Be(SolMemoryArea.DisplayRam);
        sol.Bus.Write(0xCC00, 0x41);
        sol.Bus.Peek(0xCC00).Should().Be(0x41);

        Action withRam = () => _ = new SolMachine(
            new() { Model = SolModel.Sol10, RamKilobytes = 16 },
            new() { Personality = MakeRom(0x00) });

        withRam.Should().Throw<ArgumentException>();

        Action withCard = () => _ = new SolMachine(
            new() { Model = SolModel.Sol10 },
            new() { Personality = MakeRom(0x00) },
            cards: [new StubS100Card(0xE8, MemoryKind.Rom, 0x00)]);

        withCard.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Verifies Sol-20 S-100 card validation: up to 5 cards allowed, 6 rejected, overlapping <c>$C000</c>–<c>$CFFF</c>
    ///  rejected, and two cards answering the same page rejected.
    /// </summary>
    [TestMethod]
    public void ConfigurationSol20ValidatesS100CardCountAndPages()
    {
        IS100Card[] fiveCards =
        [
            new StubS100Card(0xD0, MemoryKind.Rom, 0x01),
            new StubS100Card(0xD4, MemoryKind.Rom, 0x02),
            new StubS100Card(0xD8, MemoryKind.Io, 0x03),
            new StubS100Card(0xE0, MemoryKind.Rom, 0x04),
            new StubS100Card(0xE8, MemoryKind.Rom, 0x05),
        ];

        SolMachine sol = CreateSol20(MakeRom(0x00), cards: fiveCards);
        sol.Cards.Count.Should().Be(5);

        IS100Card[] sixCards = [.. fiveCards, new StubS100Card(0xF0, MemoryKind.Rom, 0x06)];
        Action tooMany = () => _ = CreateSol20(MakeRom(0x00), cards: sixCards);
        tooMany.Should().Throw<ArgumentException>();

        Action onboardOverlap = () => _ = CreateSol20(
            MakeRom(0x00),
            cards: [new StubS100Card(0xC8, MemoryKind.Rom, 0x00)]);

        onboardOverlap.Should().Throw<ArgumentException>();

        Action duplicatePage = () => _ = CreateSol20(
            MakeRom(0x00),
            cards:
            [
                new StubS100Card(0xE8, MemoryKind.Rom, 0x01),
                new StubS100Card(0xE8, MemoryKind.Io, 0x02),
            ]);

        duplicatePage.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Verifies a 1 KB personality module (such as a 1,019-byte CONSOL image) sets
    ///  <see cref="SolRoms.IsOneKilobytePersonality"/>, zero-fills trailing socket bytes <c>$C3FB</c>–<c>$C3FF</c>, and
    ///  leaves unpopulated sockets <c>$C400</c>–<c>$C7FF</c> as <see cref="SolMemoryArea.None"/> floating high
    ///  (<c>$FF</c>).
    /// </summary>
    [TestMethod]
    public void MemoryMapOneKilobytePersonalityModuleZeroPadsSocketAndFloatsUpperHalf()
    {
        byte[] image = [.. Enumerable.Range(0, 1019).Select(static i => (byte)((i * 3) + 1))];
        SolRoms roms = new() { Personality = image };
        roms.IsOneKilobytePersonality.Should().BeTrue();

        SolMachine sol = new(new() { Model = SolModel.Sol10 }, roms);
        ExpirePhantom(sol);

        for (int index = 0; index < image.Length; index++)
        {
            sol.Bus.Peek((ushort)(0xC000 + index)).Should().Be(image[index]);
        }

        for (ushort address = 0xC3FB; address <= 0xC3FF; address++)
        {
            sol.Bus.Area(address).Should().Be(SolMemoryArea.PersonalityRom);
            sol.Bus.Peek(address).Should().Be(0x00, "erased MM5204 bytes inside a populated socket read $00");
        }

        for (ushort address = 0xC400; address <= 0xC7FF; address++)
        {
            sol.Bus.Area(address).Should().Be(SolMemoryArea.None);
            sol.Bus.Peek(address).Should().Be(0xFF, "unpopulated upper sockets float high");
        }
    }

    /// <summary>
    ///  Verifies sense switches (<c>$FF</c>), unanswered S-100 ports (<c>$00</c>–<c>$F7</c>), parallel input
    ///  (<c>$FD</c>), and system status (<c>$FA</c>) bits 0 (<c>KDR</c>) and 5 (Table 8-1, p. VIII-20).
    /// </summary>
    [TestMethod]
    public void PortsSenseSwitchesUnansweredPortsAndSystemStatus()
    {
        SolMachine sol = new(new() { SenseSwitches = 0xA5 }, new() { Personality = MakeRom(0x00) });
        ExpirePhantom(sol);

        sol.Bus.PeekPort(SolBus.SerialStatusPort).Should().Be(0xA3);
        sol.Bus.PeekPort(SolBus.SerialDataPort).Should().Be(0x00);
        sol.Bus.PeekPort(SolBus.TapeDataPort).Should().Be(0x00);
        sol.Bus.PeekPort(SolBus.SenseSwitchPort).Should().Be(0xA5);
        sol.Bus.PeekPort(SolBus.ParallelDataPort).Should().Be(0xFF);
        sol.Bus.PeekPort(0x10).Should().Be(0xFF);
        sol.Bus.PeekPort(0xF7).Should().Be(0xFF);

        byte idleStatus = sol.Bus.PeekPort(SolBus.SystemStatusPort);
        (idleStatus & 0x20).Should().NotBe(0, "bit 5 floats high");
        (idleStatus & 0x01).Should().Be(1, "KDR is active-low: 1 when idle");

        sol.Keyboard.Type('X').Should().BeTrue();
        byte readyStatus = sol.Bus.PeekPort(SolBus.SystemStatusPort);
        (readyStatus & 0x20).Should().NotBe(0);
        (readyStatus & 0x01).Should().Be(0, "KDR is active-low: 0 when a key is ready");
    }

    /// <summary>
    ///  Verifies warm <see cref="SolMachine.Reset"/> rearms <c>PHANTOM</c>, resets <c>PC</c> to <c>0</c>, and clears
    ///  control latches and the scroll timer while preserving S-100 RAM, System RAM, and Display RAM.
    /// </summary>
    [TestMethod]
    public void ResetRearmsPhantomClearsLatchesAndPreservesAllRam()
    {
        SolMachine sol = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0x01));
        sol.StepInstruction();
        sol.StepInstruction();
        sol.Bus.IsPhantomActive.Should().BeFalse();

        sol.Bus.Write(0x0200, 0x11);
        sol.Bus.Write(0xC850, 0x22);
        sol.Bus.Write(0xCC50, 0x33);
        sol.Bus.Out(SolBus.SerialStatusPort, 0x55);
        sol.Bus.Out(SolBus.SystemStatusPort, 0xC0);
        sol.Bus.Out(SolBus.ParallelDataPort, 0x77);
        sol.Bus.Out(SolBus.DisplayControlPort, 0x12);
        sol.Display.ScrollTimerRunning.Should().BeTrue();

        sol.Reset();

        sol.Bus.PhantomReadsRemaining.Should().Be(4);
        sol.Bus.IsPhantomActive.Should().BeTrue();
        sol.Processor.Registers.PC.Should().Be(0);
        sol.Bus.SerialControl.Should().Be(0);
        sol.Bus.TapeControl.Should().Be(0);
        sol.Bus.ParallelOutput.Should().Be(0);
        sol.Display.ScrollTimerRunning.Should().BeFalse();

        sol.Bus.Peek(0x0850).Should().Be(0x22, "System RAM is mapped at $0800-$0BFF during PHANTOM");
        sol.Bus.Peek(0x0C50).Should().Be(0x33, "Display RAM is mapped at $0C00-$0FFF during PHANTOM");

        ExpirePhantom(sol);
        ((IMachineLifecycle)sol).AtResetEntry.Should().BeTrue("AtResetEntry depends on PC == 0 at an instruction boundary");
        ((IMachine)sol).QueueKey(0xFE);
        sol.Keyboard.KeyReady.Should().BeFalse("unsendable key codes outside CanTypeCode must be ignored");
        sol.Bus.Peek(0x0200).Should().Be(0x11);
        sol.Bus.Peek(0xC850).Should().Be(0x22);
        sol.Bus.Peek(0xCC50).Should().Be(0x33);
    }

    /// <summary>
    ///  Boots SOLOS 1.3 from power-on on a 48 KB Sol-20 and executes <c>DUMP</c>, <c>ENTR</c>, and <c>EXEC</c> in
    ///  S-100 RAM (Phase 1 Done Gate).
    /// </summary>
    [TestMethod]
    public void SolosSol20BootsAndRunsDumpEnterAndExec()
    {
        SolMachine sol = new(new() { Model = SolModel.Sol20, RamKilobytes = 48 }, GetSolosRoms());
        RunUntilRow(sol, static text => text == ">", maxCycles: 500_000);

        TypeString(sol, "DUMP C000 C00F\r");
        RunUntilPromptAfter(sol, DumpHeaderLine, maxCycles: 1_000_000);

        TypeString(sol, "ENTR 0100\r3E 5A 32 00 02 C9 /\r");
        RunUntilPromptAfter(sol, ":3E 5A 32 00 02 C9 /", maxCycles: 2_000_000);

        TypeString(sol, "EXEC 0100\r");
        RunUntilPromptAfter(sol, ">EXEC 0100", maxCycles: 1_000_000);

        sol.Bus.Peek(0x0200).Should().Be(0x5A);
    }

    /// <summary>
    ///  Boots SOLOS 1.3 from power-on on a Sol-10 (0 KB S-100 RAM, onboard 1 KB System RAM only) and executes
    ///  <c>DUMP</c>, <c>ENTR</c>, and <c>EXEC</c> inside <c>$C800</c>–<c>$CBFF</c> (Phase 1 Done Gate).
    /// </summary>
    [TestMethod]
    public void SolosSol10BootsAndRunsDumpEnterAndExecInSystemRam()
    {
        SolMachine sol = new(new() { Model = SolModel.Sol10 }, GetSolosRoms());
        RunUntilRow(sol, static text => text == ">", maxCycles: 500_000);

        TypeString(sol, "DUMP C000 C00F\r");
        RunUntilPromptAfter(sol, DumpHeaderLine, maxCycles: 1_000_000);

        TypeString(sol, "ENTR CA00\r3E A5 32 10 CA C9 /\r");
        RunUntilPromptAfter(sol, ":3E A5 32 10 CA C9 /", maxCycles: 2_000_000);

        TypeString(sol, "EXEC CA00\r");
        RunUntilPromptAfter(sol, ">EXEC CA00", maxCycles: 1_000_000);

        sol.Bus.Peek(0xCA10).Should().Be(0xA5);
    }

    /// <summary>
    ///  When <c>RETROCORE_SOL_ROMS</c> contains <c>consol.bin</c>, boots CONSOL on a Sol-10, exits <c>TERM</c> mode
    ///  with <c>MODE SELECT</c>, and runs <c>DU</c>, <c>EN</c>, and <c>EX</c> in onboard System RAM.
    /// </summary>
    [TestMethod]
    public void ConsolDumpSol10BootsAndRunsCommands()
    {
        string path = GetOptionalRomPath("consol.bin");
        byte[] consol = File.ReadAllBytes(path);
        SolRoms roms = new() { Personality = consol };
        roms.IsOneKilobytePersonality.Should().BeTrue();

        SolMachine sol = new(new() { Model = SolModel.Sol10 }, roms);
        // Allow CONSOL to finish clearing the screen and enter TERM mode before pressing MODE SELECT.
        sol.Run(200_000);

        sol.Keyboard.Press(SolKey.ModeSelect).Should().BeTrue();
        sol.Keyboard.Release(SolKey.ModeSelect);
        RunUntilRow(sol, static text => text == ">", maxCycles: 1_000_000);

        string expectedBytes = string.Join(' ', consol.Take(16).Select(static value => $"{value:X2}"));
        TypeString(sol, "DU C000 C00F\r");
        RunUntilRow(
            sol,
            text => text.StartsWith("C000", StringComparison.Ordinal)
                && text.Contains(expectedBytes, StringComparison.Ordinal),
            maxCycles: 1_000_000);

        TypeString(sol, "EN CA00\r3E 42 32 10 CA C9 /\r");
        RunUntilPromptAfter(sol, "3E 42 32 10 CA C9 /", maxCycles: 2_000_000);

        TypeString(sol, "EX CA00\r");
        RunUntilPromptAfter(sol, "EX CA00", maxCycles: 1_000_000);

        sol.Bus.Peek(0xCA10).Should().Be(0x42);
    }

    /// <summary>
    ///  When <c>RETROCORE_SOL_ROMS</c> contains <c>bootload.bin</c> and <c>dpmon.bin</c>, verifies both 2 KB-class
    ///  personality modules boot cleanly and partial 2 KB dumps (<c>dpmon.bin</c>, 2,016 bytes) zero-pad erased
    ///  <c>MM5204</c> trailing bytes (<c>$C7E0</c>–<c>$C7FF</c>).
    /// </summary>
    [TestMethod]
    public void BootloadAndDpmonDumpsBootAndZeroPadUnusedSocketBytes()
    {
        byte[] bootload = File.ReadAllBytes(GetOptionalRomPath("bootload.bin"));
        byte[] dpmon = File.ReadAllBytes(GetOptionalRomPath("dpmon.bin"));

        SolMachine bootSol = CreateSol20(bootload);
        RunUntilRow(bootSol, static text => text == ">", maxCycles: 2_000_000);
        bootSol.Bus.Area(0xC7FF).Should().Be(SolMemoryArea.PersonalityRom);

        SolRoms dpmonRoms = new() { Personality = dpmon };
        dpmonRoms.IsOneKilobytePersonality.Should().BeFalse();
        SolMachine dpmonSol = CreateSol20(dpmon);
        dpmonSol.Run(250_000);
        dpmonSol.Bus.Area(0xC7FF).Should().Be(SolMemoryArea.PersonalityRom);
        for (ushort address = (ushort)(0xC000 + dpmon.Length); address <= 0xC7FF; address++)
        {
            dpmonSol.Bus.Peek(address).Should().Be(0x00, "erased MM5204 trailing bytes in populated socket read $00");
        }
    }

    /// <summary>
    ///  Verifies CPU reads and writes to <c>$CC00</c> during active scanout blank the exact <c>[T1, T1 + 28)</c>
    ///  dot window via <c>MEM GO</c> when <see cref="SolDisplay.ShowContention"/> is <see langword="true"/>, while
    ///  late-left-blanking accesses (<c>dots &lt; 117</c>) blank no columns and right-edge accesses blank the trailing
    ///  columns (§8.5.4 pp. VIII-28..29; <c>102002</c> Sheet 4, <c>U75</c>, p. X-17).
    /// </summary>
    /// <param name="isWrite">
    ///  <see langword="true"/> to contend via <c>STA $CC00</c>, <see langword="false"/> via <c>LDA $CC00</c>.
    /// </param>
    /// <param name="showContention">Whether contention blanking is enabled.</param>
    [TestMethod]
    [DataRow(true, true)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    public void DisplayMemGoContentionBlanksOnlyContendedScanlineCells(bool isWrite, bool showContention)
    {
        SolMachine sol = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0x01));
        sol.Display.ShowContention = showContention;
        sol.StepInstruction();
        sol.StepInstruction();

        // Fill rows 0 and 1 with '#' (0x23): glyph rows dy=4 and dy=6 are 0xFE (dx=0..6 lit), so scanlines 4, 6,
        // and 17 (row 1, dy=4) all have dx=1 lit across every column.
        for (int cell = 0; cell < 2 * SolTiming.ActiveColumns; cell++)
        {
            sol.Display.PokeRam(cell, (byte)'#');
        }

        // Complete frame 0 so _completedFrame contains uncontended '#' glyphs.
        RunToFrame(sol, 1);

        // 1. Mid-scanline 4 (dy = 4): position inside active scanout so M4's 28-dot [T1, T1 + 28) window overlaps
        // active columns. Both LDA $CC00 and STA $CC00 run 10 S-100 states (70 dots) before M4 T1.
        int activeStartDot = SolTiming.FirstActiveColumn * SolTiming.DotsPerCharacter;
        int scan4Target = (4 * SolTiming.DotsPerLine) + activeStartDot + 18;
        WriteBytes(sol, sol.Processor.Registers.PC, new byte[128]);
        while (sol.Display.DotInFrame < scan4Target)
        {
            sol.StepInstruction();
        }

        if (isWrite)
        {
            WriteBytes(sol, sol.Processor.Registers.PC, [0x3E, (byte)'#']); // MVI A,'#' first so STA starts cleanly
            sol.StepInstruction();
        }

        int scan4M4Start = (sol.Display.DotInFrame - (4 * SolTiming.DotsPerLine)) + 70;
        WriteBytes(sol, sol.Processor.Registers.PC, isWrite ? [0x32, 0x00, 0xCC] : [0x3A, 0x00, 0xCC]);
        sol.StepInstruction();

        // 2. Late left-blanking on scanline 6 (dy = 6): align M4 [T1, T1 + 28) into dots [69..89] so it ends at
        // dots [97..117] <= 117 (0 active columns blanked; a +21-dot T3 shift would cross dot 117 and blank column 0).
        int scan6Base = 6 * SolTiming.DotsPerLine;
        int scan6Target = scan6Base + 34 - 70;
        WriteBytes(sol, sol.Processor.Registers.PC, new byte[256]);
        while (sol.Display.DotInFrame < scan6Target)
        {
            sol.StepInstruction();
        }

        int scan6Prelim = (sol.Display.DotInFrame - scan6Base) + 70;
        // INX H (35 dots) or NOP (28 dots) to align M4 T1 into [69..89].
        WriteBytes(sol, sol.Processor.Registers.PC, [scan6Prelim < 41 ? (byte)0x23 : (byte)0x00]);
        sol.StepInstruction();

        int scan6M4Start = (sol.Display.DotInFrame - scan6Base) + 70;
        WriteBytes(sol, sol.Processor.Registers.PC, [0x3A, 0x00, 0xCC]);
        sol.StepInstruction();

        // 3. Right-active-edge on scanline 17 (row 1, dy = 4): align M4 [T1, T1 + 28) into dots [664..684] so it
        // overlaps column 63 (LOAD CLOCK at dot 684; a +21-dot T3 shift would push M4 start >= 685 and blank 0 columns).
        int scan17Base = 17 * SolTiming.DotsPerLine;
        int scan17Target = scan17Base + 629 - 70;
        WriteBytes(sol, sol.Processor.Registers.PC, new byte[2048]);
        while (sol.Display.DotInFrame < scan17Target)
        {
            sol.StepInstruction();
        }

        int scan17Prelim = (sol.Display.DotInFrame - scan17Base) + 70;
        // INX H (35 dots) or NOP (28 dots) to align M4 T1 into [664..684].
        WriteBytes(sol, sol.Processor.Registers.PC, [scan17Prelim < 636 ? (byte)0x23 : (byte)0x00]);
        sol.StepInstruction();

        int scan17M4Start = (sol.Display.DotInFrame - scan17Base) + 70;
        WriteBytes(sol, sol.Processor.Registers.PC, [0x3A, 0x00, 0xCC]);
        sol.StepInstruction();

        // Finish frame 1 so the contended working frame becomes _completedFrame.
        RunToFrame(sol, 2);

        byte[] frame = new byte[sol.Display.Width * sol.Display.Height * 4];
        sol.Display.Render(frame, scanned: true);
        Span<uint> pixels = MemoryMarshal.Cast<byte, uint>(frame);

        scan6M4Start.Should().BeInRange(69, 89, "late left-blanking access ends at <= dot 117");
        scan17M4Start.Should().BeInRange(664, 684, "right-edge access overlaps column 63 at dot 684");

        const int MemGoDots = 4 * SolTiming.DotsPerCpuCycle;
        int blankedOnScan4 = 0;
        int blankedOnScan6 = 0;
        int blankedOnScan17 = 0;
        for (int column = 0; column < SolTiming.ActiveColumns; column++)
        {
            int loadDot = (SolTiming.FirstActiveColumn + column) * SolTiming.DotsPerCharacter;
            int x = (column * SolTiming.DotsPerCharacter) + 1; // dx=1 is lit in '#' on dy=4 and dy=6

            bool expected4 = showContention && loadDot >= scan4M4Start && loadDot < (scan4M4Start + MemGoDots);
            bool actualBlank4 = pixels[(4 * SolTiming.ActiveWidth) + x] == s_pixelOff;
            actualBlank4.Should().Be(expected4, $"scanline 4 column {column} (dot {loadDot})");
            if (actualBlank4) { blankedOnScan4++; }

            bool actualBlank6 = pixels[(6 * SolTiming.ActiveWidth) + x] == s_pixelOff;
            actualBlank6.Should().BeFalse($"scanline 6 column {column} must not blank during left blanking");
            if (actualBlank6) { blankedOnScan6++; }

            bool expected17 = showContention && loadDot >= scan17M4Start && loadDot < (scan17M4Start + MemGoDots);
            bool actualBlank17 = pixels[(17 * SolTiming.ActiveWidth) + x] == s_pixelOff;
            actualBlank17.Should().Be(expected17, $"scanline 17 column {column} (dot {loadDot})");
            if (actualBlank17) { blankedOnScan17++; }
        }

        if (showContention)
        {
            blankedOnScan4.Should().BeInRange(3, 4);
            blankedOnScan6.Should().Be(0);
            blankedOnScan17.Should().BeGreaterThan(0);
        }
        else
        {
            blankedOnScan4.Should().Be(0);
            blankedOnScan6.Should().Be(0);
            blankedOnScan17.Should().Be(0);
        }
    }

    /// <summary>
    ///  Verifies on-demand display parity (<c>docs/OnDemandDevices.md</c>): rendering and reading <c>Status</c> every
    ///  single cycle matches running in uneven multi-thousand-cycle bursts across more than two full video frames.
    /// </summary>
    [TestMethod]
    public void DisplayOnDemandBurstMatchesCycleByCycleScanoutAndStatus()
    {
        byte[] rom = MakeRom(0x00, 0xC3, 0x00, 0x01);
        byte[] program =
        [
            0x21, 0x00, 0xCC,       // $0100: LXI H,$CC00
            0x11, 0x00, 0x20,       // $0103: LXI D,$2000
            0x0E, 0x00,             // $0106: MVI C,$00
            0x79,                   // $0108: MOV A,C
            0xE6, 0x37,             // $0109: ANI $37 (FirstDisplayedRow 0..3, TopRow 0..7)
            0xD3, 0xFE,             // $010B: OUT $FE
            0x3E, 0x41,             // $010D: MVI A,'A'
            0x81,                   // $010F: ADD C
            0xE6, 0x3F,             // $0110: ANI $3F
            0xC6, 0x20,             // $0112: ADI $20
            0x77,                   // $0114: MOV M,A (write display RAM)
            0x7E,                   // $0115: MOV A,M (read display RAM)
            0xDB, 0xFE,             // $0116: IN $FE
            0x12,                   // $0118: STAX D
            0x13,                   // $0119: INX D
            0x23,                   // $011A: INX H
            0x7C,                   // $011B: MOV A,H
            0xE6, 0x03,             // $011C: ANI $03
            0xF6, 0xCC,             // $011E: ORI $CC
            0x67,                   // $0120: MOV H,A
            0x0C,                   // $0121: INR C
            0x06, 0x18,             // $0122: MVI B,$18
            0x05,                   // $0124: DCR B
            0xC2, 0x24, 0x01,       // $0125: JNZ $0124
            0xC3, 0x08, 0x01,       // $0128: JMP $0108
        ];

        SolMachine reference = CreateSol20(rom);
        SolMachine batched = CreateSol20(rom);

        reference.StepInstruction();
        reference.StepInstruction();
        batched.StepInstruction();
        batched.StepInstruction();

        WriteBytes(reference, 0x0100, program);
        WriteBytes(batched, 0x0100, program);

        int totalCycles = (2 * SolTiming.CyclesPerFrame) + 12_000;
        byte[] frameA = new byte[reference.Display.Width * reference.Display.Height * 4];
        byte[] frameB = new byte[batched.Display.Width * batched.Display.Height * 4];

        for (int cycle = 0; cycle < totalCycles; cycle++)
        {
            reference.StepCycle();
            (reference.Display.Status & 0xFC).Should().Be(0xFC);
            reference.Display.Render(frameA, scanned: true);
        }

        int[] bursts = [137, 1999, 5003, 4100, 17, 6211, 4097, 89, 4096, 3331];
        int remaining = totalCycles;
        int burstIndex = 0;
        while (remaining > 0)
        {
            int count = Math.Min(remaining, bursts[burstIndex % bursts.Length]);
            batched.Run((ulong)count);
            remaining -= count;
            burstIndex++;
        }

        batched.Display.Render(frameB, scanned: true);

        batched.Display.TotalDots.Should().Be(reference.Display.TotalDots);
        frameB.Should().Equal(frameA, "on-demand burst scanout must match cycle-by-cycle scanout byte for byte");

        bool sawScanAdvZero = false;
        bool sawScanAdvOne = false;
        for (ushort address = 0x2000; address <= 0x20FF; address++)
        {
            byte valueA = reference.Bus.Peek(address);
            byte valueB = batched.Bus.Peek(address);
            valueB.Should().Be(valueA, $"IN $FE trace at ${address:X4} must match");

            if (address < 0x2080)
            {
                sawScanAdvZero |= (valueA & 0x02) == 0;
                sawScanAdvOne |= (valueA & 0x02) != 0;
            }
        }

        sawScanAdvZero.Should().BeTrue("trace must sample inside active scan");
        sawScanAdvOne.Should().BeTrue("trace must sample inside horizontal scan-advance interval");
    }

    /// <summary>
    ///  Verifies <c>KDR</c> active-low status, <c>PeekPort($FC)</c> leaving <c>KeyReady</c> set, <c>IN $FC</c>
    ///  clearing it, and the 2,048-cycle delivery gap between queued typed bytes.
    /// </summary>
    [TestMethod]
    public void KeyboardKdrStatusPeekAndQueuedDeliveryGap()
    {
        SolMachine sol = CreateSol20(MakeRom(0x00));
        ExpirePhantom(sol);

        sol.Keyboard.Type('A').Should().BeTrue();
        sol.Keyboard.Type('B').Should().BeTrue();
        sol.Keyboard.KeyReady.Should().BeTrue();
        (sol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x01).Should().Be(0);

        sol.Bus.PeekPort(SolBus.KeyboardDataPort).Should().Be((byte)'A');
        sol.Keyboard.KeyReady.Should().BeTrue("PeekPort must not clear KeyReady");

        sol.Bus.In(SolBus.KeyboardDataPort).Should().Be((byte)'A');
        sol.Keyboard.KeyReady.Should().BeFalse();
        (sol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x01).Should().Be(1);

        sol.Run(2047);
        sol.Keyboard.KeyReady.Should().BeFalse("inter-key gap is 2,048 cycles");

        sol.Run(1);
        sol.Keyboard.KeyReady.Should().BeTrue();
        sol.Bus.PeekPort(SolBus.KeyboardDataPort).Should().Be((byte)'B');
    }

    /// <summary>
    ///  Verifies holding <c>REPEAT</c> auto-repeats a held character key every
    ///  <see cref="SolTiming.RepeatIntervalCycles"/> cycles until released.
    /// </summary>
    [TestMethod]
    public void KeyboardRepeatAutoRepeatsHeldKeyUntilReleased()
    {
        SolMachine sol = CreateSol20(MakeRom(0x00));
        ExpirePhantom(sol);

        sol.Keyboard.Press(SolKey.A).Should().BeTrue();
        sol.Keyboard.Press(SolKey.Repeat).Should().BeTrue();
        sol.Bus.In(SolBus.KeyboardDataPort).Should().Be((byte)'a');
        sol.Keyboard.KeyReady.Should().BeFalse();

        sol.Run(SolTiming.RepeatIntervalCycles - 1);
        sol.Keyboard.KeyReady.Should().BeFalse();

        sol.Run(1);
        sol.Keyboard.KeyReady.Should().BeTrue();
        sol.Bus.In(SolBus.KeyboardDataPort).Should().Be((byte)'a');

        sol.Keyboard.Release(SolKey.A);
        sol.Run(SolTiming.RepeatIntervalCycles + 10);
        sol.Keyboard.KeyReady.Should().BeFalse("releasing the key stops auto-repeat");
    }

    /// <summary>
    ///  Verifies pressing <c>UPPER CASE</c> and <c>REPEAT</c> in either order triggers <see cref="SolMachine.Reset"/>
    ///  (<c>KBD RESTART*</c> -> <c>POC*</c>), toggling <c>U15</c> on the <c>UPPER CASE</c> positive edge while
    ///  preserving keyboard board latches and physically held keys (<c>104002</c> <c>U15</c>/<c>U27</c>, §8.6.2
    ///  pp. VIII-44..45).
    /// </summary>
    /// <param name="upperCaseFirst">Whether <c>UPPER CASE</c> is pressed before <c>REPEAT</c>.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void KeyboardUpperCaseAndRepeatChordRestartsMachine(bool upperCaseFirst)
    {
        SolMachine sol = CreateSol20(MakeRom(0x00, 0xC3, 0x00, 0x01));
        sol.StepInstruction();
        sol.StepInstruction();
        sol.Bus.IsPhantomActive.Should().BeFalse();
        sol.Processor.Registers.PC.Should().Be(0x0100);

        sol.Keyboard.Press(SolKey.ShiftLock);
        sol.Keyboard.Press(SolKey.Local);
        sol.Keyboard.Release(SolKey.Local);

        if (upperCaseFirst)
        {
            sol.Keyboard.Press(SolKey.UpperCase);
            sol.Keyboard.Press(SolKey.Repeat);
        }
        else
        {
            sol.Keyboard.Press(SolKey.Repeat);
            sol.Keyboard.Press(SolKey.UpperCase);
        }

        sol.Bus.PhantomReadsRemaining.Should().Be(4);
        sol.Bus.IsPhantomActive.Should().BeTrue();
        sol.Processor.Registers.PC.Should().Be(0);
        sol.Keyboard.UpperCase.Should().BeTrue("U12 pin 7 clocks U15 on the UPPER CASE positive edge");
        sol.Keyboard.ShiftLock.Should().BeTrue("warm POC* does not clear keyboard board R32/C14 latches");
        sol.Keyboard.Local.Should().BeTrue("warm POC* does not clear keyboard board R32/C14 latches");

        // Releasing and re-pressing the second key while the first remains physically held triggers another restart.
        sol.StepInstruction();
        sol.StepInstruction();
        sol.Processor.Registers.PC.Should().Be(0x0100);
        if (upperCaseFirst)
        {
            sol.Keyboard.Release(SolKey.Repeat);
            sol.Keyboard.Press(SolKey.Repeat);
        }
        else
        {
            sol.Keyboard.Release(SolKey.UpperCase);
            sol.Keyboard.Press(SolKey.UpperCase);
        }

        sol.Bus.PhantomReadsRemaining.Should().Be(4);
        sol.Processor.Registers.PC.Should().Be(0);
    }

    private static SolMachine CreateSol20(byte[] rom, IReadOnlyList<IS100Card>? cards = null) =>
        new(new() { Model = SolModel.Sol20, RamKilobytes = 48 }, new() { Personality = rom }, cards);

    private static SolMachine CreateSol10(byte[] rom) =>
        new(new() { Model = SolModel.Sol10 }, new() { Personality = rom });

    private static SolRoms GetSolosRoms() => new() { Personality = s_solos.Value.Sections[0].Bytes };

    private static byte[] MakeRom(params byte[] prefix)
    {
        byte[] rom = new byte[SolosRomSize];
        prefix.CopyTo(rom, 0);
        return rom;
    }

    private static void ExpirePhantom(SolMachine sol)
    {
        while (sol.Bus.IsPhantomActive)
        {
            sol.Bus.Read(0x0000);
        }
    }

    private static void WriteBytes(SolMachine sol, ushort address, ReadOnlySpan<byte> bytes)
    {
        IMemoryInspection inspection = sol;
        for (int index = 0; index < bytes.Length; index++)
        {
            inspection.Poke((uint)(address + index), bytes[index]);
        }
    }

    private static void TypeString(SolMachine sol, string text)
    {
        foreach (char character in text)
        {
            sol.Keyboard.Type(character).Should().BeTrue();
        }
    }

    private static void RunUntilRow(SolMachine sol, Func<string, bool> match, int maxCycles)
    {
        const int Step = 1000;
        for (int elapsed = 0; elapsed < maxCycles; elapsed += Step)
        {
            sol.Run(Step);
            for (int row = 0; row < SolTiming.ActiveRows; row++)
            {
                if (match(sol.Display.RowText(row).TrimEnd()))
                {
                    return;
                }
            }
        }

        Assert.Fail($"Expected screen text did not appear within {maxCycles:N0} cycles.");
    }

    private static void RunUntilPromptAfter(SolMachine sol, string commandFragment, int maxCycles)
    {
        const int Step = 1000;
        for (int elapsed = 0; elapsed < maxCycles; elapsed += Step)
        {
            sol.Run(Step);
            if (sol.Keyboard.Pending != 0)
            {
                continue;
            }

            for (int row = 0; row < SolTiming.ActiveRows - 1; row++)
            {
                string current = sol.Display.RowText(row).TrimEnd();
                if (current.Contains(commandFragment, StringComparison.Ordinal)
                    && sol.Display.RowText(row + 1).TrimEnd() == ">")
                {
                    return;
                }
            }
        }

        Assert.Fail($"Prompt after '{commandFragment}' did not appear within {maxCycles:N0} cycles.");
    }

    private static void RunToFrame(SolMachine sol, ulong targetFrame)
    {
        while (sol.Display.Frames < targetFrame)
        {
            sol.Run((ulong)Math.Max(1, (SolTiming.DotsPerFrame - sol.Display.DotInFrame + SolTiming.DotsPerCpuCycle - 1)
                / SolTiming.DotsPerCpuCycle));
        }
    }

    private static string GetOptionalRomPath(string fileName)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_SOL_ROMS");
        if (string.IsNullOrEmpty(folder))
        {
            Assert.Inconclusive($"Set RETROCORE_SOL_ROMS to the folder with {fileName}.");
        }

        string path = Path.Join(folder, fileName);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"Missing {fileName} in RETROCORE_SOL_ROMS ({folder}).");
        }

        return path;
    }

    private static AssemblyResult AssembleSolos()
    {
        string path = Path.Join(AppContext.BaseDirectory, "Inputs", "Sol", "Solos.asm");
        AssemblyOptions options = new(I8080Isa.Name, SolosRomAddress, SolosRomSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(
            new AssemblySource(File.ReadAllText(path), path),
            options);

        result.Diagnostics.Should().BeEmpty();
        return result;
    }
}
