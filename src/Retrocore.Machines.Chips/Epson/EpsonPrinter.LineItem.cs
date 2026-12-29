// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

public abstract partial class EpsonPrinter
{
    /// <summary>
    ///  Something in the line that is gathered.
    /// </summary>
    /// <param name="Place">Where its space starts.</param>
    /// <param name="Width">How wide its space is.</param>
    /// <param name="Character">The character, or null for a tab's space or a picture's column of dots.</param>
    /// <param name="HalfDot">Half of the space between two of a pin's dots.</param>
    /// <param name="Styles">How it looks.</param>
    /// <param name="Work">How many places the head passes in the time that it takes over it.</param>
    private protected readonly record struct LineItem(
        int Place,
        int Width,
        EpsonCharacter? Character,
        int HalfDot,
        LineStyles Styles,
        int Work)
    {
        /// <summary>
        ///  Gets the dots of a picture's column, bit 0 the head's top pin.
        /// </summary>
        public ushort Dots { get; init; }

        /// <summary>
        ///  Gets the ribbon's inks that it is printed in.
        /// </summary>
        public PrinterInk Ink { get; init; } = PrinterInk.Black;

        /// <summary>
        ///  Gets how far the character's columns are to the right of its space's left edge.
        /// </summary>
        public int Shift { get; init; }

        /// <summary>
        ///  Gets the number of the face that the character is in.
        /// </summary>
        public int Face { get; init; }

        /// <summary>
        ///  Gets how wide a blank beside it is, or 0 when it is as wide as this one.
        /// </summary>
        public int Pitch { get; init; }

        /// <summary>
        ///  Gets the code that the character was sent as, on a printer that can still change it for another.
        /// </summary>
        public byte Code { get; init; }

        /// <summary>
        ///  Gets the printer's own character for the code there, which one that is defined can be in place of.
        /// </summary>
        public EpsonCharacter? Own { get; init; }

        /// <summary>
        ///  Gets whether there is nothing to print but an underline.
        /// </summary>
        public bool IsBlank => Dots == 0 && Character is null or { IsBlank: true };

        /// <summary>
        ///  Gets the styles as a sheet has them.
        /// </summary>
        public PrintedStyles PrintedStyles
        {
            get
            {
                PrintedStyles styles = PrintedStyles.None;
                if (Character is { IsItalic: true }) { styles |= PrintedStyles.Italic; }
                if ((Styles & LineStyles.Underlined) != 0) { styles |= PrintedStyles.Underline; }
                if ((Styles & LineStyles.Tall) != 0) { styles |= PrintedStyles.Tall; }
                if ((Styles & LineStyles.Superscript) != 0) { return styles | PrintedStyles.Superscript; }
                if ((Styles & LineStyles.Subscript) != 0) { return styles | PrintedStyles.Subscript; }
                if ((Styles & LineStyles.Emphasized) != 0) { styles |= PrintedStyles.Bold; }
                return (Styles & LineStyles.DoubleStrike) != 0 ? styles | PrintedStyles.DoubleStrike : styles;
            }
        }
    }
}
