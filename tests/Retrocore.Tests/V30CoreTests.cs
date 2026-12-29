// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Cpu.V30;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  What <see cref="V30ConformanceTests"/>' captures don't show of the V30's core: reset, wait states, hold, snapshots,
///  replaced registers and the debugger's view.
/// </summary>
[TestClass]
public class V30CoreTests
{
    private const uint Program = 0x1_0000;

    /// <summary>
    ///  RESET starts the processor at <c>$FFFF0</c>, in native mode. The other flags are clear, and so are the segments
    ///  but CS.
    /// </summary>
    [TestMethod]
    public void ResetStartsAtTheTopOfMemory()
    {
        I8086TestBus bus = new();

        // JMP $F000:$E05B
        byte[] jump = [0xEA, 0x5B, 0xE0, 0x00, 0xF0];
        jump.CopyTo(bus.Memory, 0xF_FFF0);
        V30Processor<I8086TestBus> cpu = new(bus);
        cpu.Registers.Should().Be(new I8086Registers { CS = 0xFFFF, Flags = V30Flags.Native });
        cpu.StepCycle();
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        bus.Cycles[0].Address.Should().Be(0xF_FFF0);
        bus.Cycles[0].Access.Should().Be(new I8086BusAccess(I8086BusCycle.Fetch, IsWord: true, I8086Segment.Code, IsLocked: false));
        cpu.Registers.CS.Should().Be(0xF000);
        cpu.Registers.IP.Should().Be(0xE05B);

        cpu.Registers = cpu.Registers with { AX = 0x1234, DS = 0x40, Flags = I8086Flags.InterruptEnable };
        cpu.IsNative.Should().BeFalse();
        cpu.Reset();
        cpu.Registers.Should().Be(new I8086Registers { AX = 0x1234, CS = 0xFFFF, Flags = V30Flags.Native });
    }

    /// <summary>
    ///  The RESET line does the same, and holds the processor while it is high.
    /// </summary>
    [TestMethod]
    public void ResetLineHoldsTheProcessor()
    {
        V30Processor<I8086TestBus> cpu = Create(0x90, 0x90);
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
    ///  A bus cycle takes four clocks, and one more for each wait state the bus asks for.
    /// </summary>
    [TestMethod]
    public void BusWaitStatesStretchACycle()
    {
        V30Processor<I8086TestBus> cpu = Create(0x90);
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
        V30Processor<I8086TestBus> cpu = Create(0x90);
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
    ///  HOLD takes the bus after the bus cycle in progress, HLDA two clocks after that one's T4; the execution unit goes
    ///  on until it needs the bus, whose next T1 is four clocks after the one that sees HOLD low.
    /// </summary>
    [TestMethod]
    public void HoldTakesTheBusBetweenCycles()
    {
        // MUL BL, which has more than 15 clocks to run, and NOPs.
        V30Processor<I8086TestBus> cpu = Create(0xF6, 0xE3, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90);
        while (cpu.Bus.Cycles.Count < 3) { cpu.StepCycle(); }
        cpu.BusState.Should().Be(I8086BusState.T3);

        // It gets the bus before the fetch that would follow.
        cpu.Signals = I8086Signals.Hold;
        Clocks(cpu, 7).Should().Be("T4 Idle Idle+ Idle+ Idle+ Idle+ Idle+");
        cpu.Bus.Cycles.Should().HaveCount(3);

        // The multiplication ends, and then the queue's NOPs.
        cpu.Run(200);
        cpu.Bus.Cycles.Should().HaveCount(3);
        cpu.IsHoldAcknowledged.Should().BeTrue();
        cpu.Registers.IP.Should().Be(6);

        cpu.Signals = I8086Signals.None;
        Clocks(cpu, 6).Should().Be("Idle+ Idle+ Idle Idle T1 T2");
    }

    /// <summary>
    ///  A master that asks again as soon as HLDA goes low gets the bus after a bus cycle, not before it.
    /// </summary>
    [TestMethod]
    public void HoldLeavesACycleBetween()
    {
        byte[] program = new byte[100];
        program.AsSpan().Fill(0x90);
        V30Processor<I8086TestBus> cpu = Create(program);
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
    ///  A halted processor gives up the bus, but not after a <c>LOCK</c> prefix (iAPX 86/88 User's Manual, 1985, on
    ///  LOCK).
    /// </summary>
    [TestMethod]
    public void HoldTakesTheBusFromHalt()
    {
        V30Processor<I8086TestBus> cpu = Create(0xF4);
        cpu.Run(50);
        cpu.IsHalted.Should().BeTrue();
        cpu.Signals = I8086Signals.Hold;
        Clocks(cpu, 3).Should().Be("Idle Idle Idle+");

        cpu = Create(0xF0, 0xF4);
        cpu.Run(50);
        cpu.IsHalted.Should().BeTrue();
        cpu.Signals = I8086Signals.Hold;
        cpu.Run(50);
        cpu.IsHoldAcknowledged.Should().BeFalse();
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
        V30Processor<I8086TestBus> cpu = Create(0x8E, 0xD0, 0x41, 0x41, 0x41);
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
        cpu.Registers = cpu.Registers with { IP = 0x0050, Flags = V30Flags.Native | I8086Flags.Trap };
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.CS.Should().Be(0xF000);
        Stack(cpu, 0).Should().Be(0x0050);
        cpu.IsTakingInterrupt.Should().BeTrue("the trap comes at the handler's first instruction");
    }

    /// <summary>
    ///  An interrupt stops a repeated string instruction between elements, and IRET takes it up again.
    /// </summary>
    [TestMethod]
    public void InterruptedStringInstructionResumes()
    {
        // REP MOVSB / HLT
        V30Processor<I8086TestBus> cpu = Create(0xF3, 0xA4, 0xF4);
        SetVector(cpu, 0x20, 0xF000, 0x0000);
        cpu.Bus.Memory[0xF_0000] = 0xCF;
        for (int index = 0; index < 40; index++) { cpu.Bus.Memory[0x2_0000 + index] = (byte)(index + 1); }
        cpu.Registers = cpu.Registers with { CX = 40, Flags = V30Flags.Native | I8086Flags.InterruptEnable };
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
    ///  A snapshot taken in the middle of an instruction and a bus cycle carries on from there.
    /// </summary>
    [TestMethod]
    public void SnapshotResumesMidInstruction()
    {
        // MUL BX / ADD [$10],AX
        V30Processor<I8086TestBus> cpu = Create(0xF7, 0xE3, 0x01, 0x06, 0x10, 0x00, 0x90);
        cpu.Registers = cpu.Registers with { AX = 0x1234, BX = 0x5678 };
        while (cpu.BusCycle != I8086BusCycle.MemoryWrite) { cpu.StepCycle(); }
        cpu.IsInstructionBoundary.Should().BeFalse();
        cpu.BusState.Should().NotBe(I8086BusState.Idle);
        V30Snapshot snapshot = cpu.CaptureState();
        V30Processor<I8086TestBus> other = Create();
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
    }

    /// <summary>
    ///  HLT's bus cycle waits for the bus.
    /// </summary>
    [TestMethod]
    public void HoldKeepsHaltOffTheBus()
    {
        // MUL BL / HLT
        V30Processor<I8086TestBus> cpu = Create(0xF6, 0xE3, 0xF4, 0x90, 0x90, 0x90, 0x90);
        while (cpu.Bus.Cycles.Count < 3) { cpu.StepCycle(); }
        cpu.Signals = I8086Signals.Hold;
        cpu.StepCycle();
        for (int clock = 0; clock < 100; clock++)
        {
            cpu.StepCycle();
            cpu.BusState.Should().Be(I8086BusState.Idle);
        }

        cpu.IsHalted.Should().BeTrue();
        cpu.IsHoldAcknowledged.Should().BeTrue();
        cpu.Signals = I8086Signals.None;
        while (cpu.BusState == I8086BusState.Idle) { cpu.StepCycle(); }
        cpu.IsHoldAcknowledged.Should().BeFalse();
        cpu.BusCycle.Should().Be(I8086BusCycle.Halt);

        // A HLDRQ in the middle of it waits for its end.
        cpu.Signals = I8086Signals.Hold;
        Clocks(cpu, 6).Should().Be("T2 T3 T4 Idle Idle Idle+");
    }

    /// <summary>
    ///  A halted processor is at no instruction boundary, and a step from there ends at the interrupt's code or, with
    ///  interrupts disabled, before the instruction after HLT.
    /// </summary>
    /// <param name="flags">The flags.</param>
    /// <param name="signal">What wakes the processor, or none for the trap after HLT.</param>
    /// <param name="segment">Where the program goes on.</param>
    [TestMethod]
    [DataRow(I8086Flags.None, I8086Signals.NonMaskableInterrupt, 0xF000)]
    [DataRow(I8086Flags.InterruptEnable, I8086Signals.InterruptRequest, 0xF000)]
    [DataRow(I8086Flags.None, I8086Signals.InterruptRequest, 0x1000)]
    [DataRow(I8086Flags.Trap, I8086Signals.None, 0xF000)]
    public void HaltHasNoBoundary(I8086Flags flags, I8086Signals signal, int segment)
    {
        V30Processor<I8086TestBus> cpu = Create(0xF4, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90);
        foreach (int type in (int[])[1, 2, 0x20]) { SetVector(cpu, type, 0xF000, 0x0000); }
        cpu.Registers = cpu.Registers with { Flags = V30Flags.Native | flags };
        if (signal != I8086Signals.None)
        {
            cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
            cpu.Run(30);
            cpu.IsInstructionBoundary.Should().BeFalse();
            cpu.Signals = signal;
        }

        cpu.StepInstruction().Stop.Should()
            .Be(segment == 0x1000 ? StepStop.InstructionRetired : StepStop.InterruptEntered);

        cpu.IsHalted.Should().BeFalse();
        cpu.IsInstructionBoundary.Should().BeTrue();
        cpu.Registers.CS.Should().Be((ushort)segment);
        cpu.Registers.IP.Should().Be((ushort)(segment == 0x1000 ? 1 : 0));
    }

    /// <summary>
    ///  Writing back the registers as they are changes nothing: not the trap that POPF's flags are too late for, nor
    ///  the one that an interrupt from 8080 mode doesn't get.
    /// </summary>
    [TestMethod]
    public void UnchangedRegistersChangeNothing()
    {
        // POPF, which sets TF / INC CX and more / the interrupt's code
        V30Processor<I8086TestBus> cpu = Create(0x9D, 0x41, 0x41, 0x41, 0x41, 0x41);
        V30Processor<I8086TestBus> other = Create(0x9D, 0x41, 0x41, 0x41, 0x41, 0x41);
        foreach (V30Processor<I8086TestBus> each in (V30Processor<I8086TestBus>[])[cpu, other])
        {
            SetVector(each, 1, 0xF000, 0x0000);
            SetVector(each, 2, 0xF000, 0x0000);
            each.Bus.Memory.AsSpan(0xF_0000, 16).Fill(0x90);
            each.Bus.Memory[0x4_0101] = 0xF1;
        }

        for (int clock = 0; clock < 200; clock++) { Step(); }
        cpu.Registers.CS.Should().Be(0xF000);
        Stack(cpu, 0).Should().Be(3, "the trap comes after the second INC");

        cpu.Reset();
        other.Reset();
        I8086Registers emulation = cpu.Registers with { CS = 0x1000, IP = 1, Flags = I8086Flags.Trap };
        cpu.Registers = emulation;
        other.Registers = emulation;
        for (int clock = 0; clock < 200; clock++)
        {
            if (clock == 20) { cpu.Signals = other.Signals = I8086Signals.NonMaskableInterrupt; }
            Step();
        }

        cpu.Registers.CS.Should().Be(0xF000);
        cpu.IsNative.Should().BeTrue();

        void Step()
        {
            if (cpu.IsInstructionBoundary) { cpu.Registers = cpu.Registers; }
            cpu.StepCycle();
            other.StepCycle();
            cpu.Registers.Should().Be(other.Registers);
            cpu.BusState.Should().Be(other.BusState);
        }
    }

    /// <summary>
    ///  Registers are replaced only between instructions, and signals only with lines the processor has.
    /// </summary>
    [TestMethod]
    public void InvalidUsesThrow()
    {
        V30Processor<I8086TestBus> cpu = Create(0xF7, 0xE3);
        cpu.Run(40);
        cpu.IsInstructionBoundary.Should().BeFalse();
        Assert.ThrowsExactly<InvalidOperationException>(() => cpu.Registers = default);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => cpu.Signals = (I8086Signals)0x80);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => cpu.StepInstruction(0));
        Assert.ThrowsExactly<InvalidOperationException>(() => cpu.RestoreBus(new()));
    }

    /// <summary>
    ///  Any bytes run, in both modes and with any of the interrupts, and a copy of the processor goes on as it does.
    /// </summary>
    /// <param name="seed">What the bytes come from.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void AnyBytesRun(int seed)
    {
        Random random = new(seed);
        I8086TestBus bus = new();
        random.NextBytes(bus.Memory);
        V30Processor<I8086TestBus> cpu = new(bus);
        I8086TestBus otherBus = new();
        V30Processor<I8086TestBus> other = new(otherBus);
        int emulated = 0;
        for (int round = 0; round < 300; round++)
        {
            bus.Memory.CopyTo(otherBus.Memory, 0);
            other.RestoreState(cpu.CaptureState());
            for (int clock = 0; clock < 1000; clock++)
            {
                if (random.Next(64) == 0)
                {
                    I8086Signals signals = (I8086Signals)random.Next(64)
                        & (I8086Signals.InterruptRequest | I8086Signals.NonMaskableInterrupt | I8086Signals.Busy | I8086Signals.Hold);

                    cpu.Signals = signals;
                    other.Signals = signals;
                }

                cpu.StepCycle();
                other.StepCycle();
                if (!cpu.IsNative) { emulated++; }
            }

            other.Registers.Should().Be(cpu.Registers);
            other.BusState.Should().Be(cpu.BusState);
            cpu.Signals = I8086Signals.Reset;
            cpu.StepCycle();
            other.Signals = I8086Signals.Reset;
            other.StepCycle();
            cpu.Signals = I8086Signals.None;
            cpu.Registers = cpu.Registers with
            {
                CS = (ushort)random.Next(0x1_0000),
                IP = (ushort)random.Next(0x1_0000),
                Flags = (round & 1) == 0 ? V30Flags.Native : I8086Flags.None
            };

            bus.ClearCycles();
            otherBus.ClearCycles();
        }

        emulated.Should().BeGreaterThan(10_000);
    }

    /// <summary>
    ///  The debugger's view has the instruction set's registers by name, with the mode in <c>FLAGS</c>, and a changed
    ///  register is the one that the next instruction uses.
    /// </summary>
    [TestMethod]
    public void DebuggerSeesTheRegisters()
    {
        // STC / INC BX
        V30Processor<I8086TestBus> cpu = Create(0xF9, 0x43);
        ICpuDebugView view = cpu;
        view.InstructionSet.Should().BeSameAs(V30Isa.InstructionSet);
        foreach (IsaRegister register in V30Isa.Description.Registers)
        {
            uint value = register.Name switch
            {
                "FLAGS" => 0x8AD4u,
                "CS" => 0x1000,
                "IP" => 0,
                _ => register.Bits == 8 ? 0xA5u : 0x5AA5u
            };

            view.TrySetRegister(register.Name, value).Should().BeTrue(register.Name);
            view.TryGetRegister(register.Name.ToLowerInvariant(), out uint actual).Should().BeTrue();
            actual.Should().Be(value, register.Name);
        }

        view.TryGetRegister("PC", out _).Should().BeFalse();
        view.ProgramCounter.Should().Be(Program);
        view.StackAddress.Should().Be(0x6_04F5);
        do { cpu.StepCycle(); } while (!cpu.IsInstructionBoundary);
        cpu.Registers.IP.Should().Be(0, "it has only been fetched");
        (cpu.Registers.Flags & I8086Flags.Carry).Should().Be(I8086Flags.None, "STC has not run yet");
        cpu.StepInstruction();
        (cpu.Registers.Flags & I8086Flags.Carry).Should().Be(I8086Flags.Carry);
        view.TrySetRegister("BX", 0x0FFF);
        cpu.StepInstruction();
        cpu.Registers.BX.Should().Be(0x1000);
        view.CycleCount.Should().Be(cpu.ClockCount);
    }

    // A processor about to run a program at $1000:$0000, with data at $2000, the extra segment at $3000 and the stack
    // at $4000.
    private static V30Processor<I8086TestBus> Create(params byte[] program)
    {
        I8086TestBus bus = new();
        program.CopyTo(bus.Memory, Program);
        return new(bus)
        {
            Registers = new()
            {
                CS = 0x1000,
                DS = 0x2000,
                ES = 0x3000,
                SS = 0x4000,
                SP = 0x0100,
                Flags = V30Flags.Native
            }
        };
    }

    private static void SetVector(V30Processor<I8086TestBus> cpu, int type, ushort segment, ushort offset)
    {
        byte[] vector = [(byte)offset, (byte)(offset >> 8), (byte)segment, (byte)(segment >> 8)];
        vector.CopyTo(cpu.Bus.Memory, type * 4);
    }

    private static ushort Stack(V30Processor<I8086TestBus> cpu, int index)
    {
        int address = (cpu.Registers.SS << 4) + cpu.Registers.SP + (2 * index);
        return (ushort)(cpu.Bus.Memory[address] | cpu.Bus.Memory[address + 1] << 8);
    }

    // Each clock's bus state, with a + when HLDA is high.
    private static string Clocks(V30Processor<I8086TestBus> cpu, int count)
    {
        List<string> clocks = [];
        for (int clock = 0; clock < count; clock++)
        {
            cpu.StepCycle();
            clocks.Add($"{cpu.BusState}{(cpu.IsHoldAcknowledged ? "+" : "")}");
        }

        return string.Join(' ', clocks);
    }
}
