// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  The 68000's reset, interrupts, trace and bus errors, which SingleStepTests does not cover, against the manual's
///  sequences and clocks.
/// </summary>
[TestClass]
public class M68000ExceptionTests
{
    private const uint Handler = 0x2000;

    /// <summary>
    ///  Reset reads the supervisor stack pointer and the program counter from the first two vectors, in supervisor
    ///  program space, then fills the prefetch, in 40 clocks, leaving supervisor mode with interrupts masked.
    /// </summary>
    [TestMethod]
    public void ResetReadsTheFirstVectors()
    {
        M68000TestBus bus = new();
        bus.Load(0, 0x0000, 0x8000, 0x0000, 0x1000);
        bus.Load(0x1000, 0x4E71, 0x4E71);
        M68000Processor<M68000TestBus> processor = new(bus);
        processor.Reset();

        RunInstruction(processor).Should().Be(40);
        bus.Cycles.Take(4).Select(cycle => cycle.Address).Should().Equal(0u, 2u, 4u, 6u);
        M68000FunctionCode[] codes = [.. bus.Cycles.Take(4).Select(cycle => cycle.Access.FunctionCode)];
        codes.Should().OnlyContain(code => code == M68000FunctionCode.SupervisorProgram, "reset's vectors are in program space");
        M68000Registers registers = processor.Registers;
        registers.SupervisorStackPointer.Should().Be(0x8000u);
        registers.ProgramCounter.Should().Be(0x1000u);
        registers.StatusRegister.Should().Be(0x2700);
    }

    /// <summary>
    ///  An interrupt above the mask is taken before the next instruction: the acknowledge returns a vector number,
    ///  the frame holds that instruction's address and the old status, and the mask rises to the level; 44 clocks.
    /// </summary>
    [TestMethod]
    public void InterruptTakesTheAcknowledgedVector()
    {
        M68000TestBus bus = Program(vector: 64);
        bus.Memory[0xFF_FFF7] = 64;
        M68000Processor<M68000TestBus> processor = Start(bus, status: 0x2000);
        processor.InterruptLevel = 3;

        RunInstruction(processor).Should().Be(44);
        processor.Registers.ProgramCounter.Should().Be(Handler);
        processor.Registers.StatusRegister.Should().Be(0x2300);
        Frame(bus, 0x7FFA).Should().Equal(0x20, 0x00, 0x00, 0x00, 0x10, 0x00);
        bus.Cycles.Should().Contain(cycle =>
            cycle.Address == 0xFF_FFF6 && cycle.Access.IsInterruptAcknowledge && cycle.Access.Strobes == M68000DataStrobes.Lower);
    }

    /// <summary>
    ///  A peripheral answering the acknowledge asks for the level's autovector; a bus error makes it spurious.
    /// </summary>
    /// <param name="ending">How the bus ends the acknowledge.</param>
    /// <param name="vector">The vector the 68000 takes.</param>
    [TestMethod]
    [DataRow(BusEnding.Peripheral, 27)]
    [DataRow(BusEnding.BusError, 24)]
    public void InterruptAutovectorsOrIsSpurious(BusEnding ending, int vector)
    {
        M68000TestBus bus = Program(vector);
        bus.Respond = (_, access, _) => access.IsInterruptAcknowledge ? new BusResponse(ending) : BusResponse.Acknowledged;
        M68000Processor<M68000TestBus> processor = Start(bus, status: 0x2000);
        processor.InterruptLevel = 3;

        RunInstruction(processor).Should().Be(44);
        processor.Registers.ProgramCounter.Should().Be(Handler);
        processor.Registers.StatusRegister.Should().Be(0x2300);
        Frame(bus, 0x7FFA).Should().Equal(0x20, 0x00, 0x00, 0x00, 0x10, 0x00);
    }

    /// <summary>
    ///  An interrupt at the mask waits. Level 7 is taken as it rises even with the mask at 7, and not again while it
    ///  is held; once the mask drops below 7, the held level is above it and is taken again.
    /// </summary>
    [TestMethod]
    public void MaskHoldsOffAllButLevelSeven()
    {
        M68000TestBus bus = Program(vector: 31);
        bus.Respond = (_, access, _) => access.IsInterruptAcknowledge ? BusResponse.Peripheral : BusResponse.Acknowledged;
        M68000Processor<M68000TestBus> processor = Start(bus, status: 0x2600);
        processor.InterruptLevel = 6;
        RunInstruction(processor).Should().Be(4, "a NOP, since 6 is not above a mask of 6");

        SetStatus(processor, 0x2700);
        processor.InterruptLevel = 7;
        RunInstruction(processor).Should().Be(44, "the rise to 7, with the mask at 7");
        processor.Registers.ProgramCounter.Should().Be(Handler);
        processor.Registers.StatusRegister.Should().Be(0x2700);
        RunInstruction(processor).Should().Be(4, "the handler's NOP: level 7 held does not interrupt again");

        SetStatus(processor, 0x2600);
        RunInstruction(processor).Should().Be(44, "7 is above a mask of 6");
    }

    /// <summary>
    ///  A rise to 7 that drops to a level the mask holds off before the 68000 reaches a boundary is not taken.
    /// </summary>
    [TestMethod]
    public void LevelSevenDroppedBeforeTakenIsNotTaken()
    {
        M68000TestBus bus = Program(vector: 31);
        M68000Processor<M68000TestBus> processor = Start(bus, status: 0x2700);
        processor.InterruptLevel = 7;
        processor.InterruptLevel = 3;

        RunInstruction(processor).Should().Be(4, "a NOP");
        processor.Registers.ProgramCounter.Should().Be(0x1002u);
    }

    /// <summary>
    ///  A bus error while reset reads its vectors halts the 68000, as a double bus fault does.
    /// </summary>
    [TestMethod]
    public void BusErrorInResetHalts()
    {
        M68000TestBus bus = Program(vector: 1);
        bus.Respond = (address, _, _) => address == 4 ? BusResponse.BusError : BusResponse.Acknowledged;
        M68000Processor<M68000TestBus> processor = new(bus);
        processor.Reset();

        for (int step = 0; step < 20 && !processor.IsHalted; step++)
        {
            processor.Step();
        }

        processor.IsHalted.Should().BeTrue();
    }

    /// <summary>
    ///  A prefetch the bus ends with an error takes the bus error exception with IR as it was: the frame's
    ///  instruction word is the opcode that was running, not the word that would have followed it.
    /// </summary>
    [TestMethod]
    public void BusErrorInPrefetchKeepsTheOpcode()
    {
        M68000TestBus bus = Program(vector: 2);
        bus.Load(0x1000, 0x4E71, 0x7001);
        bus.Respond = (address, _, _) => address == 0x1004 ? BusResponse.BusError : BusResponse.Acknowledged;
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                SupervisorStackPointer = 0x8000,
                StatusRegister = 0x2700
            }
        };

        // The refill reads $1000 and $1002; the NOP's prefetch of $1004 faults.
        processor.Step();
        processor.Step();
        RunInstruction(processor);
        processor.Registers.ProgramCounter.Should().Be(Handler);
        bus.Memory.AsSpan(0x8000 - 14 + 6, 2).ToArray().Should().Equal(0x4E, 0x71);
    }

    /// <summary>
    ///  Reset from user mode loads only the supervisor stack pointer; the user stack pointer keeps its value.
    /// </summary>
    [TestMethod]
    public void ResetKeepsTheUserStackPointer()
    {
        M68000TestBus bus = Program(vector: 1);
        bus.Load(0, 0x0000, 0x7000);
        M68000Processor<M68000TestBus> processor = Start(bus, status: 0x0000);
        processor.Reset();

        RunInstruction(processor).Should().Be(40);
        M68000Registers registers = processor.Registers;
        registers.SupervisorStackPointer.Should().Be(0x7000u);
        registers.UserStackPointer.Should().Be(0x9000u);
        registers.ProgramCounter.Should().Be(Handler);
        registers.StatusRegister.Should().Be(0x2700);
    }

    /// <summary>
    ///  An interrupt ends a STOP, stacking the address after it.
    /// </summary>
    [TestMethod]
    public void InterruptEndsStop()
    {
        M68000TestBus bus = Program(vector: 25);
        bus.Load(0x1000, 0x4E72, 0x2000);
        bus.Respond = (_, access, _) => access.IsInterruptAcknowledge ? BusResponse.Peripheral : BusResponse.Acknowledged;
        M68000Processor<M68000TestBus> processor = Start(bus, status: 0x2700);

        RunInstruction(processor);
        processor.IsStopped.Should().BeTrue();
        processor.Step();
        processor.IsStopped.Should().BeTrue("nothing is pending");

        processor.InterruptLevel = 1;
        RunInstruction(processor);
        processor.IsStopped.Should().BeFalse();
        processor.Registers.ProgramCounter.Should().Be(Handler);
        Frame(bus, 0x7FFA).Should().Equal(0x20, 0x00, 0x00, 0x00, 0x10, 0x04);
    }

    /// <summary>
    ///  With T set, an instruction is followed by the trace exception, which stacks the next instruction's address
    ///  and clears T; 34 clocks.
    /// </summary>
    [TestMethod]
    public void TraceFollowsTheInstruction()
    {
        M68000TestBus bus = Program(vector: 9);
        M68000Processor<M68000TestBus> processor = Start(bus, status: 0xA000);

        RunInstruction(processor).Should().Be(4, "the NOP runs first");
        RunInstruction(processor).Should().Be(34);
        processor.Registers.ProgramCounter.Should().Be(Handler);
        processor.Registers.StatusRegister.Should().Be(0x2000);
        Frame(bus, 0x7FFA).Should().Equal(0xA0, 0x00, 0x00, 0x00, 0x10, 0x02);
    }

    /// <summary>
    ///  A read the bus ends with an error takes the bus error exception, with a group 0 frame holding the address.
    /// </summary>
    [TestMethod]
    public void BusErrorTakesVectorTwo()
    {
        M68000TestBus bus = Program(vector: 2);
        bus.Load(0x1000, 0x3010);
        bus.Respond = (address, access, _) => address == 0x4000 && !access.IsProgram
            ? BusResponse.BusError
            : BusResponse.Acknowledged;

        M68000Processor<M68000TestBus> processor = Start(bus, status: 0x2700);
        M68000Registers registers = processor.Registers;
        registers.A0 = 0x4000;
        processor.Registers = registers;
        RunInstruction(processor);

        RunInstruction(processor);
        processor.Registers.ProgramCounter.Should().Be(Handler);
        processor.Registers.SupervisorStackPointer.Should().Be(0x8000u - 14);
        bus.Memory.AsSpan(0x8000 - 12, 4).ToArray().Should().Equal(0x00, 0x00, 0x40, 0x00);
    }

    // A program of NOPs at $1000 and $2000, with the vector pointing at $2000.
    private static M68000TestBus Program(int vector)
    {
        M68000TestBus bus = new();
        bus.Load((uint)vector * 4, 0x0000, (ushort)Handler);
        bus.Load(0x1000, 0x4E71, 0x4E71, 0x4E71, 0x4E71);
        bus.Load(Handler, 0x4E71, 0x4E71, 0x4E71, 0x4E71);
        return bus;
    }

    // A 68000 at $1000 whose prefetch is filled.
    private static M68000Processor<M68000TestBus> Start(M68000TestBus bus, ushort status)
    {
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                SupervisorStackPointer = 0x8000,
                UserStackPointer = 0x9000,
                StatusRegister = status
            }
        };

        RunInstruction(processor);
        bus.Cycles.Clear();
        return processor;
    }

    // Replaces the status register, then refills the prefetch from the same program counter.
    private static void SetStatus(M68000Processor<M68000TestBus> processor, ushort status)
    {
        M68000Registers registers = processor.Registers;
        registers.StatusRegister = status;
        processor.Registers = registers;
        RunInstruction(processor);
    }

    // The six bytes of a group 1 or 2 frame: the status register, then the program counter.
    private static byte[] Frame(M68000TestBus bus, int address) => bus.Memory.AsSpan(address, 6).ToArray();

    private static ulong RunInstruction(M68000Processor<M68000TestBus> processor)
    {
        ulong start = processor.Clocks;
        do
        {
            processor.Step();
        }
        while (!processor.IsInstructionBoundary);

        return processor.Clocks - start;
    }
}
