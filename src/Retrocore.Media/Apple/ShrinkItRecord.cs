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
    ///  Gets the character between the parts of a file's path.
    /// </summary>
    internal char Separator { get; init; }

    /// <summary>
    ///  Gets what may be done with the file, as ProDOS's access bits.
    /// </summary>
    internal uint Access { get; init; }

    /// <summary>
    ///  Gets the file's ProDOS type.
    /// </summary>
    internal uint FileType { get; init; }

    /// <summary>
    ///  Gets the file's auxiliary type.
    /// </summary>
    internal uint AuxiliaryType { get; init; }

    /// <summary>
    ///  Gets when the file was made, or null when it is not known.
    /// </summary>
    internal DateTime? Created { get; init; }

    /// <summary>
    ///  Gets when the file was last changed, or null when it is not known.
    /// </summary>
    internal DateTime? Modified { get; init; }

    /// <summary>
    ///  Gets the parts of the record, in its order.
    /// </summary>
    internal IReadOnlyList<ShrinkItThread> Threads { get; }

    /// <summary>
    ///  Gets the disk's blocks, or null for a file.
    /// </summary>
    internal ShrinkItThread? Disk { get; }

    /// <summary>
    ///  Gets the file's data fork, or null when it has none.
    /// </summary>
    internal ShrinkItThread? Data => Fork(ShrinkItThread.DataForkKind);

    /// <summary>
    ///  Gets the file's resource fork, or null when it has none.
    /// </summary>
    internal ShrinkItThread? Resources => Fork(ShrinkItThread.ResourceForkKind);

    /// <summary>
    ///  Gets whether it is a directory: it has the instruction to make one, and no contents.
    /// </summary>
    internal bool IsDirectory => Threads.Any(thread => thread.Class == ShrinkItThreadClass.Control && thread.Kind == 0)
        && Threads.All(thread => thread.Class != ShrinkItThreadClass.Data);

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

    private ShrinkItThread? Fork(int kind) => Threads.FirstOrDefault(thread => thread.Class == ShrinkItThreadClass.Data && thread.Kind == kind);
}
