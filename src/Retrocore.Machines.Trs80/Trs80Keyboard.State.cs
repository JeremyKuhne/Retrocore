// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Keyboard
{
    /// <summary>
    ///  The keyboard's matrix and typing.
    /// </summary>
    internal struct State
    {
        /// <summary>
        ///  The matrix's eight rows, row 0 in the low byte.
        /// </summary>
        public ulong Rows;

        /// <summary>
        ///  The cycles left holding or releasing the typed key.
        /// </summary>
        public int Remaining;

        /// <summary>
        ///  Whether a typed key is held.
        /// </summary>
        public bool Typing;

        /// <summary>
        ///  The typed key held.
        /// </summary>
        public Trs80Key TypingKey;

        /// <summary>
        ///  Whether SHIFT is held with it.
        /// </summary>
        public bool TypingShift;

        /// <summary>
        ///  The CLEAR or CTRL that went down before it, or null for none.
        /// </summary>
        public Trs80Key? TypingLead;

        /// <summary>
        ///  Whether only <see cref="TypingLead"/> is down yet.
        /// </summary>
        public bool Leading;

        /// <summary>
        ///  The rows the program read since the gap after the last typed key ended, or all before the first key.
        /// </summary>
        public byte ReadRows;

        /// <summary>
        ///  The cycles the next key has waited for its row to be read.
        /// </summary>
        public int Waited;
    }
}
