// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.W65C816;

/// <summary>
///  Provides the WDC 65C816 instruction set.
/// </summary>
internal static partial class W65C816Isa
{
    /// <summary>
    ///  The instruction set's name.
    /// </summary>
    internal const string Name = "W65C816";

    /// <summary>
    ///  Gets the description: the registers, the flags and the instruction set.
    /// </summary>
    internal static IsaDescription Description { get; } = IsaParser.Parse(DescriptionText);

    /// <summary>
    ///  Gets the instruction set.
    /// </summary>
    internal static InstructionSet Set { get; } = Description.InstructionSets[Name];
}
