// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80186;
using Retrocore.Cpu.I80286;
using Retrocore.Cpu.I8080;
using Retrocore.Cpu.I8086;
using Retrocore.Cpu.M6502;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.M68030;
using Retrocore.Cpu.M6800;
using Retrocore.Cpu.M6809;
using Retrocore.Cpu.M740;
using Retrocore.Cpu.Tms9900;
using Retrocore.Cpu.V30;
using Retrocore.Cpu.W65C816;
using Retrocore.Cpu.Z80;
using Retrocore.Isa;

namespace Retrocore.Assembler;

/// <summary>
///  The instruction sets the assembler and disassembler know, by the names <c>.cpu</c> selects them with.
/// </summary>
public static class CpuCatalog
{
    private static readonly LazyInstructionSets s_sets = new()
    {
        { static () => M6502Isa.Description, "Mos6502", "Wdc65C02", "Rockwell65C02", "Ncr65C02", "65SC02" },
        { static () => Z80Isa.Description, "Z80", "R800" },
        { static () => M6800Isa.Description, "M6800", "M6801", "HD6301" },
        { static () => M6809Isa.Description, "M6809" },
        { static () => HD6309Isa.Description, "HD6309" },
        { static () => I8080Isa.Description, "I8080", "I8085" },
        { static () => I8086Isa.Description, "I8086" },
        { static () => I80186Isa.Description, "I80186" },
        { static () => I80286Isa.Description, "I80286" },
        { static () => V30Isa.Description, "V30" },
        { static () => M68000Isa.Description, "M68000" },
        { static () => M68030Isa.Description, "M68030" },
        { static () => Tms9900Isa.Description, "TMS9900" },
        { static () => GplIsa.Description, "GPL" },
        { static () => M740Isa.Description, "M50740" },
        { W65C816Isa.Name, static () => W65C816Isa.Set },

        // Apple Pascal's p-code has no instructions here: Pcode.asm's macros write it, and only under .cpu Pcode.
        { MacroCpus.Pcode, static () => InstructionSet.MacroOnly(MacroCpus.Pcode, M6502Isa.Description) },

        // Nor has the COP421: the Lisa's Cop421.asm writes its instructions with macros, under .cpu Cop421.
        { MacroCpus.Cop421, static () => InstructionSet.MacroOnly(MacroCpus.Cop421, M6502Isa.Description) },

        // Nor has the PIC1654: the Macintosh SE's Pic1654.asm writes them under .cpu Pic1654.
        { MacroCpus.Pic1654, static () => InstructionSet.MacroOnly(MacroCpus.Pic1654, M6502Isa.Description) }
    };

    /// <summary>
    ///  Gets every instruction set by name, such as <c>Mos6502</c>, <c>65SC02</c>, <c>Z80</c>, <c>R800</c>,
    ///  <c>M6800</c>, <c>M6809</c>, <c>I8080</c>, <c>I8086</c>, <c>I80186</c>, <c>I80286</c>, <c>V30</c>,
    ///  <c>M68000</c>, <c>M68030</c>, <c>TMS9900</c>, <c>GPL</c>, <c>W65C816</c>, <c>M50740</c>, <c>Pcode</c>,
    ///  <c>Cop421</c> or <c>Pic1654</c>; names ignore case.
    /// </summary>
    public static IReadOnlyDictionary<string, InstructionSet> InstructionSets => s_sets;

    /// <summary>
    ///  Gets an instruction set by name.
    /// </summary>
    /// <param name="name">The name, in any case.</param>
    /// <returns>The set.</returns>
    /// <exception cref="ArgumentException">No set has the name.</exception>
    public static InstructionSet Get(string name) =>
        s_sets.TryGetValue(name ?? throw new ArgumentNullException(nameof(name)), out InstructionSet? set)
            ? set
            : throw new ArgumentException($"Unknown CPU '{name}'.", nameof(name));
}
