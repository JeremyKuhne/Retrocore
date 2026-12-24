// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class GeminiPrinter
{
    /// <summary>
    ///  What the next character is.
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
        ///  A command's number.
        /// </summary>
        Number,

        /// <summary>
        ///  The inches of a page, after <c>ESC C</c> and a 0.
        /// </summary>
        PageInches,

        /// <summary>
        ///  One of a list of tabs, or the number that ends it.
        /// </summary>
        Tabs,

        /// <summary>
        ///  The low half of a picture's length.
        /// </summary>
        PictureLow,

        /// <summary>
        ///  The high half of a picture's length.
        /// </summary>
        PictureHigh,

        /// <summary>
        ///  A picture's column of dots.
        /// </summary>
        Picture,

        /// <summary>
        ///  One of the macro's codes, or the <c>RS</c> at its end.
        /// </summary>
        Macro,

        /// <summary>
        ///  Part of a character's definition.
        /// </summary>
        Definition
    }
}
