// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

public sealed partial class Mx80Printer
{
    /// <summary>
    ///  Something in the line that is gathered.
    /// </summary>
    /// <param name="Place">Where its space starts.</param>
    /// <param name="Width">How wide its space is.</param>
    /// <param name="Character">The character, or null for a tab's space or a picture's column of dots.</param>
    /// <param name="HalfDot">Half of the space between two of a pin's dots.</param>
    /// <param name="Styles">How it looks.</param>
    /// <param name="Dots">The dots of a picture's column, bit 0 the head's top pin.</param>
    private readonly record struct LineItem(
        int Place,
        int Width,
        byte? Character,
        int HalfDot,
        LineStyles Styles,
        ushort Dots = 0)
    {
        /// <summary>
        ///  Gets whether there is nothing to print but an underline.
        /// </summary>
        public bool IsBlank => Dots == 0 && Character is null or 0x20 or 0xA0;

        /// <summary>
        ///  Gets the styles as a sheet has them.
        /// </summary>
        public PrintedStyles PrintedStyles
        {
            get
            {
                PrintedStyles styles = PrintedStyles.None;
                if (Character >= 0xA0) { styles |= PrintedStyles.Italic; }
                if ((Styles & LineStyles.Underlined) != 0) { styles |= PrintedStyles.Underline; }
                if ((Styles & LineStyles.Superscript) != 0) { return styles | PrintedStyles.Superscript; }
                if ((Styles & LineStyles.Subscript) != 0) { return styles | PrintedStyles.Subscript; }
                return (Styles & (LineStyles.Emphasized | LineStyles.DoubleStrike)) != 0
                    ? styles | PrintedStyles.Bold
                    : styles;
            }
        }
    }
}
