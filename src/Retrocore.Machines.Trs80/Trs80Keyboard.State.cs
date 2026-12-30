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
        ///  The SHIFT, CLEAR or CTRL held with it, or null for none.
        /// </summary>
        public Trs80Key? TypingWith;

        /// <summary>
        ///  Whether only <see cref="TypingWith"/> is down yet.
        /// </summary>
        public bool Leading;
    }
}
