// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  68000 native assembly: the bracket syntax the disassembler writes assembles back to the same bytes.
/// </summary>
[TestClass]
public class M68000AssemblerTests
{
    private const int Origin = 0x1000;

    /// <summary>
    ///  Every opcode word the 68000 decodes, with extension words that cover signs and both index sizes,
    ///  disassembles to text that assembles back to its bytes. Each extension word's bits 8-10 are clear, since
    ///  an index word's are ignored and do not show in its text.
    /// </summary>
    /// <param name="extensionHex">The extension words each instruction takes its words from, in hex.</param>
    [TestMethod]
    [DataRow("00123056780098A0")]
    [DataRow("8880F880800000FE")]
    public void EveryOpcodeRoundTrips(string extensionHex)
    {
        byte[] extension = Convert.FromHexString(extensionHex);
        InstructionSet set = M68000Isa.InstructionSet;
        List<byte> stream = [];
        byte[] candidate = new byte[2 + extension.Length];
        extension.CopyTo(candidate, 2);
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            candidate[0] = (byte)(word >> 8);
            candidate[1] = (byte)word;
            if (!Disassembler.TryDecode(candidate, (uint)(Origin + stream.Count), set, out DisassembledInstruction instruction))
            {
                continue;
            }

            for (int index = 0; index < instruction.Size; index++) { stream.Add(candidate[index]); }
        }

        byte[] bytes = [.. stream];
        List<(int Offset, string Text)> lines = [];
        int offset = 0;
        while (offset < bytes.Length)
        {
            Disassembler.TryDecode(bytes.AsSpan(offset), (uint)(Origin + offset), set, out DisassembledInstruction instruction)
                .Should().BeTrue();

            string text = instruction.ToString();
            lines.Add((offset, text));
            offset += instruction.Size;
        }

        lines.Count.Should().BeGreaterThan(40_000);
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(string.Join('\n', lines.Select(line => "    " + line.Text)), "opcodes.asm"),
            new AssemblyOptions(M68000Isa.Name, Origin, bytes.Length));

        result.Diagnostics.Take(10).Select(diagnostic => $"{lines[diagnostic.StatementIndex].Text}: {diagnostic.Message}")
            .Should().BeEmpty();

        ReadOnlySpan<byte> assembled = result.Sections[0].Bytes.Span;
        assembled.Length.Should().Be(bytes.Length);
        int mismatch = assembled.CommonPrefixLength(bytes);
        if (mismatch < bytes.Length)
        {
            (int start, string text) = lines.Last(line => line.Offset <= mismatch);
            Assert.Fail($"{text} at ${Origin + start:X6} assembles to {Convert.ToHexString(assembled[start..Math.Min(start + 10, assembled.Length)])}, not {Convert.ToHexString(bytes.AsSpan(start, Math.Min(10, bytes.Length - start)))}.");
        }
    }

    /// <summary>
    ///  Instructions assemble from source, labels and branches included.
    /// </summary>
    [TestMethod]
    public void AssemblesLabelsAndBranches()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("""
                .cpu M68000
                Start:  MOVEQ #1,D0
                Loop:   ADDQ.L #1,D0
                        CMP.L #10,D0
                        BNE Loop
                        LEA [Table,PC],A0
                        MOVE.W [2,A0],D1
                        BRA.W Start
                Table:  .byte 1, 2, 3, 4
                """),
            new AssemblyOptions(M68000Isa.Name, 0xFC0000, 28));

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(
            "7001" + "5280" + "B0BC0000000A" + "66F6" + "41FA000A" + "32280002" + "6000FFEA" + "01020304");
    }

    /// <summary>
    ///  Spellings the disassembler does not write assemble too: lowercase, <c>SP</c> for <c>A7</c>, and an index
    ///  with no size.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="hex">Its bytes, in hex.</param>
    [TestMethod]
    [DataRow("movem.l d0-d1,-[sp]", "48E7C000")]
    [DataRow("MOVE.L [SP]+,D0", "201F")]
    [DataRow("LINK SP,#-4", "4E57FFFC")]
    [DataRow("move.w [4,a0,d1],d2", "34301004")]
    [DataRow("CMPM.B [A0]+,[A1]+", "B308")]
    public void OtherSpellingsAssemble(string text, string hex)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(text),
            new AssemblyOptions(M68000Isa.Name, 0, hex.Length / 2));

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(hex);
    }

    /// <summary>
    ///  Operands an instruction cannot take are reported at their line.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="message">The expected diagnostic fragment.</param>
    [TestMethod]
    [DataRow("LEA [A0]+,A1", "cannot take")]
    [DataRow("MOVE.L D0,#1", "cannot take")]
    [DataRow("MOVEQ #128,D0", "does not fit")]
    [DataRow("ADDQ.W #9,D0", "does not fit")]
    [DataRow("BRA Next\nNext:", "BRA.W")]
    [DataRow("MOVX.L D0,D1", "Unknown instruction")]
    [DataRow("NOP D0", "has no form")]
    public void InvalidOperandsAreReported(string text, string message)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(text),
            new AssemblyOptions(M68000Isa.Name, 0, 16));

        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);
    }
}
