// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  The character generator ROM fitted in socket <c>U25</c> (<em>Sol Systems Manual</em>, 730000, 4th printing,
///  Feb 1978, Table 1-1 p. I-5 and Figures 8-5 and 8-6 pp. VIII-30..31).
/// </summary>
public enum SolCharacterSet
{
    /// <summary>
    ///  Motorola MCM6574 (primary): geometric symbols for control codes <c>$00</c>–<c>$1F</c> (Figure 8-5).
    /// </summary>
    Mcm6574,

    /// <summary>
    ///  Motorola MCM6575 (alternate): two-letter ASCII control mnemonics for <c>$00</c>–<c>$1F</c> (Figure 8-6).
    /// </summary>
    Mcm6575,
}
