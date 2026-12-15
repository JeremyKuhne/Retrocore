// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6800;
using Retrocore.Debug.Language;
using Retrocore.Isa;
using Retrocore.Perf;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The MC6801 model: its added instructions, its cycle counts and Table F-1's cycle-by-cycle bus activity
///  (MC6801 Reference Manual, second edition, 1983).
/// </summary>
[TestClass]
public class M6801CoreTests
{
    private const BusOperation R = BusOperation.Read;
    private const BusOperation W = BusOperation.Write;

    /// <summary>
    ///  Every documented encoding runs for its documented duration.
    /// </summary>
    [TestMethod]
    public void EveryDocumentedOpcodeRetiresAtItsCycleCount()
    {
        foreach (IsaEncoding encoding in M6800Isa.M6801InstructionSet.Encodings)
        {
            M6800Processor<RamBus> cpu = Create(encoding.OpcodeByte(0), 0x20, 0x00);
            cpu.Registers = new() { S = 0x4000, X = 0x5000, A = 0x42, B = 0x81 };
            ProcessorExecutionResult result = cpu.StepInstruction();

            result.Cycles.Should().Be(encoding.Cycles, $"opcode ${encoding.OpcodeByte(0):X2}");
            result.Stop.Should().Be(encoding.OpcodeByte(0) == 0x3E ? StepStop.Waiting : StepStop.InstructionRetired);
            cpu.IsInstructionBoundary.Should().BeTrue();
        }
    }

    /// <summary>
    ///  The MC6801 table's counts are Table F-1's, for instructions the MC6800 shares (with the same or a different
    ///  count) and for those the MC6801 adds.
    /// </summary>
    /// <param name="opcode">The opcode.</param>
    /// <param name="cycles">The MC6801's count.</param>
    [TestMethod]
    [DataRow(0x08, 3)]
    [DataRow(0x20, 3)]
    [DataRow(0x32, 4)]
    [DataRow(0x39, 5)]
    [DataRow(0x3B, 10)]
    [DataRow(0x3D, 10)]
    [DataRow(0x3E, 9)]
    [DataRow(0x3F, 12)]
    [DataRow(0x6E, 3)]
    [DataRow(0x8D, 6)]
    [DataRow(0x9D, 5)]
    [DataRow(0x9F, 4)]
    [DataRow(0xAD, 6)]
    [DataRow(0xBD, 6)]
    [DataRow(0xC3, 4)]
    [DataRow(0xEC, 5)]
    [DataRow(0xFD, 5)]
    public void CycleCountsMatchTheReferenceManual(int opcode, int cycles)
    {
        M6800Isa.M6801InstructionSet.TryDecode([(byte)opcode, 0, 0], out int encoding).Should().BeTrue();
        M6800Isa.M6801InstructionSet.GetEncoding(encoding).Cycles.Should().Be((byte)cycles);
    }

    /// <summary>
    ///  The MC6800 still rejects the MC6801's added opcodes, the MC6801 still rejects undefined ones, and a snapshot
    ///  restores only into its own model.
    /// </summary>
    [TestMethod]
    public void ModelsKeepTheirOwnOpcodesAndSnapshots()
    {
        byte[] memory = new byte[65536];
        memory[0] = 0x3D;
        Action mc6800 = new M6800Processor<RamBus>(new RamBus(memory)).StepCycle;
        mc6800.Should().Throw<InvalidOperationException>().WithMessage("*MC6800*$3D*");
        Action mc6801 = Create(0x02).StepCycle;
        mc6801.Should().Throw<InvalidOperationException>().WithMessage("*MC6801*$02*");
        Create(0x01).Model.Should().Be(M6800Model.Mc6801);
        M6800Snapshot snapshot = Create(0x01).CaptureState();
        Action restore = () => new M6800Processor<RamBus>(new RamBus(memory)).RestoreState(snapshot);
        restore.Should().Throw<ArgumentException>();
        Create(0x01).RestoreState(snapshot);
    }

    /// <summary>
    ///  Each mode's bus activity follows Table F-1, including the reads of $FFFF on internal cycles.
    /// </summary>
    [TestMethod]
    public void BusActivityFollowsTableF1()
    {
        // LDD $1234 (extended): opcode, address high, address low, operand high, operand low.
        Trace(5, 0xFC, 0x12, 0x34).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0x1234), (R, 0x1235));

        // ADDD $10,X (indexed): offset, $FFFF, two operand bytes, $FFFF.
        Trace(6, 0xE3, 0x10).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF), (R, 0x3010), (R, 0x3011), (R, 0xFFFF));

        // STD $40 (direct).
        Trace(4, 0xDD, 0x40).Should().Equal((R, 0x0000), (R, 0x0001), (W, 0x0040), (W, 0x0041));

        // JSR $40 (direct): the subroutine's first opcode is read, then the return address is stacked low first.
        Trace(5, 0x9D, 0x40).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x0040), (W, 0x2000), (W, 0x1FFF));

        // JSR $1234 (extended) and JSR $10,X (indexed).
        Trace(6, 0xBD, 0x12, 0x34).Should().Equal(
            (R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0x1234), (W, 0x2000), (W, 0x1FFF));

        Trace(6, 0xAD, 0x10).Should().Equal(
            (R, 0x0000), (R, 0x0001), (R, 0xFFFF), (R, 0x3010), (W, 0x2000), (W, 0x1FFF));

        // INC $1234 (extended): read, $FFFF, write.
        Trace(6, 0x7C, 0x12, 0x34).Should().Equal(
            (R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0x1234), (R, 0xFFFF), (W, 0x1234));

        // TST $1234 (extended): read, $FFFF, then an idle cycle where the table lists a write.
        Trace(6, 0x7D, 0x12, 0x34).Should().Equal(
            (R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0x1234), (R, 0xFFFF), (BusOperation.None, 0x0000));

        // JMP $10,X: the offset, then $FFFF.
        Trace(3, 0x6E, 0x10).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF));

        // CPX #$1234: two operand bytes, then $FFFF.
        Trace(4, 0x8C, 0x12, 0x34).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0xFFFF));

        // BSR +$10: offset, $FFFF, the subroutine's first opcode, then the return address.
        Trace(6, 0x8D, 0x10).Should().Equal(
            (R, 0x0000), (R, 0x0001), (R, 0xFFFF), (R, 0x0012), (W, 0x2000), (W, 0x1FFF));

        // BNE: offset, $FFFF.
        Trace(3, 0x26, 0x10).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF));
    }

    /// <summary>
    ///  Inherent instructions' bus activity follows Table F-1.
    /// </summary>
    [TestMethod]
    public void InherentBusActivityFollowsTableF1()
    {
        Trace(3, 0x3A).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF));
        Trace(3, 0x08).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF));
        Trace(3, 0x34).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x2000));
        Trace(3, 0x31).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x2000));
        Trace(3, 0x30).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x2000));
        Trace(3, 0x36).Should().Equal((R, 0x0000), (R, 0x0001), (W, 0x2000));
        Trace(4, 0x32).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x2000), (R, 0x2001));
        Trace(4, 0x3C).Should().Equal((R, 0x0000), (R, 0x0001), (W, 0x2000), (W, 0x1FFF));
        Trace(5, 0x38).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x2000), (R, 0x2001), (R, 0x2002));
        Trace(5, 0x39).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x2000), (R, 0x2001), (R, 0x2002));
        Trace(10, 0x3D).Should().Equal(
            [(R, 0x0000), (R, 0x0001), .. Enumerable.Repeat((R, (ushort)0xFFFF), 8)]);

        Trace(10, 0x3B).Should().Equal(
            [(R, 0x0000), (R, 0x0001), (R, 0x2000), .. Enumerable.Range(1, 7).Select(offset => (R, (ushort)(0x2000 + offset)))]);

        Trace(12, 0x3F).Should().Equal(
            [
                (R, 0x0000), (R, 0x0001), .. Enumerable.Range(0, 7).Select(offset => (W, (ushort)(0x2000 - offset))),
                (R, 0x1FF9), (R, 0xFFFA), (R, 0xFFFB)
            ]);
    }

    /// <summary>
    ///  ADDD, SUBD, ASLD and LSRD set their flags from the full 16-bit D; LDD sets N and Z and clears V.
    /// </summary>
    [TestMethod]
    public void DoubleAccumulatorArithmeticSetsFlags()
    {
        // LDD #$0000; LDD #$8000; LDD #$7FFF; ADDD #$0001 overflows into the sign.
        M6800Processor<RamBus> cpu = Create(
            0xCC, 0x00, 0x00, 0xCC, 0x80, 0x00, 0xCC, 0x7F, 0xFF, 0xC3, 0x00, 0x01, 0x83, 0x80, 0x01, 0x05, 0x04);

        cpu.Registers = new() { CC = 0x02 };
        cpu.StepInstruction();
        (cpu.Registers.CC & 0x0F).Should().Be(0x04);
        cpu.StepInstruction();
        (cpu.Registers.CC & 0x0F).Should().Be(0x08);
        cpu.StepInstruction();
        (cpu.Registers.A, cpu.Registers.B).Should().Be(((byte)0x7F, (byte)0xFF));
        (cpu.Registers.CC & 0x0F).Should().Be(0);
        cpu.StepInstruction();
        (cpu.Registers.A, cpu.Registers.B).Should().Be(((byte)0x80, (byte)0x00));
        (cpu.Registers.CC & 0x0F).Should().Be(0x0A);

        // SUBD #$8001 borrows: $8000 - $8001 = $FFFF.
        cpu.StepInstruction();
        (cpu.Registers.A, cpu.Registers.B).Should().Be(((byte)0xFF, (byte)0xFF));
        (cpu.Registers.CC & 0x0F).Should().Be(0x09);

        // ASLD: C from bit 15, V = N xor C.
        cpu.StepInstruction();
        (cpu.Registers.A, cpu.Registers.B).Should().Be(((byte)0xFF, (byte)0xFE));
        (cpu.Registers.CC & 0x0F).Should().Be(0x09);

        // LSRD: N clear, C from bit 0, V = C.
        cpu.StepInstruction();
        (cpu.Registers.A, cpu.Registers.B).Should().Be(((byte)0x7F, (byte)0xFF));
        (cpu.Registers.CC & 0x0F).Should().Be(0);
    }

    /// <summary>
    ///  CPX compares all sixteen bits and sets carry.
    /// </summary>
    [TestMethod]
    public void CompareIndexSetsCarry()
    {
        M6800Processor<RamBus> cpu = Create(0x8C, 0x12, 0x35, 0x8C, 0x12, 0x34, 0x8C, 0x00, 0x01);
        cpu.Registers = new() { X = 0x1234 };
        cpu.StepInstruction();
        (cpu.Registers.CC & 0x0F).Should().Be(0x09);
        cpu.StepInstruction();
        (cpu.Registers.CC & 0x0F).Should().Be(0x04);
        cpu.StepInstruction();
        (cpu.Registers.CC & 0x0F).Should().Be(0);
    }

    /// <summary>
    ///  MUL, ABX, STD, PSHX, PULX, BRN and the direct-page JSR.
    /// </summary>
    [TestMethod]
    public void AddedInstructionsWork()
    {
        // MUL; ABX; STD $40; PSHX; LDX #0; PULX; BRN *; JSR $50 (direct).
        M6800Processor<RamBus> cpu = Create(
            0x3D, 0x3A, 0xDD, 0x40, 0x3C, 0xCE, 0x00, 0x00, 0x38, 0x21, 0xFE, 0x9D, 0x50);

        cpu.Registers = new() { A = 0xC8, B = 0x0A, X = 0x1000, S = 0x2000 };
        cpu.StepInstruction();
        (cpu.Registers.A, cpu.Registers.B).Should().Be(((byte)0x07, (byte)0xD0));
        (cpu.Registers.CC & 0x01).Should().Be(1);

        cpu.StepInstruction();
        cpu.Registers.X.Should().Be(0x10D0);

        cpu.StepInstruction();
        cpu.Bus.Memory[0x40].Should().Be(0x07);
        cpu.Bus.Memory[0x41].Should().Be(0xD0);

        cpu.StepInstruction();
        cpu.Registers.S.Should().Be(0x1FFE);
        cpu.Bus.Memory[0x2000].Should().Be(0xD0);
        cpu.Bus.Memory[0x1FFF].Should().Be(0x10);

        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.Registers.X.Should().Be(0x10D0);
        cpu.Registers.S.Should().Be(0x2000);

        cpu.StepInstruction();
        cpu.Registers.PC.Should().Be(0x000B);

        cpu.StepInstruction();
        cpu.Registers.PC.Should().Be(0x0050);
        cpu.Bus.Memory[0x2000].Should().Be(0x0D);
        cpu.Bus.Memory[0x1FFF].Should().Be(0x00);
    }

    /// <summary>
    ///  WAI stacks the state in its nine cycles, and an interrupt then takes the vector.
    /// </summary>
    [TestMethod]
    public void WaitThenInterrupt()
    {
        M6800Processor<RamBus> cpu = Create(0x0E, 0x3E);
        cpu.Bus.Memory[0xFFF8] = 0x12;
        cpu.Bus.Memory[0xFFF9] = 0x34;
        cpu.Registers = new() { S = 0x2000 };
        cpu.StepInstruction();
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.Registers.S.Should().Be(0x1FF9);
        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepInstruction();
        cpu.Registers.PC.Should().Be(0x1234);
    }

    /// <summary>
    ///  The assembler and disassembler know the MC6801's set, and the MC6800's still refuses its additions.
    /// </summary>
    [TestMethod]
    public void AssemblesAndExportsEveryOpcode()
    {
        Assemble(".cpu M6801\nLDD #$1234\nJSR $20\nMUL\n", M6800Isa.M6801Name).Sections[0].Bytes.ToArray()
            .Should().Equal(0xCC, 0x12, 0x34, 0x9D, 0x20, 0x3D);

        Assemble(".cpu M6800\nMUL\n", M6800Isa.Name).Diagnostics.Should().NotBeEmpty();

        InstructionSet set = M6800Isa.M6801InstructionSet;
        byte[] image = [.. Enumerable.Range(0, 256).SelectMany(opcode => WithOperands(set, (byte)opcode))];
        DisassemblyResult result = Disassembler.Disassemble(image, 0x2000, set);
        string source = result.ExportSource();
        AssemblyResult assembled = new NativeAssembler().Assemble(new AssemblySource(source, "export.asm"), result.Options);
        assembled.Diagnostics.Should().BeEmpty(source);
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  Every MC6801 mnemonic has hover documentation, and CPX's describes the MC6801's comparison.
    /// </summary>
    [TestMethod]
    public void LanguageDocumentationHandlesM6801()
    {
        InstructionSet set = M6800Isa.M6801InstructionSet;
        InstructionDocs.IsMnemonic("PULX").Should().BeTrue();
        InstructionDocs.Describe("CPX", set).Should().Contain("full 16-bit");
        InstructionDocs.Describe("CPX", M6800Isa.InstructionSet).Should().Contain("without the low-byte borrow");
        foreach (IsaEncoding encoding in set.Encodings)
        {
            string mnemonic = set.MnemonicName(encoding.Mnemonic);
            InstructionDocs.Brief(mnemonic, set).Should().NotBeNull(mnemonic);
        }
    }

    private static M6800Processor<RamBus> Create(params byte[] program)
    {
        RamBus bus = new(new byte[65536]);
        program.CopyTo(bus.Memory, 0);
        return new(bus, M6800Model.Mc6801);
    }

    private static (BusOperation Operation, ushort Address)[] Trace(int cycles, params byte[] program)
    {
        M6800Processor<RamBus> cpu = Create(program);
        cpu.Registers = new() { S = 0x2000, X = 0x3000 };
        (BusOperation, ushort)[] result = new (BusOperation, ushort)[cycles];
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            cpu.StepCycle();
            ProcessorCycle activity = cpu.LastCycle;
            result[cycle] = (activity.Operation, activity.Operation == BusOperation.None ? (ushort)0 : (ushort)activity.Address);
        }

        cpu.IsInstructionBoundary.Should().BeTrue();
        return result;
    }

    private static byte[] WithOperands(InstructionSet set, byte opcode)
    {
        byte[] padded = [opcode, 0x34, 0x12];
        return set.TryDecode(padded, out int encoding) ? padded[..set.Size(encoding)] : [opcode];
    }

    private static AssemblyResult Assemble(string source, string cpu) =>
        new NativeAssembler().Assemble(
            new AssemblySource(source, "test.asm"),
            new AssemblyOptions(cpu, origin: 0x1000, imageSize: 6));
}
