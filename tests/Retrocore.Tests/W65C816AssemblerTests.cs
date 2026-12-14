// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.W65C816;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The W65C816 instruction descriptions encode fields that need more than the default word emitter.
/// </summary>
[TestClass]
public sealed class W65C816AssemblerTests
{
    /// <summary>
    ///  Long addresses and fixed signatures occupy their declared widths.
    /// </summary>
    [TestMethod]
    public void AssemblesLongAddressesAndSignatureBytes()
    {
        AssemblyResult result = Assemble("jml $123456\nbrk $A5", 6);

        result.Diagnostics.Should().BeEmpty();
        result.Sections.Should().ContainSingle().Which.Bytes.ToArray()
            .Should().Equal(0x5C, 0x56, 0x34, 0x12, 0x00, 0xA5);
    }

    /// <summary>
    ///  Absolute program-bank operands accept labels in the current nonzero program bank.
    /// </summary>
    /// <param name="mnemonic">The instruction using an absolute program-bank operand.</param>
    /// <param name="opcode">Its opcode.</param>
    [TestMethod]
    [DataRow("jmp", 0x4C)]
    [DataRow("jsr", 0x20)]
    public void AssemblesProgramBankWordTargets(string mnemonic, int opcode)
    {
        AssemblyResult result = Assemble($"{mnemonic} target\nnop\ntarget:\nnop", 5, origin: 0x120000);

        result.Diagnostics.Should().BeEmpty();
        result.Sections.Should().ContainSingle().Which.Bytes.ToArray()
            .Should().Equal((byte)opcode, 0x04, 0x00, 0xEA, 0xEA);
    }

    /// <summary>
    ///  Relative program-bank targets use the low 16-bit PC and wrap within the current bank.
    /// </summary>
    /// <param name="mnemonic">The relative instruction.</param>
    /// <param name="imageSize">The assembled image size.</param>
    /// <param name="opcode">Its opcode.</param>
    [TestMethod]
    [DataRow("bra", 4, 0x80)]
    [DataRow("brl", 5, 0x82)]
    public void AssemblesProgramBankRelativeTargets(string mnemonic, int imageSize, int opcode)
    {
        AssemblyResult result = Assemble(
            $"{mnemonic} target\nnop\ntarget:\nnop",
            imageSize,
            origin: 0x120000);

        result.Diagnostics.Should().BeEmpty();
        byte[] expected = opcode == 0x80
            ? [0x80, 0x01, 0xEA, 0xEA]
            : [0x82, 0x01, 0x00, 0xEA, 0xEA];

        result.Sections.Should().ContainSingle().Which.Bytes.ToArray().Should().Equal(expected);
    }

    /// <summary>
    ///  Program-bank operands cannot silently branch or jump into another bank.
    /// </summary>
    /// <param name="source">The instruction with a cross-bank target.</param>
    /// <param name="imageSize">The instruction size.</param>
    [TestMethod]
    [DataRow("jmp $130000", 3)]
    [DataRow("bra $130000", 2)]
    public void RejectsProgramBankTargetsOutsideTheCurrentBank(string source, int imageSize)
    {
        AssemblyResult result = Assemble(source, imageSize, origin: 0x120000);

        result.Diagnostics.Should().ContainSingle()
            .Which.Message.Should().Contain("current PBR bank");
    }

    /// <summary>
    ///  A long address outside the 24-bit bus cannot be silently truncated.
    /// </summary>
    [TestMethod]
    public void RejectsLongAddressesOutsideTheBusWidth()
    {
        AssemblyResult result = Assemble("jml $1000000", 4);

        result.Diagnostics.Should().ContainSingle()
            .Which.Message.Should().Contain("24-bit address range");
    }

    /// <summary>
    ///  Block-move operands remain source, destination in syntax and destination, source on the wire.
    /// </summary>
    /// <param name="mnemonic">The block-move instruction.</param>
    /// <param name="opcode">Its opcode.</param>
    [TestMethod]
    [DataRow("mvn", 0x54)]
    [DataRow("mvp", 0x44)]
    public void ReversesBlockMoveOperandsWhenEmittingBytes(string mnemonic, int opcode)
    {
        AssemblyResult result = Assemble($"{mnemonic} $12,$34", 3);

        result.Diagnostics.Should().BeEmpty();
        result.Sections.Should().ContainSingle().Which.Bytes.ToArray().Should().Equal((byte)opcode, 0x34, 0x12);
    }

    /// <summary>
    ///  The assembler rejects immediates when their width depends on an unknown M/X mode.
    /// </summary>
    /// <param name="source">The immediate instruction.</param>
    [TestMethod]
    [DataRow("lda #$12")]
    [DataRow("ldx #$12")]
    public void RejectsModeDependentImmediateWidths(string source)
    {
        AssemblyResult result = Assemble(source, 3);

        result.Diagnostics.Should().ContainSingle()
            .Which.Message.Should().Contain("M/X CPU mode");
    }

    /// <summary>
    ///  Long fields use the instruction set's byte order.
    /// </summary>
    [TestMethod]
    public void LongFieldsHonorBigEndianSets()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            endian big
            address-bits 24
            [forms]
            LongAddress "{}" fields=long
            [Cpu]
            01 LOAD LongAddress
            """).InstructionSets["Cpu"];

        NativeAssembler assembler = new(new Dictionary<string, InstructionSet> { ["Cpu"] = set });
        AssemblyResult result = assembler.Assemble(
            new AssemblySource("load $123456", "BigEndianLong.asm"),
            new AssemblyOptions("Cpu", 0x1000, 4));

        result.Diagnostics.Should().BeEmpty();
        result.Sections.Should().ContainSingle().Which.Bytes.ToArray().Should().Equal(0x01, 0x12, 0x34, 0x56);
    }

    private static AssemblyResult Assemble(string source, int imageSize, int origin = 0x1000)
    {
        NativeAssembler assembler = new(new Dictionary<string, InstructionSet>
        {
            [W65C816Isa.Name] = W65C816Isa.Set
        });

        return assembler.Assemble(
            new AssemblySource(source, "W65C816.asm"),
            new AssemblyOptions(W65C816Isa.Name, origin, imageSize));
    }
}
