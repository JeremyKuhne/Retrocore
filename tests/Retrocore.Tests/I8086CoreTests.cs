// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;

namespace Retrocore.Tests;

/// <summary>
///  The 8086 and 8088 cores' reset, queue, wait states, interrupts, HLT, WAIT, snapshots and 8086-only behavior, from
///  Intel's 8086 Family User's Manual (9800722-03) and, where it is silent, SingleStepTests' 8088 documents.
/// </summary>
[TestClass]
public class I8086CoreTests
{
    private const uint Program = 0x1_0000;

    /// <summary>
    ///  RESET starts the processor at <c>$FFFF0</c>, with the segments but CS and the flags clear.
    /// </summary>
    /// <param name="model">The processor.</param>
    [TestMethod]
    [DataRow(I8086Model.I8088)]
    [DataRow(I8086Model.I8086)]
    public void ResetStartsAtTheTopOfMemory(I8086Model model)
    {
        I8086TestBus bus = new();

        // JMP $F000:$E05B
        byte[] jump = [0xEA, 0x5B, 0xE0, 0x00, 0xF0];
        jump.CopyTo(bus.Memory, 0xF_FFF0);
        I8086Processor<I8086TestBus> cpu = new(model, bus);
        cpu.Registers.CS.Should().Be(0xFFFF);
        cpu.Registers.IP.Should().Be(0);
        cpu.StepCycle();
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        bus.Cycles[0].Address.Should().Be(0xF_FFF0);
        bus.Cycles[0].Access.Should().Be(new I8086BusAccess(I8086BusCycle.Fetch, model == I8086Model.I8086, I8086Segment.Code, IsLocked: false));
        cpu.Registers.CS.Should().Be(0xF000);
        cpu.Registers.IP.Should().Be(0xE05B);

        cpu.Registers = cpu.Registers with { AX = 0x1234, DS = 0x40, Flags = I8086Flags.InterruptEnable };
        cpu.Reset();
        cpu.Registers.Should().Be(new I8086Registers { AX = 0x1234, CS = 0xFFFF });
    }

    /// <summary>
    ///  The RESET line does the same, and holds the processor while it is high.
    /// </summary>
    [TestMethod]
    public void ResetLineHoldsTheProcessor()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0x90, 0x90);
        cpu.StepInstruction();
        cpu.Signals = I8086Signals.Reset;
        cpu.Bus.Cycles.Clear();
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.Run(20).Stop.Should().Be(StepStop.Waiting);
        cpu.Bus.Cycles.Should().BeEmpty();
        cpu.Signals = I8086Signals.None;
        cpu.Run(12);
        cpu.Bus.Cycles[0].Address.Should().Be(0xF_FFF0);
    }

    /// <summary>
    ///  The 8088 fills a four-byte queue a byte at a time; the 8086 fills six bytes with words, after a byte when it
    ///  starts at an odd address.
    /// </summary>
    [TestMethod]
    public void QueueFillsByModel()
    {
        // MUL BX leaves the bus free long enough to fill the queue.
        I8086Processor<I8086TestBus> narrow = Create(I8086Model.I8088, 0xF7, 0xE3, 0x90, 0x90, 0x90, 0x90);
        narrow.Run(60);
        narrow.QueueLength.Should().Be(4);
        narrow.Bus.Cycles.Should().OnlyContain(cycle => !cycle.Access.IsWord);
        narrow.Bus.Cycles.Select(cycle => cycle.Address).Should().Equal(Enumerable.Range(0, 6).Select(offset => Program + (uint)offset));

        I8086Processor<I8086TestBus> wide = Create(I8086Model.I8086, 0x90, 0xF7, 0xE3, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90);
        wide.Registers = wide.Registers with { IP = 1 };
        wide.Run(60);
        wide.QueueLength.Should().Be(5, "a word needs room for two bytes");
        wide.Bus.Cycles.Select(cycle => (cycle.Address, cycle.Access.IsWord)).Should().Equal(
            (Program + 1, false),
            (Program + 2, true),
            (Program + 4, true),
            (Program + 6, true));
    }

    /// <summary>
    ///  A bus cycle takes four clocks, and one more for each wait state the bus asks for.
    /// </summary>
    [TestMethod]
    public void BusWaitStatesStretchACycle()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0x90);
        cpu.Bus.WaitClocks = 2;
        List<I8086BusState> states = [];
        while (states.LastOrDefault() != I8086BusState.T4)
        {
            cpu.StepCycle();
            if (cpu.BusState != I8086BusState.Idle || states.Count != 0) { states.Add(cpu.BusState); }
        }

        states.Should().Equal(
            I8086BusState.T1,
            I8086BusState.T2,
            I8086BusState.T3,
            I8086BusState.Wait,
            I8086BusState.Wait,
            I8086BusState.T4);
    }

    /// <summary>
    ///  READY low holds the bus cycle, and its data, until it goes high.
    /// </summary>
    [TestMethod]
    public void NotReadyHoldsTheCycle()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0x90);
        cpu.Signals = I8086Signals.NotReady;
        cpu.Run(50);
        cpu.BusState.Should().Be(I8086BusState.Wait);
        cpu.IsLastDataClock.Should().BeFalse();
        cpu.Bus.Cycles.Should().BeEmpty("the data moves at the end");
        cpu.Signals = I8086Signals.None;
        cpu.StepCycle();
        cpu.IsLastDataClock.Should().BeTrue();
        cpu.Bus.Cycles.Should().HaveCount(1);
        cpu.StepCycle();
        cpu.BusState.Should().Be(I8086BusState.T4);
        cpu.IsLastDataClock.Should().BeFalse();
    }

    /// <summary>
    ///  A write that READY holds ends the instruction that waits for it, as many clocks later.
    /// </summary>
    /// <param name="model">The processor.</param>
    [TestMethod]
    [DataRow(I8086Model.I8088)]
    [DataRow(I8086Model.I8086)]
    public void NotReadyHoldsAWrite(I8086Model model)
    {
        // OUT DX,AL
        I8086Processor<I8086TestBus> cpu = Create(model, 0xEE, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90);
        ulong clocks = cpu.StepInstruction().Cycles;
        cpu = Create(model, 0xEE, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90);
        while (cpu.BusCycle != I8086BusCycle.IoWrite) { cpu.StepCycle(); }
        cpu.Signals = I8086Signals.NotReady;
        cpu.Run(12);
        cpu.IsInstructionBoundary.Should().BeFalse();
        cpu.Signals = I8086Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.ClockCount.Should().Be(clocks + 11, "the first of the twelve clocks was T2, and one more wait state sees READY");
    }

    /// <summary>
    ///  HOLD takes the bus after the bus cycle in progress, HLDA two clocks after that one's T4; the execution unit goes
    ///  on until it needs the bus, whose next T1 is four clocks after the one that sees HOLD low.
    /// </summary>
    [TestMethod]
    public void HoldTakesTheBusBetweenCycles()
    {
        // MUL BL, which has more than 60 clocks to run, and NOPs.
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF6, 0xE3, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90);
        while (cpu.Bus.Cycles.Count < 3) { cpu.StepCycle(); }
        cpu.BusState.Should().Be(I8086BusState.T3);
        cpu.StepCycle();
        cpu.BusState.Should().Be(I8086BusState.T4);

        // The fetch that follows was chosen in T3, so it runs first.
        cpu.Signals = I8086Signals.Hold;
        Clocks(cpu, 7).Should().Be("T1 T2 T3 T4 Idle Idle+ Idle+");
        cpu.Bus.Cycles.Should().HaveCount(4);

        // The multiplication ends, and then two of the queue's NOPs; the third is not there yet.
        cpu.Run(200);
        cpu.Bus.Cycles.Should().HaveCount(4);
        cpu.IsHoldAcknowledged.Should().BeTrue();
        cpu.Registers.IP.Should().Be(4);

        cpu.Signals = I8086Signals.None;
        Clocks(cpu, 6).Should().Be("Idle+ Idle+ Idle Idle T1 T2");
    }

    /// <summary>
    ///  HOLD waits for the end of an instruction with a LOCK prefix, and of a word in two bus cycles.
    /// </summary>
    /// <param name="program">The instruction, which reads memory.</param>
    /// <param name="cycles">The memory cycles that run before HLDA.</param>
    [TestMethod]
    [DataRow(new byte[] { 0xF0, 0x87, 0x07 }, 4)]
    [DataRow(new byte[] { 0x8B, 0x07 }, 2)]
    public void HoldWaitsForLockAndWords(byte[] program, int cycles)
    {
        // LOCK, XCHG AX,[BX]; or MOV AX,[BX], on the 8088, which moves a word as two bytes.
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, program);
        while (cpu.BusCycle != I8086BusCycle.MemoryRead) { cpu.StepCycle(); }
        cpu.Signals = I8086Signals.Hold;
        while (!cpu.IsHoldAcknowledged) { cpu.StepCycle(); }
        cpu.Bus.Cycles.Count(cycle => cycle.Access.Cycle is I8086BusCycle.MemoryRead or I8086BusCycle.MemoryWrite)
            .Should().Be(cycles);
    }

    /// <summary>
    ///  A master that asks again as soon as HLDA goes low gets the bus after a bus cycle, not before it.
    /// </summary>
    [TestMethod]
    public void HoldLeavesACycleBetween()
    {
        byte[] program = new byte[100];
        program.AsSpan().Fill(0x90);
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8086, program);
        List<int> cycles = [];
        for (int clock = 0; clock < 1000; clock++)
        {
            bool acknowledged = cpu.IsHoldAcknowledged;
            cpu.Signals = acknowledged ? I8086Signals.None : I8086Signals.Hold;
            cpu.StepCycle();
            if (cpu.IsHoldAcknowledged && !acknowledged) { cycles.Add(cpu.Bus.Cycles.Count); }
        }

        cycles.Should().HaveCountGreaterThan(40).And.OnlyHaveUniqueItems();
    }

    /// <summary>
    ///  Nothing starts a bus cycle while HOLD has the bus: not <c>HLT</c>, which says so on it afterwards, nor a new
    ///  address, whose fetch waits.
    /// </summary>
    [TestMethod]
    public void HoldKeepsHaltAndNewAddressesOffTheBus()
    {
        // MUL BL; HLT
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF6, 0xE3, 0xF4, 0x90, 0x90, 0x90, 0x90);
        while (cpu.Bus.Cycles.Count < 4) { cpu.StepCycle(); }
        cpu.Signals = I8086Signals.Hold;
        cpu.Run(10);
        cpu.IsHoldAcknowledged.Should().BeTrue();
        for (int clock = 0; clock < 200; clock++)
        {
            cpu.StepCycle();
            cpu.BusState.Should().Be(I8086BusState.Idle);
        }

        cpu.IsHalted.Should().BeTrue();
        cpu.Signals = I8086Signals.None;
        Clocks(cpu, 5).Should().Be("Idle+ Idle+ Idle Idle T1");
        cpu.BusCycle.Should().Be(I8086BusCycle.Halt);

        // MUL BL and NOPs; the first NOP is in the queue when the multiplication ends.
        cpu = Create(I8086Model.I8088, 0xF6, 0xE3, 0x90, 0x90, 0x90, 0x90);
        while (cpu.Bus.Cycles.Count < 4) { cpu.StepCycle(); }
        cpu.Signals = I8086Signals.Hold;
        cpu.StepInstruction();
        cpu.IsHoldAcknowledged.Should().BeTrue();
        int cycles = cpu.Bus.Cycles.Count;
        cpu.Registers = cpu.Registers with { IP = 0x0200 };
        Clocks(cpu, 4).Should().Be("Idle+ Idle+ Idle+ Idle+");
        cpu.Signals = I8086Signals.None;
        Clocks(cpu, 7).Should().Be("Idle+ Idle+ Idle Idle T1 T2 T3");
        cpu.Bus.Cycles[cycles].Address.Should().Be(0x1_0200);
    }

    /// <summary>
    ///  A halted processor gives up the bus, but not after a <c>LOCK</c> prefix (iAPX 86/88 User's Manual, 1985, on
    ///  LOCK).
    /// </summary>
    [TestMethod]
    public void HoldTakesTheBusFromHalt()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF4);
        cpu.Run(50);
        cpu.IsHalted.Should().BeTrue();
        cpu.Signals = I8086Signals.Hold;
        Clocks(cpu, 3).Should().Be("Idle Idle Idle+");

        cpu = Create(I8086Model.I8088, 0xF0, 0xF4);
        cpu.Run(50);
        cpu.IsHalted.Should().BeTrue();
        cpu.Signals = I8086Signals.Hold;
        cpu.Run(50);
        cpu.IsHoldAcknowledged.Should().BeFalse();
    }

    /// <summary>
    ///  RESET ends HLDA, and a HOLD that lasts longer has the bus again before the first fetch, but not one that ends
    ///  with it.
    /// </summary>
    [TestMethod]
    public void HoldComesBeforeTheFetchAfterReset()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0x90);
        cpu.Signals = I8086Signals.Hold;
        while (!cpu.IsHoldAcknowledged) { cpu.StepCycle(); }
        cpu.Signals |= I8086Signals.Reset;
        Clocks(cpu, 4).Should().Be("Idle Idle Idle Idle");
        cpu.Bus.ClearCycles();
        cpu.Signals = I8086Signals.Hold;
        Clocks(cpu, 4).Should().Be("Idle Idle Idle+ Idle+");
        cpu.Signals = I8086Signals.None;
        Clocks(cpu, 7).Should().Be("Idle+ Idle+ Idle Idle T1 T2 T3");
        cpu.Bus.Cycles.Should().ContainSingle().Which.Address.Should().Be(0xF_FFF0);

        cpu.Signals = I8086Signals.Hold | I8086Signals.Reset;
        cpu.Run(4);
        cpu.Signals = I8086Signals.None;
        Clocks(cpu, 4).Should().Be("T1 T2 T3 T4");
    }

    /// <summary>
    ///  A new address set just after HOLD goes low fetches no sooner than the bus comes back.
    /// </summary>
    /// <param name="clocks">The clocks before the new address, from the one that sees HOLD low.</param>
    /// <param name="states">The bus after it.</param>
    [TestMethod]
    [DataRow(1, "Idle+ Idle Idle T1")]
    [DataRow(2, "Idle Idle T1 T2")]
    [DataRow(3, "Idle T1 T2 T3")]
    [DataRow(4, "T1 T2 T3 T4")]
    public void NewAddressWaitsForTheBus(int clocks, string states)
    {
        for (int delay = 0; delay < 20; delay++)
        {
            // MUL BL and NOPs, each a boundary; one of the delays puts one where it is needed.
            I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF6, 0xE3, 0x90, 0x90, 0x90, 0x90);
            while (cpu.Bus.Cycles.Count < 4) { cpu.StepCycle(); }
            cpu.Signals = I8086Signals.Hold;
            cpu.Run(60 + (ulong)delay);
            cpu.Signals = I8086Signals.None;
            cpu.Run((ulong)clocks);
            if (!cpu.IsInstructionBoundary) { continue; }
            cpu.Registers = cpu.Registers with { IP = 0x0200 };
            Clocks(cpu, 4).Should().Be(states);
            return;
        }

        Assert.Fail("No instruction ended in time.");
    }

    // Each clock's bus state, with a + when HLDA is high.
    private static string Clocks(I8086Processor<I8086TestBus> cpu, int count)
    {
        List<string> clocks = [];
        for (int clock = 0; clock < count; clock++)
        {
            cpu.StepCycle();
            clocks.Add($"{cpu.BusState}{(cpu.IsHoldAcknowledged ? "+" : "")}");
        }

        return string.Join(' ', clocks);
    }

    /// <summary>
    ///  The 8086 moves a word at an even address in one bus cycle, and at an odd one in two, as the 8088 does at any.
    /// </summary>
    /// <param name="model">The processor.</param>
    /// <param name="address">The word's offset.</param>
    /// <param name="cycles">The bus cycles that read it.</param>
    [TestMethod]
    [DataRow(I8086Model.I8086, 0x0200, 1)]
    [DataRow(I8086Model.I8086, 0x0201, 2)]
    [DataRow(I8086Model.I8088, 0x0200, 2)]
    public void WordsMoveByAlignment(I8086Model model, int address, int cycles)
    {
        // MOV BX,[address]
        I8086Processor<I8086TestBus> cpu = Create(model, 0x8B, 0x1E, (byte)address, (byte)(address >> 8));
        cpu.Bus.Memory[0x2_0000 + address] = 0x34;
        cpu.Bus.Memory[0x2_0001 + address] = 0x12;
        cpu.StepInstruction();
        cpu.Registers.BX.Should().Be(0x1234);
        cpu.Bus.Cycles.Where(cycle => cycle.Access.Cycle == I8086BusCycle.MemoryRead).Should().HaveCount(cycles)
            .And.OnlyContain(cycle => cycle.Access.Segment == I8086Segment.Data);
    }

    /// <summary>
    ///  A word at offset <c>$FFFF</c> has its other byte at offset 0 of the same segment.
    /// </summary>
    /// <param name="model">The processor.</param>
    [TestMethod]
    [DataRow(I8086Model.I8088)]
    [DataRow(I8086Model.I8086)]
    public void WordsWrapInTheirSegment(I8086Model model)
    {
        I8086Processor<I8086TestBus> cpu = Create(model, 0x8B, 0x1E, 0xFF, 0xFF);
        cpu.Bus.Memory[0x2_FFFF] = 0x34;
        cpu.Bus.Memory[0x2_0000] = 0x12;
        cpu.StepInstruction();
        cpu.Registers.BX.Should().Be(0x1234);
    }

    /// <summary>
    ///  A segment prefix, LOCK and the ports show in the bus's sideband.
    /// </summary>
    [TestMethod]
    public void AccessesCarryTheirSegmentLockAndPort()
    {
        // LOCK / XCHG AL,ES:[BX], then OUT DX,AL
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF0, 0x26, 0x86, 0x07, 0xEE);
        cpu.Registers = cpu.Registers with { BX = 0x10, DX = 0x3D8, AX = 0x29 };
        cpu.Bus.Memory[0x3_0010] = 0x55;
        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.Bus.Cycles.Where(cycle => cycle.Access.Cycle != I8086BusCycle.Fetch).Should().Equal(
            (0x3_0010u, new I8086BusAccess(I8086BusCycle.MemoryRead, IsWord: false, I8086Segment.Extra, IsLocked: true), (ushort)0x55),
            (0x3_0010u, new I8086BusAccess(I8086BusCycle.MemoryWrite, IsWord: false, I8086Segment.Extra, IsLocked: true), (ushort)0x29),
            (0x3D8u, new I8086BusAccess(I8086BusCycle.IoWrite, IsWord: false, I8086Segment.Code, IsLocked: false), (ushort)0x55));
    }

    /// <summary>
    ///  INTR waits for the instruction after STI, runs two acknowledge cycles, and jumps through the vector of the type
    ///  the second one reads.
    /// </summary>
    [TestMethod]
    public void MaskableInterruptTakesItsVector()
    {
        // STI / NOP / NOP
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xFB, 0x90, 0x90);
        SetVector(cpu, 8, 0xF000, 0xFEA5);
        cpu.Bus.InterruptType = 8;
        cpu.Signals = I8086Signals.InterruptRequest;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired, "STI");
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired, "the instruction after STI runs before the interrupt");
        cpu.IsTakingInterrupt.Should().BeTrue();
        cpu.Signals = I8086Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Bus.Cycles.Count(cycle => cycle.Access.Cycle == I8086BusCycle.InterruptAcknowledge && cycle.Address == 0).Should().Be(2);
        I8086Registers registers = cpu.Registers;
        registers.CS.Should().Be(0xF000);
        registers.IP.Should().Be(0xFEA5);
        registers.Flags.Should().Be(I8086Flags.None);
        Stack(cpu, 0).Should().Be(2, "IP is after the first NOP");
        Stack(cpu, 1).Should().Be(0x1000);
        Stack(cpu, 2).Should().Be(0xF202, "the bits without a flag read as one");
    }

    /// <summary>
    ///  Nothing interrupts between a load of SS and the next instruction, which loads SP.
    /// </summary>
    [TestMethod]
    public void SegmentLoadHoldsOffInterrupts()
    {
        // MOV SS,AX / MOV SP,BX
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0x8E, 0xD0, 0x8B, 0xE3);
        cpu.Registers = cpu.Registers with { AX = 0x5000, BX = 0x0100, Flags = I8086Flags.InterruptEnable };
        SetVector(cpu, 0x20, 0xF000, 0x0000);
        do { cpu.StepCycle(); } while (!cpu.IsInstructionBoundary);
        cpu.Signals = I8086Signals.InterruptRequest;
        cpu.StepInstruction();
        cpu.IsTakingInterrupt.Should().BeFalse();
        cpu.StepInstruction();
        cpu.IsTakingInterrupt.Should().BeTrue();
        cpu.StepInstruction();
        cpu.Registers.SP.Should().Be(0x00FA);
        cpu.Bus.Memory[0x5_00FA].Should().Be(4);
    }

    /// <summary>
    ///  NMI takes vector 2 though IF is clear, and not again while it stays high.
    /// </summary>
    [TestMethod]
    public void NmiIsTakenOncePerEdge()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0x90, 0x90, 0x90);
        SetVector(cpu, 2, 0xF000, 0x0000);
        byte[] handler = [0x90, 0x90, 0x90];
        handler.CopyTo(cpu.Bus.Memory, 0xF_0000);
        cpu.StepInstruction();
        cpu.Signals = I8086Signals.NonMaskableInterrupt;
        while (!cpu.IsTakingInterrupt) { cpu.StepInstruction(); }
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.IsTakingInterrupt.Should().BeFalse("the line has not risen again");
    }

    /// <summary>
    ///  Replacing registers between instructions keeps the queue, unless they move the program, and a latched NMI.
    /// </summary>
    /// <param name="moves">Whether IP changes.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ReplacedRegistersKeepAPendingNmi(bool moves)
    {
        // MOV SS,AX / INC CX / INC CX / INC CX
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0x8E, 0xD0, 0x41, 0x41, 0x41);
        SetVector(cpu, 2, 0xF000, 0x0000);
        cpu.Registers = cpu.Registers with { AX = 0x4000 };
        do { cpu.StepCycle(); } while (!cpu.IsInstructionBoundary);
        cpu.Signals = I8086Signals.NonMaskableInterrupt;
        cpu.StepInstruction();
        cpu.Registers.IP.Should().Be(2);
        cpu.IsTakingInterrupt.Should().BeFalse("MOV SS holds it off");
        int queued = cpu.QueueLength;
        cpu.Registers = cpu.Registers with { CX = 0x100, IP = (ushort)(moves ? 3 : 2) };
        cpu.QueueLength.Should().Be(moves ? 0 : queued);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.CX.Should().Be(0x101);
        cpu.IsTakingInterrupt.Should().BeTrue();

        // The interrupt chosen stays so, returns to the new address, and is trapped by the new flags.
        cpu.Registers = cpu.Registers with { IP = 0x0050, Flags = I8086Flags.Trap };
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
        Stack(cpu, 0).Should().Be(0x0050);
        cpu.IsTakingInterrupt.Should().BeTrue("the trap comes at the handler's first instruction");
    }

    /// <summary>
    ///  A halted processor with TF set is not waiting: the trap after HLT wakes it.
    /// </summary>
    [TestMethod]
    public void TrapWakesAHaltedProcessor()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF4, 0x90);
        SetVector(cpu, 1, 0xF000, 0x0000);
        cpu.Registers = cpu.Registers with { Flags = I8086Flags.Trap };
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
    }

    /// <summary>
    ///  TF interrupts through vector 1 after an instruction, and the handler runs with it clear.
    /// </summary>
    [TestMethod]
    public void TrapFlagInterruptsAfterAnInstruction()
    {
        // INC AX
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8086, 0x40, 0x90);
        SetVector(cpu, 1, 0xF000, 0x0000);
        cpu.Registers = cpu.Registers with { Flags = I8086Flags.Trap };
        cpu.StepInstruction();
        cpu.Registers.AX.Should().Be(1);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
        cpu.Registers.Flags.Should().Be(I8086Flags.None);
        Stack(cpu, 0).Should().Be(1);
        ((I8086Flags)Stack(cpu, 2) & I8086Flags.Trap).Should().Be(I8086Flags.Trap);
    }

    /// <summary>
    ///  HLT stops the processor until an interrupt, which returns to the instruction after it.
    /// </summary>
    [TestMethod]
    public void HaltWaitsForAnInterrupt()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF4, 0x90);
        SetVector(cpu, 0x20, 0xF000, 0x0000);
        cpu.Registers = cpu.Registers with { Flags = I8086Flags.InterruptEnable };
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.IsHalted.Should().BeTrue();
        cpu.Run(1000).Stop.Should().Be(StepStop.Waiting);
        cpu.Signals = I8086Signals.InterruptRequest;
        while (cpu.Registers.CS != 0xF000) { cpu.StepInstruction().Stop.Should().NotBe(StepStop.BudgetExhausted); }
        Stack(cpu, 0).Should().Be(1);
    }

    /// <summary>
    ///  WAIT holds the processor while the coprocessor is busy.
    /// </summary>
    [TestMethod]
    public void WaitHoldsForTheCoprocessor()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0x9B, 0x40);
        cpu.Signals = I8086Signals.Busy;
        cpu.StepInstruction(500).Stop.Should().Be(StepStop.BudgetExhausted);
        cpu.Signals = I8086Signals.None;
        cpu.StepInstruction(20).Stop.Should().Be(StepStop.InstructionRetired);
        cpu.StepInstruction();
        cpu.Registers.AX.Should().Be(1);
    }

    /// <summary>
    ///  A division by zero takes vector 0, and returns to the instruction after the DIV, unlike the 80286.
    /// </summary>
    [TestMethod]
    public void DivideErrorReturnsAfterTheDivide()
    {
        // DIV BL
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF6, 0xF3);
        SetVector(cpu, 0, 0xF000, 0x1234);
        cpu.StepInstruction();
        cpu.Registers.CS.Should().Be(0xF000);
        cpu.Registers.IP.Should().Be(0x1234);
        Stack(cpu, 0).Should().Be(2);
    }

    /// <summary>
    ///  An interrupt stops a repeated string instruction between elements, and IRET takes it up again.
    /// </summary>
    [TestMethod]
    public void InterruptedStringInstructionResumes()
    {
        // REP MOVSB / HLT
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF3, 0xA4, 0xF4);
        SetVector(cpu, 0x20, 0xF000, 0x0000);
        cpu.Bus.Memory[0xF_0000] = 0xCF;
        for (int index = 0; index < 40; index++) { cpu.Bus.Memory[0x2_0000 + index] = (byte)(index + 1); }
        cpu.Registers = cpu.Registers with { CX = 40, Flags = I8086Flags.InterruptEnable };
        cpu.Run(200);
        cpu.Signals = I8086Signals.InterruptRequest;
        while (cpu.Registers.CS != 0xF000) { cpu.StepInstruction(); }
        cpu.Signals = I8086Signals.None;
        Stack(cpu, 0).Should().Be(0, "IP is back at the prefix");
        cpu.Registers.CX.Should().BeInRange(1, 39);
        while (!cpu.IsHalted) { cpu.StepInstruction(); }
        cpu.Registers.CX.Should().Be(0);
        cpu.Bus.Memory.AsSpan(0x3_0000, 40).ToArray().Should().Equal(Enumerable.Range(1, 40).Select(value => (byte)value));
        cpu.Bus.Memory[0x3_0028].Should().Be(0);
    }

    /// <summary>
    ///  PUSH SP stores the value SP has after the push, which is how software tells the 8086 from the 80286.
    /// </summary>
    [TestMethod]
    public void PushStackPointerStoresTheNewValue()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8086, 0x54);
        cpu.StepInstruction();
        Stack(cpu, 0).Should().Be(cpu.Registers.SP);
    }

    /// <summary>
    ///  A shift by CL uses all eight bits of the count and takes four clocks for each.
    /// </summary>
    [TestMethod]
    public void ShiftCountIsNotMasked()
    {
        // SHL AX,CL
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8086, 0xD3, 0xE0);
        cpu.Registers = cpu.Registers with { AX = 0xFFFF, CX = 0x80 };
        I8086Snapshot start = cpu.CaptureState();
        ulong clocks = cpu.StepInstruction().Cycles;
        cpu.Registers.AX.Should().Be(0);

        cpu.RestoreState(start);
        cpu.Registers = cpu.Registers with { CX = 0x81 };
        cpu.StepInstruction().Cycles.Should().Be(clocks + 4);
    }

    /// <summary>
    ///  A snapshot taken in the middle of an instruction and a bus cycle carries on from there.
    /// </summary>
    [TestMethod]
    public void SnapshotResumesMidInstruction()
    {
        // MUL BX / ADD [$10],AX
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF7, 0xE3, 0x01, 0x06, 0x10, 0x00, 0x90);
        cpu.Registers = cpu.Registers with { AX = 0x1234, BX = 0x5678 };
        cpu.Run(141);
        cpu.IsInstructionBoundary.Should().BeFalse();
        cpu.BusState.Should().NotBe(I8086BusState.Idle);
        I8086Snapshot snapshot = cpu.CaptureState();
        I8086Processor<I8086TestBus> other = Create(I8086Model.I8088);
        cpu.Bus.Memory.CopyTo(other.Bus.Memory, 0);
        other.RestoreState(snapshot);
        for (int index = 0; index < 100; index++)
        {
            cpu.StepCycle();
            other.StepCycle();
            other.Registers.Should().Be(cpu.Registers);
            other.BusState.Should().Be(cpu.BusState);
            other.QueueLength.Should().Be(cpu.QueueLength);
        }

        cpu.Bus.Memory[0x2_0010].Should().Be(0x60);
        other.Bus.Memory[0x2_0010].Should().Be(0x60);
        Assert.ThrowsExactly<ArgumentException>(() => cpu.RestoreState(snapshot: default));
        Assert.ThrowsExactly<ArgumentException>(() => Create(I8086Model.I8086).RestoreState(snapshot));
    }

    /// <summary>
    ///  Registers are replaced only between instructions, and signals only with lines the processor has.
    /// </summary>
    [TestMethod]
    public void InvalidUsesThrow()
    {
        I8086Processor<I8086TestBus> cpu = Create(I8086Model.I8088, 0xF7, 0xE3);
        cpu.Run(40);
        cpu.IsInstructionBoundary.Should().BeFalse();
        Assert.ThrowsExactly<InvalidOperationException>(() => cpu.Registers = default);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => cpu.Signals = (I8086Signals)0x80);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => cpu.StepInstruction(0));
        Assert.ThrowsExactly<InvalidOperationException>(() => cpu.RestoreBus(new()));
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => new I8086Processor<I8086TestBus>((I8086Model)9, new()));
    }

    // A processor about to run a program at $1000:$0000, with data at $2000, the extra segment at $3000 and the stack
    // at $4000.
    private static I8086Processor<I8086TestBus> Create(I8086Model model, params byte[] program)
    {
        I8086TestBus bus = new();
        program.CopyTo(bus.Memory, Program);
        return new(model, bus)
        {
            Registers = new() { CS = 0x1000, DS = 0x2000, ES = 0x3000, SS = 0x4000, SP = 0x0100 }
        };
    }

    private static void SetVector(I8086Processor<I8086TestBus> cpu, int type, ushort segment, ushort offset)
    {
        byte[] vector = [(byte)offset, (byte)(offset >> 8), (byte)segment, (byte)(segment >> 8)];
        vector.CopyTo(cpu.Bus.Memory, type * 4);
    }

    private static ushort Stack(I8086Processor<I8086TestBus> cpu, int index)
    {
        int address = (cpu.Registers.SS << 4) + cpu.Registers.SP + (2 * index);
        return (ushort)(cpu.Bus.Memory[address] | cpu.Bus.Memory[address + 1] << 8);
    }
}
