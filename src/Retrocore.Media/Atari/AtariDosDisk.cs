// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Atari;

/// <summary>
///  A disk of Atari DOS 2, in single, enhanced (DOS 2.5) or double density, or of MyDOS, whose files can be read and
///  changed. One of DOS 1 is read.
/// </summary>
/// <remarks>
///  <para>
///   Sectors 1 to 3 start the machine, and say where <c>DOS.SYS</c> is. Sector 360 is the table of contents: a 2, how
///   many sectors files can have, how many of them are free, and from byte 10 a bit for each sector from 0, set when it
///   is free. Sectors 361 to 368 are the directory, of eight 16-byte entries each: flags, a count of sectors, the first
///   sector, and the name in eight characters and three. An entry never used ends it. A file's sectors are 125 bytes of
///   data, or 253 in double density, then the entry's number in six bits and the next sector in ten, and the count of
///   the sector's bytes. In double density only the first 128 bytes of the table and of the directory's sectors are
///   used. (<em>Inside Atari DOS</em>, chapter 2, and the SDK's <c>Dos2</c> sources.)
///  </para>
///  <para>
///   DOS 2.5 formats a 1050's disk to 1,040 sectors, of which files have 1,010, to number 1023: not 720, which programs
///   use without it. The map goes on in sector 1024. Its first 84 bytes are those of sector 360 for sectors 48 to 719,
///   the next 38 are for 720 to 1023, and then there is the count of those that are free, which sector 360's count
///   leaves out. A file with one of these is hidden from DOS 2.0 by its flags. (The DOS 2.5 manual's technical notes, and
///   the disks that DOS 2.5 makes in an emulated 1050.) Some disks of the kind count sector 720 too, for 1,011.
///  </para>
///  <para>
///   MyDOS's disks have up to 65,535 sectors, and 720 is one of those for files. The table's first byte is 2 on a disk
///   of up to 943 sectors in single density, or 1,023 in double, whose table is one sector, all of it used. On others it
///   is 2 and how many times 256 bytes the table has: one sector each in double density, and two in single. The map goes
///   on from sector 360 in 359, and so on down. An entry with the flag <c>$10</c> is a directory, eight sectors in a row
///   like the disk's own. On a disk whose first byte is over 2, MyDOS writes a file with the flag <c>$04</c>, whose sectors
///   have the next one's number in 16 bits, and not the entry's. (The <em>MYDOS Version 4 Technical User Guide</em>,
///   part VII, and the disks that MyDOS 4.53 formats and writes on an emulated Atari 800.)
///  </para>
/// </remarks>
internal sealed partial class AtariDosDisk
{
    /// <summary>
    ///  The most files that a directory has.
    /// </summary>
    internal const int MaximumFiles = 64;

    /// <summary>
    ///  The sector that has the table of contents.
    /// </summary>
    internal const int TableSector = 360;

    /// <summary>
    ///  The sector that has DOS 2.5's second table.
    /// </summary>
    internal const int SecondTableSector = 1024;

    /// <summary>
    ///  The directory's first sector.
    /// </summary>
    internal const int FirstDirectorySector = 361;

    /// <summary>
    ///  How many sectors the directory has.
    /// </summary>
    internal const int DirectorySectors = 8;

    /// <summary>
    ///  How many sectors start the machine.
    /// </summary>
    internal const int BootSectors = 3;

    /// <summary>
    ///  The first sector that DOS 2.0 does not use.
    /// </summary>
    internal const int FirstHidden = 720;

    /// <summary>
    ///  The file that the machine starts.
    /// </summary>
    internal const string SystemName = "DOS.SYS";

    /// <summary>
    ///  The most sectors of a MyDOS disk.
    /// </summary>
    internal const int MaximumSectors = 65535;

    // The sectors that files can have: of DOS 1, of DOS 2, of MyDOS, which has sector 720 as well, and of DOS 2.5.
    private const int Dos1Total = 709;
    private const int Dos2Total = 707;
    private const int MyDosTotal = 708;
    private const int EnhancedTotal = 1010;

    // The most sectors that a file's sector can say with the file's number, and how many of a table MyDOS counts as one.
    private const int LastShort = 1023;
    private const int TableUnit = 256;

    private const int MaximumDepth = 32;

    private const int SmallSector = 128;
    private const int EntrySize = 16;
    private const int EntriesPerSector = SmallSector / EntrySize;
    private const int MainLength = 8;
    private const int NameLength = 11;

    // The table's fields, and the second's.
    private const int TotalField = 1;
    private const int FreeField = 3;
    private const int MapField = 10;
    private const int FirstCopied = 48;
    private const int CopiedLength = 84;
    private const int HiddenFreeField = 122;

    // The number of a file and the next sector's high bits, and the count of a sector's bytes, from a sector's end.
    private const int LinkField = 3;
    private const int CountField = 1;

    private readonly AtariDisk _disk;
    private readonly byte[] _table;

    // How many sectors the table has, down from sector 360, and how many bytes of each.
    private readonly int _tableSectors;
    private readonly int _tablePart;

    private AtariDosDisk(AtariDisk disk, bool isMyDos)
    {
        _disk = disk;
        IsMyDos = isMyDos;
        byte[] first = new byte[disk.SectorSize];
        disk.ReadSector(TableSector, first);
        _tableSectors = isMyDos ? TableSectorsOf(first[0], disk.SectorSize) : 1;
        _tablePart = isMyDos ? disk.SectorSize : SmallSector;
        _table = new byte[_tableSectors * _tablePart];
        for (int index = 0; index < _tableSectors; index++)
        {
            Load(TableSector - index, _table.AsSpan(index * _tablePart, _tablePart));
        }

        Total = BinaryPrimitives.ReadUInt16LittleEndian(_table.AsSpan(TotalField));
    }

    /// <summary>
    ///  Gets the disk.
    /// </summary>
    internal AtariDisk Disk => _disk;

    /// <summary>
    ///  Gets how many sectors files can have.
    /// </summary>
    internal int Total { get; }

    /// <summary>
    ///  Gets whether the disk is one of DOS 1's, which has other sectors in use.
    /// </summary>
    internal bool IsDos1 => _table[0] == 1;

    /// <summary>
    ///  Gets whether the disk is one of DOS 2.5's with more sectors than DOS 2.0 uses.
    /// </summary>
    internal bool IsEnhanced => _table[0] == 2
        && Total is EnhancedTotal or EnhancedTotal + 1
        && _disk.SectorSize == SmallSector
        && _disk.SectorCount >= SecondTableSector;

    /// <summary>
    ///  Gets whether the disk is one of MyDOS's, or one of Atari's that MyDOS made a directory on.
    /// </summary>
    internal bool IsMyDos { get; }

    /// <summary>
    ///  Gets the first sector of the table of contents, whose last is sector 360.
    /// </summary>
    internal int FirstTableSector => TableSector + 1 - _tableSectors;

    /// <summary>
    ///  Gets how many sectors the disk says are free.
    /// </summary>
    internal int FreeSectors => BinaryPrimitives.ReadUInt16LittleEndian(_table.AsSpan(FreeField))
        + (IsEnhanced ? BinaryPrimitives.ReadUInt16LittleEndian(SecondTable().AsSpan(HiddenFreeField)) : 0);

    /// <summary>
    ///  Gets how many of a file's bytes go in a sector.
    /// </summary>
    internal int DataSize => _disk.SectorSize - LinkField;

    /// <summary>
    ///  Gets the files, in the directory's order, each directory's after it.
    /// </summary>
    internal IReadOnlyList<AtariDosFile> Files => [.. Entries().Where(file => (file.Flags & AtariDosFile.Deleted) == 0)];

    /// <summary>
    ///  Gets the entries of deleted files, which have all but their flags. Each is given those of a file that the disk's
    ///  DOS writes.
    /// </summary>
    internal IReadOnlyList<AtariDosFile> DeletedEntries =>
    [
        .. Entries()
            .Where(file => (file.Flags & AtariDosFile.Deleted) != 0)
            .Select(file => file with { Flags = (byte)(AtariDosFile.Deleted | WrittenFlags) })
    ];

    // The flags that say how the disk's DOS writes a file.
    private int WrittenFlags => IsLarge ? AtariDosFile.Dos2 | AtariDosFile.Long : AtariDosFile.Dos2;

    // Whether MyDOS writes the disk's files with whole numbers.
    private bool IsLarge => IsMyDos && _table[0] > 2;

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="disk">The disk, which the changes are made to.</param>
    /// <returns>What it has, or null when its sector 360 is not DOS's.</returns>
    internal static AtariDosDisk? Read(AtariDisk disk)
    {
        if (disk.SectorCount < FirstDirectorySector + DirectorySectors) { return null; }
        byte[] table = new byte[disk.SectorSize];
        disk.ReadSector(TableSector, table);
        int total = BinaryPrimitives.ReadUInt16LittleEndian(table.AsSpan(TotalField));
        bool enhanced = disk.SectorSize == SmallSector && disk.SectorCount >= SecondTableSector;
        switch (table[0], total)
        {
            case (1, Dos1Total):
                return new(disk, isMyDos: false);
            case (2, EnhancedTotal or EnhancedTotal + 1) when enhanced:
            case (2, Dos2Total):
                // MyDOS makes directories on Atari's disks too.
                AtariDosDisk dos = new(disk, isMyDos: false);
                return dos.Files.Any(file => file.IsDirectory && dos.IsDirectorySound(file)) ? new(disk, isMyDos: true) : dos;
            case (2, MyDosTotal):
                return new(disk, isMyDos: true);
            default:
                return MyDosSectors(table[0], total, disk) == 0 ? null : new(disk, isMyDos: true);
        }
    }

    // The sectors that MyDOS formatted, or 0 when the table is not one that it writes on a disk of the size: all the
    // disk's, or fewer. MyDOS before 4.50 could count a disk's sectors some 200 wrong, says the documentation of the VTOC
    // Fixer that comes with it.
    private static int MyDosSectors(byte kind, int total, AtariDisk disk)
    {
        const int Wrong = 256;
        if (disk.SectorCount > MaximumSectors || kind < 2) { return 0; }
        int sectors = total + BootSectors + DirectorySectors + TableSectorsOf(kind, disk.SectorSize);
        if (kind > 2 && kind == KindOf(disk.SectorCount, disk.SectorSize) && Math.Abs(sectors - disk.SectorCount) <= Wrong)
        {
            return disk.SectorCount;
        }

        bool isSize = sectors == disk.SectorCount || (sectors >= FirstHidden && sectors < disk.SectorCount);
        return isSize && kind == KindOf(sectors, disk.SectorSize) ? sectors : 0;
    }

    // The table's first byte that MyDOS gives a disk of a size, and the sectors of a table with such a byte.
    private static int KindOf(int sectors, int size)
    {
        int bytes = MapField + (sectors / 8) + 1;
        return sectors <= LastShort && bytes <= size ? 2 : 2 + ((bytes + TableUnit - 1) / TableUnit);
    }

    private static int TableSectorsOf(byte kind, int size) => kind <= 2 ? 1 : (kind - 2) * (TableUnit / size);

    // The last sector that files can have.
    private int LastSector
    {
        get
        {
            int last = (_table[0], Total) switch
            {
                _ when IsEnhanced => SecondTableSector - 1,
                (1, _) or (2, Dos2Total) => FirstHidden - 1,
                (2, MyDosTotal) => FirstHidden,
                _ => MyDosSectors(_table[0], Total, _disk)
            };

            return Math.Min(_disk.SectorCount, last);
        }
    }

    /// <summary>
    ///  Gets whether the disk's table says that a sector is free for a file.
    /// </summary>
    /// <param name="sector">The sector, from 1.</param>
    /// <returns>Whether it does.</returns>
    internal bool SaysFree(int sector)
    {
        if (!IsForFiles(sector)) { return false; }
        (byte[] table, int index) = Bit(sector);
        return (table[index] & (0x80 >> (sector % 8))) != 0;
    }

    /// <summary>
    ///  Gets whether a sector is one that the disk's table is for.
    /// </summary>
    /// <param name="sector">The sector, from 1.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsForFiles(int sector) => sector > (IsDos1 ? 1 : BootSectors)
        && sector <= LastSector
        && !(Total == EnhancedTotal && IsEnhanced && sector == FirstHidden)
        && (sector < FirstTableSector || sector >= FirstDirectorySector + DirectorySectors);

    // Whether a directory is as MyDOS makes them, eight sectors that files can have, and not so deep that only a damaged
    // disk's would be.
    private bool IsDirectorySound(AtariDosFile file) => file.Count == DirectorySectors
        && file.Parent.AsSpan().Count('/') < MaximumDepth
        && Enumerable.Range(file.Start, DirectorySectors).All(IsForFiles);

    /// <summary>
    ///  Finds the sectors that a file has.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The sectors, as far as they can be followed, and what stops that, or null at the file's end.</returns>
    internal (IReadOnlyList<int> Sectors, string? Problem) SectorsOf(AtariDosFile file)
    {
        if (file.IsLine) { return ([], null); }
        if (file.IsOther) { return ([], "It is not a file of Atari's DOS or MyDOS, and is not read."); }
        if (file.IsDirectory)
        {
            return IsDirectorySound(file)
                ? ([.. Enumerable.Range(file.Start, DirectorySectors)], null)
                : ([], $"It is not {DirectorySectors} sectors that files can have, from {file.Start}, so its files are not read.");
        }

        List<int> sectors = [];
        HashSet<int> seen = [];
        byte[] data = new byte[_disk.SectorSize];
        int next = file.Start;
        do
        {
            if (!IsForFiles(next))
            {
                return (sectors, $"It goes on in sector {next}, which is not one for files.");
            }

            if (!seen.Add(next)) { return (sectors, $"It comes back to sector {next}."); }
            _disk.ReadSector(next, data);
            if (!file.IsLong && data[^LinkField] >> 2 != file.Place)
            {
                return (sectors, $"It goes on in sector {next}, which is not its own.");
            }

            sectors.Add(next);
            if (Bytes(file, data) > DataSize)
            {
                return (sectors, $"Sector {next} counts more bytes than it holds.");
            }

            next = ((file.IsLong ? data[^LinkField] : data[^LinkField] & 3) << 8) | data[^(LinkField - 1)];
        }
        while (next != 0);

        return (sectors, null);
    }

    /// <summary>
    ///  Reads a file's bytes.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="InvalidDataException">Its sectors cannot all be followed.</exception>
    internal byte[] ReadFile(AtariDosFile file)
    {
        (IReadOnlyList<int> sectors, string? problem) = SectorsOf(file);
        if (problem is not null) { throw new InvalidDataException(problem); }
        List<byte> contents = [with(capacity: sectors.Count * DataSize)];
        byte[] data = new byte[_disk.SectorSize];
        foreach (int sector in sectors)
        {
            _disk.ReadSector(sector, data);
            contents.AddRange(data.AsSpan(0, Bytes(file, data)));
        }

        return [.. contents];
    }

    // How many bytes a file's sector has. DOS 1 counts them only in one that is not full, whose top bit is then set.
    private int Bytes(AtariDosFile file, ReadOnlySpan<byte> data)
    {
        byte count = data[^CountField];
        if ((file.Flags & AtariDosFile.Dos2) != 0) { return count; }
        return count >= 0x80 ? count & 0x7F : DataSize;
    }

    // The entries of the disk's directory, and of each directory in it after its own.
    private List<AtariDosFile> Entries()
    {
        List<AtariDosFile> found = [];
        HashSet<string> paths = [];
        HashSet<int> seen = [];
        AddFrom(FirstDirectorySector, "");
        return found;

        void AddFrom(int home, string parent)
        {
            // One that shares a sector with another is not one of its own.
            int[] own = [.. Enumerable.Range(home, DirectorySectors)];
            if (own.Any(seen.Contains)) { return; }
            seen.UnionWith(own);
            foreach (AtariDosFile file in EntriesOf(home, parent))
            {
                found.Add(file);
                if ((file.Flags & AtariDosFile.Deleted) != 0) { continue; }

                // A second file of the same name has a number after it, as the volume lists it.
                string path = file.Path;
                for (int number = 2; !paths.Add(path); number++) { path = $"{file.Path}#{number}"; }
                if (IsMyDos && file.IsDirectory && IsDirectorySound(file)) { AddFrom(file.Start, $"{path}/"); }
            }
        }
    }

    private IEnumerable<AtariDosFile> EntriesOf(int home, string parent)
    {
        byte[] sector = new byte[_disk.SectorSize];
        for (int place = 0; place < MaximumFiles; place++)
        {
            int offset = place % EntriesPerSector * EntrySize;
            if (offset == 0)
            {
                _disk.ReadSector(home + (place / EntriesPerSector), sector);
            }

            byte[] entry = sector[offset..(offset + EntrySize)];
            if (entry[0] == 0) { yield break; }
            string name = Text(entry.AsSpan(EntrySize - NameLength));
            yield return new(
                place,
                entry[0],
                IsMyDos ? name.Replace('/', '?') : name,
                BinaryPrimitives.ReadUInt16LittleEndian(entry.AsSpan(1)),
                BinaryPrimitives.ReadUInt16LittleEndian(entry.AsSpan(3)))
            {
                Home = home,
                Parent = parent
            };
        }
    }

    // A name as DOS writes it, with what DOS lets no name have as it is: many disks have lines of text as entries. A
    // character in inverse video, or a graphic one, shows as another. An entry whose name is all blanks is a blank.
    private static string Text(ReadOnlySpan<byte> name)
    {
        Span<char> text = stackalloc char[NameLength];
        for (int index = 0; index < NameLength; index++)
        {
            int character = name[index] & 0x7F;
            text[index] = character is >= ' ' and < 0x7F ? (char)character : '?';
        }

        string main = text[..MainLength].TrimEnd(' ').ToString();
        string extension = text[MainLength..].TrimEnd(' ').ToString();
        return extension.Length != 0 ? $"{main}.{extension}" : main.Length != 0 ? main : " ";
    }

    // The table with a sector's bit, and the place of its byte.
    private (byte[] Table, int Index) Bit(int sector) => sector < FirstHidden || !IsEnhanced
        ? (_table, MapField + (sector / 8))
        : (SecondTable(), CopiedLength + ((sector - FirstHidden) / 8));

    private byte[]? _second;

    private byte[] SecondTable()
    {
        if (_second is { } read) { return read; }
        _second = new byte[SmallSector];
        Load(SecondTableSector, _second);
        return _second;
    }

    // Reads the bytes of a sector that a table has: the first 128, or all of MyDOS's.
    private void Load(int sector, Span<byte> table)
    {
        byte[] data = new byte[_disk.SectorSize];
        _disk.ReadSector(sector, data);
        data.AsSpan(0, table.Length).CopyTo(table);
    }
}
