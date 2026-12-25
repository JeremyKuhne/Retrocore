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
///   Sectors are 256 bytes, numbered from 0 on each side of a track. On a disk of two sides a cylinder's
///   sectors, and its granules, are the first side's and then the second's. The boot sector's third byte is the
///   directory's cylinder. Its first sector is the granule allocation table (GAT): a byte for each cylinder, a bit for
///   each granule, set when it is in use or does not exist; at <c>$CB</c> the DOS's version, at <c>$CC</c> the cylinders past 35, at
///   <c>$CD</c> the disk's flags, two-sided in bit 5 and the granules on one side of a cylinder less one in bits 0 to
///   2, and from <c>$D0</c> the disk's name and date. Its second is the hash index table (HIT): a byte for each entry, 0
///   when it is free, else the hash of the file's name. The rest hold the entries, eight of 32 bytes to a sector. The
///   HIT's byte <c>p</c> is entry <c>p >> 5</c> of the directory's sector <c>(p &amp; $1F) + 2</c>, and the first two
///   entries of the first eight sectors are the system's files, but for a data disk's, whose first two are
///   <c>BOOT/SYS</c> and <c>DIR/SYS</c>. The directory's sectors have the deleted data mark, <c>$F8</c>, which a
///   rewritten sector keeps.
///  </para>
///  <para>
///   An entry is its attributes (bit 4 in use, bit 7 an extension of another entry, bits 0 to 2 its protection), its
///   date, the bytes the file uses of its last sector (0 for all of it), its record length (0 for 256), its name and
///   extension padded with spaces, the hashes of its update and access passwords (<c>$4296</c> for none), the number of
///   sectors it uses, low byte first, and four extents and a fifth pair for a link, each extent a cylinder and a byte
///   of the granule it starts at in bits 5 to 7 and the granules it runs for less one in bits 0 to 4, which go on into
///   the next cylinders; <c>$FF</c> ends them, and <c>$FE</c> and an entry's HIT position lead on to an extension
///   entry's. An extension entry has bits 7 and 4 of its attributes, and in its second byte the HIT position of the entry
///   before it (<i>The Programmer's Guide to TRSDOS Version 6</i>, 5.4).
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

    /// <summary>
    ///  Adds a file to the disk, in user files' directory entries and the lowest free granules.
    /// </summary>
    /// <param name="disk">The disk, which the method changes.</param>
    /// <param name="name">The file's name: 1 to 8 capital letters and digits, from a letter.</param>
    /// <param name="extension">Its extension: up to 3 capital letters and digits, from a letter, or empty.</param>
    /// <param name="contents">Its bytes.</param>
    /// <exception cref="ArgumentException">
    ///  The name or extension is not one, the disk already has the file, or the disk is not one the SDK writes: an
    ///  LDOS disk of 256-byte sectors.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The file does not fit: the disk has too few free granules, or its directory too few entries.
    /// </exception>
    public static void Add(FloppyDisk disk, string name, string extension, ReadOnlySpan<byte> contents)
    {
        LdosLayout layout = LdosLayout.Of(disk);
        byte[] key = Key(name, extension);
        if (Find(layout, key) is not null)
        {
            throw new ArgumentException($"The disk already has {Shown(name, extension)}.");
        }

        LdosChanges.Add(layout, name, extension, contents);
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
    ///  The file's extents hold fewer sectors than it uses, go on in another's entry, or name a sector the disk lacks.
    /// </exception>
    public static byte[] Read(FloppyDisk disk, string name, string extension)
    {
        LdosLayout layout = LdosLayout.Of(disk);
        int position = Find(layout, Key(name, extension))
            ?? throw new FileNotFoundException($"The disk has no {Shown(name, extension)}.");

        return Contents(layout, position, Shown(name, extension));
    }

    /// <summary>
    ///  Reads the contents of a file <see cref="Entries"/> gave.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <param name="file">The file.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file's extents hold fewer sectors than it uses, go on in another's entry, or name a sector the disk lacks.
    /// </exception>
    internal static byte[] Contents(LdosLayout layout, LdosFile file) => Contents(layout, file.Position, file.FullName);

    /// <summary>
    ///  Gets a file's granules, as far as its extents can be followed, those past its end included.
    /// </summary>
    /// <param name="layout">The disk.</param>
    /// <param name="file">The file.</param>
    /// <returns>Each granule's cylinder and number on it, in the file's order.</returns>
    internal static IReadOnlyList<(int Cylinder, int Granule)> Granules(LdosLayout layout, LdosFile file)
    {
        List<(int Cylinder, int Granule)> granules = [];
        int position = file.Position;
        byte[] entry = layout.Entry(position);
        for (int pair = 0; pair <= Extents; pair++)
        {
            byte cylinder = entry[22 + (pair * 2)];
            byte place = entry[23 + (pair * 2)];
            if (cylinder == 0xFE)
            {
                if ((place & 0x1F) >= layout.DirectorySectors) { break; }
                entry = layout.Entry(place);
                if (!IsExtension(entry, position)) { break; }
                position = place;
                pair = -1;
                continue;
            }

            // A granule that the cylinder has not is none on the next.
            if (cylinder == 0xFF || place >> 5 >= layout.GranulesPerCylinder) { break; }
            (int Cylinder, int Granule) at = (cylinder, place >> 5);
            for (int run = 0; run <= (place & 0x1F); run++)
            {
                granules.Add(at);
                at = layout.Next(at.Cylinder, at.Granule);
            }
        }

        return granules;
    }

    private static byte[] Contents(LdosLayout layout, int position, string shown)
    {
        byte[] entry = layout.Entry(position);
        int sectors = entry[20] | (entry[21] << 8);
        int length = Length(entry);
        byte[] contents = new byte[sectors * SectorSize];
        int read = 0;
        byte[] extents = entry;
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
                // An extension entry's extents follow. As each leads back to only one entry, they cannot go round in a
                // loop.
                extents = layout.Entry(place);
                if (!IsExtension(extents, position))
                {
                    throw new InvalidDataException($"{shown}'s extents go on in an entry that is not its extension.");
                }

                position = place;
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
            files.Add(File(layout, entry, position, hit[position]));
        }

        return files;
    }

    // What old Model I disks have for DIR/SYS, though it is not its hash (NEWDOS/80 Version 2.0, section 5.6.2).
    private const byte OldDirectoryHash = 0x2C;

    /// <summary>
    ///  Reads what an entry says of its file.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <param name="entry">The entry.</param>
    /// <param name="position">Its position in the HIT.</param>
    /// <param name="hash">What the HIT has there.</param>
    /// <returns>The file.</returns>
    internal static LdosFile File(LdosLayout layout, byte[] entry, int position, byte hash) => new(
        Encoding.ASCII.GetString(entry, 5, 8).TrimEnd(),
        Encoding.ASCII.GetString(entry, 13, 3).TrimEnd(),
        entry[0],
        Length(entry),
        entry[20] | (entry[21] << 8),
        position,
        Hash(entry.AsSpan(5, 11)) == hash || (layout.IsOlder && position == 1 && hash == OldDirectoryHash),
        IsLocked(layout, entry));

    // Whether nobody deletes the file without its owner's password: it has one, and the level that the user's password
    // gives, or that anyone has when the user's is blank, is past REMOVE. A disk with LS-DOS 6.3's dates has no user's
    // password, but the time there.
    private static bool IsLocked(LdosLayout layout, byte[] entry)
    {
        bool owned = (entry[16] | (entry[17] << 8)) != BlankPassword;
        bool user = !layout.HasTimes && (entry[18] | (entry[19] << 8)) != BlankPassword;
        return owned && (user || (entry[0] & 0x07) > 1);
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

    /// <summary>
    ///  Gets whether an entry extends another: bits 7 and 4 of its first byte are set, and its second byte is the
    ///  other's position.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="before">The position of the entry that leads to it.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsExtension(byte[] entry, int before) => (entry[0] & 0x90) == 0x90 && entry[1] == before;

    // The position of the entry of a file in use, by its 11-byte name and extension, or null.
    private static int? Find(LdosLayout layout, byte[] key)
    {
        byte[] hit = layout.Read(layout.Directory, 1);
        byte hash = Hash(key);
        foreach (int position in AllSlots(layout))
        {
            if (hit[position] != hash) { continue; }
            byte[] entry = layout.Entry(position);
            if ((entry[0] & InUse) != 0 && (entry[0] & 0x80) == 0 && entry.AsSpan(5, 11).SequenceEqual(key))
            {
                return position;
            }
        }

        return null;
    }

    /// <summary>
    ///  Gets every HIT position the directory's sectors hold, in the HIT's order.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <returns>The positions.</returns>
    internal static IEnumerable<int> AllSlots(LdosLayout layout) =>
        Enumerable.Range(0, EntriesPerSector * 32).Where(position => (position & 0x1F) < layout.DirectorySectors);

    /// <summary>
    ///  Gets the positions a user's file may take: all but the system's, which are the first two entries of the first
    ///  eight sectors, or on a data disk only <c>BOOT/SYS</c>'s and <c>DIR/SYS</c>'s.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <returns>The positions.</returns>
    internal static IEnumerable<int> Slots(LdosLayout layout) =>
        AllSlots(layout).Where(position => layout.IsData ? position > 1 : (position >> 5) >= 2 || (position & 0x1F) >= 8);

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

    /// <summary>
    ///  Gets a name and extension as an entry has them, padded with spaces to 8 and 3.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="extension">The extension, or empty.</param>
    /// <returns>The 11 bytes.</returns>
    /// <exception cref="ArgumentException">The name or extension is not one (<see cref="IsName"/>).</exception>
    internal static byte[] Key(string name, string extension)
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
