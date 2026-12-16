// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

public static partial class Trs80Model100TapeFiles
{
    /// <summary>
    ///  Reads a tape's bits: finds a block's leader and sync, then its bytes, each a start bit of 0 and eight bits.
    /// </summary>
    /// <param name="bits">The tape's bits, a 1 as true.</param>
    /// <param name="ends">The CPU cycles from the tape's start to the end of each bit.</param>
    private sealed class BitReader(List<bool> bits, List<long> ends)
    {
        // The end of a leader and the sync: $55 then $7F, the most significant bits first.
        private static readonly bool[] s_sync =
            [false, true, false, true, false, true, false, true, false, true, true, true, true, true, true, true];

        /// <summary>
        ///  Gets or sets the bit read next.
        /// </summary>
        internal int Position { get; set; }

        /// <summary>
        ///  Gets the CPU cycles from one bit to another, the first's start to the end of the one before the second.
        /// </summary>
        /// <param name="from">The first bit.</param>
        /// <param name="to">The bit after the last.</param>
        /// <returns>The cycles.</returns>
        internal long Cycles(int from, int to) =>
            to == 0 ? 0 : ends[to - 1] - (from == 0 ? 0 : ends[from - 1]);

        /// <summary>
        ///  Moves past the next block's sync, if there is one.
        /// </summary>
        /// <returns>Whether there is one.</returns>
        internal bool NextBlock()
        {
            for (int at = Position; at + s_sync.Length <= bits.Count; at++)
            {
                if (Matches(at))
                {
                    Position = at + s_sync.Length;
                    return true;
                }
            }

            Position = bits.Count;
            return false;
        }

        /// <summary>
        ///  Reads bytes.
        /// </summary>
        /// <param name="count">How many.</param>
        /// <returns>The bytes, or null if the tape ends first or a start bit is not a 0.</returns>
        internal byte[]? Bytes(int count)
        {
            byte[] bytes = new byte[count];
            for (int index = 0; index < count; index++)
            {
                if (Position + 9 > bits.Count || bits[Position]) { return null; }
                int value = 0;
                for (int bit = 1; bit <= 8; bit++) { value = (value << 1) | (bits[Position + bit] ? 1 : 0); }
                bytes[index] = (byte)value;
                Position += 9;
            }

            return bytes;
        }

        private bool Matches(int at)
        {
            for (int index = 0; index < s_sync.Length; index++)
            {
                if (bits[at + index] != s_sync[index]) { return false; }
            }

            return true;
        }
    }
}
