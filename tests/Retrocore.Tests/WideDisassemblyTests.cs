// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.W65C816;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  Decoded instructions of a CPU with wide addresses and long instructions, as the 68000 is: ten bytes, and
///  addresses and relative targets that wrap at the instruction set's address width rather than 16 bits.
/// </summary>
[TestClass]
public class WideDisassemblyTests
{
    /// <summary>
    ///  A ten-byte instruction keeps every byte, at a 24-bit address.
    /// </summary>
    [TestMethod]
    public void TenByteInstructionsKeepEveryByte()
    {
        // MOVE.L #$12345678,$00FF0000.
        byte[] bytes = [0x23, 0xFC, 0x12, 0x34, 0x56, 0x78, 0x00, 0xFF, 0x00, 0x00];
        Disassembler.TryDecode(bytes, 0xFC0100, M68000Isa.InstructionSet, out DisassembledInstruction instruction)
            .Should().BeTrue();

        instruction.Size.Should().Be(DisassembledInstruction.MaximumSize);
        instruction.Address.Should().Be(0xFC0100u);
        instruction.Mnemonic.Should().Be("MOVE.L");
        for (int index = 0; index < bytes.Length; index++) { instruction.GetByte(index).Should().Be(bytes[index]); }
        Action past = () => instruction.GetByte(10);
        past.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  A stream's addresses wrap at the set's address width.
    /// </summary>
    [TestMethod]
    public void StreamAddressesWrapAtTheAddressWidth()
    {
        // NOP, then MOVEQ #1,D0, from the top of the 68000's 16MB.
        byte[] bytes = [0x4E, 0x71, 0x70, 0x01];
        DisassembledInstruction[] instructions = new DisassembledInstruction[2];
        Disassembler.Decode(bytes, 0xFFFFFE, M68000Isa.InstructionSet, instructions, out int read, out int written)
            .Should().Be(OperationStatus.Done);

        read.Should().Be(4);
        written.Should().Be(2);
        instructions[0].Address.Should().Be(0xFFFFFEu);
        instructions[1].Address.Should().Be(0u);
    }

    /// <summary>
    ///  A 65C816 stream wraps within the program bank, including between a branch opcode and its operand.
    /// </summary>
    [TestMethod]
    public void StreamAddressesWrapWithinTheProgramBank()
    {
        DisassembledInstruction[] instructions = new DisassembledInstruction[3];
        Disassembler.Decode([0xEA, 0x80, 0xFE, 0xEA], 0x12FFFE, W65C816Isa.Set, instructions, out int read, out int written)
            .Should().Be(OperationStatus.Done);

        read.Should().Be(4);
        written.Should().Be(3);
        instructions[1].Address.Should().Be(0x12FFFFu);
        instructions[1].DirectTarget.Should().Be(0x12FFFFu);
        instructions[2].Address.Should().Be(0x120001u);
    }

    /// <summary>
    ///  The signature field occupies one byte in the encoding and two hex digits in the disassembly.
    /// </summary>
    /// <param name="opcode">The opcode with a signature byte.</param>
    /// <param name="expected">The expected disassembly.</param>
    [TestMethod]
    [DataRow(0x00, "BRK $A5")]
    [DataRow(0x02, "COP $A5")]
    [DataRow(0x42, "WDM $A5")]
    public void W65C816SignaturesFormatAsBytes(int opcode, string expected)
    {
        Disassembler.TryDecode([(byte)opcode, 0xA5], 0, W65C816Isa.Set, out DisassembledInstruction instruction)
            .Should().BeTrue();

        instruction.ToString().Should().Be(expected);
    }

    /// <summary>
    ///  Stateful disassembly resolves accumulator and index immediates to the known register width.
    /// </summary>
    /// <param name="opcode">The immediate instruction opcode.</param>
    /// <param name="eightBit">Whether the selected register is eight bits wide.</param>
    /// <param name="size">The expected instruction size.</param>
    /// <param name="expected">The expected disassembly.</param>
    [TestMethod]
    [DataRow(0xA9, true, 2, "LDA #$34")]
    [DataRow(0xA9, false, 3, "LDA #$1234")]
    [DataRow(0xA2, true, 2, "LDX #$34")]
    [DataRow(0xA2, false, 3, "LDX #$1234")]
    public void W65C816ImmediateDecodingUsesKnownRegisterWidth(int opcode, bool eightBit, int size, string expected)
    {
        byte[] bytes = [(byte)opcode, 0x34, 0x12];
        bool accumulator = opcode == 0xA9;
        IsaDecodeState state = new(
            E: false,
            M: accumulator ? eightBit : false,
            X: accumulator ? false : eightBit);

        Disassembler.TryDecode(bytes, 0, W65C816Isa.Set, out _).Should().BeFalse();
        Disassembler.TryDecode(bytes, 0, W65C816Isa.Set, state, out DisassembledInstruction instruction)
            .Should().BeTrue();

        instruction.Size.Should().Be(size);
        instruction.ToString().Should().Be(expected);
    }

    /// <summary>
    ///  Stream decoding passes the known mode bits to state-dependent instruction lengths.
    /// </summary>
    [TestMethod]
    public void W65C816StreamDecodingUsesKnownModeState()
    {
        DisassembledInstruction[] instructions = new DisassembledInstruction[2];
        IsaDecodeState state = new(E: false, M: false, X: false);

        Disassembler.Decode(
            [0xA9, 0x34, 0x12, 0xEA],
            0,
            W65C816Isa.Set,
            state,
            instructions,
            out int bytesRead,
            out int instructionsWritten).Should().Be(OperationStatus.Done);

        bytesRead.Should().Be(4);
        instructionsWritten.Should().Be(2);
        instructions[0].Size.Should().Be(3);
        instructions[0].ToString().Should().Be("LDA #$1234");
        instructions[1].Address.Should().Be(3u);
        instructions[1].Mnemonic.Should().Be("NOP");
    }

    /// <summary>
    ///  Long and signature fields are decoded at their encoded widths after a patterned opcode.
    /// </summary>
    [TestMethod]
    public void PatternOpcodesKeepLongAndSignatureOperands()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            endian big
            address-bits 24
            [forms]
            Mixed "{} {}" fields=long,signature
            [Cpu]
            0100_1110_0111_0001 TEST Mixed
            """).InstructionSets["Cpu"];

        Disassembler.TryDecode([0x4E, 0x71, 0x12, 0x34, 0x56, 0xA5], 0, set, out DisassembledInstruction instruction)
            .Should().BeTrue();

        instruction.ToString().Should().Be("TEST $123456 $A5");
    }

    /// <summary>
    ///  Block moves can repeat before continuing and are not direct branches.
    /// </summary>
    [TestMethod]
    public void BlockMovesHaveRepeatingFlow()
    {
        Disassembler.TryDecode([0x54, 0x12, 0x34], 0, W65C816Isa.Set, out DisassembledInstruction instruction)
            .Should().BeTrue();

        instruction.Flow.Should().Be(DisassemblyFlow.Repeat);
        instruction.DirectTarget.Should().BeNull();
    }

    /// <summary>
    ///  A relative target wraps at the set's address width, and is formatted with as many digits as an address.
    /// </summary>
    [TestMethod]
    public void RelativeTargetsWrapAtTheAddressWidth()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            endian big
            address-bits 24
            flow branch BNE
            [forms]
            Relative "{}" fields=rel16
            [Cpu]
            66 BNE Relative
            """).InstructionSets["Cpu"];

        // Back 6 from the end at $000003: $FFFFFD.
        Disassembler.TryDecode([0x66, 0xFF, 0xFA], 0, set, out DisassembledInstruction back).Should().BeTrue();
        back.RelativeTarget.Should().Be(0xFFFFFDu);
        back.DirectTarget.Should().Be(0xFFFFFDu);
        back.ToString().Should().Be("BNE $FFFFFD");

        // Forward past the top wraps to the bottom.
        Disassembler.TryDecode([0x66, 0x00, 0x10], 0xFFFFF0, set, out DisassembledInstruction forward).Should().BeTrue();
        forward.RelativeTarget.Should().Be(0x000003u);
        forward.ToString().Should().Be("BNE $000003");
    }

    /// <summary>
    ///  A 16-bit set's targets still wrap at 16 bits, and print with four digits.
    /// </summary>
    [TestMethod]
    public void SixteenBitTargetsStillWrapAtSixteenBits()
    {
        Disassembler.TryDecode([0xD0, 0xFC], 0x0000, ProcessorVariant.Mos6502, out DisassembledInstruction branch)
            .Should().BeTrue();

        branch.RelativeTarget.Should().Be(0xFFFEu);
        branch.ToString().Should().Be("BNE $FFFE");
    }

    /// <summary>
    ///  65C816 absolute-program targets retain the bank, long targets retain all bytes, and relative targets wrap
    ///  within the program bank.
    /// </summary>
    [TestMethod]
    public void W65C816TargetsRespectProgramBanks()
    {
        InstructionSet set = W65C816Isa.Set;

        Disassembler.TryDecode([0x4C, 0x34, 0x12], 0x12FFFE, set, out DisassembledInstruction jump).Should().BeTrue();
        jump.DirectTarget.Should().Be(0x121234u);
        jump.ToString().Should().Be("JMP $1234");

        Disassembler.TryDecode([0x6C, 0x34, 0x12], 0x12FFFE, set, out DisassembledInstruction indirectJump)
            .Should().BeTrue();

        indirectJump.Operand.Should().Be(0x1234u);
        indirectJump.DirectTarget.Should().BeNull();
        indirectJump.ToString().Should().Be("JMP ($1234)");

        Disassembler.TryDecode([0x5C, 0x56, 0x34, 0x12], 0x12FFFE, set, out DisassembledInstruction longJump)
            .Should().BeTrue();

        longJump.Operand.Should().Be(0x123456u);
        longJump.DirectTarget.Should().Be(0x123456u);
        longJump.ToString().Should().Be("JML $123456");

        Disassembler.TryDecode([0x22, 0x56, 0x34, 0x12], 0x12FFFE, set, out DisassembledInstruction call)
            .Should().BeTrue();

        call.DirectTarget.Should().Be(0x123456u);

        Disassembler.TryDecode([0x80, 0xFE], 0x12FFFF, set, out DisassembledInstruction branch).Should().BeTrue();
        branch.RelativeTarget.Should().Be(0x12FFFFu);
        branch.DirectTarget.Should().Be(0x12FFFFu);
        branch.ToString().Should().Be("BRA $12FFFF");
    }

    /// <summary>
    ///  An encoding longer than a decoded instruction holds is refused rather than losing bytes.
    /// </summary>
    [TestMethod]
    public void EncodingsLongerThanTenBytesAreRefused()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            [forms]
            Long "{} {} {} {} {}" fields=word,word,word,word,word
            [Cpu]
            01 LONG Long
            """).InstructionSets["Cpu"];

        byte[] bytes = [0x01, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

        Action single = () =>
        {
            Disassembler.TryDecode(bytes, 0, set, out _);
        };

        single.Should().Throw<InvalidOperationException>().WithMessage("*11-byte*");

        Action stream = () =>
        {
            Disassembler.Decode(bytes, 0, set, new DisassembledInstruction[1], out _, out _);
        };

        stream.Should().Throw<InvalidOperationException>().WithMessage("*11-byte*");
    }
}
