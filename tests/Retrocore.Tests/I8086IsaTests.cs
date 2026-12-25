// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8086;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The 8086's description decodes its opcodes and operands as The 8086 Family User's Manual (October 1979) encodes them
///  in Tables 4-8 to 4-13.
/// </summary>
[TestClass]
public class I8086IsaTests
{
    /// <summary>
    ///  Bytes decode to the whole of an instruction, and to its text.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="text">The disassembler's text at <c>$F1000</c>.</param>
    [TestMethod]
    [DataRow("00C8", "ADD AL,CL")]
    [DataRow("03D8", "ADD BX,AX")]
    [DataRow("0405", "ADD AL,$05")]
    [DataRow("2D3412", "SUB AX,$1234")]
    [DataRow("807F0412", "CMP BYTE [BX+$04],$12")]
    [DataRow("81C33412", "ADD BX,$1234")]
    [DataRow("812E34127856", "SUB WORD [$1234],$5678")]
    [DataRow("83EC02", "SUB SP,$02")]
    [DataRow("83C4FE", "ADD SP,-$02")]
    [DataRow("83E4FE", "AND SP,-$02")]
    [DataRow("06", "PUSH ES")]
    [DataRow("1F", "POP DS")]
    [DataRow("0F", "POP CS")]
    [DataRow("53", "PUSH BX")]
    [DataRow("FF37", "PUSH [BX]")]
    [DataRow("8F0634 12", "POP [$1234]")]
    [DataRow("40", "INC AX")]
    [DataRow("FE07", "INC BYTE [BX]")]
    [DataRow("FF0F", "DEC WORD [BX]")]
    [DataRow("F6E1", "MUL CL")]
    [DataRow("F77EFC", "IDIV WORD [BP-$04]")]
    [DataRow("D1E0", "SHL AX,1")]
    [DataRow("D22F", "SHR BYTE [BX],CL")]
    [DataRow("8518", "TEST [BX+SI],BX")]
    [DataRow("F7450103 00", "TEST WORD [DI+$01],$0003")]
    [DataRow("870F", "XCHG CX,[BX]")]
    [DataRow("93", "XCHG AX,BX")]
    [DataRow("90", "NOP")]
    [DataRow("8812", "MOV [BP+SI],DL")]
    [DataRow("8A13", "MOV DL,[BP+DI]")]
    [DataRow("8B04", "MOV AX,[SI]")]
    [DataRow("8B05", "MOV AX,[DI]")]
    [DataRow("8B4600", "MOV AX,[BP+$00]")]
    [DataRow("8B863412", "MOV AX,[BP+$1234]")]
    [DataRow("8B0E3412", "MOV CX,[$1234]")]
    [DataRow("8CD8", "MOV AX,DS")]
    [DataRow("8ED0", "MOV SS,AX")]
    [DataRow("A03412", "MOV AL,[$1234]")]
    [DataRow("A33412", "MOV [$1234],AX")]
    [DataRow("B4 0E", "MOV AH,$0E")]
    [DataRow("BE3412", "MOV SI,$1234")]
    [DataRow("C6470105", "MOV BYTE [BX+$01],$05")]
    [DataRow("8D7EF0", "LEA DI,[BP-$10]")]
    [DataRow("C43E3412", "LES DI,[$1234]")]
    [DataRow("C537", "LDS SI,[BX]")]
    [DataRow("F3", "REP")]
    [DataRow("26", "ES")]
    [DataRow("A5", "MOVSW")]
    [DataRow("E460", "IN AL,$60")]
    [DataRow("E761", "OUT $61,AX")]
    [DataRow("EC", "IN AL,DX")]
    [DataRow("EF", "OUT DX,AX")]
    [DataRow("74FE", "JE $F1000")]
    [DataRow("EB10", "JMPS $F1012")]
    [DataRow("E9FD0F", "JMP $F2000")]
    [DataRow("E8FDEF", "CALL $F0000")]
    [DataRow("FFE3", "JMP BX")]
    [DataRow("FFA73412", "JMP [BX+$1234]")]
    [DataRow("FF1E3412", "CALLF [$1234]")]
    [DataRow("EA5BE000F0", "JMPF $F000:$E05B")]
    [DataRow("C20400", "RET $0004")]
    [DataRow("CB", "RETF")]
    [DataRow("CC", "INT3")]
    [DataRow("CD21", "INT $21")]
    [DataRow("D40A", "AAM")]
    [DataRow("D50A", "AAD")]
    [DataRow("D410", "AAM $10")]
    [DataRow("DBE3", "ESC 28,BX")]
    [DataRow("D93E3412", "ESC 15,[$1234]")]
    public void BytesDecodeAsTheManualEncodesThem(string hex, string text)
    {
        byte[] bytes = Convert.FromHexString(hex.Replace(" ", "", StringComparison.Ordinal));
        InstructionSet set = I8086Isa.InstructionSet;
        Disassembler.TryDecode([.. bytes, 0x5A], 0xF_1000, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.ToString().Should().Be(text);
        instruction.Size.Should().Be(bytes.Length);

        // Without its last byte it isn't whole.
        Disassembler.TryDecode(bytes.AsSpan(..^1), 0xF_1000, set, out _).Should().BeFalse();
    }

    /// <summary>
    ///  Every r/m byte takes the displacement its mod gives it (Tables 4-8 and 4-10).
    /// </summary>
    [TestMethod]
    public void EveryAddressingModeTakesItsDisplacement()
    {
        string[] bases = ["BX+SI", "BX+DI", "BP+SI", "BP+DI", "SI", "DI", "BP", "BX"];
        for (int second = 0; second < 0xC0; second++)
        {
            int mode = second >> 6;
            int selection = second & 7;
            bool direct = mode == 0 && selection == 6;
            (string memory, int displacement) = mode switch
            {
                0 => direct ? ("[$5634]", 2) : ($"[{bases[selection]}]", 0),
                1 => ($"[{bases[selection]}+$34]", 1),
                _ => ($"[{bases[selection]}+$5634]", 2)
            };

            string register = new[] { "AX", "CX", "DX", "BX", "SP", "BP", "SI", "DI" }[second >> 3 & 7];
            byte[] bytes = [0x8B, (byte)second, 0x34, 0x56];
            Disassembler.TryDecode(bytes, 0, I8086Isa.InstructionSet, out DisassembledInstruction instruction).Should().BeTrue();
            instruction.ToString().Should().Be($"MOV {register},{memory}");
            instruction.Size.Should().Be(2 + displacement);
        }
    }

    /// <summary>
    ///  Every first byte begins an instruction, and one that the manual lists as not used is marked undocumented.
    /// </summary>
    [TestMethod]
    public void EveryFirstByteDecodes()
    {
        InstructionSet set = I8086Isa.InstructionSet;
        byte[] unused =
        [
            0x0F, 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6A, 0x6B, 0x6C, 0x6D, 0x6E, 0x6F, 0xC0, 0xC1,
            0xC8, 0xC9, 0xD6, 0xF1
        ];

        for (int first = 0; first <= 0xFF; first++)
        {
            // A second byte with reg 0 in memory.
            byte[] bytes = [(byte)first, 0x00, 0x00, 0x00, 0x00, 0x00];
            set.TryDecode(bytes, out int encoding, out _).Should().BeTrue($"${first:X2} is an opcode");

            // The manual gives AAM and AAD only the second byte $0A.
            bool undocumented = unused.Contains((byte)first) || first is 0xD4 or 0xD5;
            set.GetEncoding(encoding).Undocumented.Should().Be(undocumented, $"${first:X2}");
        }
    }

    /// <summary>
    ///  What the description leaves out doesn't decode: LEA, LES, LDS and the far jumps with a register, and second bytes
    ///  that select nothing.
    /// </summary>
    /// <param name="hex">The bytes, in hex.</param>
    [TestMethod]
    [DataRow("8DC0")]
    [DataRow("C4C0")]
    [DataRow("C5C0")]
    [DataRow("FFD8")]
    [DataRow("FFE8")]
    [DataRow("FE10")]
    [DataRow("8C20")]
    [DataRow("8E38")]
    [DataRow("8F08")]
    [DataRow("C608")]
    public void OtherSecondBytesDoNotDecode(string hex)
    {
        byte[] bytes = [.. Convert.FromHexString(hex), 0, 0, 0, 0];
        I8086Isa.InstructionSet.TryDecode(bytes, out _, out _).Should().BeFalse();
    }

    /// <summary>
    ///  Jumps and calls give their target's 20-bit address where the instruction holds it.
    /// </summary>
    /// <param name="hex">The instruction's bytes, in hex.</param>
    /// <param name="address">The instruction's address.</param>
    /// <param name="flow">How it leaves the next instruction.</param>
    /// <param name="target">The direct target, or -1 for none.</param>
    [TestMethod]
    [DataRow("7510", 0x1000, DisassemblyFlow.ConditionalBranch, 0x1012)]
    [DataRow("E2FE", 0xF_FFF0, DisassemblyFlow.ConditionalBranch, 0xF_FFF0)]
    [DataRow("EB10", 0xF_FFF0, DisassemblyFlow.Jump, 0x0_0002)]
    [DataRow("E80080", 0x2_0000, DisassemblyFlow.Call, 0x1_8003)]
    [DataRow("EA5BE000F0", 0xF_FFF0, DisassemblyFlow.Jump, 0xF_E05B)]
    [DataRow("9A1000FFFF", 0x1000, DisassemblyFlow.Call, 0x0_0000)]
    [DataRow("FFE3", 0x1000, DisassemblyFlow.Jump, -1)]
    [DataRow("FF163412", 0x1000, DisassemblyFlow.Call, -1)]
    [DataRow("CD21", 0x1000, DisassemblyFlow.Call, -1)]
    [DataRow("C3", 0x1000, DisassemblyFlow.Return, -1)]
    [DataRow("CF", 0x1000, DisassemblyFlow.Return, -1)]
    [DataRow("A13412", 0x1000, DisassemblyFlow.Next, -1)]
    public void JumpsGiveTheirTargets(string hex, int address, DisassemblyFlow flow, int target)
    {
        Disassembler.TryDecode(Convert.FromHexString(hex), (uint)address, I8086Isa.InstructionSet, out DisassembledInstruction instruction)
            .Should().BeTrue();

        instruction.Flow.Should().Be(flow);
        (instruction.DirectTarget is { } actual ? (int)actual : -1).Should().Be(target);
    }
}
