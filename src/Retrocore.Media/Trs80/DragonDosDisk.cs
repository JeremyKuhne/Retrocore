// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media.Trs80;

/// <summary>
///  A disk in the file system of DragonDOS, Dragon Data's for the Dragon 32 and 64: 40 or 80 tracks of 18 256-byte
///  sectors on one side or two.
/// </summary>
/// <remarks>
///  <para>
///   A sector's number counts from the disk's first, both sides of a track before the next track. Track 20's first side
///   is the directory, and track 16's has a copy that DragonDOS brings up to date (<c>DIRSYN</c>). Its sectors 1 and 2 are
///   the map: a bit for each sector, 1,440 to a sector, set where it is free. Sector 1 ends in the tracks, the sectors on
///   a track with both sides, and the complement of each, by which the DOS knows its disk (<c>DRVINF</c>).
///  </para>
///  <para>
///   Sectors 3 to 18 have ten 25-byte entries each: the attributes, the name's eight characters and the extension's three
///   with zeros after them, four extents of a first sector and a count, and the bytes used in the last sector, 0 for all.
///   A file with more extents has the number of another entry there instead, which has seven of them. The layout is that
///   of the ROM's source, DragonDosEquates.asm, and what is written is what its routines write,
///   but for their mistakes.
///  </para>
/// </remarks>
internal sealed class DragonDosDisk
{
    /// <summary>
    ///  A sector's bytes.
    /// </summary>
    internal const int SectorSize = 256;

    /// <summary>
    ///  The sectors on a side of a track.
    /// </summary>
    internal const int SideSectors = 18;

    private const int DirectoryTrack = 20;
    private const int CopyTrack = 16;
    private const int MostTracks = 80;
    private const int MapSectors = 1440;
    private const int MapEnd = 252;
    private const int EntrySize = 25;
    private const int EntriesPerSector = 10;
    private const int EntryCount = 160;

    // DragonDOS reads the entries from the 129th on from the wrong place, so no file is put there.
    private const int UsableEntries = 128;
    private const int NameLength = 8;
    private const int NameAndExtension = 11;
    private const int FirstExtents = 12;
    private const int MoreExtents = 1;
    private const int CountPlace = 24;
    private const int MostInExtent = 255;

    private const byte Unused = 0x80;
    private const byte HasMore = 0x20;
    private const byte End = 0x08;
    private const byte Protected = 0x02;
    private const byte GoesOn = 0x01;

    // What the controller's format leaves in every sector's data.
    private const byte Filler = 0xE5;

    private readonly byte[] _sectors;
    private readonly bool _hasCopy;

    // Whether the copy's sectors are kept from files, whatever is in them now: DragonDOS writes there without a look.
    private readonly bool _keepsCopy;

    private DragonDosDisk(byte[] sectors, int sides)
    {
        _sectors = sectors;
        Sides = sides;
        Directory = DirectoryTrack * TrackSectors;
        Copy = CopyTrack * TrackSectors;
        Files = [.. Entries(deleted: false)];
        ReadOnlySpan<byte> map = Sector(Directory);
        ReadOnlySpan<byte> copy = Sector(Copy);
        _keepsCopy = !Files.SelectMany(file => file.Sectors()).Any(sector => IsIn(sector, Copy));
        _hasCopy = _keepsCopy && copy[MapEnd..].SequenceEqual(map[MapEnd..]);

        // DSKINIT's map of one side with 80 tracks has only the first 40 free, though the disk has the others.
        int half = MapSectors / 2;
        bool isHalf = sides == 1
            && Count > half
            && !Enumerable.Range(half, Count - half).Any(IsFree)
            && !Files.SelectMany(file => file.Sectors()).Any(sector => sector >= half);

        Mapped = isHalf ? half : Count;
    }

    /// <summary>
    ///  Gets the disk's sides.
    /// </summary>
    internal int Sides { get; }

    /// <summary>
    ///  Gets the sectors on a track, with both sides'.
    /// </summary>
    internal int TrackSectors => Sides * SideSectors;

    /// <summary>
    ///  Gets the disk's sectors.
    /// </summary>
    internal int Count => _sectors.Length / SectorSize;

    /// <summary>
    ///  Gets how many of the sectors, from the first, the map has as the file system's.
    /// </summary>
    internal int Mapped { get; }

    /// <summary>
    ///  Gets the directory's first sector.
    /// </summary>
    internal int Directory { get; }

    /// <summary>
    ///  Gets the first sector of the directory's copy.
    /// </summary>
    internal int Copy { get; }

    /// <summary>
    ///  Gets the files, in the directory's order, as they were when the disk was read.
    /// </summary>
    internal IReadOnlyList<DragonDosFile> Files { get; }

    /// <summary>
    ///  Gets the tracks and sides of a disk from a sector that starts a directory.
    /// </summary>
    /// <param name="map">The sector.</param>
    /// <returns>The tracks and sides, or null when it is not DragonDOS's.</returns>
    internal static (int Tracks, int Sides)? Shape(ReadOnlySpan<byte> map)
    {
        byte tracks = map[MapEnd];
        byte sectors = map[MapEnd + 1];
        bool isOwn = tracks is > DirectoryTrack and <= MostTracks
            && sectors is SideSectors or (2 * SideSectors)
            && map[MapEnd + 2] == (byte)~tracks
            && map[MapEnd + 3] == (byte)~sectors;

        return isOwn ? (tracks, sectors / SideSectors) : null;
    }

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="sectors">Its sectors, by number.</param>
    /// <param name="sides">Its sides.</param>
    /// <returns>The disk, or null when it is not DragonDOS's.</returns>
    internal static DragonDosDisk? Read(ReadOnlySpan<byte> sectors, int sides)
    {
        int directory = DirectoryTrack * sides * SideSectors * SectorSize;
        if (sectors.Length < directory + (SideSectors * SectorSize)) { return null; }
        return Shape(sectors.Slice(directory, SectorSize)) is { } shape
            && shape.Sides == sides
            && sectors.Length == shape.Tracks * sides * SideSectors * SectorSize
                ? new(sectors.ToArray(), sides)
                : null;
    }

    /// <summary>
    ///  Makes an empty disk, as <c>DSKINIT</c> does, though that has only the first 40 of 80 tracks on one side free.
    /// </summary>
    /// <param name="tracks">Its tracks, 40 or 80.</param>
    /// <param name="sides">Its sides.</param>
    /// <returns>Its sectors, by number.</returns>
    internal static byte[] Create(int tracks, int sides)
    {
        int perTrack = sides * SideSectors;
        byte[] sectors = new byte[tracks * perTrack * SectorSize];
        sectors.AsSpan().Fill(Filler);
        foreach (int track in (int[])[CopyTrack, DirectoryTrack])
        {
            Span<byte> directory = sectors.AsSpan(track * perTrack * SectorSize, SideSectors * SectorSize);
            directory.Clear();
            ReadOnlySpan<byte> shape = [(byte)tracks, (byte)perTrack, (byte)~tracks, (byte)~perTrack];
            shape.CopyTo(directory[MapEnd..]);
            for (int sector = 0; sector < tracks * perTrack; sector++) { Mark(directory, sector, free: true); }
            for (int sector = 0; sector < SideSectors; sector++)
            {
                Mark(directory, (CopyTrack * perTrack) + sector, free: false);
                Mark(directory, (DirectoryTrack * perTrack) + sector, free: false);
            }

            for (int entry = 0; entry < EntryCount; entry++) { directory[EntryPlace(entry)] = Unused | End | GoesOn; }
        }

        return sectors;
    }

    /// <summary>
    ///  Gets whether the map says that a sector is free.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether it does.</returns>
    internal bool IsFree(int sector)
    {
        (int part, int bit) = Math.DivRem(sector, MapSectors);
        return (Sector(Directory + part)[bit / 8] >> (bit % 8) & 1) != 0;
    }

    /// <summary>
    ///  Gets whether a sector is the directory's, or its copy's.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsDirectory(int sector) => IsIn(sector, Directory) || (_keepsCopy && IsIn(sector, Copy));

    /// <summary>
    ///  Says in the map whether sectors are free.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <param name="free">Whether they are.</param>
    internal void Mark(IEnumerable<int> sectors, bool free)
    {
        foreach (int sector in sectors) { Mark(_sectors.AsSpan(Directory * SectorSize), sector, free); }
    }

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>Its bytes, with a program's header.</returns>
    /// <exception cref="InvalidDataException">Its entries are damaged.</exception>
    internal byte[] Contents(DragonDosFile file)
    {
        if (file.Problem is { } problem) { throw new InvalidDataException(problem); }
        List<byte> bytes = [];
        foreach (int sector in file.Sectors()) { bytes.AddRange(Sector(sector)); }
        return [.. bytes.Take(file.Length)];
    }

    /// <summary>
    ///  Writes a file.
    /// </summary>
    /// <param name="name">Its name.</param>
    /// <param name="extension">Its extension, or empty.</param>
    /// <param name="isProtected">Whether it is protected.</param>
    /// <param name="bytes">Its contents.</param>
    /// <param name="replaced">The file that it takes the place and name of, or null for none.</param>
    /// <param name="isBad">Whether a sector cannot be used.</param>
    /// <exception cref="IOException">It does not fit. The disk is then not one to keep.</exception>
    internal void Write(string name, string extension, bool isProtected, ReadOnlySpan<byte> bytes, DragonDosFile? replaced, Func<int, bool> isBad)
    {
        if (replaced is not null) { Delete(replaced); }
        List<(int Start, int Count)> extents = Allocate((bytes.Length + SectorSize - 1) / SectorSize, replaced, isBad);
        int at = 0;
        foreach (int sector in extents.SelectMany(extent => Enumerable.Range(extent.Start, extent.Count)))
        {
            ReadOnlySpan<byte> data = bytes[at..Math.Min(bytes.Length, at + SectorSize)];
            data.CopyTo(_sectors.AsSpan(sector * SectorSize));
            at += SectorSize;
        }

        // One that goes on is never the disk's entry 0, as that number says a file has no more. A replaced file's name
        // stays as its entry has it, since an extension can be zeros or spaces there.
        int number = replaced?.Entries[0] ?? FreeEntry(from: 0);
        byte[] was = Entry(number).Slice(1, NameAndExtension).ToArray();
        Span<byte> entry = Use(number);
        if (replaced is null) { Name(entry, name, extension); }
        else { was.CopyTo(entry[1..]); }

        entry[0] = isProtected ? Protected : (byte)0;
        int place = FirstExtents;
        int left = 4;
        foreach ((int start, int count) in extents)
        {
            if (left == 0)
            {
                int next = FreeEntry(from: 1);
                entry[0] |= HasMore;
                entry[CountPlace] = (byte)next;
                entry = Use(next);
                entry[0] = GoesOn;
                (place, left) = (MoreExtents, 7);
            }

            (entry[place], entry[place + 1], entry[place + 2]) = ((byte)(start >> 8), (byte)start, (byte)count);
            place += 3;
            left--;
        }

        entry[CountPlace] = (byte)bytes.Length;
    }

    /// <summary>
    ///  Deletes a file: its entries are marked as <c>KILL</c> marks them, and its sectors are free, but for what
    ///  another file or the directory has too.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>KILL</c> does not look for others, and for sectors past the first 1,440 changes the wrong one instead of the map.
    ///  </para>
    /// </remarks>
    /// <param name="file">The file.</param>
    internal void Delete(DragonDosFile file)
    {
        HashSet<int> others = Others(file);
        others.UnionWith(Enumerable.Range(Directory, SideSectors));
        others.UnionWith(Enumerable.Range(Copy, SideSectors));
        Mark(file.Sectors().Where(sector => !others.Contains(sector)), free: true);

        // On a damaged disk another file can go on in the same entry.
        IEnumerable<int> shared = Files.Where(other => other.Entries[0] != file.Entries[0]).SelectMany(other => other.Entries);
        foreach (int entry in file.Entries.Except(shared)) { Entry(entry)[0] = Unused | GoesOn; }
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">Its new name.</param>
    /// <param name="extension">Its new extension, or empty.</param>
    internal void Rename(DragonDosFile file, string name, string extension) => Name(Entry(file.Entries[0]), name, extension);

    /// <summary>
    ///  Protects a file, or stops protecting it.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="isProtected">Whether to protect it.</param>
    internal void Protect(DragonDosFile file, bool isProtected)
    {
        ref byte attributes = ref Entry(file.Entries[0])[0];
        attributes = (byte)(isProtected ? attributes | Protected : attributes & ~Protected);
    }

    /// <summary>
    ///  Gets the deleted files whose entries are still there.
    /// </summary>
    /// <returns>The files.</returns>
    internal IReadOnlyList<DragonDosFile> DeletedFiles() => [.. Entries(deleted: true)];

    /// <summary>
    ///  Brings a deleted file back.
    /// </summary>
    /// <param name="file">The file, as <see cref="DeletedFiles"/> gives it.</param>
    internal void Recover(DragonDosFile file)
    {
        Mark(file.Sectors(), free: false);
        for (int index = 0; index < file.Entries.Count; index++)
        {
            byte more = index + 1 < file.Entries.Count ? HasMore : (byte)0;
            Entry(file.Entries[index])[0] = (byte)(more | (index == 0 ? 0 : GoesOn));
        }
    }

    /// <summary>
    ///  Gets the disk's sectors as they are.
    /// </summary>
    /// <returns>The sectors, by number.</returns>
    internal byte[] All() => [.. _sectors];

    /// <summary>
    ///  Gets the disk's sectors, with the directory's copy as the directory is.
    /// </summary>
    /// <returns>The sectors, by number.</returns>
    internal byte[] ToSectors()
    {
        byte[] sectors = [.. _sectors];
        if (_hasCopy)
        {
            sectors.AsSpan(Directory * SectorSize, SideSectors * SectorSize).CopyTo(sectors.AsSpan(Copy * SectorSize));
        }

        return sectors;
    }

    /// <summary>
    ///  Gets a name in its parts.
    /// </summary>
    /// <param name="path">The name, with a dot or a slash before its extension.</param>
    /// <returns>The name and extension, in capitals.</returns>
    /// <exception cref="ArgumentException">DragonDOS takes no such name.</exception>
    internal static (string Name, string Extension) Parse(string path)
    {
        string full = path.ToUpperInvariant();
        int dot = full.AsSpan().IndexOfAny('.', '/');
        (string name, string extension) = dot < 0 ? (full, "") : (full[..dot], full[(dot + 1)..]);
        bool fits = name.Length is > 0 and <= NameLength
            && extension.Length <= NameAndExtension - NameLength
            && $"{name}{extension}".All(IsNameCharacter);

        return fits
            ? (name, extension)
            : throw new ArgumentException(
                $"'{path}' is not a DragonDOS file name: 1 to 8 letters, digits and hyphens, then a dot and up to 3 more.",
                nameof(path));
    }

    /// <summary>
    ///  Gets whether a file's name can have a character (<c>PRSNAM</c>).
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>Whether it can.</returns>
    internal static bool IsNameCharacter(char character) => char.IsAsciiLetterUpper(character) || char.IsAsciiDigit(character) || character == '-';

    private static bool IsIn(int sector, int side) => sector >= side && sector < side + SideSectors;

    private static void Mark(Span<byte> directory, int sector, bool free)
    {
        (int part, int bit) = Math.DivRem(sector, MapSectors);
        ref byte value = ref directory[(part * SectorSize) + (bit / 8)];
        int mask = 1 << (bit % 8);
        value = (byte)(free ? value | mask : value & ~mask);
    }

    // Where an entry is from the directory's start, past the map.
    private static int EntryPlace(int entry) => ((2 + (entry / EntriesPerSector)) * SectorSize) + (entry % EntriesPerSector * EntrySize);

    private static void Name(Span<byte> entry, string name, string extension)
    {
        entry.Slice(1, NameAndExtension).Clear();
        Encoding.ASCII.GetBytes(name).CopyTo(entry[1..]);
        Encoding.ASCII.GetBytes(extension).CopyTo(entry[(1 + NameLength)..]);
    }

    private static string Text(ReadOnlySpan<byte> bytes) => Encoding.ASCII.GetString(bytes).TrimEnd('\0', ' ');

    /// <summary>
    ///  Reads a sector.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Its bytes.</returns>
    internal ReadOnlySpan<byte> Sector(int sector) => _sectors.AsSpan(sector * SectorSize, SectorSize);

    private Span<byte> Entry(int entry) => _sectors.AsSpan((Directory * SectorSize) + EntryPlace(entry), EntrySize);

    // The files in use, or the deleted ones. The search for a file ends at the entry that says no more were used.
    private IEnumerable<DragonDosFile> Entries(bool deleted)
    {
        for (int number = 0; number < EntryCount; number++)
        {
            byte attributes = Entry(number)[0];
            bool isUsed = (attributes & Unused) == 0;
            bool isFirst = isUsed ? (attributes & GoesOn) == 0 : HasName(number);
            if (isUsed != deleted && isFirst) { yield return File(number, deleted); }
            if ((attributes & End) != 0) { yield break; }
        }
    }

    // KILL marks every entry of a file alike, so only its name tells the first: another has extents there.
    private bool HasName(int number)
    {
        string name = Encoding.ASCII.GetString(Entry(number).Slice(1, NameAndExtension));
        string stem = name[..NameLength].TrimEnd('\0');
        string extension = name[NameLength..].TrimEnd('\0', ' ');   // RENAME without a dot leaves three spaces
        return stem.Length != 0 && stem.All(IsNameCharacter) && extension.All(IsNameCharacter);
    }

    private DragonDosFile File(int number, bool deleted)
    {
        ReadOnlySpan<byte> first = Entry(number);
        string name = Text(first.Slice(1, NameLength));
        string extension = Text(first.Slice(1 + NameLength, NameAndExtension - NameLength));
        bool isProtected = (first[0] & Protected) != 0;
        List<int> entries = [number];
        List<(int Start, int Count)> extents = [];
        string? problem = null;
        int last;
        while (true)
        {
            ReadOnlySpan<byte> entry = Entry(entries[^1]);
            bool isFull = AddExtents(entry, entries.Count == 1, extents);
            last = entry[CountPlace];
            bool goesOn = deleted ? isFull && LooksLikeMore(last, entries) : (entry[0] & HasMore) != 0;
            if (!goesOn) { break; }
            if (last >= EntryCount || entries.Contains(last) || (!deleted && (Entry(last)[0] & (Unused | GoesOn)) != GoesOn))
            {
                problem = "The entry that goes on with its sectors is not one.";
                last = 0;
                break;
            }

            entries.Add(last);
        }

        if (extents.Any(extent => extent.Start + extent.Count > Count))
        {
            problem ??= "Its entry gives sectors that the disk does not have.";
            extents.RemoveAll(extent => extent.Start + extent.Count > Count);
        }

        return new(name, extension, isProtected, entries, extents, last, problem);
    }

    // Adds an entry's extents, up to the first with no sectors, and says whether it has no room for more.
    private static bool AddExtents(ReadOnlySpan<byte> entry, bool isFirst, List<(int Start, int Count)> extents)
    {
        int end = isFirst ? FirstExtents + (4 * 3) : MoreExtents + (7 * 3);
        for (int place = isFirst ? FirstExtents : MoreExtents; place < end; place += 3)
        {
            if (entry[place + 2] == 0) { return false; }
            extents.Add(((entry[place] << 8) | entry[place + 1], entry[place + 2]));
        }

        return true;
    }

    // Whether a deleted file's last byte is another entry's number: that one is deleted too, and has extents and no name.
    private bool LooksLikeMore(int number, List<int> before)
    {
        if (number is 0 or >= EntryCount || before.Contains(number)) { return false; }
        ReadOnlySpan<byte> entry = Entry(number);
        if (entry[0] != (Unused | GoesOn) || HasName(number)) { return false; }
        List<(int Start, int Count)> extents = [];
        AddExtents(entry, isFirst: false, extents);
        return extents.Count != 0 && extents.All(extent => extent.Start + extent.Count <= Count);
    }

    private HashSet<int> Others(DragonDosFile? file) =>
        [.. Files.Where(other => other.Entries[0] != file?.Entries[0]).SelectMany(other => other.Sectors())];

    private int FreeEntry(int from)
    {
        for (int number = from; number < UsableEntries; number++)
        {
            if ((Entry(number)[0] & Unused) != 0) { return number; }
        }

        throw new IOException("The disk's directory is full.");
    }

    // An entry to use, cleared. What was past the directory's end stays past it.
    private Span<byte> Use(int number)
    {
        Span<byte> entry = Entry(number);
        if ((entry[0] & End) != 0 && number + 1 < EntryCount && (Entry(number + 1)[0] & End) == 0)
        {
            Entry(number + 1).Clear();
            Entry(number + 1)[0] = Unused | End | GoesOn;
        }

        entry.Clear();
        return entry;
    }

    // Takes the first run of sectors that all fit in, or as many as they need from the longest down.
    private List<(int Start, int Count)> Allocate(int count, DragonDosFile? replaced, Func<int, bool> isBad)
    {
        HashSet<int> others = Others(replaced);
        int[] free = [.. Enumerable.Range(0, Mapped).Where(sector => IsFree(sector) && !IsDirectory(sector) && !others.Contains(sector) && !isBad(sector))];
        if (free.Length < count)
        {
            throw new IOException($"The disk is full: the file needs {count} sectors, and {free.Length} are free.");
        }

        // KILL gives back sectors past the map's first 1,440 wrongly, and a file on the directory track's second side can
        // spoil an open one's, so those are the last to go.
        List<(int Start, int Count)> runs = [];
        foreach (bool isLast in (bool[])[false, true])
        {
            List<(int Start, int Count)> some = Runs(free.Where(sector => IsLast(sector) == isLast));
            int whole = some.FindIndex(run => run.Count >= count);
            runs.AddRange(whole < 0 ? some.OrderByDescending(run => run.Count) : [some[whole]]);
        }

        List<(int Start, int Count)> extents = [];
        foreach ((int start, int length) in runs)
        {
            for (int at = 0; at < length && count > 0;)
            {
                int part = Math.Min(count, Math.Min(length - at, MostInExtent));
                extents.Add((start + at, part));
                at += part;
                count -= part;
            }
        }

        Mark(extents.SelectMany(extent => Enumerable.Range(extent.Start, extent.Count)), free: false);
        return extents;
    }

    private bool IsLast(int sector) => sector >= MapSectors || (Sides == 2 && IsIn(sector, Directory + SideSectors));

    private static List<(int Start, int Count)> Runs(IEnumerable<int> sectors)
    {
        List<(int Start, int Count)> runs = [];
        foreach (int sector in sectors)
        {
            if (runs is [.., (int start, int count)] && start + count == sector)
            {
                runs[^1] = (start, count + 1);
            }
            else
            {
                runs.Add((sector, 1));
            }
        }

        return runs;
    }
}
