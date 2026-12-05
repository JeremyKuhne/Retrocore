// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M6800;

/// <summary>
///  The documented Motorola MC6800 instruction set.
/// </summary>
public static partial class M6800Isa
{
    /// <summary>
    ///  The name used to select the instruction set.
    /// </summary>
    public const string Name = "M6800";

    /// <summary>
    ///  Gets the parsed description.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
