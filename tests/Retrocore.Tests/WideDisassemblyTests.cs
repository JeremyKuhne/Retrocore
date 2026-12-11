// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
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

    /// <summary>
    ///  Analysis models 16-bit address spaces, so it refuses a wider set rather than aliasing its targets.
    /// </summary>
    [TestMethod]
    public void AnalysisRefusesWideSets()
    {
        Action create = () =>
        {
            _ = new AnalysisProject([0x4E, 0x71], 0, M68000Isa.InstructionSet);
        };

        create.Should().Throw<ArgumentException>().WithParameterName("set");
    }
}
