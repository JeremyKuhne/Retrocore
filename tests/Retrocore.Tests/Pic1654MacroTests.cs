// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the Macintosh's <c>Pic1654.asm</c>, whose macros write the PIC1654's instructions under
///  <c>.cpu Pic1654</c>.
/// </summary>
[TestClass]
public sealed class Pic1654MacroTests
{
    /// <summary>
    ///  Each instruction assembles to General Instrument's encoding, a word of 12 bits with its low byte first.
    /// </summary>
    /// <param name="line">The instruction.</param>
    /// <param name="expected">Its word.</param>
    [TestMethod]
    [DataRow("nop", 0x000)]
    [DataRow("movwf 9", 0x029)]
    [DataRow("clrw", 0x040)]
    [DataRow("clrf $1F", 0x07F)]
    [DataRow("subwf 9", 0x0A9)]
    [DataRow("subwf 9, TO_W", 0x089)]
    [DataRow("decf 9", 0x0E9)]
    [DataRow("iorwf 9, TO_W", 0x109)]
    [DataRow("andwf 9", 0x169)]
    [DataRow("xorwf 9, TO_W", 0x189)]
    [DataRow("addwf 9", 0x1E9)]
    [DataRow("movf 9, TO_W", 0x209)]
    [DataRow("comf 9", 0x269)]
    [DataRow("incf 9, TO_W", 0x289)]
    [DataRow("decfsz 9", 0x2E9)]
    [DataRow("rrf 9, TO_W", 0x309)]
    [DataRow("rlf 9", 0x369)]
    [DataRow("swapf 9, TO_W", 0x389)]
    [DataRow("incfsz 9", 0x3E9)]
    [DataRow("bcf 9, 7", 0x4E9)]
    [DataRow("bsf 9, 0", 0x509)]
    [DataRow("btfsc 9, 3", 0x669)]
    [DataRow("btfss 9, 3", 0x769)]
    [DataRow("retlw $A5", 0x8A5)]
    [DataRow("call $1FE", 0x9FF)]
    [DataRow("goto $3FE", 0xBFF)]
    [DataRow("movlw $A5", 0xCA5)]
    [DataRow("iorlw $A5", 0xDA5)]
    [DataRow("andlw $A5", 0xEA5)]
    [DataRow("xorlw $A5", 0xFA5)]
    public void InstructionAssemblesToItsEncoding(string line, int expected)
    {
        AssemblyResult result = Assemble($"    {line}", size: 2);
        result.Diagnostics.Select(d => d.Message).Should().BeEmpty();
        result.Sections[0].Bytes.ToArray().Should().Equal((byte)expected, (byte)(expected >> 8));
    }

    /// <summary>
    ///  An operand out of range, or an address that the instruction doesn't reach, is an error.
    /// </summary>
    /// <param name="line">The instruction.</param>
    [TestMethod]
    [DataRow("movwf 32")]
    [DataRow("movf 9, 1")]
    [DataRow("bsf 9, 8")]
    [DataRow("movlw 256")]
    [DataRow("call $200")]
    [DataRow("call $101")]
    [DataRow("goto $400")]
    [DataRow("goto $001")]
    public void UnreachableOrOutOfRangeIsAnError(string line) =>
        Assemble($"    {line}", size: 2).Diagnostics.Should().NotBeEmpty();

    /// <summary>
    ///  The macros belong to the PIC1654: under another CPU its mnemonics are that CPU's again.
    /// </summary>
    [TestMethod]
    public void MacrosExpandOnlyUnderThePic1654()
    {
        AssemblyResult result = Assemble("    nop\n    .cpu Mos6502\n    nop\n    .cpu Pic1654\n    nop", size: 5);
        result.Diagnostics.Select(d => d.Message).Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes.Span).Should().Be("0000EA0000");
        CpuCatalog.Get("Pic1654").IsMacroOnly.Should().BeTrue();
    }

    // Assembles lines at 0, after Pic1654.asm's macros.
    private static AssemblyResult Assemble(string lines, int size)
    {
        string source = $".include \"Pic1654.asm\"\n    .org 0\n{lines}\n";
        AssemblyOptions options = new("Mos6502", 0, size) { SourceResolver = new FileAssemblySourceResolver() };
        return new Assembler.Assembler().Assemble(
            new AssemblySource(source, MacRomSources.PathOf("Pic1654MacroTests.asm")),
            options);
    }
}
