// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  Parity selection for the Sol's serial port (<c>S4-5</c> parity inhibit <c>PI</c> and <c>S4-1</c> even parity
///  enable <c>EPE</c>; <em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §7.5.8 &amp; §7.5.10,
///  pp. VII-14..15).
/// </summary>
public enum SolSerialParity
{
    /// <summary>
    ///  No parity bit is transmitted or checked (<c>PI</c> high, <c>S4-5</c> open).
    /// </summary>
    None = 0,

    /// <summary>
    ///  Even parity bit is transmitted and checked (<c>PI</c> low, <c>EPE</c> high).
    /// </summary>
    Even = 1,

    /// <summary>
    ///  Odd parity bit is transmitted and checked (<c>PI</c> low, <c>EPE</c> low).
    /// </summary>
    Odd = 2,
}
