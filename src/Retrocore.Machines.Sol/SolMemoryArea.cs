// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  The region answering an address in the Sol's 64 KB memory space (<em>Sol Systems Manual</em>, 730000, 4th printing,
///  Feb 1978, §8.3.3 p. VIII-12).
/// </summary>
public enum SolMemoryArea
{
    /// <summary>
    ///  Unpopulated address space; reads float high (<c>$FF</c>) via <c>74LS253</c> multiplexers <c>U65/U66/U78/U79</c>
    ///  (schematic <c>102002</c>, Sheet 1, p. X-14).
    /// </summary>
    None,

    /// <summary>
    ///  S-100 RAM below the onboard page (Sol-20 only, up to <c>$BFFF</c>).
    /// </summary>
    Ram,

    /// <summary>
    ///  Onboard personality module ROM (<c>$C000</c>–<c>$C7FF</c>, or overlaid at <c>$0000</c> during the post-reset
    ///  phantom boot fetches).
    /// </summary>
    PersonalityRom,

    /// <summary>
    ///  Onboard 1 KB system RAM (<c>$C800</c>–<c>$CBFF</c>).
    /// </summary>
    SystemRam,

    /// <summary>
    ///  Onboard 1 KB display RAM (<c>$CC00</c>–<c>$CFFF</c>).
    /// </summary>
    DisplayRam,

    /// <summary>
    ///  ROM provided by an S-100 expansion card.
    /// </summary>
    CardRom,

    /// <summary>
    ///  Memory-mapped I/O provided by an S-100 expansion card.
    /// </summary>
    CardIo,
}
