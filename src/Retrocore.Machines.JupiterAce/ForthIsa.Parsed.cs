// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Machines.JupiterAce;

public static partial class ForthIsa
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
        internal static readonly InstructionSet Set = InstructionSet.MacroOnly(Name, Description);
    }
}
