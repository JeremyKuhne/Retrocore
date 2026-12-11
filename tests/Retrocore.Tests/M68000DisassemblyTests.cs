// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  68000 instructions disassemble in the native bracket syntax, with targets and absolute addresses as values.
/// </summary>
[TestClass]
public class M68000DisassemblyTests
{
    /// <summary>
    ///  Each addressing mode, immediate size, branch and register list formats as the native syntax writes it.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="address">Its address.</param>
    /// <param name="text">Its disassembly.</param>
    [TestMethod]
    [DataRow("4E71", 0x1000, "NOP")]
    [DataRow("7001", 0x1000, "MOVEQ #$01,D0")]
    [DataRow("7EFF", 0x1000, "MOVEQ #-$01,D7")]
    [DataRow("5280", 0x1000, "ADDQ.L #1,D0")]
    [DataRow("5089", 0x1000, "ADDQ.L #8,A1")]
    [DataRow("2010", 0x1000, "MOVE.L [A0],D0")]
    [DataRow("2018", 0x1000, "MOVE.L [A0]+,D0")]
    [DataRow("2020", 0x1000, "MOVE.L -[A0],D0")]
    [DataRow("20280008", 0x1000, "MOVE.L [$0008,A0],D0")]
    [DataRow("2028FFFE", 0x1000, "MOVE.L [-$0002,A0],D0")]
    [DataRow("203010FE", 0x1000, "MOVE.L [-$02,A0,D1.W],D0")]
    [DataRow("20309804", 0x1000, "MOVE.L [$04,A0,A1.L],D0")]
    [DataRow("20388000", 0x1000, "MOVE.L [$8000].W,D0")]
    [DataRow("203900FC0000", 0x1000, "MOVE.L [$FC0000],D0")]
    [DataRow("2039FFFC0000", 0x1000, "MOVE.L [$FFFC0000],D0")]
    [DataRow("203A0010", 0x1000, "MOVE.L [$001012,PC],D0")]
    [DataRow("203B1006", 0x1000, "MOVE.L [$001008,PC,D1.W],D0")]
    [DataRow("203C12345678", 0x1000, "MOVE.L #$12345678,D0")]
    [DataRow("303C1234", 0x1000, "MOVE.W #$1234,D0")]
    [DataRow("103C0012", 0x1000, "MOVE.B #$12,D0")]
    [DataRow("23FC1234567800FC0000", 0x1000, "MOVE.L #$12345678,[$FC0000]")]
    [DataRow("2040", 0x1000, "MOVEA.L D0,A0")]
    [DataRow("06401234", 0x1000, "ADDI.W #$1234,D0")]
    [DataRow("08000003", 0x1000, "BTST #$03,D0")]
    [DataRow("60000010", 0x1000, "BRA.W $001012")]
    [DataRow("6600FFFE", 0x1000, "BNE.W $001000")]
    [DataRow("6100FFFE", 0x1000, "BSR.W $001000")]
    [DataRow("6608", 0x1000, "BNE $00100A")]
    [DataRow("66FE", 0x1000, "BNE $001000")]
    [DataRow("6004", 0xFFFFFE, "BRA $000004")]
    [DataRow("51C8FFFE", 0x1000, "DBF D0,$001000")]
    [DataRow("48E7C0C0", 0x1000, "MOVEM.L D0-D1/A0-A1,-[A7]")]
    [DataRow("4CDF0303", 0x1000, "MOVEM.L [A7]+,D0-D1/A0-A1")]
    [DataRow("48D0FFFF", 0x1000, "MOVEM.L D0-D7/A0-A7,[A0]")]
    [DataRow("48D05555", 0x1000, "MOVEM.L D0/D2/D4/D6/A0/A2/A4/A6,[A0]")]
    [DataRow("4CFA00030010", 0x1000, "MOVEM.L [$001014,PC],D0-D1")]
    [DataRow("4EB900FC0000", 0x1000, "JSR [$FC0000]")]
    [DataRow("4E4F", 0x1000, "TRAP #15")]
    [DataRow("41FA0010", 0x1000, "LEA [$001012,PC],A0")]
    [DataRow("4E56FFFC", 0x1000, "LINK A6,#-$0004")]
    [DataRow("01080002", 0x1000, "MOVEP.W [$0002,A0],D0")]
    [DataRow("01C9FFFE", 0x1000, "MOVEP.L D0,[-$0002,A1]")]
    [DataRow("003C0012", 0x1000, "ORI #$12,CCR")]
    [DataRow("007C2700", 0x1000, "ORI #$2700,SR")]
    [DataRow("103C1234", 0x1000, "MOVE.B #$1234,D0")]
    [DataRow("4EFB1006", 0x1000, "JMP [$001008,PC,D1.W]")]
    [DataRow("4CF8FF008000", 0x1000, "MOVEM.L [$8000].W,A0-A7")]
    [DataRow("66F0", 0x1000, "BNE $000FF2")]
    [DataRow("4E60", 0x1000, "MOVE A0,USP")]
    [DataRow("4E722700", 0x1000, "STOP #$2700")]
    public void InstructionsFormatInBracketSyntax(string hex, int address, string text)
    {
        byte[] bytes = Convert.FromHexString(hex);
        Disassembler.TryDecode(bytes, (uint)address, M68000Isa.InstructionSet, out DisassembledInstruction instruction)
            .Should().BeTrue();

        instruction.ToString().Should().Be(text);
    }

    /// <summary>
    ///  Branch and PC-relative targets are relative targets, and a jump's or call's absolute address is its direct
    ///  target.
    /// </summary>
    [TestMethod]
    public void TargetsAreValues()
    {
        InstructionSet set = M68000Isa.InstructionSet;
        Disassembler.TryDecode([0x66, 0x08], 0x1000, set, out DisassembledInstruction branch).Should().BeTrue();
        branch.RelativeTarget.Should().Be(0x100Au);
        branch.DirectTarget.Should().Be(0x100Au);
        branch.GetExtensionReference(0).Should().Be(ExtensionReference.Target);

        Disassembler.TryDecode([0x4E, 0xB9, 0xFF, 0xFC, 0x00, 0x00], 0x1000, set, out DisassembledInstruction call)
            .Should().BeTrue();

        call.RelativeTarget.Should().BeNull();
        call.DirectTarget.Should().Be(0xFC0000u);
        call.GetExtensionReference(0).Should().Be(ExtensionReference.Address);

        Disassembler.TryDecode([0x41, 0xFA, 0x00, 0x10], 0x1000, set, out DisassembledInstruction load).Should().BeTrue();
        load.RelativeTarget.Should().Be(0x1012u);
        load.DirectTarget.Should().BeNull();

        Disassembler.TryDecode([0x51, 0xC8, 0xFF, 0xFE], 0x1000, set, out DisassembledInstruction loop).Should().BeTrue();
        loop.Field(0).Should().Be(0u);
        loop.RelativeTarget.Should().Be(0x1000u);

        Disassembler.TryDecode([0x7E, 0xFF], 0, set, out DisassembledInstruction quick).Should().BeTrue();
        ((int)quick.Field(0)).Should().Be(-1);
        quick.Field(1).Should().Be(7u);

        Disassembler.TryDecode([0x4E, 0xD0], 0, set, out DisassembledInstruction indirect).Should().BeTrue();
        indirect.DirectTarget.Should().BeNull();

        // A PC-relative address indexed by a register, as a jump table's, has no static target.
        Disassembler.TryDecode([0x4E, 0xFB, 0x10, 0x06], 0x1000, set, out DisassembledInstruction table).Should().BeTrue();
        table.RelativeTarget.Should().BeNull();
        table.DirectTarget.Should().BeNull();
        table.GetExtensionReference(0).Should().Be(ExtensionReference.None);

        // A short absolute address sign-extends, and a backward short branch counts from the word after it.
        Disassembler.TryDecode([0x4E, 0xF8, 0x80, 0x00], 0x1000, set, out DisassembledInstruction low).Should().BeTrue();
        low.DirectTarget.Should().Be(0xFF8000u);
        Disassembler.TryDecode([0x66, 0xF0], 0x1000, set, out DisassembledInstruction back).Should().BeTrue();
        back.RelativeTarget.Should().Be(0xFF2u);

        // Register lists are D0 in bit 0 either way the word lists them.
        Disassembler.TryDecode([0x48, 0xE7, 0xC0, 0xC0], 0, set, out DisassembledInstruction push).Should().BeTrue();
        push.Field(0).Should().Be(0x0303u);
        Disassembler.TryDecode([0x4C, 0xDF, 0x03, 0x03], 0, set, out DisassembledInstruction pop).Should().BeTrue();
        pop.Field(1).Should().Be(0x0303u);
    }

    /// <summary>
    ///  A word field after an opcode word is read from its place, and an immediate's value is its field's value.
    /// </summary>
    [TestMethod]
    public void OperandValuesAreRead()
    {
        InstructionSet set = M68000Isa.InstructionSet;
        Disassembler.TryDecode([0x4E, 0x56, 0xFF, 0xFC], 0, set, out DisassembledInstruction link).Should().BeTrue();
        link.Field(0).Should().Be(6u);
        ((int)link.Field(1)).Should().Be(-4);

        Disassembler.TryDecode([0x06, 0x40, 0x12, 0x34], 0, set, out DisassembledInstruction add).Should().BeTrue();
        add.Operand.Should().Be(0x1234u);
        add.Field(1).Should().Be(0u);
    }

    /// <summary>
    ///  A field's bytes are found after the extension words before it, in the form's extension order, and only in a
    ///  set whose opcodes are bit patterns.
    /// </summary>
    [TestMethod]
    public void FieldBytesFollowTheExtensionOrder()
    {
        InstructionSet set = M68000Isa.InstructionSet;
        byte[] movem = [0x4C, 0xFA, 0x00, 0x03, 0x00, 0x10];
        set.TryDecode(movem, out int encoding, out _).Should().BeTrue();
        set.TryGetFieldBytes(encoding, 0, movem, out int offset, out int size).Should().BeTrue();
        (offset, size).Should().Be((4, 2));
        set.TryGetFieldBytes(encoding, 1, movem, out offset, out size).Should().BeTrue();
        (offset, size).Should().Be((2, 2));
        set.TryGetFieldBytes(encoding, 0, movem.AsSpan(0, 4), out _, out _).Should().BeFalse();
        Action outside = () =>
        {
            set.TryGetFieldBytes(encoding, 2, movem, out _, out _);
        };

        outside.Should().Throw<ArgumentOutOfRangeException>();

        InstructionSet other = Retrocore.Cpu.M6502.M6502Isa.Get(Retrocore.Cpu.M6502.ProcessorVariant.Mos6502);
        Action call = () =>
        {
            other.TryGetFieldBytes(0, 0, [0xA9, 0x00], out _, out _);
        };

        call.Should().Throw<ArgumentException>();
    }
}
