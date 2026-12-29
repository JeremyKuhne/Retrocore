// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A file or a disk in a <see cref="ShrinkItArchive"/>.
/// </summary>
public sealed class ShrinkItRecord
{
    /// <summary>
    ///  Describes a record.
    /// </summary>
    /// <param name="name">Its name, or an empty string.</param>
    /// <param name="threads">Its parts, in order.</param>
    internal ShrinkItRecord(string name, IReadOnlyList<ShrinkItThread> threads)
    {
        Name = name;
        Threads = threads;
        Disk = threads.FirstOrDefault(thread => thread.Class == ShrinkItThreadClass.Data && thread.Kind == ShrinkItThread.DiskKind);
    }

    /// <summary>
    ///  Gets the file's path or the disk's volume name, or an empty string when it has none.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the parts of the record, in its order.
    /// </summary>
    internal IReadOnlyList<ShrinkItThread> Threads { get; }

    /// <summary>
    ///  Gets the disk's blocks, or null for a file.
    /// </summary>
    internal ShrinkItThread? Disk { get; }

    /// <summary>
    ///  Gets the length of the disk, or 0 for a file.
    /// </summary>
    public long DiskLength => Disk?.Length ?? 0;

    /// <summary>
    ///  Unpacks the disk.
    /// </summary>
    /// <returns>
    ///  Its blocks of 512 bytes in ProDOS's order, as a <c>.po</c> image has them, whatever system it is of.
    /// </returns>
    /// <exception cref="InvalidDataException">It is a file, or damaged.</exception>
    public byte[] ReadDisk()
    {
        if (Disk is null) { throw new InvalidDataException("The item is a file, not a disk."); }
        return Disk.Length != 0
            ? Disk.Read()
            : throw new InvalidDataException("Part of the ShrinkIt archive is damaged. The disk has no blocks.");
    }
}
