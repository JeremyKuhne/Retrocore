// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class Apple2Bus
{
    /// <summary>
    ///  The bus's captured scalars: the soft switches, the language card, the keyboard latch, the speaker, the cycle
    ///  count, when the reset's hold of the buttons ends, the Retrocore Block Controller's status, and its count of
    ///  card changes.
    /// </summary>
    internal struct State
    {
        /// <summary>
        ///  The soft switches.
        /// </summary>
        internal Apple2Switches Switches;

        /// <summary>
        ///  Whether the language card is read.
        /// </summary>
        internal bool LanguageCardRead;

        /// <summary>
        ///  Whether the language card is written.
        /// </summary>
        internal bool LanguageCardWrite;

        /// <summary>
        ///  Whether bank 2 is the one at $D000.
        /// </summary>
        internal bool LanguageCardBank2;

        /// <summary>
        ///  The language card's first write-enable read.
        /// </summary>
        internal bool Prewrite;

        /// <summary>
        ///  Whether the internal ROM is at $C800.
        /// </summary>
        internal bool InternalC8;

        /// <summary>
        ///  The keyboard latch, with its strobe.
        /// </summary>
        internal byte Keyboard;

        /// <summary>
        ///  The speaker's level.
        /// </summary>
        internal bool Speaker;

        /// <summary>
        ///  The cycles run.
        /// </summary>
        internal ulong CycleCount;

        /// <summary>
        ///  The cycle until which the buttons held at reset read as down.
        /// </summary>
        internal ulong ResetHoldEnd;

        /// <summary>
        ///  The Retrocore Block Controller's last status.
        /// </summary>
        internal byte DiskError;

        /// <summary>
        ///  Whether the block device has read or written a block.
        /// </summary>
        internal bool HasLastBlock;

        /// <summary>
        ///  The last block read or written.
        /// </summary>
        internal uint LastBlock;

        /// <summary>
        ///  Whether the last block was written.
        /// </summary>
        internal bool LastBlockWrite;

        /// <summary>
        ///  Whether a block has been written.
        /// </summary>
        internal bool BlockWritten;

        /// <summary>
        ///  The cycle of the last block read or written.
        /// </summary>
        internal ulong LastBlockCycle;

        /// <summary>
        ///  The count of cards put in or taken out, to tell whether any have been since.
        /// </summary>
        internal int CardChanges;
    }
}
