// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  A model of the TRS-80 Color Computer, or of a machine built around the same chips.
/// </summary>
public enum CocoModel : byte
{
    /// <summary>
    ///  The Color Computer of 1980: an MC6809E, the MC6883 SAM, the MC6847 VDG, 4 to 64 KB of RAM, and Color
    ///  BASIC with an optional Extended Color BASIC.
    /// </summary>
    Coco1,

    /// <summary>
    ///  The Color Computer 2 of 1983: the same design on a smaller board, with 16 or 64 KB; the 2B has the
    ///  MC6847T1 with lowercase and Color BASIC 1.3.
    /// </summary>
    Coco2,

    /// <summary>
    ///  The Color Computer 3 of 1986: the GIME in place of the SAM and VDG, 128 or 512 KB, 40 and 80 columns,
    ///  and a 32 KB ROM with Super Extended Color BASIC.
    /// </summary>
    Coco3,

    /// <summary>
    ///  The Dragon 32 of 1982: a CoCo 1's chips at PAL rates, 32 or 64 KB of RAM, a keyboard wired in another order,
    ///  a parallel printer port, and Microsoft's 6809 BASIC as Dragon Data's 16 KB ROM.
    /// </summary>
    Dragon32,

    /// <summary>
    ///  The Dragon 64 of 1983: a Dragon 32 with 64 KB of RAM, a 6551 serial port, and a second 16 KB ROM with the BASIC
    ///  that runs from RAM in its 64K mode.
    /// </summary>
    Dragon64,

    /// <summary>
    ///  Tano's Dragon 64 of 1983, made for the United States: a Dragon 64 at NTSC rates.
    /// </summary>
    Tano64,

    /// <summary>
    ///  Eurohard's Dragon 200 of 1985: a Dragon 64 in another case, with the Tano's ROMs.
    /// </summary>
    Dragon200,

    /// <summary>
    ///  Eurohard's Dragon 200-E of 1985: a Dragon 200 with a Spanish keyboard, a character ROM with lowercase and
    ///  accented letters, and version 1.4 of its BASIC, which types and shows them.
    /// </summary>
    Dragon200E,

    /// <summary>
    ///  Prológica's CP 400 of 1983, from Brazil: a CoCo 1's design with PAL-M video, 16 or 64 KB of RAM, and Color and
    ///  Extended Color BASIC with Portuguese messages.
    /// </summary>
    Cp400,

    /// <summary>
    ///  Dynacom's MX-1600 of 1984, from Brazil: a CoCo 1's design with PAL-M video and 64 KB of RAM.
    /// </summary>
    Mx1600,

    /// <summary>
    ///  LZ's Color 64 of 1983, from Brazil: a CoCo 1's design with 64 KB of RAM.
    /// </summary>
    Color64,

    /// <summary>
    ///  Codimex's CD-6809 of 1983, from Brazil: a CoCo 1's design with PAL-M video, a numeric keypad on the keyboard's
    ///  own lines, and ADOS for its Disk BASIC.
    /// </summary>
    Cd6809,

    /// <summary>
    ///  The Micro-SEP 1600 of 1987, made for Mexico's schools: a CoCo 2's design with 64 KB of RAM and a 32 KB ROM,
    ///  whose upper half has a BASIC with Spanish words.
    /// </summary>
    Microsep1600,

    /// <summary>
    ///  The Micro-SEP Model 3 of 1987, made for Mexico's schools: a CoCo 3 with Spanish messages in its ROM.
    /// </summary>
    Microsep3
}
