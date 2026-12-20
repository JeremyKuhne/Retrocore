// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  The 68000 core on hand-built programs, so the build checks it without the external fixtures.
/// </summary>
[TestClass]
public class M68000CoreTests
{
    private const ushort SupervisorMasked = 0x2700;

    /// <summary>
    ///  Setting the registers fills the prefetch; MOVEQ and a long MOVE to a short absolute address then run in their
    ///  documented clocks, with their flags and bus cycles.
    /// </summary>
    [TestMethod]
    public void MovesRunInTheirClocks()
    {
        M68000TestBus bus = new();
        bus.Load(0x1000, 0x72FF, 0x21C1, 0x2000, 0x4E71);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                SupervisorStackPointer = 0x8000,
                StatusRegister = SupervisorMasked
            }
        };

        RunInstruction(processor).Should().Be(8, "the two prefetches that refill the queue");
        RunInstruction(processor).Should().Be(4, "MOVEQ is one prefetch");
        processor.Registers.D1.Should().Be(0xFFFF_FFFF);
        (processor.Registers.StatusRegister & 0x1F).Should().Be(0x08, "MOVEQ #-1 sets N and clears Z, V and C");

        bus.Cycles.Clear();
        RunInstruction(processor).Should().Be(16, "MOVE.L Dn,(xxx).W is 4 cycles");
        bus.Memory.AsSpan(0x2000, 4).ToArray().Should().Equal(0xFF, 0xFF, 0xFF, 0xFF);
        bus.Cycles.Select(cycle => (cycle.Address, cycle.Operation)).Should().Equal(
            (0x1006u, BusOperation.Read),
            (0x2000u, BusOperation.Write),
            (0x2002u, BusOperation.Write),
            (0x1008u, BusOperation.Read));

        processor.Registers.ProgramCounter.Should().Be(0x1006u, "the NOP is next");
    }

    /// <summary>
    ///  ADDQ carries out of a long register into X and C, and CMP sets the flags without changing the register.
    /// </summary>
    [TestMethod]
    public void ArithmeticSetsTheFlags()
    {
        M68000TestBus bus = new();
        bus.Load(0x1000, 0x70FF, 0x5280, 0xB280, 0x4E71);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                D1 = 5,
                SupervisorStackPointer = 0x8000,
                StatusRegister = SupervisorMasked
            }
        };

        RunInstruction(processor);
        RunInstruction(processor);
        RunInstruction(processor).Should().Be(8, "ADDQ.L #1,D0 is a prefetch and 4 idle clocks");
        processor.Registers.D0.Should().Be(0u);
        (processor.Registers.StatusRegister & 0x1F).Should().Be(0x15, "X, Z and C");

        RunInstruction(processor).Should().Be(6, "CMP.L D0,D1 is a prefetch and 2 idle clocks");
        processor.Registers.D1.Should().Be(5u);
        (processor.Registers.StatusRegister & 0x1F).Should().Be(0x10, "5 - 0: X kept, the rest clear");
    }

    /// <summary>
    ///  A register shift takes two clocks a bit, and the last bit out goes to X and C.
    /// </summary>
    [TestMethod]
    public void ShiftsTakeTwoClocksABit()
    {
        M68000TestBus bus = new();
        bus.Load(0x1000, 0xE188, 0x4E71);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                D0 = 0x0180_0001,
                SupervisorStackPointer = 0x8000,
                StatusRegister = SupervisorMasked
            }
        };

        RunInstruction(processor);
        RunInstruction(processor).Should().Be(24, "LSL.L #8,D0 is a prefetch, 4 idle clocks and 2 a bit");
        processor.Registers.D0.Should().Be(0x8000_0100u);
        (processor.Registers.StatusRegister & 0x1F).Should().Be(0x19, "X, N and C from the last bit out");
    }

    /// <summary>
    ///  A word write to an odd address stacks a group 0 frame and continues at vector 3's handler.
    /// </summary>
    [TestMethod]
    public void OddWriteTakesAnAddressError()
    {
        M68000TestBus bus = new();
        bus.Load(0x000C, 0x0000, 0x3000);
        bus.Load(0x1000, 0x3080);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                A0 = 0x2001,
                SupervisorStackPointer = 0x8000,
                StatusRegister = SupervisorMasked
            }
        };

        RunInstruction(processor);
        RunInstruction(processor).Should().Be(
            58,
            "the faulted cycle, 8 idle clocks, 7 frame writes, 2 vector reads and the refill with its 2 idle clocks");

        M68000Registers registers = processor.Registers;
        registers.ProgramCounter.Should().Be(0x3000u);
        registers.SupervisorStackPointer.Should().Be(0x8000u - 14);
        ushort Word(uint address) => (ushort)((bus.Memory[address] << 8) | bus.Memory[address + 1]);
        Word(0x8000 - 14).Should().Be(0x3080 & 0xFFE0 | 0x05, "a data write in supervisor mode");
        Word(0x8000 - 12).Should().Be(0x0000);
        Word(0x8000 - 10).Should().Be(0x2001, "the faulting address");
        Word(0x8000 - 8).Should().Be(0x3080, "the opcode");
        Word(0x8000 - 6).Should().Be(SupervisorMasked | 0x04, "MOVE sets Z from D0 before its write");
    }

    /// <summary>
    ///  Registers read back as set before the refill runs, and can be set again then.
    /// </summary>
    [TestMethod]
    public void RegistersReadBackBeforeTheRefill()
    {
        M68000Processor<M68000TestBus> processor = new(new M68000TestBus());
        M68000Registers registers = new()
        {
            ProgramCounter = 0x1000,
            SupervisorStackPointer = 0x8000,
            StatusRegister = SupervisorMasked
        };

        Action early = processor.Step;
        early.Should().Throw<InvalidOperationException>("nothing says where to run yet");
        processor.Registers = registers;
        processor.IsInstructionBoundary.Should().BeTrue();
        processor.Registers.Should().Be(registers);
        processor.Registers = registers with { ProgramCounter = 0x2000 };
        processor.Registers.ProgramCounter.Should().Be(0x2000u);
        RunInstruction(processor).Should().Be(8);
        processor.Registers.ProgramCounter.Should().Be(0x2000u);
    }

    /// <summary>
    ///  An odd address-error vector faults again before the handler starts, which halts the 68000.
    /// </summary>
    [TestMethod]
    public void AddressErrorInAddressErrorHalts()
    {
        M68000TestBus bus = new();
        bus.Load(0x000C, 0x0000, 0x3001);
        bus.Load(0x1000, 0x3080);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                A0 = 0x2001,
                SupervisorStackPointer = 0x8000,
                StatusRegister = SupervisorMasked
            }
        };

        RunInstruction(processor);
        RunInstruction(processor);
        processor.IsHalted.Should().BeTrue();
        processor.IsInstructionBoundary.Should().BeTrue();
        processor.Registers.SupervisorStackPointer.Should().Be(0x8000u - 14, "only the first fault stacked a frame");
        int cycles = bus.Cycles.Count;
        processor.Step();
        bus.Cycles.Count.Should().Be(cycles, "a halted 68000 runs no cycles");
    }

    /// <summary>
    ///  DIVU by zero takes the divide-by-zero trap: the program counter after the instruction and the status register
    ///  go on the supervisor stack, and the 68000 continues at vector 5's handler with the register unchanged. No
    ///  SingleStepTests case divides by zero, so this checks the path.
    /// </summary>
    [TestMethod]
    public void DivideByZeroTraps()
    {
        M68000TestBus bus = new();
        bus.Load(0x14, 0x0000, 0x2000);
        bus.Load(0x1000, 0x80C1);
        bus.Load(0x2000, 0x4E71, 0x4E71);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                D0 = 100,
                ProgramCounter = 0x1000,
                SupervisorStackPointer = 0x8000,
                StatusRegister = SupervisorMasked
            }
        };

        RunInstruction(processor);
        RunInstruction(processor).Should().Be(38, "the manual gives 38 clocks for a divide by zero");
        M68000Registers registers = processor.Registers;
        registers.ProgramCounter.Should().Be(0x2000u);
        registers.SupervisorStackPointer.Should().Be(0x7FFAu);
        registers.D0.Should().Be(100u);
        bus.Memory.AsSpan(0x7FFA, 6).ToArray().Should().Equal(0x27, 0x00, 0x00, 0x00, 0x10, 0x02);
    }

    /// <summary>
    ///  STOP loads the status register and stops: the program counter reads back as the instruction after it, and
    ///  each step idles four clocks, saved and loaded state included.
    /// </summary>
    [TestMethod]
    public void StopStops()
    {
        M68000TestBus bus = new();
        bus.Load(0x1000, 0x4E72, 0x2015, 0x4E71);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                SupervisorStackPointer = 0x8000,
                StatusRegister = SupervisorMasked
            }
        };

        RunInstruction(processor);
        RunInstruction(processor).Should().Be(4);
        processor.IsStopped.Should().BeTrue();
        processor.Registers.ProgramCounter.Should().Be(0x1004u);
        processor.Registers.StatusRegister.Should().Be(0x2015);

        M68000Registers saved = processor.SaveState(out ushort ir, out ushort irc);
        processor.LoadState(saved, ir, irc, processor.IsStopped);
        ulong clocks = processor.Clocks;
        processor.Step();
        (processor.Clocks - clocks).Should().Be(4);
        processor.IsStopped.Should().BeTrue();
        bus.Cycles.Should().HaveCount(2, "only the refill's two prefetches, none after STOP");
    }

    /// <summary>
    ///  TAS reads and writes its byte in one read-modify-write cycle, which the bus sees, setting bit 7 after taking
    ///  N and Z from the byte.
    /// </summary>
    [TestMethod]
    public void TestAndSetLocksTheBus()
    {
        M68000TestBus bus = new();
        bus.Load(0x1000, 0x4AD0, 0x4E71, 0x4E71);
        bus.Memory[0x3000] = 0x05;
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                A0 = 0x3000,
                ProgramCounter = 0x1000,
                SupervisorStackPointer = 0x8000,
                StatusRegister = SupervisorMasked
            }
        };

        RunInstruction(processor);
        bus.Cycles.Clear();
        RunInstruction(processor).Should().Be(14, "a read, two idle clocks, a write and a prefetch");
        bus.Memory[0x3000].Should().Be(0x85);
        (processor.Registers.StatusRegister & 0x0F).Should().Be(0, "the byte was neither negative nor zero");
        bus.Cycles.Select(cycle => (cycle.Address, cycle.Operation, cycle.Access.IsReadModifyWrite)).Should().Equal(
            (0x3000u, BusOperation.Read, true),
            (0x3000u, BusOperation.Write, true),
            (0x1004u, BusOperation.Read, false));
    }

    /// <summary>
    ///  An opcode the 68000 does not have, such as the 68010's MOVEC, takes the illegal instruction exception: the
    ///  opcode's own address is stacked and the 68000 continues at vector 4's handler.
    /// </summary>
    [TestMethod]
    public void IllegalOpcodeTraps()
    {
        M68000TestBus bus = new();
        bus.Load(0x10, 0x0000, 0x2000);
        bus.Load(0x1000, 0x4E7B, 0x0801);
        bus.Load(0x2000, 0x4E71, 0x4E71);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                SupervisorStackPointer = 0x8000,
                StatusRegister = SupervisorMasked
            }
        };

        RunInstruction(processor);
        RunInstruction(processor).Should().Be(34, "four clocks, then the frame and the vector");
        M68000Registers registers = processor.Registers;
        registers.ProgramCounter.Should().Be(0x2000u);
        registers.SupervisorStackPointer.Should().Be(0x7FFAu);
        bus.Memory.AsSpan(0x7FFA, 6).ToArray().Should().Equal(0x27, 0x00, 0x00, 0x00, 0x10, 0x00);
    }

    /// <summary>
    ///  <see cref="M68000Processor{TBus}.IsSupervisor"/> tracks supervisor-to-user transitions and trap re-entry
    ///  without constructing <see cref="M68000Processor{TBus}.Registers"/>.
    /// </summary>
    [TestMethod]
    public void IsSupervisorTracksStatusTransitionsAndTraps()
    {
        M68000TestBus bus = new();
        bus.Load(0x80, 0x0000, 0x2000);             // TRAP #0 vector -> $2000
        bus.Load(0x1000, 0x027C, 0xDFFF, 0x4E40);   // ANDI #$DFFF,SR; TRAP #0
        bus.Load(0x2000, 0x4E71, 0x4E71);           // NOP; NOP
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = 0x1000,
                SupervisorStackPointer = 0x8000,
                UserStackPointer = 0x7000,
                StatusRegister = SupervisorMasked
            }
        };

        processor.IsSupervisor.Should().BeTrue();
        RunInstruction(processor);
        RunInstruction(processor);
        processor.IsSupervisor.Should().BeFalse();
        (processor.Registers.StatusRegister & 0x2000).Should().Be(0);

        RunInstruction(processor);
        processor.IsSupervisor.Should().BeTrue();
        (processor.Registers.StatusRegister & 0x2000).Should().Be(0x2000);
    }

    // Steps to the next instruction boundary, returning the clocks taken.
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
