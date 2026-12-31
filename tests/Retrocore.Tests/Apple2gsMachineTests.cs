// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs as a machine: Apple's ROMs running on it, and what the hosts need of any machine.
/// </summary>
[TestClass]
public class Apple2gsMachineTests
{
    private static Apple2gsMachine Load(Apple2gsRomVersion version) =>
        new(version, Apple2gsRoms.LoadOrSkip(version));

    // A machine whose program is LDA #$42, STA $1234 and a jump to itself.
    private static Apple2gsMachine Synthetic()
    {
        byte[] rom = new byte[0x2_0000];
        ReadOnlySpan<byte> program = [0xA9, 0x42, 0x8D, 0x34, 0x12, 0x4C, 0x05, 0xFF];
        program.CopyTo(rom.AsSpan(0x1_FF00));
        rom[0x1_FFFD] = 0xFF;
        return new(Apple2gsRomVersion.Rom01, rom);
    }

    // Starts Applesoft as a person does without a disk: Control-Reset at "Check startup device!".
    private static Apple2gsMachine Applesoft(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Load(version);
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");
        return machine;
    }

    /// <summary>
    ///  Each ROM passes its own tests, finds no disk and says so.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void EachRomLooksForADisk(Apple2gsRomVersion version)
    {
        Load(version).RunUntil("Check startup device!");
    }

    /// <summary>
    ///  Applesoft runs a line at its prompt, and the Monitor lists the 65C816's code from another bank; a
    ///  program can choose the slow speed.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ApplesoftAndTheMonitorRun(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        machine.Type("PRINT 355/113\r");
        machine.RunUntil("3.14159292");
        machine.Bus.IsFast.Should().BeTrue();
        machine.Type("POKE 49206,PEEK(49206)-128:PRINT 22/7\r");

        // The ROM runs its own routines fast and gives the program its slow speed back after each.
        for (int i = 0; i < 1_000_000 && machine.Bus.IsFast; i++) { machine.StepInstruction(); }
        machine.Bus.IsFast.Should().BeFalse();
        machine.RunUntil("3.14285714");

        machine.Type("CALL -151\r");
        machine.RunUntil("\n*");
        machine.Type("E1/0000L\r");
        machine.RunUntil("E1/0000: 5C");
        machine.Screen().Should().Contain("JMP", "the Toolbox's entry is a long jump");
    }

    /// <summary>
    ///  Applesoft reads a paddle's position, which its loop of slow cycles times.
    /// </summary>
    [TestMethod]
    public void ApplesoftReadsThePaddles()
    {
        Apple2gsMachine machine = Applesoft(Apple2gsRomVersion.Rom01);
        machine.Bus.MegaII.GamePort.SetPaddle(0, 0);
        machine.Bus.MegaII.GamePort.SetPaddle(1, 100);
        machine.Type("PRINT PDL(0);\"/\";PDL(1);\"/\";PDL(2)\r");
        machine.RunUntil("0/100/255");
    }

    /// <summary>
    ///  The microcontroller's Desk Manager interrupt, which Control-Command-Escape gives [2 ch. 8] [2 ch. 9,
    ///  Table 9-3], opens
    ///  the Desk Accessories menu, and its first item the Control Panel.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void TheControlPanelOpens(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        machine.Bus.MegaII.Adb.SendData(0x20);
        machine.RunUntil("Alternate Display Mode");
        machine.Run(seconds: 0.5);

        // ROM 00 and 01 start at Quit, from which the down arrow goes round to the first item.
        machine.Type(version == Apple2gsRomVersion.Rom03 ? "\r" : "\n\r");
        machine.RunUntil("System Speed");
        machine.Screen().Should().Contain("12:00:").And.Contain("Printer Port");
    }

    /// <summary>
    ///  The machine steps by instructions, gives its time in clock periods and names its memory.
    /// </summary>
    [TestMethod]
    public void HostsStepAndInspectIt()
    {
        Apple2gsMachine machine = Synthetic();
        IMachine hosted = machine;
        IMachineClock clock = machine;
        IMachineLifecycle lifecycle = machine;
        IMemoryInspection memory = machine;
        hosted.Id.Should().Be("apple2gs");
        hosted.StepInstruction(maximumCycles: 100).Stop.Should().Be(Cpu.StepStop.ResetCompleted);
        lifecycle.AtResetEntry.Should().BeTrue();

        ulong ticks = clock.Ticks;
        hosted.StepInstruction(maximumCycles: 100).Cycles.Should().Be(2);
        (clock.Ticks - ticks).Should().Be(2 * 14, "a reset leaves the processor at the slow speed");
        lifecycle.AtResetEntry.Should().BeFalse();
        hosted.StepInstruction(maximumCycles: 1).Stop.Should().Be(Cpu.StepStop.BudgetExhausted);
        hosted.StepInstruction(maximumCycles: 100).Stop.Should().Be(Cpu.StepStop.InstructionRetired);
        hosted.Peek(0x1234).Should().Be(0x42);
        clock.CyclesWithin(ticks: 50, maximum: 100).Should().Be(10);

        memory.CanPoke(0xE1_2000).Should().BeTrue();
        memory.Poke(0xE1_2000, 0x99);
        hosted.Peek(0xE1_2000).Should().Be(0x99);
        memory.CanPoke(0xFF_0000).Should().BeFalse();
        memory.KindAt(0xFF_0000).Should().Be(MemoryKind.Rom);
        memory.KindAt(0xC000).Should().Be(MemoryKind.Io);
        hosted.MemoryAreas[hosted.MemoryArea(0xE1_2000)].Should().Be(nameof(Apple2gsMemoryArea.SlowRam));

        lifecycle.Reset(ResetKind.Warm);
        while (!machine.Cpu.IsInstructionBoundary) { machine.StepCycle(); }
        lifecycle.AtResetEntry.Should().BeTrue();
        ((IKeyboard)machine).Type('A').Should().BeTrue();
        ((IKeyboard)machine).Type(0x100).Should().BeFalse();
        ((IKeyboard)machine).Pending.Should().Be(1);
    }

    /// <summary>
    ///  An internal clock is an access, as VDA and VPA are not connected [6, sheet 1]: an indexed store and each
    ///  read-modify-write instruction move the speaker once more than the bytes they transfer, in either mode
    ///  [2 ch. 2].
    /// </summary>
    /// <param name="setup">The instructions before it.</param>
    /// <param name="instruction">The instruction.</param>
    /// <param name="accesses">The accesses to <c>$C030</c>.</param>
    [TestMethod]
    [DataRow("A2 00", "8D 30 C0", 1, DisplayName = "STA $C030")]
    [DataRow("A2 00", "9D 30 C0", 2, DisplayName = "STA $C030,X")]
    [DataRow("A2 01", "9D 2F C0", 2, DisplayName = "STA $C02F,X")]
    [DataRow("A2 00", "BD 30 C0", 1, DisplayName = "LDA $C030,X")]
    [DataRow("A2 31", "BD FF BF", 1, DisplayName = "LDA $BFFF,X")]
    [DataRow("A2 00", "EE 30 C0", 3, DisplayName = "INC $C030, emulation")]
    [DataRow("18 FB", "EE 30 C0", 3, DisplayName = "INC $C030, native")]
    public void InternalClocksAreAccesses(string setup, string instruction, int accesses)
    {
        byte[] rom = new byte[0x2_0000];
        byte[] before = Convert.FromHexString(setup.Replace(" ", ""));
        before.CopyTo(rom.AsSpan(0x1_FF00));
        Convert.FromHexString(instruction.Replace(" ", "")).CopyTo(rom.AsSpan(0x1_FF00 + before.Length));
        rom[0x1_FFFD] = 0xFF;
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, rom);
        while (machine.Cpu.ProgramCounter != 0xFF00 + (uint)before.Length) { machine.StepInstruction(); }

        int moves = 0;
        for (int clock = 0; clock < 7; clock++)
        {
            bool speaker = machine.Bus.MegaII.Speaker;
            machine.StepCycle();
            if (machine.Bus.MegaII.Speaker != speaker) { moves++; }
        }

        moves.Should().Be(accesses);
    }

    /// <summary>
    ///  At the fast speed an internal clock is slow where an access to its address is: at the I/O space, the slow RAM
    ///  and, for the write that emulation makes of one, a shadowed page. A clock that WAI or STP holds is fast.
    /// </summary>
    /// <param name="origin">Where the instruction is.</param>
    /// <param name="emulation">Whether it runs in emulation mode.</param>
    /// <param name="instruction">The instruction, with 0 in X.</param>
    /// <param name="slow">Its clocks that take one of the Mega II's cycles.</param>
    [TestMethod]
    [DataRow(0x00_1000u, true, "9D 30 C0", 2, DisplayName = "STA $C030,X")]
    [DataRow(0x00_1000u, true, "9D 00 20", 1, DisplayName = "STA $2000,X, shadowed")]
    [DataRow(0x00_1000u, true, "9D 00 10", 0, DisplayName = "STA $1000,X")]
    [DataRow(0x00_1000u, true, "EE 00 04", 2, DisplayName = "INC $0400, emulation")]
    [DataRow(0x00_1000u, false, "EE 00 04", 1, DisplayName = "INC $0400, native")]
    [DataRow(0xE0_1000u, false, "EB", 3, DisplayName = "XBA in slow RAM")]
    [DataRow(0xE0_1000u, false, "CB", 2, DisplayName = "WAI in slow RAM, up to its wait")]
    [DataRow(0xE0_1000u, false, "DB", 3, DisplayName = "STP in slow RAM")]
    public void InternalClocksAreSlowWhereAccessesAre(uint origin, bool emulation, string instruction, int slow)
    {
        byte[] code = Convert.FromHexString(instruction.Replace(" ", ""));
        byte[] rom = new byte[0x2_0000];
        rom[0x1_FFFD] = 0xFF;
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, rom);
        machine.StepInstruction();
        machine.Bus.Write(0xC036, Cpu.W65C816.W65C816BusAccess.Data, 0x80);
        for (int i = 0; i < code.Length; i++) { machine.Bus.Poke(origin + (uint)i, code[i]); }
        machine.Processor.Registers = machine.Processor.Registers with
        {
            X = 0,
            ProgramBank = (byte)(origin >> 16),
            ProgramCounter = (ushort)origin,
            Emulation = emulation
        };

        int taken = 0;
        do
        {
            ulong start = machine.Bus.Clock.Now;
            machine.StepCycle();
            if (machine.Bus.Clock.Now - start >= 14) { taken++; }
        }
        while (machine.Processor.InInstruction);

        // What follows is held, or for an instruction that has ended the fetch of the next one.
        if (machine.Processor.Status != Cpu.ProcessorExecutionStatus.Running)
        {
            for (int clock = 0; clock < 4; clock++)
            {
                ulong start = machine.Bus.Clock.Now;
                machine.StepCycle();
                (machine.Bus.Clock.Now - start).Should().Be(5);
            }
        }

        taken.Should().Be(slow);
    }

    /// <summary>
    ///  A step that takes an interrupt stops at its handler, and one that waits says so.
    /// </summary>
    [TestMethod]
    public void AStepStopsAtAnInterruptsHandler()
    {
        // STA $C027 enables the data register's interrupt, then CLI, NOP and WAI; the handler is at $FF40.
        byte[] rom = new byte[0x2_0000];
        ReadOnlySpan<byte> program = [0xA9, 0x10, 0x8D, 0x27, 0xC0, 0x58, 0xEA, 0xCB];
        program.CopyTo(rom.AsSpan(0x1_FF00));
        rom[0x1_FFFD] = 0xFF;
        rom[0x1_FFFE] = 0x40;
        rom[0x1_FFFF] = 0xFF;
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, rom);
        for (int i = 0; i < 5; i++) { machine.StepInstruction(); }
        machine.Cpu.ProgramCounter.Should().Be(0x00_FF07);
        machine.StepInstruction().Stop.Should().Be(Cpu.StepStop.Waiting);
        machine.StepInstruction().Should().Match<Cpu.ProcessorExecutionResult>(result =>
            result.Stop == Cpu.StepStop.Waiting && result.Cycles == 1);

        machine.Bus.MegaII.Adb.SendData(0);
        Cpu.StepStop stop = Cpu.StepStop.Waiting;
        for (int i = 0; i < 10 && stop != Cpu.StepStop.InterruptEntered; i++) { stop = machine.StepInstruction().Stop; }
        stop.Should().Be(Cpu.StepStop.InterruptEntered);
        machine.Cpu.ProgramCounter.Should().Be(0x00_FF40);
    }
}
