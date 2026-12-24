// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Microline82Printer
{
    /// <summary>
    ///  What the next character is.
    /// </summary>
    private enum InputPhase
    {
        /// <summary>
        ///  One to print, or a control code.
        /// </summary>
        Text,

        /// <summary>
        ///  The one after ESC.
        /// </summary>
        Command,

        /// <summary>
        ///  The channel after VT.
        /// </summary>
        Channel,

        /// <summary>
        ///  The first digit of how many lines to skip, after ESC VT.
        /// </summary>
        SkipTens,

        /// <summary>
        ///  The second one.
        /// </summary>
        SkipOnes,

        /// <summary>
        ///  The first digit of how many lines a page has, after ESC F.
        /// </summary>
        LengthTens,

        /// <summary>
        ///  The second one.
        /// </summary>
        LengthOnes,

        /// <summary>
        ///  A line or a channel of the vertical format, after DC4.
        /// </summary>
        Format
    }
}
