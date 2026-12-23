// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Atari;

/// <summary>
///  A disk of Atari DOS 2, in single, enhanced (DOS 2.5) or double density, whose files can be read and changed. One of
///  DOS 1 is read.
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
///   the disks that DOS 2.5 makes in an emulated 1050.)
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

    // The sectors that files can have: of DOS 1, of DOS 2, of MyDOS, which has sector 720 as well, and of DOS 2.5.
    private const int Dos1Total = 709;
    private const int Dos2Total = 707;
    private const int MyDosTotal = 708;
    private const int EnhancedTotal = 1010;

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
    private readonly byte[] _table = new byte[SmallSector];

    private AtariDosDisk(AtariDisk disk)
    {
        _disk = disk;
        Load(TableSector, _table);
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
    internal bool IsEnhanced => Total == EnhancedTotal;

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
    ///  Gets the files, in the directory's order.
    /// </summary>
    internal IReadOnlyList<AtariDosFile> Files => [.. Entries().Where(file => (file.Flags & AtariDosFile.Deleted) == 0)];

    /// <summary>
    ///  Gets the entries of deleted files, which have all but their flags. Each is given those of a file of DOS 2.
    /// </summary>
    internal IReadOnlyList<AtariDosFile> DeletedEntries =>
    [
        .. Entries()
            .Where(file => (file.Flags & AtariDosFile.Deleted) != 0)
            .Select(file => file with { Flags = AtariDosFile.Deleted | AtariDosFile.Dos2 })
    ];

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="disk">The disk, which the changes are made to.</param>
    /// <returns>What it has, or null when its sector 360 is not DOS's.</returns>
    internal static AtariDosDisk? Read(AtariDisk disk)
    {
        if (disk.SectorCount < FirstDirectorySector + DirectorySectors) { return null; }
        AtariDosDisk dos = new(disk);
        return (dos._table[0], dos.Total) switch
        {
            (1, Dos1Total) or (2, Dos2Total or MyDosTotal) => dos,
            (2, EnhancedTotal) when disk.SectorSize == SmallSector && disk.SectorCount >= SecondTableSector => dos,
            _ => null
        };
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
        && sector < (IsEnhanced ? SecondTableSector : Total == MyDosTotal ? FirstHidden + 1 : FirstHidden)
        && sector <= _disk.SectorCount
        && !(IsEnhanced && sector == FirstHidden)
        && sector is < TableSector or >= FirstDirectorySector + DirectorySectors;

    /// <summary>
    ///  Finds the sectors that a file has.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The sectors, as far as they can be followed, and what stops that, or null at the file's end.</returns>
    internal (IReadOnlyList<int> Sectors, string? Problem) SectorsOf(AtariDosFile file)
    {
        if (file.IsLine) { return ([], null); }
        if (file.IsOther)
        {
            return ([], "It is not a file of Atari's DOS, such as a directory of MyDOS's, and is not read.");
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
            if (data[^LinkField] >> 2 != file.Place)
            {
                return (sectors, $"It goes on in sector {next}, which is not its own.");
            }

            sectors.Add(next);
            if (Bytes(file, data) > DataSize)
            {
                return (sectors, $"Sector {next} counts more bytes than it holds.");
            }

            next = ((data[^LinkField] & 3) << 8) | data[^(LinkField - 1)];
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

    private IEnumerable<AtariDosFile> Entries()
    {
        byte[] sector = new byte[_disk.SectorSize];
        for (int place = 0; place < MaximumFiles; place++)
        {
            int offset = place % EntriesPerSector * EntrySize;
            if (offset == 0)
            {
                _disk.ReadSector(FirstDirectorySector + (place / EntriesPerSector), sector);
            }

            byte[] entry = sector[offset..(offset + EntrySize)];
            if (entry[0] == 0) { yield break; }
            yield return new(
                place,
                entry[0],
                Text(entry.AsSpan(EntrySize - NameLength)),
                BinaryPrimitives.ReadUInt16LittleEndian(entry.AsSpan(1)),
                BinaryPrimitives.ReadUInt16LittleEndian(entry.AsSpan(3)));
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

    // Reads the first 128 bytes of a sector, which are all that the tables have.
    private void Load(int sector, byte[] table)
    {
        byte[] data = new byte[_disk.SectorSize];
        _disk.ReadSector(sector, data);
        data.AsSpan(0, SmallSector).CopyTo(table);
    }
}
