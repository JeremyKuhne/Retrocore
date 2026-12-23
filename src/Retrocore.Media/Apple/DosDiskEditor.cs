// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Changes the files on a copy of a DOS 3.2 or 3.3 disk.
/// </summary>
/// <remarks>
///  <para>
///   The changes are DOS's own (see <c>docs/Dos.md</c>). A deleted file's first track moves to the last byte of its name,
///   $FF takes its place, and its sectors are marked free in the VTOC, their contents left alone. A new file takes the
///   catalog's first unused or deleted entry.
///  </para>
///  <para>
///   Unlike DOS, a sector that some file's lists name is never taken for another file, though the VTOC says it is free,
///   and it is not freed while another file has it. A deleted file whose lists are damaged frees none.
///  </para>
///  <para>
///   A random-access text file written back has every sector up to its last, also those of zeros that it never had: DOS
///   ends a read at a sector left out, so only the file's own program could say which to leave.
///  </para>
/// </remarks>
internal sealed class DosDiskEditor
{
    private const int CatalogTrack = DosDisk.CatalogTrack;
    private const int SectorSize = DosDisk.SectorSize;
    private const int PairsPerList = DosDiskLayout.PairsPerList;
    private const int FirstPair = DosDiskLayout.FirstPair;
    private const int FreeMap = DosDiskLayout.FreeMap;
    private const byte DeletedMark = 0xFF;
    private const int NameStart = 3;
    private const int LastOfName = NameStart + DosFile.MaximumNameLength - 1;
    private const byte Space = 0xA0;

    private readonly int _sectorsPerTrack;
    private readonly IReadOnlyList<DosCatalogEntry> _files;

    /// <summary>
    ///  Copies a disk to change.
    /// </summary>
    /// <param name="disk">The disk's sectors, in DOS's order.</param>
    /// <param name="sectorsPerTrack">16 or 13.</param>
    /// <exception cref="InvalidDataException">The catalog is damaged.</exception>
    internal DosDiskEditor(byte[] disk, int sectorsPerTrack)
    {
        Disk = (byte[])disk.Clone();
        _sectorsPerTrack = sectorsPerTrack;
        _files = DosDisk.Catalog(Disk, sectorsPerTrack, out string? problem);
        if (problem is not null) { throw new InvalidDataException(problem); }
    }

    /// <summary>
    ///  Gets the disk's sectors, as changed.
    /// </summary>
    internal byte[] Disk { get; }

    /// <summary>
    ///  Writes a file.
    /// </summary>
    /// <param name="replaced">The place in the catalog of the file it replaces, whose name stays, or null.</param>
    /// <param name="file">The file, with its contents as DOS stores them.</param>
    /// <exception cref="ArgumentException">The name is too long, or a DOS command could not hold it.</exception>
    /// <exception cref="IOException">The disk or its catalog is full.</exception>
    internal void Write(int? replaced, DosFile file)
    {
        int place = replaced is { } old ? _files[old].Place : UnusedEntry();
        byte[] name = replaced is null
            ? DosDiskLayout.EncodeName(file.Name)
            : Disk.AsSpan(place + NameStart, DosFile.MaximumNameLength).ToArray();

        HashSet<int> used = Used(except: replaced);
        if (replaced is { } freed) { Free(_files[freed], used); }

        ReadOnlySpan<byte> contents = file.Contents.Span;
        int dataSectors = (contents.Length + SectorSize - 1) / SectorSize;
        int lists = Math.Max(1, (dataSectors + PairsPerList - 1) / PairsPerList);
        int total = lists + dataSectors;
        List<int> free = [.. FreeSectors(used).Take(total)];
        if (free.Count < total)
        {
            throw new IOException($"The disk is full: the file takes {total} sectors, and {free.Count} are free.");
        }

        for (int list = 0; list < lists; list++)
        {
            Span<byte> sector = Sector(free[list]);
            sector.Clear();
            if (list + 1 < lists) { PutPlace(sector[1..], free[list + 1]); }
            int offset = list * PairsPerList;
            sector[5] = (byte)offset;
            sector[6] = (byte)(offset >> 8);
        }

        for (int data = 0; data < dataSectors; data++)
        {
            int number = free[lists + data];
            Span<byte> sector = Sector(number);
            sector.Clear();
            Part(contents, data).CopyTo(sector);
            PutPlace(Sector(free[data / PairsPerList])[(FirstPair + ((data % PairsPerList) * 2))..], number);
        }

        foreach (int number in free) { Mark(number, isFree: false); }
        Span<byte> vtoc = Vtoc();
        int last = free[^1] / _sectorsPerTrack;
        vtoc[DosDiskLayout.LastTrack] = (byte)last;
        vtoc[DosDiskLayout.LastTrack + 1] = (byte)(last > CatalogTrack ? 1 : 0xFF);

        Span<byte> entry = Disk.AsSpan(place, DosDiskLayout.EntrySize);
        PutPlace(entry, free[0]);
        entry[2] = (byte)((byte)file.Type | (file.Locked ? 0x80 : 0));
        name.CopyTo(entry[NameStart..]);
        entry[33] = (byte)total;
        entry[34] = (byte)(total >> 8);
    }

    /// <summary>
    ///  Deletes a file.
    /// </summary>
    /// <param name="index">Its place in the catalog.</param>
    internal void Delete(int index)
    {
        DosCatalogEntry file = _files[index];
        Free(file, Used(except: index));
        Span<byte> entry = Disk.AsSpan(file.Place, DosDiskLayout.EntrySize);
        entry[LastOfName] = entry[0];
        entry[0] = DeletedMark;
    }

    /// <summary>
    ///  Finds the deleted files, whoever has their sectors now.
    /// </summary>
    /// <returns>
    ///  Each file, with its first list where it was, the sectors that its lists lead to, and whether those are as many as the
    ///  catalog counts for it.
    /// </returns>
    internal IReadOnlyList<(DosCatalogEntry Entry, IReadOnlyCollection<int> Sectors, bool IsWhole)> Deleted()
    {
        List<(DosCatalogEntry Entry, IReadOnlyCollection<int> Sectors, bool IsWhole)> files = [];
        foreach (int place in Places())
        {
            byte[] entry = Disk.AsSpan(place, DosDiskLayout.EntrySize).ToArray();
            if (entry[0] != DeletedMark) { continue; }

            // The track took the place of the name's last character, which was a space unless the name was the longest.
            entry[0] = entry[LastOfName];
            entry[LastOfName] = Space;
            DosCatalogEntry file = DosDisk.Entry(entry, place);
            HashSet<int> sectors = SectorsOf(file, out bool whole);
            files.Add((file, sectors, whole && file.Track != 0 && sectors.Count == file.Sectors));
        }

        return files;
    }

    /// <summary>
    ///  Puts a deleted file back, one that <see cref="Deleted"/> gives as whole.
    /// </summary>
    /// <param name="place">Where its entry is on the disk.</param>
    /// <param name="name">Another name for it, or null for its own.</param>
    /// <exception cref="ArgumentException">The name is too long, or a DOS command could not hold it.</exception>
    internal void Recover(int place, string? name)
    {
        byte[]? encoded = name is null ? null : DosDiskLayout.EncodeName(name);
        Span<byte> entry = Disk.AsSpan(place, DosDiskLayout.EntrySize);
        entry[0] = entry[LastOfName];
        entry[LastOfName] = Space;
        encoded?.CopyTo(entry[NameStart..]);
        foreach (int number in SectorsOf(DosDisk.Entry(entry, place), out _))
        {
            Mark(number, isFree: false);
        }
    }

    /// <summary>
    ///  Gets whether each file's lists lead to as many sectors as the catalog counts for it, and no entry of the catalog's
    ///  lost its file. A list that was cleared leads to fewer, and reads as a file that ends early.
    /// </summary>
    /// <param name="exactly">Whether they lead to no more either.</param>
    /// <returns>Whether they do.</returns>
    internal bool FollowsEveryFile(bool exactly)
    {
        foreach (DosCatalogEntry file in _files)
        {
            int count = SectorsOf(file, out bool whole).Count;
            if (!whole || count < file.Sectors || (exactly && count > file.Sectors))
            {
                return false;
            }
        }

        // An entry never used has nothing in it.
        return CatalogSectors().All(number => Enumerable.Range(0, DosDiskLayout.EntriesPerSector).All(index =>
        {
            ReadOnlySpan<byte> entry = Sector(number).Slice(DosDiskLayout.FirstEntry + (index * DosDiskLayout.EntrySize), DosDiskLayout.EntrySize);
            return entry[0] != 0 || entry.IndexOfAnyExcept((byte)0) < 0;
        }));
    }

    /// <summary>
    ///  Gets whether a file's lists can be followed, and it has a sector that another has too.
    /// </summary>
    /// <param name="index">Its place in the catalog.</param>
    /// <returns>Whether it does.</returns>
    internal bool SharesSectors(int index) => SectorsOf(_files[index], out bool whole).Overlaps(Used(except: index)) && whole;

    /// <summary>
    ///  Gives a file its own copies of the sectors that others have too: its lists', or their data's.
    /// </summary>
    /// <param name="index">Its place in the catalog.</param>
    /// <exception cref="InvalidDataException">The file's lists cannot be followed.</exception>
    /// <exception cref="IOException">The disk has no room for the copies.</exception>
    internal void Separate(int index)
    {
        DosCatalogEntry file = _files[index];
        HashSet<int> others = Used(except: index);
        HashSet<int> own = SectorsOf(file, out bool whole);
        if (!whole)
        {
            throw new InvalidDataException("The file's lists of sectors are damaged, so it has no copy of its own.");
        }

        List<int> shared = [.. own.Where(others.Contains)];
        List<int> free = [.. FreeSectors([.. others, .. own]).Take(shared.Count)];
        if (free.Count < shared.Count)
        {
            throw new IOException($"The disk is full: the copy takes {shared.Count} sectors, and {free.Count} are free.");
        }

        Dictionary<int, int> copies = [];
        for (int copy = 0; copy < shared.Count; copy++)
        {
            copies.Add(shared[copy], free[copy]);
            Sector(shared[copy]).CopyTo(Sector(free[copy]));
            Mark(free[copy], isFree: false);
        }

        // The entry names the first list, and each list the next one and its data's sectors.
        Move(Disk.AsSpan(file.Place, 2));
        (int track, int sector) = (Disk[file.Place], Disk[file.Place + 1]);
        while (track != 0)
        {
            Span<byte> list = Sector((track * _sectorsPerTrack) + sector);
            Move(list.Slice(1, 2));
            for (int pair = FirstPair; pair < SectorSize; pair += 2) { Move(list.Slice(pair, 2)); }
            (track, sector) = (list[1], list[2]);
        }

        void Move(Span<byte> place)
        {
            if (place[0] != 0 && copies.TryGetValue((place[0] * _sectorsPerTrack) + place[1], out int copy))
            {
                PutPlace(place, copy);
            }
        }
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="index">Its place in the catalog.</param>
    /// <param name="name">Its new name.</param>
    /// <exception cref="ArgumentException">The name is too long, or a DOS command could not hold it.</exception>
    internal void Rename(int index, string name) =>
        DosDiskLayout.EncodeName(name).CopyTo(Disk, _files[index].Place + NameStart);

    /// <summary>
    ///  Locks or unlocks a file.
    /// </summary>
    /// <param name="index">Its place in the catalog.</param>
    /// <param name="locked">Whether to lock it.</param>
    internal void SetLocked(int index, bool locked)
    {
        ref byte type = ref Disk[_files[index].Place + 2];
        type = (byte)(locked ? type | 0x80 : type & 0x7F);
    }

    // The bytes of a file's data sector.
    private static ReadOnlySpan<byte> Part(ReadOnlySpan<byte> contents, int data)
    {
        ReadOnlySpan<byte> rest = contents[(data * SectorSize)..];
        return rest.Length > SectorSize ? rest[..SectorSize] : rest;
    }

    private void PutPlace(Span<byte> target, int number) =>
        (target[0], target[1]) = ((byte)(number / _sectorsPerTrack), (byte)(number % _sectorsPerTrack));

    private Span<byte> Sector(int number) => Disk.AsSpan(number * SectorSize, SectorSize);

    private Span<byte> Vtoc() => Sector(CatalogTrack * _sectorsPerTrack);

    // The first catalog entry with no file.
    private int UnusedEntry() => Places().Where(place => Disk[place] is 0 or DeletedMark).Select(place => (int?)place).FirstOrDefault()
        ?? throw new IOException("The disk's catalog is full.");

    // Where each of the catalog's entries is on the disk.
    private IEnumerable<int> Places() => CatalogSectors().SelectMany(number => Enumerable.Range(0, DosDiskLayout.EntriesPerSector)
        .Select(index => (number * SectorSize) + DosDiskLayout.FirstEntry + (index * DosDiskLayout.EntrySize)));

    // The catalog's sectors, whose links are known to be good.
    private List<int> CatalogSectors()
    {
        List<int> sectors = [];
        int number = CatalogTrack * _sectorsPerTrack;
        while (Disk[(number * SectorSize) + 1] != 0)
        {
            number = (Disk[(number * SectorSize) + 1] * _sectorsPerTrack) + Disk[(number * SectorSize) + 2];
            sectors.Add(number);
        }

        return sectors;
    }

    // The sectors of the VTOC, the catalog and every file but one.
    private HashSet<int> Used(int? except)
    {
        HashSet<int> used = [CatalogTrack * _sectorsPerTrack, .. CatalogSectors()];
        for (int index = 0; index < _files.Count; index++)
        {
            if (index != except) { used.UnionWith(SectorsOf(_files[index], out _)); }
        }

        return used;
    }

    // The sectors a file's lists name, and the lists' own, as far as they are on the disk.
    private HashSet<int> SectorsOf(DosCatalogEntry file, out bool whole)
    {
        HashSet<int> sectors = [];
        HashSet<int> lists = [];
        whole = true;
        (int track, int sector) = (file.Track, file.Sector);
        while (track != 0)
        {
            if (!TryNumber(track, sector, out int list) || !lists.Add(list))
            {
                whole = false;
                break;
            }

            ReadOnlySpan<byte> bytes = Sector(list);
            for (int pair = FirstPair; pair < SectorSize; pair += 2)
            {
                // Track 0 is no sector, to DOS's own DELETE too.
                if (bytes[pair] == 0) { continue; }
                if (TryNumber(bytes[pair], bytes[pair + 1], out int number))
                {
                    sectors.Add(number);
                }
                else
                {
                    whole = false;
                }
            }

            (track, sector) = (bytes[1], bytes[2]);
        }

        sectors.UnionWith(lists);
        return sectors;
    }

    private bool TryNumber(int track, int sector, out int number)
    {
        number = (track * _sectorsPerTrack) + sector;
        return sector < _sectorsPerTrack && number < Disk.Length / SectorSize;
    }

    // Marks a file's sectors free, but those something else uses.
    private void Free(DosCatalogEntry file, HashSet<int> used)
    {
        HashSet<int> sectors = SectorsOf(file, out bool whole);
        if (!whole) { return; }
        foreach (int number in sectors)
        {
            if (!used.Contains(number)) { Mark(number, isFree: true); }
        }
    }

    /// <summary>
    ///  Marks a sector free or in use in the VTOC, a track's map being four bytes with its highest sector in the first
    ///  one's top bit.
    /// </summary>
    /// <param name="number">The sector, in DOS's order.</param>
    /// <param name="isFree">Whether it is free.</param>
    internal void Mark(int number, bool isFree)
    {
        (int track, int sector) = (number / _sectorsPerTrack, number % _sectorsPerTrack);
        int fromTop = _sectorsPerTrack - 1 - sector;
        int at = FreeMap + (track * 4) + (fromTop / 8);
        if (at >= SectorSize) { return; }
        byte bit = (byte)(0x80 >> (fromTop % 8));
        Span<byte> vtoc = Vtoc();
        vtoc[at] = (byte)(isFree ? vtoc[at] | bit : vtoc[at] & ~bit);
    }

    // The free sectors, in the order a new disk's files take them: tracks 18 outward, then 16 inward, each from its
    // highest sector down, and last the catalog's track, when its map has any. Track 0 is never a file's.
    private IEnumerable<int> FreeSectors(HashSet<int> used)
    {
        int tracks = Math.Min(Disk.Length / (_sectorsPerTrack * SectorSize), (SectorSize - FreeMap) / 4);
        IEnumerable<int> order =
        [
            .. Enumerable.Range(CatalogTrack + 1, tracks - CatalogTrack - 1),
            .. Enumerable.Range(1, CatalogTrack - 1).Reverse(),
            CatalogTrack
        ];

        foreach (int track in order)
        {
            for (int fromTop = 0; fromTop < _sectorsPerTrack; fromTop++)
            {
                int number = (track * _sectorsPerTrack) + _sectorsPerTrack - 1 - fromTop;
                bool free = (Vtoc()[FreeMap + (track * 4) + (fromTop / 8)] & (0x80 >> (fromTop % 8))) != 0;
                if (free && !used.Contains(number)) { yield return number; }
            }
        }
    }
}
