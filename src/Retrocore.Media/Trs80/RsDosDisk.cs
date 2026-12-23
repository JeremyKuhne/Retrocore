// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media.Trs80;

/// <summary>
///  A disk in the file system of Disk Extended Color BASIC, RS-DOS: 35 tracks of 18 256-byte sectors, as a JVC image,
///  with its files' directory and allocation table on track 17.
/// </summary>
/// <remarks>
///  <para>
///   The disk is 68 granules of nine sectors, two to a track, the directory's track left out: granule g is on track
///   g / 2, or one more from track 17 on, from sector 1 or 10. Track 17's sector 2 is the file allocation table: a byte
///   for each granule, <c>$FF</c> when it is free, the number of the file's next granule, or <c>$C0</c> and the count of
///   the sectors the file uses in it, for its last. Sectors 3 to 11 are the directory, eight 32-byte entries to a
///   sector: the name, padded with spaces to eight, the extension to three, the file's type (0 a BASIC program, 1
///   data, 2 machine language, 3 text), its ASCII flag (0 binary, <c>$FF</c> text), its first granule and the bytes it
///   uses of its last sector, high byte first. An entry that starts with <c>$FF</c> ends the directory, and a fresh
///   disk's sectors are <c>$FF</c> throughout (<c>DIRSRCH</c> and <c>FATCON</c> in DiskBasic.asm).
///  </para>
/// </remarks>
public static class RsDosDisk
{
    /// <summary>
    ///  The disk's tracks.
    /// </summary>
    public const int Tracks = 35;

    /// <summary>
    ///  The sectors on a track.
    /// </summary>
    public const int SectorsPerTrack = 18;

    /// <summary>
    ///  A sector's bytes.
    /// </summary>
    public const int SectorSize = 256;

    /// <summary>
    ///  The track of the directory and the allocation table.
    /// </summary>
    public const int DirectoryTrack = 17;

    /// <summary>
    ///  The granules a disk has.
    /// </summary>
    public const int Granules = 68;

    /// <summary>
    ///  The type of a machine-language file, which <c>LOADM</c> loads.
    /// </summary>
    public const byte MachineLanguage = 2;

    /// <summary>
    ///  The type of a data file.
    /// </summary>
    public const byte Data = 1;

    /// <summary>
    ///  The type of a BASIC program, which <c>LOAD</c> and <c>RUN"name"</c> read.
    /// </summary>
    public const byte Basic = 0;

    // The sectors in a granule.
    private const int GranuleSectors = 9;
    private const int AllocationSector = 2;
    private const int FirstDirectorySector = 3;
    private const int DirectorySectors = 9;
    private const int EntrySize = 32;
    private const byte Free = 0xFF;
    private const byte Last = 0xC0;

    /// <summary>
    ///  Builds a disk of files.
    /// </summary>
    /// <param name="files">
    ///  The files, in the directory's order: each name (1 to 8 capital letters and digits from a letter), extension (up
    ///  to 3 of them, also from a letter, or none), type, ASCII flag and contents.
    /// </param>
    /// <returns>The JVC image's 161,280 bytes, with no header.</returns>
    /// <exception cref="ArgumentException">
    ///  A name is not one the SDK puts on a disk (<see cref="IsName"/>), two files share one, or a file is empty.
    /// </exception>
    /// <exception cref="InvalidOperationException">The files do not fit, or the directory is full.</exception>
    public static byte[] Create(IReadOnlyList<(string Name, string Extension, byte Type, bool Ascii, byte[] Bytes)> files)
    {
        ArgumentNullException.ThrowIfNull(files);
        byte[] image = new byte[Tracks * SectorsPerTrack * SectorSize];
        image.AsSpan().Fill(Free);
        if (files.Count > DirectorySectors * (SectorSize / EntrySize))
        {
            throw new InvalidOperationException("An RS-DOS directory holds 72 files.");
        }

        HashSet<string> names = [];
        int granule = 0;
        Span<byte> table = image.AsSpan(Offset(DirectoryTrack, AllocationSector), Granules);
        for (int index = 0; index < files.Count; index++)
        {
            (string name, string extension, byte type, bool ascii, byte[] bytes) = files[index];
            if (!IsName(name, 8) || !(extension.Length == 0 || IsName(extension, 3)))
            {
                throw new ArgumentException($"'{Shown(name, extension)}' is not a name the SDK puts on a disk: 1 to 8 capital letters and digits from a letter, and an extension of up to 3, also from a letter.", nameof(files));
            }

            if (!names.Add(Shown(name, extension)))
            {
                throw new ArgumentException($"Two files are named {Shown(name, extension)}.", nameof(files));
            }

            if (bytes.Length == 0)
            {
                throw new ArgumentException($"{Shown(name, extension)} is empty.", nameof(files));
            }

            int sectors = (bytes.Length + SectorSize - 1) / SectorSize;
            int granules = (sectors + GranuleSectors - 1) / GranuleSectors;
            if (granule + granules > Granules)
            {
                throw new InvalidOperationException($"{Shown(name, extension)} does not fit on the disk.");
            }

            for (int part = 0; part < granules; part++)
            {
                int at = granule + part;
                (int track, int sector) = Start(at);
                int offset = part * GranuleSectors * SectorSize;
                int length = Math.Min(GranuleSectors * SectorSize, bytes.Length - offset);
                bytes.AsSpan(offset, length).CopyTo(image.AsSpan(Offset(track, sector)));
                table[at] = part == granules - 1 ? (byte)(Last + (sectors - (part * GranuleSectors))) : (byte)(at + 1);
            }

            int lastBytes = bytes.Length - ((sectors - 1) * SectorSize);
            Span<byte> entry = image.AsSpan(Offset(DirectoryTrack, FirstDirectorySector) + (index * EntrySize), EntrySize);
            entry.Clear();
            Encoding.ASCII.GetBytes(name.PadRight(8)).CopyTo(entry);
            Encoding.ASCII.GetBytes(extension.PadRight(3)).CopyTo(entry[8..]);
            entry[11] = type;
            entry[12] = ascii ? (byte)0xFF : (byte)0;
            entry[13] = (byte)granule;
            entry[14] = (byte)(lastBytes >> 8);
            entry[15] = (byte)lastBytes;
            granule += granules;
        }

        return image;
    }

    /// <summary>
    ///  Reads a disk's files, as Disk BASIC finds them through its directory and allocation table.
    /// </summary>
    /// <param name="image">The JVC image, with no header.</param>
    /// <returns>Each file's name, extension, type, ASCII flag and contents, in the directory's order.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not 35 tracks, or a file's granules do not end or end in more than a granule's nine sectors.
    /// </exception>
    public static IReadOnlyList<(string Name, string Extension, byte Type, bool Ascii, byte[] Bytes)> Read(ReadOnlySpan<byte> image)
    {
        if (image.Length != Tracks * SectorsPerTrack * SectorSize)
        {
            throw new InvalidDataException("An RS-DOS disk here is 35 tracks of 18 256-byte sectors.");
        }

        List<(string, string, byte, bool, byte[])> files = [];
        foreach (RsDosEntry entry in Entries(image))
        {
            files.Add((entry.Name, entry.Extension, entry.Type, entry.Ascii, Contents(image, entry, out _)));
        }

        return files;
    }

    /// <summary>
    ///  Reads a disk's directory.
    /// </summary>
    /// <param name="image">The JVC image, with no header.</param>
    /// <returns>The files, in the directory's order.</returns>
    internal static IReadOnlyList<RsDosEntry> Entries(ReadOnlySpan<byte> image)
    {
        List<RsDosEntry> files = [];
        for (int index = 0; index < DirectorySectors * (SectorSize / EntrySize); index++)
        {
            ReadOnlySpan<byte> entry = image.Slice(Offset(DirectoryTrack, FirstDirectorySector) + (index * EntrySize), EntrySize);
            if (entry[0] == Free) { break; }
            if (entry[0] == 0) { continue; }

            // Disk BASIC counts only the low byte of the last sector's bytes, 0 meaning a whole sector when the high
            // byte is set, and no bytes when the count is 0 (FCBREAD).
            files.Add(new(
                Encoding.ASCII.GetString(entry[..8]).TrimEnd(' '),
                Encoding.ASCII.GetString(entry[8..11]).TrimEnd(' '),
                entry[11],
                entry[12] != 0,
                entry[13],
                entry[15] != 0 ? entry[15] : entry[14] != 0 ? SectorSize : 0,
                index));
        }

        return files;
    }

    /// <summary>
    ///  Reads a file's contents through the allocation table.
    /// </summary>
    /// <param name="image">The JVC image, with no header.</param>
    /// <param name="file">The file's entry.</param>
    /// <param name="granules">The granules the file uses.</param>
    /// <returns>The contents.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file's granules do not end or end in more than a granule's nine sectors.
    /// </exception>
    internal static byte[] Contents(ReadOnlySpan<byte> image, RsDosEntry file, out int granules)
    {
        ReadOnlySpan<byte> table = Table(image);
        List<byte> bytes = [];
        for (int granule = file.FirstGranule, steps = 0; ; steps++)
        {
            if (granule >= Granules || steps == Granules)
            {
                throw new InvalidDataException("A file's granules do not end.");
            }

            (int track, int sector) = Start(granule);
            byte next = table[granule];
            int sectors = next >= Last ? next - Last : GranuleSectors;
            if (sectors > GranuleSectors)
            {
                throw new InvalidDataException($"Granule {granule}'s entry, ${next:X2}, ends a file in more sectors than a granule has.");
            }

            for (int part = 0; part < sectors; part++)
            {
                bool final = next >= Last && part == sectors - 1;
                bytes.AddRange(image.Slice(Offset(track, sector + part), final ? file.LastBytes : SectorSize));
            }

            if (next >= Last)
            {
                granules = steps + 1;
                return [.. bytes];
            }

            granule = next;
        }
    }

    /// <summary>
    ///  Writes a file, in the lowest free granules.
    /// </summary>
    /// <param name="image">The JVC image, with no header, which is changed.</param>
    /// <param name="file">Its name, extension, type and ASCII flag.</param>
    /// <param name="bytes">Its contents.</param>
    /// <param name="replaced">The entry it replaces, or null for a new file.</param>
    /// <param name="bad">Whether a sector, by its number in the image, cannot be written.</param>
    /// <exception cref="InvalidDataException">The replaced file's granules are damaged.</exception>
    /// <exception cref="InvalidOperationException">The file does not fit.</exception>
    internal static void Write(
        byte[] image,
        (string Name, string Extension, byte Type, bool Ascii) file,
        ReadOnlySpan<byte> bytes,
        RsDosEntry? replaced,
        Func<int, bool> bad)
    {
        // A replaced file keeps its name's own bytes, of which Delete changes the first.
        byte? initial = replaced is null ? null : Entry(image, replaced.Index)[0];
        if (replaced is not null) { Delete(image, replaced); }
        int index = replaced?.Index ?? FreeEntry(image);
        string shown = Shown(file.Name, file.Extension);
        if (index < 0)
        {
            throw new InvalidOperationException($"{shown} does not fit on the disk: its directory is full.");
        }

        // Disk BASIC gives a file with nothing in it a granule too, of no sectors.
        int sectors = (bytes.Length + SectorSize - 1) / SectorSize;
        int granules = Math.Max(1, (sectors + GranuleSectors - 1) / GranuleSectors);
        HashSet<int> used = Used(image, except: -1);
        Span<byte> table = image.AsSpan(Offset(DirectoryTrack, AllocationSector), Granules);
        List<int> free = [];
        for (int granule = 0; granule < Granules; granule++)
        {
            (int track, int first) = Start(granule);
            int start = Offset(track, first) / SectorSize;
            if (table[granule] == Free && !used.Contains(granule) && !Enumerable.Range(start, GranuleSectors).Any(bad))
            {
                free.Add(granule);
            }
        }

        if (free.Count < granules)
        {
            throw new InvalidOperationException($"{shown} does not fit on the disk: it needs {granules} granules, and {free.Count} are free.");
        }

        for (int part = 0; part < granules; part++)
        {
            (int track, int sector) = Start(free[part]);
            int offset = part * GranuleSectors * SectorSize;
            bytes.Slice(offset, Math.Min(GranuleSectors * SectorSize, bytes.Length - offset)).CopyTo(image.AsSpan(Offset(track, sector)));
            table[free[part]] = part == granules - 1 ? (byte)(Last + sectors - (part * GranuleSectors)) : (byte)free[part + 1];
        }

        // An entry past the one that ended the directory is not a file's, and must not become one.
        Span<byte> entry = Entry(image, index);
        entry[0] = initial ?? entry[0];
        if (entry[0] == Free && index + 1 < DirectorySectors * (SectorSize / EntrySize))
        {
            Entry(image, index + 1)[0] = Free;
        }

        int lastBytes = sectors == 0 ? 0 : bytes.Length - ((sectors - 1) * SectorSize);
        entry[11..].Clear();
        if (replaced is null) { Name(entry, file.Name, file.Extension); }
        entry[11] = file.Type;
        entry[12] = file.Ascii ? (byte)0xFF : (byte)0;
        entry[13] = (byte)free[0];
        entry[14] = (byte)(lastBytes >> 8);
        entry[15] = (byte)lastBytes;
    }

    /// <summary>
    ///  Deletes a file, as <c>KILL</c> does: a zero for its name's first character, and its granules free.
    /// </summary>
    /// <param name="image">The JVC image, with no header, which is changed.</param>
    /// <param name="file">The file's entry.</param>
    /// <exception cref="InvalidDataException">The file's granules do not end.</exception>
    internal static void Delete(byte[] image, RsDosEntry file)
    {
        // A granule that another file has too stays in use.
        HashSet<int> others = Used(image, file.Index);
        List<int> granules = Chain(image, file.FirstGranule);
        foreach (int granule in granules.Where(granule => !others.Contains(granule)))
        {
            image[Offset(DirectoryTrack, AllocationSector) + granule] = Free;
        }

        Entry(image, file.Index)[0] = 0;
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="image">The JVC image, with no header, which is changed.</param>
    /// <param name="file">The file's entry.</param>
    /// <param name="name">Its new name.</param>
    /// <param name="extension">Its new extension, or empty.</param>
    internal static void Rename(byte[] image, RsDosEntry file, string name, string extension) =>
        Name(Entry(image, file.Index), name, extension);

    private static void Name(Span<byte> entry, string name, string extension)
    {
        Encoding.ASCII.GetBytes(name.PadRight(8)).CopyTo(entry);
        Encoding.ASCII.GetBytes(extension.PadRight(3)).CopyTo(entry[8..]);
    }

    private static Span<byte> Entry(byte[] image, int index) =>
        image.AsSpan(Offset(DirectoryTrack, FirstDirectorySector) + (index * EntrySize), EntrySize);

    // The first entry that no file has, or -1.
    private static int FreeEntry(byte[] image)
    {
        for (int index = 0; index < DirectorySectors * (SectorSize / EntrySize); index++)
        {
            if (Entry(image, index)[0] is 0 or Free) { return index; }
        }

        return -1;
    }

    // The granules of every file but the one at an entry, but for those whose granules do not end.
    private static HashSet<int> Used(byte[] image, int except)
    {
        HashSet<int> used = [];
        foreach (RsDosEntry file in Entries(image).Where(file => file.Index != except))
        {
            try
            {
                used.UnionWith(Chain(image, file.FirstGranule));
            }
            catch (InvalidDataException)
            {
                // The table still says that they are in use.
            }
        }

        return used;
    }

    /// <summary>
    ///  Gets a file's granules, as far as the table leads.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="file">The file.</param>
    /// <returns>The granules, in its order.</returns>
    internal static IReadOnlyList<int> GranulesOf(ReadOnlySpan<byte> image, RsDosEntry file)
    {
        ReadOnlySpan<byte> table = Table(image);
        List<int> granules = [];
        for (int granule = file.FirstGranule; granule < Granules && !granules.Contains(granule); granule = table[granule])
        {
            granules.Add(granule);
        }

        return granules;
    }

    /// <summary>
    ///  Gets whether the directory shows no sign that entries are gone: <c>KILL</c> clears only a name's first character,
    ///  and nothing follows the entry that ends the directory.
    /// </summary>
    /// <param name="image">The JVC image, with no header.</param>
    /// <returns>Whether it shows none.</returns>
    internal static bool HasEveryEntry(ReadOnlySpan<byte> image)
    {
        bool ended = false;
        for (int index = 0; index < DirectorySectors * (SectorSize / EntrySize); index++)
        {
            ReadOnlySpan<byte> entry = image.Slice(Offset(DirectoryTrack, FirstDirectorySector) + (index * EntrySize), EntrySize);
            ended |= entry[0] == Free;
            if (ended ? entry[0] is not (0 or Free) : entry.IndexOfAnyExcept((byte)0) < 0)
            {
                return false;
            }
        }

        return true;
    }

    /// <summary>
    ///  Says in the table that the granules of sectors are free.
    /// </summary>
    /// <param name="image">The JVC image, with no header, which is changed.</param>
    /// <param name="sectors">The sectors' places in it.</param>
    internal static void MarkFree(byte[] image, IReadOnlyList<int> sectors)
    {
        for (int granule = 0; granule < Granules; granule++)
        {
            if (SectorsOf(granule).Any(sectors.Contains))
            {
                image[Offset(DirectoryTrack, AllocationSector) + granule] = Free;
            }
        }
    }

    /// <summary>
    ///  Gets a granule's sectors.
    /// </summary>
    /// <param name="granule">The granule.</param>
    /// <returns>Their places in an image.</returns>
    internal static IEnumerable<int> SectorsOf(int granule)
    {
        (int track, int sector) = Start(granule);
        return Enumerable.Range(Offset(track, sector) / SectorSize, GranuleSectors);
    }

    // A file's granules, in its order.
    private static List<int> Chain(ReadOnlySpan<byte> image, int first)
    {
        ReadOnlySpan<byte> table = Table(image);
        List<int> granules = [];
        for (int granule = first; ; granule = table[granule])
        {
            if (granule >= Granules || granules.Contains(granule))
            {
                throw new InvalidDataException("A file's granules do not end.");
            }

            granules.Add(granule);
            if (table[granule] >= Last) { return granules; }
        }
    }

    /// <summary>
    ///  Gets the allocation table: a byte for each granule.
    /// </summary>
    /// <param name="image">The JVC image, with no header.</param>
    /// <returns>The table.</returns>
    internal static ReadOnlySpan<byte> Table(ReadOnlySpan<byte> image) => image.Slice(Offset(DirectoryTrack, AllocationSector), Granules);

    /// <summary>
    ///  Gets whether an allocation table's byte is one Disk BASIC writes: a next granule, a last one's sectors, or free.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsTableByte(byte value) => value is < Granules or >= Last and <= Last + GranuleSectors or Free;

    /// <summary>
    ///  Gets a BASIC program's file as <c>SAVE</c> writes it crunched (<c>SAVE_BINARY</c> in DiskBasic.asm), which
    ///  <c>LOAD</c> reads: <c>$FF</c>, the program's length, high byte first, and its bytes as they were in memory, from
    ///  its first line's link to the zero link after its last. <c>LOAD</c> stores them from the start of BASIC's
    ///  program, <c>TXTTAB</c>, and links the lines again for where they are.
    /// </summary>
    /// <param name="program">The program's bytes, from its first line's link to the zero link after its last.</param>
    /// <returns>The file's bytes, to go on the disk as a BASIC file (<see cref="Basic"/>), not ASCII.</returns>
    /// <exception cref="ArgumentException">The program is shorter than its zero link, or longer than 64K.</exception>
    public static byte[] BasicFile(ReadOnlySpan<byte> program)
    {
        if (program.Length is < 2 or > 0xFFFF)
        {
            throw new ArgumentException("A BASIC program holds at least its zero link, and less than 64K.", nameof(program));
        }

        return [0xFF, (byte)(program.Length >> 8), (byte)program.Length, .. program];
    }

    /// <summary>
    ///  Gets a machine-language file as <c>LOADM</c> reads it, Disk BASIC's binary format: for each block of bytes, 0,
    ///  its length and its address, each high byte first, and its bytes; then <c>$FF</c>, 0 and the address
    ///  <c>EXEC</c> starts.
    /// </summary>
    /// <param name="blocks">The blocks: where each loads, and its bytes, at least one.</param>
    /// <param name="entry">The address EXEC starts.</param>
    /// <returns>The file's contents.</returns>
    public static byte[] MachineLanguageFile(IEnumerable<(int Address, ReadOnlyMemory<byte> Bytes)> blocks, int entry)
    {
        ArgumentNullException.ThrowIfNull(blocks);
        List<byte> file = [];
        foreach ((int address, ReadOnlyMemory<byte> bytes) in blocks)
        {
            if (bytes.IsEmpty) { continue; }
            file.AddRange([0, (byte)(bytes.Length >> 8), (byte)bytes.Length, (byte)(address >> 8), (byte)address]);
            file.AddRange(bytes.ToArray());
        }

        file.AddRange([0xFF, 0, 0, (byte)(entry >> 8), (byte)entry]);
        return [.. file];
    }

    /// <summary>
    ///  Gets whether a name is one the SDK puts on a disk: 1 to a length of capital letters and digits, from a letter, a
    ///  narrower rule than Disk BASIC's, which refuses a period, a slash, a colon, 0 and <c>$FF</c> in a name and more than
    ///  eight of its characters (GETFNAM), so
    ///  that every name a disk holds is one a program and a launch can type.
    /// </summary>
    /// <param name="name">The name or extension.</param>
    /// <param name="length">The most characters it may have: 8 for a name, 3 for an extension.</param>
    /// <returns>Whether it is such a name.</returns>
    public static bool IsName(string name, int length) =>
        name is { Length: > 0 }
            && name.Length <= length
            && char.IsAsciiLetterUpper(name[0])
            && name.All(character => char.IsAsciiLetterUpper(character) || char.IsAsciiDigit(character));

    /// <summary>
    ///  Gets a file's name as Disk BASIC's commands take it: the name, then a period and the extension when it has one.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="extension">The extension, or empty.</param>
    /// <returns>The name, such as <c>GAME.BIN</c> or <c>NOTES</c>.</returns>
    public static string Shown(string name, string extension) => extension.Length == 0 ? name : $"{name}.{extension}";

    // Where a granule starts: its track, past the directory's, and its first sector.
    private static (int Track, int Sector) Start(int granule)
    {
        int track = granule / 2;
        return (track >= DirectoryTrack ? track + 1 : track, ((granule % 2) * GranuleSectors) + 1);
    }

    // A sector's offset in the image.
    private static int Offset(int track, int sector) => ((track * SectorsPerTrack) + sector - 1) * SectorSize;
}
