// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  What an address reaches on a Jupiter Ace.
/// </summary>
public enum JupiterAceMemoryArea
{
    /// <summary>
    ///  The ROM, <c>$0000</c> to <c>$1FFF</c>.
    /// </summary>
    Rom,

    /// <summary>
    ///  The 1K of the screen, the pad and the tapes' headers, at <c>$2000</c> and again at <c>$2400</c>.
    /// </summary>
    Screen,

    /// <summary>
    ///  The 1K of the characters' shapes, at <c>$2800</c> and again at <c>$2C00</c>, which can't be read back.
    /// </summary>
    Characters,

    /// <summary>
    ///  The RAM of the system's variables, the dictionary and the stacks: 1K at <c>$3000</c>, <c>$3400</c>,
    ///  <c>$3800</c> and <c>$3C00</c>.
    /// </summary>
    Ram,

    /// <summary>
    ///  A RAM pack, from <c>$4000</c>.
    /// </summary>
    RamPack,

    /// <summary>
    ///  Nothing.
    /// </summary>
    Empty
}
