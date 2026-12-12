// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Supplies 512-byte blocks that each carry tag bytes too, as a ProFile's 532-byte blocks do: 512 of data and 20 the
///  Lisa's file system keeps its own records in.
/// </summary>
public interface ITaggedBlockDevice : IBlockDevice
{
    /// <summary>
    ///  Gets the tag bytes each block carries.
    /// </summary>
    int TagSize { get; }

    /// <summary>
    ///  Reads one block's tags.
    /// </summary>
    /// <param name="block">The zero-based block number.</param>
    /// <param name="destination">Exactly <see cref="TagSize"/> destination bytes.</param>
    void ReadTags(uint block, Span<byte> destination);

    /// <summary>
    ///  Writes one block's tags.
    /// </summary>
    /// <param name="block">The zero-based block number.</param>
    /// <param name="source">Exactly <see cref="TagSize"/> source bytes.</param>
    void WriteTags(uint block, ReadOnlySpan<byte> source);
}
