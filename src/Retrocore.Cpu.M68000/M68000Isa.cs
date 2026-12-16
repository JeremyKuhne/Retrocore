// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M68000;

/// <summary>
///  The Motorola 68000's instruction-set description, read from <c>M68000Isa.txt</c>.
/// </summary>
/// <remarks>
///  <para>
///   Opcode words are bit patterns, and <see cref="M68000ExtensionCodec"/> reads their effective addresses and
///   extension words. The native syntax writes memory operands in brackets, as <c>MOVE.L [A0]+,D0</c> and
///   <c>LEA [8,A0,D1.W],A1</c>, so parentheses always group expressions.
///  </para>
/// </remarks>
public static partial class M68000Isa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects the 68000 with.
    /// </summary>
    public const string Name = "M68000";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the 68000's instruction set.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;

}
