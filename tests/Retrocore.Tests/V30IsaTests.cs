// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I80286;
using Retrocore.Cpu.V30;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The V30's description decodes its own instructions as NEC's instruction manual (U11301E) encodes them, and assembles
///  them back; the others are the 80286's.
/// </summary>
[TestClass]
public class V30IsaTests
{
    private const int Origin = 0x1000;

    /// <summary>
    ///  Bytes decode to the whole of an instruction, whose text assembles back to them.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="text">The disassembler's text at <c>$01000</c>.</param>
    [TestMethod]
    [DataRow("0F1007", "TEST1 BYTE [BX],CL")]
    [DataRow("0F11C2", "TEST1 DX,CL")]
    [DataRow("0F18C603", "TEST1 DH,$03")]
    [DataRow("0F19460407", "TEST1 WORD [BP+$04],$07")]
    [DataRow("0F12C0", "CLR1 AL,CL")]
    [DataRow("0F13063412", "CLR1 WORD [$1234],CL")]
    [DataRow("0F1AC007", "CLR1 AL,$07")]
    [DataRow("0F1BC00F", "CLR1 AX,$0F")]
    [DataRow("0F1407", "SET1 BYTE [BX],CL")]
    [DataRow("0F15C0", "SET1 AX,CL")]
    [DataRow("0F1C0701", "SET1 BYTE [BX],$01")]
    [DataRow("0F1DC00A", "SET1 AX,$0A")]
    [DataRow("0F16C1", "NOT1 CL,CL")]
    [DataRow("0F17C1", "NOT1 CX,CL")]
    [DataRow("0F1EC102", "NOT1 CL,$02")]
    [DataRow("0F1FC102", "NOT1 CX,$02")]
    [DataRow("0F20", "ADD4S")]
    [DataRow("0F22", "SUB4S")]
    [DataRow("0F26", "CMP4S")]
    [DataRow("0F28C3", "ROL4 BL")]
    [DataRow("0F2A07", "ROR4 BYTE [BX]")]
    [DataRow("0F31CA", "INS DL,CL")]
    [DataRow("0F33CA", "EXT DL,CL")]
    [DataRow("0F39C207", "INS DL,$07")]
    [DataRow("0F3BC20C", "EXT DL,$0C")]
    [DataRow("0FFF40", "BRKEM $40")]
    [DataRow("64", "REPNC")]
    [DataRow("65", "REPC")]
    [DataRow("66C1", "FPO2 0,CX")]
    [DataRow("670F", "FPO2 9,[BX]")]
    [DataRow("60", "PUSHA")]
    [DataRow("C8100002", "ENTER $0010,$02")]
    [DataRow("8ED8", "MOV DS,AX")]
    [DataRow("EA5BE000F0", "JMPF $F000:$E05B")]
    [DataRow("E9FD0F", "JMP $02000")]
    public void InstructionsRoundTrip(string hex, string text)
    {
        byte[] bytes = Convert.FromHexString(hex);
        InstructionSet set = V30Isa.InstructionSet;
        Disassembler.TryDecode([.. bytes, 0x5A], Origin, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.ToString().Should().Be(text);
        instruction.Size.Should().Be(bytes.Length);

        // Without its last byte it isn't whole.
        Disassembler.TryDecode(bytes.AsSpan(..^1), Origin, set, out _).Should().BeFalse();

        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource($"    {text}", "test.asm"),
            new AssemblyOptions(V30Isa.Name, Origin, 0x10));

        result.Diagnostics.Select(diagnostic => diagnostic.Message).Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes[..bytes.Length].ToArray()).Should().Be(hex);
    }

    /// <summary>
    ///  What NEC gives no instruction doesn't decode: opcodes, memory where the registers with a bit field's position
    ///  and length must be, and a register where memory must be.
    /// </summary>
    /// <param name="hex">The bytes, in hex.</param>
    [TestMethod]
    [DataRow("0F00")]
    [DataRow("0F21")]
    [DataRow("0F3107")]
    [DataRow("0F3907")]
    [DataRow("0FFE")]
    [DataRow("63")]
    [DataRow("8DC0")]
    [DataRow("FFFF")]
    public void WhatHasNoInstructionDoesNotDecode(string hex) =>
        V30Isa.InstructionSet.TryDecode([.. Convert.FromHexString(hex), 0, 0, 0, 0], out _, out _).Should().BeFalse();

    /// <summary>
    ///  Every other instruction is the 80286's, in the same text and as long.
    /// </summary>
    [TestMethod]
    public void TheRestIsTheI80286()
    {
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            byte first = (byte)(word >> 8);
            byte second = (byte)word;

            // The V30's own opcodes, ARPL, SALC, the prefix F1 and a load of CS.
            if (first is 0x0F or (>= 0x63 and <= 0x67) or 0xD6 or 0xF1 || (first == 0x8E && (second & 0x18) == 8))
            {
                continue;
            }

            byte[] bytes = [first, second, 0x10, 0x20, 0x30, 0x40];
            bool isOld = Disassembler.TryDecode(bytes, Origin, I80286Isa.InstructionSet, out DisassembledInstruction old);
            bool isNew = Disassembler.TryDecode(bytes, Origin, V30Isa.InstructionSet, out DisassembledInstruction actual);
            isNew.Should().Be(isOld, $"${word:X4}");
            if (!isOld) { continue; }

            // An address has six digits or five.
            string text = old.ToString();
            if (old.DirectTarget is { } target && !text.Contains(':'))
            {
                text = text.Replace($"${target:X6}", $"${target & 0xF_FFFF:X5}", StringComparison.Ordinal);
            }

            actual.ToString().Should().Be(text);
            actual.Size.Should().Be(old.Size);
        }
    }
}
