// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Trs80;

/// <summary>
///  A disk of the Model III's TRSDOS 1.3, as an array of its sectors: files in granules of 3 sectors, named in a
///  directory on a track of its own.
/// </summary>
/// <remarks>
///  <para>
///   The disk has 40 tracks of 18 sectors of 256 bytes, numbered from 1, and 6 granules to a track. The boot sector's
///   second byte is the directory's track, 17. Its first sector is the granule allocation table (GAT): a byte for each
///   track, a bit for each granule, set when it is in use; from <c>$60</c> a byte for each track, <c>$FF</c> when
///   <c>FORMAT</c> found it flawed, which nothing is written on; at <c>$CE</c> the hash of the master password, and from
///   <c>$D0</c> the disk's name and date. Its second is the hash index table (HIT): a byte for each of the directory's 80
///   entries in turn, 0 when it is free, else the hash of the file's name, which is LDOS's; and from <c>$E0</c>, on a disk
///   that starts the machine, where the system's own files are. The 16 sectors after have five entries of 48 bytes each.
///  </para>
///  <para>
///   An entry is its attributes, which are LDOS's; the month and the year less 1900 that the file was made; the bytes it
///   uses past its whole sectors; its record length (0 for 256); its name and extension padded with spaces to 8 and 3;
///   the hashes of its update and access passwords (<c>$5CEF</c> for none); its number of whole sectors, low byte first;
///   and 13 extents, each a track and a byte of the granule it starts at in bits 5 to 7 and the granules it runs for in
///   bits 0 to 4, which go on onto the next tracks. <c>$FF</c> ends them. <c>KILL</c> clears the entry, so a deleted file
///   leaves nothing to find it by.
///  </para>
///  <para>
///   The <see href="https://archive.org/details/TRS-80_Model_III_Disk_System_Owners_Manual">TRS-80 Model III Disk System
///   Owner's Manual</see> gives the granules, the extents and what <c>DIR</c> shows.
///   The rest is what TRSDOS 1.3 leaves on a disk after <c>CREATE</c>, <c>DUMP</c>, <c>ATTRIB</c>, <c>KILL</c> and
///   <c>FORMAT</c>, and what its <c>DIR</c> says of it.
///  </para>
/// </remarks>
internal static class Trsdos13Disk
{
    /// <summary>
    ///  The tracks of a disk.
    /// </summary>
    internal const int Tracks = 40;

    /// <summary>
    ///  The sectors on a track, numbered from 1.
    /// </summary>
    internal const int SectorsPerTrack = 18;

    /// <summary>
    ///  The sectors in a granule.
    /// </summary>
    internal const int SectorsPerGranule = 3;

    /// <summary>
    ///  The granules on a disk.
    /// </summary>
    internal const int Granules = Tracks * GranulesPerTrack;

    private const int GranulesPerTrack = SectorsPerTrack / SectorsPerGranule;
    private const byte AllGranules = (1 << GranulesPerTrack) - 1;
    private const int EntryCount = 80;
    private const int EntrySize = 48;
    private const int EntriesPerSector = 5;
    private const int Extents = 13;
    private const int FirstExtent = 22;
    private const int MostGranulesInExtent = 0x1F;
    private const int FlawedTracks = 0x60;
    private const int SystemExtents = 0xE0;
    private const ushort BlankPassword = 0x5CEF;

    /// <summary>
    ///  Finds a disk's directory.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <returns>Its track, or null when the disk is not TRSDOS 1.3's.</returns>
    internal static int? DirectoryOf(ReadOnlySpan<byte> image)
    {
        // The boot sector starts with cp and the directory's track, whose granules are in use.
        int track = image[1];
        if (image[0] != 0xFE || track is 0 or >= Tracks) { return null; }
        ReadOnlySpan<byte> table = Table(image);
        if (table[track] != AllGranules
            || table[..Tracks].ContainsAnyExceptInRange((byte)0, AllGranules)
            || table.Slice(0xD0, 8).ContainsAnyExceptInRange((byte)' ', (byte)'~'))
        {
            return null;
        }

        // With no names, the table of their hashes is all free. With any, most have their hashes there.
        IReadOnlyList<LdosFile> files = Entries(image);
        ReadOnlySpan<byte> hashes = Hashes(image)[..EntryCount];
        int fits = files.Count(file => file.HashFits);
        return files.Count == 0 ? (hashes.ContainsAnyExcept((byte)0) ? null : track) : fits * 2 >= files.Count ? track : null;
    }

    /// <summary>
    ///  Gets the table of the granules in use, a byte for each track.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <returns>The sector.</returns>
    internal static ReadOnlySpan<byte> Table(ReadOnlySpan<byte> image) => image.Slice(DirectorySector(image, 0), LdosDisk.SectorSize);

    private static ReadOnlySpan<byte> Hashes(ReadOnlySpan<byte> image) => image.Slice(DirectorySector(image, 1), LdosDisk.SectorSize);

    private static int DirectorySector(ReadOnlySpan<byte> image, int sector) => ((image[1] * SectorsPerTrack) + sector) * LdosDisk.SectorSize;

    private static int EntryAt(ReadOnlySpan<byte> image, int position) =>
        DirectorySector(image, 2 + (position / EntriesPerSector)) + (position % EntriesPerSector * EntrySize);

    /// <summary>
    ///  Gets whether a granule is in use.
    /// </summary>
    /// <param name="table">The table.</param>
    /// <param name="granule">The granule, from 0 across the disk.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsUsed(ReadOnlySpan<byte> table, int granule) =>
        (table[granule / GranulesPerTrack] & (1 << (granule % GranulesPerTrack))) != 0;

    /// <summary>
    ///  Gets whether a granule is on a track that <c>FORMAT</c> found flawed, whatever the table says of its use.
    /// </summary>
    /// <param name="table">The table.</param>
    /// <param name="granule">The granule, from 0 across the disk.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsFlawed(ReadOnlySpan<byte> table, int granule) =>
        table[FlawedTracks + (granule / GranulesPerTrack)] == 0xFF;

    /// <summary>
    ///  Gets the granules that are not for files, whatever the table says of them: the boot sector's, the directory's
    ///  track, and what the system's own files have, none of which has an entry.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <returns>The granules.</returns>
    internal static IReadOnlySet<int> Reserved(ReadOnlySpan<byte> image)
    {
        HashSet<int> reserved = [0, .. Enumerable.Range(image[1] * GranulesPerTrack, GranulesPerTrack)];
        ReadOnlySpan<byte> extents = Hashes(image)[SystemExtents..];
        for (int extent = 0; extent < extents.Length; extent += 2)
        {
            // These have the granules first, and then the track.
            (byte place, byte track) = (extents[extent], extents[extent + 1]);
            if (track >= Tracks) { continue; }
            reserved.UnionWith(Enumerable.Range((track * GranulesPerTrack) + (place >> 5), place & MostGranulesInExtent));
        }

        return reserved;
    }

    /// <summary>
    ///  Marks a granule free or in use.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <param name="granule">The granule, from 0 across the disk.</param>
    /// <param name="free">Whether it is free.</param>
    internal static void Mark(byte[] image, int granule, bool free)
    {
        ref byte track = ref image[DirectorySector(image, 0) + (granule / GranulesPerTrack)];
        byte bit = (byte)(1 << (granule % GranulesPerTrack));
        track = (byte)(free ? track & ~bit : track | bit);
    }

    /// <summary>
    ///  Gets whether the disk starts the machine, so that granules no file has are the system's.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <returns>Whether it does.</returns>
    internal static bool HasSystem(ReadOnlySpan<byte> image) => Hashes(image)[SystemExtents..].ContainsAnyExcept((byte)0xFF);

    /// <summary>
    ///  Gets the files that the directory names, in its order.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <returns>The files.</returns>
    internal static IReadOnlyList<LdosFile> Entries(ReadOnlySpan<byte> image)
    {
        List<LdosFile> files = [];
        for (int position = 0; position < EntryCount; position++)
        {
            byte hash = Hashes(image)[position];
            ReadOnlySpan<byte> entry = Entry(image, position);
            if (hash == 0 || (entry[0] & LdosDisk.InUse) == 0) { continue; }
            int length = (BinaryPrimitives.ReadUInt16LittleEndian(entry[20..]) * LdosDisk.SectorSize) + entry[3];
            bool owned = BinaryPrimitives.ReadUInt16LittleEndian(entry[16..]) != BlankPassword;
            bool user = BinaryPrimitives.ReadUInt16LittleEndian(entry[18..]) != BlankPassword;
            files.Add(new(
                Encoding.ASCII.GetString(entry.Slice(5, 8)).TrimEnd(),
                Encoding.ASCII.GetString(entry.Slice(13, 3)).TrimEnd(),
                entry[0],
                length,
                SectorsOf(length),
                position,
                LdosDisk.Hash(entry.Slice(5, 11)) == hash,
                Locked: owned && (user || (entry[0] & 0x07) > 1)));
        }

        return files;
    }

    private static ReadOnlySpan<byte> Entry(ReadOnlySpan<byte> image, int position) => image.Slice(EntryAt(image, position), EntrySize);

    private static int SectorsOf(int length) => (length + LdosDisk.SectorSize - 1) / LdosDisk.SectorSize;

    /// <summary>
    ///  Gets whether every entry in use is a file that can be followed to its end, so that what no file has is known.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <returns>Whether they are.</returns>
    internal static bool FollowsEveryEntry(ReadOnlySpan<byte> image)
    {
        IReadOnlyList<LdosFile> files = Entries(image);
        for (int position = 0; position < EntryCount; position++)
        {
            bool used = Hashes(image)[position] != 0 || (Entry(image, position)[0] & LdosDisk.InUse) != 0;
            if (used && !files.Any(file => file.Position == position)) { return false; }
        }

        foreach (LdosFile file in files)
        {
            if (!Follow(image, file, [])) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  Gets a file's granules, as far as its extents can be followed, those past its end included.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <param name="file">The file.</param>
    /// <returns>The granules, from 0 across the disk, in the file's order.</returns>
    internal static IReadOnlyList<int> GranulesOf(ReadOnlySpan<byte> image, LdosFile file)
    {
        List<int> granules = [];
        Follow(image, file, granules);
        return granules;
    }

    // Adds a file's granules, up to an extent that the disk cannot have.
    private static bool Follow(ReadOnlySpan<byte> image, LdosFile file, List<int> granules)
    {
        ReadOnlySpan<byte> entry = Entry(image, file.Position);
        for (int extent = 0; extent < Extents; extent++)
        {
            int track = entry[FirstExtent + (extent * 2)];
            if (track == 0xFF) { return true; }
            byte place = entry[FirstExtent + (extent * 2) + 1];
            int first = (track * GranulesPerTrack) + (place >> 5);
            int count = place & MostGranulesInExtent;
            if (place >> 5 >= GranulesPerTrack || first + count > Granules) { return false; }
            granules.AddRange(Enumerable.Range(first, count));
        }

        return true;
    }

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <param name="file">The file.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="InvalidDataException">The file's extents end before its bytes, or are off the disk.</exception>
    internal static byte[] Contents(ReadOnlySpan<byte> image, LdosFile file)
    {
        const int GranuleSize = SectorsPerGranule * LdosDisk.SectorSize;
        IReadOnlyList<int> granules = GranulesOf(image, file);
        if (granules.Count * GranuleSize < file.Length)
        {
            throw new InvalidDataException($"{file.FullName}'s extents end before its bytes.");
        }

        byte[] contents = new byte[file.Length];
        for (int offset = 0; offset < contents.Length; offset += GranuleSize)
        {
            Span<byte> part = contents.AsSpan(offset, Math.Min(GranuleSize, contents.Length - offset));
            image.Slice(granules[offset / GranuleSize] * GranuleSize, part.Length).CopyTo(part);
        }

        return contents;
    }

    /// <summary>
    ///  Writes a file in the lowest free granules, in the first free entry, or in its own when it is replaced, which then
    ///  keeps its date, attributes, record length and passwords.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="extension">Its extension, or empty.</param>
    /// <param name="contents">Its bytes.</param>
    /// <param name="there">The file to replace, or null for a new one.</param>
    /// <param name="bad">What says that a sector's checksum was bad, so that its granule is left alone.</param>
    /// <exception cref="InvalidOperationException">The file does not fit.</exception>
    internal static void Write(byte[] image, string name, string extension, ReadOnlySpan<byte> contents, LdosFile? there, Func<int, bool> bad)
    {
        string shown = extension.Length == 0 ? name : $"{name}/{extension}";
        byte[] entry = new byte[EntrySize];
        if (there is null)
        {
            entry[0] = LdosDisk.InUse;
            LdosDisk.Key(name, extension).CopyTo(entry, 5);
            ClearPasswords(entry);
        }
        else
        {
            Entry(image, there.Position).CopyTo(entry);
            Delete(image, there);
        }

        int position = there?.Position ?? FreeEntry(image, shown);
        int sectors = SectorsOf(contents.Length);
        int needed = (sectors + SectorsPerGranule - 1) / SectorsPerGranule;
        HashSet<int> used = [.. Used(image), .. Reserved(image)];
        List<int> free = [];
        for (int granule = 0; granule < Granules; granule++)
        {
            int first = granule * SectorsPerGranule;
            bool isFree = !IsUsed(Table(image), granule)
                && !IsFlawed(Table(image), granule)
                && !used.Contains(granule)
                && !Enumerable.Range(first, SectorsPerGranule).Any(bad);

            if (isFree) { free.Add(granule); }
        }

        if (free.Count < needed)
        {
            throw new InvalidOperationException(
                $"{shown} does not fit on the disk: it needs {needed} granules of {SectorsPerGranule} sectors, and the disk has {free.Count} free.");
        }

        entry[3] = (byte)(contents.Length % LdosDisk.SectorSize);
        BinaryPrimitives.WriteUInt16LittleEndian(entry.AsSpan(20), (ushort)(contents.Length / LdosDisk.SectorSize));
        entry.AsSpan(FirstExtent).Fill(0xFF);
        int extent = -1;
        for (int index = 0; index < needed; index++)
        {
            int granule = free[index];
            int start = FirstExtent + (extent * 2);
            if (extent >= 0 && free[index - 1] == granule - 1 && (entry[start + 1] & MostGranulesInExtent) != MostGranulesInExtent)
            {
                entry[start + 1]++;
            }
            else if (++extent == Extents)
            {
                throw new InvalidOperationException($"{shown} does not fit on the disk: its free granules are in more than the {Extents} pieces that a file can have.");
            }
            else
            {
                entry[start + 2] = (byte)(granule / GranulesPerTrack);
                entry[start + 3] = (byte)((granule % GranulesPerTrack << 5) | 1);
            }

            Mark(image, granule, free: false);
        }

        // The last sector is filled out with zeros.
        for (int sector = 0; sector < sectors; sector++)
        {
            int at = (free[sector / SectorsPerGranule] * SectorsPerGranule) + (sector % SectorsPerGranule);
            Span<byte> data = image.AsSpan(at * LdosDisk.SectorSize, LdosDisk.SectorSize);
            data.Clear();
            int offset = sector * LdosDisk.SectorSize;
            contents.Slice(offset, Math.Min(LdosDisk.SectorSize, contents.Length - offset)).CopyTo(data);
        }

        Put(image, position, entry);
    }

    // The granules of every file, as far as a damaged file's extents can be followed.
    private static HashSet<int> Used(ReadOnlySpan<byte> image)
    {
        HashSet<int> used = [];
        foreach (LdosFile file in Entries(image)) { used.UnionWith(GranulesOf(image, file)); }
        return used;
    }

    private static int FreeEntry(ReadOnlySpan<byte> image, string shown)
    {
        for (int position = 0; position < EntryCount; position++)
        {
            if (Hashes(image)[position] == 0 && (Entry(image, position)[0] & LdosDisk.InUse) == 0)
            {
                return position;
            }
        }

        throw new InvalidOperationException($"{shown} does not fit on the disk: its directory is full.");
    }

    // Writes an entry, and its hash.
    private static void Put(byte[] image, int position, ReadOnlySpan<byte> entry)
    {
        entry.CopyTo(image.AsSpan(EntryAt(image, position)));
        image[DirectorySector(image, 1) + position] = (entry[0] & LdosDisk.InUse) == 0 ? (byte)0 : LdosDisk.Hash(entry.Slice(5, 11));
    }

    /// <summary>
    ///  Deletes a file, as <c>KILL</c> does.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <param name="file">The file.</param>
    internal static void Delete(byte[] image, LdosFile file)
    {
        IReadOnlyList<int> granules = GranulesOf(image, file);
        Put(image, file.Position, new byte[EntrySize]);

        // A granule that another file has too stays in use, and the system's, which a damaged entry can name.
        HashSet<int> others = [.. Used(image), .. Reserved(image)];
        foreach (int granule in granules)
        {
            if (!others.Contains(granule) && !IsFlawed(Table(image), granule))
            {
                Mark(image, granule, free: true);
            }
        }
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <param name="file">The file.</param>
    /// <param name="name">Its new name.</param>
    /// <param name="extension">Its new extension, or empty.</param>
    internal static void Rename(byte[] image, LdosFile file, string name, string extension)
    {
        byte[] entry = Entry(image, file.Position).ToArray();
        LdosDisk.Key(name, extension).CopyTo(entry, 5);
        Put(image, file.Position, entry);
    }

    /// <summary>
    ///  Takes a file's passwords off, and its protection.
    /// </summary>
    /// <param name="image">The disk.</param>
    /// <param name="file">The file.</param>
    internal static void Unlock(byte[] image, LdosFile file)
    {
        byte[] entry = Entry(image, file.Position).ToArray();
        entry[0] &= 0xF8;
        ClearPasswords(entry);
        Put(image, file.Position, entry);
    }

    private static void ClearPasswords(Span<byte> entry)
    {
        BinaryPrimitives.WriteUInt16LittleEndian(entry[16..], BlankPassword);
        BinaryPrimitives.WriteUInt16LittleEndian(entry[18..], BlankPassword);
    }
}
