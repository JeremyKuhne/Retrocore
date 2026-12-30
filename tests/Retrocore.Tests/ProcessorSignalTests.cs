// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  Directed external-input timing tests beyond the instruction-only upstream suites.
/// </summary>
[TestClass]
public class ProcessorSignalTests
{
    /// <summary>
    ///  Verifies CLI's interrupt-mask change takes effect after the following instruction.
    /// </summary>
    /// <param name="variant">The CPU variant.</param>
    [TestMethod]
    [DataRow(ProcessorVariant.Mos6502)]
    [DataRow(ProcessorVariant.Wdc65C02)]
    [DataRow(ProcessorVariant.Rockwell65C02)]
    [DataRow(ProcessorVariant.Ncr65C02)]
    public void CliDelaysIrqByOneInstruction(ProcessorVariant variant)
    {
        RecordingBus<ushort, byte> bus = Memory();
        bus.Memory[0x200] = 0x58;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, variant);
        cpu.Signals = ProcessorSignals.InterruptRequest;
        cpu.StepInstruction().Cycles.Should().Be(2);
        cpu.Registers.ProgramCounter.Should().Be(0x201);
        cpu.StepInstruction().Cycles.Should().Be(2);
        cpu.Registers.ProgramCounter.Should().Be(0x202);
        cpu.Run(cycleBudget: 7);
        cpu.Registers.ProgramCounter.Should().Be(0x3000);
        bus.Memory[0x1FC].Should().Be(2);
    }

    /// <summary>
    ///  Verifies an IRQ sampled during SEI still enters despite the newly set mask.
    /// </summary>
    /// <param name="variant">The CPU variant.</param>
    [TestMethod]
    [DataRow(ProcessorVariant.Mos6502)]
    [DataRow(ProcessorVariant.Wdc65C02)]
    [DataRow(ProcessorVariant.Rockwell65C02)]
    [DataRow(ProcessorVariant.Ncr65C02)]
    public void SeiDoesNotCancelAlreadySampledIrq(ProcessorVariant variant)
    {
        RecordingBus<ushort, byte> bus = Memory();
        bus.Memory[0x200] = 0x78;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, variant);
        ProcessorRegisters registers = cpu.Registers;
        registers.Status = StatusRegister.Unused;
        cpu.Registers = registers;
        cpu.StepCycle();
        cpu.Signals = ProcessorSignals.InterruptRequest;
        cpu.StepCycle();
        cpu.Registers.Status.HasFlag(StatusRegister.IRQBDisable).Should().BeTrue();
        cpu.Signals = ProcessorSignals.None;
        cpu.Run(cycleBudget: 7);
        cpu.Registers.ProgramCounter.Should().Be(0x3000);
    }

    /// <summary>
    ///  Verifies NMOS writes ignore RDY, and CMOS writes hold their CPU microstate and reach the bus once, on the cycle
    ///  that completes them.
    /// </summary>
    /// <param name="variant">The CPU variant.</param>
    [TestMethod]
    [DataRow(ProcessorVariant.Mos6502)]
    [DataRow(ProcessorVariant.Wdc65C02)]
    [DataRow(ProcessorVariant.Rockwell65C02)]
    [DataRow(ProcessorVariant.Ncr65C02)]
    public void RdyWriteHandlingIsVariantSpecific(ProcessorVariant variant)
    {
        RecordingBus<ushort, byte> bus = Memory();
        bus.Memory[0x200] = 0x85;
        bus.Memory[0x201] = 0x10;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, variant);
        ProcessorRegisters registers = cpu.Registers;
        registers.Accumulator = 0x42;
        cpu.Registers = registers;
        cpu.Run(cycleBudget: 2);
        cpu.Signals = ProcessorSignals.ReadyStall;
        ProcessorCycle write = cpu.NextCycle();
        write.Operation.Should().Be(BusOperation.Write);
        write.IsStalled.Should().Be(variant != ProcessorVariant.Mos6502);
        if (variant != ProcessorVariant.Mos6502)
        {
            bus.Memory[0x10].Should().Be(0xEA, "a held write waits off the bus");
            cpu.IsInstructionBoundary.Should().BeFalse();
            cpu.NextCycle().IsStalled.Should().BeTrue();
            bus.Memory[0x10].Should().Be(0xEA);
            cpu.Signals = ProcessorSignals.None;
            int writes = bus.Accesses.Count(access => access.Operation == BusOperation.Write);
            cpu.NextCycle().IsStalled.Should().BeFalse();
            bus.Accesses.Count(access => access.Operation == BusOperation.Write).Should().Be(writes + 1);
            cpu.CycleCount.Should().Be(5);
        }
        else
        {
            cpu.CycleCount.Should().Be(3);
        }

        bus.Memory[0x10].Should().Be(0x42);
        cpu.IsInstructionBoundary.Should().BeTrue();
        cpu.Registers.ProgramCounter.Should().Be(0x202);
    }

    /// <summary>
    ///  Verifies RESET assertion holds vector acquisition and suppresses opcode execution until release.
    /// </summary>
    /// <param name="variant">The CPU variant.</param>
    [TestMethod]
    [DataRow(ProcessorVariant.Mos6502)]
    [DataRow(ProcessorVariant.Wdc65C02)]
    [DataRow(ProcessorVariant.Rockwell65C02)]
    [DataRow(ProcessorVariant.Ncr65C02)]
    public void ResetRemainsHeldUntilReleased(ProcessorVariant variant)
    {
        RecordingBus<ushort, byte> bus = Memory();
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, variant);
        cpu.Signals = ProcessorSignals.Reset;
        cpu.Run(cycleBudget: 20);
        cpu.IsInstructionBoundary.Should().BeFalse();
        cpu.Registers.ProgramCounter.Should().Be(0x200);
        cpu.Registers.StackPointer.Should().Be(0xFA);
        bus.Accesses.Should().OnlyContain(access => access.Operation == BusOperation.Read);
        bus.Accesses.Skip(5).Should().OnlyContain(access => access.Address == 0xFFFC);
        cpu.Signals = ProcessorSignals.None;
        cpu.NextCycle().Address.Should().Be(0xFFFC);
        cpu.NextCycle().Address.Should().Be(0xFFFD);
        cpu.IsInstructionBoundary.Should().BeTrue();
        cpu.Registers.ProgramCounter.Should().Be(0x4000);
        cpu.StepInstruction().Cycles.Should().Be(2);
        cpu.Registers.ProgramCounter.Should().Be(0x4001);
    }

    /// <summary>
    ///  An NMI edge by the cycle that pushes P takes the vector from an IRQ or BRK, without mixing the vector's bytes,
    ///  and BRK's pushed P keeps B.
    /// </summary>
    /// <param name="software">Whether the interrupted sequence is BRK.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void NmiRedirectsVectorAcquisition(bool software)
    {
        RecordingBus<ushort, byte> bus = Memory();
        bus.Memory[0x200] = software ? (byte)0x00 : (byte)0xEA;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, ProcessorVariant.Mos6502);
        ProcessorRegisters registers = cpu.Registers;
        registers.Status = StatusRegister.Unused;
        cpu.Registers = registers;
        cpu.Signals = software ? ProcessorSignals.None : ProcessorSignals.InterruptRequest;
        cpu.Run(cycleBudget: 4);
        cpu.Signals = ProcessorSignals.NonMaskableInterrupt;
        cpu.Run(cycleBudget: 3);
        cpu.IsInstructionBoundary.Should().BeTrue();
        cpu.Registers.ProgramCounter.Should().Be(0x5000);
        bus.Accesses.TakeLast(2).Select(access => access.Address).Should().Equal((ushort)0xFFFA, (ushort)0xFFFB);
        ((bus.Memory[0x1FB] & 0x10) != 0).Should().Be(software);

        // The NMI was taken by the redirection, not again after the handler's first instruction.
        cpu.Signals = ProcessorSignals.None;
        cpu.StepInstruction().Cycles.Should().Be(2);
        cpu.StepInstruction().Cycles.Should().Be(2);
        cpu.Registers.ProgramCounter.Should().Be(0x5002);
    }

    /// <summary>
    ///  An NMI edge after the cycle that pushes P leaves an IRQ or BRK its own vector, and waits for the poll of the
    ///  handler's first instruction, which runs.
    /// </summary>
    /// <param name="software">Whether the interrupted sequence is BRK.</param>
    /// <param name="cycle">The cycle of the sequence the edge arrives on: the vector's low or high byte.</param>
    [TestMethod]
    [DataRow(false, 6)]
    [DataRow(false, 7)]
    [DataRow(true, 6)]
    [DataRow(true, 7)]
    public void LateNmiWaitsForTheHandlersFirstInstruction(bool software, int cycle)
    {
        RecordingBus<ushort, byte> bus = Memory();
        bus.Memory[0x200] = software ? (byte)0x00 : (byte)0xEA;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, ProcessorVariant.Mos6502);
        ProcessorRegisters registers = cpu.Registers;
        registers.Status = StatusRegister.Unused;
        cpu.Registers = registers;
        cpu.Signals = software ? ProcessorSignals.None : ProcessorSignals.InterruptRequest;
        cpu.Run(cycleBudget: (ulong)cycle - 1);
        cpu.Signals = ProcessorSignals.NonMaskableInterrupt;
        cpu.Run(cycleBudget: (ulong)(8 - cycle));
        cpu.IsInstructionBoundary.Should().BeTrue();
        cpu.Registers.ProgramCounter.Should().Be(0x3000);
        ((bus.Memory[0x1FB] & 0x10) != 0).Should().Be(software);

        cpu.Run(cycleBudget: 2);
        cpu.Registers.ProgramCounter.Should().Be(0x3001, "the handler's NOP runs before the NMI");
        cpu.Run(cycleBudget: 7);
        cpu.Registers.ProgramCounter.Should().Be(0x5000);
        ((bus.Memory[0x1FA] << 8) | bus.Memory[0x1F9]).Should().Be(0x3001, "the NMI returns after the NOP");
    }

    /// <summary>
    ///  <c>IsReadingVector</c> is true before the cycle that reads the vector's low byte, for BRK and an IRQ, and before no
    ///  other.
    /// </summary>
    /// <param name="software">Whether the sequence is BRK.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void VectorReadIsTheSixthCycle(bool software)
    {
        RecordingBus<ushort, byte> bus = Memory();
        bus.Memory[0x200] = software ? (byte)0x00 : (byte)0xEA;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, ProcessorVariant.Mos6502);
        ProcessorRegisters registers = cpu.Registers;
        registers.Status = StatusRegister.Unused;
        cpu.Registers = registers;
        cpu.Signals = software ? ProcessorSignals.None : ProcessorSignals.InterruptRequest;
        for (int cycle = 1; cycle <= 9; cycle++)
        {
            cpu.IsReadingVector.Should().Be(cycle == 6, $"cycle {cycle}");
            cpu.StepCycle();
            if (cycle == 6) { bus.Accesses[^1].Address.Should().Be(0xFFFE); }
        }
    }

    /// <summary>
    ///  An NMI edge is taken after the instruction whose last cycle sees it, and one arriving after that waits for the
    ///  next instruction, as IRQ does.
    /// </summary>
    /// <param name="variant">The CPU variant.</param>
    /// <param name="cycle">The cycle the edge arrives on: the NOP's second and last, or the next NOP's first.</param>
    /// <param name="returnAddress">Where the NMI returns to: after the first NOP, or after the second.</param>
    [TestMethod]
    [DataRow(ProcessorVariant.Mos6502, 2, 0x201)]
    [DataRow(ProcessorVariant.Mos6502, 3, 0x202)]
    [DataRow(ProcessorVariant.Wdc65C02, 2, 0x201)]
    [DataRow(ProcessorVariant.Wdc65C02, 3, 0x202)]
    public void NmiIsPolledOnTheLastCycle(ProcessorVariant variant, int cycle, int returnAddress)
    {
        RecordingBus<ushort, byte> bus = Memory();
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, variant);
        cpu.Run(cycleBudget: (ulong)cycle - 1);
        cpu.Signals = ProcessorSignals.NonMaskableInterrupt;
        while (cpu.Registers.ProgramCounter != 0x5000 || !cpu.IsInstructionBoundary)
        {
            cpu.StepCycle();
            cpu.CycleCount.Should().BeLessThan(20);
        }

        cpu.CycleCount.Should().Be((ulong)(returnAddress - 0x200) * 2 + 7);
        ((bus.Memory[0x1FD] << 8) | bus.Memory[0x1FC]).Should().Be(returnAddress);
    }

    /// <summary>
    ///  An NMOS 6502's taken branch that stays on its page polls the interrupts on its second cycle, as one not taken
    ///  would, so an IRQ arriving on its third waits for the next instruction. A branch that crosses a page, and a CMOS
    ///  one, polls on its last cycle.
    /// </summary>
    /// <param name="variant">The CPU variant.</param>
    /// <param name="crossesPage">Whether the branch crosses a page.</param>
    /// <param name="cycle">The branch's cycle the IRQ arrives on.</param>
    /// <param name="takenAfterBranch">Whether the IRQ is taken after the branch, not one instruction later.</param>
    [TestMethod]
    [DataRow(ProcessorVariant.Mos6502, false, 2, true)]
    [DataRow(ProcessorVariant.Mos6502, false, 3, false)]
    [DataRow(ProcessorVariant.Mos6502, true, 3, true)]
    [DataRow(ProcessorVariant.Mos6502, true, 4, true)]
    [DataRow(ProcessorVariant.Wdc65C02, false, 3, true)]
    [DataRow(ProcessorVariant.Rockwell65C02, false, 3, true)]
    public void TakenBranchPollsOnItsPage(ProcessorVariant variant, bool crossesPage, int cycle, bool takenAfterBranch)
    {
        RecordingBus<ushort, byte> bus = Memory();
        ushort start = crossesPage ? (ushort)0x2FD : (ushort)0x200;
        bus.Memory[start] = 0xD0;
        bus.Memory[start + 1] = 0x01;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, variant);
        ProcessorRegisters registers = cpu.Registers;
        registers.ProgramCounter = start;
        registers.Status = StatusRegister.Unused;
        cpu.Registers = registers;
        cpu.Run(cycleBudget: (ulong)cycle - 1);
        cpu.Signals = ProcessorSignals.InterruptRequest;
        while (!cpu.IsInstructionBoundary)
        {
            cpu.StepCycle();
        }

        ushort target = (ushort)(start + 3);
        cpu.Registers.ProgramCounter.Should().Be(target);
        cpu.StepCycle();
        cpu.IsTakingInterrupt.Should().Be(takenAfterBranch);
        cpu.Run(cycleBudget: takenAfterBranch ? 6UL : 8UL);
        cpu.Registers.ProgramCounter.Should().Be(0x3000);
        int returnAddress = takenAfterBranch ? target : target + 1;
        ((bus.Memory[0x1FD] << 8) | bus.Memory[0x1FC]).Should().Be(returnAddress);
    }

    /// <summary>
    ///  Verifies an unmasked IRQ wakes WAI into an interrupt rather than ordinary opcode execution.
    /// </summary>
    [TestMethod]
    public void UnmaskedIrqWakesWaiIntoInterrupt()
    {
        RecordingBus<ushort, byte> bus = Memory();
        bus.Memory[0x200] = 0xCB;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, ProcessorVariant.Wdc65C02);
        ProcessorRegisters registers = cpu.Registers;
        registers.Status = StatusRegister.Unused;
        cpu.Registers = registers;
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.Signals = ProcessorSignals.InterruptRequest;
        cpu.Run(cycleBudget: 7);
        cpu.Registers.ProgramCounter.Should().Be(0x3000);
        cpu.Status.Should().Be(ProcessorExecutionStatus.Running);
    }

    /// <summary>
    ///  The debugger tells an IRQ's or NMI's response from the instruction at PC, which it replaces: through its
    ///  seven cycles, until the handler's first instruction.
    /// </summary>
    /// <param name="nmi">Whether the interrupt is NMI rather than IRQ.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void TakingInterruptMarksTheResponse(bool nmi)
    {
        RecordingBus<ushort, byte> bus = Memory();
        bus.Memory[0xFFFA] = 0;
        bus.Memory[0xFFFB] = 0x30;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, ProcessorVariant.Mos6502);
        ProcessorRegisters registers = cpu.Registers;
        registers.Status = StatusRegister.Unused;
        cpu.Registers = registers;
        cpu.StepCycle();
        cpu.IsTakingInterrupt.Should().BeFalse("NOP is an instruction");
        while (!cpu.IsInstructionBoundary) { cpu.StepCycle(); }

        // Setting the registers forgets the NOP's IRQ poll, so the IRQ is taken at this boundary.
        cpu.Registers = cpu.Registers;
        cpu.Signals = nmi ? ProcessorSignals.NonMaskableInterrupt : ProcessorSignals.InterruptRequest;
        int cycles = 0;
        do
        {
            cpu.StepCycle();
            cycles++;
            if (!cpu.IsInstructionBoundary) { cpu.IsTakingInterrupt.Should().BeTrue(); }
        }
        while (!cpu.IsInstructionBoundary);

        cpu.IsTakingInterrupt.Should().BeFalse();
        cycles.Should().Be(7);
        cpu.Registers.ProgramCounter.Should().Be(0x3000);
    }

    /// <summary>
    ///  <see cref="Processor{TBus}.IsHeld"/> matches <see cref="ProcessorCycle.IsStalled"/> across normal, RDY-stalled
    ///  read, and write cycles on both NMOS and CMOS variants.
    /// </summary>
    /// <param name="variant">The processor variant.</param>
    [TestMethod]
    [DataRow(ProcessorVariant.Mos6502)]
    [DataRow(ProcessorVariant.Wdc65C02)]
    [DataRow(ProcessorVariant.Rockwell65C02)]
    [DataRow(ProcessorVariant.Ncr65C02)]
    public void IsHeldMatchesLastCycleStalledState(ProcessorVariant variant)
    {
        RecordingBus<ushort, byte> bus = Memory();
        // STA $1234; LDA $1234
        bus.Memory[0x200] = 0x8D;
        bus.Memory[0x201] = 0x34;
        bus.Memory[0x202] = 0x12;
        bus.Memory[0x203] = 0xAD;
        bus.Memory[0x204] = 0x34;
        bus.Memory[0x205] = 0x12;
        Processor<RecordingBus<ushort, byte>> cpu = Create(bus, variant);
        cpu.IsHeld.Should().BeFalse();

        // Step 3 is STA's write cycle (NMOS ignores RDY on writes; CMOS stalls); step 5 hits LDA's read cycles.
        bool sawHeldRead = false;
        bool sawHeldWrite = false;
        for (int step = 0; step < 12; step++)
        {
            cpu.Signals = step is 3 or 5 ? ProcessorSignals.ReadStall : ProcessorSignals.None;
            cpu.StepCycle();
            ProcessorCycle cycle = cpu.LastCycle;
            cpu.IsHeld.Should().Be(cycle.IsStalled, $"cycle {step} on {variant}");
            if (cpu.IsHeld)
            {
                if (step == 3) { sawHeldWrite = true; }
                else { sawHeldRead = true; }
            }
        }

        sawHeldRead.Should().BeTrue();
        sawHeldWrite.Should().Be(variant != ProcessorVariant.Mos6502);
        cpu.IsHeld.Should().BeFalse();
    }

    private static RecordingBus<ushort, byte> Memory()
    {
        RecordingBus<ushort, byte> bus = new();
        Array.Fill(bus.Memory, (byte)0xEA);
        bus.Memory[0xFFFE] = 0;
        bus.Memory[0xFFFF] = 0x30;
        bus.Memory[0xFFFC] = 0;
        bus.Memory[0xFFFD] = 0x40;
        bus.Memory[0xFFFA] = 0;
        bus.Memory[0xFFFB] = 0x50;
        return bus;
    }

    private static Processor<RecordingBus<ushort, byte>> Create(RecordingBus<ushort, byte> bus, ProcessorVariant variant)
    {
        Processor<RecordingBus<ushort, byte>> cpu = new(bus, variant);
        ProcessorRegisters registers = cpu.Registers;
        registers.ProgramCounter = 0x200;
        cpu.Registers = registers;
        return cpu;
    }
}
