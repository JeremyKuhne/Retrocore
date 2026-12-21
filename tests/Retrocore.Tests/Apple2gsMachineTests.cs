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

    private static void Run(Apple2gsMachine machine, double seconds)
    {
        ulong end = machine.Bus.Clock.Now + (ulong)(seconds * 157_500_000 / 11);
        while (machine.Bus.Clock.Now < end) { machine.StepCycle(); }
    }

    // Runs until the text screen shows something.
    private static void RunUntil(Apple2gsMachine machine, string text)
    {
        for (int i = 0; i < 100 && !Screen(machine).Contains(text); i++) { Run(machine, 0.1); }
        Screen(machine).Should().Contain(text);
    }

    private static void Type(Apple2gsMachine machine, string text)
    {
        foreach (char key in text) { machine.QueueKey((byte)key); }
    }

    // Starts Applesoft as a person does without a disk: Control-Reset at "Check startup device!".
    private static Apple2gsMachine Applesoft(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Load(version);
        RunUntil(machine, "Check startup device!");
        machine.Reset();
        RunUntil(machine, "\n]");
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
        RunUntil(Load(version), "Check startup device!");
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
        Type(machine, "PRINT 355/113\r");
        RunUntil(machine, "3.14159292");
        machine.Bus.IsFast.Should().BeTrue();
        Type(machine, "POKE 49206,PEEK(49206)-128:PRINT 22/7\r");

        // The ROM runs its own routines fast and gives the program its slow speed back after each.
        for (int i = 0; i < 1_000_000 && machine.Bus.IsFast; i++) { machine.StepInstruction(); }
        machine.Bus.IsFast.Should().BeFalse();
        RunUntil(machine, "3.14285714");

        Type(machine, "CALL -151\r");
        RunUntil(machine, "\n*");
        Type(machine, "E1/0000L\r");
        RunUntil(machine, "E1/0000: 5C");
        Screen(machine).Should().Contain("JMP", "the Toolbox's entry is a long jump");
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
        Type(machine, "PRINT PDL(0);\"/\";PDL(1);\"/\";PDL(2)\r");
        RunUntil(machine, "0/100/255");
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
        RunUntil(machine, "Alternate Display Mode");
        Run(machine, 0.5);

        // ROM 00 and 01 start at Quit, from which the down arrow goes round to the first item.
        Type(machine, version == Apple2gsRomVersion.Rom03 ? "\r" : "\n\r");
        RunUntil(machine, "System Speed");
        Screen(machine).Should().Contain("12:00:").And.Contain("Printer Port");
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

    // The 40-column text page, its rows in order.
    private static string Screen(Apple2gsMachine machine)
    {
        const int Columns = 40;
        const int Rows = 24;
        char[] text = new char[Rows * (Columns + 1)];
        for (int row = 0; row < Rows; row++)
        {
            int address = 0x400 + ((row & 7) * 0x80) + ((row >> 3) * Columns);
            int start = row * (Columns + 1);
            for (int column = 0; column < Columns; column++)
            {
                text[start + column] = (char)(machine.Bus.MegaII.Ram[address + column] & 0x7F);
            }

            text[start + Columns] = '\n';
        }

        return new(text);
    }
}
