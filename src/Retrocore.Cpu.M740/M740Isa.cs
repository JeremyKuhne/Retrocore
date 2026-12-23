// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M740;

/// <summary>
///  The MELPS 740's instruction-set description, read from <c>M740Isa.txt</c>.
/// </summary>
public static partial class M740Isa
{
    /// <summary>
    ///  The name <c>.cpu</c> selects the M50740 and M50741 with.
    /// </summary>
    public const string Name = "M50740";

    /// <summary>
    ///  Gets the description, parsed once on first use.
    /// </summary>
    public static IsaDescription Description => Parsed.Description;

    /// <summary>
    ///  Gets the instruction set.
    /// </summary>
    public static InstructionSet InstructionSet => Parsed.Set;
}
