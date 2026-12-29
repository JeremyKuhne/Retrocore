// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I80186;
using Retrocore.Cpu.I80286;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The 80186's description decodes the instructions it adds to the 8086's as Intel's iAPX 86/88, 186/188 User's Manual
///  (210912-001) encodes them, and assembles them back. All of its instructions are the 80286's too.
/// </summary>
[TestClass]
public class I80186IsaTests
{
    private const int Origin = 0x1000;

    /// <summary>
    ///  Bytes decode to the whole of an instruction, whose text assembles back to them.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="text">The disassembler's text at <c>$01000</c>.</param>
    [TestMethod]
    [DataRow("60", "PUSHA")]
    [DataRow("61", "POPA")]
    [DataRow("621E3412", "BOUND BX,[$1234]")]
    [DataRow("683412", "PUSH $1234")]
    [DataRow("6A05", "PUSH $05")]
    [DataRow("69C33412", "IMUL AX,BX,$1234")]
    [DataRow("6B470405", "IMUL AX,[BX+$04],$05")]
    [DataRow("6C", "INSB")]
    [DataRow("6D", "INSW")]
    [DataRow("6E", "OUTSB")]
    [DataRow("6F", "OUTSW")]
    [DataRow("C0E304", "SHL BL,$04")]
    [DataRow("C12F03", "SHR WORD [BX],$03")]
    [DataRow("C8100002", "ENTER $0010,$02")]
    [DataRow("C9", "LEAVE")]
    [DataRow("8ED8", "MOV DS,AX")]
    [DataRow("EA5BE000F0", "JMPF $F000:$E05B")]
    [DataRow("E9FD0F", "JMP $02000")]
    public void InstructionsRoundTrip(string hex, string text)
    {
        byte[] bytes = Convert.FromHexString(hex);
        InstructionSet set = I80186Isa.InstructionSet;
        Disassembler.TryDecode([.. bytes, 0x5A], Origin, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.ToString().Should().Be(text);
        instruction.Size.Should().Be(bytes.Length);

        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource($"    {text}", "test.asm"),
            new AssemblyOptions(I80186Isa.Name, Origin, 0x10));

        result.Diagnostics.Select(diagnostic => diagnostic.Message).Should().BeEmpty();
        Convert.ToHexString(result.Sections[0].Bytes[..bytes.Length].ToArray()).Should().Be(hex);
    }

    /// <summary>
    ///  What takes interrupt 6 doesn't decode.
    /// </summary>
    /// <param name="hex">The bytes, in hex.</param>
    [TestMethod]
    [DataRow("0F00")]
    [DataRow("63C0")]
    [DataRow("64")]
    [DataRow("65")]
    [DataRow("66")]
    [DataRow("67")]
    [DataRow("F1")]
    [DataRow("FEFF")]
    [DataRow("FFFF")]
    [DataRow("8EC8")]
    [DataRow("8DC0")]
    [DataRow("62C0")]
    public void WhatHasNoInstructionDoesNotDecode(string hex) =>
        I80186Isa.InstructionSet.TryDecode([.. Convert.FromHexString(hex), 0, 0, 0, 0], out _, out _).Should().BeFalse();

    /// <summary>
    ///  Every instruction but the 80286's own is the 80286's, in the same text and as long.
    /// </summary>
    [TestMethod]
    public void EveryInstructionIsTheI80286s()
    {
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            byte first = (byte)(word >> 8);
            byte second = (byte)word;
            byte[] bytes = [first, second, 0x10, 0x20, 0x30, 0x40];
            bool isOld = Disassembler.TryDecode(bytes, Origin, I80286Isa.InstructionSet, out DisassembledInstruction old);
            bool isNew = Disassembler.TryDecode(bytes, Origin, I80186Isa.InstructionSet, out DisassembledInstruction actual);

            // Those of protected mode, of which 63 is ARPL.
            if (first is 0x0F or 0x63)
            {
                isNew.Should().BeFalse($"${word:X4}");
                continue;
            }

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
