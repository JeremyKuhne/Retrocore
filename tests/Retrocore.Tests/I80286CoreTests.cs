// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;

namespace Retrocore.Tests;

/// <summary>
///  The 80286 core's reset, queue, wait states, HOLD, interrupts, HLT, WAIT, real-mode exceptions, snapshots and
///  differences from the 8086, from Intel's 80286 Programmer's Reference Manual (210498-005) and Hardware Reference
///  Manual (210760-002).
/// </summary>
[TestClass]
public class I80286CoreTests
{
    private const uint Program = 0x1_0000;

    /// <summary>
    ///  RESET starts the processor in real mode at <c>$FFFFF0</c>, 16 bytes from the end of memory, and the first far
    ///  jump leaves the top of memory behind.
    /// </summary>
    [TestMethod]
    public void ResetStartsAtTheTopOfMemory()
    {
        I80286TestBus bus = new();

        // JMP $F000:$E05B
        byte[] jump = [0xEA, 0x5B, 0xE0, 0x00, 0xF0];
        jump.CopyTo(bus.Memory, 0x1F_FFF0);
        I80286Processor<I80286TestBus> cpu = new(bus);
        cpu.Registers.Should().Be(new I80286Registers { CS = 0xF000, IP = 0xFFF0 });
        cpu.GetSegment(I80286Segment.Code).Base.Should().Be(0xFF_0000);
        cpu.InterruptDescriptorTable.Should().Be(new I80286TableRegister(0, 0x3FF));
        cpu.IsProtected.Should().BeFalse();
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        bus.Cycles[0].Address.Should().Be(0xFF_FFF0);
        bus.Cycles[0].Access.Should().Be(new I80286BusAccess(I80286BusCycle.Fetch, IsWord: true, IsLocked: false));
        cpu.GetSegment(I80286Segment.Code).Base.Should().Be(0xF_0000);
        cpu.Registers.IP.Should().Be(0xE05B);

        cpu.Registers = cpu.Registers with { AX = 0x1234, DS = 0x40, Flags = I80286Flags.InterruptEnable };
        cpu.Reset();
        cpu.Registers.Should().Be(new I80286Registers { AX = 0x1234, CS = 0xF000, IP = 0xFFF0 });
    }

    /// <summary>
    ///  RESET leaves the registers alone that the manual doesn't say it sets.
    /// </summary>
    [TestMethod]
    public void ResetKeepsTheGlobalTable()
    {
        // LGDT [$0100]
        I80286Processor<I80286TestBus> cpu = Create(0x0F, 0x01, 0x16, 0x00, 0x01);
        cpu.Bus.SetWord(0x2_0100, 0x1234);
        cpu.Bus.SetWord(0x2_0102, 0x5678);
        cpu.StepInstruction();
        cpu.Reset();
        cpu.GlobalDescriptorTable.Should().Be(new I80286TableRegister(0x5678, 0x1234));
    }

    /// <summary>
    ///  The RESET line does the same, holds the processor while it is high, and is the only way out of protected mode.
    /// </summary>
    [TestMethod]
    public void ResetLineHoldsTheProcessor()
    {
        // MOV AX,1 / LMSW AX
        I80286Processor<I80286TestBus> cpu = Create(0xB8, 0x01, 0x00, 0x0F, 0x01, 0xF0, 0x90);
        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.IsProtected.Should().BeTrue();
        cpu.Signals = I80286Signals.Reset;
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.IsProtected.Should().BeFalse();
        cpu.Bus.Cycles.Clear();
        cpu.Run(20).Stop.Should().Be(StepStop.Waiting);
        cpu.Bus.Cycles.Should().BeEmpty();

        // The processor needs 38 CLK cycles before its first bus cycle, and doesn't see NMI meanwhile.
        cpu.Signals = I80286Signals.NonMaskableInterrupt;
        cpu.StepCycle();
        cpu.IsTakingInterrupt.Should().BeFalse();
        cpu.Signals = I80286Signals.None;
        cpu.Run(18);
        cpu.BusState.Should().Be(I80286BusState.Idle);
        cpu.StepCycle();
        cpu.BusState.Should().Be(I80286BusState.SendStatus);
        cpu.StepCycle();
        cpu.Bus.Cycles[0].Address.Should().Be(0xFF_FFF0);
        cpu.IsTakingInterrupt.Should().BeFalse();
    }

    /// <summary>
    ///  The queue holds six bytes at the most, also while an instruction that is too long waits to run.
    /// </summary>
    [TestMethod]
    public void QueueNeverOverflows()
    {
        // DIV BX twice, NOP twice, ten prefixes and a NOP
        byte[] prefixes = [.. Enumerable.Repeat((byte)0x26, 10)];
        I80286Processor<I80286TestBus> cpu = Create([0xF7, 0xF3, 0xF7, 0xF3, 0x90, 0x90, .. prefixes, 0x90]);
        cpu.Registers = cpu.Registers with { BX = 1 };
        for (int clock = 0; clock < 80; clock++)
        {
            cpu.StepCycle();
            cpu.QueueLength.Should().BeInRange(0, 6);
        }
    }

    /// <summary>
    ///  The three interrupts that come together are taken in the order of the Programmer's Reference Manual's table 9-4:
    ///  the single step, NMI, and INTR once IF is set again.
    /// </summary>
    [TestMethod]
    public void InterruptsHaveAnOrder()
    {
        // INC AX, and handlers that halt.
        I80286Processor<I80286TestBus> cpu = Create(0x40, 0x90);
        SetVector(cpu, 1, 0xF000, 0x0100);
        SetVector(cpu, 2, 0xF000, 0x0200);
        cpu.Bus.Memory[0xF_0100] = 0xF4;
        cpu.Bus.Memory[0xF_0200] = 0xF4;
        cpu.Registers = cpu.Registers with { Flags = I80286Flags.Trap | I80286Flags.InterruptEnable };
        while (cpu.IsInstructionBoundary) { cpu.StepCycle(); }
        cpu.Signals = I80286Signals.NonMaskableInterrupt | I80286Signals.InterruptRequest;
        while (!cpu.IsHalted) { cpu.StepCycle(); }
        cpu.Registers.IP.Should().Be(0x0201);
        Stack(cpu, 0).Should().Be(0x0100, "NMI came before the single step's handler began");
        Stack(cpu, 3).Should().Be(1);
        cpu.Bus.Cycles.Should().NotContain(cycle => cycle.Access.Cycle == I80286BusCycle.InterruptAcknowledge);
    }

    /// <summary>
    ///  HOLD waits for the second of the two interrupt acknowledge cycles.
    /// </summary>
    [TestMethod]
    public void HoldWaitsForBothAcknowledges()
    {
        I80286Processor<I80286TestBus> cpu = Create(0x90, 0x90);
        cpu.Registers = cpu.Registers with { Flags = I80286Flags.InterruptEnable };
        cpu.Signals = I80286Signals.InterruptRequest;
        while (cpu.BusCycle != I80286BusCycle.InterruptAcknowledge) { cpu.StepCycle(); }
        cpu.Signals = I80286Signals.Hold;
        while (!cpu.IsHoldAcknowledged) { cpu.StepCycle(); }
        cpu.Bus.Cycles.Count(cycle => cycle.Access.Cycle == I80286BusCycle.InterruptAcknowledge).Should().Be(2);
    }

    /// <summary>
    ///  StepInstruction says that an interrupt was entered also when its budget lets it see only the end of that.
    /// </summary>
    [TestMethod]
    public void SmallStepsReportInterrupts()
    {
        I80286Processor<I80286TestBus> cpu = Create(0xCD, 0x20);
        cpu.Registers = cpu.Registers with { Flags = I80286Flags.InterruptEnable };
        cpu.Signals = I80286Signals.InterruptRequest;
        StepStop stop = StepStop.BudgetExhausted;
        while (cpu.Registers.CS != 0) { stop = cpu.StepInstruction(1).Stop; }
        while (stop == StepStop.BudgetExhausted) { stop = cpu.StepInstruction(1).Stop; }
        stop.Should().Be(StepStop.InterruptEntered);
    }

    /// <summary>
    ///  The queue holds six bytes and is filled by words, after a byte when the program starts at an odd address.
    /// </summary>
    [TestMethod]
    public void QueueFillsByWords()
    {
        // DIV BX leaves the bus free long enough to fill the queue and decode three instructions.
        I80286Processor<I80286TestBus> cpu = Create([0x90, 0xF7, 0xF3, .. Enumerable.Repeat((byte)0x90, 20)]);
        cpu.Registers = cpu.Registers with { IP = 1, AX = 100, BX = 10 };
        cpu.Run(20);
        cpu.IsInstructionBoundary.Should().BeFalse();
        cpu.QueueLength.Should().BeInRange(5, 6);
        cpu.Bus.Cycles[0].Address.Should().Be(Program + 1);
        cpu.Bus.Cycles[0].Access.IsWord.Should().BeFalse();
        cpu.Bus.Cycles.Skip(1).Should().OnlyContain(cycle => cycle.Access.IsWord && (cycle.Address & 1) == 0);

        // DIV's two bytes, three NOPs decoded, and the queue.
        cpu.Bus.Cycles.Sum(cycle => cycle.Access.IsWord ? 2 : 1).Should().Be(2 + 3 + cpu.QueueLength);
    }

    /// <summary>
    ///  A bus cycle takes two clocks, Ts and Tc, and one more Tc for each wait state the bus asks for.
    /// </summary>
    /// <param name="waits">The wait states.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(3)]
    public void BusWaitStatesRepeatTc(int waits)
    {
        I80286Processor<I80286TestBus> cpu = Create(0x90, 0x90, 0x90, 0x90);
        cpu.Bus.WaitClocks = waits;
        while (cpu.BusState != I80286BusState.SendStatus) { cpu.StepCycle(); }
        for (int clock = 0; clock <= waits; clock++)
        {
            cpu.StepCycle();
            cpu.BusState.Should().Be(I80286BusState.PerformCommand);
            cpu.BusCycle.Should().Be(I80286BusCycle.Fetch);
        }

        cpu.StepCycle();
        cpu.BusState.Should().Be(I80286BusState.SendStatus, "the next fetch follows at once");
    }

    /// <summary>
    ///  READY# high holds the bus cycle until it goes low.
    /// </summary>
    [TestMethod]
    public void NotReadyHoldsTheCycle()
    {
        I80286Processor<I80286TestBus> cpu = Create(0x90, 0x90, 0x90, 0x90);
        cpu.Signals = I80286Signals.NotReady;
        cpu.Run(50);
        cpu.BusState.Should().Be(I80286BusState.PerformCommand);
        cpu.Bus.Cycles.Should().HaveCount(1);
        cpu.Signals = I80286Signals.None;
        cpu.StepCycle();
        cpu.BusState.Should().Be(I80286BusState.PerformCommand);
        cpu.StepCycle();
        cpu.BusState.Should().Be(I80286BusState.SendStatus);
    }

    /// <summary>
    ///  A word at an odd address takes two byte cycles, the low byte first, which HOLD doesn't part.
    /// </summary>
    [TestMethod]
    public void OddWordsMoveAsBytes()
    {
        // MOV AX,[$0011]
        I80286Processor<I80286TestBus> cpu = Create(0xA1, 0x11, 0x00, 0x90, 0x90, 0x90);
        cpu.Bus.SetWord(0x2_0011, 0x1234);
        while (cpu.BusCycle != I80286BusCycle.MemoryRead) { cpu.StepCycle(); }
        cpu.Signals = I80286Signals.Hold;
        while (!cpu.IsHoldAcknowledged) { cpu.StepCycle(); }
        cpu.Bus.Cycles.Where(cycle => cycle.Access.Cycle == I80286BusCycle.MemoryRead).Should().Equal(
            (0x2_0011u, new I80286BusAccess(I80286BusCycle.MemoryRead, IsWord: false, IsLocked: false), (ushort)0x34),
            (0x2_0012u, new I80286BusAccess(I80286BusCycle.MemoryRead, IsWord: false, IsLocked: false), (ushort)0x12));

        cpu.StepInstruction();
        cpu.Registers.AX.Should().Be(0x1234, "the execution unit goes on without the bus");
    }

    /// <summary>
    ///  HOLD gets the bus after the bus cycle in progress, but not between the cycles of an
    ///  instruction with a LOCK prefix. Nothing uses the bus until it goes low.
    /// </summary>
    /// <param name="isLocked">Whether the instruction has the prefix.</param>
    /// <param name="writes">The writes before HLDA.</param>
    [TestMethod]
    [DataRow(false, 0)]
    [DataRow(true, 1)]
    public void HoldTakesTheBusBetweenCycles(bool isLocked, int writes)
    {
        // ADD [BX],AL, with a NOP or LOCK before it.
        I80286Processor<I80286TestBus> cpu = Create([isLocked ? (byte)0xF0 : (byte)0x90, 0x00, 0x07, .. Enumerable.Repeat((byte)0x90, 100)]);
        while (cpu.BusCycle != I80286BusCycle.MemoryRead) { cpu.StepCycle(); }
        cpu.Signals = I80286Signals.Hold;
        while (!cpu.IsHoldAcknowledged) { cpu.StepCycle(); }
        cpu.Bus.Cycles.Count(cycle => cycle.Access.Cycle == I80286BusCycle.MemoryWrite).Should().Be(writes);
        int cycles = cpu.Bus.Cycles.Count;
        cpu.Run(100);
        cpu.IsHoldAcknowledged.Should().BeTrue();
        cpu.Bus.Cycles.Should().HaveCount(cycles);
        cpu.Signals = I80286Signals.None;
        cpu.Run(2);
        cpu.IsHoldAcknowledged.Should().BeFalse();
        cpu.Run(20);
        cpu.Bus.Cycles.Count(cycle => cycle.Access.Cycle == I80286BusCycle.MemoryWrite).Should().Be(1);
        cpu.Bus.Cycles.Should().HaveCountGreaterThan(cycles);
    }

    /// <summary>
    ///  A halted processor gives up the bus and stays halted.
    /// </summary>
    [TestMethod]
    public void HoldTakesTheBusFromHalt()
    {
        I80286Processor<I80286TestBus> cpu = Create(0xF4);
        cpu.Run(50);
        cpu.IsHalted.Should().BeTrue();

        // HLDA takes two and a half clocks at least, and goes away in one and a half.
        cpu.Signals = I80286Signals.Hold;
        cpu.Run(2);
        cpu.IsHoldAcknowledged.Should().BeFalse();
        cpu.StepCycle();
        cpu.IsHoldAcknowledged.Should().BeTrue();
        cpu.Signals = I80286Signals.None;
        cpu.StepCycle();
        cpu.IsHoldAcknowledged.Should().BeTrue();
        cpu.StepCycle();
        cpu.IsHoldAcknowledged.Should().BeFalse();
        cpu.IsHalted.Should().BeTrue();
    }

    /// <summary>
    ///  INTR waits for the instruction after STI, runs two acknowledge cycles, the first locked to the second, and jumps
    ///  through the vector the second one reads.
    /// </summary>
    [TestMethod]
    public void MaskableInterruptTakesItsVector()
    {
        // STI / NOP / NOP
        I80286Processor<I80286TestBus> cpu = Create(0xFB, 0x90, 0x90);
        SetVector(cpu, 8, 0xF000, 0xFEA5);
        cpu.Bus.InterruptVector = 8;
        cpu.Signals = I80286Signals.InterruptRequest;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired, "STI");
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired, "the instruction after STI runs before the interrupt");
        cpu.IsTakingInterrupt.Should().BeTrue();
        cpu.Signals = I80286Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Bus.Cycles.Where(cycle => cycle.Access.Cycle == I80286BusCycle.InterruptAcknowledge)
            .Select(cycle => cycle.Access.IsLocked).Should().Equal(true, false);

        I80286Registers registers = cpu.Registers;
        (registers.CS, registers.IP).Should().Be(((ushort)0xF000, (ushort)0xFEA5));
        registers.Flags.Should().Be(I80286Flags.None);
        Stack(cpu, 0).Should().Be(2, "IP is after the first NOP");
        Stack(cpu, 1).Should().Be(0x1000);
        Stack(cpu, 2).Should().Be(0x0202, "bits 12 to 15 are clear in real mode");
    }

    /// <summary>
    ///  Nothing interrupts between a load of SS and the next instruction, which loads SP.
    /// </summary>
    [TestMethod]
    public void SegmentLoadHoldsOffInterrupts()
    {
        // NOP / MOV SS,AX / MOV SP,BX
        I80286Processor<I80286TestBus> cpu = Create(0x90, 0x8E, 0xD0, 0x8B, 0xE3);
        cpu.Registers = cpu.Registers with { AX = 0x5000, BX = 0x0100 };
        SetVector(cpu, 2, 0xF000, 0x0000);
        cpu.StepInstruction();
        while (cpu.IsInstructionBoundary) { cpu.StepCycle(); }
        cpu.Signals = I80286Signals.NonMaskableInterrupt;
        cpu.StepInstruction();
        cpu.Registers.SS.Should().Be(0x5000);
        cpu.IsTakingInterrupt.Should().BeFalse();
        cpu.StepInstruction();
        cpu.IsTakingInterrupt.Should().BeTrue();
        cpu.StepInstruction();
        cpu.Registers.SP.Should().Be(0x00FA);
        cpu.Bus.Memory[0x5_00FA].Should().Be(5);
    }

    /// <summary>
    ///  NMI takes vector 2 though IF is clear, not again while it stays high, and a second edge waits for IRET.
    /// </summary>
    [TestMethod]
    public void NmiWaitsForTheReturn()
    {
        I80286Processor<I80286TestBus> cpu = Create(0x90, 0x90, 0x90);
        SetVector(cpu, 2, 0xF000, 0x0000);
        byte[] handler = [0x90, 0x90, 0xCF];
        handler.CopyTo(cpu.Bus.Memory, 0xF_0000);
        cpu.StepInstruction();
        cpu.Signals = I80286Signals.NonMaskableInterrupt;
        while (!cpu.IsTakingInterrupt) { cpu.StepInstruction(); }
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
        for (int count = 0; count < 3; count++) { cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired); }
        cpu.Registers.CS.Should().Be(0x1000);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired, "the line has stayed high since");

        cpu.Signals = I80286Signals.None;
        cpu.StepCycle();
        cpu.Signals = I80286Signals.NonMaskableInterrupt;
        while (cpu.Registers.CS != 0xF000) { cpu.StepInstruction(); }
        cpu.Signals = I80286Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Signals = I80286Signals.NonMaskableInterrupt;
        for (int count = 0; count < 2; count++) { cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired); }
        cpu.Registers.CS.Should().Be(0x1000);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered, "IRET lets the next one in");
    }

    /// <summary>
    ///  TF interrupts through vector 1 after an instruction, and the handler runs with it clear.
    /// </summary>
    [TestMethod]
    public void TrapFlagInterruptsAfterAnInstruction()
    {
        // INC AX
        I80286Processor<I80286TestBus> cpu = Create(0x40, 0x90);
        SetVector(cpu, 1, 0xF000, 0x0000);
        cpu.Registers = cpu.Registers with { Flags = I80286Flags.Trap };
        cpu.StepInstruction();
        cpu.Registers.AX.Should().Be(1);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
        cpu.Registers.Flags.Should().Be(I80286Flags.None);
        Stack(cpu, 0).Should().Be(1);
        ((I80286Flags)Stack(cpu, 2) & I80286Flags.Trap).Should().Be(I80286Flags.Trap);
    }

    /// <summary>
    ///  TF traps at the first instruction of an exception's handler, as it does for INT's (Programmer's Reference Manual,
    ///  appendix C, item 12).
    /// </summary>
    /// <param name="program">The instruction.</param>
    /// <param name="vector">Its interrupt.</param>
    [TestMethod]
    [DataRow(new byte[] { 0xF6, 0xF1 }, 0, DisplayName = "DIV CL")]
    [DataRow(new byte[] { 0xCD, 0x20 }, 0x20, DisplayName = "INT $20")]
    public void TrapFlagStepsIntoAHandler(byte[] program, int vector)
    {
        I80286Processor<I80286TestBus> cpu = Create(program);
        SetVector(cpu, 1, 0xF000, 0x0100);
        SetVector(cpu, vector, 0xF000, 0x0200);
        cpu.Bus.Memory[0xF_0100] = 0xF4;
        cpu.Bus.Memory[0xF_0200] = 0xF4;
        cpu.Registers = cpu.Registers with { Flags = I80286Flags.Trap };
        while (!cpu.IsHalted) { cpu.StepCycle(); }
        cpu.Registers.IP.Should().Be(0x0101);
        Stack(cpu, 0).Should().Be(0x0200);
        Stack(cpu, 1).Should().Be(0xF000);
    }

    /// <summary>
    ///  HLT stops the processor until an interrupt, which returns to the instruction after it.
    /// </summary>
    [TestMethod]
    public void HaltWaitsForAnInterrupt()
    {
        I80286Processor<I80286TestBus> cpu = Create(0xF4, 0x90);
        SetVector(cpu, 0x20, 0xF000, 0x0000);
        cpu.Registers = cpu.Registers with { Flags = I80286Flags.InterruptEnable };
        while (!cpu.IsHalted) { cpu.StepCycle(); }
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.Run(1000).Stop.Should().Be(StepStop.Waiting);
        cpu.Signals = I80286Signals.InterruptRequest;
        while (cpu.Registers.CS != 0xF000) { cpu.StepInstruction().Stop.Should().NotBe(StepStop.BudgetExhausted); }
        Stack(cpu, 0).Should().Be(1);
    }

    /// <summary>
    ///  WAIT holds the processor while the 80287 is busy, lets interrupts in, and takes its error as interrupt 16.
    /// </summary>
    [TestMethod]
    public void WaitHoldsForTheCoprocessor()
    {
        I80286Processor<I80286TestBus> cpu = Create(0x9B, 0x40, 0x9B);
        SetVector(cpu, 0x20, 0xF000, 0x0000);
        SetVector(cpu, 16, 0xF000, 0x0010);
        cpu.Bus.Memory[0xF_0000] = 0xCF;
        cpu.Registers = cpu.Registers with { Flags = I80286Flags.InterruptEnable };
        cpu.Signals = I80286Signals.Busy;
        cpu.Run(500);
        cpu.Registers.AX.Should().Be(0);
        cpu.Signals = I80286Signals.Busy | I80286Signals.InterruptRequest;
        while (cpu.Registers.CS != 0xF000) { cpu.StepInstruction(); }
        Stack(cpu, 0).Should().Be(0, "the interrupt returns to WAIT");
        cpu.Signals = I80286Signals.None;
        while (cpu.Registers.AX == 0) { cpu.StepInstruction(); }
        cpu.Signals = I80286Signals.CoprocessorError;
        while (cpu.Registers.CS != 0xF000) { cpu.StepInstruction(); }
        cpu.Registers.IP.Should().Be(0x0010);
        Stack(cpu, 0).Should().Be(2);
    }

    /// <summary>
    ///  WAIT tests the 80287's error only while EM is clear.
    /// </summary>
    /// <param name="emulates">Whether EM is set.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void WaitIgnoresTheErrorWhenEmulating(bool emulates)
    {
        // LMSW AX / WAIT / HLT
        I80286Processor<I80286TestBus> cpu = Create(0x0F, 0x01, 0xF0, 0x9B, 0xF4);
        SetVector(cpu, 16, 0xF000, 0x0000);
        cpu.Bus.Memory[0xF_0000] = 0xF4;
        cpu.Registers = cpu.Registers with { AX = (ushort)(emulates ? 4 : 0) };
        cpu.Signals = I80286Signals.CoprocessorError;
        while (!cpu.IsHalted) { cpu.StepCycle(); }
        cpu.Registers.CS.Should().Be(emulates ? (ushort)0x1000 : (ushort)0xF000);
    }

    /// <summary>
    ///  The machine status word's MP, EM and TS bits have WAIT and ESC take interrupt 7.
    /// </summary>
    /// <param name="status">The machine status word.</param>
    /// <param name="opcode">WAIT, or an ESC on a register.</param>
    /// <param name="traps">Whether the instruction traps.</param>
    [TestMethod]
    [DataRow(0x0, (byte)0x9B, false)]
    [DataRow(0x2, (byte)0x9B, false)]
    [DataRow(0x8, (byte)0x9B, false)]
    [DataRow(0xA, (byte)0x9B, true)]
    [DataRow(0x6, (byte)0x9B, false)]
    [DataRow(0x0, (byte)0xD8, false)]
    [DataRow(0x4, (byte)0xD8, true)]
    [DataRow(0x8, (byte)0xD8, true)]
    public void MissingCoprocessorTraps(int status, byte opcode, bool traps)
    {
        // LMSW AX, then the instruction.
        I80286Processor<I80286TestBus> cpu = Create(0x0F, 0x01, 0xF0, opcode, 0xC0);
        SetVector(cpu, 7, 0xF000, 0x0000);
        cpu.Registers = cpu.Registers with { AX = (ushort)status };
        cpu.StepInstruction();
        ((int)cpu.MachineStatus).Should().Be(status);
        cpu.StepInstruction();
        cpu.Registers.CS.Should().Be(traps ? (ushort)0xF000 : (ushort)0x1000);
        if (traps) { Stack(cpu, 0).Should().Be(3); }
    }

    /// <summary>
    ///  An ESC gives the 80287 its opcode and where it and its operand are, through ports <c>$F8</c> and <c>$FC</c>.
    /// </summary>
    [TestMethod]
    public void EscapeWritesTheCoprocessorsPorts()
    {
        // FLD DWORD PTR ES:[$1234]
        I80286Processor<I80286TestBus> cpu = Create(0x26, 0xD9, 0x06, 0x34, 0x12, 0x90);
        cpu.StepInstruction();
        cpu.Run(20);
        cpu.Bus.Cycles.Where(cycle => cycle.Access.Cycle == I80286BusCycle.IoWrite)
            .Select(cycle => (cycle.Address, cycle.Value)).Should().Equal(
                (0xF8u, (ushort)0x06D9),
                (0xFCu, (ushort)0),
                (0xFCu, (ushort)0x1000),
                (0xFCu, (ushort)0x1234),
                (0xFCu, (ushort)0x3000));
    }

    /// <summary>
    ///  An ESC sends its command once, though the 80287 is busy as soon as it has it; the next one waits.
    /// </summary>
    [TestMethod]
    public void EscapeLooksAtTheCoprocessorOnce()
    {
        // FLD DWORD PTR [$1234] / FLD1
        I80286Processor<I80286TestBus> cpu = Create(0xD9, 0x06, 0x34, 0x12, 0xD9, 0xE8, 0x90);
        while (cpu.BusCycle != I80286BusCycle.IoWrite) { cpu.StepCycle(); }
        cpu.Signals = I80286Signals.Busy | I80286Signals.CoprocessorError;
        cpu.Run(200);
        cpu.Bus.Cycles.Count(cycle => cycle.Access.Cycle == I80286BusCycle.IoWrite).Should().Be(5);
        cpu.Signals = I80286Signals.None;
        cpu.Run(30);
        cpu.Bus.Cycles.Count(cycle => cycle.Access.Cycle == I80286BusCycle.IoWrite).Should().Be(8);
    }

    /// <summary>
    ///  The control instructions of the 80287 that don't wait run while it is busy and has an error to report.
    /// </summary>
    /// <param name="first">The first byte.</param>
    /// <param name="second">The second.</param>
    /// <param name="waits">Whether the instruction waits.</param>
    [TestMethod]
    [DataRow(0xD9, 0x37, false, DisplayName = "FNSTENV [BX]")]
    [DataRow(0xD9, 0x3F, false, DisplayName = "FNSTCW [BX]")]
    [DataRow(0xDD, 0x37, false, DisplayName = "FNSAVE [BX]")]
    [DataRow(0xDD, 0x3F, false, DisplayName = "FNSTSW [BX]")]
    [DataRow(0xDF, 0xE0, false, DisplayName = "FNSTSW AX")]
    [DataRow(0xDB, 0xE2, false, DisplayName = "FNCLEX")]
    [DataRow(0xDB, 0xE3, false, DisplayName = "FNINIT")]
    [DataRow(0xDB, 0xE4, false, DisplayName = "FSETPM")]
    [DataRow(0xD9, 0x2F, true, DisplayName = "FLDCW [BX]")]
    [DataRow(0xD9, 0xF0, true, DisplayName = "F2XM1")]
    [DataRow(0xDB, 0x37, true, DisplayName = "FSTENV's operand with another opcode")]
    public void ControlInstructionsDontWait(int first, int second, bool waits)
    {
        I80286Processor<I80286TestBus> cpu = Create((byte)first, (byte)second, 0xF4);
        SetVector(cpu, 16, 0xF000, 0x0000);
        cpu.Bus.Memory[0xF_0000] = 0xF4;
        cpu.Signals = I80286Signals.CoprocessorError;
        while (!cpu.IsHalted) { cpu.StepCycle(); }
        cpu.Registers.CS.Should().Be(waits ? (ushort)0xF000 : (ushort)0x1000);

        cpu = Create((byte)first, (byte)second, 0xF4);
        cpu.Signals = I80286Signals.Busy;
        cpu.Run(200);
        cpu.IsHalted.Should().Be(!waits);
    }

    /// <summary>
    ///  Real mode's exceptions return to the instruction that made them, prefixes included.
    /// </summary>
    /// <param name="program">The instruction, with AX, CX and DX zero and BX <c>$FFFF</c>.</param>
    /// <param name="vector">The exception.</param>
    [TestMethod]
    [DataRow(new byte[] { 0xF6, 0xF1 }, 0, DisplayName = "DIV CL")]
    [DataRow(new byte[] { 0x62, 0x06, 0x00, 0x01 }, 5, DisplayName = "BOUND AX,[$0100]")]
    [DataRow(new byte[] { 0x0F, 0xFF }, 6, DisplayName = "an undefined opcode")]
    [DataRow(new byte[] { 0x0F, 0x00, 0xD8 }, 6, DisplayName = "LTR AX")]
    [DataRow(new byte[] { 0x63, 0xC0 }, 6, DisplayName = "ARPL AX,AX")]
    [DataRow(new byte[] { 0x26, 0x8B, 0x07 }, 13, DisplayName = "MOV AX,ES:[BX], a word at $FFFF")]
    [DataRow(
        new byte[] { 0x26, 0x26, 0x26, 0x26, 0x26, 0x26, 0x26, 0x26, 0x26, 0x26, 0x90 },
        13,
        DisplayName = "11 bytes")]
    public void ExceptionsReturnToTheInstruction(byte[] program, int vector)
    {
        I80286Processor<I80286TestBus> cpu = Create([0x90, .. program]);
        cpu.Bus.SetWord(0x2_0100, 1);
        cpu.Bus.SetWord(0x2_0102, 2);
        for (int index = 0; index < 32; index++) { SetVector(cpu, index, 0xF000, (ushort)index); }
        cpu.Registers = cpu.Registers with { BX = 0xFFFF };
        cpu.StepInstruction();
        for (int count = 0; count < 3 && cpu.Registers.CS != 0xF000; count++) { cpu.StepInstruction(); }
        cpu.Registers.IP.Should().Be((ushort)vector);
        Stack(cpu, 0).Should().Be(1);
        cpu.Registers.SP.Should().Be(0x00FA);
    }

    /// <summary>
    ///  An interrupt whose vector is past the table's limit is a double fault, and shuts the processor down when that
    ///  one's vector is past it too.
    /// </summary>
    [TestMethod]
    public void VectorPastTheTableIsADoubleFault()
    {
        // LIDT [$0100] / INT $40
        byte[] program = [0x0F, 0x01, 0x1E, 0x00, 0x01, 0xCD, 0x40];
        I80286Processor<I80286TestBus> cpu = Create(program);
        SetVector(cpu, 8, 0xF000, 0x0008);
        cpu.Bus.SetWord(0x2_0100, 0x00FF);
        cpu.StepInstruction();
        cpu.StepInstruction();
        if (cpu.Registers.CS != 0xF000) { cpu.StepInstruction(); }
        (cpu.Registers.CS, cpu.Registers.IP).Should().Be(((ushort)0xF000, (ushort)0x0008));
        Stack(cpu, 0).Should().Be(5);

        cpu = Create(program);
        cpu.Bus.SetWord(0x2_0100, 0x001F);
        cpu.Run(200).Stop.Should().Be(StepStop.Waiting);
        cpu.IsShutDown.Should().BeTrue();
    }

    /// <summary>
    ///  An interrupt stops a repeated string instruction between elements, and IRET takes it up again.
    /// </summary>
    [TestMethod]
    public void InterruptedStringInstructionResumes()
    {
        // ES: REP MOVSB / HLT
        I80286Processor<I80286TestBus> cpu = Create(0x26, 0xF3, 0xA4, 0xF4);
        SetVector(cpu, 0x20, 0xF000, 0x0000);
        cpu.Bus.Memory[0xF_0000] = 0xCF;
        for (int index = 0; index < 40; index++) { cpu.Bus.Memory[0x3_0100 + index] = (byte)(index + 1); }
        cpu.Registers = cpu.Registers with { SI = 0x0100, CX = 40, Flags = I80286Flags.InterruptEnable };
        cpu.Run(80);
        cpu.Signals = I80286Signals.InterruptRequest;
        while (cpu.Registers.CS != 0xF000) { cpu.StepInstruction(); }
        cpu.Signals = I80286Signals.None;
        Stack(cpu, 0).Should().Be(0, "IP is back at the first prefix");
        cpu.Registers.CX.Should().BeInRange(1, 39);
        while (!cpu.IsHalted) { cpu.StepInstruction(); }
        cpu.Registers.CX.Should().Be(0);
        cpu.Bus.Memory.AsSpan(0x3_0000, 40).ToArray().Should().Equal(Enumerable.Range(1, 40).Select(value => (byte)value));
        cpu.Bus.Memory[0x3_0028].Should().Be(0);
    }

    /// <summary>
    ///  A repeated instruction moves every element, whichever of its clocks INTR is there for, and one that has stopped for
    ///  INTR gets its interrupt.
    /// </summary>
    [TestMethod]
    public void WithdrawnRequestLosesNoElements()
    {
        int interrupts = 0;
        for (int clock = 20; clock < 60; clock++)
        {
            // REP MOVSB / HLT
            I80286Processor<I80286TestBus> cpu = Create(0xF3, 0xA4, 0xF4);
            SetVector(cpu, 0x20, 0xF000, 0x0000);
            cpu.Bus.Memory[0xF_0000] = 0xCF;
            cpu.Registers = cpu.Registers with { CX = 20, Flags = I80286Flags.InterruptEnable };
            cpu.Run((ulong)clock);
            cpu.Signals = I80286Signals.InterruptRequest;
            cpu.StepCycle();
            cpu.Signals = I80286Signals.None;
            while (!cpu.IsHalted) { cpu.StepCycle(); }
            cpu.Registers.CX.Should().Be(0);
            cpu.Registers.DI.Should().Be(20);
            if (cpu.Bus.Cycles.Any(cycle => cycle.Access.Cycle == I80286BusCycle.InterruptAcknowledge))
            {
                interrupts++;
            }
        }

        interrupts.Should().BeInRange(1, 39, "only some clocks end an element");
    }

    /// <summary>
    ///  PUSH SP stores the value SP had before the push, which is how software tells the 80286 from the 8086, and a
    ///  shift uses only five bits of its count.
    /// </summary>
    [TestMethod]
    public void DiffersFromThe8086()
    {
        // PUSH SP / SHL AX,CL
        I80286Processor<I80286TestBus> cpu = Create(0x54, 0xD3, 0xE0);
        cpu.Registers = cpu.Registers with { AX = 1, CX = 0x21 };
        cpu.StepInstruction();
        cpu.StepInstruction();
        Stack(cpu, 0).Should().Be(0x0100);
        cpu.Registers.AX.Should().Be(2);
    }

    /// <summary>
    ///  Every address has 24 bits: a segment near the end of the first megabyte reaches past it.
    /// </summary>
    [TestMethod]
    public void AddressesPassAMegabyte()
    {
        // MOV AX,[$0010]
        I80286Processor<I80286TestBus> cpu = Create(0xA1, 0x10, 0x00);
        cpu.Registers = cpu.Registers with { DS = 0xFFFF };
        cpu.Bus.SetWord(0x10_0000, 0x1234);
        cpu.StepInstruction();
        cpu.Registers.AX.Should().Be(0x1234);
    }

    /// <summary>
    ///  Replacing registers between instructions keeps the queues, unless they move the program.
    /// </summary>
    /// <param name="moves">Whether IP changes.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ReplacedRegistersKeepTheQueues(bool moves)
    {
        // Three times INC CX, then INC DX.
        I80286Processor<I80286TestBus> cpu = Create(0x41, 0x41, 0x41, 0x42, 0x90, 0x90);
        cpu.StepInstruction();
        int queued = cpu.QueueLength;
        cpu.Registers = cpu.Registers with { CX = 0x100, IP = (ushort)(moves ? 3 : 1) };
        cpu.QueueLength.Should().Be(moves ? 0 : queued);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        (cpu.Registers.CX, cpu.Registers.DX).Should().Be(moves ? ((ushort)0x100, (ushort)1) : ((ushort)0x101, (ushort)0));
    }

    /// <summary>
    ///  StepInstruction runs exactly one instruction, also one that ends in the clock it starts in.
    /// </summary>
    [TestMethod]
    public void StepsOneInstructionAtATime()
    {
        // JMP to the next, INC AX, JMP to the next, INC AX
        I80286Processor<I80286TestBus> cpu = Create(0xEB, 0x00, 0x40, 0xE9, 0x00, 0x00, 0x40, 0x90);
        foreach (int next in (int[])[2, 3, 6, 7, 8])
        {
            cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
            cpu.Registers.IP.Should().Be((ushort)next);
        }

        cpu.Registers.AX.Should().Be(2);
    }

    /// <summary>
    ///  Mixed instruction streams preserve every clock of execution and bus activity across queue wraps and flushes.
    /// </summary>
    [TestMethod]
    public void MixedProgramsMatchTheOriginalClockTrace()
    {
        // Each group below is a complete instruction or short sequence. The seed, instruction mix and scheduled
        // signals are fixed so the trace can be compared to that of the original processor.
        byte[][] groups =
        [
            [0x90], [0x40], [0x4A], [0x51, 0x59], [0xB8, 0x34, 0x12], [0x69, 0xC0, 0x37, 0xB1],
            [0x83, 0xC0, 0xF6], [0x26, 0x83, 0x46, 0xFF, 0xF9], [0x0F, 0x01, 0xE0],
            [0xF6, 0xC0, 0x11], [0xF7, 0xC0, 0x55, 0xAA], [0xF7, 0xE3],
            [0xA1, 0x23, 0x00], [0xF0, 0x01, 0x06, 0x31, 0x00], [0xFF, 0x06, 0x31, 0x00],
            [0xB9, 0x03, 0x00, 0xF3, 0xAB], [0xEB, 0x01, 0xF4], [0xFF, 0x16, 0x00, 0x80], [0xCD, 0x20]
        ];

        Random random = new(286);
        using MemoryStream trace = new();
        using BinaryWriter writer = new(trace);
        for (int programIndex = 0; programIndex < 16; programIndex++)
        {
            List<byte> program = [0xFB];
            for (int index = 0; index < 128; index++)
            {
                program.AddRange(groups[random.Next(groups.Length)]);
            }

            program.Add(0xF4);
            I80286Processor<I80286TestBus> cpu = Create([.. program]);
            cpu.Registers = cpu.Registers with { BX = (ushort)random.Next(ushort.MaxValue + 1), BP = 0x0120 };
            cpu.Bus.WaitClocks = programIndex & 1;
            cpu.Bus.SetWord(0x2_8000, 0x8000);
            cpu.Bus.Memory[Program + 0x8000] = 0xC3;
            SetVector(cpu, 2, 0x5000, 0);
            SetVector(cpu, 0x20, 0x5000, 0);
            cpu.Bus.Memory[0x5_0000] = 0xCF;

            int cycles = 0;
            for (int clock = 0; !cpu.IsHalted && clock < 12_000; clock++)
            {
                cpu.Signals = (clock % 251) switch
                {
                    20 or 21 or 22 or 23 => I80286Signals.Hold,
                    41 or 42 => I80286Signals.NotReady,
                    52 => I80286Signals.NonMaskableInterrupt,
                    80 => I80286Signals.InterruptRequest,
                    _ => I80286Signals.None
                };

                cpu.StepCycle();
                I80286Registers registers = cpu.Registers;
                writer.Write(registers.AX);
                writer.Write(registers.BX);
                writer.Write(registers.CX);
                writer.Write(registers.DX);
                writer.Write(registers.SP);
                writer.Write(registers.BP);
                writer.Write(registers.SI);
                writer.Write(registers.DI);
                writer.Write(registers.CS);
                writer.Write(registers.IP);
                writer.Write((ushort)registers.Flags);
                writer.Write(cpu.IsInstructionNext);
                writer.Write(cpu.IsInstructionBoundary);
                writer.Write(cpu.IsInstructionEnd);
                writer.Write(cpu.IsTakingInterrupt);
                writer.Write(cpu.IsLastDataClock);
                writer.Write(cpu.QueueLength);
                writer.Write((byte)cpu.BusState);
                writer.Write((byte)cpu.BusCycle);
                writer.Write(cpu.BusAddress);
                writer.Write(cpu.BusData);
                writer.Write(cpu.Bus.Cycles.Count - cycles);
                while (cycles < cpu.Bus.Cycles.Count)
                {
                    (uint address, I80286BusAccess access, ushort value) = cpu.Bus.Cycles[cycles++];
                    writer.Write(address);
                    writer.Write((byte)access.Cycle);
                    writer.Write(access.IsLocked);
                    writer.Write(access.IsWord);
                    writer.Write(value);
                }
            }

            cpu.IsHalted.Should().BeTrue($"program {programIndex} must reach HLT");
        }

        Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(trace.GetBuffer().AsSpan(0, (int)trace.Length)))
            .Should().Be("8D8C5BD05994AFBB329FEA476880B33EC68D33800971C422FAC1E4033E9098CD");
    }

    /// <summary>
    ///  A snapshot taken in any clock of a few instructions carries on from there in another processor.
    /// </summary>
    [TestMethod]
    public void SnapshotResumesInAnyClock()
    {
        const int Clocks = 200;
        const int Further = 24;

        // MUL BX / ADD [$0011],AX / PUSHA / REP STOSB / INT $20
        I80286Processor<I80286TestBus> cpu = Create(0xF7, 0xE3, 0x01, 0x06, 0x11, 0x00, 0x60, 0xF3, 0xAA, 0xCD, 0x20);
        cpu.Registers = cpu.Registers with { AX = 0x1234, BX = 0x5678, CX = 5 };
        SetVector(cpu, 0x20, 0x5000, 0x0000);
        cpu.Bus.Memory[0x5_0000] = 0xF4;
        List<(I80286Registers, I80286BusState, uint, ushort, int)> expected = [];
        List<I80286Processor<I80286TestBus>> others = [];
        for (int clock = 0; clock < Clocks; clock++)
        {
            // Every seventh clock begins another processor, which has run something else, on a copy of the memory.
            if (clock % 7 == 0 && clock + Further <= Clocks)
            {
                I80286Processor<I80286TestBus> other = Create(0x61, 0x0F, 0x06);
                other.Run((ulong)clock);
                cpu.Bus.Memory.CopyTo(other.Bus.Memory, 0);
                other.RestoreState(cpu.CaptureState());
                others.Add(other);
            }

            cpu.StepCycle();
            expected.Add(State(cpu));
        }

        for (int index = 0; index < others.Count; index++)
        {
            for (int clock = 0; clock < Further; clock++)
            {
                others[index].StepCycle();
                State(others[index]).Should().Be(expected[7 * index + clock], $"clock {clock} after {7 * index}");
            }
        }

        cpu.IsHalted.Should().BeTrue();
        cpu.Bus.GetWord(0x2_0011).Should().Be(0x0060);
        Assert.ThrowsExactly<ArgumentException>(() => cpu.RestoreState(snapshot: default));

        static (I80286Registers, I80286BusState, uint, ushort, int) State(I80286Processor<I80286TestBus> cpu) =>
            (cpu.Registers, cpu.BusState, cpu.BusAddress, cpu.BusData, cpu.QueueLength);
    }

    /// <summary>
    ///  Registers are replaced only between instructions, and signals only with lines the processor has.
    /// </summary>
    [TestMethod]
    public void InvalidUsesThrow()
    {
        I80286Processor<I80286TestBus> cpu = Create(0xF7, 0xE3);
        cpu.Run(12);
        cpu.IsInstructionBoundary.Should().BeFalse();
        Assert.ThrowsExactly<InvalidOperationException>(() => cpu.Registers = default);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => cpu.Signals = (I80286Signals)0x80);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => cpu.StepInstruction(0));
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => cpu.GetSegment((I80286Segment)4));
        Assert.ThrowsExactly<InvalidOperationException>(() => cpu.RestoreBus(new()));

        // MOV AX,1 / LMSW AX: a selector has a descriptor in protected mode.
        cpu = Create(0xB8, 0x01, 0x00, 0x0F, 0x01, 0xF0);
        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.Registers = cpu.Registers with { AX = 5 };
        Assert.ThrowsExactly<InvalidOperationException>(() => cpu.Registers = cpu.Registers with { DS = 8 });
    }

    // A processor about to run a program at $1000:$0000, with data at $2000, the extra segment at $3000 and the stack
    // at $4000.
    private static I80286Processor<I80286TestBus> Create(params byte[] program)
    {
        I80286TestBus bus = new();
        program.CopyTo(bus.Memory, Program);
        return new(bus)
        {
            Registers = new() { CS = 0x1000, DS = 0x2000, ES = 0x3000, SS = 0x4000, SP = 0x0100 }
        };
    }

    private static void SetVector(I80286Processor<I80286TestBus> cpu, int vector, ushort segment, ushort offset)
    {
        cpu.Bus.SetWord((uint)vector * 4, offset);
        cpu.Bus.SetWord((uint)vector * 4 + 2, segment);
    }

    private static ushort Stack(I80286Processor<I80286TestBus> cpu, int index) =>
        cpu.Bus.GetWord((uint)((cpu.Registers.SS << 4) + cpu.Registers.SP + 2 * index));
}
