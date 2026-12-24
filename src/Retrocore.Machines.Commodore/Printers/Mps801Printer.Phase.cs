// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Printers;

public sealed partial class Mps801Printer
{
    /// <summary>
    ///  What the next character is of a command.
    /// </summary>
    private enum Phase
    {
        /// <summary>
        ///  A character or the start of a command.
        /// </summary>
        None,

        /// <summary>
        ///  The first digit of the column that CHR$(16) goes to.
        /// </summary>
        TabTens,

        /// <summary>
        ///  The second digit of it.
        /// </summary>
        TabUnits,

        /// <summary>
        ///  What CHR$(27) has after it.
        /// </summary>
        Escape,

        /// <summary>
        ///  The high byte of the dot that CHR$(27) and CHR$(16) go to.
        /// </summary>
        PlaceHigh,

        /// <summary>
        ///  The low byte of it.
        /// </summary>
        PlaceLow,

        /// <summary>
        ///  How many times CHR$(26) prints a column of dots.
        /// </summary>
        RepeatCount,

        /// <summary>
        ///  The dots of that column.
        /// </summary>
        RepeatDots
    }
}
