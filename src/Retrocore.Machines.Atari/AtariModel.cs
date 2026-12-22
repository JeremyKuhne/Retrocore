// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  An Atari 8-bit computer.
/// </summary>
public enum AtariModel
{
    /// <summary>
    ///  The Atari 800: two cartridge slots, three memory module slots (48 KB by default) and a full-stroke keyboard.
    /// </summary>
    Atari800,

    /// <summary>
    ///  The Atari 400: one cartridge slot, 16 KB on its fixed board (48 KB with an upgrade) and a membrane keyboard.
    /// </summary>
    Atari400,

    /// <summary>
    ///  The Atari 1200XL (1983): the XL OS in two ROMs, no built-in BASIC, 64 KB, two controller ports, and function
    ///  keys.
    /// </summary>
    Atari1200XL,

    /// <summary>
    ///  The Atari 600XL (1983): the XL OS, built-in BASIC, 16 KB (64 KB with an expansion) and two controller ports.
    /// </summary>
    Atari600XL,

    /// <summary>
    ///  The Atari 800XL (1983): as the 600XL, with 64 KB.
    /// </summary>
    Atari800XL,

    /// <summary>
    ///  The Atari 65XE (1985): an 800XL in a new case.
    /// </summary>
    Atari65XE,

    /// <summary>
    ///  The Atari 130XE (1985): 128 KB, the second 64 KB in four banks at <c>$4000-$7FFF</c>, for the CPU and ANTIC
    ///  separately.
    /// </summary>
    Atari130XE
}
