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
/// </remarks>
internal sealed class DosDiskEditor
{
    private const int CatalogTrack = DosDisk.CatalogTrack;
    private const int SectorSize = DosDisk.SectorSize;
    private const int PairsPerList = DosDiskLayout.PairsPerList;
    private const int FirstPair = DosDiskLayout.FirstPair;
    private const int FreeMap = DosDiskLayout.FreeMap;
    private const byte Deleted = 0xFF;
    private const int NameStart = 3;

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
    /// <exception cref="ArgumentException">The catalog cannot hold the name.</exception>
    /// <exception cref="IOException">The disk or its catalog is full.</exception>
    internal void Write(int? replaced, DosFile file)
    {
        int place = replaced is { } old ? _files[old].Place : UnusedEntry();
        byte[] name = replaced is null
            ? DosDiskLayout.EncodeName(file.Name)
            : Disk.AsSpan(place + NameStart, DosFile.MaximumNameLength).ToArray();

        HashSet<int> used = Used(except: replaced);
        if (replaced is { } freed) { Free(_files[freed], used); }

        // A text file's sectors of zeros are left out of its lists, as DOS leaves those a random-access file never wrote:
        // DOS ends the data at a zero byte, as at a sector left out.
        ReadOnlySpan<byte> contents = file.Contents.Span;
        int dataSectors = (contents.Length + SectorSize - 1) / SectorSize;
        int lists = Math.Max(1, (dataSectors + PairsPerList - 1) / PairsPerList);
        List<int> written = [];
        for (int data = 0; data < dataSectors; data++)
        {
            bool hole = file.Type == DosFileType.Text && data != dataSectors - 1 && !Part(contents, data).ContainsAnyExcept((byte)0);
            if (!hole) { written.Add(data); }
        }

        int total = lists + written.Count;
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

        for (int index = 0; index < written.Count; index++)
        {
            int data = written[index];
            int number = free[lists + index];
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
        entry[NameStart + DosFile.MaximumNameLength - 1] = entry[0];
        entry[0] = Deleted;
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="index">Its place in the catalog.</param>
    /// <param name="name">Its new name.</param>
    /// <exception cref="ArgumentException">The catalog cannot hold the name.</exception>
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
    private int UnusedEntry()
    {
        foreach (int number in CatalogSectors())
        {
            for (int index = 0; index < DosDiskLayout.EntriesPerSector; index++)
            {
                int entry = (number * SectorSize) + DosDiskLayout.FirstEntry + (index * DosDiskLayout.EntrySize);
                if (Disk[entry] is 0 or Deleted) { return entry; }
            }
        }

        throw new IOException("The disk's catalog is full.");
    }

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

    // A track's map is four bytes, its highest sector in the first one's top bit.
    private void Mark(int number, bool isFree)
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
