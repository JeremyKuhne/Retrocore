// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  The 68008's 8-bit bus, from the M68000 User's Manual, revision 8: section 4 for its cycles and section 7 for the
///  clocks and cycles of its instructions and exceptions.
/// </summary>
[TestClass]
public class M68008CoreTests
{
    private const uint Start = 0x1000;
    private const uint Handler = 0x3000;
    private const ushort Supervisor = 0x2700;

    // Where the address registers of the timed instructions point.
    private const uint Data = 0x4000;

    /// <summary>
    ///  Instructions take section 7's clocks, reads and writes, but for the misprints in the remarks.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Section 7 has entries that disagree with section 8's times for the same instructions on the 68000, and aren't
    ///   tested here. The idle clocks are too few in table 7-12's <c>ABCD</c> and <c>SBCD</c> between memory operands
    ///   (20, the core takes 22), table 7-3's <c>MOVE.W -(An),(d8,An,Xn)</c> (32, the core takes 36) and table 7-11's
    ///   <c>JSR (d8,PC,Xn)</c> (32, the core takes 38). Table 7-12's word <c>ADDX</c> and <c>SUBX</c> between memory
    ///   operands are 50(6/2), which is too many (the core takes 34). Table 7-6 has the rows of <c>SUBI</c> and
    ///   <c>SUBQ</c> to memory the wrong way round.
    ///  </para>
    /// </remarks>
    /// <param name="name">The instruction and its table.</param>
    /// <param name="clocks">The clocks.</param>
    /// <param name="reads">The read cycles.</param>
    /// <param name="writes">The write cycles.</param>
    /// <param name="words">The instruction's words.</param>
    [TestMethod]
    [DataRow("7-2 MOVE.B D0,D1", 8, 2, 0, new[] { 0x1200 })]
    [DataRow("7-2 MOVE.B D0,(A1)", 12, 2, 1, new[] { 0x1280 })]
    [DataRow("7-2 MOVE.B (d16,A0),(xxx).L", 40, 9, 1, new[] { 0x13E8, 0x0010, 0x0000, 0x5000 })]
    [DataRow("7-3 MOVE.W -(A0),(A1)", 26, 4, 2, new[] { 0x32A0 })]
    [DataRow("7-3 MOVE.W (xxx).L,(xxx).L", 56, 12, 2, new[] { 0x33F9, 0x0000, 0x4000, 0x0000, 0x5000 })]
    [DataRow("7-3 MOVE.W #1,(d8,A1,D0.W)", 34, 6, 2, new[] { 0x33BC, 0x0001, 0x0000 })]
    [DataRow("7-4 MOVE.L (A0)+,-(A1)", 40, 6, 4, new[] { 0x2318 })]
    [DataRow("7-4 MOVE.L (d8,PC,D0.W),(xxx).L", 66, 12, 4, new[] { 0x23FB, 0x0010, 0x0000, 0x5000 })]
    [DataRow("7-5 ADDA.W D0,A2", 12, 2, 0, new[] { 0xD4C0 })]
    [DataRow("7-5 ADD.L (A0),D1", 26, 6, 0, new[] { 0xD290 })]
    [DataRow("7-5 ADD.L D0,(A0)", 40, 6, 4, new[] { 0xD190 })]
    [DataRow("7-5 CMP.B (A0),D1", 12, 3, 0, new[] { 0xB210 })]
    [DataRow("7-5 MULU D0,D1 (no bits set)", 42, 2, 0, new[] { 0xC2C0 })]
    [DataRow("7-6 ADDI.L #1,(A0)", 56, 10, 4, new[] { 0x0690, 0x0000, 0x0001 })]
    [DataRow("7-6 ADDQ.W #1,(A0)", 24, 4, 2, new[] { 0x5250 })]
    [DataRow("7-6 MOVEQ #1,D0", 8, 2, 0, new[] { 0x7001 })]
    [DataRow("7-7 CLR.W (A0)", 24, 4, 2, new[] { 0x4250 })]
    [DataRow("7-7 TAS (A0)", 18, 3, 1, new[] { 0x4AD0 })]
    [DataRow("7-8 LSR.W (A0)", 24, 4, 2, new[] { 0xE2D0 })]
    [DataRow("7-8 LSL.L #4,D0", 20, 2, 0, new[] { 0xE988 })]
    [DataRow("7-9 BTST #0,(A0)", 20, 5, 0, new[] { 0x0810, 0x0000 })]
    [DataRow("7-10 BRA.W", 18, 4, 0, new[] { 0x6000, 0x0010 })]
    [DataRow("7-10 BNE.B not taken", 12, 2, 0, new[] { 0x6610 })]
    [DataRow("7-10 BNE.W not taken", 20, 4, 0, new[] { 0x6600, 0x0010 })]
    [DataRow("7-10 BSR.B", 34, 4, 4, new[] { 0x6110 })]
    [DataRow("7-10 DBT", 20, 4, 0, new[] { 0x50C8, 0x0010 })]
    [DataRow("7-10 DBF, counter expired", 26, 6, 0, new[] { 0x51C8, 0x0010 })]
    [DataRow("7-11 JMP (xxx).L", 24, 6, 0, new[] { 0x4EF9, 0x0000, 0x3000 })]
    [DataRow("7-11 JSR (A0)", 32, 4, 4, new[] { 0x4E90 })]
    [DataRow("7-11 LEA (d8,A0,D0.W),A2", 20, 4, 0, new[] { 0x45F0, 0x0000 })]
    [DataRow("7-11 PEA (A0)", 24, 2, 4, new[] { 0x4850 })]
    [DataRow("7-11 MOVEM.W (A0)+,D0-D1", 40, 10, 0, new[] { 0x4C98, 0x0003 })]
    [DataRow("7-11 MOVEM.L D0-D7/A0-A7,(A1)", 272, 4, 64, new[] { 0x48D1, 0xFFFF })]
    [DataRow("7-12 ADDX.B -(A0),-(A1)", 22, 4, 1, new[] { 0xD308 })]
    [DataRow("7-12 ADDX.L -(A0),-(A1)", 58, 10, 4, new[] { 0xD388 })]
    [DataRow("7-12 CMPM.L (A0)+,(A1)+", 40, 10, 0, new[] { 0xB388 })]
    [DataRow("7-13 LINK A2,#-4", 32, 4, 4, new[] { 0x4E52, 0xFFFC })]
    [DataRow("7-13 ORI #0,SR", 32, 6, 0, new[] { 0x007C, 0x0000 })]
    [DataRow("7-13 NOP", 8, 2, 0, new[] { 0x4E71 })]
    [DataRow("7-13 RESET", 136, 2, 0, new[] { 0x4E70 })]
    [DataRow("7-13 UNLK A0", 24, 6, 0, new[] { 0x4E58 })]
    [DataRow("7-14 MOVEP.L D0,(0,A0)", 32, 4, 4, new[] { 0x01C8, 0x0000 })]
    [DataRow("7-15 CHK D0,D1 (negative)", 68, 8, 6, new[] { 0x4380 })]
    [DataRow("7-15 DIVU D0,D1 by zero", 66, 8, 6, new[] { 0x82C0 })]
    [DataRow("7-15 ILLEGAL", 62, 8, 6, new[] { 0x4AFC })]
    [DataRow("7-15 TRAP #0", 62, 8, 6, new[] { 0x4E40 })]
    public void InstructionsTakeTheManualsTimes(string name, int clocks, int reads, int writes, int[] words)
    {
        (M68000TestBus bus, M68000Processor<M68000TestBus> processor) = Create([.. words.Select(word => (ushort)word)]);
        M68000Registers registers = processor.Registers;
        registers.D1 = name.Contains("CHK", StringComparison.Ordinal) ? 0xFFFFu : 0;
        registers.StatusRegister = Supervisor | 4;
        processor.LoadState(registers with { ProgramCounter = Start + 4 }, (ushort)words[0], WordAt(bus, Start + 2));
        bus.Cycles.Clear();
        ulong before = processor.Clocks;
        RunInstruction(processor);

        ((int)(processor.Clocks - before), Count(bus, BusOperation.Read), Count(bus, BusOperation.Write))
            .Should().Be((clocks, reads, writes), name);

        bus.Cycles.Should().OnlyContain(cycle => cycle.Access.IsByte);
    }

    /// <summary>
    ///  Table 7-15's interrupt, trace and reset. One of the interrupt's nine reads is its acknowledge, a single byte.
    /// </summary>
    [TestMethod]
    public void ExceptionsTakeTheManualsTimes()
    {
        (M68000TestBus bus, M68000Processor<M68000TestBus> processor) = Create(0x4E71, 0x4E71);
        processor.InterruptLevel = 7;
        bus.Cycles.Clear();
        bus.Respond = (_, access, _) => access.IsInterruptAcknowledge
            ? new BusResponse(BusEnding.Peripheral)
            : BusResponse.Acknowledged;

        Time(processor).Should().Be(72);
        Count(bus, BusOperation.Read).Should().Be(9);
        Count(bus, BusOperation.Write).Should().Be(6);
        (uint address, M68000BusAccess access, _, _, _) = bus.Cycles.Single(cycle => cycle.Access.IsInterruptAcknowledge);
        access.ByteAddress(address).Should().Be(0xFF_FFFF, "level 7 on A1-A3 and every other line high (3.1)");

        (bus, processor) = Create(0x4E71, 0x4E71);
        M68000Registers registers = processor.Registers;
        registers.StatusRegister |= 0x8000;
        processor.Registers = registers;
        RunInstruction(processor);
        Time(processor).Should().Be(8, "the NOP, traced");
        bus.Cycles.Clear();
        Time(processor).Should().Be(62);
        (Count(bus, BusOperation.Read), Count(bus, BusOperation.Write)).Should().Be((8, 6));

        processor.Reset();
        bus.Cycles.Clear();
        Time(processor).Should().Be(64);
        (Count(bus, BusOperation.Read), Count(bus, BusOperation.Write)).Should().Be((12, 0));
    }

    /// <summary>
    ///  A long write to (An) is four byte cycles from the lowest address up, each a step of its own, with the byte's
    ///  address on A0 and up.
    /// </summary>
    [TestMethod]
    public void WordsGoAByteAtATime()
    {
        (M68000TestBus bus, M68000Processor<M68000TestBus> processor) = Create(0x20BC, 0x1234, 0x5678, 0x4E71);
        bus.Cycles.Clear();
        int steps = RunInstruction(processor);
        steps.Should().Be(10);
        processor.Model.Should().Be(M68000Model.M68008);
        bus.Cycles.Select(cycle => (cycle.Access.ByteAddress(cycle.Address), cycle.Operation, cycle.Access.ByteOf(cycle.Value)))
            .Should().Equal(
                (Start + 4, BusOperation.Read, (byte)0x56),
                (Start + 5, BusOperation.Read, (byte)0x78),
                (Start + 6, BusOperation.Read, (byte)0x4E),
                (Start + 7, BusOperation.Read, (byte)0x71),
                (Data, BusOperation.Write, (byte)0x12),
                (Data + 1, BusOperation.Write, (byte)0x34),
                (Data + 2, BusOperation.Write, (byte)0x56),
                (Data + 3, BusOperation.Write, (byte)0x78),
                (Start + 8, BusOperation.Read, (byte)0),
                (Start + 9, BusOperation.Read, (byte)0));
    }

    /// <summary>
    ///  Each byte cycle has its own wait states, and another master can take the bus between a word's two.
    /// </summary>
    [TestMethod]
    public void EachByteCycleWaitsAlone()
    {
        (M68000TestBus bus, M68000Processor<M68000TestBus> processor) = Create(0x3210, 0x4E71);
        bus.Respond = (address, access, _) => address == Data && access.Strobes == M68000DataStrobes.Lower
            ? new BusResponse(BusEnding.Acknowledged, 3)
            : BusResponse.Acknowledged;

        ulong start = processor.Clocks;
        processor.Step();
        (processor.Clocks - start).Should().Be(4);
        processor.BusHeldUntil = processor.Clocks + 10;
        processor.Step();
        (processor.Clocks - start).Should().Be(14, "the word's second cycle waits for the bus");
        processor.Step();
        (processor.Clocks - start).Should().Be(21, "with its three wait states");
    }

    /// <summary>
    ///  A bus error in a word's second cycle ends the instruction there, and changes neither the register nor memory.
    /// </summary>
    [TestMethod]
    public void ABusErrorEndsAWordHalfway()
    {
        (M68000TestBus bus, M68000Processor<M68000TestBus> processor) = Create(0x3210, 0x4E71);
        bus.Load(Data, 0x1234);
        bus.Respond = (address, access, _) => address == Data && access.Strobes == M68000DataStrobes.Lower
            ? new BusResponse(BusEnding.BusError)
            : BusResponse.Acknowledged;

        bus.Cycles.Clear();

        // Table 7-15 gives 94 clocks. The core takes four more, as it does for the 68000's 50, which the 68000's own
        // tests have for an address error.
        Time(processor).Should().Be(106, "the word's two cycles, then the exception");
        (Count(bus, BusOperation.Read), Count(bus, BusOperation.Write)).Should().Be((2 + 8, 14));
        processor.Registers.D1.Should().Be(0);
        processor.Registers.ProgramCounter.Should().Be(Handler);
        uint stack = processor.Registers.SupervisorStackPointer;
        ((uint)(WordAt(bus, stack + 2) << 16) | WordAt(bus, stack + 4)).Should().Be(Data + 1, "the byte's own address");
    }

    /// <summary>
    ///  Only the two processors can be made.
    /// </summary>
    [TestMethod]
    public void RejectsOtherModels()
    {
        Action make = () => _ = new M68000Processor<M68000TestBus>((M68000Model)2, new());
        make.Should().Throw<ArgumentOutOfRangeException>();
        new M68000Processor<M68000TestBus>(new()).Model.Should().Be(M68000Model.M68000);
    }

    // A 68008 with its prefetch filled from a program, and every vector to the handler.
    private static (M68000TestBus Bus, M68000Processor<M68000TestBus> Processor) Create(params ReadOnlySpan<ushort> program)
    {
        M68000TestBus bus = new();
        for (uint vector = 0; vector < 0x400; vector += 4) { bus.Load(vector, 0, (ushort)Handler); }
        bus.Load(Start, program);
        M68000Processor<M68000TestBus> processor = new(M68000Model.M68008, bus)
        {
            Registers = new()
            {
                ProgramCounter = Start,
                SupervisorStackPointer = 0x8000,
                StatusRegister = Supervisor,
                A0 = Data,
                A1 = Data + 0x100
            }
        };

        Time(processor).Should().Be(16, "four byte cycles fill the prefetch");
        return (bus, processor);
    }

    private static int RunInstruction(M68000Processor<M68000TestBus> processor)
    {
        int steps = 0;
        do
        {
            processor.Step();
            steps++;
        }
        while (!processor.IsInstructionBoundary);

        return steps;
    }

    private static int Time(M68000Processor<M68000TestBus> processor)
    {
        ulong before = processor.Clocks;
        RunInstruction(processor);
        return (int)(processor.Clocks - before);
    }

    private static ushort WordAt(M68000TestBus bus, uint address) =>
        (ushort)((bus.Memory[address] << 8) | bus.Memory[address + 1]);

    private static int Count(M68000TestBus bus, BusOperation operation) =>
        bus.Cycles.Count(cycle => cycle.Operation == operation);
}
