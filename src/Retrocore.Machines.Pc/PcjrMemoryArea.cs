// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What backs an address of the PCjr.
/// </summary>
public enum PcjrMemoryArea
{
    /// <summary>
    ///  Nothing: reads float high.
    /// </summary>
    Empty,

    /// <summary>
    ///  RAM, all of which the video shares.
    /// </summary>
    Ram,

    /// <summary>
    ///  The window at <c>B8000h</c> on 16K of the RAM.
    /// </summary>
    VideoWindow,

    /// <summary>
    ///  A cartridge's ROM.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  The BIOS and Cassette BASIC, on the system board.
    /// </summary>
    Rom
}
