// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The Motorola 68030's instruction-set description, read from <c>M68030Isa.txt</c>.
/// </summary>
/// <remarks>
///  <para>
///   It has the 68000's instructions and syntax, with those the 68010, 68020 and 68030 add, and
///   <see cref="M68030ExtensionCodec"/> reads its operands.
///  </para>
/// </remarks>
public static partial class M68030Isa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects the 68030 with.
    /// </summary>
    public const string Name = "M68030";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set of the 68030.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
