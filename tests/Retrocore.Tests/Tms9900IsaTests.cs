// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Tms9900;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The TMS 9900's description decodes its opcode words as the TMS 9900 Microprocessor Data Manual
///  encodes them in §3.5's formats, with the extension words its addresses take, and decodes nothing else.
/// </summary>
[TestClass]
public class Tms9900IsaTests
{
    /// <summary>
    ///  Words decode to their instructions, forms, lengths and text.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="mnemonic">Its mnemonic.</param>
    /// <param name="form">Its form.</param>
    /// <param name="size">Its length in bytes.</param>
    /// <param name="text">The disassembler's text at $1000.</param>
    [TestMethod]
    [DataRow("C081", "MOV", "GeneralToGeneral", 2, "MOV R1,R2")]
    [DataRow("CCE20022", "MOV", "GeneralToGeneral", 4, "MOV @$0022(R2),*R3+")]
    [DataRow("C8201234ABCD", "MOV", "GeneralToGeneral", 6, "MOV @$1234,@$ABCD")]
    [DataRow("D814", "MOVB", "GeneralToGeneral", 4, "MOVB *R4,@$2000")]
    [DataRow("A8F10002", "A", "GeneralToGeneral", 4, "A *R1+,@$0002(R3)")]
    [DataRow("2042", "COC", "GeneralToRegister", 2, "COC R2,R1")]
    [DataRow("3883", "MPY", "GeneralToRegister", 2, "MPY R3,R2")]
    [DataRow("3F03", "DIV", "GeneralToRegister", 2, "DIV R3,R12")]
    [DataRow("2FD5", "XOP", "GeneralNumber", 2, "XOP *R5,15")]
    [DataRow("3001", "LDCR", "GeneralCount", 2, "LDCR R1,16")]
    [DataRow("3620", "STCR", "GeneralCount", 4, "STCR @$2000,8")]
    [DataRow("0420", "BLWP", "General", 4, "BLWP @$2000")]
    [DataRow("0460", "B", "General", 4, "B @$2000")]
    [DataRow("045B", "B", "General", 2, "B *R11")]
    [DataRow("0601", "DEC", "General", 2, "DEC R1")]
    [DataRow("0B05", "SRC", "Shift", 2, "SRC R5,0")]
    [DataRow("0A41", "SLA", "Shift", 2, "SLA R1,4")]
    [DataRow("16FE", "JNE", "Address", 2, "JNE $0FFE")]
    [DataRow("10FF", "JMP", "Address", 2, "JMP $1000")]
    [DataRow("1D01", "SBO", "CruBit", 2, "SBO $01")]
    [DataRow("1FFF", "TB", "CruBit", 2, "TB -$01")]
    [DataRow("0201000A", "LI", "RegisterImmediate", 4, "LI R1,$000A")]
    [DataRow("0280FFFF", "CI", "RegisterImmediate", 4, "CI R0,$FFFF")]
    [DataRow("02E08300", "LWPI", "Immediate", 4, "LWPI $8300")]
    [DataRow("03000002", "LIMI", "Immediate", 4, "LIMI $0002")]
    [DataRow("02A5", "STWP", "Register", 2, "STWP R5")]
    [DataRow("0380", "RTWP", "Implied", 2, "RTWP")]
    [DataRow("0340", "IDLE", "Implied", 2, "IDLE")]
    [DataRow("03E0", "LREX", "Implied", 2, "LREX")]
    public void WordsDecodeAsTheManualEncodesThem(string hex, string mnemonic, string form, int size, string text)
    {
        byte[] bytes = [.. Convert.FromHexString(hex), 0x20, 0x00, 0x00, 0x00];
        InstructionSet set = Tms9900Isa.InstructionSet;
        set.TryDecode(bytes, out int encoding, out int length).Should().BeTrue();
        IsaEncoding decoded = set.GetEncoding(encoding);
        set.MnemonicName(decoded.Mnemonic).Should().Be(mnemonic);
        set.Forms[decoded.Form].Name.Should().Be(form);
        length.Should().Be(size);
        Disassembler.TryDecode(bytes, 0x1000, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.ToString().Should().Be(text);
    }

    /// <summary>
    ///  Words the data manual leaves undefined decode as nothing, and so do the words that differ from an instruction
    ///  only in don't-care bits, which the processor runs as that instruction.
    /// </summary>
    /// <param name="hex">The opcode word, in hex.</param>
    [TestMethod]
    [DataRow("0000")]
    [DataRow("01FF")]
    [DataRow("0210")] // LI with bit 11 set.
    [DataRow("0301")] // LIMI with its don't-care bits set.
    [DataRow("0361")] // RSET with its don't-care bits set: the description lists them clear.
    [DataRow("0780")]
    [DataRow("0C00")]
    public void UndefinedWordsDoNotDecode(string hex)
    {
        byte[] bytes = [.. Convert.FromHexString(hex), 0, 0, 0, 0];
        Tms9900Isa.InstructionSet.TryDecode(bytes, out _, out _).Should().BeFalse();
    }

    /// <summary>
    ///  The description decodes exactly the instructions of §3.5's formats, with the don't-care bits clear.
    /// </summary>
    [TestMethod]
    public void TheDescriptionCoversEveryInstruction()
    {
        InstructionSet set = Tms9900Isa.InstructionSet;
        int decoded = 0;
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            byte[] bytes = [(byte)(word >> 8), (byte)word, 0, 0, 0, 0];
            if (set.TryDecode(bytes, out _, out _))
            {
                decoded++;
            }
        }

        // 12 dual-operand instructions at 4096 words each; COC, CZC, XOR, MPY, DIV, XOP, LDCR and STCR at 1024;
        // 14 single-operand at 64; 4 shifts, 13 jumps and 3 CRU bit instructions at 256; 5 immediates, STWP and
        // STST at 16; LWPI, LIMI and the 6 control instructions at 1.
        decoded.Should().Be((12 * 4096) + (8 * 1024) + (14 * 64) + (20 * 256) + (7 * 16) + 8);
    }

    /// <summary>
    ///  <c>BL</c> and <c>B</c> go to their operand's address, but <c>BLWP</c>'s operand is a vector, the new WP and
    ///  PC, so the call has no direct target; jumps go to their displacement's target.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="target">The direct target, or -1 for none.</param>
    [TestMethod]
    [DataRow("06A02000", 0x2000)]
    [DataRow("04602000", 0x2000)]
    [DataRow("04202000", -1)]
    [DataRow("045B", -1)]
    [DataRow("16FE", 0x0FFE)]
    public void DirectTargetsFollowTheOperands(string hex, int target)
    {
        Disassembler.TryDecode(Convert.FromHexString(hex), 0x1000, Tms9900Isa.InstructionSet, out DisassembledInstruction instruction)
            .Should().BeTrue();

        uint? actual = instruction.DirectTarget;
        (actual is null ? -1 : (int)actual.Value).Should().Be(target);
    }
}
