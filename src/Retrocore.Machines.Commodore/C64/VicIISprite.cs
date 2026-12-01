// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  One of the VIC-II's eight sprites as the chip keeps it: its DMA and display switches, its counters into its 63
///  bytes, its Y expansion flip-flop, and the three bytes it last fetched.
/// </summary>
internal sealed class VicIISprite
{
    /// <summary>
    ///  Gets or sets whether the sprite's data is being fetched, from the line its Y matches until MCBASE reaches 63.
    /// </summary>
    public bool Dma { get; set; }

    /// <summary>
    ///  Gets or sets whether the sprite is shown on the next line.
    /// </summary>
    public bool Display { get; set; }

    /// <summary>
    ///  Gets or sets the Y expansion flip-flop: while it is clear, MCBASE does not advance, so a line repeats.
    /// </summary>
    public bool Expansion { get; set; } = true;

    /// <summary>
    ///  Gets or sets MC, the count of the byte the next s-access reads.
    /// </summary>
    public int Counter { get; set; }

    /// <summary>
    ///  Gets or sets MCBASE, the count of the line's first byte.
    /// </summary>
    public int CounterBase { get; set; }

    /// <summary>
    ///  Gets or sets the pointer the last p-access read: the sprite's data is at 64 times it.
    /// </summary>
    public int Pointer { get; set; }

    /// <summary>
    ///  Gets or sets the 24 dots the s-accesses read, the first in bit 23.
    /// </summary>
    public int Data { get; set; }
}
