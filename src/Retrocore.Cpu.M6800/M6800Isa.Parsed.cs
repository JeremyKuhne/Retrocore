// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M6800;

public static partial class M6800Isa
{
    /// <summary>
    ///  Holds the parsed description and instruction set.
    /// </summary>
    private static class Parsed
    {
        /// <summary>
        ///  The description.
        /// </summary>
        internal static readonly IsaDescription Description = IsaParser.Parse(DescriptionText);

        /// <summary>
        ///  The instruction set.
        /// </summary>
        internal static readonly InstructionSet Set = Description.InstructionSets[Name];

        /// <summary>
        ///  The MC6801's instruction set.
        /// </summary>
        internal static readonly InstructionSet M6801Set = Description.InstructionSets[M6801Name];

        /// <summary>
        ///  The HD6301V1's instruction set.
        /// </summary>
        internal static readonly InstructionSet HD6301Set = Description.InstructionSets[HD6301Name];
    }
}
