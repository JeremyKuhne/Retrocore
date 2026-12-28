// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Zx81;

/// <summary>
///  The models of the ZX80 and ZX81.
/// </summary>
public enum Zx81Model
{
    /// <summary>
    ///  The ZX81 of 1981: 1K of RAM, 8K of ROM, and a ULA in place of the ZX80's logic chips.
    /// </summary>
    Zx81,

    /// <summary>
    ///  The ZX80 of 1980: 1K of RAM, 4K of ROM with integer BASIC, and no NMI, so no picture while a program runs.
    /// </summary>
    Zx80,

    /// <summary>
    ///  The Timex Sinclair 1000 of 1982: a ZX81 with 2K of RAM, for 60 Hz televisions.
    /// </summary>
    Ts1000,

    /// <summary>
    ///  The Timex Sinclair 1500 of 1983: a TS1000 with 16K of RAM and another keyboard and case.
    /// </summary>
    Ts1500
}
