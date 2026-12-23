// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The board a <see cref="Ti99Cartridge"/> is on: what it has at <c>&gt;6000</c>-<c>&gt;7FFF</c> besides its GROMs,
///  and how a program selects its banks.
/// </summary>
public enum Ti99CartridgeBoard
{
    /// <summary>
    ///  One ROM of up to 8 KB.
    /// </summary>
    Standard,

    /// <summary>
    ///  Two 8 KB banks of ROM, selected by a write to <c>&gt;6000</c> or <c>&gt;6002</c>, as Extended BASIC's.
    /// </summary>
    Paged,

    /// <summary>
    ///  Mini Memory's: 4 KB of ROM and 4 KB of battery-backed RAM.
    /// </summary>
    MiniMemory,

    /// <summary>
    ///  DataBioTics' SUPER SPACE II: 32 KB of battery-backed RAM in four 8 KB banks, selected on the CRU.
    /// </summary>
    SuperSpace,

    /// <summary>
    ///  Milton Bradley's MBX cartridges': 4 KB of ROM that stays, up to four 4 KB banks of the ROM above it, and 1 KB
    ///  of RAM.
    /// </summary>
    Mbx,

    /// <summary>
    ///  Up to 16 banks of 8 KB of ROM, selected through a 74LS379's inverted outputs.
    /// </summary>
    Paged379,

    /// <summary>
    ///  Up to 64 banks of 8 KB of ROM, selected through a 74LS378.
    /// </summary>
    Paged378,

    /// <summary>
    ///  Up to 256 banks of 8 KB of ROM, selected through a 74LS377.
    /// </summary>
    Paged377,

    /// <summary>
    ///  Up to eight banks of 8 KB of ROM, selected on the CRU, as DataBioTics' larger cartridges.
    /// </summary>
    PagedCru
}
