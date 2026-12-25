// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A Macintosh disk whose blocks are one volume, without partitions.
/// </summary>
internal static class MacDisk
{
    /// <summary>
    ///  Reads a disk's volume.
    /// </summary>
    /// <param name="blocks">The disk's blocks.</param>
    /// <param name="notes">Gets why a volume that is there didn't open.</param>
    /// <param name="container">Makes the image that a change gives of the disk's changed blocks.</param>
    /// <param name="tags">The blocks' tags, 12 bytes for each, or nothing.</param>
    /// <returns>The volume, or nothing when it doesn't open, or null when the blocks don't start with one.</returns>
    public static List<IMediaVolume>? Read(
        byte[] blocks,
        List<string> notes,
        Func<byte[], byte[]> container,
        ReadOnlyMemory<byte> tags = default)
    {
        bool isTree = HfsVolume.IsVolume(blocks);
        if (!isTree && !MfsVolume.IsVolume(blocks)) { return null; }
        try
        {
            return [isTree ? HfsVolume.Read(blocks, container, tags: tags) : MfsVolume.Read(blocks, container, tags: tags)];
        }
        catch (InvalidDataException exception)
        {
            notes.Add($"The Macintosh volume does not open: {exception.Message}");
            return [];
        }
    }
}
