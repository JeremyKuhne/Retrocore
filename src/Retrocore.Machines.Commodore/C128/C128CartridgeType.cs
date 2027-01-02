// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The kinds of 128 cartridge the machine runs, numbered as VICE's <c>.crt</c> format numbers their hardware in a file
///  signed for the 128.
/// </summary>
internal enum C128CartridgeType : ushort
{
    /// <summary>
    ///  ROM and nothing else, at <c>$8000-$BFFF</c> (ROML), <c>$C000-$FFFF</c> (ROMH) or both.
    /// </summary>
    Normal = 0,

    /// <summary>
    ///  Warp Speed 128: 16K at <c>$8000</c>, whose <c>$9E00-$9FFF</c> is also at I/O 1 and I/O 2.
    /// </summary>
    WarpSpeed = 1,

    /// <summary>
    ///  Partner 128: 16K at <c>$8000</c> and 8K of RAM seen 128 bytes at a time at <c>$DE00-$DE7F</c>, the 128 a write
    ///  to <c>$DE80</c> chooses; <c>$DE80-$DEFF</c> reads the ROM's <c>$9E80-$9EFF</c>.
    /// </summary>
    Partner = 2,

    /// <summary>
    ///  Magic Desk 128: up to 64 banks of 16K at <c>$8000</c>, chosen by the low six bits of a write to <c>$DE00</c>.
    /// </summary>
    MagicDesk = 4
}
