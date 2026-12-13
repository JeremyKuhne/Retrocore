// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  The 68000's debugger view: its registers by the instruction set's names, its status and its stack.
/// </summary>
[TestClass]
public class M68000DebugViewTests
{
    private static readonly string[] s_general =
        ["D0", "D1", "D2", "D3", "D4", "D5", "D6", "D7", "A0", "A1", "A2", "A3", "A4", "A5", "A6"];

    /// <summary>
    ///  Each data and address register, set by name in either case, holds its own value; A7, USP and SSP follow the
    ///  supervisor bit, which setting SR swaps them by; CCR is the status register's low byte.
    /// </summary>
    [TestMethod]
    public void RegistersHoldTheirOwnValues()
    {
        M68000Processor<M68000TestBus> processor = Create();
        ICpuDebugView view = processor;
        for (int i = 0; i < s_general.Length; i++)
        {
            view.TrySetRegister(s_general[i].ToLowerInvariant(), Value(i)).Should().BeTrue();
        }

        M68000Registers registers = processor.Registers;
        uint[] held =
        [
            registers.D0, registers.D1, registers.D2, registers.D3, registers.D4, registers.D5, registers.D6,
            registers.D7, registers.A0, registers.A1, registers.A2, registers.A3, registers.A4, registers.A5,
            registers.A6
        ];

        for (int i = 0; i < s_general.Length; i++)
        {
            held[i].Should().Be(Value(i), s_general[i]);
            view.TryGetRegister(s_general[i], out uint actual).Should().BeTrue();
            actual.Should().Be(Value(i), s_general[i]);
        }

        // Supervisor mode: A7 is SSP.
        view.TryGetRegister("A7", out uint stack).Should().BeTrue();
        stack.Should().Be(0x8000u);
        view.StackAddress.Should().Be(0x8000u);
        view.TrySetRegister("a7", 0x7000).Should().BeTrue();
        view.TrySetRegister("usp", 0x9100).Should().BeTrue();
        processor.Registers.SupervisorStackPointer.Should().Be(0x7000u);
        processor.Registers.UserStackPointer.Should().Be(0x9100u);

        view.TrySetRegister("CCR", 0xFF).Should().BeTrue();
        view.TryGetRegister("SR", out uint status).Should().BeTrue();
        status.Should().Be(0x271Fu, "only X, N, Z, V and C exist");

        // User mode: A7 is USP, and SSP keeps its value.
        view.TrySetRegister("SR", 0x0004).Should().BeTrue();
        view.TryGetRegister("A7", out uint user).Should().BeTrue();
        user.Should().Be(0x9100u);
        view.StackAddress.Should().Be(0x9100u);
        view.TrySetRegister("A7", 0x9200).Should().BeTrue();
        processor.Registers.UserStackPointer.Should().Be(0x9200u);
        processor.Registers.SupervisorStackPointer.Should().Be(0x7000u);
        view.TryGetRegister("ccr", out uint codes).Should().BeTrue();
        codes.Should().Be(4u);
        view.TrySetRegister("SR", 0xFFFF).Should().BeTrue();
        processor.Registers.StatusRegister.Should().Be(M68000StatusBits.Implemented);
        processor.Registers.SupervisorStackPointer.Should().Be(0x7000u);

        view.InstructionSet.Name.Should().Be(M68000Isa.Name);
    }

    /// <summary>
    ///  The program counter is the next instruction's address at a boundary and the current one's within it;
    ///  setting it runs from there.
    /// </summary>
    [TestMethod]
    public void ProgramCounterFollowsExecution()
    {
        M68000TestBus bus = new();

        // NOP, MOVE.L #$12345678,D0, NOP; and a NOP at $3000.
        bus.Load(0x1000, 0x4E71, 0x203C, 0x1234, 0x5678, 0x4E71);
        bus.Load(0x3000, 0x4E71, 0x4E71);
        M68000Processor<M68000TestBus> processor = Create(bus);
        ICpuDebugView view = processor;
        view.ProgramCounter.Should().Be(0x1000u);

        // The prefetch fills first, then the NOP runs.
        RunInstruction(processor);
        view.ProgramCounter.Should().Be(0x1000u);
        RunInstruction(processor);
        view.ProgramCounter.Should().Be(0x1002u);
        processor.Step();
        processor.IsInstructionBoundary.Should().BeFalse();
        view.ProgramCounter.Should().Be(0x1002u, "the MOVE is in progress");
        Action midInstruction = () => view.TrySetRegister("D1", 1);
        midInstruction.Should().Throw<InvalidOperationException>();
        RunInstruction(processor);
        view.ProgramCounter.Should().Be(0x1008u);
        view.TryGetRegister("D0", out uint moved).Should().BeTrue();
        moved.Should().Be(0x1234_5678u);

        view.TrySetRegister("PC", 0x3000).Should().BeTrue();
        view.ProgramCounter.Should().Be(0x3000u);
        processor.Step();
        processor.IsInstructionBoundary.Should().BeFalse();
        view.ProgramCounter.Should().Be(0x3000u, "the refill is in progress");
        RunInstruction(processor);
        RunInstruction(processor);
        view.ProgramCounter.Should().Be(0x3002u);
    }

    /// <summary>
    ///  Unknown names return false whatever the value; SR and CCR refuse values they can't hold, changing nothing.
    /// </summary>
    [TestMethod]
    public void UnknownNamesAndWideValuesAreRefused()
    {
        ICpuDebugView view = Create();
        view.TrySetRegister("D3", 0x55).Should().BeTrue();
        foreach (string name in (string[])["", "A8", "D", "SP", "X", "PSW"])
        {
            foreach (uint value in (uint[])[0, 256, 65536, int.MaxValue, uint.MaxValue])
            {
                view.TrySetRegister(name, value).Should().BeFalse();
            }

            view.TryGetRegister(name, out _).Should().BeFalse();
        }

        Action wideStatus = () => view.TrySetRegister("sr", 0x1_0000);
        wideStatus.Should().Throw<ArgumentOutOfRangeException>();
        Action wideCodes = () => view.TrySetRegister("ccr", 0x100);
        wideCodes.Should().Throw<ArgumentOutOfRangeException>();
        view.TryGetRegister("SR", out uint status).Should().BeTrue();
        status.Should().Be(0x2700u);
        view.TryGetRegister("D3", out uint data).Should().BeTrue();
        data.Should().Be(0x55u);
    }

    /// <summary>
    ///  Setting a register leaves a pending trace alone, and is refused while a reset is pending.
    /// </summary>
    [TestMethod]
    public void SettingLeavesPendingExceptionsAlone()
    {
        M68000TestBus bus = new();

        // Trace vector at $24 -> $4000; NOPs at $1000 and $4000.
        bus.Load(0x24, 0x0000, 0x4000);
        bus.Load(0x1000, 0x4E71, 0x4E71, 0x4E71);
        bus.Load(0x4000, 0x4E71);
        M68000Processor<M68000TestBus> processor = Create(bus, status: 0xA700);
        ICpuDebugView view = processor;

        // The prefetch fills, then the traced NOP runs; the trace exception comes after it.
        RunInstruction(processor);
        RunInstruction(processor);
        view.TrySetRegister("D0", 7).Should().BeTrue();
        RunInstruction(processor);
        view.ProgramCounter.Should().Be(0x4000u, "the trace exception after the NOP was taken");

        processor.Reset();
        Action pending = () => view.TrySetRegister("D0", 1);
        pending.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  The status is running, waiting after a <c>STOP</c>, and stopped once a double bus fault halts the 68000;
    ///  registers can't be set while it waits or is halted, and the clock goes on.
    /// </summary>
    [TestMethod]
    public void StatusFollowsStopAndHalt()
    {
        M68000TestBus bus = new();

        // STOP #$2700; then an odd program counter with an odd stack pointer faults twice.
        bus.Load(0x1000, 0x4E72, 0x2700);
        M68000Processor<M68000TestBus> processor = Create(bus);
        ICpuDebugView view = processor;
        view.Status.Should().Be(ProcessorExecutionStatus.Running);
        Run(processor, 40);
        view.Status.Should().Be(ProcessorExecutionStatus.Waiting);
        Action set = () => view.TrySetRegister("D0", 1);
        set.Should().Throw<InvalidOperationException>();

        M68000Registers faulting = processor.Registers;
        faulting.ProgramCounter = 0x2001;
        faulting.SupervisorStackPointer = 0x8001;
        processor.Registers = faulting;
        Run(processor, 100);
        processor.IsHalted.Should().BeTrue();
        view.Status.Should().Be(ProcessorExecutionStatus.Stopped);
        set.Should().Throw<InvalidOperationException>();
        ulong clocks = view.CycleCount;
        processor.Step();
        view.CycleCount.Should().BeGreaterThan(clocks);
    }

    private static uint Value(int i) => (0x0101_0101u * (uint)(i + 1)) ^ 0x8000_0000u;

    private static M68000Processor<M68000TestBus> Create(M68000TestBus? bus = null, ushort status = 0x2700) =>
        new(bus ?? new())
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                SupervisorStackPointer = 0x8000,
                UserStackPointer = 0x9000,
                StatusRegister = status
            }
        };

    private static void RunInstruction(M68000Processor<M68000TestBus> processor)
    {
        do
        {
            processor.Step();
        }
        while (!processor.IsInstructionBoundary);
    }

    private static void Run(M68000Processor<M68000TestBus> processor, int steps)
    {
        for (int i = 0; i < steps; i++)
        {
            processor.Step();
        }
    }
}
