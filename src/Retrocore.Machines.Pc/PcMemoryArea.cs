// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What backs an address of the IBM PC or PC XT.
/// </summary>
public enum PcMemoryArea
{
    /// <summary>
    ///  Nothing: reads float high.
    /// </summary>
    Empty,

    /// <summary>
    ///  RAM, on the system board or on expansion cards.
    /// </summary>
    Ram,

    /// <summary>
    ///  The BIOS and Cassette BASIC, on the system board.
    /// </summary>
    Rom,

    /// <summary>
    ///  The display adapter's memory.
    /// </summary>
    Video,

    /// <summary>
    ///  An adapter's own ROM.
    /// </summary>
    AdapterRom
}
