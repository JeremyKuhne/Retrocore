// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The Alto's microcoded processor as a debugger sees it, read from <c>AltoMicrocodeIsa.txt</c>: its registers.
/// </summary>
/// <remarks>
///  <para>
///   A microinstruction is a 32-bit word of fields (<see cref="AltoMicroinstruction"/>), not an opcode and its
///   operands, so the instruction set has no encodings; <see cref="AltoMicrocodeDisassembler"/> writes microcode.
///   It is built with <see cref="InstructionSet.MacroOnly"/> as the one way to make a set with no mnemonics,
///   though nothing writes microcode with macros; the assembler's catalog doesn't list it yet, so no <c>.cpu</c>
///   selects it.
///  </para>
/// </remarks>
public static partial class AltoMicrocodeIsa
{
    /// <summary>
    ///  The instruction set's name.
    /// </summary>
    public const string Name = "AltoMicrocode";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set: the registers, and no encodings.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
