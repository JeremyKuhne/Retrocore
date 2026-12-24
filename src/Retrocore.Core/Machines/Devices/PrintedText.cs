// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Machines.Devices;

/// <summary>
///  A character that a printer printed on a sheet: what the dots there say.
/// </summary>
/// <param name="Column">The left edge of the character's space, in the <see cref="PaperFormat"/>'s columns.</param>
/// <param name="Row">
///  The row of the head's top pin, in the <see cref="PaperFormat"/>'s rows; negative where the sheet's top edge goes
///  through the character.
/// </param>
/// <param name="Width">The width of the character's space, in columns.</param>
/// <param name="Character">The character, in Unicode.</param>
/// <param name="Styles">How it looks.</param>
public readonly record struct PrintedText(int Column, int Row, int Width, Rune Character, PrintedStyles Styles)
{
    /// <summary>
    ///  Gets which of the printer's faces it is in, as its fonts are numbered.
    /// </summary>
    public int Face { get; init; }

    /// <summary>
    ///  Gets the width of a blank beside it, in columns: <see cref="Width"/>, but where each character is as wide as it
    ///  needs.
    /// </summary>
    public int Pitch
    {
        get => field == 0 ? Width : field;
        init;
    }

    /// <summary>
    ///  Gets the inks it is printed in: black unless another is set.
    /// </summary>
    public PrinterInk Ink
    {
        get => field == PrinterInk.None ? PrinterInk.Black : field;
        init;
    }
}
