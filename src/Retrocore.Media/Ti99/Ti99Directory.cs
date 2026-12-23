// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Ti99;

/// <summary>
///  The index and files of a TI-99/4A's disk.
/// </summary>
/// <remarks>
///  <para>
///   As section 6 of TI's <em>Software Specification for the 99/4 Disk Peripheral</em> has them, and the disk
///   controller's own code, which is in <c>Ti99Disk.asm</c>. Sector 0 has the disk's name, its size and a bit for each
///   sector that is in use. Sector 1 has the sectors of the files' descriptor records, in the order of their names. A
///   record has the file's type and the runs of sectors that the file has. A deleted file's record stays in its sector,
///   which is then free.
///  </para>
/// </remarks>
internal sealed partial class Ti99Directory
{
    /// <summary>
    ///  The bytes in a sector.
    /// </summary>
    internal const int SectorSize = 256;

    /// <summary>
    ///  The first sector that a file can have.
    /// </summary>
    internal const int FirstRecord = 2;

    /// <summary>
    ///  The most files that the index has room for, as a zero ends it.
    /// </summary>
    internal const int MaximumFiles = (SectorSize / 2) - 1;

    /// <summary>
    ///  The most sectors that the map has bits for.
    /// </summary>
    internal const int MaximumSectors = (SectorSize - MapAt) * 8;

    /// <summary>
    ///  Where the count of the disk's sectors is in the first one, two bytes.
    /// </summary>
    internal const int CountAt = 10;

    /// <summary>
    ///  Where the count of a track's sectors is in the first one.
    /// </summary>
    internal const int SectorsPerTrackAt = 12;

    private const int IndexAt = SectorSize;
    private const int MarkAt = 13;
    private const int MapAt = 56;

    // The least that a disk has: 35 tracks of 9 sectors.
    private const int MinimumSectors = 35 * 9;

    private static ReadOnlySpan<byte> Mark => "DSK"u8;

    private readonly byte[] _disk;
    private readonly List<Ti99File> _files = [];

    private Ti99Directory(byte[] disk)
    {
        _disk = disk;
        for (int entry = 0; entry <= MaximumFiles; entry++)
        {
            int place = BinaryPrimitives.ReadUInt16BigEndian(disk.AsSpan(IndexAt + (entry * 2)));
            if (place == 0) { return; }
            if (entry == MaximumFiles || place < FirstRecord || place >= Present || _files.Exists(file => file.Place == place))
            {
                IsDamaged = true;
                return;
            }

            _files.Add(FileAt(place));
        }
    }

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="disk">Its sectors, in TI's order, which are copied. An image can leave off some at the end.</param>
    /// <returns>The disk, or null when they have no index of a TI's.</returns>
    internal static Ti99Directory? Read(ReadOnlySpan<byte> disk)
    {
        if (disk.Length < MinimumSectors * SectorSize || disk.Length % SectorSize != 0)
        {
            return null;
        }

        int count = BinaryPrimitives.ReadUInt16BigEndian(disk[CountAt..]);
        return disk[MarkAt..].StartsWith(Mark) && count is >= MinimumSectors and <= MaximumSectors
            ? new(disk.ToArray())
            : null;
    }

    /// <summary>
    ///  Gets the disk's name.
    /// </summary>
    internal string Name => Text(_disk.AsSpan(0, Ti99File.NameLength));

    /// <summary>
    ///  Gets how many sectors the disk has.
    /// </summary>
    internal int Count => BinaryPrimitives.ReadUInt16BigEndian(_disk.AsSpan(CountAt));

    /// <summary>
    ///  Gets how many of them the image has.
    /// </summary>
    internal int Present => Math.Min(Count, _disk.Length / SectorSize);

    /// <summary>
    ///  Gets whether the index has an entry that is no file's.
    /// </summary>
    internal bool IsDamaged { get; }

    /// <summary>
    ///  Gets the files, in the index's order.
    /// </summary>
    internal IReadOnlyList<Ti99File> Files => _files;

    /// <summary>
    ///  Gets how many sectors the map says are free, of those that the image has.
    /// </summary>
    internal int FreeSectors => Enumerable.Range(FirstRecord, Present - FirstRecord).Count(SaysFree);

    /// <summary>
    ///  Gets the deleted files whose descriptor records are still whole, in sectors that are free.
    /// </summary>
    internal IReadOnlyList<Ti99File> DeletedFiles
    {
        get
        {
            HashSet<int> taken = Taken(but: null);
            return
            [
                .. Enumerable.Range(FirstRecord, Present - FirstRecord)
                    .Where(sector => !taken.Contains(sector))
                    .Select(FileAt)
                    .Where(IsRecord)
            ];
        }
    }

    /// <summary>
    ///  Gets a disk's sectors.
    /// </summary>
    /// <returns>A copy of them.</returns>
    internal byte[] ToSectors() => [.. _disk];

    /// <summary>
    ///  Tells whether the map says that a sector is free.
    /// </summary>
    /// <param name="sector">The sector, one that the disk has.</param>
    /// <returns>Whether it does.</returns>
    internal bool SaysFree(int sector) => (_disk[MapAt + (sector / 8)] & (1 << (sector % 8))) == 0;

    /// <summary>
    ///  Says what is wrong with a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>What is wrong, or null for nothing.</returns>
    internal string? ProblemOf(Ti99File file)
    {
        (IReadOnlyList<int> sectors, bool isWhole) = file.Sectors(Count);
        if (!isWhole)
        {
            return "Its descriptor record is damaged: it does not say where all of the file's sectors are.";
        }

        if (sectors.Contains(file.Place) || sectors.Distinct().Count() != sectors.Count)
        {
            return "Its descriptor record is damaged: it has a sector twice.";
        }

        return sectors.Any(sector => sector >= Present) ? "It has sectors past the end of the image." : null;
    }

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="file">The file, with nothing wrong.</param>
    /// <returns>Its bytes, up to where its records end.</returns>
    internal byte[] ReadFile(Ti99File file)
    {
        byte[] contents = new byte[file.Length];
        int offset = 0;
        foreach (int sector in file.Sectors(Count).Sectors)
        {
            int length = Math.Min(SectorSize, contents.Length - offset);
            if (length <= 0) { break; }
            _disk.AsSpan(sector * SectorSize, length).CopyTo(contents.AsSpan(offset));
            offset += length;
        }

        return contents;
    }

    /// <summary>
    ///  Gives characters as text, without the spaces or zeros after them, and with a question mark for each that is not one.
    /// </summary>
    /// <param name="characters">The characters.</param>
    /// <returns>The text.</returns>
    internal static string Text(ReadOnlySpan<byte> characters)
    {
        characters = characters.TrimEnd([(byte)' ', (byte)0]);
        Span<char> text = stackalloc char[characters.Length];
        for (int index = 0; index < characters.Length; index++)
        {
            byte character = characters[index];
            text[index] = character is >= (byte)' ' and < 0x7F ? (char)character : '?';
        }

        return text.ToString();
    }

    private Ti99File FileAt(int place) => new(place, _disk.AsMemory(place * SectorSize, SectorSize));

    // Whether a free sector is a deleted file's descriptor record, and not some of a file's contents.
    private bool IsRecord(Ti99File file)
    {
        const byte NoFlags = 0x64;
        ReadOnlySpan<byte> bytes = file.Bytes.Span;
        ReadOnlySpan<byte> name = bytes[..Ti99File.NameLength].TrimEnd((byte)' ');
        if (name.IsEmpty || (file.Flags & NoFlags) != 0 || bytes[Ti99File.NameLength] != 0 || bytes[Ti99File.NameLength + 1] != 0)
        {
            return false;
        }

        foreach (byte character in name)
        {
            if (character is <= (byte)' ' or >= 0x7F) { return false; }
        }

        return file.Allocated != 0
            && bytes[Ti99File.RecordsPerSectorAt] == file.Type.RecordsPerSector
            && ProblemOf(file) is null;
    }

    // The sectors that are not free, by the map or because a file has them, whatever the map says.
    private HashSet<int> Taken(Ti99File? but)
    {
        HashSet<int> taken = [.. Enumerable.Range(0, Present).Where(sector => !SaysFree(sector))];
        foreach (Ti99File file in _files)
        {
            if (file.Place != but?.Place) { taken.UnionWith(SectorsOf(file)); }
        }

        return taken;
    }

    /// <summary>
    ///  Gets the sectors that a file has, its descriptor record's first.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The sectors.</returns>
    internal IReadOnlyList<int> SectorsOf(Ti99File file) => [file.Place, .. file.Sectors(Count).Sectors];
}
