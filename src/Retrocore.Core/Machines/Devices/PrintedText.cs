// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
public readonly record struct PrintedText(int Column, int Row, int Width, char Character, PrintedStyles Styles);
