// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  Pins of a dot matrix printer's head that strike a sheet at once.
/// </summary>
/// <param name="Column">The column of <see cref="PaperFormat"/>'s grid where the dots' left edge is.</param>
/// <param name="Row">
///  The row where the top pin's dot has its top edge, below 0 when that pin is on the sheet above.
/// </param>
/// <param name="Pins">The pins, bit 0 the top one.</param>
/// <param name="IsPicture">Whether the dots are a picture's, sent as dots, and not a character's.</param>
/// <param name="Ink">The ribbon's inks, more than one when the head strikes the dots through each of them.</param>
public readonly record struct PrinterStrike(
    int Column,
    int Row,
    uint Pins,
    bool IsPicture = false,
    PrinterInk Ink = PrinterInk.Black);
