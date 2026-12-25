// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Trs80;

/// <summary>
///  A disk of the TRS-80 Model II's TRSDOS 1.2 or 2.0, as an array of its sectors: files in granules of 5 sectors,
///  named in a directory on a track of its own.
/// </summary>
/// <remarks>
///  <para>
///   The disk has one side of 77 tracks of 26 sectors, numbered from 1. They have 256 bytes, but for track 0's, which are
///   in single density and have 128; here each of those is followed by 128 bytes that are not on the disk. A track has 5
///   granules, and its last sector is in none. Track 0 is the system's: its first sector has the disk's name, the hash of
///   its password, the dates it was made and copied, and the version of the system.
///  </para>
///  <para>
///   The directory is on track 44, or on another that <c>FORMAT</c> was given. TRSDOS 1.2 has the granules in use in its
///   first sector, a byte for each track with a bit for each granule and its other bits set; the same again from
///   <c>$4D</c> for the granules that are locked out; and at <c>$9A</c> the directory's track and a 1. Its second sector is
///   the hash index table (HIT): a byte for each of the directory's 96 entries, 0 when it is free, else the hash of the
///   file's name, which is LDOS's. TRSDOS 2.0 has both tables in the first sector, the hashes first and the granules from
///   <c>$60</c>, whose bit 6 marks the directory's track and bit 5 its copy's; and at <c>$AD</c> the directory's track and
///   a 2. It keeps the copy the same as the directory, on track 52 unless <c>FORMAT</c> was given another, or none. The 24
///   sectors after the tables have four entries of 64 bytes each.
///  </para>
///  <para>
///   An entry is its attributes: a system file in bit 7, a program in bit 5, one whose space <c>CREATE</c> gave it in bit
///   4, and records of variable length in bit 1; two zeros; where its last record starts, as the byte in a sector; its
///   record length (0 for 256); its name and extension padded with spaces to 8 and 3; the hashes of its access and update
///   passwords (<c>$4296</c> for none); the sector that its last record starts in, low byte first, or <c>$FFFF</c> for a
///   file with nothing in it; 16 extents, each a track and a byte of the granule it starts at in bits 5 to 7 and one less
///   than the granules it runs for in bits 0 to 4, which go on onto the next tracks, and <c>$FFFF</c> for no more; the
///   year less 1900, month and day that it was made; its protection level; and the date it was last changed. <c>KILL</c>
///   clears the entry, so a deleted file leaves nothing to find it by.
///  </para>
///  <para>
///   The <see href="https://archive.org/details/Model_2_Disk_Operating_System_Reference_Manual_19xx_Tandy">TRS-80 Model II
///   Disk Operating System Reference Manual</see> gives the granules, the kinds of records, the protection levels and what
///   <c>DIR</c> shows. The rest is what TRSDOS 1.2 and 2.0 leave on a disk after <c>FORMAT</c>, <c>CREATE</c>,
///   <c>BUILD</c>, <c>ATTRIB</c>, <c>KILL</c> and BASIC's <c>SAVE</c> and <c>OPEN</c>.
///  </para>
/// </remarks>
internal sealed class Model2Disk
{
    /// <summary>
    ///  The tracks of a disk.
    /// </summary>
    internal const int Tracks = 77;

    /// <summary>
    ///  The sectors on a track, numbered from 1.
    /// </summary>
    internal const int SectorsPerTrack = 26;

    /// <summary>
    ///  The sectors in a granule.
    /// </summary>
    internal const int SectorsPerGranule = 5;

    /// <summary>
    ///  The granules on a track.
    /// </summary>
    internal const int GranulesPerTrack = 5;

    /// <summary>
    ///  The granules on a disk.
    /// </summary>
    internal const int Granules = Tracks * GranulesPerTrack;

    /// <summary>
    ///  The bytes in a sector of track 0.
    /// </summary>
    internal const int FirstTrackSectorSize = 128;

    /// <summary>
    ///  The bytes in the other tracks' sectors.
    /// </summary>
    internal const int SectorSize = 256;

    /// <summary>
    ///  The bytes in an entry of the directory.
    /// </summary>
    internal const int EntrySize = 64;

    private const byte AllGranules = (1 << GranulesPerTrack) - 1;
    private const byte OlderBits = 0xE0;
    private const byte DirectoryBit = 0x40;
    private const byte CopyBit = 0x20;
    private const int EntryCount = 96;
    private const int Extents = 16;
    private const int FirstExtent = 22;
    private const int LastSector = 20;
    private const int AccessPassword = 16;
    private const int UpdatePassword = 18;
    private const int ProtectionLevel = 57;
    private const int MostGranulesInExtent = 32;
    private const int LockedOut = Tracks;
    private const byte Program = 0x20;
    private const byte Preallocated = 0x10;
    private const ushort BlankPassword = 0x4296;
    private const ushort Nothing = 0xFFFF;

    private readonly byte[] _image;
    private readonly int _table;
    private readonly int _hashes;
    private readonly int _entries;

    private Model2Disk(byte[] image, int directory, bool isOlder)
    {
        _image = image;
        Directory = directory;
        IsOlder = isOlder;
        int first = directory * SectorsPerTrack * SectorSize;
        _table = isOlder ? first : first + EntryCount;
        _hashes = isOlder ? first + SectorSize : first;
        _entries = _hashes + SectorSize;
        Copy = isOlder ? null : CopyIn(image, directory);
    }

    /// <summary>
    ///  Gets the directory's track.
    /// </summary>
    internal int Directory { get; }

    /// <summary>
    ///  Gets the track that TRSDOS 2.0 keeps a copy of the directory on, or null for none: TRSDOS 1.2 has none, and a
    ///  damaged one does not count.
    /// </summary>
    internal int? Copy { get; }

    /// <summary>
    ///  Gets whether the disk is TRSDOS 1.2's, not 2.0's.
    /// </summary>
    internal bool IsOlder { get; }

    /// <summary>
    ///  Gets the disk's name.
    /// </summary>
    internal string Name => Encoding.ASCII.GetString(_image, 0, 8).TrimEnd();

    /// <summary>
    ///  Finds a disk's directory.
    /// </summary>
    /// <param name="image">The disk's sectors, which its changes are made in.</param>
    /// <returns>The disk, or null when it is not TRSDOS 1.2's or 2.0's.</returns>
    internal static Model2Disk? Open(byte[] image)
    {
        if (image.AsSpan(0, 8).ContainsAnyExceptInRange((byte)' ', (byte)'~')) { return null; }

        // The tables' sector says which track it is on, which a copy of it does not.
        for (int track = 1; track < Tracks; track++)
        {
            ReadOnlySpan<byte> sector = image.AsSpan(track * SectorsPerTrack * SectorSize, SectorSize);
            bool older = sector[0x9A] == track && sector[0x9B] == 1;
            bool newer = sector[0xAD] == track && sector[0xAE] == 2;
            if (!older && !newer) { continue; }
            Model2Disk disk = new(image, track, older);
            if (disk.IsWhole()) { return disk; }
        }

        return null;
    }

    // Whether the tables can be a directory's, and at least half of its names have the hashes that its table gives.
    private bool IsWhole()
    {
        ReadOnlySpan<byte> table = _image.AsSpan(_table, Tracks);
        if ((table[Directory] & AllGranules) != AllGranules) { return false; }
        foreach (byte track in table)
        {
            if (IsOlder ? (track & OlderBits) != OlderBits : (track & 0x80) != 0) { return false; }
        }

        IReadOnlyList<Model2File> files = Files();
        return files.Count == 0
            ? !Hashes.ContainsAnyExcept((byte)0)
            : files.Count(file => file.HashFits) * 2 >= files.Count;
    }

    // Where the copy is, which its track's byte says, when it has the directory's tables on it.
    private static int? CopyIn(byte[] image, int directory)
    {
        const int TrackSize = SectorsPerTrack * SectorSize;
        ReadOnlySpan<byte> table = image.AsSpan((directory * TrackSize) + EntryCount, Tracks);
        for (int track = 1; track < Tracks; track++)
        {
            bool isMarked = (table[track] & (DirectoryBit | CopyBit)) == CopyBit;
            ReadOnlySpan<byte> end = image.AsSpan((track * TrackSize) + 0xAD, 2);
            if (isMarked && end[0] == directory && end[1] == 2) { return track; }
        }

        return null;
    }

    private ReadOnlySpan<byte> Hashes => _image.AsSpan(_hashes, EntryCount);

    private Span<byte> Entry(int position) => _image.AsSpan(EntryAt(position), EntrySize);

    private int EntryAt(int position) => _entries + (position * EntrySize);

    // Whether a place in the directory has a file: free ones have neither a hash nor a name.
    private bool HasEntry(int position) => Hashes[position] != 0 || Entry(position)[5] > ' ';

    /// <summary>
    ///  Gets whether a granule is in use.
    /// </summary>
    /// <param name="granule">The granule, from 0 across the disk.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsUsed(int granule) =>
        (_image[_table + (granule / GranulesPerTrack)] & (1 << (granule % GranulesPerTrack))) != 0;

    /// <summary>
    ///  Gets whether TRSDOS 1.2 has locked a granule out, whatever the table says of its use.
    /// </summary>
    /// <param name="granule">The granule, from 0 across the disk.</param>
    /// <returns>Whether it has.</returns>
    internal bool IsLockedOut(int granule) =>
        IsOlder && (_image[_table + LockedOut + (granule / GranulesPerTrack)] & (1 << (granule % GranulesPerTrack))) != 0;

    /// <summary>
    ///  Gets whether a track is the system's own: the first, the directory's, or one marked as its copy's, whatever
    ///  is on it.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsReserved(int track) =>
        track == 0 || track == Directory || (!IsOlder && (_image[_table + track] & (DirectoryBit | CopyBit)) != 0);

    /// <summary>
    ///  Marks a granule free or in use.
    /// </summary>
    /// <param name="granule">The granule, from 0 across the disk.</param>
    /// <param name="free">Whether it is free.</param>
    internal void Mark(int granule, bool free)
    {
        ref byte track = ref _image[_table + (granule / GranulesPerTrack)];
        byte bit = (byte)(1 << (granule % GranulesPerTrack));
        track = (byte)(free ? track & ~bit : track | bit);
    }

    /// <summary>
    ///  Gets the files that the directory names, in its order.
    /// </summary>
    /// <returns>The files.</returns>
    internal IReadOnlyList<Model2File> Files()
    {
        List<Model2File> files = [];
        for (int position = 0; position < EntryCount; position++)
        {
            ReadOnlySpan<byte> entry = Entry(position);
            if (!HasEntry(position) || entry.Slice(5, 11).ContainsAnyExceptInRange((byte)' ', (byte)'~')) { continue; }
            bool owned = BinaryPrimitives.ReadUInt16LittleEndian(entry[UpdatePassword..]) != BlankPassword;
            bool user = BinaryPrimitives.ReadUInt16LittleEndian(entry[AccessPassword..]) != BlankPassword;
            files.Add(new(
                Encoding.ASCII.GetString(entry.Slice(5, 8)).TrimEnd(),
                Encoding.ASCII.GetString(entry.Slice(13, 3)).TrimEnd(),
                entry[0],
                position,
                LdosDisk.Hash(entry.Slice(5, 11)) == Hashes[position],
                Locked: owned && (user || entry[ProtectionLevel] > 1)));
        }

        return files;
    }

    /// <summary>
    ///  Gets whether every entry in use is a file that can be followed to its end, so that what no file has is known.
    /// </summary>
    /// <returns>Whether they are.</returns>
    internal bool FollowsEveryEntry()
    {
        IReadOnlyList<Model2File> files = Files();
        return files.Count == Enumerable.Range(0, EntryCount).Count(HasEntry) && files.All(file => Follow(file, []));
    }

    /// <summary>
    ///  Gets a file's granules, as far as its extents can be followed, those past its end included.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The granules, from 0 across the disk, in the file's order.</returns>
    internal IReadOnlyList<int> GranulesOf(Model2File file)
    {
        List<int> granules = [];
        Follow(file, granules);
        return granules;
    }

    // Adds a file's granules, up to an extent that the disk cannot have.
    private bool Follow(Model2File file, List<int> granules)
    {
        ReadOnlySpan<byte> extents = Entry(file.Position).Slice(FirstExtent, Extents * 2);
        for (int extent = 0; extent < extents.Length; extent += 2)
        {
            (byte track, byte place) = (extents[extent], extents[extent + 1]);
            if (track == 0xFF) { return true; }
            int first = (track * GranulesPerTrack) + (place >> 5);
            int count = (place % MostGranulesInExtent) + 1;
            if (place >> 5 >= GranulesPerTrack || first + count > Granules) { return false; }
            granules.AddRange(Enumerable.Range(first, count));
        }

        return true;
    }

    /// <summary>
    ///  Gets where a sector's bytes are.
    /// </summary>
    /// <param name="granule">The sector's granule, from 0 across the disk.</param>
    /// <param name="sector">Its place in the granule.</param>
    /// <returns>The sector's place on the disk, from 0.</returns>
    internal static int SectorOf(int granule, int sector) =>
        (granule / GranulesPerTrack * SectorsPerTrack) + (granule % GranulesPerTrack * SectorsPerGranule) + sector;

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>Its bytes, a variable record's with the byte before it that has its length.</returns>
    /// <exception cref="InvalidDataException">The file's extents end before its bytes, or are off the disk.</exception>
    internal byte[] Contents(Model2File file)
    {
        ReadOnlySpan<byte> entry = Entry(file.Position);
        ushort last = BinaryPrimitives.ReadUInt16LittleEndian(entry[LastSector..]);
        if (last == Nothing) { return []; }

        // The last record starts there. It can go on into the next sector.
        int start = (last * SectorSize) + entry[3];
        byte recordLength = entry[4];
        IReadOnlyList<int> granules = GranulesOf(file);
        if (start >= granules.Count * SectorsPerGranule * SectorSize) { throw Short(file); }
        if (file.HasVariableRecords)
        {
            recordLength = _image[(SectorOf(granules[last / SectorsPerGranule], last % SectorsPerGranule) * SectorSize) + entry[3]];
        }

        byte[] contents = new byte[start + (recordLength == 0 ? SectorSize : recordLength)];
        if (granules.Count * SectorsPerGranule * SectorSize < contents.Length) { throw Short(file); }
        for (int offset = 0; offset < contents.Length; offset += SectorSize)
        {
            int sector = offset / SectorSize;
            int at = SectorOf(granules[sector / SectorsPerGranule], sector % SectorsPerGranule) * SectorSize;
            Span<byte> part = contents.AsSpan(offset, Math.Min(SectorSize, contents.Length - offset));
            _image.AsSpan(at, part.Length).CopyTo(part);
        }

        return contents;
    }

    private static InvalidDataException Short(Model2File file) => new($"{file.FullName}'s extents end before its bytes.");

    /// <summary>
    ///  Writes a file in the lowest free granules, in the first free entry, or in its own when it is replaced, which then
    ///  keeps the date it was made, its other attributes and its passwords. A program is whole sectors, the last filled out with
    ///  zeros.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <param name="extension">Its extension, or empty.</param>
    /// <param name="contents">Its bytes.</param>
    /// <param name="there">The file to replace, or null for a new one.</param>
    /// <param name="bad">What says that a sector's checksum was bad, so that its granule is left alone.</param>
    /// <param name="isCopy">Whether they are the same bytes, so that the file's records stay as they are.</param>
    /// <exception cref="InvalidOperationException">The file does not fit.</exception>
    internal void Write(
        string name,
        string extension,
        ReadOnlySpan<byte> contents,
        Model2File? there,
        Func<int, bool> bad,
        bool isCopy = false)
    {
        string shown = extension.Length == 0 ? name : $"{name}/{extension}";
        byte[] entry = new byte[EntrySize];
        if (there is null)
        {
            entry[4] = NewRecords(contents);
            LdosDisk.Key(name, extension).CopyTo(entry, 5);
            ClearPasswords(entry);
            entry[^2] = 0xFF;
            if (IsOlder) { entry[^3] = 0xFF; }
        }
        else
        {
            Entry(there.Position).CopyTo(entry);

            // The same bytes are the same kind. Text over one of BASIC's programs, or the other way round, has the records that a new file would.
            bool isOther = entry[4] <= 1 && !there.HasVariableRecords && IsText(contents) != WasText(there);
            if (isOther) { entry[4] = NewRecords(contents); }
            Delete(there);
        }

        int position = there?.Position ?? FreeEntry(shown);
        List<int> granules = Free(shown, (contents.Length + (SectorsPerGranule * SectorSize) - 1) / (SectorsPerGranule * SectorSize), bad);
        if (!isCopy) { SetLength(entry, contents); }

        // The file has the space it needs, and no more that CREATE gave it.
        unchecked { entry[0] &= (byte)~Preallocated; }
        SetExtents(entry, granules, shown);
        foreach (int granule in granules) { Mark(granule, free: false); }

        // The last granule is filled out with zeros.
        for (int sector = 0; sector < granules.Count * SectorsPerGranule; sector++)
        {
            int at = SectorOf(granules[sector / SectorsPerGranule], sector % SectorsPerGranule);
            Span<byte> data = _image.AsSpan(at * SectorSize, SectorSize);
            data.Clear();
            int offset = Math.Min(sector * SectorSize, contents.Length);
            contents.Slice(offset, Math.Min(SectorSize, contents.Length - offset)).CopyTo(data);
        }

        Put(position, entry);
    }

    // The lowest free granules.
    private List<int> Free(string shown, int needed, Func<int, bool> bad)
    {
        HashSet<int> used = Used();
        List<int> free = [];
        for (int granule = 0; granule < Granules; granule++)
        {
            bool isFree = !IsReserved(granule / GranulesPerTrack)
                && !IsUsed(granule)
                && !IsLockedOut(granule)
                && !used.Contains(granule)
                && !Enumerable.Range(SectorOf(granule, 0), SectorsPerGranule).Any(bad);

            if (isFree) { free.Add(granule); }
        }

        return free.Count >= needed
            ? free[..needed]
            : throw new InvalidOperationException(
                $"{shown} does not fit on the disk: it needs {needed} granules of {SectorsPerGranule} sectors, and the disk has {free.Count} free.");
    }

    // Records of one byte, as BUILD and BASIC's text have, end a file anywhere. BASIC takes a file for one of its own
    // programs, not for text, when its records are sectors.
    private static byte NewRecords(ReadOnlySpan<byte> contents) =>
        contents.Length % SectorSize == 0 && !IsText(contents) ? (byte)0 : (byte)1;

    private static bool IsText(ReadOnlySpan<byte> contents) => !contents.Contains((byte)0);

    private bool WasText(Model2File file)
    {
        try
        {
            return IsText(Contents(file));
        }
        catch (InvalidDataException)
        {
            return true;
        }
    }

    // Says where a file ends. Its records keep their length when they fill the file, and else become bytes.
    private static void SetLength(Span<byte> entry, ReadOnlySpan<byte> contents)
    {
        // The systems run only a file that is marked as a program, and 2.0 only one whose records fill its sectors.
        int last = -1;
        bool isProgram = IsProgram(contents);
        unchecked { entry[0] = isProgram ? (byte)((entry[0] | Program) & 0xFD) : (byte)(entry[0] & ~Program); }
        if (isProgram)
        {
            entry[4] = 0;
            last = (contents.Length - 1) / SectorSize * SectorSize;
        }
        else if ((entry[0] & 0x02) != 0)
        {
            last = LastRecord(contents);
        }
        else if (contents.Length != 0)
        {
            int length = entry[4] == 0 ? SectorSize : entry[4];
            last = contents.Length % length == 0 ? contents.Length - length : -1;
        }

        if (last < 0 && contents.Length != 0)
        {
            entry[0] &= 0xFD;
            entry[4] = 1;
            last = contents.Length - 1;
        }

        entry[3] = contents.Length == 0 ? (byte)0xFF : (byte)last;
        BinaryPrimitives.WriteUInt16LittleEndian(entry[LastSector..], contents.Length == 0 ? Nothing : (ushort)(last / SectorSize));
    }

    // Whether the bytes are a program as DUMP writes one and the systems' own are: its name in a record of kind 5, blocks
    // that load in ones of kind 1, and at the end where it starts, in one of kind 2, or 3 when it does not run by itself.
    // Some have a record of kind 0 too. What is after the last is only the rest of its sector.
    private static bool IsProgram(ReadOnlySpan<byte> contents)
    {
        bool loads = false;
        for (int offset = 0; offset + 4 <= contents.Length;)
        {
            (byte kind, int length) = (contents[offset], contents[offset + 1]);
            if (kind is 2 or 3) { return loads && length == 2; }
            if (kind is not (0 or 1 or 5) || (offset == 0 && kind == 0)) { return false; }

            // A block's length counts its address, so that these are its longest.
            loads |= kind == 1;
            offset += 2 + (kind == 1 && length <= 2 ? length + 256 : length);
        }

        return false;
    }

    // Where the last of the records that start with their lengths does, or -1 when the bytes are not such records.
    private static int LastRecord(ReadOnlySpan<byte> contents)
    {
        int last = -1;
        for (int offset = 0; offset < contents.Length;)
        {
            last = offset;
            offset += contents[offset] == 0 ? SectorSize : contents[offset];
            if (offset > contents.Length) { return -1; }
        }

        return last;
    }

    private static void SetExtents(Span<byte> entry, List<int> granules, string shown)
    {
        Span<byte> extents = entry.Slice(FirstExtent, Extents * 2);
        extents.Fill(0xFF);
        int extent = -2;
        for (int index = 0; index < granules.Count; index++)
        {
            int granule = granules[index];
            bool goesOn = index != 0 && granules[index - 1] == granule - 1;
            if (goesOn && extents[extent + 1] % MostGranulesInExtent != MostGranulesInExtent - 1)
            {
                extents[extent + 1]++;
                continue;
            }

            extent += 2;
            if (extent == extents.Length)
            {
                throw new InvalidOperationException($"{shown} does not fit on the disk: its free granules are in more than the {Extents} pieces that a file can have.");
            }

            extents[extent] = (byte)(granule / GranulesPerTrack);
            extents[extent + 1] = (byte)(granule % GranulesPerTrack << 5);
        }
    }

    // The granules of every file, as far as a damaged file's extents can be followed.
    private HashSet<int> Used() => [.. Files().SelectMany(GranulesOf)];

    private int FreeEntry(string shown)
    {
        for (int position = 0; position < EntryCount; position++)
        {
            if (!HasEntry(position)) { return position; }
        }

        throw new InvalidOperationException($"{shown} does not fit on the disk: its directory is full.");
    }

    // Writes an entry, and its hash.
    private void Put(int position, ReadOnlySpan<byte> entry)
    {
        entry.CopyTo(Entry(position));
        _image[_hashes + position] = LdosDisk.Hash(entry.Slice(5, 11));
    }

    /// <summary>
    ///  Deletes a file, as <c>KILL</c> does.
    /// </summary>
    /// <param name="file">The file.</param>
    internal void Delete(Model2File file)
    {
        IReadOnlyList<int> granules = GranulesOf(file);
        ClearEntry(Entry(file.Position), IsOlder);
        _image[_hashes + file.Position] = 0;

        // A granule that another file has too stays in use, and the system's, which a damaged entry can name.
        HashSet<int> others = Used();
        foreach (int granule in granules)
        {
            if (!others.Contains(granule) && !IsReserved(granule / GranulesPerTrack)) { Mark(granule, free: true); }
        }
    }

    /// <summary>
    ///  Makes an entry one with no file, as <c>FORMAT</c> and <c>KILL</c> leave it.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="isOlder">Whether it is on a disk of TRSDOS 1.2, not of 2.0.</param>
    internal static void ClearEntry(Span<byte> entry, bool isOlder)
    {
        entry.Clear();
        entry.Slice(5, 11).Fill((byte)' ');
        entry.Slice(FirstExtent, Extents * 2).Fill(0xFF);
        entry[^2] = 0xFF;
        entry[isOlder ? ^3 : ^1] = 0xFF;
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">Its new name.</param>
    /// <param name="extension">Its new extension, or empty.</param>
    internal void Rename(Model2File file, string name, string extension)
    {
        byte[] entry = Entry(file.Position).ToArray();
        LdosDisk.Key(name, extension).CopyTo(entry, 5);
        Put(file.Position, entry);
    }

    /// <summary>
    ///  Takes a file's passwords off, and its protection.
    /// </summary>
    /// <param name="file">The file.</param>
    internal void Unlock(Model2File file)
    {
        Span<byte> entry = Entry(file.Position);
        ClearPasswords(entry);
        entry[ProtectionLevel] = 0;
    }

    private static void ClearPasswords(Span<byte> entry)
    {
        BinaryPrimitives.WriteUInt16LittleEndian(entry[AccessPassword..], BlankPassword);
        BinaryPrimitives.WriteUInt16LittleEndian(entry[UpdatePassword..], BlankPassword);
    }

    /// <summary>
    ///  Makes the copy that TRSDOS 2.0 keeps of the directory the same as it.
    /// </summary>
    internal void UpdateCopy()
    {
        if (Copy is not { } copy) { return; }
        const int TrackSize = SectorsPerTrack * SectorSize;
        _image.AsSpan(Directory * TrackSize, TrackSize).CopyTo(_image.AsSpan(copy * TrackSize));
    }
}
