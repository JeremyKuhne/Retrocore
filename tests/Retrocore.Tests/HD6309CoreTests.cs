// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;

namespace Retrocore.Tests;

/// <summary>
///  What the HD6309 does that the programs and MAME do not cover: the traps, a block transfer an interrupt stops, the
///  register arithmetic of 8 bits, and the division and multiplication results and times in David Banks's
///  "Undocumented 6309 Behaviours".
/// </summary>
[TestClass]
public sealed class HD6309CoreTests
{
    private const ushort Program = 0x1000;
    private const ushort TrapHandler = 0x2000;
    private const ushort InterruptHandler = 0x3000;
    private const ushort Stack = 0x0800;

    /// <summary>
    ///  An undefined instruction traps through $FFF0 with MD's bit 6 set, stacking W only in native mode.
    /// </summary>
    /// <param name="code">The instruction.</param>
    /// <param name="native">Whether the processor runs in native mode.</param>
    [TestMethod]
    [DataRow("15", false)]
    [DataRow("15", true)]
    [DataRow("1000", false)]
    [DataRow("1100", true)]
    [DataRow("A692", false)]
    [DataRow("A6BF", true)]
    [DataRow("113850", false)]
    public void UndefinedInstructionsTrap(string code, bool native)
    {
        (M6809Processor<M6809TestBus> cpu, M6809TestBus bus) = Create(code, native);
        cpu.StepInstruction(100);

        M6809Registers r = cpu.Registers;
        r.PC.Should().Be(TrapHandler);
        r.MD.Should().Be((byte)(0x40 | (native ? 1 : 0)));
        (r.CC & 0xD0).Should().Be(0xD0, "E, F and I are set");
        r.S.Should().Be((ushort)(Stack - (native ? 14 : 12)));
        bus.Memory[r.S + 1].Should().Be((byte)0x12);
        bus.Memory[r.S + 2].Should().Be((byte)0x34);
        if (native)
        {
            bus.Memory[r.S + 3].Should().Be((byte)0x56);
            bus.Memory[r.S + 4].Should().Be((byte)0x78);
        }
    }

    /// <summary>
    ///  A division by zero traps with MD's bit 7 set and the dividend as it was.
    /// </summary>
    /// <param name="code">The instruction.</param>
    /// <param name="native">Whether the processor runs in native mode.</param>
    /// <param name="flags">The N, Z, V and C it stacks, from all of them set.</param>
    /// <param name="cycles">Its cycles, the trap's among them.</param>
    [TestMethod]
    [DataRow("118D00", false, 0x05, 25 - 2)]
    [DataRow("118D00", true, 0x05, 25)]
    [DataRow("118E0000", false, 0x0D, 34 - 10)]
    [DataRow("118E0000", true, 0x0D, 34 - 8)]
    public void DivisionByZeroTraps(string code, bool native, int flags, int cycles)
    {
        (M6809Processor<M6809TestBus> cpu, M6809TestBus bus) = Create(code, native);
        cpu.Registers = cpu.Registers with { CC = 0x5F };
        cpu.StepInstruction(100);

        M6809Registers r = cpu.Registers;
        r.PC.Should().Be(TrapHandler);
        ((int)cpu.CycleCount).Should().Be(cycles);
        r.MD.Should().Be((byte)(0x80 | (native ? 1 : 0)));
        r.Q.Should().Be(0x1234_5678u);
        (bus.Memory[r.S] & 0x0F).Should().Be(flags);
    }

    /// <summary>
    ///  BITMD sets Z by the error bits it tests and clears them; LDMD writes only the mode bits.
    /// </summary>
    [TestMethod]
    public void ModeInstructionsReachTheirBitsOnly()
    {
        (M6809Processor<M6809TestBus> cpu, _) = Create("113C40113C40113DFE", native: true);
        cpu.Registers = cpu.Registers with { MD = 0xC1 };
        cpu.StepInstruction();
        (cpu.Registers.MD, cpu.Registers.CC & 4).Should().Be(((byte)0x81, 0));
        cpu.StepInstruction();
        (cpu.Registers.MD, cpu.Registers.CC & 4).Should().Be(((byte)0x81, 4));
        cpu.StepInstruction();
        cpu.Registers.MD.Should().Be((byte)0x82);
    }

    /// <summary>
    ///  DIVD's result, flags and cycles when the quotient fits, fits only unsigned, and does not fit.
    /// </summary>
    /// <param name="dividend">D.</param>
    /// <param name="divisor">The operand.</param>
    /// <param name="result">D after.</param>
    /// <param name="flags">N, Z, V and C after.</param>
    /// <param name="cycles">The immediate form's cycles.</param>
    [TestMethod]
    [DataRow(0x3006, 0x60, 0x0680, 0x0A, 24)]
    [DataRow(0x0064, 0x07, 0x020E, 0x00, 25)]
    [DataRow(0xFF9C, 0x07, 0xFEF2, 0x08, 26)]
    [DataRow(0xFF9C, 0xF9, 0xFE0E, 0x00, 27)]
    [DataRow(0x0003, 0x07, 0x0300, 0x04, 25)]
    [DataRow(0x4000, 0x02, 0x4000, 0x02, 12)]
    [DataRow(0xC000, 0x02, 0x4000, 0x0A, 13)]
    public void DivideD(int dividend, int divisor, int result, int flags, int cycles)
    {
        (M6809Processor<M6809TestBus> cpu, _) = Create($"118D{divisor:X2}", native: false);
        cpu.Registers = cpu.Registers with { A = (byte)(dividend >> 8), B = (byte)dividend, CC = 0x5F };
        cpu.StepInstruction(100);
        ((int)cpu.Registers.D, cpu.Registers.CC & 0x0F, (int)cpu.CycleCount).Should().Be((result, flags, cycles));
    }

    /// <summary>
    ///  DIVQ's result, flags and cycles when the quotient fits, fits only unsigned, and does not fit.
    /// </summary>
    /// <param name="dividend">Q.</param>
    /// <param name="divisor">The operand.</param>
    /// <param name="result">Q after.</param>
    /// <param name="flags">N, Z, V and C after.</param>
    /// <param name="cycles">The immediate form's cycles.</param>
    [TestMethod]
    [DataRow(0x0001_0000u, 0x0007, 0x0002_2492u, 0x00, 34)]
    [DataRow(0xFFFF_0000u, 0x0007, 0xFFFE_DB6Eu, 0x08, 35)]
    [DataRow(0x0001_2345u, 0x0002, 0x0001_91A2u, 0x02, 34)]
    [DataRow(0x4000_0000u, 0x0002, 0x4000_0000u, 0x02, 13)]
    [DataRow(0xC000_0000u, 0xFFFE, 0x4000_0000u, 0x0A, 15)]
    public void DivideQ(uint dividend, int divisor, uint result, int flags, int cycles)
    {
        (M6809Processor<M6809TestBus> cpu, _) = Create($"118E{divisor:X4}", native: false);
        cpu.Registers = WithQ(cpu.Registers, dividend) with { CC = 0x5F };
        cpu.StepInstruction(100);
        (cpu.Registers.Q, cpu.Registers.CC & 0x0F, (int)cpu.CycleCount).Should().Be((result, flags, cycles));
    }

    /// <summary>
    ///  MULD takes two more cycles with a negative operand, and its Z is of the high word alone.
    /// </summary>
    /// <param name="left">D.</param>
    /// <param name="right">The operand.</param>
    /// <param name="result">Q after.</param>
    /// <param name="zero">Whether Z is set.</param>
    /// <param name="cycles">The immediate form's cycles.</param>
    [TestMethod]
    [DataRow(0x0003, 0x0005, 0x0000_000Fu, true, 28)]
    [DataRow(0x4000, 0x0100, 0x0040_0000u, false, 28)]
    [DataRow(0xFFFF, 0x0005, 0xFFFF_FFFBu, false, 30)]
    [DataRow(0xFFFF, 0xFFFF, 0x0000_0001u, true, 30)]
    public void MultiplyD(int left, int right, uint result, bool zero, int cycles)
    {
        (M6809Processor<M6809TestBus> cpu, _) = Create($"118F{right:X4}", native: false);
        cpu.Registers = cpu.Registers with { A = (byte)(left >> 8), B = (byte)left };
        cpu.StepInstruction(100);
        (cpu.Registers.Q, (cpu.Registers.CC & 4) != 0, (int)cpu.CycleCount).Should().Be((result, zero, cycles));
    }

    /// <summary>
    ///  DAA with C set adds more to an A of $80-$99 than the 6809 does.
    /// </summary>
    /// <param name="accumulator">A.</param>
    /// <param name="halfCarry">Whether H is set.</param>
    /// <param name="expected">A after.</param>
    [TestMethod]
    [DataRow(0x7F, false, 0xE5)]
    [DataRow(0x80, false, 0x00)]
    [DataRow(0x8F, false, 0x15)]
    [DataRow(0x90, true, 0x06)]
    [DataRow(0x97, false, 0x07)]
    [DataRow(0x98, false, 0x00)]
    [DataRow(0x98, true, 0x00)]
    [DataRow(0x99, false, 0x01)]
    [DataRow(0x99, true, 0x00)]
    [DataRow(0x9A, false, 0x00)]
    public void DecimalAdjustAfterCarry(int accumulator, bool halfCarry, int expected)
    {
        (M6809Processor<M6809TestBus> cpu, _) = Create("19", native: false);
        cpu.Registers = cpu.Registers with { A = (byte)accumulator, CC = (byte)(0x51 | (halfCarry ? 0x20 : 0)) };
        cpu.StepInstruction();
        cpu.Registers.A.Should().Be((byte)expected);
    }

    /// <summary>
    ///  An interrupt stops a block transfer after a read; the transfer reads that byte again once the handler returns.
    /// </summary>
    [TestMethod]
    public void AnInterruptedBlockTransferGoesOn()
    {
        (M6809Processor<M6809TestBus> cpu, M6809TestBus bus) = Create("113812", native: true);
        bus.Memory[InterruptHandler] = 0x3B;
        for (int index = 0; index < 5; index++) { bus.Memory[0x4000 + index] = (byte)(0xA0 + index); }
        cpu.Registers = cpu.Registers with { X = 0x4000, Y = 0x5000, E = 0, F = 5, CC = 0x04 };

        // The first byte is read in the seventh cycle and the second in the tenth.
        for (int cycle = 0; cycle < 9; cycle++) { cpu.StepCycle(); }
        cpu.Signals = M6809Signals.InterruptRequest;
        while (cpu.Registers.PC != InterruptHandler) { cpu.StepCycle(); }

        M6809Registers r = cpu.Registers;
        int moved = 5 - r.W;
        moved.Should().BeInRange(1, 2);
        r.X.Should().Be((ushort)(0x4000 + moved));
        r.Y.Should().Be((ushort)(0x5000 + moved));
        bus.Memory[r.S + 12].Should().Be((byte)(Program >> 8), "the instruction is to run again");
        bus.Memory[r.S + 13].Should().Be((byte)(Program & 0xFF));
        (bus.Memory[r.S] & 4).Should().Be(0, "Z is clear until the transfer ends");

        cpu.Signals = M6809Signals.None;
        while (cpu.Registers.PC != Program + 3) { cpu.StepInstruction(100); }
        r = cpu.Registers;
        (r.X, r.Y, r.W, r.CC & 4).Should().Be(((ushort)0x4005, (ushort)0x5005, (ushort)0, 4));
        bus.Memory.AsSpan(0x5000, length: 6).ToArray().Should().Equal(0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0x00);
    }

    /// <summary>
    ///  A block transfer from and to one register reads each even byte and writes the odd one after it.
    /// </summary>
    [TestMethod]
    public void BlockTransferWithOneRegister()
    {
        (M6809Processor<M6809TestBus> cpu, M6809TestBus bus) = Create("113811", native: false);
        cpu.Registers = cpu.Registers with { X = 0x4000, E = 0, F = 2 };
        for (int index = 0; index < 4; index++) { bus.Memory[0x4000 + index] = (byte)(0xA0 + index); }
        cpu.StepInstruction(100);
        bus.Memory.AsSpan(0x4000, length: 4).ToArray().Should().Equal(0xA0, 0xA0, 0xA2, 0xA2);
        cpu.Registers.X.Should().Be((ushort)0x4004);
        cpu.CycleCount.Should().Be(6ul + 2 * 3);
    }

    /// <summary>
    ///  Register arithmetic with an 8-bit destination takes 8 bits, and the zero register keeps nothing.
    /// </summary>
    [TestMethod]
    public void RegisterArithmeticHasTheDestinationsWidth()
    {
        // ADDR A,F; SUBR E,B; ORR V,A (its low byte); ADDR X,0; CMPR 0,D.
        (M6809Processor<M6809TestBus> cpu, _) = Create("10308F1032E910357810301C1037C0", native: true);
        cpu.Registers = cpu.Registers with { V = 0x01C0, X = 0x1111 };
        cpu.StepInstruction();
        cpu.Registers.W.Should().Be((ushort)0x568A);
        cpu.StepInstruction();
        cpu.Registers.D.Should().Be((ushort)0x12DE);
        (cpu.Registers.CC & 0x0F).Should().Be(0x09);
        cpu.StepInstruction();
        cpu.Registers.A.Should().Be((byte)0xD2);
        M6809Registers before = cpu.Registers;
        cpu.StepInstruction();
        (cpu.Registers with { PC = 0, CC = 0 }).Should().Be(before with { PC = 0, CC = 0 });
        cpu.StepInstruction();
        cpu.Registers.D.Should().Be((ushort)0xD2DE);
    }

    /// <summary>
    ///  The MC6809 keeps the registers it does not have zero, so it cannot be put in native mode.
    /// </summary>
    [TestMethod]
    public void TheMC6809HasNoMode()
    {
        M6809Processor<M6809TestBus> cpu = new(new());
        cpu.Registers = new() { A = 1, E = 2, F = 3, V = 4, MD = 3 };
        cpu.Registers.Should().Be(new M6809Registers { A = 1 });
    }

    /// <summary>
    ///  Reset leaves native mode; V keeps its value.
    /// </summary>
    [TestMethod]
    public void ResetClearsTheMode()
    {
        (M6809Processor<M6809TestBus> cpu, _) = Create("12", native: true);
        cpu.Registers = cpu.Registers with { MD = 0xC3, V = 0xBEEF };
        cpu.Reset();
        while (cpu.IsResetting) { cpu.StepCycle(); }
        (cpu.Registers.MD, cpu.Registers.V).Should().Be(((byte)0, (ushort)0xBEEF));
    }

    /// <summary>
    ///  Each indexed mode leaves its address and adds its cycles, here to LEAX's: the "HD63B09EP Technical Reference
    ///  Guide"'s for the direct modes and those of "The 6309 Book" for the indirect ones, but for [E,Y], [F,Y] and
    ///  [n,W], which take the direct mode's and the three every other indirection adds.
    /// </summary>
    /// <param name="postbyte">The postbyte and its offset.</param>
    /// <param name="emulation">The cycles it adds in emulation mode.</param>
    /// <param name="native">The cycles it adds in native mode.</param>
    /// <param name="address">The address, from Y at $4000, D at $1234 and W at $5678.</param>
    [TestMethod]
    [DataRow("A4", 0, 0, 0x4000)]
    [DataRow("3F", 1, 1, 0x3FFF)]
    [DataRow("A8FF", 1, 1, 0x3FFF)]
    [DataRow("A90100", 4, 3, 0x4100)]
    [DataRow("A6", 1, 1, 0x4012)]
    [DataRow("A5", 1, 1, 0x4034)]
    [DataRow("A7", 1, 1, 0x4056)]
    [DataRow("AA", 1, 1, 0x4078)]
    [DataRow("AB", 4, 2, 0x5234)]
    [DataRow("AE", 4, 1, 0x9678)]
    [DataRow("A0", 2, 1, 0x4000)]
    [DataRow("A1", 3, 2, 0x4000)]
    [DataRow("A2", 2, 1, 0x3FFF)]
    [DataRow("A3", 3, 2, 0x3FFE)]
    [DataRow("8C10", 1, 1, 0x1013)]
    [DataRow("8D0100", 5, 3, 0x1104)]
    [DataRow("8F", 0, 0, 0x5678)]
    [DataRow("AF0100", 5, 2, 0x5778)]
    [DataRow("CF", 3, 1, 0x5678)]
    [DataRow("EF", 3, 1, 0x5676)]
    [DataRow("B4", 3, 3, 0x4001)]
    [DataRow("B802", 4, 4, 0x4003)]
    [DataRow("B90100", 7, 7, 0x4101)]
    [DataRow("B1", 6, 6, 0x4001)]
    [DataRow("B6", 4, 4, 0x4013)]
    [DataRow("B5", 4, 4, 0x4035)]
    [DataRow("B7", 4, 4, 0x4057)]
    [DataRow("BA", 4, 4, 0x4079)]
    [DataRow("BB", 7, 7, 0x5235)]
    [DataRow("BE", 7, 7, 0x9679)]
    [DataRow("9C10", 4, 4, 0x0000)]
    [DataRow("9D3000", 8, 8, 0x4005)]
    [DataRow("B00100", 8, 8, 0x5779)]
    [DataRow("9F4000", 5, 5, 0x4001)]
    [DataRow("90", 3, 3, 0x5679)]
    [DataRow("D0", 6, 6, 0x5679)]
    [DataRow("F0", 6, 6, 0x5677)]
    public void IndexedModesTakeTheDocumentsCycles(string postbyte, int emulation, int native, int address)
    {
        foreach (bool isNative in (bool[])[false, true])
        {
            (M6809Processor<M6809TestBus> cpu, M6809TestBus bus) = Create("30" + postbyte, isNative);

            // A pointer holds the address after its own; [$10,PCR] reads a zero one.
            for (int pointer = 0x4000; pointer < 0xA000; pointer += 2)
            {
                bus.Memory[pointer] = (byte)((pointer + 1) >> 8);
                bus.Memory[pointer + 1] = (byte)(pointer + 1);
            }

            cpu.Registers = cpu.Registers with { Y = 0x4000 };
            cpu.StepInstruction(100);
            (cpu.Registers.X, (int)cpu.CycleCount).Should().Be(((ushort)address, 4 + (isNative ? native : emulation)));
        }
    }

    /// <summary>
    ///  Stack instructions and block transfers take the Guide's cycles in both modes.
    /// </summary>
    /// <param name="code">The instruction.</param>
    /// <param name="emulation">Its emulation mode cycles.</param>
    /// <param name="native">Its native mode cycles.</param>
    [TestMethod]
    [DataRow("34FF", 17, 16)]
    [DataRow("35FF", 17, 16)]
    [DataRow("3602", 6, 5)]
    [DataRow("3702", 6, 5)]
    [DataRow("113801", 12, 12)]
    public void OtherTimes(string code, int emulation, int native)
    {
        foreach (bool isNative in (bool[])[false, true])
        {
            (M6809Processor<M6809TestBus> cpu, _) = Create(code, isNative);
            cpu.Registers = cpu.Registers with { E = 0, F = 2 };
            cpu.StepInstruction(100);
            ((int)cpu.CycleCount).Should().Be(isNative ? native : emulation);
        }
    }

    private static M6809Registers WithQ(M6809Registers r, uint q) =>
        r with { A = (byte)(q >> 24), B = (byte)(q >> 16), E = (byte)(q >> 8), F = (byte)q };

    private static (M6809Processor<M6809TestBus> Cpu, M6809TestBus Bus) Create(string code, bool native)
    {
        M6809TestBus bus = new();
        Convert.FromHexString(code).CopyTo(bus.Memory, Program);
        SetVector(0xFFF0, TrapHandler);
        SetVector(0xFFF8, InterruptHandler);
        SetVector(0xFFFE, Program);
        M6809Processor<M6809TestBus> cpu = new(bus, M6809Variant.HD6309);
        M6809Registers registers = new()
        {
            PC = Program,
            X = 0x4000,
            Y = 0x4800,
            U = 0x0400,
            S = Stack,
            CC = 0x50,
            MD = native ? (byte)1 : (byte)0
        };

        cpu.Registers = WithQ(registers, 0x1234_5678);
        return (cpu, bus);

        void SetVector(int address, ushort target)
        {
            bus.Memory[address] = (byte)(target >> 8);
            bus.Memory[address + 1] = (byte)target;
        }
    }
}
