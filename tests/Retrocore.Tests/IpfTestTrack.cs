// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A track of an IPF image that a test makes.
/// </summary>
/// <param name="Cylinder">The cylinder.</param>
/// <param name="Side">The side.</param>
/// <param name="Content">The blocks.</param>
internal sealed record IpfTestTrack(int Cylinder, int Side, IReadOnlyList<IpfTestBlock> Content)
{
    /// <summary>
    ///  Gets where the first block starts, in cells from the index pulse.
    /// </summary>
    public uint Start { get; init; } = 5000;

    /// <summary>
    ///  Gets the kind of speed the track was recorded at.
    /// </summary>
    public uint Density { get; init; } = 2;

    /// <summary>
    ///  Gets the bytes that the image has for the blocks, or null for their own.
    /// </summary>
    public byte[]? Raw { get; init; }

    /// <summary>
    ///  Writes the blocks' descriptors and then their lists.
    /// </summary>
    /// <param name="encoder">The kind of encoder that the image says made it.</param>
    /// <returns>The bytes.</returns>
    public byte[] Blocks(uint encoder)
    {
        List<byte> descriptors = [];
        List<byte> area = [];
        foreach (IpfTestBlock block in Content)
        {
            uint gap = (uint)((Content.Count * 32) + area.Count);
            uint flags = (block.Forward.Length > 0 ? 1u : 0) | (block.Backward.Length > 0 ? 2u : 0);
            area.AddRange([.. block.Forward, .. block.Backward]);
            uint data = (uint)((Content.Count * 32) + area.Count);
            area.AddRange(block.Stream());
            uint[] fields = [block.DataCells, block.GapCells, encoder == 2 ? gap : 0, 1, 1, flags, block.Usual, data];
            descriptors.AddRange(IpfFormatTests.Words(fields));
        }

        return [.. descriptors, .. area];
    }
}
