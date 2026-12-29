// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.I80186;

public static partial class I80186Isa
{
    /// <summary>
    ///  Holds the parsed description; the runtime runs its static initializer once, so every caller shares one
    ///  description and set.
    /// </summary>
    private static class Parsed
    {
        /// <summary>
        ///  The description.
        /// </summary>
        internal static readonly IsaDescription Description =
            IsaParser.Parse(DescriptionText, extensions: static _ => I8086ExtensionCodec.Instance);

        /// <summary>
        ///  The instruction set.
        /// </summary>
        internal static readonly InstructionSet Set = Description.InstructionSets[Name];
    }
}
