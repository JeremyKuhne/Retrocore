// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A place for a hard disk whose image is its blocks alone.
/// </summary>
public interface IHardDiskSlot : IMediumSlot
{
    /// <summary>
    ///  Gets the disk's blocks, or null when there is none.
    /// </summary>
    MemoryBlockDevice? Disk { get; }

    /// <summary>
    ///  Connects a disk, in place of any there.
    /// </summary>
    /// <param name="disk">Its blocks.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image's format, such as <c>IMG</c>.</param>
    void Insert(MemoryBlockDevice disk, string label, string format);

    /// <summary>
    ///  Disconnects the disk.
    /// </summary>
    /// <returns>The disk, or null when there was none.</returns>
    MemoryBlockDevice? Eject();

    /// <summary>
    ///  Locks or unlocks the disk.
    /// </summary>
    /// <param name="writeProtected">Whether it is locked.</param>
    /// <exception cref="InvalidOperationException">There is no disk.</exception>
    void SetWriteProtected(bool writeProtected);
}
