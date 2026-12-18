// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoEmulatorDisassembler"/> against the <i>Alto Hardware Manual</i>'s examples (section 3.1) and
///  appendix E, and <see cref="AltoEmulatorIsa"/>'s registers.
/// </summary>
[TestClass]
public class AltoEmulatorDisassemblerTests
{
    /// <summary>
    ///  The manual's examples, and the S group, read back from their words.
    /// </summary>
    /// <param name="word">The instruction word, octal.</param>
    /// <param name="expected">The expected text.</param>
    [TestMethod]
    [DataRow("102400", "SUB 0 0")]
    [DataRow("145020", "MOVZ 2 1")]
    [DataRow("126520", "SUBZL 1 1")]
    [DataRow("122032", "ADCZ# 1 0 SZC")]
    [DataRow("156415", "SUB# 2 3 SNR")]
    [DataRow("124014", "COM# 1 1 SZR")]
    [DataRow("122112", "ADCL# 1 0 SZC")]
    [DataRow("021004", "LDA 0 4,2")]
    [DataRow("054404", "STA 3 .+4")]
    [DataRow("022402", "LDA 0 @.+2")]
    [DataRow("001415", "JMP 15,3")]
    [DataRow("002003", "JMP @3")]
    [DataRow("004777", "JSR .-1")]
    [DataRow("004400", "JSR .")]
    [DataRow("025375", "LDA 1 -3,2")]
    [DataRow("014377", "DSZ 377")]
    [DataRow("060004", "CYCLE 4")]
    [DataRow("060020", "60020")] // A CYCLE with bits 8-11 set, which CYCLE n can't write.
    [DataRow("061000", "DIR")]
    [DataRow("061010", "JMPRAM")]
    [DataRow("061020", "MUL")]
    [DataRow("061024", "BITBLT")]
    [DataRow("061026", "XMSTA")]
    [DataRow("061027", "61027")] // A ROM trap.
    [DataRow("064402", "JSRII .+2")]
    [DataRow("065376", "JSRIS -2")]
    [DataRow("067005", "CONVERT 5")]
    [DataRow("060400", "60400")] // A RAM trap.
    [DataRow("077400", "77400")] // The ROM trap reserved for Swat.
    public void WritesTheManualsNotation(string word, string expected) =>
        AltoEmulatorDisassembler.Disassemble(Convert.ToUInt16(word, 8)).Should().Be(expected);

    /// <summary>
    ///  Page 0 and PC-relative addresses come from the instruction alone; base registers and other instructions don't.
    /// </summary>
    /// <param name="word">The instruction word, octal.</param>
    /// <param name="address">The instruction's address, octal.</param>
    /// <param name="expected">The expected address, octal, or empty for none.</param>
    [TestMethod]
    [DataRow("004777", "100", "77")]
    [DataRow("002003", "1000", "3")]
    [DataRow("054404", "1000", "1004")]
    [DataRow("064402", "1000", "1002")]
    [DataRow("021004", "1000", "")]
    [DataRow("102400", "1000", "")]
    [DataRow("065376", "1000", "")]
    public void DirectAddressFollowsTheIndexMode(string word, string address, string expected)
    {
        ushort? direct = AltoEmulatorDisassembler.DirectAddress(Convert.ToUInt16(word, 8), Convert.ToUInt16(address, 8));
        (direct is { } value ? Convert.ToString(value, 8) : "").Should().Be(expected);
    }

    /// <summary>
    ///  Every word disassembles to something.
    /// </summary>
    [TestMethod]
    public void EveryWordHasText()
    {
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            AltoEmulatorDisassembler.Disassemble((ushort)word).Should().NotBeNullOrWhiteSpace();
        }
    }

    /// <summary>
    ///  The instruction set lists the emulator's registers (section 3.1) and no encodings.
    /// </summary>
    [TestMethod]
    public void IsaListsTheEmulatorsRegisters()
    {
        AltoEmulatorIsa.InstructionSet.Name.Should().Be(AltoEmulatorIsa.Name);
        AltoEmulatorIsa.InstructionSet.IsMacroOnly.Should().BeTrue();
        AltoEmulatorIsa.InstructionSet.AddressBits.Should().Be(17, "a debugger addresses the 64K words by byte");
        AltoEmulatorIsa.Description.Registers.Select(register => register.Name)
            .Should().Equal("PC", "AC0", "AC1", "AC2", "AC3", "CARRY");
    }
}
