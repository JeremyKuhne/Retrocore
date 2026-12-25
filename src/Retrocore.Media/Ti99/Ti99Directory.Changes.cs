// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Ti99;

// The changes to a disk's files.
internal sealed partial class Ti99Directory
{
    // Files' contents are from here while there is room, so that the sectors before are for the descriptor records.
    private const int FirstData = 34;

    /// <summary>
    ///  Makes a disk with no files, as the TI's Disk Manager does.
    /// </summary>
    /// <param name="sides">How many sides the disk has.</param>
    /// <param name="name">The disk's name, up to 10 characters.</param>
    /// <returns>The disk.</returns>
    internal static Ti99Directory Format(int sides, string name)
    {
        const byte SectorsPerTrack = 9;
        const byte Tracks = 40;
        const byte Empty = 0xE5;
        int count = sides * Tracks * SectorsPerTrack;
        byte[] disk = new byte[count * SectorSize];
        disk.AsSpan(FirstRecord * SectorSize).Fill(Empty);
        EncodeName(name, disk);
        BinaryPrimitives.WriteUInt16BigEndian(disk.AsSpan(CountAt), (ushort)count);
        disk[12] = SectorsPerTrack;
        Mark.CopyTo(disk.AsSpan(MarkAt));
        disk[16] = (byte)' ';
        disk[17] = Tracks;
        disk[18] = (byte)sides;
        disk[19] = 1;

        // The first two sectors are in use, and so are all that the disk does not have.
        disk.AsSpan(MapAt, SectorSize - MapAt).Fill(0xFF);
        disk.AsSpan(MapAt, count / 8).Clear();
        disk[MapAt] = 3;
        return new(disk);
    }

    /// <summary>
    ///  Refuses a name that a disk or a file cannot have.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <exception cref="ArgumentException">It cannot.</exception>
    internal static void CheckName(string name)
    {
        if (name.Length is 0 or > Ti99File.NameLength || !name.All(IsNameCharacter))
        {
            throw new ArgumentException(
                $"'{name}' is not a name for a TI-99/4A: one is 1 to {Ti99File.NameLength} characters, without spaces and periods.",
                nameof(name));
        }
    }

    /// <summary>
    ///  Gets whether a name can have a character.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>Whether it can.</returns>
    internal static bool IsNameCharacter(char character) => character is > ' ' and < '\x7F' and not '.';

    /// <summary>
    ///  Writes a file.
    /// </summary>
    /// <param name="name">Its name, for a new file.</param>
    /// <param name="type">Its type.</param>
    /// <param name="locked">Whether to protect it.</param>
    /// <param name="contents">Its contents, whole records of its type.</param>
    /// <param name="there">The file that it replaces, or null for a new file.</param>
    /// <exception cref="IOException">There is no room for it, or for another file.</exception>
    /// <remarks>
    ///  <para>
    ///   One that is replaced keeps its descriptor record's sector, and as many of its others as it needs. The sectors
    ///   that another file has too stay the other's.
    ///  </para>
    /// </remarks>
    internal void Write(string name, Ti99FileType type, bool locked, ReadOnlySpan<byte> contents, Ti99File? there)
    {
        int needed = (contents.Length + SectorSize - 1) / SectorSize;
        int count = CountOf(type, contents.Length);
        if (count > ushort.MaxValue)
        {
            throw new IOException($"It needs {count:N0} records or sectors, and a file has up to {ushort.MaxValue:N0}.");
        }

        HashSet<int> others = there is null ? [] : Others(there);
        if (there is null)
        {
            CheckName(name);
            if (_files.Count >= MaximumFiles)
            {
                throw new IOException($"The disk has {MaximumFiles} files, the most that one has.");
            }
        }

        IReadOnlyList<int> own = there is null
            ? []
            : [.. there.Sectors(Count).Sectors.Where(sector => sector != there.Place && sector < Present && !others.Contains(sector)).Distinct()];

        HashSet<int> taken = Taken(but: there);
        taken.ExceptWith(own);
        int place = there?.Place ?? -1;
        if (there is null || others.Contains(place))
        {
            place = Enumerable.Range(FirstRecord, Present - FirstRecord).FirstOrDefault(sector => !taken.Contains(sector), -1);
            if (place < 0) { throw new IOException("The disk is full."); }
        }

        taken.Add(place);
        List<int> sectors = needed <= own.Count ? [.. own.Take(needed)] : Choose(needed, taken);
        byte[] record = there?.Bytes.ToArray() ?? new byte[SectorSize];
        if (there is null) { EncodeName(name, record); }
        Describe(record, type, locked, contents, needed, count);
        record.AsSpan(Ti99File.UpdatedAt).Clear();
        PutClusters(sectors, record);
        foreach (int sector in own) { SetFree(sector, free: true); }
        foreach (int sector in sectors) { SetFree(sector, free: false); }
        SetFree(place, free: false);
        for (int index = 0; index < sectors.Count; index++)
        {
            Fill(_disk.AsSpan(sectors[index] * SectorSize, SectorSize), type, contents, index);
        }

        record.CopyTo(_disk, place * SectorSize);
        if (there is null)
        {
            Insert(FileAt(place));
        }
        else if (place != there.Place)
        {
            _files[IndexOf(there)] = FileAt(place);
            SaveIndex();
        }
    }

    /// <summary>
    ///  Puts what a file is in its descriptor record, but not where it is.
    /// </summary>
    /// <param name="record">The record, whose other flags stay.</param>
    /// <param name="type">The file's type.</param>
    /// <param name="locked">Whether to protect it. One that is protected already stays so.</param>
    /// <param name="contents">Its contents.</param>
    /// <param name="sectors">The sectors that it has, of which the record gets the low 16 bits.</param>
    /// <param name="count">What <see cref="CountOf"/> gives, of which the record gets the low 16 bits.</param>
    internal static void Describe(Span<byte> record, Ti99FileType type, bool locked, ReadOnlySpan<byte> contents, int sectors, int count)
    {
        byte flags = (byte)((record[Ti99File.FlagsAt] & ~Ti99FileType.Flags) | type.ToFlags());
        if (locked) { flags |= Ti99FileType.ProtectedFlag; }
        record[Ti99File.FlagsAt] = flags;
        record[Ti99File.RecordsPerSectorAt] = (byte)type.RecordsPerSector;
        BinaryPrimitives.WriteUInt16BigEndian(record[Ti99File.AllocatedAt..], (ushort)sectors);
        record[Ti99File.EndAt] = (byte)(type.IsVariable ? Ti99Records.EndOf(contents) : type.IsProgram ? contents.Length % SectorSize : 0);
        record[Ti99File.RecordLengthAt] = (byte)type.RecordLength;
        BinaryPrimitives.WriteUInt16LittleEndian(record[Ti99File.CountAt..], (ushort)count);
    }

    /// <summary>
    ///  Puts one sector's part of a file in it.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <param name="type">The file's type.</param>
    /// <param name="contents">The file's contents.</param>
    /// <param name="index">The sector's place in the file.</param>
    internal static void Fill(Span<byte> sector, Ti99FileType type, ReadOnlySpan<byte> contents, int index)
    {
        ReadOnlySpan<byte> part = contents[(index * SectorSize)..Math.Min((index + 1) * SectorSize, contents.Length)];
        sector.Clear();
        part.CopyTo(sector);
        if (type.IsVariable && part.Length < SectorSize) { sector[part.Length] = Ti99Records.EndOfSector; }
    }

    /// <summary>
    ///  Deletes a file, whose descriptor record stays in its sector.
    /// </summary>
    /// <param name="file">The file.</param>
    internal void Delete(Ti99File file)
    {
        HashSet<int> others = Others(file);
        foreach (int sector in SectorsOf(file))
        {
            if (!others.Contains(sector)) { SetFree(sector, free: true); }
        }

        _files.RemoveAt(IndexOf(file));
        SaveIndex();
    }

    /// <summary>
    ///  Renames a file, which goes to its new name's place in the index.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">The new name.</param>
    /// <exception cref="ArgumentException">It is not a name for a file.</exception>
    internal void Rename(Ti99File file, string name)
    {
        CheckName(name);
        _files.RemoveAt(IndexOf(file));
        EncodeName(name, _disk.AsSpan(file.Place * SectorSize));
        Insert(FileAt(file.Place));
    }

    /// <summary>
    ///  Protects a file, or no longer does.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="locked">Whether to protect it.</param>
    internal void SetLocked(Ti99File file, bool locked)
    {
        ref byte flags = ref _disk[(file.Place * SectorSize) + Ti99File.FlagsAt];
        flags = (byte)(locked ? flags | Ti99FileType.ProtectedFlag : flags & ~Ti99FileType.ProtectedFlag);
    }

    /// <summary>
    ///  Recovers a deleted file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">Another name for it, or null for its own.</param>
    /// <exception cref="ArgumentException">It is not a name for a file.</exception>
    /// <exception cref="IOException">The index is full.</exception>
    internal void Recover(Ti99File file, string? name)
    {
        if (_files.Count >= MaximumFiles)
        {
            throw new IOException($"The disk has {MaximumFiles} files, the most that one has.");
        }

        if (name is not null)
        {
            CheckName(name);
            EncodeName(name, _disk.AsSpan(file.Place * SectorSize));
        }

        foreach (int sector in SectorsOf(file)) { SetFree(sector, free: false); }
        Insert(FileAt(file.Place));
    }

    /// <summary>
    ///  Marks a sector free or in use.
    /// </summary>
    /// <param name="sector">The sector, one that the disk has.</param>
    /// <param name="free">Whether it is free.</param>
    internal void SetFree(int sector, bool free)
    {
        ref byte map = ref _disk[MapAt + (sector / 8)];
        int bit = 1 << (sector % 8);
        map = (byte)(free ? map & ~bit : map | bit);
    }

    // Where a file is in the index. It can be one that was read from another copy of the disk.
    private int IndexOf(Ti99File file) => _files.FindIndex(other => other.Place == file.Place);

    // The sectors that the files other than one have.
    private HashSet<int> Others(Ti99File file) =>
        [0, 1, .. _files.Where(other => other.Place != file.Place).SelectMany(SectorsOf)];

    // Finds sectors for a file: in one piece when there is one, and otherwise in as few as there are.
    private List<int> Choose(int needed, HashSet<int> taken)
    {
        List<(int First, int Length)> runs = Runs(FirstData, Present, taken);
        if (runs.Sum(run => run.Length) < needed)
        {
            runs.AddRange(Runs(FirstRecord, FirstData, taken));
        }

        int room = runs.Sum(run => run.Length);
        if (room < needed)
        {
            throw new IOException($"The file needs {needed + 1:N0} sectors with its descriptor record's, and {room + 1:N0} are free.");
        }

        if (needed == 0) { return []; }
        int whole = runs.FindIndex(run => run.Length >= needed);
        if (whole >= 0) { return [.. Enumerable.Range(runs[whole].First, needed)]; }
        List<(int First, int Length)> chosen = [];
        int left = needed;
        foreach ((int first, int length) in runs.OrderByDescending(run => run.Length))
        {
            if (left <= 0) { break; }
            chosen.Add((first, Math.Min(length, left)));
            left -= length;
        }

        return chosen.Count > Ti99File.MaximumClusters
            ? throw new IOException($"The free sectors are in more than {Ti99File.MaximumClusters} pieces, the most that a file has.")
            : [.. chosen.OrderBy(run => run.First).SelectMany(run => Enumerable.Range(run.First, run.Length))];
    }

    /// <summary>
    ///  Finds the runs of sectors, or of a hard disk's units, that are free.
    /// </summary>
    /// <param name="from">The first to look at.</param>
    /// <param name="to">The one after the last.</param>
    /// <param name="taken">Those that are not free.</param>
    /// <returns>The runs, in order.</returns>
    internal static List<(int First, int Length)> Runs(int from, int to, HashSet<int> taken)
    {
        List<(int First, int Length)> runs = [];
        for (int sector = from; sector < to; sector++)
        {
            if (taken.Contains(sector)) { continue; }
            if (runs is [.., { } last] && last.First + last.Length == sector)
            {
                runs[^1] = (last.First, last.Length + 1);
            }
            else
            {
                runs.Add((sector, 1));
            }
        }

        return runs;
    }

    /// <summary>
    ///  Counts what a descriptor record does: a file's records, or for records of variable length its sectors.
    /// </summary>
    /// <param name="type">The file's type.</param>
    /// <param name="length">Its length in bytes.</param>
    /// <returns>The count, 0 for a program.</returns>
    internal static int CountOf(Ti99FileType type, int length)
    {
        if (type.IsProgram) { return 0; }
        if (type.IsVariable) { return (length + SectorSize - 1) / SectorSize; }
        if (type.RecordsPerSector == 0) { return 0; }
        (int full, int rest) = Math.DivRem(length, SectorSize);
        return (full * type.RecordsPerSector) + (rest / type.RecordLength);
    }

    private static void PutClusters(List<int> sectors, byte[] record)
    {
        int at = Ti99File.ClustersAt;
        for (int index = 0; index < sectors.Count;)
        {
            int first = sectors[index++];
            while (index < sectors.Count && sectors[index] == sectors[index - 1] + 1) { index++; }
            int last = index - 1;
            record[at] = (byte)first;
            record[at + 1] = (byte)(((last & 0x0F) << 4) | (first >> 8));
            record[at + 2] = (byte)(last >> 4);
            at += Ti99File.ClusterSize;
        }
    }

    // Puts a file in the index before the first whose name is after its own, as the disk's own software finds one by
    // halving the index.
    private void Insert(Ti99File file)
    {
        int index = _files.FindIndex(other => NameOf(other).SequenceCompareTo(NameOf(file)) > 0);
        _files.Insert(index < 0 ? _files.Count : index, file);
        SaveIndex();

        static ReadOnlySpan<byte> NameOf(Ti99File file) => file.Bytes.Span[..Ti99File.NameLength];
    }

    private void SaveIndex()
    {
        Span<byte> index = _disk.AsSpan(IndexAt, SectorSize);
        index.Clear();
        for (int entry = 0; entry < _files.Count; entry++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(index[(entry * 2)..], (ushort)_files[entry].Place);
        }
    }

    /// <summary>
    ///  Puts a name in a record, with spaces after it.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="bytes">Where it goes.</param>
    internal static void EncodeName(string name, Span<byte> bytes)
    {
        bytes[..Ti99File.NameLength].Fill((byte)' ');
        Encoding.ASCII.GetBytes(name, bytes);
    }
}
