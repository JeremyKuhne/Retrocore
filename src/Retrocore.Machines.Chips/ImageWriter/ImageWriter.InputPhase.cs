// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class ImageWriter
{
    /// <summary>
    ///  What the next characters are.
    /// </summary>
    private enum InputPhase
    {
        /// <summary>
        ///  Text and control characters.
        /// </summary>
        Text,

        /// <summary>
        ///  The code after <c>ESC</c>.
        /// </summary>
        Code,

        /// <summary>
        ///  What the code takes, of a length that it gives.
        /// </summary>
        Arguments,

        /// <summary>
        ///  A picture's columns of dots.
        /// </summary>
        Picture,

        /// <summary>
        ///  A list of horizontal tabs, up to its period.
        /// </summary>
        Tabs,

        /// <summary>
        ///  A form's lines, up to <c>RS</c>, on the first printer.
        /// </summary>
        Form,

        /// <summary>
        ///  The line count or the vertical tab after <c>US</c>.
        /// </summary>
        LineCount,

        /// <summary>
        ///  Custom characters, up to a <c>CONTROL-D</c> in place of a character.
        /// </summary>
        CustomCharacters
    }
}
