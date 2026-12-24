// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public abstract partial class MicrolinePrinter
{
    /// <summary>
    ///  A character of a line.
    /// </summary>
    /// <param name="Code">Its code, from 128 a block graphic's.</param>
    /// <param name="IsWide">Whether it is twice as wide.</param>
    private protected readonly record struct LineCell(byte Code, bool IsWide)
    {
        /// <summary>
        ///  Gets the blocks of a graphic from the top left one, by rows, or 0 for a character.
        /// </summary>
        internal int Blocks => Code < 0x80 ? 0 : Code & 0x3F;

        /// <summary>
        ///  Gets how many places it takes on a line.
        /// </summary>
        internal int Width => IsWide ? 2 : 1;
    }
}
