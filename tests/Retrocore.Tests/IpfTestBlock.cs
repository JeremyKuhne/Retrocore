// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A block of an IPF image that a test makes: its data elements, the length of the gap after it and the lists that fill
///  that, which without others are 30 bytes of <c>$4E</c> from its start and 12 zeros from its end, as an ST's gap has.
/// </summary>
/// <param name="Elements">The elements' kinds and samples. One of random bits has a sample of its length alone.</param>
/// <param name="GapCells">The gap's cells, two for each bit.</param>
internal sealed record IpfTestBlock((int Kind, byte[] Sample)[] Elements, uint GapCells)
{
    /// <summary>
    ///  Gets the list that fills the gap from its start, or nothing for a block without one.
    /// </summary>
    public byte[] Forward { get; init; } = [0x21, 240, 0x22, 8, 0x4E, 0];

    /// <summary>
    ///  Gets the list that fills the gap from its end, or nothing for a block without one.
    /// </summary>
    public byte[] Backward { get; init; } = [0x21, 96, 0x22, 8, 0, 0];

    /// <summary>
    ///  Gets the byte that fills a gap without a list.
    /// </summary>
    public byte Usual { get; init; }

    /// <summary>
    ///  Gets the cells of the block's data. Sync and raw elements are of cells, and the others of bits.
    /// </summary>
    public uint DataCells => (uint)Elements.Sum(element => element.Sample.Length * (element.Kind is 1 or 4 ? 8 : 16));

    /// <summary>
    ///  Writes the data elements' list.
    /// </summary>
    /// <returns>Its bytes.</returns>
    public byte[] Stream()
    {
        List<byte> stream = [];
        foreach ((int kind, byte[] sample) in Elements)
        {
            stream.AddRange([(byte)(0x40 | kind), (byte)(sample.Length >> 8), (byte)sample.Length]);
            if (kind != 5) { stream.AddRange(sample); }
        }

        return [.. stream, 0];
    }
}
