// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

internal static partial class WordDocument
{
    /// <summary>
    ///  What text uses of its font.
    /// </summary>
    /// <param name="Mode">
    ///  The printer's mode that it is in, by its place among the font's, -1 for the normal one, or null when the font
    ///  doesn't have the mode, and Word stretches and marks the text itself.
    /// </param>
    /// <param name="IsBold">Whether it is in the bold face.</param>
    /// <param name="IsItalic">Whether it is in a slanted face.</param>
    /// <param name="HasDots">Whether the font underlines it, with the head's own dots.</param>
    private readonly record struct TextLook(int? Mode, bool IsBold, bool IsItalic, bool HasDots)
    {
        /// <summary>
        ///  Reads what text uses.
        /// </summary>
        /// <param name="run">The text.</param>
        /// <param name="font">Its font.</param>
        /// <param name="format">The paper.</param>
        /// <param name="isJustified">
        ///  Whether Word widens the blanks for a straight margin. The font's dots don't reach through those, so Word
        ///  draws the line.
        /// </param>
        /// <returns>What it uses.</returns>
        public static TextLook Read(DocumentRun run, PrinterFont font, PaperFormat format, bool isJustified)
        {
            PrintedStyles styles = run.Styles;
            int? mode = font.FindMode(styles, (double)run.Width / format.ColumnsPerInch, 1.0 / format.ColumnsPerInch);
            return new(
                mode,
                !font.IsEmphasized
                    && (styles & (mode is null ? PrintedStyles.Bold | PrintedStyles.DoubleStrike : PrintedStyles.Bold)) != 0,
                (styles & PrintedStyles.Italic) != 0,
                mode is not null && font.HasUnderline && !isJustified && (styles & PrintedStyles.Underline) != 0);
        }

        /// <summary>
        ///  Gets what the font needs for it.
        /// </summary>
        public PrinterFontParts Parts => new(Mode is { } mode and >= 0 ? 1u << mode : 0, HasDots);
    }
}
