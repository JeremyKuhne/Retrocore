// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

internal sealed partial class AnalysisEngine
{
    /// <summary>
    ///  The address registers known on every modeled path, and the inputs of adjacent register transfers.
    /// </summary>
    /// <param name="DirectPage">The known D register.</param>
    /// <param name="DataBank">The known DBR register.</param>
    /// <param name="ImmediateAccumulator">The complete value of A just loaded by a 16-bit LDA immediate.</param>
    /// <param name="PushedProgramBank">Whether the preceding native instruction was PHK.</param>
    private readonly record struct W65C816AddressFacts(
        ushort? DirectPage, byte? DataBank, ushort? ImmediateAccumulator, bool PushedProgramBank)
    {
        /// <summary>
        ///  Keeps only facts agreed on by both incoming paths.
        /// </summary>
        /// <param name="other">The other path.</param>
        /// <returns>The facts known on both paths.</returns>
        internal W65C816AddressFacts Join(W65C816AddressFacts other) => new(
            DirectPage == other.DirectPage ? DirectPage : null,
            DataBank == other.DataBank ? DataBank : null,
            ImmediateAccumulator == other.ImmediateAccumulator ? ImmediateAccumulator : null,
            PushedProgramBank && other.PushedProgramBank);
    }
}
