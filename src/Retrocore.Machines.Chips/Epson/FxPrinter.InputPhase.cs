// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class FxPrinter
{
    /// <summary>
    ///  What the next byte is.
    /// </summary>
    private enum InputPhase
    {
        /// <summary>
        ///  Text, or a control code.
        /// </summary>
        Text,

        /// <summary>
        ///  The code after an <c>ESC</c>.
        /// </summary>
        Code,

        /// <summary>
        ///  One of a command's numbers.
        /// </summary>
        Numbers,

        /// <summary>
        ///  One of a list of tabs, or its end.
        /// </summary>
        Tabs,

        /// <summary>
        ///  A picture's column of dots, or half of one.
        /// </summary>
        Picture,

        /// <summary>
        ///  Part of a character that a program makes.
        /// </summary>
        Definition
    }
}
