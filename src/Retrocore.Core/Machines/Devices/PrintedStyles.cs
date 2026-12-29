// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  How a <see cref="PrintedText"/> looks.
/// </summary>
[Flags]
public enum PrintedStyles
{
    /// <summary>
    ///  Plain.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Struck more than once, to be darker.
    /// </summary>
    Bold = 0x01,

    /// <summary>
    ///  Slanted.
    /// </summary>
    Italic = 0x02,

    /// <summary>
    ///  Underlined.
    /// </summary>
    Underline = 0x04,

    /// <summary>
    ///  Small, at the top of the line.
    /// </summary>
    Superscript = 0x08,

    /// <summary>
    ///  Small, at the bottom of the line.
    /// </summary>
    Subscript = 0x10,

    /// <summary>
    ///  Crossed out by a hyphen, a slash or an X printed over it. A printer doesn't know it: it is what the documents
    ///  make of two characters in one place.
    /// </summary>
    Strikethrough = 0x20,

    /// <summary>
    ///  Twice as high, upward from the line.
    /// </summary>
    Tall = 0x40,

    /// <summary>
    ///  Half as high, in the middle of the line.
    /// </summary>
    Short = 0x80,

    /// <summary>
    ///  White on black: the dots around it are struck, and not its own.
    /// </summary>
    Reversed = 0x100,

    /// <summary>
    ///  Struck in two passes, the second a little lower: a mode of the printer's own, which is <see cref="Bold"/> to what
    ///  doesn't tell the two apart.
    /// </summary>
    DoubleStrike = 0x200
}
