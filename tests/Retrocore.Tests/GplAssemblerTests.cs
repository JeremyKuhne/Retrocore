// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Tms9900;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  GPL native assembly: the text the disassembler writes assembles back to the same bytes.
/// </summary>
[TestClass]
public class GplAssemblerTests
{
    private const int Origin = 0x6000;

    /// <summary>
    ///  Every opcode GPL decodes, with operands of each form I-V in CPU and VDP RAM, direct, indirect and indexed,
    ///  disassembles to text that assembles back to its bytes.
    /// </summary>
    /// <param name="operandHex">A general operand's bytes, which every operand repeats.</param>
    [TestMethod]
    [DataRow("12")]
    [DataRow("7F")]
    [DataRow("8005")]
    [DataRow("8EFF")]
    [DataRow("907D")]
    [DataRow("A380")]
    [DataRow("B07D")]
    [DataRow("C12310")]
    [DataRow("F07DFF")]
    [DataRow("8F0012")]
    [DataRow("9FFFFF")]
    [DataRow("EF038010")]
    [DataRow("FF837000")]
    public void EveryOpcodeRoundTrips(string operandHex)
    {
        byte[] operand = Convert.FromHexString(operandHex);
        InstructionSet set = GplIsa.InstructionSet;
        byte[] candidate = [0, .. operand, .. operand, .. operand, .. operand];
        List<byte> bytes = [];
        for (int opcode = 0; opcode <= byte.MaxValue; opcode++)
        {
            candidate[0] = (byte)opcode;
            if (set.TryDecode(candidate, out _, out int length))
            {
                bytes.AddRange(candidate[..length]);
            }
        }

        RoundTrip(set, [.. bytes]);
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

        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(string.Join('\n', lines.Select(line => "    " + line.Text)), "opcodes.asm"),
            new AssemblyOptions(GplIsa.Name, Origin, bytes.Length));

        result.Diagnostics.Take(10).Select(diagnostic => $"{lines[diagnostic.StatementIndex].Text}: {diagnostic.Message}")
            .Should().BeEmpty();

        ReadOnlySpan<byte> assembled = result.Sections[0].Bytes.Span;
        assembled.Length.Should().Be(bytes.Length);
        int mismatch = assembled.CommonPrefixLength(bytes);
        if (mismatch < bytes.Length)
        {
            (int start, string text) = lines.Last(line => line.Offset <= mismatch);
            Assert.Fail($"{text} at ${Origin + start:X4} assembles to {Convert.ToHexString(assembled[start..Math.Min(start + 8, assembled.Length)])}, not {Convert.ToHexString(bytes.AsSpan(start, Math.Min(8, bytes.Length - start)))}.");
        }
    }

    /// <summary>
    ///  A program assembles from source: labels as branch and call targets, symbols as addresses (which take form IV,
    ///  since their values are not known when lengths are), and MOVE.
    /// </summary>
    [TestMethod]
    public void AssemblesLabelsAndBranches()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("""
                .cpu GPL
                Count = $4A
                Start:  ST 3,@Count
                Loop:   DEC @$4A
                        CZ @$4A
                        BR Loop
                        CALL Sub
                        MOVE 8,ROM(Table),RAM($0300)
                        B Start
                Sub:    RTN
                Table:  .byte 1, 2
                """),
            new AssemblyOptions(GplIsa.Name, 0x6000, 28));

        result.Diagnostics.Should().BeEmpty();
        string expected = string.Concat(
            "BE8F004A03", "924A", "8E4A", "4005", "066019", "310008AF0300601A", "056000", "00", "0102");

        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(expected);
    }

    /// <summary>
    ///  Spellings the disassembler does not write assemble too: lowercase, decimal numbers, <c>#</c> on any immediate,
    ///  a short hexadecimal address that takes the shortest form, an address written with four digits, which keeps
    ///  form IV, and Appendix J's <c>A</c> for <c>ADD</c>.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="hex">Its bytes, in hex.</param>
    [TestMethod]
    [DataRow("clr @18", "8612")]
    [DataRow("clr @$5", "8605")]
    [DataRow("clr @$80", "868080")]
    [DataRow("clr @$0012", "868F0012")]
    [DataRow("clr @$F00", "868F0F00")]
    [DataRow("clr *18", "869012")]
    [DataRow("clr ram(@18(16))", "86F01210")]
    [DataRow("add #5,@18", "A21205")]
    [DataRow("dadd 5,@18", "A3120005")]
    [DataRow("xml 5", "0F05")]
    [DataRow("a 3,@18", "A21203")]
    [DataRow("coinc @1,@2,0,$6000", "ED0201006000")]
    [DataRow("st -1,@18", "BE12FF")]
    [DataRow("move @18,@$300,@$400", "341284008300")]
    [DataRow("move 7,rom($2000),vdp(1)", "390007012000")]
    [DataRow("move 7,rom($2000(16)),rom(8192(17))", "2B0007200011200010")]
    public void OtherSpellingsAssemble(string text, string hex)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(text),
            new AssemblyOptions(GplIsa.Name, 0, hex.Length / 2));

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(hex);
    }

    /// <summary>
    ///  BR and BS reach the 8K that holds their opcode, even when their address byte is in the next, and not beyond
    ///  it; COINC's table may be a label.
    /// </summary>
    [TestMethod]
    public void BranchesStayInTheOpcodes8KAndTablesTakeLabels()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("BR $0012\nCOINC @1,@2,0,Table\nTable: .byte 0"),
            new AssemblyOptions(GplIsa.Name, 0x1FFF, 9));

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be("4012" + "ED020100" + "2007" + "00");

        AssemblyResult across = new NativeAssembler().Assemble(
            new AssemblySource("BR $2000"),
            new AssemblyOptions(GplIsa.Name, 0x1FFF, 2));

        across.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("same 8K");
    }

    /// <summary>
    ///  Operands an instruction cannot take are reported at their line.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="message">The expected diagnostic fragment.</param>
    [TestMethod]
    [DataRow("BR $2000", "same 8K")]
    [DataRow("XML 256", "does not fit")]
    [DataRow("DADD $10000,@1", "does not fit")]
    [DataRow("CLR @1(Index)", "written as a number")]
    [DataRow("CLR @1(256)", "not a CPU RAM byte")]
    [DataRow("CLR @-1", "is not 0 to $FFFF")]
    [DataRow("CLR 5", "Expected @a")]
    [DataRow("XML @5", "Expected a value")]
    [DataRow("MOVE 1,2,@3", "MOVE's source")]
    [DataRow("MOVE 1,VDP(2),@3", "MOVE's source")]
    [DataRow("MOVE 1,@2,3", "MOVE's destination")]
    [DataRow("MOVE 1,@2,VDP(8)", "registers 0 to 7")]
    [DataRow("MOVE 1,ROM($6000(Index)),@3", "written as a number")]
    [DataRow("RTN @1", "has no form")]
    public void InvalidOperandsAreReported(string text, string message)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(text),
            new AssemblyOptions(GplIsa.Name, 0, 16));

        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);
    }
}
