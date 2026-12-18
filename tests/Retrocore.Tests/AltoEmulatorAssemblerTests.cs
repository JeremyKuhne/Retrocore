// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoEmulatorAssembler"/> against the <i>Alto Hardware Manual</i>'s examples (section 3.1), ASM's
///  expressions (<i>Alto Subsystems</i>, ASM section 8) and <see cref="AltoEmulatorDisassembler"/>'s text.
/// </summary>
[TestClass]
public class AltoEmulatorAssemblerTests
{
    /// <summary>
    ///  The manual's examples, and the S group, assembled at 1000B.
    /// </summary>
    /// <param name="text">The instruction.</param>
    /// <param name="expected">The expected word, octal.</param>
    [TestMethod]
    [DataRow("SUB 0 0", "102400")]
    [DataRow("MOVZ 2 1", "145020")]
    [DataRow("SUBZL 1 1", "126520")]
    [DataRow("ADCZ# 1 0 SZC", "122032")]
    [DataRow("ADCL# 1 0 SZC", "122112")]
    [DataRow("SUB# 2,3,SNR", "156415")]
    [DataRow("SUB#\t2  3,  SNR", "156415")]
    [DataRow("LDA 0, 4,2", "021004")]
    [DataRow("JMP,15,3", "001415")]
    [DataRow("\",", "000054")]
    [DataRow("\",+1", "000055")]
    [DataRow("LDA 0 4,2", "021004")]
    [DataRow("STA 3 .+4", "054404")]
    [DataRow("LDA 0 @.+2", "022402")]
    [DataRow("JMP 15,3", "001415")]
    [DataRow("JMP @3", "002003")]
    [DataRow("JMP@ 3", "002003")]
    [DataRow("lda@ 0 5", "022005")]
    [DataRow("jmp@ 3", "002003")]
    [DataRow("STA@ 3 .+4", "056404")]
    [DataRow("JSR .-1", "004777")]
    [DataRow("LDA 1 -3,2", "025375")]
    [DataRow("JMP 5,1", "000405")]
    [DataRow("JMP 1010", "000410")]
    [DataRow("CYCLE 4", "060004")]
    [DataRow("DIR", "061000")]
    [DataRow("JMPRAM", "061010")]
    [DataRow("JMPRM", "061010")]
    [DataRow("RDRM", "061011")]
    [DataRow("WTRM", "061012")]
    [DataRow("XMSTA", "061026")]
    [DataRow("JSRII .+2", "064402")]
    [DataRow("JSRIS -2", "065376")]
    [DataRow("CONVERT 5", "067005")]
    [DataRow("lda 0 4,2", "021004")]
    [DataRow("adcz# 1 0 szc", "122032")]
    [DataRow("77400", "077400")]
    public void AssemblesTheManualsNotation(string text, string expected)
    {
        AltoEmulatorAssembly assembly = Assemble($".LOC 1000\n{text}");
        Assert.AreEqual(Convert.ToUInt16(expected, 8), assembly.Words[0x200], text);
        Assert.AreEqual(2, assembly.Lines[0x200]);
    }

    /// <summary>
    ///  Every word the disassembler writes assembles back to itself, wherever it is.
    /// </summary>
    /// <param name="start">Where the first word goes; word <c>n</c> goes to <c>start + n</c>.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(0x8123)]
    public void EveryDisassembledWordAssemblesBack(int start)
    {
        IEnumerable<string> lines = Enumerable.Range(0, 0x10000)
            .Select(word => AltoEmulatorDisassembler.Disassemble((ushort)word))
            .Prepend($".LOC {Convert.ToString(start, 8)}");

        AltoEmulatorAssembly assembly = Assemble(string.Join('\n', lines));
        for (int word = 0; word < 0x10000; word++)
        {
            int address = (start + word) & 0xFFFF;
            if (assembly.Words[address] != word)
            {
                Assert.Fail($"{Convert.ToString(word, 8)} ({AltoEmulatorDisassembler.Disassemble((ushort)word)}) at "
                    + $"{Convert.ToString(address, 8)} assembled to {Convert.ToString(assembly.Words[address], 8)}.");
            }
        }
    }

    /// <summary>
    ///  A label's address picks page 0 below 400B and relative addressing above it, as the manual's
    ///  <c>JMP LABEL2</c> does, and the labels are known before they are placed.
    /// </summary>
    [TestMethod]
    public void LabelsPickTheAddressing()
    {
        AltoEmulatorAssembly assembly = Assemble("""
            .LOC 20
            low: 0
            .LOC 1000
            start: JMP low
                   JMP later
                   JSR @start
            later: ISZ low
            """);

        Assert.AreEqual(Convert.ToUInt16("000020", 8), assembly.Words[0x200]);
        Assert.AreEqual(Convert.ToUInt16("000402", 8), assembly.Words[0x201]);
        Assert.AreEqual(Convert.ToUInt16("006776", 8), assembly.Words[0x202]);
        Assert.AreEqual(Convert.ToUInt16("010020", 8), assembly.Words[0x203]);
        Assert.AreEqual((ushort)0x10, assembly.Labels["low"]);
        Assert.AreEqual((ushort)0x203, assembly.Labels["later"]);
    }

    /// <summary>
    ///  ASM's expressions: octal, decimal with a point, <c>nBm</c>, characters, symbols and operators applied left to
    ///  right.
    /// </summary>
    /// <param name="expression">The expression.</param>
    /// <param name="expected">The value, octal.</param>
    [TestMethod]
    [DataRow("17", "17")]
    [DataRow("10.", "12")]
    [DataRow("1B10", "40")]
    [DataRow("3B15", "3")]
    [DataRow("1B0", "100000")]
    [DataRow("\"A", "101")]
    [DataRow("2+3*4", "24")]
    [DataRow("2+(3*4)", "16")]
    [DataRow("-1", "177777")]
    [DataRow("7&5!10", "15")]
    [DataRow("20/3", "5")]
    [DataRow("SIX+1", "7")]
    [DataRow(".+1", "1001")]
    [DataRow("3B1", "140000")]
    public void EvaluatesAsmExpressions(string expression, string expected)
    {
        AltoEmulatorAssembly assembly = Assemble($"SIX = 6\n.LOC 1000\n{expression} ; a comment");
        Assert.AreEqual(Convert.ToUInt16(expected, 8), assembly.Words[0x200], expression);
    }

    /// <summary>
    ///  Statements that can't be assembled are reported by line.
    /// </summary>
    /// <param name="text">The statement, assembled at 1000B.</param>
    /// <param name="message">A part of the expected message.</param>
    [TestMethod]
    [DataRow("JMP 2000", "neither in page 0")]
    [DataRow("A = 9\nLDA 0 A", "not octal")]
    [DataRow("A = 9\n.LOC A", "not octal")]
    [DataRow("A = 9\nA = 5", "not octal")]
    [DataRow("JSRII 2000", "not within -200B to 177B")]
    [DataRow("LDA 4 5", "not an accumulator")]
    [DataRow("LDA 0 200,2", "not a displacement")]
    [DataRow("LDA 0 5,4", "not a base register")]
    [DataRow("CYCLE 20", "more than 17B")]
    [DataRow("ADD 0 1 SKIP", "not a skip")]
    [DataRow("Lda 0 5", "is not defined")]
    [DataRow("8", "not octal")]
    [DataRow("200000", "more than 16 bits")]
    [DataRow("DIR 1", "takes no operands")]
    [DataRow("5/0", "divides by 0")]
    [DataRow("(1+2", "missing a ')'")]
    [DataRow(",", "where a value should be")]
    [DataRow("LDA 0 ,2", "leaves an operand empty")]
    [DataRow("SUB 2 , 3", "leaves an operand empty")]
    [DataRow("lda 0,,2", "leaves an operand empty")]
    [DataRow("CYCLE ,4", "leaves an operand empty")]
    [DataRow(".LOC,", ".LOC takes one expression")]
    [DataRow(".END 5", ".END takes no operands")]
    [DataRow("JMP@@ 3", "'JMP' is not defined")]
    [DataRow("JMP@ @3", "indirect twice")]
    [DataRow("LDA@", "takes an accumulator and an address")]
    [DataRow("JMP@ ,3", "leaves an operand empty")]
    [DataRow("A = Q\nB = A\nLDA 0 B", "'Q' is not defined")]
    [DataRow("JMP ,3", "leaves an operand empty")]
    [DataRow("JMP 5,", "leaves an operand empty")]
    [DataRow("JMP .+200", "not within -200B to 177B")]
    [DataRow("LDA Q 5", "'Q' is not defined")]
    [DataRow("LDA 0 5,Q", "'Q' is not defined")]
    [DataRow("ADD 0 4", "not an accumulator")]
    [DataRow("LDA 0", "takes an accumulator and an address")]
    [DataRow("JMP .-220", "not within -200B to 177B")]
    [DataRow("JMP .-777", "not within -200B to 177B")] // 1B: page 0, but written from ".".
    [DataRow(".LOC Q", "'Q' is not defined")]
    [DataRow("3B0", "beyond bit 0")]
    [DataRow("a: a: 1", "already a label, on line 2")]
    [DataRow("DIR = 3", "already defined")]
    public void ReportsErrors(string text, string message)
    {
        string source = text == "DIR = 3" ? $".LOC 1000\n{text}\n{text}" : $".LOC 1000\n{text}";
        AltoEmulatorAssembly assembly = AltoEmulatorAssembler.Assemble(source, "test.asm");
        Assert.HasCount(1, assembly.Diagnostics, text);
        AltoEmulatorAssemblyDiagnostic diagnostic = assembly.Diagnostics[0];
        Assert.AreEqual("test.asm", diagnostic.File);
        Assert.AreEqual(text == "DIR = 3" ? 3 : 2, diagnostic.Line);
        Assert.Contains(message, diagnostic.Message);
    }

    /// <summary>
    ///  A word assembled twice, a label defined twice, a .LOC from a later label, and the end of the source.
    /// </summary>
    [TestMethod]
    public void ReportsPlacementErrorsAndStopsAtEnd()
    {
        AltoEmulatorAssembly assembly = AltoEmulatorAssembler.Assemble("""
            .LOC 100
            a: 1
            .LOC 100
            a: 2
            .LOC b
            b: 3
            .END
            NOTASYMBOL
            """, "test.asm");

        Assert.HasCount(3, assembly.Diagnostics);
        Assert.AreEqual(4, assembly.Diagnostics[0].Line);
        Assert.Contains("already a label, on line 2", assembly.Diagnostics[0].Message);
        Assert.AreEqual(4, assembly.Diagnostics[1].Line);
        Assert.Contains("already assembled", assembly.Diagnostics[1].Message);
        Assert.AreEqual(5, assembly.Diagnostics[2].Line);
        Assert.Contains("placed after this .LOC", assembly.Diagnostics[2].Message);
    }

    private static AltoEmulatorAssembly Assemble(string source)
    {
        AltoEmulatorAssembly assembly = AltoEmulatorAssembler.Assemble(source, "test.asm");
        Assert.IsTrue(assembly.Succeeded, string.Join("\n", assembly.Diagnostics));
        return assembly;
    }
}
