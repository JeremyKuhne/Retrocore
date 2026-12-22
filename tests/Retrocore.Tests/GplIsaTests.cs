// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Tms9900;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  GPL's description decodes its opcode bytes as the GPL Programmer's Guide encodes them in Table 3.2's formats,
///  with the general operands' forms I-V, and decodes nothing else.
/// </summary>
[TestClass]
public class GplIsaTests
{
    /// <summary>
    ///  Bytes decode to their instructions, forms, lengths and text.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="mnemonic">Its mnemonic.</param>
    /// <param name="form">Its form.</param>
    /// <param name="size">Its length in bytes.</param>
    /// <param name="text">The disassembler's text at $1000.</param>
    [TestMethod]
    [DataRow("00", "RTN", "Implied", 1, "RTN")]
    [DataRow("0B", "EXIT", "Implied", 1, "EXIT")]
    [DataRow("0F05", "XML", "Immediate", 2, "XML $05")]
    [DataRow("056000", "B", "Label", 3, "B $6000")]
    [DataRow("06601A", "CALL", "Label", 3, "CALL $601A")]
    [DataRow("4012", "BR", "Label", 2, "BR $0012")]
    [DataRow("7FFF", "BS", "Label", 2, "BS $1FFF")]
    [DataRow("8612", "CLR", "General", 2, "CLR @$12")]
    [DataRow("878123", "DCLR", "General", 3, "DCLR @$123")]
    [DataRow("86907D", "CLR", "General", 3, "CLR *$07D")]
    [DataRow("86A380", "CLR", "General", 3, "CLR RAM($380)")]
    [DataRow("86B07D", "CLR", "General", 3, "CLR RAM(@$07D)")]
    [DataRow("86C12310", "CLR", "General", 4, "CLR @$123($10)")]
    [DataRow("86D07D10", "CLR", "General", 4, "CLR *$07D($10)")]
    [DataRow("868F1234", "CLR", "General", 4, "CLR @$1234")]
    [DataRow("86EF038010", "CLR", "General", 5, "CLR RAM($0380($10))")]
    [DataRow("86FF837010", "CLR", "General", 5, "CLR RAM(@$8370($10))")]
    [DataRow("A0127D", "ADD", "Binary", 3, "ADD @$7D,@$12")]
    [DataRow("A21205", "ADD", "Binary", 3, "ADD $05,@$12")]
    [DataRow("A3121234", "DADD", "Binary", 4, "DADD #$1234,@$12")]
    [DataRow("BDA3808123", "DST", "Binary", 5, "DST @$123,RAM($380)")]
    [DataRow("C0127D", "EX", "Binary", 3, "EX @$7D,@$12")]
    [DataRow("DC1203", "SRA", "Shift", 3, "SRA @$12,@$03")]
    [DataRow("DE1203", "SRA", "Shift", 3, "SRA @$12,$03")]
    [DataRow("DF120003", "DSRA", "Shift", 4, "DSRA @$12,#$0003")]
    [DataRow("EDA304A300026000", "COINC", "Coincidence", 8, "COINC RAM($300),RAM($304),$02,$6000")]
    [DataRow("10", "CONT", "Implied", 1, "CONT")]
    [DataRow("0E07", "PARSE", "Immediate", 2, "PARSE $07")]
    [DataRow("F61205", "IO", "Io", 3, "IO @$12,$05")]
    [DataRow("F45C62", "IO", "Io", 3, "IO @$5C,@$62")]
    [DataRow("310015A3806000", "MOVE", "Move", 7, "MOVE #$0015,ROM($6000),RAM($380)")]
    [DataRow("3412A3808123", "MOVE", "Move", 6, "MOVE @$12,@$123,RAM($380)")]
    [DataRow("39000101601A", "MOVE", "Move", 6, "MOVE #$0001,ROM($601A),VDP($01)")]
    [DataRow("33000812600010", "MOVE", "Move", 7, "MOVE #$0008,ROM($6000($10)),@$12")]
    [DataRow("250008600012", "MOVE", "Move", 6, "MOVE #$0008,@$12,ROM($6000)")]
    [DataRow("2D000860001012", "MOVE", "Move", 7, "MOVE #$0008,@$12,ROM($6000($10))")]
    public void BytesDecodeAsTheGuideEncodesThem(string hex, string mnemonic, string form, int size, string text)
    {
        byte[] bytes = [.. Convert.FromHexString(hex), 0x00, 0x00, 0x00, 0x00];
        InstructionSet set = GplIsa.InstructionSet;
        set.TryDecode(bytes, out int encoding, out int length).Should().BeTrue();
        IsaEncoding decoded = set.GetEncoding(encoding);
        set.MnemonicName(decoded.Mnemonic).Should().Be(mnemonic);
        set.Forms[decoded.Form].Name.Should().Be(form);
        length.Should().Be(size);
        Disassembler.TryDecode(bytes, 0x1000, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.ToString().Should().Be(text);
    }

    /// <summary>
    ///  What the guide does not list decodes as nothing: unused codes below <c>$20</c> and in format 6, FETCH's and
    ///  PUSH's D forms, EX with an immediate, the bytes beside COINC and I/O, the MOVEs from a GS with I
    ///  set, and one to a VDP register that there isn't.
    /// </summary>
    /// <param name="hex">The instruction's first bytes, in hex.</param>
    [TestMethod]
    [DataRow("13")]
    [DataRow("1F")]
    [DataRow("89")]
    [DataRow("8D")]
    [DataRow("98")]
    [DataRow("C2")]
    [DataRow("EC")]
    [DataRow("EE")]
    [DataRow("F0")]
    [DataRow("F7")]
    [DataRow("FF")]
    [DataRow("36")] // C=1 and I=1.
    [DataRow("39000108")]
    public void UnlistedOpcodesDoNotDecode(string hex)
    {
        byte[] bytes = [.. Convert.FromHexString(hex), 0, 0, 0, 0, 0, 0, 0, 0];
        GplIsa.InstructionSet.TryDecode(bytes, out _, out _).Should().BeFalse();
    }

    /// <summary>
    ///  The description decodes exactly the opcodes of §4's instructions that it lists.
    /// </summary>
    [TestMethod]
    public void TheDescriptionCoversEveryListedOpcode()
    {
        InstructionSet set = GplIsa.InstructionSet;
        set.OpcodeWordSize.Should().Be(1);
        int decoded = 0;
        for (int opcode = 0; opcode <= byte.MaxValue; opcode++)
        {
            byte[] bytes = [(byte)opcode, 0, 0, 0, 0, 0, 0, 0, 0];
            if (set.TryDecode(bytes, out _, out _))
            {
                decoded++;
            }
        }

        // 11 without operands, 5 with a byte, B, CALL and FMT, BR and BS at 32 each, 22 of format 6, 14 format 1
        // pairs with S either way, EX and DEX, 4 shift pairs with S either way, COINC, I/O with S either way and 24 MOVEs.
        decoded.Should().Be(11 + 5 + 3 + 64 + 22 + (14 * 4) + 2 + (4 * 4) + 1 + 2 + 24);
    }

    /// <summary>
    ///  B, CALL, BR and BS go to their GROM address, BR's and BS's within the 8K that holds the opcode, even when the
    ///  address byte is in the next; general operands address RAM, not GROM, so they give none.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="address">The instruction's address.</param>
    /// <param name="target">The direct target, or -1 for none.</param>
    [TestMethod]
    [DataRow("056000", 0x1000, 0x6000)]
    [DataRow("06601A", 0x1000, 0x601A)]
    [DataRow("4012", 0x6010, 0x6012)]
    [DataRow("7FFF", 0x2000, 0x3FFF)]
    [DataRow("4012", 0x1FFF, 0x0012)]
    [DataRow("8F1234", 0x1000, -1)]
    public void DirectTargetsFollowTheOperands(string hex, int address, int target)
    {
        Disassembler.TryDecode(Convert.FromHexString(hex), (uint)address, GplIsa.InstructionSet, out DisassembledInstruction instruction)
            .Should().BeTrue();

        uint? actual = instruction.DirectTarget;
        (actual is null ? -1 : (int)actual.Value).Should().Be(target);
    }
}
