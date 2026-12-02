// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  One of the VIC-II's eight sprites as the chip keeps it: its counters into its 63 bytes, its Y expansion flip-flop,
///  its pointer, the three bytes it last fetched, and its sequencer's shift register, dot and X. Its DMA, display and
///  sequencer switches are the chip's, a bit for each sprite.
/// </summary>
internal sealed class VicIISprite
{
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
    public int Fetched { get; set; }

    /// <summary>
    ///  Gets or sets the shift register, which takes <see cref="Fetched"/> in the sprite's s-access cycle and shifts
    ///  left as its dots go out, the next in bit 23.
    /// </summary>
    public int Data { get; set; }

    /// <summary>
    ///  Gets or sets the dot going out: 0 none, 1 multicolour 0, 2 the sprite's colour, 3 multicolour 1.
    /// </summary>
    public int Pixel { get; set; }

    /// <summary>
    ///  Gets or sets the X the sequencer compares, its registers' X as at the end of the last cycle.
    /// </summary>
    public int X { get; set; }
}
