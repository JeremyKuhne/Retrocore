// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6800;
using Retrocore.Debug.Language;
using Retrocore.Hosting;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The documented MC6800 instruction set in native assembly.
/// </summary>
[TestClass]
public class M6800AssemblerTests
{
    /// <summary>
    ///  Motorola's encodings, including the unsigned indexed byte and big-endian words.
    /// </summary>
    /// <param name="source">The instruction.</param>
    /// <param name="expected">Its bytes.</param>
    [TestMethod]
    [DataRow("NOP", "01")]
    [DataRow("LDAA #$42", "86 42")]
    [DataRow("LDAA $FF", "96 FF")]
    [DataRow("LDAA >$FF", "B6 00 FF")]
    [DataRow("LDAA $100", "B6 01 00")]
    [DataRow("LDAA $FF,X", "A6 FF")]
    [DataRow("LDX #$1234", "CE 12 34")]
    [DataRow("CPX #$8000", "8C 80 00")]
    [DataRow("JSR $20", "BD 00 20")]
    [DataRow("JMP 0,X", "6E 00")]
    [DataRow("BRA $1000", "20 FE")]
    [DataRow("WAI", "3E")]
    [DataRow("SWI", "3F")]
    public void AssemblesDocumentedInstructions(string source, string expected)
    {
        AssemblyResult result = Assemble(source, expected.Split(' ').Length);
        result.Diagnostics.Should().BeEmpty();
        Hex(result.Sections[0].Bytes.Span).Should().Be(expected);
    }

    /// <summary>
    ///  Later-family instructions and operands outside the indexed byte range are rejected.
    /// </summary>
    /// <param name="source">The invalid instruction.</param>
    [TestMethod]
    [DataRow("LDAA $100,X")]
    [DataRow("LDAA 5,Y")]
    [DataRow("LDD #$1234")]
    [DataRow("PSHS A")]
    public void RejectsUnsupportedInstructions(string source)
    {
        Assemble(source).Diagnostics.Should().NotBeEmpty();
    }

    /// <summary>
    ///  The exporter preserves each documented opcode and leaves undefined opcodes as bytes.
    /// </summary>
    [TestMethod]
    public void ExportsEveryOpcodeWithoutChangingBytes()
    {
        InstructionSet set = M6800Isa.InstructionSet;
        byte[] image = [.. Enumerable.Range(0, 256).SelectMany(opcode => WithOperands(set, (byte)opcode))];
        DisassemblyResult result = Disassembler.Disassemble(image, 0x2000, set);
        string source = result.ExportSource();
        AssemblyResult assembled = new NativeAssembler().Assemble(new AssemblySource(source, "export.asm"), result.Options);

        assembled.Diagnostics.Should().BeEmpty(source);
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    /// <summary>
    ///  An indexed jump's offset is not a fixed target; a relative branch resolves from the next instruction.
    /// </summary>
    [TestMethod]
    public void DecodesControlFlowAndNominalTiming()
    {
        Disassembler.TryDecode([0x6E, 0xFF], 0x1000, M6800Isa.InstructionSet, out DisassembledInstruction jump)
            .Should().BeTrue();

        jump.Flow.Should().Be(DisassemblyFlow.IndirectJump);
        jump.DirectTarget.Should().BeNull();
        jump.Operand.Should().Be(0xFF);
        jump.Encoding.Cycles.Should().Be(4);

        Disassembler.TryDecode([0x26, 0x80], 0x1000, M6800Isa.InstructionSet, out DisassembledInstruction branch)
            .Should().BeTrue();

        branch.DirectTarget.Should().Be((ushort)0x0F82);
        branch.Encoding.Cycles.Should().Be(4);
        branch.Encoding.CyclesTaken.Should().Be(4);
    }

    /// <summary>
    ///  An unsigned offset from X is not an address for references, labels, listings or patch analysis.
    /// </summary>
    /// <param name="opcode">An indexed read, write, jump or call.</param>
    [TestMethod]
    [DataRow(0xA6)]
    [DataRow(0xA7)]
    [DataRow(0x6E)]
    [DataRow(0xAD)]
    public void IndexedOffsetsDoNotNameStaticAddresses(int opcode)
    {
        AnalysisProject project = new([(byte)opcode, 0x34, 0x39], 0x2000, M6800Isa.InstructionSet)
        {
            Mode = DisassemblyMode.Linear,
            FollowVectors = false
        };

        project.Symbols[0x34] = "OffsetAddress";
        DisassemblyResult result = Disassembler.Analyze(project);

        result.GetReferencesTo(0x34).Length.Should().Be(0);
        result.ExportSource().Should().Contain("$34,X").And.NotContain("OffsetAddress,X");
        ListingOperands.OperandAddress(result.Instructions[0], directPage: null).Should().Be(((int?)null, (int?)null));
        AssemblyResult assembled = new NativeAssembler().Assemble(new AssemblySource(result.ExportSource(), "export.asm"), result.Options);
        assembled.Diagnostics.Should().BeEmpty();
        assembled.Sections[0].Bytes.ToArray().Should().Equal((byte)opcode, 0x34, 0x39);
    }

    /// <summary>
    ///  Direct page accesses remain addresses, while an indexed store has no fixed patch range.
    /// </summary>
    [TestMethod]
    public void DirectAddressesRemainDistinctFromIndexedOffsets()
    {
        Disassembler.TryDecode([0x97, 0x34], 0x2000, M6800Isa.InstructionSet, out DisassembledInstruction direct)
            .Should().BeTrue();

        Disassembler.TryDecode([0xA7, 0x34], 0x2000, M6800Isa.InstructionSet, out DisassembledInstruction indexed)
            .Should().BeTrue();

        AnalysisProject project = new([0x97, 0x34, 0x39], 0x2000, M6800Isa.InstructionSet) { FollowVectors = false };
        Disassembler.Analyze(project).GetReferencesTo(0x34).Length.Should().Be(1);
        ListingOperands.OperandAddress(direct, directPage: null).Target.Should().Be(0x34);
        AnalysisRoutineEngine engine = new(M6800Isa.InstructionSet, new byte[0x10000], new bool[0x10000], _ => null, _ => null);
        engine.StoredBytes(direct).First.Should().Be(0x34);
        engine.StoredBytes(direct).Count.Should().BeGreaterThan(0);
        engine.StoredBytes(indexed).Count.Should().Be(0);
    }

    /// <summary>
    ///  SWI stops flow tracing; continuing after it resumes at the next byte without a 6502 BRK signature.
    /// </summary>
    [TestMethod]
    public void SoftwareInterruptFlowResumesAtTheNextByte()
    {
        AnalysisProject project = new([0x3F, 0x01, 0x39], 0x2000, M6800Isa.InstructionSet) { FollowVectors = false };
        DisassemblyResult stopped = Disassembler.Analyze(project);
        stopped.Instructions.Should().ContainSingle().Which.Flow.Should().Be(DisassemblyFlow.Break);
        project.StopOnBreak = false;
        Disassembler.Analyze(project).Instructions.Select(instruction => instruction.Address)
            .Should().Equal(0x2000, 0x2001, 0x2002);
    }

    /// <summary>
    ///  Instruction completion and hover do not treat the MC6800 as a 6502.
    /// </summary>
    [TestMethod]
    public void LanguageDocumentationHandlesM6800()
    {
        InstructionDocs.MnemonicsFor(M6800Isa.InstructionSet).Should().Contain("LDAA");
        InstructionDocs.MnemonicsFor(M6800Isa.InstructionSet).Should().Contain("BHS");
        InstructionDocs.IsMnemonic("LDAA").Should().BeTrue();
        InstructionDocs.Describe("LDAA", M6800Isa.InstructionSet).Should().Contain("indexed `offset,X`");
        InstructionDocs.Brief("JSR", M6800Isa.InstructionSet).Should().NotBeNull();
        InstructionDocs.Describe("CPX", M6800Isa.InstructionSet).Should().Contain("without the low-byte borrow");
        foreach (IsaEncoding encoding in M6800Isa.InstructionSet.Encodings)
        {
            string mnemonic = M6800Isa.InstructionSet.MnemonicName(encoding.Mnemonic);
            InstructionDocs.Brief(mnemonic, M6800Isa.InstructionSet).Should().NotBeNull(mnemonic);
        }
    }

    private static byte[] WithOperands(InstructionSet set, byte opcode)
    {
        byte[] padded = [opcode, 0x34, 0x12];
        return set.TryDecode(padded, out int encoding) ? padded[..set.Size(encoding)] : [opcode];
    }

    private static AssemblyResult Assemble(string source, int size = 8) =>
        new NativeAssembler().Assemble(
            new AssemblySource($".cpu M6800\n{source}\n", "test.asm"),
            new AssemblyOptions(M6800Isa.Name, origin: 0x1000, imageSize: size));

    private static string Hex(ReadOnlySpan<byte> bytes) =>
        string.Join(' ', bytes.ToArray().Select(value => value.ToString("X2")));
}
