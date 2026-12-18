// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Isa;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    /// <summary>
    ///  What analysis guesses each byte of a space is, from where its code is known to start.
    /// </summary>
    /// <param name="Target">The machine analyzed, which a new launch replaces.</param>
    /// <param name="Set">The instruction set it decoded with.</param>
    /// <param name="Space">The space analyzed: the memory reference's bank, or empty for the CPU's memory.</param>
    /// <param name="Origin">Where the window analyzed starts.</param>
    /// <param name="Image">The window's bytes analyzed, from its origin, unreadable ones as zero.</param>
    /// <param name="Runs">The readable runs, as start and length pairs.</param>
    /// <param name="Entries">The entry points the analysis infers from, in order.</param>
    /// <param name="Starts">The Decode from here starts, which the analysis takes as given, in order.</param>
    /// <param name="Data">
    ///  The sources' data statements that apply, as start and length pairs, which the analysis keeps out of.
    /// </param>
    /// <param name="ModeAddress">The stopped opcode's address if the analysis could use its live mode.</param>
    /// <param name="Mode">The live mode at that address.</param>
    /// <param name="Kinds">Each byte's guess, from the window's origin.</param>
    /// <param name="References">
    ///  What the instructions analysis found read, write, call or jump to, by the address they refer to.
    /// </param>
    private sealed record MemoryGuesses(
        IDebugTarget Target,
        InstructionSet Set,
        string Space,
        int Origin,
        byte[] Image,
        int[] Runs,
        int[] Entries,
        int[] Starts,
        int[] Data,
        uint? ModeAddress,
        IsaDecodeState Mode,
        GuessKind[] Kinds,
        ILookup<int, DisassemblyReference> References)
    {
        /// <summary>
        ///  Gets the guess at an address of the window.
        /// </summary>
        /// <param name="address">The address.</param>
        /// <returns>Its guess.</returns>
        public GuessKind Kind(int address) => Kinds[address - Origin];
    }
}
