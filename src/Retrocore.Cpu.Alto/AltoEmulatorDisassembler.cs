// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  Writes the Alto emulator's instructions in the notation of the Alto's assembler, ASM, as section 3.1 of the
///  <i>Alto Hardware Manual</i> (May 1979) gives it, with the manual's instruction names.
/// </summary>
/// <remarks>
///  <para>
///   Numbers are octal, ASM's default. The groups (3.1, figure 3) are written as the manual's examples are:
///  </para>
///  <list type="bullet">
///   <item>
///    The memory group, <c>LDA</c> and <c>STA</c>, as the mnemonic, the accumulator and the address:
///    <c>LDA 0 4,2</c>, <c>STA 3 .+4</c>, <c>LDA 0 @.+2</c>.
///   </item>
///   <item>
///    The jump group, <c>JMP</c>, <c>JSR</c>, <c>ISZ</c> and <c>DSZ</c>, as the mnemonic and the address:
///    <c>JMP 15,3</c>, <c>JMP @3</c>.
///   </item>
///   <item>
///    An address is <c>@</c> for indirection, then the displacement: unsigned for page 0 (X = 0), <c>.</c> and a
///    signed offset from the instruction for PC-relative (X = 1), and signed with <c>,2</c> or <c>,3</c> for base
///    registers AC2 and AC3.
///   </item>
///   <item>
///    The arithmetic group as the function's mnemonic with the carry's (<c>Z</c>, <c>O</c>, <c>C</c>), the shift's
///    (<c>L</c>, <c>R</c>, <c>S</c>) and <c>#</c> for no load appended, then the source and destination accumulators
///    and the skip: <c>ADCL# 1 0 SZC</c>.
///   </item>
///   <item>
///    The S group by appendix E and section 3: <c>CYCLE n</c>, <c>JSRII</c> with a PC-relative address,
///    <c>JSRIS</c> and <c>CONVERT</c> with AC2's displacement, and the parameterless instructions 61000B-61026B by
///    name. The names are section 3's: ASM predefines only some of them, and spells <c>RDRAM</c>, <c>WRTRAM</c> and
///    <c>JMPRAM</c> as <c>RDRM</c>, <c>WTRM</c> and <c>JMPRM</c>, so a source for ASM defines the rest. A word the
///    manual names no instruction for is written as its octal value: the traps to RAM or ROM, and a CYCLE
///    (60000B-60377B) with any of the manual's bits 8-11 (mask 360B) set, which runs as <c>CYCLE</c> of its low 4
///    bits but which <c>CYCLE n</c> can't write.
///   </item>
///  </list>
/// </remarks>
public static class AltoEmulatorDisassembler
{
    /// <summary>
    ///  The jump group's mnemonics, by JFunc.
    /// </summary>
    internal static readonly string[] JumpFunctions = ["JMP", "JSR", "ISZ", "DSZ"];

    /// <summary>
    ///  The arithmetic group's mnemonics, by AFunc.
    /// </summary>
    internal static readonly string[] ArithmeticFunctions = ["COM", "NEG", "MOV", "INC", "ADC", "SUB", "ADD", "AND"];

    /// <summary>
    ///  The carry suffixes, by the CY field.
    /// </summary>
    internal static readonly string[] Carries = ["", "Z", "O", "C"];

    /// <summary>
    ///  The shift suffixes, by the SH field.
    /// </summary>
    internal static readonly string[] Shifts = ["", "L", "R", "S"];

    /// <summary>
    ///  The skips, by the SK field.
    /// </summary>
    internal static readonly string[] Skips = ["", "SKP", "SZC", "SNC", "SZR", "SNR", "SEZ", "SBN"];

    /// <summary>
    ///  The parameterless S instructions, 61000B-61026B (3.1, 3.2, 8.5), by their low byte.
    /// </summary>
    internal static readonly string[] Parameterless =
    [
        "DIR", "EIR", "BRI", "RCLK", "SIO", "BLT", "BLKS", "SIT", "JMPRAM", "RDRAM", "WRTRAM", "DIRS", "VERS", "DREAD",
        "DWRITE", "DEXCH", "MUL", "DIV", "DIAGNOSE1", "DIAGNOSE2", "BITBLT", "XMLDA", "XMSTA",
    ];

    /// <summary>
    ///  Writes an instruction.
    /// </summary>
    /// <param name="instruction">The instruction word.</param>
    /// <returns>The instruction in ASM's notation.</returns>
    public static string Disassemble(ushort instruction)
    {
        if ((instruction & 0x8000) != 0)
        {
            return Arithmetic(instruction);
        }

        int group = (instruction >> 13) & 3;
        return group switch
        {
            0 => $"{JumpFunctions[(instruction >> 11) & 3]} {Address(instruction)}",
            1 => $"LDA {(instruction >> 11) & 3} {Address(instruction)}",
            2 => $"STA {(instruction >> 11) & 3} {Address(instruction)}",
            _ => Special(instruction),
        };
    }

    /// <summary>
    ///  Gets the address a memory or jump group instruction, or <c>JSRII</c>, refers to before any indirection, when
    ///  the instruction alone sets it: page 0 and PC-relative addressing.
    /// </summary>
    /// <param name="instruction">The instruction word.</param>
    /// <param name="address">The instruction's own address.</param>
    /// <returns>
    ///  The address, or <see langword="null"/> for a base register, another group or another S instruction.
    /// </returns>
    public static ushort? DirectAddress(ushort instruction, ushort address)
    {
        bool memory = (instruction & 0x8000) == 0 && ((instruction >> 13) & 3) != 3;
        bool jsrii = (instruction & 0xFF00) == 0x6900;
        if (!memory && !jsrii)
        {
            return null;
        }

        int index = jsrii ? 1 : (instruction >> 8) & 3;
        return index switch
        {
            0 => (ushort)(instruction & 0xFF),
            1 => (ushort)(address + (sbyte)instruction),
            _ => null,
        };
    }

    private static string Address(ushort instruction)
    {
        string indirect = (instruction & 0x0400) != 0 ? "@" : "";
        int displacement = instruction & 0xFF;
        return ((instruction >> 8) & 3) switch
        {
            0 => indirect + Octal(displacement),
            1 => indirect + Relative((sbyte)displacement),
            int index => $"{indirect}{Signed((sbyte)displacement)},{index}",
        };
    }

    private static string Arithmetic(ushort instruction)
    {
        int source = (instruction >> 13) & 3;
        int destination = (instruction >> 11) & 3;
        string text = ArithmeticFunctions[(instruction >> 8) & 7]
            + Carries[(instruction >> 4) & 3]
            + Shifts[(instruction >> 6) & 3]
            + ((instruction & 0x8) != 0 ? "#" : "")
            + $" {source} {destination}";

        string skip = Skips[instruction & 7];
        return skip.Length == 0 ? text : $"{text} {skip}";
    }

    private static string Special(ushort instruction)
    {
        int function = (instruction >> 8) & 0x1F;
        int displacement = instruction & 0xFF;
        return function switch
        {
            0 when displacement < 0x10 => $"CYCLE {Octal(displacement)}",
            2 when displacement < Parameterless.Length => Parameterless[displacement],
            9 => $"JSRII {Relative((sbyte)displacement)}",
            10 => $"JSRIS {Signed((sbyte)displacement)}",
            14 => $"CONVERT {Signed((sbyte)displacement)}",
            _ => Octal(instruction),
        };
    }

    private static string Relative(int offset) => offset switch
    {
        0 => ".",
        > 0 => $".+{Octal(offset)}",
        _ => $".-{Octal(-offset)}",
    };

    private static string Signed(int value) => value < 0 ? $"-{Octal(-value)}" : Octal(value);

    private static string Octal(int value) => Convert.ToString(value, 8);
}
