// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The 68000's description decodes its opcode words as the M68000 Family Programmer's Reference Manual encodes
///  them, with the extension words its addresses take, and decodes nothing where the manual has no instruction.
/// </summary>
[TestClass]
public class M68000IsaTests
{
    /// <summary>
    ///  Words decode to their instructions, forms and lengths.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="mnemonic">Its mnemonic.</param>
    /// <param name="form">Its form.</param>
    /// <param name="size">Its length in bytes.</param>
    [TestMethod]
    [DataRow("4E71", "NOP", "Implied", 2)]
    [DataRow("4E75", "RTS", "Implied", 2)]
    [DataRow("4E722700", "STOP", "ImmediateWord", 4)]
    [DataRow("72FF", "MOVEQ", "MoveQuick", 2)]
    [DataRow("203C12345678", "MOVE.L", "AddressToAddress", 6)]
    [DataRow("303C0001", "MOVE.W", "AddressToAddress", 4)]
    [DataRow("103C00FF", "MOVE.B", "AddressToAddress", 4)]
    [DataRow("20300804", "MOVE.L", "AddressToAddress", 4)]
    [DataRow("203A0010", "MOVE.L", "AddressToAddress", 4)]
    [DataRow("23C800001000", "MOVE.L", "AddressToAddress", 6)]
    [DataRow("21C81000", "MOVE.L", "AddressToAddress", 4)]
    [DataRow("23FC1234567800FF0000", "MOVE.L", "AddressToAddress", 10)]
    [DataRow("2040", "MOVEA.L", "AddressToAddressReg", 2)]
    [DataRow("4CDF7FFF", "MOVEM.L", "AddressToList", 4)]
    [DataRow("48E7FFFE", "MOVEM.L", "ListToPredecrement", 4)]
    [DataRow("48D00003", "MOVEM.L", "ListToAddress", 4)]
    [DataRow("4AFC", "ILLEGAL", "Implied", 2)]
    [DataRow("60000010", "BRA.W", "Address", 4)]
    [DataRow("61FE", "BSR", "Address", 2)]
    [DataRow("6706", "BEQ", "Address", 2)]
    [DataRow("51C8FFFE", "DBF", "DataToAddress", 4)]
    [DataRow("57C0", "SEQ", "Address", 2)]
    [DataRow("E348", "LSL.W", "QuickToData", 2)]
    [DataRow("E0A1", "ASR.L", "DataToData", 2)]
    [DataRow("E1F81234", "ASL", "Address", 4)]
    [DataRow("0C400001", "CMPI.W", "Immediate", 4)]
    [DataRow("068000000001", "ADDI.L", "Immediate", 6)]
    [DataRow("003C00FF", "ORI", "ImmediateToCcr", 4)]
    [DataRow("027CF8FF", "ANDI", "ImmediateToSr", 4)]
    [DataRow("08000007", "BTST", "Immediate", 4)]
    [DataRow("0107", "BTST", "DataToAddress", 2)]
    [DataRow("013C0055", "BTST", "DataToAddress", 4)]
    [DataRow("01880010", "MOVEP.W", "DataToPeripheral", 4)]
    [DataRow("01480010", "MOVEP.L", "PeripheralToData", 4)]
    [DataRow("D080", "ADD.L", "AddressToData", 2)]
    [DataRow("D1C8", "ADDA.L", "AddressToAddressReg", 2)]
    [DataRow("D108", "ADDX.B", "Predecrement", 2)]
    [DataRow("9181", "SUBX.L", "DataToData", 2)]
    [DataRow("B348", "CMPM.W", "Postincrement", 2)]
    [DataRow("B340", "EOR.W", "DataToAddress", 2)]
    [DataRow("C141", "EXG", "DataToData", 2)]
    [DataRow("C348", "EXG", "AddressRegToAddressReg", 2)]
    [DataRow("C188", "EXG", "DataToAddressReg", 2)]
    [DataRow("8100", "SBCD", "DataToData", 2)]
    [DataRow("C308", "ABCD", "Predecrement", 2)]
    [DataRow("80FC0002", "DIVU", "AddressToData", 4)]
    [DataRow("C1D0", "MULS", "AddressToData", 2)]
    [DataRow("8150", "OR.W", "DataToAddress", 2)]
    [DataRow("41F900123456", "LEA", "AddressToAddressReg", 6)]
    [DataRow("4EB900FC0000", "JSR", "Address", 6)]
    [DataRow("4ED0", "JMP", "Address", 2)]
    [DataRow("4E60", "MOVE", "AddressRegToUsp", 2)]
    [DataRow("4E68", "MOVE", "UspToAddressReg", 2)]
    [DataRow("4E56FFF8", "LINK", "Link", 4)]
    [DataRow("4E5E", "UNLK", "AddressRegister", 2)]
    [DataRow("4840", "SWAP", "Data", 2)]
    [DataRow("4880", "EXT.W", "Data", 2)]
    [DataRow("48C0", "EXT.L", "Data", 2)]
    [DataRow("4850", "PEA", "Address", 2)]
    [DataRow("4E4F", "TRAP", "Trap", 2)]
    [DataRow("40C0", "MOVE", "SrToAddress", 2)]
    [DataRow("46FC2700", "MOVE", "AddressToSr", 4)]
    [DataRow("44FC0000", "MOVE", "AddressToCcr", 4)]
    [DataRow("4A80", "TST.L", "Address", 2)]
    [DataRow("4180", "CHK", "AddressToData", 2)]
    [DataRow("4AD0", "TAS", "Address", 2)]
    [DataRow("5248", "ADDQ.W", "Quick", 2)]
    [DataRow("5300", "SUBQ.B", "Quick", 2)]
    [DataRow("4280", "CLR.L", "Address", 2)]
    [DataRow("4E77", "RTR", "Implied", 2)]
    // MOVEM's lengths come out the same in either word order; IsaPatternTests checks the extension order itself.
    [DataRow("4CFA00030010", "MOVEM.L", "AddressToList", 6)]
    [DataRow("4CA800100004", "MOVEM.W", "AddressToList", 6)]
    [DataRow("4E76", "TRAPV", "Implied", 2)]
    [DataRow("003C0012", "ORI", "ImmediateToCcr", 4)]
    [DataRow("023C0012", "ANDI", "ImmediateToCcr", 4)]
    [DataRow("0A3C0012", "EORI", "ImmediateToCcr", 4)]
    public void WordsDecodeAsTheManualEncodesThem(string hex, string mnemonic, string form, int size)
    {
        InstructionSet set = M68000Isa.InstructionSet;
        byte[] bytes = Convert.FromHexString(hex);
        set.TryDecode(bytes, out int encoding, out int length).Should().BeTrue();
        IsaDecodeState state = new(E: false, M: false, X: false);
        set.TryDecode(bytes, state, out int explicitEncoding, out int explicitLength).Should().BeTrue();
        explicitEncoding.Should().Be(encoding);
        explicitLength.Should().Be(length);
        IsaEncoding decoded = set.GetEncoding(encoding);
        set.MnemonicName(decoded.Mnemonic).Should().Be(mnemonic);
        set.Forms[decoded.Form].Name.Should().Be(form);
        length.Should().Be(size);
    }

    /// <summary>
    ///  Words the 68000 has no instruction for decode as nothing: line A and line F, the 68010's additions, address
    ///  registers where an instruction takes only data or works on bytes, and addresses an instruction cannot
    ///  write.
    /// </summary>
    /// <param name="hex">The opcode word, in hex.</param>
    [TestMethod]
    [DataRow("A000")]
    [DataRow("F000")]
    [DataRow("4E7A")] // MOVEC, the 68010's.
    [DataRow("4E74")] // RTD, the 68010's.
    [DataRow("0E50")] // MOVES, the 68010's.
    [DataRow("42C0")] // MOVE from CCR, the 68010's.
    [DataRow("4AFB")] // TAS [d8,PC,Xn]: not alterable.
    [DataRow("4A88")] // TST.L A0: the 68000 tests data only.
    [DataRow("1008")] // MOVE.B A0,D0: no byte from an address register.
    [DataRow("5208")] // ADDQ.B #1,A0.
    [DataRow("4100")] // CHK.L, the 68020's.
    [DataRow("4EFC")] // JMP #imm.
    [DataRow("4E7F")]
    [DataRow("207D")] // MOVEA.L with mode 7, register 5.
    [DataRow("083C")] // BTST #n,#imm: only BTST Dn takes an immediate.
    [DataRow("48D8")] // MOVEM to [A0]+: a store can't postincrement.
    [DataRow("4CE0")] // MOVEM from -[A0]: a load can't predecrement.
    [DataRow("4EE0")] // JMP -[A0]: not control.
    public void WordsWithoutAnInstructionDoNotDecode(string hex)
    {
        byte[] bytes = [.. Convert.FromHexString(hex), 0, 0, 0, 0, 0, 0, 0, 0];
        M68000Isa.InstructionSet.TryDecode(bytes, out _, out _).Should().BeFalse();
    }

    /// <summary>
    ///  An instruction whose extension words are not all there does not decode.
    /// </summary>
    [TestMethod]
    public void MissingExtensionWordsAreNotDecoded()
    {
        InstructionSet set = M68000Isa.InstructionSet;
        set.TryDecode([0x20, 0x3C, 0x12, 0x34], out _, out _).Should().BeFalse();
        set.TryDecode([0x60, 0x00], out _, out _).Should().BeFalse();
    }

    /// <summary>
    ///  Classes that allow an immediate name its size, and only those do.
    /// </summary>
    [TestMethod]
    public void ClassesNameASizeWhereAnImmediateCanBe()
    {
        M68000ExtensionCodec codec = M68000ExtensionCodec.Instance;
        codec.TryGetClass("data.w", out _).Should().BeTrue();
        codec.TryGetClass("immediate.l", out _).Should().BeTrue();
        codec.TryGetClass("control", out _).Should().BeTrue();
        codec.TryGetClass("data", out _).Should().BeFalse();
        codec.TryGetClass("control.w", out _).Should().BeFalse();
        codec.TryGetClass("data.q", out _).Should().BeFalse();
        codec.TryGetClass("bogus", out _).Should().BeFalse();
    }
}
