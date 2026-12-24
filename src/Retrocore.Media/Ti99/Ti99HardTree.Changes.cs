// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Ti99;

// The changes, which are made to the bytes. A directory or a file that was read before one is as it was then.
internal sealed partial class Ti99HardTree
{
    // The most that a descriptor record's count of a file's sectors, of 20 bits, has.
    private const int MostSectors = (1 << 20) - 1;

    // A file that changed since it was last saved to another disk.
    private const byte ChangedFlag = 0x10;

    /// <summary>
    ///  Writes a file.
    /// </summary>
    /// <param name="folder">Its directory.</param>
    /// <param name="name">Its name, for a new file.</param>
    /// <param name="type">Its type.</param>
    /// <param name="locked">Whether to protect it.</param>
    /// <param name="contents">Its contents, whole records of its type.</param>
    /// <param name="there">The file that it replaces, or null for a new file.</param>
    /// <param name="others">
    ///  The units that the volume and the files and directories other than it have. None is taken, whatever the map says, and one that it
    ///  shares stays the other's.
    /// </param>
    /// <param name="now">The date.</param>
    /// <exception cref="IOException">There is no room for it, or for another file.</exception>
    internal void Write(
        Ti99HardFolder folder,
        string name,
        Ti99FileType type,
        bool locked,
        ReadOnlySpan<byte> contents,
        Ti99HardFile? there,
        IReadOnlySet<int> others,
        DateTime now)
    {
        int sectors = (contents.Length + SectorSize - 1) / SectorSize;
        int count = Ti99Directory.CountOf(type, contents.Length);

        // Only sectors are counted past 16 bits.
        if (sectors > MostSectors || (!type.IsVariable && count > ushort.MaxValue))
        {
            throw new IOException($"It needs {Math.Max(count, sectors):N0} records or sectors, and a file has up to {ushort.MaxValue:N0} of the one and {MostSectors:N0} of the other.");
        }

        if (there is null) { CheckRoom(folder.Files.Count, Ti99Directory.MaximumFiles, "files"); }
        int needed = (sectors + UnitSectors - 1) / UnitSectors;
        List<int> own = there is null ? [] : [.. there.Data.Except(others).Except(there.Records)];
        HashSet<int> taken = Taken(others, there is null ? [] : [.. own, .. there.Records.Where(unit => !others.Contains(unit))]);
        int first = there is not null && !others.Contains(there.Unit) ? there.Unit : Lowest(taken);
        taken.Add(first);
        List<int> data = needed <= own.Count ? own[..needed] : Choose(needed, taken);
        taken.UnionWith(data);
        List<(int First, int Last)> clusters = Clusters(data);
        List<int> records = [first];
        while (records.Count * MaximumClusters < clusters.Count)
        {
            int next = Lowest(taken);
            taken.Add(next);
            records.Add(next);
        }

        byte[] record = there?.Record.Bytes.ToArray() ?? new byte[SectorSize];
        if (there is null)
        {
            Ti99Directory.EncodeName(name, record);
            PutDate(record.AsSpan(FileCreatedAt), now);
        }

        Ti99Directory.Describe(record, type, locked, contents, sectors, count);
        record[Ti99File.FlagsAt] |= ChangedFlag;
        Put(record, Ti99File.LongRecordAt, !type.IsProgram && type.RecordLength > byte.MaxValue ? type.RecordLength : 0);
        record[Ti99File.ExtendedAt] = (byte)(((sectors >> 16) << 4) | (count >> 16));
        PutDate(record.AsSpan(Ti99File.UpdatedAt), now);
        FileMark.CopyTo(record.AsSpan(FileMarkAt));
        Put(record, FileIndexAt, folder.IndexUnit);

        foreach (int unit in there is null ? [] : there.Records.Concat(own).Where(unit => !others.Contains(unit)))
        {
            SetFree(unit, free: true);
        }

        foreach (int unit in records.Concat(data)) { SetFree(unit, free: false); }
        PutRecords(record, records, clusters);
        for (int sector = 0; sector < needed * UnitSectors; sector++)
        {
            Span<byte> bytes = _disk.AsSpan(((data[sector / UnitSectors] * UnitSectors) + (sector % UnitSectors)) * SectorSize, SectorSize);
            if (sector < sectors) { Ti99Directory.Fill(bytes, type, contents, sector); } else { bytes.Clear(); }
        }

        if (there is null)
        {
            PutFiles(folder, Insert(folder.Files, first));
        }
        else if (first != there.Unit)
        {
            if (Word(ParentAt) == there.Unit) { Put(_disk, ParentAt, first); }
            PutFiles(folder, [.. folder.Files.Select(unit => unit == there.Unit ? first : unit)]);
        }
    }

    /// <summary>
    ///  Deletes a file.
    /// </summary>
    /// <param name="folder">Its directory.</param>
    /// <param name="file">The file.</param>
    /// <param name="others">The units that the volume and other files and directories have, which stay in use.</param>
    /// <param name="isElsewhere">Whether another directory has the file too.</param>
    internal void Delete(Ti99HardFolder folder, Ti99HardFile file, IReadOnlySet<int> others, bool isElsewhere)
    {
        foreach (int unit in file.Records.Concat(file.Data))
        {
            if (!others.Contains(unit)) { SetFree(unit, free: true); }
        }

        // The file that stands for the drive DSK1.
        if (Word(ParentAt) == file.Unit && !isElsewhere) { Put(_disk, ParentAt, 0); }
        PutFiles(folder, [.. folder.Files.Where(unit => unit != file.Unit)]);
    }

    /// <summary>
    ///  Makes an empty directory.
    /// </summary>
    /// <param name="parent">The directory that it is in.</param>
    /// <param name="name">Its name.</param>
    /// <param name="others">The units that the volume and its files and directories have.</param>
    /// <param name="now">The date.</param>
    /// <exception cref="IOException">There is no room for it.</exception>
    internal void MakeFolder(Ti99HardFolder parent, string name, IReadOnlySet<int> others, DateTime now)
    {
        CheckRoom(parent.Folders.Count, MaximumFolders, "directories");
        HashSet<int> taken = Taken(others, []);
        int unit = Lowest(taken);
        taken.Add(unit);
        int index = Lowest(taken);
        SetFree(unit, free: false);
        SetFree(index, free: false);
        Span<byte> record = UnitAt(unit);
        record.Clear();
        Ti99Directory.EncodeName(name, record);

        // The card's code leaves the disk's size here as its parent has it.
        UnitAt(parent.Unit)[UnitsAt..MarkAt].CopyTo(record[UnitsAt..]);
        Mark.CopyTo(record[MarkAt..]);
        PutDate(record[CreatedAt..], now);
        Put(record, IndexAt, index);
        Put(record, ParentAt, parent.Unit);
        Span<byte> entries = UnitAt(index);
        entries.Clear();
        Put(entries, OwnerAt, unit);
        PutFolders(parent, Insert(parent.Folders, unit));
    }

    /// <summary>
    ///  Deletes an empty directory.
    /// </summary>
    /// <param name="parent">The directory that it is in.</param>
    /// <param name="folder">The directory.</param>
    /// <param name="others">The units that the volume and other files and directories have, which stay in use.</param>
    internal void DeleteFolder(Ti99HardFolder parent, Ti99HardFolder folder, IReadOnlySet<int> others)
    {
        if (!others.Contains(folder.Unit)) { SetFree(folder.Unit, free: true); }
        if (!others.Contains(folder.IndexUnit)) { SetFree(folder.IndexUnit, free: true); }
        PutFolders(parent, [.. parent.Folders.Where(unit => unit != folder.Unit)]);
    }

    /// <summary>
    ///  Renames a file, in each of its descriptor records, or a directory. It goes to its new name's place.
    /// </summary>
    /// <param name="parent">The directory that it is in.</param>
    /// <param name="unit">The unit of its record.</param>
    /// <param name="name">The new name.</param>
    internal void Rename(Ti99HardFolder parent, int unit, string name)
    {
        if (parent.Files.Contains(unit))
        {
            foreach (int sector in FileAt(unit).RecordSectors) { Ti99Directory.EncodeName(name, SectorBytes(sector)); }
            PutFiles(parent, Insert([.. parent.Files.Where(file => file != unit)], unit));
        }
        else
        {
            Ti99Directory.EncodeName(name, UnitAt(unit));
            PutFolders(parent, Insert([.. parent.Folders.Where(folder => folder != unit)], unit));
        }
    }

    /// <summary>
    ///  Protects a file, or no longer does, in each of its descriptor records.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="locked">Whether to protect it.</param>
    internal void SetLocked(Ti99HardFile file, bool locked)
    {
        foreach (int sector in file.RecordSectors)
        {
            ref byte flags = ref SectorBytes(sector)[Ti99File.FlagsAt];
            flags = (byte)(locked ? flags | Ti99FileType.ProtectedFlag : flags & ~Ti99FileType.ProtectedFlag);
        }
    }

    /// <summary>
    ///  Marks a unit free or in use.
    /// </summary>
    /// <param name="unit">The unit, one that the volume has.</param>
    /// <param name="free">Whether it is free.</param>
    internal void SetFree(int unit, bool free)
    {
        ref byte map = ref _disk[SectorSize + (unit / 8)];
        int bit = 0x80 >> (unit % 8);
        map = (byte)(free ? map & ~bit : map | bit);
    }

    private Span<byte> SectorBytes(int sector) => _disk.AsSpan(sector * SectorSize, SectorSize);

    // The units that no file can take, but for the file's own that is written again.
    private HashSet<int> Taken(IReadOnlySet<int> others, IReadOnlyList<int> own)
    {
        HashSet<int> taken = [.. Enumerable.Range(0, Units).Where(unit => !SaysFree(unit))];
        taken.ExceptWith(own);
        taken.UnionWith(others);
        return taken;
    }

    // The card's code takes the units for records from the first one on.
    private int Lowest(HashSet<int> taken)
    {
        for (int unit = 0; unit < Units; unit++)
        {
            if (!taken.Contains(unit)) { return unit; }
        }

        throw new IOException("The disk is full.");
    }

    // Finds units for a file's contents: in one piece when there is one, and otherwise in as few as there are. The disk can
    // keep its first units, a count in 64s, for the records.
    private List<int> Choose(int needed, HashSet<int> taken)
    {
        int data = Math.Min(_disk[MarkAt] * 64, Units);
        List<(int First, int Length)> runs = Ti99Directory.Runs(data, Units, taken);
        if (runs.Sum(run => run.Length) < needed) { runs.AddRange(Ti99Directory.Runs(0, data, taken)); }
        int room = runs.Sum(run => run.Length);
        if (room < needed)
        {
            throw new IOException($"The file needs {(needed + 1L) * UnitSectors:N0} sectors with its descriptor record's, and {(room + 1L) * UnitSectors:N0} are free.");
        }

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

        return [.. chosen.OrderBy(run => run.First).SelectMany(run => Enumerable.Range(run.First, run.Length))];
    }

    private static List<(int First, int Last)> Clusters(List<int> units)
    {
        List<(int First, int Last)> clusters = [];
        foreach (int unit in units)
        {
            if (clusters is [.., { } last] && last.Last + 1 == unit)
            {
                clusters[^1] = (last.First, unit);
            }
            else
            {
                clusters.Add((unit, unit));
            }
        }

        return clusters;
    }

    // Writes a file's descriptor records. Those after the first are copies of it that count the units before their own
    // where it counts its sectors.
    private void PutRecords(byte[] record, List<int> units, List<(int First, int Last)> clusters)
    {
        int before = 0;
        for (int index = 0; index < units.Count; index++)
        {
            Span<byte> unit = UnitAt(units[index]);
            unit.Clear();
            record.CopyTo(unit);
            unit[ClustersAt..SectorSize].Clear();
            unit[Ti99File.ExtendedAt + 1] = 0;
            if (index > 0)
            {
                unit[Ti99File.ExtendedAt] = 0;
                Put(unit, Ti99File.AllocatedAt, before);
            }

            Put(unit, PreviousAt, index > 0 ? units[index - 1] : 0);
            Put(unit, NextAt, index + 1 < units.Count ? units[index + 1] : 0);
            int own = 0;
            int at = ClustersAt;
            foreach ((int first, int last) in clusters.Skip(index * MaximumClusters).Take(MaximumClusters))
            {
                Put(unit, at, first);
                Put(unit, at + 2, last);
                at += ClusterSize;
                own += last - first + 1;
            }

            Put(unit, RecordUnitsAt, own);
            before += own;
        }
    }

    // Puts a record in a list before the first whose name is after its own, as the card's code finds one by halving it.
    private List<int> Insert(IReadOnlyList<int> units, int added)
    {
        List<int> list = [.. units];
        int index = list.FindIndex(other => NameOf(other).SequenceCompareTo(NameOf(added)) > 0);
        list.Insert(index < 0 ? list.Count : index, added);
        return list;

        ReadOnlySpan<byte> NameOf(int unit) => UnitAt(unit)[..Ti99File.NameLength];
    }

    private void PutFiles(Ti99HardFolder folder, List<int> files)
    {
        Span<byte> index = UnitAt(folder.IndexUnit);
        PutList(index[..OwnerAt], files);
        UnitAt(folder.Unit)[FileCountAt] = (byte)files.Count;
    }

    private void PutFolders(Ti99HardFolder folder, List<int> folders)
    {
        Span<byte> record = UnitAt(folder.Unit);
        PutList(record[FoldersAt..SectorSize], folders);
        record[FolderCountAt] = (byte)folders.Count;
    }

    private static void PutList(Span<byte> bytes, List<int> units)
    {
        bytes.Clear();
        for (int entry = 0; entry < units.Count; entry++) { Put(bytes, entry * 2, units[entry]); }
    }

    private static void CheckRoom(int count, int most, string what)
    {
        if (count >= most) { throw new IOException($"The directory has {most} {what}, the most that one has."); }
    }

    private static void PutDate(Span<byte> bytes, DateTime date)
    {
        Put(bytes, 0, (date.Hour << 11) | (date.Minute << 5) | (date.Second / 2));
        Put(bytes, 2, ((date.Year % 100) << 9) | (date.Month << 5) | date.Day);
    }

    private static void Put(Span<byte> bytes, int offset, int value) =>
        BinaryPrimitives.WriteUInt16BigEndian(bytes[offset..], (ushort)value);
}
