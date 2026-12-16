// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the Lisa's <c>Cop421.asm</c>, whose macros write the COP421's instructions under <c>.cpu Cop421</c>.
/// </summary>
[TestClass]
public sealed class Cop421MacroTests
{
    /// <summary>
    ///  Each instruction assembles to National's encoding.
    /// </summary>
    /// <param name="line">The instruction.</param>
    /// <param name="expected">Its bytes, in hex.</param>
    [TestMethod]
    [DataRow("asc", "30")]
    [DataRow("add", "31")]
    [DataRow("adt", "4A")]
    [DataRow("aisc 1", "51")]
    [DataRow("aisc $F", "5F")]
    [DataRow("casc", "10")]
    [DataRow("clra", "00")]
    [DataRow("comp", "40")]
    [DataRow("nop", "44")]
    [DataRow("rc", "32")]
    [DataRow("sc", "22")]
    [DataRow("xor", "02")]
    [DataRow("jid", "FF")]
    [DataRow("jmp $3EC", "63EC")]
    [DataRow("jsr $124", "6924")]
    [DataRow("ret", "48")]
    [DataRow("retsk", "49")]
    [DataRow("camq", "333C")]
    [DataRow("cqma", "332C")]
    [DataRow("ld 0", "05")]
    [DataRow("ld 3", "35")]
    [DataRow("ldd 2, $9", "2329")]
    [DataRow("lqid", "BF")]
    [DataRow("rmb 0", "4C")]
    [DataRow("rmb 1", "45")]
    [DataRow("rmb 2", "42")]
    [DataRow("rmb 3", "43")]
    [DataRow("smb 0", "4D")]
    [DataRow("smb 1", "47")]
    [DataRow("smb 2", "46")]
    [DataRow("smb 3", "4B")]
    [DataRow("stii $E", "7E")]
    [DataRow("x 1", "16")]
    [DataRow("xad 2, $9", "23A9")]
    [DataRow("xds 3", "37")]
    [DataRow("xis 2", "24")]
    [DataRow("cab", "50")]
    [DataRow("cba", "4E")]
    [DataRow("lbi 0, $9", "08")]
    [DataRow("lbi 2, $E", "2D")]
    [DataRow("lbi 3, 0", "3F")]
    [DataRow("lbi 3, 2", "33B2")]
    [DataRow("lbi 1, 8", "3398")]
    [DataRow("lei 5", "3365")]
    [DataRow("xabr", "12")]
    [DataRow("skc", "20")]
    [DataRow("ske", "21")]
    [DataRow("skgz", "3321")]
    [DataRow("skgbz 0", "3301")]
    [DataRow("skgbz 1", "3311")]
    [DataRow("skgbz 2", "3303")]
    [DataRow("skgbz 3", "3313")]
    [DataRow("skmbz 0", "01")]
    [DataRow("skmbz 3", "13")]
    [DataRow("skt", "41")]
    [DataRow("ing", "332A")]
    [DataRow("inin", "3328")]
    [DataRow("inil", "3329")]
    [DataRow("inl", "332E")]
    [DataRow("obd", "333E")]
    [DataRow("ogi $F", "335F")]
    [DataRow("omg", "333A")]
    [DataRow("xas", "4F")]
    public void InstructionAssemblesToItsEncoding(string line, string expected)
    {
        AssemblyResult result = Assemble(0x200, $"    {line}", expected.Length / 2);
        result.Diagnostics.Select(d => d.Message).Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(expected);
    }

    /// <summary>
    ///  JP and JSRP take the form the address after them picks: JP reaches its own 64-byte page outside the
    ///  subroutine pages ($080-$0FF) and its 128 bytes in them, where JSRP's encoding is JP's.
    /// </summary>
    /// <param name="origin">Where the instruction is.</param>
    /// <param name="line">The instruction.</param>
    /// <param name="expected">Its byte, in hex.</param>
    [TestMethod]
    [DataRow(0x00B, "jp $00D", "CD")]
    [DataRow(0x2C0, "jp $2FE", "FE")]
    [DataRow(0x37F, "jp $389", "C9")]
    [DataRow(0x0A3, "jp $0A3", "A3")]
    [DataRow(0x0FE, "jp $080", "80")]
    [DataRow(0x07F, "jp $0DB", "DB")]
    [DataRow(0x014, "jsrp $08C", "8C")]
    [DataRow(0x3BD, "jsrp $080", "80")]
    [DataRow(0x0FF, "jsrp $0BE", "BE")]
    public void JumpTakesItsPagesForm(int origin, string line, string expected)
    {
        AssemblyResult result = Assemble(origin, $"    {line}", 1);
        result.Diagnostics.Select(d => d.Message).Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be(expected);
    }

    /// <summary>
    ///  A target no one-byte form reaches, or an operand out of range, is an error.
    /// </summary>
    /// <param name="origin">Where the instruction is.</param>
    /// <param name="line">The instruction.</param>
    [TestMethod]
    [DataRow(0x000, "jp $040")]
    [DataRow(0x000, "jp $03F")]
    [DataRow(0x080, "jp $0BF")]
    [DataRow(0x080, "jp $100")]
    [DataRow(0x080, "jsrp $0A0")]
    [DataRow(0x000, "jsrp $0C0")]
    [DataRow(0x000, "jsrp $0BF")]
    [DataRow(0x000, "aisc 0")]
    [DataRow(0x000, "ld 4")]
    [DataRow(0x000, "lbi 0, 16")]
    [DataRow(0x000, "rmb 4")]
    [DataRow(0x000, "skgbz 4")]
    public void UnreachableOrOutOfRangeIsAnError(int origin, string line)
    {
        Assemble(origin, $"    {line}", 2).Diagnostics.Should().NotBeEmpty();
    }

    /// <summary>
    ///  The macros belong to the COP421: under another CPU its mnemonics are that CPU's again.
    /// </summary>
    [TestMethod]
    public void MacrosExpandOnlyUnderTheCop421()
    {
        AssemblyResult result = Assemble(0, "    nop\n    .cpu Mos6502\n    nop\n    .cpu Cop421\n    nop", 3);
        result.Diagnostics.Select(d => d.Message).Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be("44EA44");
        CpuCatalog.Get("Cop421").IsMacroOnly.Should().BeTrue();
    }

    // Assembles lines, size bytes from origin, after Cop421.asm's macros, from the test inputs' copy.
    private static AssemblyResult Assemble(int origin, string lines, int size)
    {
        string folder = Path.Join(AppContext.BaseDirectory, "Inputs", "Lisa");
        if (!File.Exists(Path.Join(folder, "Cop421.asm")))
        {
            Assert.Inconclusive("Cop421.asm is not in the test inputs.");
        }

        string path = Path.GetFullPath(Path.Join(folder, "Cop421MacroTests.asm"));
        string source = $".include \"Cop421.asm\"\n    .org ${origin:X3}\n{lines}\n";
        AssemblyOptions options = new("Mos6502", origin, size) { SourceResolver = new FileAssemblySourceResolver() };
        return new Assembler.Assembler().Assemble(new AssemblySource(source, path), options);
    }
}
