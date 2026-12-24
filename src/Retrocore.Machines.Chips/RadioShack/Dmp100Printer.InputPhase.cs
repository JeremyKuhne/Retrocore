// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Dmp100Printer
{
    /// <summary>
    ///  What the next character is.
    /// </summary>
    private enum InputPhase
    {
        /// <summary>
        ///  Text, a picture's dots or a control code.
        /// </summary>
        Data,

        /// <summary>
        ///  The code after an <c>ESC</c>, which <c>POS</c> alone can be.
        /// </summary>
        Escape,

        /// <summary>
        ///  The first digit of a character's position, after <c>POS</c>.
        /// </summary>
        Tens,

        /// <summary>
        ///  The second digit of a character's position.
        /// </summary>
        Ones,

        /// <summary>
        ///  The high byte of a dot's position, after <c>ESC POS</c>.
        /// </summary>
        DotHigh,

        /// <summary>
        ///  The low byte of a dot's position.
        /// </summary>
        DotLow,

        /// <summary>
        ///  How many times to repeat a pattern, after <c>FS</c>.
        /// </summary>
        Count,

        /// <summary>
        ///  The pattern to repeat.
        /// </summary>
        Pattern
    }
}
