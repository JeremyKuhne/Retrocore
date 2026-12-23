// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Acorn;

// Changes to an entry by its place, as a damaged catalogue can have two of one name.
public sealed partial class AcornDfsDisk
{
    // Where the entries' names start in sector 0, eight bytes each, the last the directory's and the lock.
    private const int Names = 8;

    /// <summary>
    ///  Deletes a file, as <see cref="Remove"/> does, though it is locked.
    /// </summary>
    /// <param name="index">Its place in <see cref="Entries"/>.</param>
    internal void RemoveAt(int index)
    {
        DeleteEntry(index);
        WriteCatalogue();
    }

    /// <summary>
    ///  Renames a file, as <c>*RENAME</c> does.
    /// </summary>
    /// <param name="index">Its place in <see cref="Entries"/>.</param>
    /// <param name="directory">Its new directory.</param>
    /// <param name="name">Its new name.</param>
    internal void RenameAt(int index, char directory, string name)
    {
        AcornDfsFile file = _entries[index].File with
        {
            Directory = directory,
            Name = name
        };

        file.Validate();
        _entries[index] = _entries[index] with { File = file };
        WriteName(index, file);
        WriteCatalogue();
    }

    /// <summary>
    ///  Locks or unlocks a file, as <c>*ACCESS</c> does.
    /// </summary>
    /// <param name="index">Its place in <see cref="Entries"/>.</param>
    /// <param name="locked">Whether it is locked.</param>
    internal void SetLockedAt(int index, bool locked)
    {
        AcornDfsFile file = _entries[index].File with { Locked = locked };
        _entries[index] = _entries[index] with { File = file };
        ref byte directory = ref _image[Names + (index * 8) + 7];
        directory = (byte)(locked ? directory | 0x80 : directory & 0x7F);
        WriteCatalogue();
    }

    private void WriteName(int index, AcornDfsFile file)
    {
        Span<byte> entry = _image.AsSpan(Names + (index * 8), 8);
        for (int at = 0; at < AcornDfsFile.MaximumNameLength; at++)
        {
            entry[at] = at < file.Name.Length ? (byte)file.Name[at] : (byte)' ';
        }

        entry[^1] = (byte)(file.Directory | (file.Locked ? 0x80 : 0));
    }
}
