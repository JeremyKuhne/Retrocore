// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  What an address reaches on a Spectrum.
/// </summary>
public enum SpectrumMemoryArea
{
    /// <summary>
    ///  The ROM, at <c>$0000</c>-<c>$3FFF</c>: a 128's first, with its menu and editor.
    /// </summary>
    Rom,

    /// <summary>
    ///  The RAM: a 128's pages 5, 2 and 0 where a 48K program has them.
    /// </summary>
    Ram,

    /// <summary>
    ///  Nothing: from <c>$8000</c> on a 16K machine.
    /// </summary>
    Empty,

    /// <summary>
    ///  A cartridge in the ZX Interface 2, in place of the ROM.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  A 128's second ROM, with 48K BASIC, or a +2A's or +3's, with the rest of +3 BASIC, at <c>$0000</c>-<c>$3FFF</c>.
    /// </summary>
    Rom1,

    /// <summary>
    ///  Page 1 of RAM: a 128's at <c>$C000</c>, or a +2A's or +3's there or where port <c>$1FFD</c> puts it.
    /// </summary>
    Page1,

    /// <summary>
    ///  A 128's page 2 at <c>$C000</c>, which is also at <c>$8000</c>.
    /// </summary>
    Page2,

    /// <summary>
    ///  Page 3, likewise.
    /// </summary>
    Page3,

    /// <summary>
    ///  Page 4, likewise.
    /// </summary>
    Page4,

    /// <summary>
    ///  A 128's page 5 at <c>$C000</c>, which is also at <c>$4000</c>.
    /// </summary>
    Page5,

    /// <summary>
    ///  Page 6, likewise.
    /// </summary>
    Page6,

    /// <summary>
    ///  Page 7, likewise, which holds the second screen.
    /// </summary>
    Page7,

    /// <summary>
    ///  A +2A's or +3's page 0 at <c>$0000</c>.
    /// </summary>
    Page0,

    /// <summary>
    ///  A +2A's or +3's third ROM, with +3DOS, at <c>$0000</c>-<c>$3FFF</c>.
    /// </summary>
    Rom2,

    /// <summary>
    ///  A +2A's or +3's fourth ROM, with 48K BASIC, at <c>$0000</c>-<c>$3FFF</c>.
    /// </summary>
    Rom3,

    /// <summary>
    ///  The ZX Interface 1's 8K ROM in place of the Spectrum's, at <c>$0000</c>-<c>$1FFF</c> and again at
    ///  <c>$2000</c>-<c>$3FFF</c>.
    /// </summary>
    Interface1
}
