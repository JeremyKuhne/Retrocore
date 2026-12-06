// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Osi;

/// <summary>
///  What answers an address on the Model 400.
/// </summary>
public enum Osi400MemoryArea
{
    /// <summary>
    ///  Nothing, an empty PROM socket included: a read sees the data bus's pull-ups.
    /// </summary>
    None,

    /// <summary>
    ///  The 1 KB of 2102 RAM, at <c>$0000-$03FF</c> and its mirrors through <c>$EFFF</c>.
    /// </summary>
    Ram,

    /// <summary>
    ///  The 6850 ACIA for the terminal, at <c>$FC00-$FCFF</c>.
    /// </summary>
    Acia,

    /// <summary>
    ///  The optional PIA, at <c>$FD00-$FDFF</c>.
    /// </summary>
    Pia,

    /// <summary>
    ///  The PROM at <c>$FE00</c>, which answers <c>$FF00</c> too without a second.
    /// </summary>
    Prom,

    /// <summary>
    ///  The second PROM, at <c>$FF00</c>.
    /// </summary>
    SecondProm
}
