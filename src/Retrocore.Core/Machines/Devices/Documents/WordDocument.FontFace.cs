// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

internal static partial class WordDocument
{
    /// <summary>
    ///  A font file that goes into the document.
    /// </summary>
    /// <param name="Font">The font.</param>
    /// <param name="Name">What the font table calls the face.</param>
    /// <param name="IsBold">Whether it is the bold one.</param>
    /// <param name="IsItalic">Whether it is a slanted one.</param>
    /// <param name="Parts">What it has of the printer's modes.</param>
    private readonly record struct FontFace(PrinterFont Font, string Name, bool IsBold, bool IsItalic, PrinterFontParts Parts);
}
