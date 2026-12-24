// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Ti99;

/// <summary>
///  The directories and files of a TI-99/4A's hard disk.
/// </summary>
/// <remarks>
///  <para>
///   As <em>Hard Disk Internal Data Structures</em> in Myarc's manual for its Hard and Floppy Disk Controller has them, and
///   the card's own code, which is in <c>Ti99Hfdc.asm</c>. <see cref="Ti99HardDisk"/> has the disk's first sectors. The
///   disk is counted in allocation units of one or more sectors, a power of two. The first sector is the root directory's
///   record. A directory's record has the units of its directories' records and that of its index, which has the units of
///   its files' descriptor records, each in the order of the names, and then the directory's own unit.
///  </para>
///  <para>
///   A descriptor record is a floppy disk's (<see cref="Ti99File"/>) up to its clusters, which here are a first and a
///   last unit, 54 of them. A file in more pieces has more records, each with the unit of the one before and after it.
///   The card's code puts such a record in the next sector of the same unit while there is one, though it does not find
///   the way back to it, so here each has a unit of its own.
///  </para>
/// </remarks>
internal sealed partial class Ti99HardTree
{
    /// <summary>
    ///  The bytes in a sector.
    /// </summary>
    internal const int SectorSize = Ti99HardDisk.SectorSize;

    /// <summary>
    ///  The most directories that a directory has room for.
    /// </summary>
    internal const int MaximumFolders = (SectorSize - FoldersAt) / 2;

    /// <summary>
    ///  The sectors that are the volume's own: the first one and the bit map.
    /// </summary>
    internal const int OwnSectors = 32;

    /// <summary>
    ///  The first sector that a formatted disk has files or directories in.
    /// </summary>
    internal const int FirstSector = 64;

    // A directory's record.
    private const int UnitsAt = 10;
    private const int TrackSectorsAt = 12;
    private const int MarkAt = 13;
    private const int FormAt = 16;
    private const int CreatedAt = 18;
    private const int FileCountAt = 22;
    private const int FolderCountAt = 23;
    private const int IndexAt = 24;
    private const int ParentAt = 26;
    private const int FoldersAt = 28;

    // The index's last word, which is the unit of its directory.
    private const int OwnerAt = SectorSize - 2;

    // A descriptor record, where it differs from a floppy disk's.
    private const int FileCreatedAt = 20;
    private const int FileMarkAt = 28;
    private const int PreviousAt = 30;
    private const int NextAt = 32;
    private const int RecordUnitsAt = 34;
    private const int FileIndexAt = 36;
    private const int ClustersAt = 40;
    private const int ClusterSize = 4;
    private const int MaximumClusters = (SectorSize - ClustersAt) / ClusterSize;

    private const int MostUnits = 0xF800;
    private const int FirstYear = 80;

    private static ReadOnlySpan<byte> Mark => "DIR"u8;

    private static ReadOnlySpan<byte> FileMark => "FI"u8;

    private readonly byte[] _disk;

    private Ti99HardTree(byte[] disk)
    {
        _disk = disk;
        Units = Word(UnitsAt);
        UnitSectors = (disk[FormAt] >> 4) + 1;
        Root = FolderAt(0);
    }

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="disk">Its sectors, which are not copied.</param>
    /// <returns>The disk, or null when they are not a hard disk's of a TI's.</returns>
    /// <remarks>
    ///  <para>
    ///   Nothing marks one, as the three letters that the manual has in the first sector can be numbers. So its name, its
    ///   size, its map and the way from its root directory to its index and back must all be as they should.
    ///  </para>
    /// </remarks>
    internal static Ti99HardTree? Read(byte[] disk)
    {
        if (disk.Length < FirstSector * SectorSize || disk.Length % SectorSize != 0 || !IsName(disk.AsSpan(0, Ti99File.NameLength)))
        {
            return null;
        }

        int units = BinaryPrimitives.ReadUInt16BigEndian(disk.AsSpan(UnitsAt));
        int unitSectors = (disk[FormAt] >> 4) + 1;
        if (units is 0 or > MostUnits
            || !int.IsPow2(unitSectors)
            || disk[TrackSectorsAt] is not (>= 9 and <= 64)
            || (long)units * unitSectors > disk.Length / SectorSize
            || disk[FolderCountAt] > MaximumFolders)
        {
            return null;
        }

        int index = BinaryPrimitives.ReadUInt16BigEndian(disk.AsSpan(IndexAt));
        return index * unitSectors >= OwnSectors
            && index < units
            && IsUsed(disk, 0)
            && IsUsed(disk, index)
            && BinaryPrimitives.ReadUInt16BigEndian(disk.AsSpan((index * unitSectors * SectorSize) + OwnerAt)) == 0
                ? new(disk)
                : null;
    }

    /// <summary>
    ///  Gets how many allocation units the volume has.
    /// </summary>
    internal int Units { get; }

    /// <summary>
    ///  Gets how many sectors an allocation unit has.
    /// </summary>
    internal int UnitSectors { get; }

    /// <summary>
    ///  Gets the root directory.
    /// </summary>
    internal Ti99HardFolder Root { get; }

    /// <summary>
    ///  Gets how many sectors the image has, which can be more than the units do.
    /// </summary>
    internal int Sectors => _disk.Length / SectorSize;

    /// <summary>
    ///  Gets how many units the map says are free.
    /// </summary>
    internal int FreeUnits => Enumerable.Range(0, Units).Count(SaysFree);

    /// <summary>
    ///  Copies the disk.
    /// </summary>
    /// <returns>Its sectors.</returns>
    internal byte[] ToSectors() => [.. _disk];

    /// <summary>
    ///  Copies a sector.
    /// </summary>
    /// <param name="sector">The sector, one that the image has.</param>
    /// <returns>Its bytes.</returns>
    internal byte[] SectorAt(int sector) => _disk.AsSpan(sector * SectorSize, SectorSize).ToArray();

    /// <summary>
    ///  Tells whether the map says that a unit is free.
    /// </summary>
    /// <param name="unit">The unit, one that the volume has.</param>
    /// <returns>Whether it does.</returns>
    internal bool SaysFree(int unit) => !IsUsed(_disk, unit);

    /// <summary>
    ///  Reads a directory.
    /// </summary>
    /// <param name="unit">The unit of its record, one that the volume has.</param>
    /// <returns>The directory.</returns>
    internal Ti99HardFolder FolderAt(int unit)
    {
        ReadOnlySpan<byte> record = UnitAt(unit);
        string name = Ti99Directory.Text(record[..Ti99File.NameLength]);
        int index = BinaryPrimitives.ReadUInt16BigEndian(record[IndexAt..]);
        if (unit != 0 && !record[MarkAt..].StartsWith(Mark))
        {
            return Damaged("Its record is not a directory's.");
        }

        if (!IsUnit(index)) { return Damaged("Its index is not on the disk."); }
        ReadOnlySpan<byte> entries = UnitAt(index);
        if (BinaryPrimitives.ReadUInt16BigEndian(entries[OwnerAt..]) != unit)
        {
            return Damaged("Its index is another directory's.");
        }

        List<int> files = [];
        for (int at = 0; at < OwnerAt; at += 2)
        {
            int file = BinaryPrimitives.ReadUInt16BigEndian(entries[at..]);
            if (file == 0) { break; }
            if (!IsUnit(file) || files.Contains(file))
            {
                return Damaged("Its index has an entry that is not a file's.");
            }

            files.Add(file);
        }

        List<int> folders = [];
        // The card's code leaves zeros after a directory's files, so a file after one would be lost by a change.
        if (entries[(files.Count * 2)..OwnerAt].ContainsAnyExcept((byte)0))
        {
            return Damaged("Its index has files after its end.");
        }

        if (record[FileCountAt] != files.Count)
        {
            return Damaged($"It counts {record[FileCountAt]} files, and its index has {files.Count}.");
        }

        int count = record[FolderCountAt];
        for (int entry = 0; entry < count; entry++)
        {
            int folder = entry < MaximumFolders ? BinaryPrimitives.ReadUInt16BigEndian(record[(FoldersAt + (entry * 2))..]) : 0;
            if (!IsUnit(folder) || folders.Contains(folder))
            {
                return Damaged("Its record has an entry that is not a directory's.");
            }

            folders.Add(folder);
        }

        // The card's code leaves the last entry where it was when it deletes a directory from a full record. So one after
        // the last is lost only when it is still a directory of this one.
        for (int at = FoldersAt + (count * 2); at < SectorSize; at += 2)
        {
            int folder = BinaryPrimitives.ReadUInt16BigEndian(record[at..]);
            if (IsUnit(folder) && !folders.Contains(folder) && !SaysFree(folder) && IsFolderIn(folder, unit))
            {
                return Damaged($"It counts {count} directories, and its record has more.");
            }
        }

        return new(unit, index, name, files, folders, Problem: null);

        Ti99HardFolder Damaged(string problem) => new(unit, index, name, [], [], problem);
    }

    /// <summary>
    ///  Reads a file's descriptor records.
    /// </summary>
    /// <param name="unit">The unit of the first one, one that the volume has.</param>
    /// <returns>The file.</returns>
    internal Ti99HardFile FileAt(int unit)
    {
        int offset = unit * UnitSectors * SectorSize;
        Ti99File file = new(unit, _disk.AsMemory(offset, SectorSize)) { IsHard = true };

        // Its directory has the first one, whatever is there.
        List<int> records = [unit];
        List<int> sectors = [];
        List<int> data = [];
        string? problem = null;
        int needed = (file.Allocated + UnitSectors - 1) / UnitSectors;
        int next = unit;
        int place = 0;
        while (next != 0 && problem is null)
        {
            int sector = (next * UnitSectors) + place;
            if (!IsUnit(next) || place >= UnitSectors || sectors.Contains(sector))
            {
                problem = "Its descriptor records are damaged: one does not lead to the next.";
                break;
            }

            ReadOnlySpan<byte> record = _disk.AsSpan(sector * SectorSize, SectorSize);
            if (!record[FileMarkAt..].StartsWith(FileMark))
            {
                problem = "Its descriptor record is damaged: it is not marked as a file's.";
                break;
            }

            sectors.Add(sector);
            if (!records.Contains(next)) { records.Add(next); }
            if (!AddClusters(record, data))
            {
                problem = "Its descriptor record is damaged: it does not say where all of the file's sectors are.";
            }

            next = BinaryPrimitives.ReadUInt16BigEndian(record[NextAt..]);
            place = record[Ti99File.ExtendedAt + 1] & 0x0F;
        }

        if (problem is null && data.Count < needed)
        {
            problem = "Its descriptor record is damaged: it does not say where all of the file's sectors are.";
        }

        HashSet<int> own = [.. records];
        if (problem is null && !data.TrueForAll(own.Add))
        {
            problem = "Its descriptor record is damaged: it has a sector twice.";
        }

        return new(unit, file, records, sectors, data, problem);
    }

    /// <summary>
    ///  Reads a file's contents.
    /// </summary>
    /// <param name="file">The file, with nothing wrong.</param>
    /// <returns>Its bytes, up to where its records end.</returns>
    internal byte[] ReadFile(Ti99HardFile file)
    {
        byte[] contents = new byte[file.Record.Length];
        int size = UnitSectors * SectorSize;
        for (int at = 0; at < contents.Length; at += size)
        {
            int length = Math.Min(size, contents.Length - at);
            _disk.AsSpan(file.Data[at / size] * size, length).CopyTo(contents.AsSpan(at));
        }

        return contents;
    }

    /// <summary>
    ///  Reads a date, two words: the hour in 5 bits, the minute in 6 and two seconds in 5, and the last two digits of the year
    ///  in 7, the month in 4 and the day in 5.
    /// </summary>
    /// <param name="bytes">The words.</param>
    /// <returns>The date, or null when there is none.</returns>
    internal static DateTime? DateOf(ReadOnlySpan<byte> bytes)
    {
        int time = BinaryPrimitives.ReadUInt16BigEndian(bytes);
        int date = BinaryPrimitives.ReadUInt16BigEndian(bytes[2..]);
        (int year, int month, int day) = (date >> 9, (date >> 5) & 15, date & 31);
        (int hour, int minute, int second) = (time >> 11, (time >> 5) & 63, (time & 31) * 2);

        // The card's code shows the years before 80 as from 2000 on.
        year += year < FirstYear ? 2000 : 1900;
        bool isDate = month is >= 1 and <= 12 && day >= 1 && day <= DateTime.DaysInMonth(year, month);
        return isDate && hour < 24 && minute < 60 && second < 60 ? new(year, month, day, hour, minute, second) : null;
    }

    /// <summary>
    ///  Gets when a file was last changed.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The date, or null when it has none.</returns>
    internal static DateTime? UpdatedOf(Ti99HardFile file) => DateOf(file.Record.Bytes.Span[Ti99File.UpdatedAt..]);

    /// <summary>
    ///  Gets when a directory was made.
    /// </summary>
    /// <param name="folder">The directory.</param>
    /// <returns>The date, or null when it has none.</returns>
    internal DateTime? CreatedOf(Ti99HardFolder folder) => DateOf(UnitAt(folder.Unit)[CreatedAt..]);

    /// <summary>
    ///  Gets the units that every volume has for itself: those of the first sector and the bit map, and of the root's index.
    /// </summary>
    /// <returns>The units.</returns>
    internal IEnumerable<int> OwnUnits() =>
        [.. Enumerable.Range(0, (OwnSectors + UnitSectors - 1) / UnitSectors), Root.IndexUnit];

    // Adds the units of a descriptor record's clusters, which end at a 0 or with as many as the record counts.
    private bool AddClusters(ReadOnlySpan<byte> record, List<int> data)
    {
        int left = BinaryPrimitives.ReadUInt16BigEndian(record[RecordUnitsAt..]);
        for (int cluster = 0; cluster < MaximumClusters && left > 0; cluster++)
        {
            ReadOnlySpan<byte> words = record[(ClustersAt + (cluster * ClusterSize))..];
            int first = BinaryPrimitives.ReadUInt16BigEndian(words);
            int last = BinaryPrimitives.ReadUInt16BigEndian(words[2..]);
            if (first == 0) { return false; }
            if (!IsUnit(first) || last < first || last >= Units) { return false; }
            int length = Math.Min(left, last - first + 1);
            data.AddRange(Enumerable.Range(first, length));
            left -= length;
        }

        return left == 0;
    }

    private bool IsFolderIn(int unit, int parent)
    {
        ReadOnlySpan<byte> record = UnitAt(unit);
        return record[MarkAt..].StartsWith(Mark) && BinaryPrimitives.ReadUInt16BigEndian(record[ParentAt..]) == parent;
    }

    private bool IsUnit(int unit) => unit * UnitSectors >= OwnSectors && unit < Units;

    private Span<byte> UnitAt(int unit) => _disk.AsSpan(unit * UnitSectors * SectorSize, UnitSectors * SectorSize);

    private int Word(int offset) => BinaryPrimitives.ReadUInt16BigEndian(_disk.AsSpan(offset));

    private static bool IsUsed(ReadOnlySpan<byte> disk, int unit) =>
        (disk[SectorSize + (unit / 8)] & (0x80 >> (unit % 8))) != 0;

    // Whether bytes are a name with only spaces after it.
    private static bool IsName(ReadOnlySpan<byte> bytes)
    {
        ReadOnlySpan<byte> name = bytes.TrimEnd((byte)' ');
        foreach (byte character in name)
        {
            if (!Ti99Directory.IsNameCharacter((char)character)) { return false; }
        }

        return !name.IsEmpty;
    }
}
