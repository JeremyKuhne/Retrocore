// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

// Changes to the files of a disk that has some, and the sectors that each has.
public sealed partial class CbmDosDisk
{
    /// <summary>
    ///  Gets a sector's place in a D64 image.
    /// </summary>
    /// <param name="track">The track, 1-35.</param>
    /// <param name="sector">The sector.</param>
    /// <returns>Its place, from 0.</returns>
    internal static int IndexOf(int track, int sector) => GcrLayout.FirstSector(track) + sector;

    /// <summary>
    ///  Encodes a file's name, as the DOS stores it without its padding.
    /// </summary>
    /// <param name="name">
    ///  The name. A character past <c>$A0</c> is the shifted one with its code, as <see cref="Files"/> gives them.
    /// </param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="ArgumentException">It is empty, too long, or has a character that the DOS reserves.</exception>
    internal static byte[] EncodeName(string name) => Petscii(name, nameof(name), 1, MaximumNameLength, shifted: true);

    /// <summary>
    ///  Gets whether a character can be in a file's name, wherever it is in it.
    /// </summary>
    /// <param name="character">The character, a letter in capitals.</param>
    /// <returns>Whether it can.</returns>
    internal static bool IsNameCharacter(char character) =>
        character is (>= ' ' and <= '_' and not ('"' or ',' or ':' or '*' or '?' or '=')) or (> (char)Padding and <= (char)0xFF);

    /// <summary>
    ///  Gets the sectors of the disk's header, which has its table of what is free, and of its directory.
    /// </summary>
    internal IReadOnlySet<int> DirectorySectors =>
        new HashSet<int>(
        [
            .. _layout.SystemSectors(_sectors),
            .. Entries().Select(entry => Index(entry.Track, entry.Sector))
        ]);

    /// <summary>
    ///  Gets whether the table of what is free says that a sector is.
    /// </summary>
    /// <param name="track">The track, from 1 to <see cref="Tracks"/>.</param>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether it does.</returns>
    internal bool SaysFree(int track, int sector) => IsFree(track, sector);

    /// <summary>
    ///  Finds the sectors that a file has: its blocks, and a relative file's side sectors.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>
    ///  The sectors' places, as far as they can be followed, and whether that is all of them. A line of the directory
    ///  that is no file has none.
    /// </returns>
    internal (IReadOnlyList<int> Sectors, bool IsWhole) SectorsOf(CbmDosFile file)
    {
        if (file.IsLine) { return ([], true); }
        List<int> sectors = [];
        if (file.IsPartition)
        {
            // A partition is a run of sectors, whatever is in them.
            for (int track = file.Track, sector = file.Sector; sectors.Count < file.Blocks; sector++)
            {
                if (IsSector(track, 0) && sector == _layout.SectorsOn(track)) { (track, sector) = (track + 1, 0); }
                if (!IsSector(track, sector)) { return (sectors, false); }
                sectors.Add(Index(track, sector));
            }

            return (sectors, true);
        }

        bool whole = Follow(file.Track, file.Sector, sectors);

        // The DOS frees what these lead to with the file, whatever its type.
        if (file.Side.Track != 0) { whole &= FollowSides(file.Side.Track, file.Side.Sector, sectors); }
        return (sectors, whole);
    }

    /// <summary>
    ///  Writes a file, over another's entry or in a free one.
    /// </summary>
    /// <param name="name">
    ///  Its name, as <see cref="EncodeName"/> gives it. A file that is replaced keeps its own.
    /// </param>
    /// <param name="type">Its type.</param>
    /// <param name="locked">Whether to lock it.</param>
    /// <param name="data">Its bytes, at least one.</param>
    /// <param name="there">The file it replaces, or null.</param>
    /// <param name="isBad">Whether a sector did not read, so that none of the file goes there.</param>
    /// <exception cref="IOException">The disk or its directory is full. The disk is then not one to keep.</exception>
    internal void Write(byte[] name, CbmDosFileType type, bool locked, ReadOnlySpan<byte> data, CbmDosFile? there, Func<int, bool> isBad)
    {
        if (there is not null) { Free(there); }
        bool[] blocked = Others(there);
        for (int index = 0; index < blocked.Length; index++) { blocked[index] |= isBad(index); }
        Store(name, (byte)(Closed | (locked ? Locked : 0) | (int)type), data, there, blocked);
    }

    /// <summary>
    ///  Deletes a file as the DOS's <c>S</c> command does: only its entry's type is cleared, and its sectors are free. One
    ///  that was never closed is only cleared, as its sectors may be another's. DOS 1 clears where the file starts too, which
    ///  is kept here, so that it can come back.
    /// </summary>
    /// <param name="file">The file.</param>
    internal void Delete(CbmDosFile file)
    {
        Free(file);
        EntryAt(file.Place)[2] = 0;
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="place">Its entry's <see cref="CbmDosFile.Place"/>.</param>
    /// <param name="name">Its new name, as <see cref="EncodeName"/> gives it.</param>
    internal void Rename(int place, ReadOnlySpan<byte> name)
    {
        Span<byte> stored = EntryAt(place).Slice(5, MaximumNameLength);
        stored.Fill(Padding);
        name.CopyTo(stored);
    }

    /// <summary>
    ///  Locks or unlocks a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="locked">Whether to lock it.</param>
    internal void SetLocked(CbmDosFile file, bool locked)
    {
        ref byte type = ref EntryAt(file.Place)[2];
        type = (byte)(locked ? type | Locked : type & ~Locked);
    }

    /// <summary>
    ///  Says in the table of what is free that a sector is, or is not.
    /// </summary>
    /// <param name="index">The sector's place.</param>
    /// <param name="free">Whether it is free.</param>
    internal void Mark(int index, bool free)
    {
        (int track, int sector) = _layout.At(index);
        SetFree(track, sector, free);
    }

    /// <summary>
    ///  Finds the entries of deleted files, which have all but their files' types.
    /// </summary>
    /// <returns>
    ///  Each as the file it was. Its type is <see cref="CbmDosFileType.Relative"/> when it has a relative file's side
    ///  sectors and record length, and otherwise <see cref="CbmDosFileType.Deleted"/>, as it is not known.
    /// </returns>
    internal IReadOnlyList<CbmDosFile> DeletedEntries()
    {
        List<CbmDosFile> deleted = [];
        foreach ((int track, int sector, int index) in Entries())
        {
            ReadOnlySpan<byte> entry = Entry(track, sector, index);
            if (entry[2] != 0 || entry[3] == 0 || entry[5] is 0 or Padding) { continue; }
            deleted.Add(new(
                Text(entry.Slice(5, MaximumNameLength)),
                _layout.HasRelative && entry[0x15] != 0 && entry[0x17] != 0 ? CbmDosFileType.Relative : CbmDosFileType.Deleted,
                IsClosed: false,
                entry[3],
                entry[4],
                entry[0x1E] | (entry[0x1F] << 8))
            {
                Place = (sector * EntriesPerSector) + index,
                Side = _layout.HasRelative ? (entry[0x15], entry[0x16]) : default,
                RecordLength = _layout.HasRelative ? entry[0x17] : (byte)0
            });
        }

        return deleted;
    }

    /// <summary>
    ///  Recovers a deleted file.
    /// </summary>
    /// <param name="file">The file, as <see cref="DeletedEntries"/> gives it.</param>
    /// <param name="type">The type to give it.</param>
    internal void Recover(CbmDosFile file, CbmDosFileType type)
    {
        EntryAt(file.Place)[2] = (byte)(Closed | (int)type);
        foreach (int index in SectorsOf(file).Sectors) { Mark(index, free: false); }
    }

    // Follows a relative file's side sectors, which are a chain. Large files on an 8250 and a 1581 have groups of up to six,
    // each a chain of its own, and a sector that lists where these start: $FE in its byte 2, and the starts from byte 3.
    private bool FollowSides(int track, int sector, List<int> sectors)
    {
        if (!_layout.HasSideGroups || !IsSector(track, sector) || Sector(track, sector)[2] != SuperSideSector)
        {
            return Follow(track, sector, sectors);
        }

        int super = Index(track, sector);
        if (sectors.Contains(super)) { return false; }
        sectors.Add(super);
        bool whole = true;
        for (int at = 3; at + 1 < GcrLayout.SectorSize && Sector(track, sector)[at] != 0; at += 2)
        {
            whole &= Follow(Sector(track, sector)[at], Sector(track, sector)[at + 1], sectors);
        }

        return whole;
    }

    // Follows a chain, adding its sectors, and says whether it ends as one does.
    private bool Follow(int track, int sector, List<int> sectors)
    {
        while (IsSector(track, sector))
        {
            int index = Index(track, sector);
            if (sectors.Contains(index)) { return false; }
            sectors.Add(index);
            ReadOnlySpan<byte> block = Sector(track, sector);
            if (block[0] == 0) { return true; }
            (track, sector) = (block[0], block[1]);
        }

        return false;
    }

    // Frees a closed file's sectors, but for any that another file or the directory has.
    private void Free(CbmDosFile file)
    {
        if (!file.IsClosed) { return; }
        bool[] others = Others(file);
        foreach (int index in SectorsOf(file).Sectors)
        {
            if (!others[index]) { Mark(index, free: true); }
        }
    }

    // The sectors that the directory and the files but one have.
    private bool[] Others(CbmDosFile? file)
    {
        bool[] others = new bool[_layout.Sectors];
        foreach (int index in DirectorySectors) { others[index] = true; }
        foreach (CbmDosFile other in Files)
        {
            if (other.Place == file?.Place) { continue; }
            foreach (int index in SectorsOf(other).Sectors) { others[index] = true; }
        }

        return others;
    }

    // Writes a file's blocks in sectors that are free and not blocked, and its entry.
    private void Store(ReadOnlySpan<byte> name, byte type, ReadOnlySpan<byte> data, CbmDosFile? there, ReadOnlySpan<bool> blocked)
    {
        int place = there?.Place
            ?? (FreeEntry(blocked) is { } free
                ? (free.Sector * EntriesPerSector) + free.Index
                : throw new IOException("The disk's directory is full."));

        int blocks = (data.Length + BlockData - 1) / BlockData;
        List<(int Track, int Sector)> chain = [];
        while (chain.Count < blocks)
        {
            if (Allocate(chain.Count == 0 ? null : chain[^1], blocked) is not { } next)
            {
                throw new IOException($"The disk is full: {Text(name)} needs {blocks} blocks, and {chain.Count} are free.");
            }

            chain.Add(next);
        }

        for (int i = 0; i < blocks; i++)
        {
            Span<byte> block = Sector(chain[i].Track, chain[i].Sector);
            block.Clear();
            ReadOnlySpan<byte> part = data[(i * BlockData)..Math.Min(data.Length, (i + 1) * BlockData)];
            part.CopyTo(block[2..]);
            (block[0], block[1]) = i + 1 < blocks
                ? ((byte)chain[i + 1].Track, (byte)chain[i + 1].Sector)
                : ((byte)0, (byte)(part.Length + 1));
        }

        Span<byte> entry = EntryAt(place);
        entry[2] = type;
        entry[3] = (byte)chain[0].Track;
        entry[4] = (byte)chain[0].Sector;
        entry[0x15..].Clear();
        entry[0x1E] = (byte)blocks;
        entry[0x1F] = (byte)(blocks >> 8);
        if (there is null) { Rename(place, name); }
    }

    private Span<byte> EntryAt(int place) =>
        Sector(_layout.DirectoryTrack, place / EntriesPerSector).Slice(place % EntriesPerSector * EntrySize, EntrySize);
}
