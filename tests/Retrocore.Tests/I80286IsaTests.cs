// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I80286;
using Retrocore.Cpu.I8086;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The 80286's description decodes its opcodes as the 80286 Programmer's Reference Manual (1987) encodes them in
///  Appendix B, and assembles them back.
/// </summary>
[TestClass]
public class I80286IsaTests
{
    private const int Origin = 0x1000;

    /// <summary>
    ///  Bytes decode to the whole of an instruction, and to its text.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="text">The disassembler's text at <c>$FF1000</c>.</param>
    [TestMethod]
    [DataRow("8B4600", "MOV AX,[BP+$00]")]
    [DataRow("8EC0", "MOV ES,AX")]
    [DataRow("60", "PUSHA")]
    [DataRow("61", "POPA")]
    [DataRow("620E3412", "BOUND CX,[$1234]")]
    [DataRow("63C8", "ARPL AX,CX")]
    [DataRow("683412", "PUSH $1234")]
    [DataRow("6AFE", "PUSH -$02")]
    [DataRow("69C33412", "IMUL AX,BX,$1234")]
    [DataRow("6B4E0405", "IMUL CX,[BP+$04],$05")]
    [DataRow("6C", "INSB")]
    [DataRow("6D", "INSW")]
    [DataRow("6E", "OUTSB")]
    [DataRow("6F", "OUTSW")]
    [DataRow("C0C704", "ROL BH,$04")]
    [DataRow("C12F04", "SHR WORD [BX],$04")]
    [DataRow("C1F80F", "SAR AX,$0F")]
    [DataRow("C8100002", "ENTER $0010,$02")]
    [DataRow("C9", "LEAVE")]
    [DataRow("0F00C0", "SLDT AX")]
    [DataRow("0F000F", "STR [BX]")]
    [DataRow("0F00D0", "LLDT AX")]
    [DataRow("0F005E04", "LTR [BP+$04]")]
    [DataRow("0F00E1", "VERR CX")]
    [DataRow("0F00E9", "VERW CX")]
    [DataRow("0F01063412", "SGDT [$1234]")]
    [DataRow("0F010F", "SIDT [BX]")]
    [DataRow("0F01163412", "LGDT [$1234]")]
    [DataRow("0F011E3412", "LIDT [$1234]")]
    [DataRow("0F01E0", "SMSW AX")]
    [DataRow("0F01F0", "LMSW AX")]
    [DataRow("0F02C3", "LAR AX,BX")]
    [DataRow("0F030F", "LSL CX,[BX]")]
    [DataRow("0F06", "CLTS")]
    [DataRow("74FE", "JE $FF1000")]
    [DataRow("E9FDEF", "JMP $FF0000")]
    [DataRow("EA5BE000F0", "JMPF $F000:$E05B")]
    public void BytesDecodeAsTheManualEncodesThem(string hex, string text)
    {
        byte[] bytes = Convert.FromHexString(hex);
        InstructionSet set = I80286Isa.InstructionSet;
        Disassembler.TryDecode([.. bytes, 0x5A], 0xFF_1000, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.ToString().Should().Be(text);
        instruction.Size.Should().Be(bytes.Length);

        // Without its last byte it isn't whole.
        Disassembler.TryDecode(bytes.AsSpan(..^1), 0xFF_1000, set, out _).Should().BeFalse();
    }

    /// <summary>
    ///  What takes interrupt 6 in every mode doesn't decode: opcodes with no instruction, reg fields that select none, a
    ///  register where there must be memory, and a load of CS. So does LOADALL here, <c>0F 05</c>, which the core
    ///  doesn't have.
    /// </summary>
    /// <param name="hex">The bytes, in hex.</param>
    [TestMethod]
    [DataRow("0F0030")]
    [DataRow("0F0038")]
    [DataRow("0F0128")]
    [DataRow("0F0138")]
    [DataRow("0F01C0")]
    [DataRow("0F01D0")]
    [DataRow("0F04")]
    [DataRow("0F05")]
    [DataRow("0F07")]
    [DataRow("0FFF")]
    [DataRow("62C0")]
    [DataRow("64")]
    [DataRow("65")]
    [DataRow("66")]
    [DataRow("67")]
    [DataRow("8DC0")]
    [DataRow("8EC8")]
    [DataRow("FFF8")]
    [DataRow("FFFF")]
    public void WhatHasNoInstructionDoesNotDecode(string hex)
    {
        byte[] bytes = [.. Convert.FromHexString(hex), 0, 0, 0, 0];
        I80286Isa.InstructionSet.TryDecode(bytes, out _, out _).Should().BeFalse();

        // The processor takes interrupt 6, whose vector is 0:$0018, in real mode.
        I80286TestBus bus = new();
        bytes.CopyTo(bus.Memory, 0x1_0000);
        bus.Memory[0x18] = 0x34;
        bus.Memory[0x19] = 0x12;
        I80286Processor<I80286TestBus> cpu = new(bus);
        cpu.Registers = new() { CS = 0x1000, SP = 0x100 };
        for (int step = 0; step < 2 && cpu.Registers.CS != 0; step++) { cpu.StepInstruction(); }
        cpu.Registers.CS.Should().Be(0);
    }

    /// <summary>
    ///  Every other instruction is the 8086's, in the same text and as long.
    /// </summary>
    [TestMethod]
    public void TheRestIsTheI8086()
    {
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            byte first = (byte)(word >> 8);
            byte second = (byte)word;

            // The new opcodes, a load of CS, SETMO's place, LOCK's second opcode and FF's second PUSH.
            if (first is 0x0F or (>= 0x60 and <= 0x6F) or 0xC0 or 0xC1 or 0xC8 or 0xC9 or 0xF1
                || (first == 0x8E && (second & 0x18) == 8)
                || (first is >= 0xD0 and <= 0xD3 && (second & 0x38) == 0x30)
                || (first == 0xFF && (second & 0x38) == 0x38))
            {
                continue;
            }

            byte[] bytes = [first, second, 0x10, 0x20, 0x30, 0x40];
            bool isOld = Disassembler.TryDecode(bytes, Origin, I8086Isa.InstructionSet, out DisassembledInstruction old);
            bool isNew = Disassembler.TryDecode(bytes, Origin, I80286Isa.InstructionSet, out DisassembledInstruction actual);
            isNew.Should().Be(isOld, $"${word:X4}");
            if (!isOld) { continue; }

            // An address has five digits or six.
            string text = old.ToString();
            if (old.DirectTarget is { } target && !text.Contains(':'))
            {
                text = text.Replace($"${target:X5}", $"${target:X6}", StringComparison.Ordinal);
            }

            actual.ToString().Should().Be(text);
            actual.Size.Should().Be(old.Size);
        }
    }

    /// <summary>
    ///  Every encoding of the 80286's own instructions disassembles to text that assembles back to it, or to the
    ///  documented encoding of the same instruction.
    /// </summary>
    /// <param name="operandHex">The bytes after the opcode, in hex.</param>
    [TestMethod]
    [DataRow("12345678")]
    [DataRow("FEFF8081")]
    public void NewInstructionsRoundTrip(string operandHex)
    {
        InstructionSet set = I80286Isa.InstructionSet;
        byte[] operand = Convert.FromHexString(operandHex);
        byte[] firstBytes =
        [
            0x60, 0x61, 0x62, 0x63, 0x68, 0x69, 0x6A, 0x6B, 0x6C, 0x6D, 0x6E, 0x6F, 0x8E, 0xC0, 0xC1, 0xC8, 0xC9
        ];

        List<byte[]> instructions = [];
        for (int second = 0; second <= 0xFF; second++)
        {
            foreach (byte first in firstBytes) { Add([first, (byte)second, .. operand]); }

            for (int extended = 0; extended <= 0x0F; extended++)
            {
                Add([0x0F, (byte)extended, (byte)second, .. operand]);
            }
        }

        HashSet<string> done = [];
        foreach (byte[] expected in instructions)
        {
            if (!done.Add(Convert.ToHexString(expected))) { continue; }
            string text = Text(set, expected);
            byte[] bytes = Assemble(text, out AssemblyResult result);
            result.Diagnostics.Select(diagnostic => $"{text}: {diagnostic.Message}").Should().BeEmpty();
            if (expected.Length > 1 && expected[0] is 0xC0 or 0xC1 && (expected[1] & 0x38) == 0x30)
            {
                // SHL's second reg field.
                expected[1] = (byte)(expected[1] & ~0x10);
            }

            bytes[..expected.Length].Should().Equal(expected, text);
        }

        done.Count.Should().Be(3_208);

        void Add(byte[] candidate)
        {
            if (set.TryDecode(candidate, out _, out int length)) { instructions.Add(candidate[..length]); }
        }
    }

    /// <summary>
    ///  The 80286's operands assemble, the shortest form of each first.
    /// </summary>
    /// <param name="line">The instruction.</param>
    /// <param name="hex">Its bytes at <c>$1000</c>.</param>
    [TestMethod]
    [DataRow("PUSH 5", "6A05")]
    [DataRow("PUSH $1234", "683412")]
    [DataRow("PUSH AX", "50")]
    [DataRow("PUSH [BX]", "FF37")]
    [DataRow("IMUL AX,AX,10", "6BC00A")]
    [DataRow("IMUL AX,[BX],1000", "6907E803")]
    [DataRow("IMUL WORD [BX]", "F72F")]
    [DataRow("SHL AX,1", "D1E0")]
    [DataRow("SAL AX,CL", "D3E0")]
    [DataRow("SHL AX,4", "C1E004")]
    [DataRow("ROR BYTE [BX],4", "C00F04")]
    [DataRow("ENTER 16,0", "C8100000")]
    [DataRow("LGDT [$2000]", "0F01160020")]
    [DataRow("LMSW AX", "0F01F0")]
    [DataRow("SMSW [BP]", "0F016600")]
    [DataRow("LAR CX,DX", "0F02CA")]
    [DataRow("CLTS", "0F06")]
    [DataRow("MOV DS,AX", "8ED8")]
    [DataRow("MOV AX,CS", "8CC8")]
    [DataRow("JMP $001100", "E9FD00")]
    public void AssemblesOperands(string line, string hex)
    {
        byte[] bytes = Assemble(line, out AssemblyResult result);
        result.Diagnostics.Select(diagnostic => diagnostic.Message).Should().BeEmpty();
        Convert.ToHexString(bytes[..(hex.Length / 2)]).Should().Be(hex);
    }

    /// <summary>
    ///  An operand that no form takes gives a diagnostic that says why.
    /// </summary>
    /// <param name="line">The instruction.</param>
    /// <param name="message">Part of the diagnostic.</param>
    [TestMethod]
    [DataRow("MOV CS,AX", "not 'CS'")]
    [DataRow("POP CS", "not 'CS'")]
    [DataRow("LGDT AX", "memory")]
    [DataRow("SHL [BX],4", "needs its size")]
    [DataRow("JMP $1001000", "24-bit")]
    public void RefusesOperands(string line, string message)
    {
        Assemble(line, out AssemblyResult result);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);
    }

    private static string Text(InstructionSet set, byte[] bytes)
    {
        Disassembler.TryDecode(bytes, Origin, set, out DisassembledInstruction instruction).Should().BeTrue();
        return instruction.ToString();
    }

    private static byte[] Assemble(string line, out AssemblyResult result)
    {
        result = new NativeAssembler().Assemble(
            new AssemblySource($"    {line}", "test.asm"),
            new AssemblyOptions(I80286Isa.Name, Origin, 0x10));

        return result.Sections.Count == 0 ? [] : result.Sections[0].Bytes.ToArray();
    }
}
