// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Cpc;

/// <summary>
///  What an address reaches on a CPC.
/// </summary>
public enum CpcMemoryArea
{
    /// <summary>
    ///  The RAM, a 6128's first 64K in its usual place.
    /// </summary>
    Ram,

    /// <summary>
    ///  The lower ROM, the firmware, at <c>$0000</c>-<c>$3FFF</c>.
    /// </summary>
    Firmware,

    /// <summary>
    ///  The upper ROM, BASIC, at <c>$C000</c>-<c>$FFFF</c>.
    /// </summary>
    Basic,

    /// <summary>
    ///  The disk interface's ROM, with AMSDOS, at <c>$C000</c>-<c>$FFFF</c>.
    /// </summary>
    DiskRom,

    /// <summary>
    ///  A 6128's block 3 of RAM at <c>$4000</c>.
    /// </summary>
    Block3,

    /// <summary>
    ///  A 6128's block 4 of RAM, the first of its second 64K.
    /// </summary>
    Block4,

    /// <summary>
    ///  Its block 5.
    /// </summary>
    Block5,

    /// <summary>
    ///  Its block 6.
    /// </summary>
    Block6,

    /// <summary>
    ///  Its block 7.
    /// </summary>
    Block7
}
