// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  A disk in the file system of LDOS 5 and its successors, TRSDOS 6 and LS-DOS 6, on the TRS-80 Model I, III, 4 and 4P:
///  files in granules of a cylinder's sectors, named in a directory on a cylinder of its own.
/// </summary>
/// <remarks>
///  <para>
///   Sectors are 256 bytes, numbered from 0 on each track. The boot sector's third byte is the directory's cylinder.
///   Its first sector is the granule allocation table (GAT): a byte for each cylinder, a bit for each granule, set
///   when it is in use or does not exist; at <c>$CB</c> the DOS's version, at <c>$CC</c> the cylinders past 35, at
///   <c>$CD</c> the disk's flags, two-sided in bit 5 and the granules on a cylinder less one in bits 0 to 2, and from
///   <c>$D0</c> the disk's name and date. Its second is the hash index table (HIT): a byte for each directory entry,
///   0 when it is free, else the hash of the file's name. The rest hold the entries, eight of 32 bytes to a sector.
///   The HIT's byte <c>p</c> is entry <c>p >> 5</c> of the directory's sector <c>(p &amp; $1F) + 2</c>, and the
///   first two entries of the first eight sectors are the system's files. The directory's sectors have the deleted
///   data mark, <c>$F8</c>, which a rewritten sector keeps.
///  </para>
///  <para>
///   An entry is its attributes (bit 4 in use, bit 7 an extension of another entry, bits 0 to 2 its protection), its
///   date, the bytes the file uses of its last sector (0 for all of it), its record length (0 for 256), its name and
///   extension padded with spaces, the hashes of its update and access passwords (<c>$4296</c> for none), the number of
///   sectors it uses, low byte first, and four extents and a fifth pair for a link, each extent a cylinder and a byte
///   of the granule it starts at in bits 5 to 7 and the granules it runs for less one in bits 0 to 4, which go on into
///   the next cylinders; <c>$FF</c> ends them, and <c>$FE</c> and an entry's HIT position lead on to an extension
///   entry's.
///  </para>
///  <para>
///   The name's hash takes each of its 11 bytes, padded with spaces, into a byte by exclusive or, rotating the byte
///   left one bit after each; a hash of 0 is 1. Checked against LDOS 5.1.3, TRSDOS 6.0 and LS-DOS 6.3's disks, whose
///   every file's hash is its HIT byte.
///  </para>
/// </remarks>
public static class LdosDisk
{
    /// <summary>
    ///  A sector's bytes.
    /// </summary>
    public const int SectorSize = 256;

    /// <summary>
    ///  The attribute bit of an entry in use.
    /// </summary>
    public const byte InUse = 0x10;

    /// <summary>
    ///  The hash of a blank password, as an entry's update and access passwords give one, low byte first.
    /// </summary>
    public const ushort BlankPassword = 0x4296;

    private const int EntrySize = 32;
    private const int EntriesPerSector = SectorSize / EntrySize;
    private const int Extents = 4;
    private const int MostGranulesInExtent = 32;

    /// <summary>
    ///  Adds a file to the disk, in user files' directory entries and the lowest free granules.
    /// </summary>
    /// <param name="disk">The disk, which the method changes.</param>
    /// <param name="name">The file's name: 1 to 8 capital letters and digits, from a letter.</param>
    /// <param name="extension">Its extension: up to 3 capital letters and digits, from a letter, or empty.</param>
    /// <param name="contents">Its bytes.</param>
    /// <exception cref="ArgumentException">
    ///  The name or extension is not one, the disk already has the file, or the disk is not one the SDK writes: a
    ///  single-sided LDOS disk of 256-byte sectors.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The file does not fit: the disk has too few free granules, they make more than four extents, or the directory
    ///  is full.
    /// </exception>
    public static void Add(FloppyDisk disk, string name, string extension, ReadOnlySpan<byte> contents)
    {
        LdosLayout layout = LdosLayout.Of(disk);
        byte[] key = Key(name, extension);
        string file = Shown(name, extension);
        if (Find(layout, key) is not null) { throw new ArgumentException($"The disk already has {file}."); }

        byte[] gat = layout.Read(layout.Directory, 0);
        byte[] hit = layout.Read(layout.Directory, 1);
        int sectors = (contents.Length + SectorSize - 1) / SectorSize;
        int granules = (sectors + layout.SectorsPerGranule - 1) / layout.SectorsPerGranule;

        // The lowest free granules, in extents of granules that follow each other, the directory's cylinder between.
        List<(int Cylinder, int Granule)> free = [.. layout.Granules().Where(granule => (gat[granule.Cylinder] & (1 << granule.Granule)) == 0)];
        if (free.Count < granules)
        {
            throw new InvalidOperationException(
                $"{file} does not fit on the disk: it needs {granules} granules of {layout.SectorsPerGranule} sectors, and the disk has {free.Count} free.");
        }

        List<(int Cylinder, int Granule, int Count)> extents = [];
        (int Cylinder, int Granule) end = (-1, 0);
        foreach ((int cylinder, int granule) in free.Take(granules))
        {
            if (extents.Count > 0
                && extents[^1].Count < MostGranulesInExtent
                && layout.Next(end.Cylinder, end.Granule) == (cylinder, granule))
            {
                extents[^1] = extents[^1] with { Count = extents[^1].Count + 1 };
            }
            else
            {
                extents.Add((cylinder, granule, 1));
            }

            end = (cylinder, granule);
        }

        if (extents.Count > Extents)
        {
            throw new InvalidOperationException(
                $"{file} does not fit on the disk: its free granules are in {extents.Count} pieces, and an entry holds {Extents}.");
        }

        int slot = -1;
        foreach (int position in Slots(layout))
        {
            if (hit[position] == 0 && (layout.Entry(position)[0] & InUse) == 0)
            {
                slot = position;
                break;
            }
        }

        if (slot < 0)
        {
            throw new InvalidOperationException($"{file} does not fit on the disk: its directory is full.");
        }

        // The file's sectors, the last filled out with zeros, then the granules marked in use.
        int written = 0;
        foreach ((int cylinder, int granule, int count) in extents)
        {
            (int atCylinder, int atGranule) = (cylinder, granule);
            for (int run = 0; run < count; run++)
            {
                for (int sector = 0; sector < layout.SectorsPerGranule && written < sectors; sector++, written++)
                {
                    byte[] data = new byte[SectorSize];
                    contents.Slice(written * SectorSize, Math.Min(SectorSize, contents.Length - (written * SectorSize))).CopyTo(data);
                    layout.Write(atCylinder, (atGranule * layout.SectorsPerGranule) + sector, data);
                }

                gat[atCylinder] |= (byte)(1 << atGranule);
                if (run + 1 < count) { (atCylinder, atGranule) = layout.Next(atCylinder, atGranule); }
            }
        }

        byte[] entry = new byte[EntrySize];
        entry[0] = InUse;
        entry[3] = (byte)(contents.Length % SectorSize);
        key.CopyTo(entry, 5);
        entry[16] = entry[18] = BlankPassword & 0xFF;
        entry[17] = entry[19] = BlankPassword >> 8;
        entry[20] = (byte)sectors;
        entry[21] = (byte)(sectors >> 8);
        entry.AsSpan(22).Fill(0xFF);
        for (int index = 0; index < extents.Count; index++)
        {
            (int cylinder, int granule, int count) = extents[index];
            entry[22 + (index * 2)] = (byte)cylinder;
            entry[23 + (index * 2)] = (byte)((granule << 5) | (count - 1));
        }

        byte[] directory = layout.Read(layout.Directory, (slot & 0x1F) + 2);
        entry.CopyTo(directory, (slot >> 5) * EntrySize);
        hit[slot] = Hash(key);
        layout.Write(layout.Directory, (slot & 0x1F) + 2, directory);
        layout.Write(layout.Directory, 1, hit);
        layout.Write(layout.Directory, 0, gat);
    }

    /// <summary>
    ///  Reads a file from the disk, as far as the number of its sectors and the bytes of its last sector say.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="extension">Its extension, or empty.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="ArgumentException">
    ///  The name or extension is not one, or the disk is not one the SDK reads.
    /// </exception>
    /// <exception cref="FileNotFoundException">The disk has no such file.</exception>
    /// <exception cref="InvalidDataException">
    ///  The file's extents hold fewer sectors than it uses, lead round in a loop, or name a sector the disk lacks.
    /// </exception>
    public static byte[] Read(FloppyDisk disk, string name, string extension)
    {
        LdosLayout layout = LdosLayout.Of(disk);
        byte[] entry = Find(layout, Key(name, extension))
            ?? throw new FileNotFoundException($"The disk has no {Shown(name, extension)}.");

        return Contents(layout, entry, Shown(name, extension));
    }

    /// <summary>
    ///  Reads the contents of a file <see cref="Entries"/> gave.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <param name="file">The file.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file's extents hold fewer sectors than it uses, lead round in a loop, or name a sector the disk lacks.
    /// </exception>
    internal static byte[] Contents(LdosLayout layout, LdosFile file) => Contents(layout, layout.Entry(file.Position), file.FullName);

    private static byte[] Contents(LdosLayout layout, byte[] entry, string shown)
    {
        int sectors = entry[20] | (entry[21] << 8);
        int length = Length(entry);
        byte[] contents = new byte[sectors * SectorSize];
        int read = 0;
        byte[] extents = entry;
        int links = 0;
        for (int pair = 0; read < sectors; pair++)
        {
            if (pair == Extents + 1)
            {
                throw new InvalidDataException($"{shown}'s extents end before its sectors.");
            }

            byte cylinder = extents[22 + (pair * 2)];
            byte place = extents[23 + (pair * 2)];
            if (cylinder == 0xFE)
            {
                // An extension entry's extents follow; a directory has no more entries than its HIT has bytes, so more
                // links than that go round in a loop.
                if (++links > SectorSize)
                {
                    throw new InvalidDataException($"{shown}'s extension entries lead round in a loop.");
                }

                // An extension entry in use has bits 7 and 4 of its first byte set; another's entry is no part of this.
                extents = layout.Entry(place);
                if ((extents[0] & 0x90) != 0x90)
                {
                    throw new InvalidDataException($"{shown}'s extents go on in an entry that is not an extension.");
                }

                pair = -1;
                continue;
            }

            if (cylinder == 0xFF)
            {
                throw new InvalidDataException($"{shown}'s extents end before its sectors.");
            }

            (int atCylinder, int atGranule) = (cylinder, place >> 5);
            for (int run = 0; run <= (place & 0x1F) && read < sectors; run++)
            {
                for (int sector = 0; sector < layout.SectorsPerGranule && read < sectors; sector++, read++)
                {
                    layout.Read(atCylinder, (atGranule * layout.SectorsPerGranule) + sector).CopyTo(contents, read * SectorSize);
                }

                (atCylinder, atGranule) = layout.Next(atCylinder, atGranule);
            }
        }

        return contents[..length];
    }

    /// <summary>
    ///  Gets the files the disk's directory names, as <c>NAME/EXT</c>, extension entries left out, in the HIT's order.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The names.</returns>
    /// <exception cref="ArgumentException">The disk is not one the SDK reads.</exception>
    public static List<string> Files(FloppyDisk disk)
    {
        return [.. Entries(LdosLayout.Of(disk)).Select(file => file.FullName)];
    }

    /// <summary>
    ///  Gets the files the disk's directory names, extension entries left out, in the HIT's order.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <returns>The files.</returns>
    /// <exception cref="InvalidDataException">The disk lacks one of the directory's sectors.</exception>
    internal static IReadOnlyList<LdosFile> Entries(LdosLayout layout)
    {
        byte[] hit = layout.Read(layout.Directory, 1);
        List<LdosFile> files = [];
        foreach (int position in AllSlots(layout))
        {
            byte[] entry = layout.Entry(position);
            if (hit[position] == 0 || (entry[0] & InUse) == 0 || (entry[0] & 0x80) != 0) { continue; }
            files.Add(new(
                Encoding.ASCII.GetString(entry, 5, 8).TrimEnd(),
                Encoding.ASCII.GetString(entry, 13, 3).TrimEnd(),
                entry[0],
                Length(entry),
                entry[20] | (entry[21] << 8),
                position,
                Hash(entry.AsSpan(5, 11)) == hit[position]));
        }

        return files;
    }

    // An entry's file's bytes: whole sectors, but for the last, whose bytes are 0 for all of it.
    private static int Length(byte[] entry)
    {
        int sectors = entry[20] | (entry[21] << 8);
        return sectors == 0 ? 0 : ((sectors - 1) * SectorSize) + (entry[3] == 0 ? SectorSize : entry[3]);
    }

    /// <summary>
    ///  Gets the hash of a file's name and extension, padded with spaces to 8 and 3, as the HIT keeps it.
    /// </summary>
    /// <param name="key">The 11 bytes.</param>
    /// <returns>The hash, never 0.</returns>
    public static byte Hash(ReadOnlySpan<byte> key)
    {
        byte hash = 0;
        foreach (byte value in key)
        {
            hash ^= value;
            hash = (byte)((hash << 1) | (hash >> 7));
        }

        return hash == 0 ? (byte)1 : hash;
    }

    // The entry of a file in use, by its 11-byte name and extension, or null.
    private static byte[]? Find(LdosLayout layout, byte[] key)
    {
        byte[] hit = layout.Read(layout.Directory, 1);
        byte hash = Hash(key);
        foreach (int position in AllSlots(layout))
        {
            if (hit[position] != hash) { continue; }
            byte[] entry = layout.Entry(position);
            if ((entry[0] & InUse) != 0 && (entry[0] & 0x80) == 0 && entry.AsSpan(5, 11).SequenceEqual(key))
            {
                return entry;
            }
        }

        return null;
    }

    // Every HIT position the directory's sectors hold, in the HIT's order.
    private static IEnumerable<int> AllSlots(LdosLayout layout) =>
        Enumerable.Range(0, EntriesPerSector * 32).Where(position => (position & 0x1F) < layout.DirectorySectors);

    // The positions a user's file may take: all but the system's, the first two entries of the first eight sectors.
    private static IEnumerable<int> Slots(LdosLayout layout) =>
        AllSlots(layout).Where(position => !((position >> 5) < 2 && (position & 0x1F) < 8));

    /// <summary>
    ///  Gets whether a file's name and extension are ones the SDK writes: a name of 1 to 8 capital letters and digits
    ///  from a letter, and an extension of up to 3, also from a letter, or none.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="extension">The extension, or empty.</param>
    /// <returns>Whether they are.</returns>
    public static bool IsName(string name, string extension) => name.Length != 0 && IsPart(name, 8) && IsPart(extension, 3);

    private static bool IsPart(string text, int most) =>
        text.Length <= most
            && (text.Length == 0 || char.IsAsciiLetterUpper(text[0]))
            && text.All(character => char.IsAsciiLetterUpper(character) || char.IsAsciiDigit(character));

    private static byte[] Key(string name, string extension)
    {
        if (name.Length == 0 || !IsPart(name, 8))
        {
            throw new ArgumentException($"'{name}' is not an LDOS file name: 1 to 8 capital letters and digits, from a letter.", nameof(name));
        }

        if (!IsPart(extension, 3))
        {
            throw new ArgumentException($"'{extension}' is not an LDOS extension: up to 3 capital letters and digits, from a letter.", nameof(extension));
        }

        return Encoding.ASCII.GetBytes(name.PadRight(8) + extension.PadRight(3));
    }

    private static string Shown(string name, string extension) => extension.Length == 0 ? name : $"{name}/{extension}";
}
