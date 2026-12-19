// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The memory the 128's Z80 runs from, as its view reports areas. One area of its own keeps Z80 code's debug modules
///  apart from the 8502's at the same numbers, whatever the MMU maps for the Z80.
/// </summary>
internal enum C128Z80MemoryArea
{
    /// <summary>
    ///  No memory.
    /// </summary>
    None,

    /// <summary>
    ///  The Z80's 64K, as the MMU maps it, but for the BIOS ROM.
    /// </summary>
    Z80,

    /// <summary>
    ///  The BIOS ROM, which the Z80 reads at <c>$0000-$0FFF</c> of bank 0.
    /// </summary>
    Bios
}
