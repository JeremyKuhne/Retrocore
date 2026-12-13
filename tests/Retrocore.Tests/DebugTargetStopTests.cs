// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  How the debug targets end a run: only a CPU that has stopped ends one, as a 6502 does at STP or an NMOS JAM; a CPU
///  waiting for something outside it, as a halted Z80 or a 65C02 in WAI does, idles, and the run goes on.
/// </summary>
[TestClass]
public class DebugTargetStopTests
{
    /// <summary>
    ///  A Z80 that runs HALT waits there, idle, through traced and untraced cycles, without ending either.
    /// </summary>
    [TestMethod]
    public void HaltedZ80Idles()
    {
        byte[] system = new byte[0x3000];
        system[0] = 0x76;
        Trs80Machine machine = new(new Trs80Configuration(), new Trs80Roms(system, new byte[Trs80Roms.CharacterGeneratorSize]));
        IDebugTarget target = new Trs80DebugTarget(machine, revision: null);

        target.IsIdle.Should().BeFalse();
        for (int cycle = 0; cycle < 1000; cycle++) { target.StepCycle(); }
        target.IsIdle.Should().BeTrue("HALT waits for an interrupt");
        target.ProgramCounter.Should().Be(1, "a halted Z80 is at the instruction after its HALT");

        target.RunCycles(10_000);
        target.IsIdle.Should().BeTrue();
        target.IsInstructionBoundary.Should().BeTrue();
    }

    /// <summary>
    ///  A 65C02 that runs WAI waits there for an interrupt, idle and not at a boundary to stop at, through traced and
    ///  untraced cycles, without ending either, and traced cycles keep the calls it was in; an interrupt takes it to its
    ///  handler.
    ///  Before, the 6502 targets stopped at a WAI.
    /// </summary>
    [TestMethod]
    public void WaitingSixtyFiveC02Idles()
    {
        // $0200: JSR $0210, which waits.
        (Processor<RecordingBus<ushort, byte>> cpu, Mos6502Stepper<Wdc65C02TestCore> stepper) = Wdc65C02(0x20, 0x10, 0x02);
        cpu.Bus.Memory[0x0210] = 0xCB;

        for (int cycle = 0; cycle < 100; cycle++) { stepper.Step(); }
        cpu.Status.Should().Be(ProcessorExecutionStatus.Waiting);
        stepper.IsIdle.Should().BeTrue("WAI waits for an interrupt");
        stepper.IsInstructionBoundary.Should().BeFalse("an idle CPU is not at a boundary the debugger stops at");
        stepper.CallStack.Depth().Should().Be(1, "waiting forgets no call");

        for (int cycle = 0; cycle < 1000; cycle++) { stepper.Step(); }
        stepper.CallStack.Depth().Should().Be(1);
        stepper.Run(10_000);
        stepper.IsIdle.Should().BeTrue();

        cpu.Signals |= ProcessorSignals.NonMaskableInterrupt;
        for (int cycle = 0; cycle < 20; cycle++) { stepper.Step(); }
        stepper.IsIdle.Should().BeFalse("an interrupt ends the wait");
        cpu.Bus.Accesses.Should().Contain((0xFFFB, 0x03, BusOperation.Read), "the CPU takes the NMI's vector");
    }

    /// <summary>
    ///  What a traced 6502 step returns is whether the cycle fetched an opcode, as the CPU's own
    ///  <see cref="Processor{TBus}.FetchedOpcode"/> says, on every cycle: the reset's, each instruction's, and the idle
    ///  ones of a WAI.
    /// </summary>
    [TestMethod]
    public void StepReturnsTheCpusFetchedOpcode()
    {
        // $0200: NOP, JSR $0210, where LDA #$12 and WAI.
        (Processor<RecordingBus<ushort, byte>> cpu, Mos6502Stepper<Wdc65C02TestCore> stepper) = Wdc65C02(0xEA, 0x20, 0x10, 0x02);
        cpu.Bus.Memory[0x0210] = 0xA9;
        cpu.Bus.Memory[0x0211] = 0x12;
        cpu.Bus.Memory[0x0212] = 0xCB;

        int fetches = 0;
        for (int cycle = 0; cycle < 60; cycle++)
        {
            bool fetched = stepper.Step();
            fetched.Should().Be(cpu.FetchedOpcode, $"cycle {cycle}");
            if (fetched) { fetches++; }
        }

        fetches.Should().Be(4, "NOP, JSR, LDA and WAI each fetch once, and the wait fetches nothing");
        cpu.Status.Should().Be(ProcessorExecutionStatus.Waiting);
    }

    /// <summary>
    ///  A 65C02 that runs STP stops, and ends a traced run and an untraced one, each from a CPU that reaches the STP
    ///  itself.
    /// </summary>
    [TestMethod]
    public void StoppedSixtyFiveC02EndsTheRun()
    {
        (_, Mos6502Stepper<Wdc65C02TestCore> stepper) = Wdc65C02(0xDB);
        Action step = () =>
        {
            for (int cycle = 0; cycle < 100; cycle++) { stepper.Step(); }
        };

        step.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Stopped.");
        stepper.IsIdle.Should().BeFalse();

        (Processor<RecordingBus<ushort, byte>> cpu, Mos6502Stepper<Wdc65C02TestCore> untraced) = Wdc65C02(0xDB);
        cpu.Status.Should().Be(ProcessorExecutionStatus.Running);
        Action run = () => untraced.Run(100);
        run.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Stopped.");
    }

    /// <summary>
    ///  An NMOS JAM, where the blank ROM's reset vector points, stops the 6502, and ends a traced run and an untraced
    ///  one, each from a machine that reaches the JAM itself.
    /// </summary>
    [TestMethod]
    public void JammedSixtyFiveOhTwoEndsTheRun()
    {
        Apple1Machine machine = Apple1();
        machine.Bus.Write(0x0000, 0x02);
        IDebugTarget target = new Apple1DebugTarget(machine);

        Action step = () =>
        {
            for (int cycle = 0; cycle < 100; cycle++) { target.StepCycle(); }
        };

        step.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Jammed.");
        target.IsIdle.Should().BeFalse();
        machine.Processor.Registers.ProgramCounter.Should().Be(0x0001, "the JAM at $0000 stopped it");

        Apple1Machine untraced = Apple1();
        untraced.Bus.Write(0x0000, 0x02);
        Action run = () => new Apple1DebugTarget(untraced).RunCycles(100);
        run.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Jammed.");
    }

    // An Apple-1 with blank ROMs, whose reset vector is $0000.
    private static Apple1Machine Apple1() => new(
        new Apple1Configuration(),
        new Apple1Roms(new byte[Apple1Roms.MonitorSize], new byte[Apple1Roms.CharacterGeneratorSize], new byte[Apple1Roms.CassetteSize]));

    // A WDC 65C02 reset to the code given at $0200, with its stepper. The NMI vector is $0300, whose zeros are BRKs
    // through the IRQ vector, $0000, more BRKs: none reaches a WAI or STP.
    private static (Processor<RecordingBus<ushort, byte>> Cpu, Mos6502Stepper<Wdc65C02TestCore> Stepper) Wdc65C02(params byte[] code)
    {
        RecordingBus<ushort, byte> bus = new();
        code.CopyTo(bus.Memory, 0x0200);
        bus.Memory[0xFFFD] = 0x02;
        bus.Memory[0xFFFB] = 0x03;
        Processor<RecordingBus<ushort, byte>> cpu = new(bus, ProcessorVariant.Wdc65C02);
        cpu.Reset();
        return (cpu, new(new Wdc65C02TestCore(cpu), address => bus.Memory[address]));
    }
}
