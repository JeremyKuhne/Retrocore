// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Atari;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk of MyDOS, whose files can be changed, and which can have directories.
/// </summary>
/// <param name="files">The files, which are in the order of <paramref name="entries"/>.</param>
/// <param name="entries">The files as the directories have them.</param>
/// <param name="read">Reads the disk again, to look at or to change.</param>
/// <param name="save">Makes the image of the disk from the changed one.</param>
internal sealed class MyDosFiles(
    FlatVolume files,
    IReadOnlyList<AtariDosFile> entries,
    Func<AtariDosDisk> read,
    Func<AtariDisk, byte[]> save) : AtariFiles(files, entries, read, save), IDirectoryVolume
{
    /// <inheritdoc/>
    public byte[] MakeDirectory(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        path = path.Trim('/');
        if (Files.Find(path) is >= 0 and int taken) { throw Taken(taken); }
        (AtariDosFile? parent, string name) = Place(path);
        byte[] encoded = AtariDosDisk.EncodeName(name);
        return Changed(disk => disk.MakeDirectory(encoded, parent));
    }
}
