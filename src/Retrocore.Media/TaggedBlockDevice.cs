// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Blocks with tags held in memory, such as a ProFile's: each block's 512 data bytes and its tag bytes, all zero to
///  start or read from an image.
/// </summary>
public sealed class TaggedBlockDevice : ITaggedBlockDevice
{
    private const int BlockSize = 512;

    private readonly byte[] _data;
    private readonly byte[] _tags;

    /// <summary>
    ///  Creates zeroed blocks.
    /// </summary>
    /// <param name="blockCount">The blocks, at least one.</param>
    /// <param name="tagSize">The tag bytes of each block, such as 20 for a ProFile.</param>
    /// <exception cref="ArgumentOutOfRangeException">There are no blocks, or the tag size is negative.</exception>
    /// <exception cref="OverflowException">The blocks don't fit in memory as one array.</exception>
    public TaggedBlockDevice(uint blockCount, int tagSize)
    {
        ArgumentOutOfRangeException.ThrowIfZero(blockCount);
        ArgumentOutOfRangeException.ThrowIfNegative(tagSize);
        _data = new byte[checked((int)blockCount * BlockSize)];
        _tags = new byte[checked((int)blockCount * tagSize)];
        BlockCount = blockCount;
        TagSize = tagSize;
    }

    /// <summary>
    ///  Creates blocks holding the given data and tags, not yet written (see <see cref="IsDirty"/>).
    /// </summary>
    /// <param name="data">Every block's 512 data bytes, in block order, copied.</param>
    /// <param name="tags">Every block's tag bytes, in block order, copied.</param>
    /// <param name="tagSize">The tag bytes of each block, such as 20 for a ProFile.</param>
    /// <exception cref="ArgumentException">
    ///  The data are not whole blocks, there are none, or the tags don't match the block count.
    /// </exception>
    /// <exception cref="ArgumentOutOfRangeException">The tag size is negative.</exception>
    /// <exception cref="OverflowException">The tag size is too large for the blocks' tags to fit in memory.</exception>
    public TaggedBlockDevice(ReadOnlySpan<byte> data, ReadOnlySpan<byte> tags, int tagSize)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(tagSize);
        if (data.IsEmpty || data.Length % BlockSize != 0)
        {
            throw new ArgumentException("The data must be one or more whole 512-byte blocks.", nameof(data));
        }

        int blocks = data.Length / BlockSize;
        if (tags.Length != checked(blocks * tagSize))
        {
            throw new ArgumentException($"There must be {tagSize} tag bytes for each block.", nameof(tags));
        }

        _data = data.ToArray();
        _tags = tags.ToArray();
        BlockCount = (uint)blocks;
        TagSize = tagSize;
    }

    /// <inheritdoc/>
    public uint BlockCount { get; }

    /// <inheritdoc/>
    public int TagSize { get; }

    /// <inheritdoc/>
    public bool IsReadOnly { get; set; }

    /// <summary>
    ///  Gets whether a block or its tags were written since the blocks were made.
    /// </summary>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    public void ReadBlock(uint block, Span<byte> destination)
    {
        Check(block, destination.Length, BlockSize);
        _data.AsSpan((int)block * BlockSize, BlockSize).CopyTo(destination);
    }

    /// <inheritdoc/>
    public void WriteBlock(uint block, ReadOnlySpan<byte> source)
    {
        Check(block, source.Length, BlockSize);
        CheckWritable();
        source.CopyTo(_data.AsSpan((int)block * BlockSize, BlockSize));
        IsDirty = true;
    }

    /// <inheritdoc/>
    public void ReadTags(uint block, Span<byte> destination)
    {
        Check(block, destination.Length, TagSize);
        _tags.AsSpan((int)block * TagSize, TagSize).CopyTo(destination);
    }

    /// <inheritdoc/>
    public void WriteTags(uint block, ReadOnlySpan<byte> source)
    {
        Check(block, source.Length, TagSize);
        CheckWritable();
        source.CopyTo(_tags.AsSpan((int)block * TagSize, TagSize));
        IsDirty = true;
    }

    private void Check(uint block, int length, int expected)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(block, BlockCount);
        if (length != expected)
        {
            throw new ArgumentException($"The buffer must contain exactly {expected} bytes.", nameof(length));
        }
    }

    private void CheckWritable()
    {
        if (IsReadOnly) { throw new InvalidOperationException("The block device is read-only."); }
    }
}
