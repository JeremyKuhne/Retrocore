// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  Changes the files on an LDOS, TRSDOS 6 or LS-DOS disk (<see cref="LdosDisk"/>).
/// </summary>
/// <remarks>
///  <para>
///   From <i>The Programmer's Guide to TRSDOS Version 6</i> (chapters 5 and 6): a file with more than four extents goes
///   on in extension entries, each with a HIT position of its own that has the file's hash. Removing a file frees its
///   granules, zeros its extension entries, frees their HIT positions and its own, and leaves its own entry but for the
///   bit that says it is in use. A change sets the flag of a file not backed up since, and clears the file's date, since
///   the systems' dates end before today's.
///  </para>
/// </remarks>
internal static class LdosChanges
{
    private const int EntrySize = 32;
    private const int Extents = 4;
    private const int MostGranulesInExtent = 32;
    private const byte Extension = 0x80;
    private const byte System = 0x40;
    private const byte Changed = 0x40;
    private const byte MadeByCreate = 0x80;

    // The same bits where an entry has no date (NEWDOS/80 Version 2.0, section 5.7): the file does not grow, keeps the
    // room past its end, and was written to since it was last copied.
    private const byte OlderKeepsRoom = 0x40;
    private const byte OlderFlags = 0x80 | OlderKeepsRoom;
    private const byte OlderChanged = 0x20;

    /// <summary>
    ///  Adds a file that the disk does not have, in the lowest free granules, with no passwords.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="extension">Its extension, or empty.</param>
    /// <param name="contents">Its bytes.</param>
    /// <exception cref="ArgumentException">The name or extension is not one.</exception>
    /// <exception cref="InvalidOperationException">The file does not fit. Nothing is written.</exception>
    internal static void Add(LdosLayout layout, string name, string extension, ReadOnlySpan<byte> contents)
    {
        byte[] entry = new byte[EntrySize];
        entry[0] = LdosDisk.InUse;
        entry[1] = ChangedFlag(layout);
        LdosDisk.Key(name, extension).CopyTo(entry, 5);
        entry[16] = LdosDisk.BlankPassword & 0xFF;
        entry[17] = LdosDisk.BlankPassword >> 8;
        ClearUser(layout, entry);
        Store(layout, entry, extension.Length == 0 ? name : $"{name}/{extension}", contents, least: 0, LdosDisk.Slots(layout));
    }

    /// <summary>
    ///  Replaces a file's contents. Its entry stays where it is, with its name, attributes, record length and passwords.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its new bytes.</param>
    /// <param name="isCopy">Whether they are the same bytes, so that the file keeps its date and flags.</param>
    /// <exception cref="InvalidDataException">The file's extents are damaged.</exception>
    /// <exception cref="InvalidOperationException">The new contents do not fit, and the file is gone.</exception>
    internal static void Replace(LdosLayout layout, LdosFile file, ReadOnlySpan<byte> contents, bool isCopy = false)
    {
        byte[] entry = layout.Entry(file.Position);

        // A file made by CREATE keeps the room it has, as an older system's can be told to.
        int least = (entry[1] & KeepsRoom(layout)) == 0
            ? 0
            : Chain(layout, file.Position, file.FullName).Sum(position => Granules(layout, layout.Entry(position), file.FullName).Count());

        Delete(layout, file);
        if (!isCopy)
        {
            entry[1] = (byte)((entry[1] & (layout.IsOlder ? OlderFlags : MadeByCreate)) | ChangedFlag(layout));
            entry[2] = 0;
            if (layout.HasTimes) { ClearUser(layout, entry); }
        }

        Store(layout, entry, file.FullName, contents, least, [file.Position, .. LdosDisk.Slots(layout)]);
    }

    /// <summary>
    ///  Deletes a file, as the systems' <c>REMOVE</c> does.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <param name="file">The file.</param>
    /// <exception cref="InvalidDataException">The file's extents are damaged.</exception>
    internal static void Delete(LdosLayout layout, LdosFile file)
    {
        byte[] gat = layout.Read(layout.Directory, 0);
        byte[] hit = layout.Read(layout.Directory, 1);

        // A granule that another file has too stays in use.
        HashSet<(int Cylinder, int Granule)> others = Used(layout, except: file.Position);
        List<int> chain = [.. Chain(layout, file.Position, file.FullName)];
        foreach (int position in chain)
        {
            byte[] entry = layout.Entry(position);
            foreach ((int cylinder, int granule) in Granules(layout, entry, file.FullName))
            {
                if (!others.Contains((cylinder, granule))) { gat[cylinder] &= (byte)~(1 << granule); }
            }
        }

        foreach (int position in chain)
        {
            byte[] entry = new byte[EntrySize];
            if (position == file.Position)
            {
                entry = layout.Entry(position);
                entry[0] &= unchecked((byte)~LdosDisk.InUse);
            }

            layout.WriteEntry(position, entry);
            hit[position] = 0;
        }

        layout.Write(layout.Directory, 1, hit);
        layout.Write(layout.Directory, 0, gat);
    }

    /// <summary>
    ///  Finds the deleted files, whoever has their granules now.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <returns>
    ///  Each file, the granules of its entry as far as they can be followed, and whether those are all that it had.
    /// </returns>
    internal static IReadOnlyList<(LdosFile File, IReadOnlyList<(int Cylinder, int Granule)> Granules, bool IsWhole)> Deleted(LdosLayout layout)
    {
        byte[] hit = layout.Read(layout.Directory, 1);
        List<(LdosFile File, IReadOnlyList<(int Cylinder, int Granule)> Granules, bool IsWhole)> files = [];
        foreach (int position in LdosDisk.Slots(layout))
        {
            byte[] entry = layout.Entry(position);
            LdosFile file = LdosDisk.File(layout, entry, position, hit[position]);
            if (hit[position] != 0
                || (entry[0] & (LdosDisk.InUse | Extension | System)) != 0
                || !LdosDisk.IsName(file.Name, file.Extension))
            {
                continue;
            }

            // The entries that a file goes on in were cleared, so one that did is not whole.
            bool isWhole = Link(entry) is null;
            HashSet<(int Cylinder, int Granule)> granules = [];
            try
            {
                foreach ((int, int) granule in Granules(layout, entry, file.FullName))
                {
                    isWhole &= granules.Add(granule);
                }
            }
            catch (InvalidDataException)
            {
                isWhole = false;
            }

            files.Add((file, [.. granules], isWhole && granules.Count * layout.SectorsPerGranule >= file.Sectors));
        }

        return files;
    }

    /// <summary>
    ///  Puts a deleted file back, one that <see cref="Deleted"/> gives as whole.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <param name="position">The position of its entry.</param>
    /// <param name="name">Its name, which no other file on the disk has.</param>
    /// <param name="extension">Its extension, or empty.</param>
    /// <exception cref="ArgumentException">The name or extension is not one.</exception>
    internal static void Recover(LdosLayout layout, int position, string name, string extension)
    {
        byte[] key = LdosDisk.Key(name, extension);
        byte[] gat = layout.Read(layout.Directory, 0);
        byte[] hit = layout.Read(layout.Directory, 1);
        byte[] entry = layout.Entry(position);
        entry[0] |= LdosDisk.InUse;
        key.CopyTo(entry, 5);
        foreach ((int cylinder, int granule) in Granules(layout, entry, name))
        {
            gat[cylinder] |= (byte)(1 << granule);
        }

        hit[position] = LdosDisk.Hash(key);
        layout.WriteEntry(position, entry);
        layout.Write(layout.Directory, 1, hit);
        layout.Write(layout.Directory, 0, gat);
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <param name="file">The file.</param>
    /// <param name="name">Its new name, which no other file on the disk has.</param>
    /// <param name="extension">Its new extension, or empty.</param>
    /// <exception cref="ArgumentException">The name or extension is not one.</exception>
    /// <exception cref="InvalidDataException">The file's extension entries are damaged.</exception>
    internal static void Rename(LdosLayout layout, LdosFile file, string name, string extension)
    {
        byte[] key = LdosDisk.Key(name, extension);
        byte[] hit = layout.Read(layout.Directory, 1);
        foreach (int position in Chain(layout, file.Position, file.FullName)) { hit[position] = LdosDisk.Hash(key); }
        byte[] entry = layout.Entry(file.Position);
        key.CopyTo(entry, 5);
        layout.WriteEntry(file.Position, entry);
        layout.Write(layout.Directory, 1, hit);
    }

    /// <summary>
    ///  Takes a file's passwords away, and gives anyone all access to it.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <param name="file">The file.</param>
    internal static void Unlock(LdosLayout layout, LdosFile file)
    {
        byte[] entry = layout.Entry(file.Position);
        entry[0] &= 0xF8;
        entry[16] = LdosDisk.BlankPassword & 0xFF;
        entry[17] = LdosDisk.BlankPassword >> 8;
        if (!layout.HasTimes) { ClearUser(layout, entry); }
        layout.WriteEntry(file.Position, entry);
    }

    /// <summary>
    ///  Gets whether every entry in use, or with a hash in the HIT, is a file's that the directory lists, or goes on from
    ///  one, and every file's extents can be followed to their end.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <returns>Whether it is.</returns>
    internal static bool FollowsEveryEntry(LdosLayout layout)
    {
        HashSet<int> followed = [];
        try
        {
            foreach (LdosFile file in LdosDisk.Entries(layout))
            {
                foreach (int position in Chain(layout, file.Position, file.FullName))
                {
                    if (!followed.Add(position)) { return false; }
                    _ = Granules(layout, layout.Entry(position), file.FullName).Count();
                }
            }
        }
        catch (InvalidDataException)
        {
            return false;
        }

        byte[] hit = layout.Read(layout.Directory, 1);
        return LdosDisk.AllSlots(layout).All(position => followed.Contains(position)
            || (hit[position] == 0 && (layout.Entry(position)[0] & LdosDisk.InUse) == 0));
    }

    /// <summary>
    ///  Gets whether a file is the system's, which it finds by the place of its entry.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsSystem(LdosFile file) => (file.Attributes & System) != 0;

    private static byte ChangedFlag(LdosLayout layout) => layout.IsOlder ? OlderChanged : Changed;

    private static byte KeepsRoom(LdosLayout layout) => layout.IsOlder ? OlderKeepsRoom : MadeByCreate;

    // The user's password, blank, or the time of a disk that has that there, not set.
    private static void ClearUser(LdosLayout layout, byte[] entry)
    {
        entry[18] = layout.HasTimes ? (byte)0 : (byte)(LdosDisk.BlankPassword & 0xFF);
        entry[19] = layout.HasTimes ? (byte)0 : (byte)(LdosDisk.BlankPassword >> 8);
    }

    // Writes a file's contents in the lowest free granules, and its entry, filled in, in the first free position of
    // those given. It takes at least so many granules.
    private static void Store(LdosLayout layout, byte[] entry, string file, ReadOnlySpan<byte> contents, int least, IEnumerable<int> slots)
    {
        byte[] gat = layout.Read(layout.Directory, 0);
        byte[] hit = layout.Read(layout.Directory, 1);
        int sectors = (contents.Length + LdosDisk.SectorSize - 1) / LdosDisk.SectorSize;
        int granules = Math.Max(least, (sectors + layout.SectorsPerGranule - 1) / layout.SectorsPerGranule);
        HashSet<(int Cylinder, int Granule)> used = Used(layout, except: -1);
        List<(int Cylinder, int Granule)> free =
        [
            .. layout.Granules().Where(granule => (gat[granule.Cylinder] & (1 << granule.Granule)) == 0
                && !used.Contains(granule)
                && !layout.IsBad(granule.Cylinder, granule.Granule))
        ];

        if (free.Count < granules || sectors > 0xFFFF)
        {
            throw new InvalidOperationException(
                $"{file} does not fit on the disk: it needs {granules} granules of {layout.SectorsPerGranule} sectors, and the disk has {free.Count} free.");
        }

        List<(int Cylinder, int Granule, int Count)> extents = Runs(layout, free.Take(granules));
        int entries = Math.Max(1, (extents.Count + Extents - 1) / Extents);
        List<int> positions = [.. slots.Where(position => hit[position] == 0 && (layout.Entry(position)[0] & LdosDisk.InUse) == 0).Distinct().Take(entries)];
        if (positions.Count < entries)
        {
            throw new InvalidOperationException($"{file} does not fit on the disk: its directory is full.");
        }

        // The file's sectors, the last filled out with zeros, then its granules marked in use.
        for (int written = 0; written < sectors; written++)
        {
            (int cylinder, int granule) = free[written / layout.SectorsPerGranule];
            byte[] data = new byte[LdosDisk.SectorSize];
            int offset = written * LdosDisk.SectorSize;
            contents.Slice(offset, Math.Min(LdosDisk.SectorSize, contents.Length - offset)).CopyTo(data);
            layout.Write(cylinder, (granule * layout.SectorsPerGranule) + (written % layout.SectorsPerGranule), data);
        }

        foreach ((int cylinder, int granule) in free.Take(granules)) { gat[cylinder] |= (byte)(1 << granule); }

        entry[3] = (byte)(contents.Length % LdosDisk.SectorSize);
        entry[20] = (byte)sectors;
        entry[21] = (byte)(sectors >> 8);
        byte hash = LdosDisk.Hash(entry.AsSpan(5, 11));
        for (int index = 0; index < entries; index++)
        {
            byte[] part = entry;
            if (index > 0)
            {
                part = new byte[EntrySize];
                part[0] = Extension | LdosDisk.InUse;
                part[1] = (byte)positions[index - 1];
            }

            part.AsSpan(22).Fill(0xFF);
            int place = 22;
            foreach ((int cylinder, int granule, int count) in extents.Skip(index * Extents).Take(Extents))
            {
                part[place++] = (byte)cylinder;
                part[place++] = (byte)((granule << 5) | (count - 1));
            }

            if (index + 1 < entries)
            {
                part[30] = 0xFE;
                part[31] = (byte)positions[index + 1];
            }

            layout.WriteEntry(positions[index], part);
            hit[positions[index]] = hash;
        }

        layout.Write(layout.Directory, 1, hit);
        layout.Write(layout.Directory, 0, gat);
    }

    // Granules as extents of those that follow each other.
    private static List<(int Cylinder, int Granule, int Count)> Runs(LdosLayout layout, IEnumerable<(int Cylinder, int Granule)> granules)
    {
        List<(int Cylinder, int Granule, int Count)> extents = [];
        (int Cylinder, int Granule) next = (-1, 0);
        foreach ((int cylinder, int granule) in granules)
        {
            if (next == (cylinder, granule) && extents[^1].Count < MostGranulesInExtent)
            {
                extents[^1] = extents[^1] with { Count = extents[^1].Count + 1 };
            }
            else
            {
                extents.Add((cylinder, granule, 1));
            }

            next = layout.Next(cylinder, granule);
        }

        return extents;
    }

    // The granules of every file but one, as far as a damaged file's extents can be followed.
    private static HashSet<(int Cylinder, int Granule)> Used(LdosLayout layout, int except)
    {
        HashSet<(int Cylinder, int Granule)> used = [];
        foreach (LdosFile file in LdosDisk.Entries(layout).Where(file => file.Position != except))
        {
            try
            {
                foreach (int position in Chain(layout, file.Position, file.FullName))
                {
                    foreach ((int, int) granule in Granules(layout, layout.Entry(position), file.FullName))
                    {
                        used.Add(granule);
                    }
                }
            }
            catch (InvalidDataException)
            {
                // The table still says what the rest of the file uses.
            }
        }

        return used;
    }

    // The positions of a file's entry and its extension entries, as far as they lead.
    private static IEnumerable<int> Chain(LdosLayout layout, int position, string file)
    {
        yield return position;
        byte[] entry = layout.Entry(position);
        while (Link(entry) is { } next)
        {
            if ((next & 0x1F) >= layout.DirectorySectors)
            {
                throw new InvalidDataException($"{file}'s extension entries lead out of the directory.");
            }

            entry = layout.Entry(next);
            if (!LdosDisk.IsExtension(entry, position))
            {
                throw new InvalidDataException($"{file}'s extents go on in an entry that is not its extension.");
            }

            position = next;
            yield return next;
        }
    }

    // The position that the first pair to end an entry's extents leads to, or null.
    private static int? Link(byte[] entry)
    {
        for (int pair = 0; pair <= Extents; pair++)
        {
            byte cylinder = entry[22 + (pair * 2)];
            if (cylinder == 0xFE) { return entry[23 + (pair * 2)]; }
            if (cylinder == 0xFF) { return null; }
        }

        return null;
    }

    // The granules of one entry's extents.
    private static IEnumerable<(int Cylinder, int Granule)> Granules(LdosLayout layout, byte[] entry, string file)
    {
        for (int pair = 0; pair < Extents && entry[22 + (pair * 2)] < 0xFE; pair++)
        {
            byte place = entry[23 + (pair * 2)];
            (int Cylinder, int Granule) at = (entry[22 + (pair * 2)], place >> 5);
            for (int run = 0; run <= (place & 0x1F); run++)
            {
                if (at.Cylinder >= layout.Cylinders || at.Granule >= layout.GranulesPerCylinder)
                {
                    throw new InvalidDataException($"{file}'s extents go past the disk's end.");
                }

                yield return at;
                at = layout.Next(at.Cylinder, at.Granule);
            }
        }
    }
}
