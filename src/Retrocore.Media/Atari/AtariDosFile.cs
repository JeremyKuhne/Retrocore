// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Atari;

/// <summary>
///  An entry in the directory of an Atari DOS 2 disk.
/// </summary>
/// <param name="Place">
///  Its number, 0 to 63, which each sector of a file that is not <see cref="IsLong"/> has too.
/// </param>
/// <param name="Flags">Its flags.</param>
/// <param name="Name">Its name, with a period before its extension.</param>
/// <param name="Count">How many sectors the directory says that it has.</param>
/// <param name="Start">Its first sector.</param>
internal sealed record AtariDosFile(int Place, byte Flags, string Name, int Count, int Start)
{
    /// <summary>
    ///  The flag of a deleted file, whose entry a new one takes.
    /// </summary>
    internal const byte Deleted = 0x80;

    /// <summary>
    ///  The flag of a file that DOS 2.0 sees.
    /// </summary>
    internal const byte InUse = 0x40;

    /// <summary>
    ///  The flag of a locked file.
    /// </summary>
    internal const byte Locked = 0x20;

    /// <summary>
    ///  The flag of a file whose sectors each count their bytes, as DOS 1's do not.
    /// </summary>
    internal const byte Dos2 = 0x02;

    /// <summary>
    ///  The flag of a file that is being written. DOS 2.0 passes over such a file, so without <see cref="InUse"/> it is
    ///  how DOS 2.5 hides one from it that has a sector past 719.
    /// </summary>
    internal const byte Open = 0x01;

    /// <summary>
    ///  MyDOS's flag of a directory in the directory.
    /// </summary>
    internal const byte Directory = 0x10;

    /// <summary>
    ///  MyDOS's flag of a file whose sectors each have the next one's number in 16 bits, and not the file's own.
    /// </summary>
    internal const byte Long = 0x04;

    // What no DOS gives a file.
    private const byte Others = 0x08;

    /// <summary>
    ///  Gets the first sector of the directory that has the entry.
    /// </summary>
    internal int Home { get; init; } = AtariDosDisk.FirstDirectorySector;

    /// <summary>
    ///  Gets the path of the directory that has the entry, with a slash at its end, or an empty string for the disk's own.
    /// </summary>
    internal string Parent { get; init; } = "";

    /// <summary>
    ///  Gets the file's path.
    /// </summary>
    internal string Path => Parent + Name;

    /// <summary>
    ///  Gets a number that no other entry of the disk has, 0 to 63 in the disk's own directory.
    /// </summary>
    internal int Key => ((Home - AtariDosDisk.FirstDirectorySector) * AtariDosDisk.MaximumFiles) + Place;

    /// <summary>
    ///  Gets whether it is a directory of MyDOS's.
    /// </summary>
    internal bool IsDirectory => (Flags & Directory) != 0 && !IsLine;

    /// <summary>
    ///  Gets whether the file's sectors each have the next one's number in 16 bits, and not the file's own.
    /// </summary>
    internal bool IsLong => (Flags & Long) != 0;

    /// <summary>
    ///  Gets whether the file is locked.
    /// </summary>
    internal bool IsLocked => (Flags & Locked) != 0;

    /// <summary>
    ///  Gets whether the file was closed after it was written.
    /// </summary>
    internal bool IsClosed => (Flags & (InUse | Open)) != (InUse | Open);

    /// <summary>
    ///  Gets whether it is of a kind that neither Atari's DOSes nor MyDOS have.
    /// </summary>
    internal bool IsOther => (Flags & Others) != 0;

    /// <summary>
    ///  Gets whether it is only a line of the directory, as many disks have between their files: it has no sectors.
    /// </summary>
    internal bool IsLine => Start == 0 && Count == 0;
}
