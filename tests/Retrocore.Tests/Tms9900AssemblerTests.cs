// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Tms9900;
using Retrocore.Documentation;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  TMS 9900 native assembly: the text the disassembler writes assembles back to the same bytes.
/// </summary>
[TestClass]
public class Tms9900AssemblerTests
{
    private const int Origin = 0x1000;

    /// <summary>
    ///  Every opcode word the TMS 9900 decodes, with extension words of either sign, disassembles to text that
    ///  assembles back to its bytes.
    /// </summary>
    /// <param name="extensionHex">The extension words each instruction takes its words from, in hex.</param>
    [TestMethod]
    [DataRow("12345678")]
    [DataRow("FFFE8000")]
    public void EveryOpcodeRoundTrips(string extensionHex)
    {
        byte[] extension = Convert.FromHexString(extensionHex);
        InstructionSet set = Tms9900Isa.InstructionSet;
        List<byte[]> instructions = [];
        byte[] candidate = new byte[2 + extension.Length];
        extension.CopyTo(candidate, 2);
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            candidate[0] = (byte)(word >> 8);
            candidate[1] = (byte)word;
            if (set.TryDecode(candidate, out _, out int length))
            {
                instructions.Add(candidate[..length]);
            }
        }

        instructions.Count.Should().BeGreaterThan(60_000);

        // The instructions take more than 64K, so they assemble in chunks that each fit the address space.
        List<byte> chunk = [];
        foreach (byte[] instruction in instructions)
        {
            if (chunk.Count + instruction.Length > 0xC000)
            {
                RoundTrip(set, [.. chunk]);
                chunk.Clear();
            }

            chunk.AddRange(instruction);
        }

        RoundTrip(set, [.. chunk]);
    }

    private static void RoundTrip(InstructionSet set, byte[] bytes)
    {
        List<(int Offset, string Text)> lines = [];
        int offset = 0;
        while (offset < bytes.Length)
        {
            Disassembler.TryDecode(bytes.AsSpan(offset), (uint)(Origin + offset), set, out DisassembledInstruction instruction)
                .Should().BeTrue();

            lines.Add((offset, instruction.ToString()));
            offset += instruction.Size;
        }

        AssembleAndCompare(lines, bytes);
    }

    private static void AssembleAndCompare(List<(int Offset, string Text)> lines, byte[] bytes)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(string.Join('\n', lines.Select(line => "    " + line.Text)), "opcodes.asm"),
            new AssemblyOptions(Tms9900Isa.Name, Origin, bytes.Length));

        result.Diagnostics.Take(10).Select(diagnostic => $"{lines[diagnostic.StatementIndex].Text}: {diagnostic.Message}")
            .Should().BeEmpty();

        ReadOnlySpan<byte> assembled = result.Sections[0].Bytes.Span;
        assembled.Length.Should().Be(bytes.Length);
        int mismatch = assembled.CommonPrefixLength(bytes);
        if (mismatch < bytes.Length)
        {
            (int start, string text) = lines.Last(line => line.Offset <= mismatch);
            Assert.Fail($"{text} at ${Origin + start:X4} assembles to {Convert.ToHexString(assembled[start..Math.Min(start + 6, assembled.Length)])}, not {Convert.ToHexString(bytes.AsSpan(start, Math.Min(6, bytes.Length - start)))}.");
        }
    }

    /// <summary>
    ///  Instructions assemble from source, labels, jumps and every addressing mode included.
    /// </summary>
    [TestMethod]
    public void AssemblesLabelsAndJumps()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("""
                .cpu TMS9900
                Start:  LWPI $8300
                        LI R1,10
                Loop:   DEC R1
                        JNE Loop
                        MOV @Table(R2),*R3+
                        MOVB *R4,@Table
                        BL @Start
                        SBO $01
                        TB -$01
                        SRC R5,0
                Table:  .byte 1, 2, 3, 4
                """),
            new AssemblyOptions(Tms9900Isa.Name, 0x6000, 34));

        result.Diagnostics.Should().BeEmpty();
        string expected = string.Concat(
            "02E08300", "0201000A", "0601", "16FE", "CCE2601E", "D814601E", "06A06000", "1D01", "1FFF", "0B05",
            "01020304");

        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(expected);
    }

    /// <summary>
    ///  The name after an address's <c>@</c> is looked up in its scopes, as one in an immediate is, and a cheap local
    ///  there keeps its own <c>@</c>.
    /// </summary>
    [TestMethod]
    public void AnAddressNamesASymbolInItsScope()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("""
                .cpu TMS9900
                .scope Console
                .proc Start
                    bl   @Fill
                    mov  @Cursor + 2(R3), @Cursor
                    li   R1, Cursor
                    bl   @Inner::Leaf
                @loop:
                    b    @@loop
                .endproc
                .proc Fill
                    b    *R11
                .endproc
                Cursor: .word 0
                .scope Inner
                Leaf: b @Cursor
                .endscope
                .endscope
                    bl   @Console::Fill
                """),
            new AssemblyOptions(Tms9900Isa.Name, 0x6000, 34));

        result.Diagnostics.Should().BeEmpty();
        string expected = string.Concat(
            "06A06016", "C823601A6018", "02016018", "06A0601A", "04606012", "045B", "0000", "04606018", "06A06016");

        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(expected);
    }

    /// <summary>
    ///  A routine's comment may name the workspace registers, though they are in memory rather than the processor.
    /// </summary>
    [TestMethod]
    public void DocumentationNamesTheWorkspaceRegisters()
    {
        DocumentationCpu cpu = DocumentationCpu.For(Tms9900Isa.Description);
        cpu.IsRegister("R0").Should().BeTrue();
        cpu.IsRegister("r15").Should().BeTrue();
        cpu.IsRegister("WP").Should().BeTrue();
        cpu.IsRegister("R16").Should().BeFalse();
    }

    /// <summary>
    ///  Spellings the disassembler does not write assemble too: lowercase, decimal and negative numbers, and <c>*</c>
    ///  for the instruction's own address; and counts of 16 and 8, and an XOP number, as it writes them.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="hex">Its bytes, in hex.</param>
    [TestMethod]
    [DataRow("mov r1,r2", "C081")]
    [DataRow("a *r1+,@2(r3)", "A8F10002")]
    [DataRow("LDCR R1,16", "3001")]
    [DataRow("STCR @$2000,8", "36202000")]
    [DataRow("XOP *R5,15", "2FD5")]
    [DataRow("CI R0,-1", "0280FFFF")]
    [DataRow("SBO 1", "1D01")]
    [DataRow("TB -1", "1FFF")]
    [DataRow("JMP *", "10FF")]
    [DataRow("JMP -2", "10FE")]
    public void OtherSpellingsAssemble(string text, string hex)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(text),
            new AssemblyOptions(Tms9900Isa.Name, 0, hex.Length / 2));

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(hex);
    }

    /// <summary>
    ///  A jump near the top of memory reaches the bottom, as the program counter wraps, and back.
    /// </summary>
    [TestMethod]
    public void JumpsWrapAroundTheAddressSpace()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("JMP $0000\nJMP $FFFC"),
            new AssemblyOptions(Tms9900Isa.Name, 0xFFFC, 4));

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be("100110FE");
    }

    /// <summary>
    ///  Operands an instruction cannot take are reported at their line.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="message">The expected diagnostic fragment.</param>
    [TestMethod]
    [DataRow("JMP $0101", "out of range")]
    [DataRow("JMP $0200", "out of range")]
    [DataRow("JMP 70000", "not a 16-bit address")]
    [DataRow("MOV @2(R0),R1", "R0 cannot index")]
    [DataRow("SBO 128", "does not fit")]
    [DataRow("SLA R1,16", "does not fit")]
    [DataRow("LI R16,1", "does not fit")]
    [DataRow("LI R1,$10000", "does not fit")]
    [DataRow("IDLE R1", "has no form")]
    public void InvalidOperandsAreReported(string text, string message)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(text),
            new AssemblyOptions(Tms9900Isa.Name, 0, 16));

        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);
    }
}
