// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Assembler;
using Retrocore.Cpu.I8086;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  8086 native assembly: the text the disassembler writes assembles back to the same bytes, or to another encoding of
///  the same instruction.
/// </summary>
[TestClass]
public class I8086AssemblerTests
{
    private const int Origin = 0x1000;

    /// <summary>
    ///  Every first and second byte, with displacements and immediates of either sign, disassembles to text that
    ///  assembles back to its bytes. The processor has two encodings for some instructions; the text of one the
    ///  assembler does not choose assembles to the other, which reads back as the same text.
    /// </summary>
    /// <param name="operandHex">The bytes after the first two, in hex.</param>
    [TestMethod]
    [DataRow("12345678")]
    [DataRow("FEFF8081")]
    [DataRow("00000000")]
    public void EveryOpcodeRoundTrips(string operandHex)
    {
        InstructionSet set = I8086Isa.InstructionSet;
        byte[] candidate = [0, 0, .. Convert.FromHexString(operandHex)];
        List<byte[]> instructions = [];
        for (int word = 0; word <= ushort.MaxValue; word++)
        {
            candidate[0] = (byte)(word >> 8);
            candidate[1] = (byte)word;
            if (set.TryDecode(candidate, out _, out int length)) { instructions.Add(candidate[..length]); }
        }

        instructions.Count.Should().Be(64_208);

        // Each instruction is alone at the origin, so that a jump's target does not depend on the others.
        List<string> source = [];
        List<string> texts = [];
        foreach (byte[] instruction in instructions)
        {
            texts.Add(Text(set, instruction));
            source.Add($"    {texts[^1]}");
        }

        HashSet<string> aliases = [];
        for (int start = 0; start < instructions.Count; start++)
        {
            byte[] expected = instructions[start];

            // The same opcode byte with the same operand is the same instruction.
            if (start > 0 && expected.AsSpan().SequenceEqual(instructions[start - 1])) { continue; }
            string text = texts[start];
            if (!s_assembled.TryGetValue(text, out byte[]? actual))
            {
                actual = Assemble(source[start], out AssemblyResult result);
                result.Diagnostics.Select(diagnostic => $"{text}: {diagnostic.Message}").Should().BeEmpty();
                if (set.TryDecode(actual, out _, out int length)) { actual = actual[..length]; }
                s_assembled[text] = actual;
            }

            if (actual.AsSpan().SequenceEqual(expected)) { continue; }
            if (expected[0] == 0x83 && expected[1] >> 6 == 3 && (expected[1] & 7) == 0)
            {
                // AX has an opcode of its own that takes a word, no longer than the byte that is extended.
                byte sign = (byte)((sbyte)expected[2] >> 7);
                actual.Should().Equal([(byte)(expected[1] & 0x38 | 5), expected[2], sign], text);
                continue;
            }

            Text(set, actual).Should().Be(text);
            aliases.Add($"{expected[0]:X2}");
        }

        aliases.Order().Should().Equal(s_aliases.SelectMany(group => group.Split(' ')).Order());
    }

    // The first bytes of the encodings that the assembler does not choose.
    private static readonly string[] s_aliases =
    [
        // Arithmetic between registers in the other direction.
        "00 01 08 09 10 11 18 19 20 21 28 29 30 31 38 39",

        // The conditional jumps' second opcodes.
        "60 61 62 63 64 65 66 67 68 69 6A 6B 6C 6D 6E 6F",

        // An immediate with AL or AX, which have opcodes of their own, and 80's second opcode.
        "80 81 82",

        // XCHG with AX, and MOV between registers in the other direction and between AL or AX and an address.
        "87 88 89 8A 8B",

        // POP of a register, RET's and RETF's second opcodes, and MOV of an immediate to a register.
        "8F C0 C1 C6 C7 C8 C9",

        // LOCK's second opcode, TEST's second r/m, and INC, DEC and PUSH of a word register.
        "F1 F6 F7 FF"
    ];

    private static readonly ConcurrentDictionary<string, byte[]> s_assembled = new();

    /// <summary>
    ///  Labels, constants and every kind of memory operand assemble, and a displacement takes a byte when it is a number
    ///  or an expression of constants that fits one.
    /// </summary>
    /// <param name="line">The instruction.</param>
    /// <param name="hex">Its bytes at <c>$1000</c>.</param>
    [TestMethod]
    [DataRow("MOV AX,[BX]", "8B07")]
    [DataRow("mov ax, [bx + si]", "8B00")]
    [DataRow("MOV AX,[SI+BX]", "8B00")]
    [DataRow("MOV AX,[BP]", "8B4600")]
    [DataRow("MOV AX,[BP+Local]", "8B46FC")]
    [DataRow("MOV AX,[BP-Local]", "8B4604")]
    [DataRow("MOV AX,[BP+Local+4]", "8B4600")]
    [DataRow("MOV AX,[Local+BP]", "8B46FC")]
    [DataRow("MOV AX,[BP+DI-Local*2]", "8B4308")]
    [DataRow("MOV AX,[BP+127]", "8B467F")]
    [DataRow("MOV AX,[BP+128]", "8B868000")]
    [DataRow("MOV AX,[BP-128]", "8B4680")]
    [DataRow("MOV AX,[BP-129]", "8B867FFF")]
    [DataRow("MOV AX,[BP+$0004]", "8B860400")]
    [DataRow("MOV AX,[BX+Data]", "8B874010")]
    [DataRow("MOV CX,[Data+DI]", "8B8D4010")]
    [DataRow("MOV CX,[Data+2]", "8B0E4210")]
    [DataRow("MOV AX,[Data]", "A14010")]
    [DataRow("MOV [Data],AL", "A24010")]
    [DataRow("MOV BYTE [Data],AL", "A24010")]
    [DataRow("MOV AX,WORD [Data]", "A14010")]
    [DataRow("MOV AX,[BP-4+SI]", "8B42FC")]
    [DataRow("MOV AL,BYTE [BX]", "8A07")]
    [DataRow("MOV BYTE [BX],5", "C60705")]
    [DataRow("MOV word [BX],5", "C7070500")]
    [DataRow("MOV BX,Data", "BB4010")]
    [DataRow("MOV DS,AX", "8ED8")]
    [DataRow("MOV AX,DS", "8CD8")]
    [DataRow("MOV BX,AX", "8BD8")]
    [DataRow("ADD BX,5", "83C305")]
    [DataRow("ADD BX,-128", "83C380")]
    [DataRow("ADD BX,128", "81C38000")]
    [DataRow("ADD BX,Local", "81C3FCFF")]
    [DataRow("AND WORD [BX],$0F", "83270F")]
    [DataRow("AND BL,~$20 & $FF", "80E3DF")]
    [DataRow("PUSH DS", "1E")]
    [DataRow("PUSH BX", "53")]
    [DataRow("PUSH [BX]", "FF37")]
    [DataRow("INC BYTE [BX]", "FE07")]
    [DataRow("SHL AX,1", "D1E0")]
    [DataRow("SAL BL,CL", "D2E3")]
    [DataRow("IN AL,$60", "E460")]
    [DataRow("OUT DX,AL", "EE")]
    [DataRow("OUT $20,AL", "E620")]
    [DataRow("JZ Data", "743E")]
    [DataRow("JMPS Data", "EB3E")]
    [DataRow("JMP Data", "E93D00")]
    [DataRow("CALL $0FFF", "E8FCFF")]
    [DataRow("JMP $10FFF", "E9FCFF")]
    [DataRow("JMP BX", "FFE3")]
    [DataRow("JMP [BX+Data]", "FFA74010")]
    [DataRow("JMPF $F000:$E05B", "EA5BE000F0")]
    [DataRow("CALLF Rom:Data+1", "9A411000F0")]
    [DataRow("JMPF [Data]", "FF2E4010")]
    [DataRow("RETF 4", "CA0400")]
    [DataRow("INT $10", "CD10")]
    [DataRow("LES DI,[BP+4]", "C47E04")]
    [DataRow("XCHG BX,AX", "87D8")]
    [DataRow("XCHG AX,BX", "93")]
    [DataRow("AAM", "D40A")]
    [DataRow("AAM 8", "D408")]
    [DataRow("AAD 0", "D500")]
    public void AssemblesOperands(string line, string hex)
    {
        byte[] bytes = Assemble(WithNames(line), out AssemblyResult result);
        result.Diagnostics.Select(diagnostic => diagnostic.Message).Should().BeEmpty();
        Convert.ToHexString(bytes[..(hex.Length / 2)]).Should().Be(hex);
        bytes[(hex.Length / 2)..0x40].Should().OnlyContain(value => value == 0x90, "the instruction ends there");
    }

    /// <summary>
    ///  An operand that no form takes gives a diagnostic that says why.
    /// </summary>
    /// <param name="line">The instruction.</param>
    /// <param name="message">Part of the diagnostic.</param>
    [TestMethod]
    [DataRow("INC [BX]", "BYTE or WORD")]
    [DataRow("MOV [BX],5", "BYTE or WORD")]
    [DataRow("ROL [BX],1", "needs its size")]
    [DataRow("MOV BYTE [Data],AX", "cannot take a byte")]
    [DataRow("MOV WORD [Data],AL", "cannot take a word")]
    [DataRow("MOV AL,WORD [Data]", "cannot take a word")]
    [DataRow("LEA AX,WORD [BX]", "takes no size")]
    [DataRow("MOV BYTE [BX],$100", "does not fit in a byte")]
    [DataRow("MOV AX,[BX+BP]", "one of BX and BP")]
    [DataRow("MOV AX,[AX]", "one of BX and BP")]
    [DataRow("MOV AX,[BX+SI+DI]", "[BX+SI]")]
    [DataRow("MOV AX,BL", "BL")]
    [DataRow("MOV BL,[$12345]", "does not fit in 16 bits")]
    [DataRow("LEA AX,BX", "memory")]
    [DataRow("JNE $1100", "254 bytes away")]
    [DataRow("JMP $21100", "another segment")]
    [DataRow("JMPF Data", "$F000:$E05B")]
    [DataRow("JMPF Data:0", "constants defined earlier")]
    public void RefusesOperands(string line, string message)
    {
        Assemble(WithNames(line), out AssemblyResult result);
        result.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain(message);
    }

    // The line at $1000, NOPs, and Data at $1040.
    private static string WithNames(string line) => $"""
        Rom   = $F000
        Local = -4
              {line}
              .res $1040-*,$90
        Data: .word 0
        """;

    private static string Text(InstructionSet set, byte[] bytes)
    {
        Disassembler.TryDecode(bytes, Origin, set, out DisassembledInstruction instruction).Should().BeTrue();
        return instruction.ToString();
    }

    private static byte[] Assemble(string source, out AssemblyResult result)
    {
        result = new NativeAssembler().Assemble(
            new AssemblySource(source, "test.asm"),
            new AssemblyOptions(I8086Isa.Name, Origin, 0x100));

        return result.Sections.Count == 0 ? [] : result.Sections[0].Bytes.ToArray();
    }
}
