// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M6800;

/// <summary>
///  The documented Motorola MC6800 instruction set, and the MC6801's that extends it.
/// </summary>
public static partial class M6800Isa
{
    /// <summary>
    ///  The name used to select the instruction set.
    /// </summary>
    public const string Name = "M6800";

    /// <summary>
    ///  The name used to select the MC6801's instruction set, which the MC6803 shares.
    /// </summary>
    public const string M6801Name = "M6801";

    /// <summary>
    ///  The name used to select the HD6301V1's instruction set, which the HD6303R shares.
    /// </summary>
    public const string HD6301Name = "HD6301";

    /// <summary>
    ///  Gets the parsed description.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;

    /// <summary>
    ///  Gets the MC6801's instruction set.
    /// </summary>
    public static InstructionSet M6801InstructionSet => Parsed.M6801Set;

    /// <summary>
    ///  Gets the HD6301V1's instruction set.
    /// </summary>
    public static InstructionSet HD6301InstructionSet => Parsed.HD6301Set;
}
