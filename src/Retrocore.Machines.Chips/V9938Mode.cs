// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A <see cref="V9938"/>'s screen modes, as its mode bits M1 (bit 0) to M5 (bit 4) select them. Any other combination
///  is not a mode.
/// </summary>
public enum V9938Mode
{
    /// <summary>
    ///  GRAPHIC 1: 32 × 24 patterns, two colors for each eight patterns. BASIC's SCREEN 1.
    /// </summary>
    Graphic1 = 0,

    /// <summary>
    ///  TEXT 1: 40 × 24 characters of 6 × 8 dots. SCREEN 0 up to 40 columns wide.
    /// </summary>
    Text1 = 1,

    /// <summary>
    ///  MULTICOLOR: 64 × 48 blocks. SCREEN 3.
    /// </summary>
    Multicolor = 2,

    /// <summary>
    ///  GRAPHIC 2: 768 patterns, two colors for each of a pattern's lines. SCREEN 2.
    /// </summary>
    Graphic2 = 4,

    /// <summary>
    ///  GRAPHIC 3: GRAPHIC 2 with sprite mode 2. SCREEN 4.
    /// </summary>
    Graphic3 = 8,

    /// <summary>
    ///  TEXT 2: 80 characters wide, with a second pair of colors. SCREEN 0 above 40 columns wide.
    /// </summary>
    Text2 = 9,

    /// <summary>
    ///  GRAPHIC 4: a bitmap 256 dots wide, 16 colors. SCREEN 5.
    /// </summary>
    Graphic4 = 12,

    /// <summary>
    ///  GRAPHIC 5: a bitmap 512 dots wide, 4 colors. SCREEN 6.
    /// </summary>
    Graphic5 = 16,

    /// <summary>
    ///  GRAPHIC 6: a bitmap 512 dots wide, 16 colors. SCREEN 7.
    /// </summary>
    Graphic6 = 20,

    /// <summary>
    ///  GRAPHIC 7: a bitmap 256 dots wide, 256 colors. SCREEN 8.
    /// </summary>
    Graphic7 = 28
}
