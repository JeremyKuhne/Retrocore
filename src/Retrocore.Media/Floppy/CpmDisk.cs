// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Floppy;

/// <summary>
///  The CP/M 2.2 file system on a disk image whose sectors are in order with no skew, as the Kaypro II's are, or as
///  <see cref="CpmSectorOrder"/> reads another machine's: its directory, and the files it lists in blocks.
/// </summary>
/// <remarks>
///  <para>
///   The disk's first <see cref="CpmGeometry.ReservedTracks"/> tracks hold the system; the blocks follow from there,
///   the directory from the first of them, and no file takes the blocks the allocation vector reserves (<see
///   cref="CpmGeometry.DirectoryBlocks"/>). A name's and type's top bits are attributes (read-only, system), which a
///   name is compared without. Each directory entry is 32 bytes: the user number (<c>$E5</c> for an unused entry), the
///   name, padded with spaces to eight, the type to three, the extent's number, two bytes CP/M keeps (the second the
///   extent's number over 32), the count of 128-byte records in the extent, and the extent's blocks, a byte each while
///   the disk has no more than 256, and two, the low first, when it has more. An extent is 16K, and an entry holds <see cref="CpmGeometry.ExtentMask"/> more, in
///   up to sixteen blocks of 1K or 2K, or eight when their numbers are of two bytes, so a larger file has an entry for each; an entry's extent number is that of its
///   last 16K, and its record count that 16K's records. A file's last record is filled out with
///   <c>$1A</c>, CP/M's end of text; an empty file is an entry with no records and no blocks.
///  </para>
///  <para>
///   Deleting a file marks its entries unused and leaves the rest of them, as the BDOS's delete does
///   (<c>os3bdos.asm</c>, DRICPM22). A program that writes records at random may leave a file with blocks, or whole
///   extents, it never wrote; they read as zeros here, so that every other record stays at its place.
///  </para>
///  <para>
///   CP/M Plus (<see cref="CpmGeometry.IsPlus"/>) has more kinds of entry, none of which has blocks (DRICPM3,
///   <c>bdos30.asm</c>): of user 16 to 31, the password of the file with its name of a user 16 less;
///   <c>$20</c>, the directory's label; and <c>$21</c>, in every fourth entry, the times of the three before it. A file
///   here is made with no times, and its password goes when it is deleted.
///  </para>
/// </remarks>
public static class CpmDisk
{
    /// <summary>
    ///  The size of a CP/M record.
    /// </summary>
    public const int RecordSize = 128;

    private const int EntrySize = 32;
    private const byte Unused = 0xE5;
    private const byte EndOfText = 0x1A;

    // The highest user number a file's entry has: the BDOS keeps five bits of one.
    private const int LastUser = 31;

    // CP/M Plus's: the highest of a file, how much more the one of a file's password is, and what its other entries have.
    private const int LastPlusUser = 15;
    private const int PasswordUser = 16;
    private const byte DiskLabel = 0x20;
    private const byte Stamps = 0x21;

    // An entry of stamps has one of ten bytes for each of the three entries before it, after its first byte.
    private const int StampedEntries = 3;
    private const int StampBytes = 10;
    private const int PasswordMode = 8;

    private const int ExtentBytes = 16 * 1024;

    // The characters the CP/M manual (CPM22OSM, 1.3) keeps out of a file's name, and the underscore, which was the
    // left arrow and which the CCP ends a name at (os2ccp.asm's delim, DRICPM22).
    private const string NotInNames = "<>.,;:=?*[]%|()/\\_";

    /// <summary>
    ///  Adds a file to a disk, in the lowest free blocks and the first unused directory entries.
    /// </summary>
    /// <param name="image">The disk image, which is changed.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="name">The file's name: 1 to 8 of the characters CP/M allows (<see cref="IsFileName"/>).</param>
    /// <param name="type">Its type, such as <c>COM</c>: up to 3 of the same characters, or none.</param>
    /// <param name="bytes">Its contents.</param>
    /// <param name="user">The user number whose file it is, 0 to 15.</param>
    /// <param name="isBad">
    ///  Whether a block did not read, so that none of the file goes there, or null when all did.
    /// </param>
    /// <exception cref="ArgumentException">
    ///  The name or type is not CP/M's, the disk has the file, or the geometry is not one the SDK writes:
    ///  blocks of 1K or 2K, an entry holding no more than sixteen, or eight on a disk of more than 256.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The file does not fit, in the free blocks or the directory.
    /// </exception>
    public static void Add(
        byte[] image,
        CpmGeometry geometry,
        string name,
        string type,
        ReadOnlySpan<byte> bytes,
        int user = 0,
        Func<int, bool>? isBad = null)
    {
        ArgumentNullException.ThrowIfNull(image);
        ArgumentNullException.ThrowIfNull(geometry);
        CheckName(name, type);
        Store(image, geometry, name, type, bytes, user, [], isBad);
    }

    /// <summary>
    ///  Replaces a file's contents. Its name keeps its attributes, such as a system file's, and its password.
    /// </summary>
    /// <param name="image">The disk image, which is changed.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="name">The file's name, which may be one that <see cref="IsFileName"/> has not.</param>
    /// <param name="type">Its type.</param>
    /// <param name="bytes">Its new contents.</param>
    /// <param name="user">The user number whose file it is, 0 to 15.</param>
    /// <param name="isBad">
    ///  Whether a block did not read, so that none of the file goes there, or null when all did.
    /// </param>
    /// <exception cref="FileNotFoundException">The disk has no such file.</exception>
    /// <exception cref="IOException">The file is read-only.</exception>
    /// <exception cref="InvalidOperationException">The new contents do not fit.</exception>
    internal static void Replace(byte[] image, CpmGeometry geometry, string name, string type, ReadOnlySpan<byte> bytes, int user, Func<int, bool>? isBad = null)
    {
        List<int> entries = Require(image, geometry, name, type, user);
        byte[] attributes = [.. Entry(image, geometry, entries[0])[1..12]];
        foreach (ref byte character in attributes.AsSpan()) { character &= 0x80; }
        CheckWritable(image, geometry, entries, name, type);
        int first = entries.FindIndex(index => Extent(Entry(image, geometry, index)) <= geometry.ExtentMask);
        Span<byte> before = first < 0 ? [] : StampOf(image, geometry, entries[first]);
        byte mode = before.IsEmpty ? (byte)0 : before[PasswordMode];
        Free(image, geometry, entries);
        Store(image, geometry, name, type, bytes, user, attributes, isBad);

        // The file's password, if it has one, stays, and so does its mode, which is kept with the times too.
        Span<byte> after = StampOf(image, geometry, Find(image, geometry, name, type, user)[0]);
        if (!after.IsEmpty) { after[PasswordMode] = mode; }
    }

    /// <summary>
    ///  Renames a file, or gives it to another user. Its name keeps its attributes.
    /// </summary>
    /// <param name="image">The disk image, which is changed.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="old">The file's user number, name and type.</param>
    /// <param name="next">Its new ones, which no file on the disk has.</param>
    /// <exception cref="ArgumentException">The new name or type is not CP/M's.</exception>
    /// <exception cref="FileNotFoundException">The disk has no such file.</exception>
    /// <exception cref="IOException">The file is read-only, which CP/M does not rename either.</exception>
    internal static void Rename(
        byte[] image,
        CpmGeometry geometry,
        (int User, string Name, string Type) old,
        (int User, string Name, string Type) next)
    {
        CheckName(next.Name, next.Type);
        List<int> entries = Require(image, geometry, old.Name, old.Type, old.User);
        CheckWritable(image, geometry, entries, old.Name, old.Type);
        List<int> passwords = Passwords(image, geometry, old.Name, old.Type, old.User);
        foreach (int index in Passwords(image, geometry, next.Name, next.Type, next.User).Except(passwords))
        {
            Entry(image, geometry, index)[0] = Unused;
        }

        foreach (int index in passwords)
        {
            Span<byte> entry = Entry(image, geometry, index);
            entry[0] = (byte)(next.User + PasswordUser);
            PutName(entry, next.Name, next.Type);
        }

        foreach (int index in entries)
        {
            Span<byte> entry = Entry(image, geometry, index);
            entry[0] = (byte)next.User;
            PutName(entry, next.Name, next.Type);
        }
    }

    // Names an entry, whose attributes, the characters' top bits, stay.
    private static void PutName(Span<byte> entry, string name, string type)
    {
        byte[] text = Encoding.ASCII.GetBytes(name.PadRight(8) + type.PadRight(3));
        for (int character = 0; character < text.Length; character++)
        {
            entry[1 + character] = (byte)((entry[1 + character] & 0x80) | text[character]);
        }
    }

    /// <summary>
    ///  Makes a file read-only, or not, as CP/M's <c>STAT</c> does with <c>$R/O</c> and <c>$R/W</c>.
    /// </summary>
    /// <param name="image">The disk image, which is changed.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="type">Its type.</param>
    /// <param name="user">The user number whose file it is.</param>
    /// <param name="readOnly">Whether it is to be read-only.</param>
    /// <exception cref="FileNotFoundException">The disk has no such file.</exception>
    internal static void SetReadOnly(byte[] image, CpmGeometry geometry, string name, string type, int user, bool readOnly)
    {
        foreach (int index in Require(image, geometry, name, type, user))
        {
            ref byte first = ref Entry(image, geometry, index)[9];
            first = (byte)(readOnly ? first | 0x80 : first & 0x7F);
        }
    }

    /// <summary>
    ///  Refuses a name or type that is not CP/M's.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="type">The type, which may be empty.</param>
    /// <exception cref="ArgumentException">It is not a CP/M file's name.</exception>
    internal static void CheckName(string name, string type)
    {
        if (!IsFileName(name, 8) || !(type.Length == 0 || IsFileName(type, 3)))
        {
            throw new ArgumentException(
                $"'{Full(name, type)}' is not a CP/M file name: 1 to 8 characters, then a type of up to 3, none of them a space, a small letter or one of {NotInNames}");
        }
    }

    // Adds a file whose name is one the disk may have, with its name's and type's attribute bits, or none.
    private static void Store(
        byte[] image,
        CpmGeometry geometry,
        string name,
        string type,
        ReadOnlySpan<byte> bytes,
        int user,
        ReadOnlySpan<byte> attributes,
        Func<int, bool>? isBad)
    {
        int entryBytes = ExtentBytes * (geometry.ExtentMask + 1);
        if (geometry.BlockSize is not (1024 or 2048) || entryBytes > geometry.EntryBlocks * geometry.BlockSize)
        {
            throw new ArgumentException(
                "The SDK writes CP/M disks of 1K or 2K blocks, an entry holding no more than its sixteen, or eight on a disk of more than 256.");
        }

        ArgumentOutOfRangeException.ThrowIfNegative(user);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(user, 15);
        byte[] padded = new byte[(bytes.Length + RecordSize - 1) / RecordSize * RecordSize];
        padded.AsSpan().Fill(EndOfText);
        bytes.CopyTo(padded);

        bool[] used = Used(image, geometry);
        for (int block = 0; block < used.Length; block++) { used[block] |= isBad?.Invoke(block) == true; }
        List<int> free = [];
        for (int index = 0; index < geometry.DirectoryEntries; index++)
        {
            Span<byte> entry = Entry(image, geometry, index);
            if (entry[0] == Unused)
            {
                free.Add(index);
                continue;
            }

            if (entry[0] == user && Matches(entry, name, type))
            {
                throw new ArgumentException($"The disk already has {Full(name, type)}.");
            }
        }

        int extents = Math.Max(1, (padded.Length + entryBytes - 1) / entryBytes);
        if (extents > free.Count)
        {
            throw new InvalidOperationException($"The disk's directory has no room for {Full(name, type)}.");
        }

        int needed = (padded.Length + geometry.BlockSize - 1) / geometry.BlockSize;
        List<int> blocks = [.. Enumerable.Range(0, used.Length).Where(block => !used[block]).Take(needed)];
        if (blocks.Count < needed)
        {
            throw new InvalidOperationException($"{Full(name, type)} does not fit on the disk: it needs {needed} blocks, and {blocks.Count} are free.");
        }

        for (int index = 0; index < blocks.Count; index++)
        {
            int offset = index * geometry.BlockSize;
            padded.AsSpan(offset, Math.Min(geometry.BlockSize, padded.Length - offset)).CopyTo(image.AsSpan(geometry.BlockOffset(blocks[index])));
        }

        int blocksPerExtent = entryBytes / geometry.BlockSize;
        for (int extent = 0; extent < extents; extent++)
        {
            Span<byte> entry = Entry(image, geometry, free[extent]);
            entry.Clear();
            entry[0] = (byte)user;
            Encoding.ASCII.GetBytes(name.PadRight(8)).CopyTo(entry[1..]);
            Encoding.ASCII.GetBytes(type.PadRight(3)).CopyTo(entry[9..]);
            for (int character = 0; character < attributes.Length; character++)
            {
                entry[1 + character] |= attributes[character];
            }


            // The entry's last 16K extent, and its records: an entry's whole 16K extents are 128 records each.
            int held = Math.Min(entryBytes, padded.Length - (extent * entryBytes));
            int last = (extent * (geometry.ExtentMask + 1)) + Math.Max(0, (held - 1) / ExtentBytes);
            entry[12] = (byte)(last % 32);
            entry[14] = (byte)(last / 32);
            entry[15] = (byte)((held - ((last % (geometry.ExtentMask + 1)) * ExtentBytes)) / RecordSize);
            for (int slot = 0; slot < blocksPerExtent && (extent * blocksPerExtent) + slot < blocks.Count; slot++)
            {
                PutBlock(entry, geometry, slot, blocks[(extent * blocksPerExtent) + slot]);
            }

            ClearStamp(image, geometry, free[extent]);
        }
    }

    /// <summary>
    ///  Reads a file from a disk, its extents in order.
    /// </summary>
    /// <param name="image">The disk image.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="type">Its type.</param>
    /// <param name="user">The user number whose file it is.</param>
    /// <returns>Its records, the last filled out as the disk holds it, and zeros for any never written.</returns>
    /// <exception cref="FileNotFoundException">The disk has no such file.</exception>
    /// <exception cref="InvalidDataException">The directory gives the file a block the disk does not have.</exception>
    public static byte[] Read(byte[] image, CpmGeometry geometry, string name, string type, int user = 0)
    {
        ArgumentNullException.ThrowIfNull(image);
        ArgumentNullException.ThrowIfNull(geometry);
        List<int> entries = Require(image, geometry, name, type, user);
        byte[] bytes = new byte[entries.Max(index => End(Entry(image, geometry, index)))];
        foreach (int index in entries)
        {
            // The entry's blocks from its own place in the file, as far as its last record.
            ReadOnlySpan<byte> entry = Entry(image, geometry, index);
            int start = Extent(entry) / (geometry.ExtentMask + 1) * (geometry.ExtentMask + 1) * ExtentBytes;
            for (int slot = 0; slot < geometry.EntryBlocks; slot++)
            {
                int block = Block(entry, geometry, slot);
                int offset = start + (slot * geometry.BlockSize);
                int take = Math.Min(geometry.BlockSize, End(entry) - offset);
                if (take <= 0) { break; }
                if (block == 0) { continue; }
                if (!geometry.HasBlock(block))
                {
                    throw new InvalidDataException($"The directory gives {Full(name, type)} block {block}, which the disk does not have.");
                }

                image.AsSpan(geometry.BlockOffset(block), take).CopyTo(bytes.AsSpan(offset));
            }
        }

        return bytes;
    }

    /// <summary>
    ///  Deletes a file from a disk: its directory entries become unused, and its blocks free.
    /// </summary>
    /// <param name="image">The disk image, which is changed.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="type">Its type.</param>
    /// <param name="user">The user number whose file it is.</param>
    /// <exception cref="FileNotFoundException">The disk has no such file.</exception>
    /// <exception cref="IOException">The file is read-only, which CP/M does not delete either.</exception>
    public static void Delete(byte[] image, CpmGeometry geometry, string name, string type, int user = 0)
    {
        ArgumentNullException.ThrowIfNull(image);
        ArgumentNullException.ThrowIfNull(geometry);
        List<int> entries = Require(image, geometry, name, type, user);
        CheckWritable(image, geometry, entries, name, type);
        Free(image, geometry, entries.Concat(Passwords(image, geometry, name, type, user)));
    }

    // Marks entries unused. The BDOS clears the mode of a password too, which is kept with the times.
    private static void Free(byte[] image, CpmGeometry geometry, IEnumerable<int> entries)
    {
        foreach (int index in entries)
        {
            Entry(image, geometry, index)[0] = Unused;
            Span<byte> stamp = StampOf(image, geometry, index);
            if (!stamp.IsEmpty) { stamp[PasswordMode] = 0; }
        }
    }

    /// <summary>
    ///  Finds the deleted files whose entries are all still there: one for each part of the file, from its first. Where
    ///  files with the same name left parts that do not make up one, only files of a single entry are found.
    /// </summary>
    /// <param name="image">The disk image.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <returns>Each file's entries, in the file's order.</returns>
    internal static IReadOnlyList<IReadOnlyList<int>> Deleted(byte[] image, CpmGeometry geometry)
    {
        List<IReadOnlyList<int>> files = [];
        IEnumerable<IGrouping<string, int>> named = Enumerable.Range(0, geometry.DirectoryEntries)
            .Where(index => IsDeleted(Entry(image, geometry, index), geometry))
            .GroupBy(index => Full(Text(Entry(image, geometry, index)[1..9]), Text(Entry(image, geometry, index)[9..12])));

        foreach (IGrouping<string, int> entries in named)
        {
            // One file's parts follow each other, and each but the last is full.
            int[] ordered = [.. entries.OrderBy(Part)];
            bool isOne = ordered.Index().All(part => Part(part.Item) == part.Index)
                && ordered.SkipLast(1).All(index => IsFull(Entry(image, geometry, index), geometry));

            if (isOne)
            {
                files.Add(ordered);
            }
            else
            {
                files.AddRange(ordered.Where(index => Part(index) == 0 && !IsFull(Entry(image, geometry, index), geometry)).Select(index => (int[])[index]));
            }
        }

        return [.. files.OrderBy(file => file[0])];

        // Which of the file's entries one is.
        int Part(int index) => Extent(Entry(image, geometry, index)) / (geometry.ExtentMask + 1);
    }

    /// <summary>
    ///  Puts a deleted file back.
    /// </summary>
    /// <param name="image">The disk image, which is changed.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="entries">Its entries, as <see cref="Deleted"/> gives them.</param>
    /// <param name="key">Its user and new name, or null for user 0 and the name it had.</param>
    internal static void Recover(byte[] image, CpmGeometry geometry, IReadOnlyList<int> entries, (int User, string Name, string Type)? key)
    {
        foreach (int index in entries)
        {
            Span<byte> entry = Entry(image, geometry, index);
            entry[0] = (byte)(key?.User ?? 0);
            if (key is { } next) { PutName(entry, next.Name, next.Type); }
        }
    }

    /// <summary>
    ///  Gets whether an entry holds as much of its file as it can, so that the file can go on in another.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsFull(ReadOnlySpan<byte> entry, CpmGeometry geometry) =>
        (Extent(entry) & geometry.ExtentMask) == geometry.ExtentMask && entry[15] >= ExtentBytes / RecordSize;

    /// <summary>
    ///  Gets whether an unused entry had a file's password, whose mode is in bits that no file's extent has.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <returns>Whether it had.</returns>
    internal static bool IsDeletedPassword(ReadOnlySpan<byte> entry, CpmGeometry geometry) =>
        geometry.IsPlus && entry[0] == Unused && (entry[12] & 0xE0) != 0 && entry[15] == 0;

    // An unused entry that keeps what a file's had. One that was never used is all the same byte.
    private static bool IsDeleted(ReadOnlySpan<byte> entry, CpmGeometry geometry)
    {
        string type = Text(entry[9..12]);
        return entry[0] == Unused && !IsDeletedPassword(entry, geometry) && entry[15] <= ExtentBytes / RecordSize && IsFileName(Text(entry[1..9]), 8) && (type.Length == 0 || IsFileName(type, 3));
    }

    /// <summary>
    ///  Lists a disk's files, every user's, in the order of their first directory entries.
    /// </summary>
    /// <param name="image">The disk image.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <returns>
    ///  The files. A path is <c>NAME.TYP</c> for user 0, and has the user number before it for another, as in
    ///  <c>3:NAME.TYP</c>; a length is that of the file's records; a read-only file is locked, and a system file,
    ///  which <c>DIR</c> leaves out, hidden.
    /// </returns>
    public static IReadOnlyList<MediaFile> List(byte[] image, CpmGeometry geometry)
    {
        ArgumentNullException.ThrowIfNull(image);
        ArgumentNullException.ThrowIfNull(geometry);
        List<(int User, string Name, string Type)> order = [];
        Dictionary<(int User, string Name, string Type), (int Length, int Blocks, bool Locked, bool Hidden)> found = [];
        Dictionary<(int User, string Name, string Type), DateTime> modified = [];
        for (int index = 0; index < geometry.DirectoryEntries; index++)
        {
            ReadOnlySpan<byte> entry = Entry(image, geometry, index);
            if (KeyOf(entry, geometry) is not { } key) { continue; }
            if (!found.TryGetValue(key, out (int Length, int Blocks, bool Locked, bool Hidden) file))
            {
                order.Add(key);
            }

            // Only the times of a file's first entry are kept.
            if (Extent(entry) <= geometry.ExtentMask && ModifiedAt(image, geometry, index) is { } written)
            {
                modified[key] = written;
            }

            int blocks = 0;
            foreach (int block in Blocks(entry, geometry)) { blocks += block != 0 ? 1 : 0; }
            found[key] = (
                Math.Max(file.Length, End(entry)),
                file.Blocks + blocks,
                file.Locked || IsReadOnly(entry),
                file.Hidden || IsSystem(entry));
        }

        return [.. order.Select(key =>
        {
            string name = Full(key.Name, key.Type);
            (int length, int blocks, bool locked, bool hidden) = found[key];
            return new MediaFile(
                name,
                key.User == 0 ? name : $"{key.User}:{name}",
                key.Type,
                length,
                Locked: locked,
                Sectors: blocks,
                Hidden: hidden,
                Modified: modified.TryGetValue(key, out DateTime time) ? time : null);
        })];
    }

    /// <summary>
    ///  Gets whose a directory entry is.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <returns>The file's user, name and type, or null for an entry that no file has.</returns>
    internal static (int User, string Name, string Type)? KeyOf(ReadOnlySpan<byte> entry, CpmGeometry geometry) =>
        entry[0] > LastUserOf(geometry) ? null : (entry[0], Text(entry[1..9]), Text(entry[9..12]));

    private static int LastUserOf(CpmGeometry geometry) => geometry.IsPlus ? LastPlusUser : LastUser;

    /// <summary>
    ///  Gets the blocks that an entry of a file has.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <returns>One for each place it has for one, 0 where the file has none.</returns>
    internal static int[] Blocks(ReadOnlySpan<byte> entry, CpmGeometry geometry)
    {
        int[] blocks = new int[geometry.EntryBlocks];
        for (int slot = 0; slot < blocks.Length; slot++) { blocks[slot] = Block(entry, geometry, slot); }
        return blocks;
    }

    /// <summary>
    ///  Gets the blocks that a file has, in no order.
    /// </summary>
    /// <param name="image">The disk image.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="type">Its type.</param>
    /// <param name="user">The user number whose file it is.</param>
    /// <returns>The blocks.</returns>
    internal static IEnumerable<int> BlocksOf(byte[] image, CpmGeometry geometry, string name, string type, int user) =>
        Find(image, geometry, name, type, user)
            .SelectMany(index => Blocks(Entry(image, geometry, index), geometry))
            .Where(block => block != 0);

    private static int Block(ReadOnlySpan<byte> entry, CpmGeometry geometry, int slot) => geometry.HasWideBlocks
        ? BinaryPrimitives.ReadUInt16LittleEndian(entry[(16 + (slot * 2))..])
        : entry[16 + slot];

    private static void PutBlock(Span<byte> entry, CpmGeometry geometry, int slot, int block)
    {
        if (geometry.HasWideBlocks)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(entry[(16 + (slot * 2))..], (ushort)block);
        }
        else
        {
            entry[16 + slot] = (byte)block;
        }
    }

    // The entries of a file's password, which only CP/M Plus has.
    private static List<int> Passwords(byte[] image, CpmGeometry geometry, string name, string type, int user) =>
        geometry.IsPlus ? Find(image, geometry, name, type, user + PasswordUser) : [];

    // An entry's times, when the directory has them, in the last of each four entries.
    private static Span<byte> StampOf(byte[] image, CpmGeometry geometry, int index)
    {
        int place = index % (StampedEntries + 1);
        if (!geometry.IsPlus || place == StampedEntries) { return []; }
        Span<byte> stamps = Entry(image, geometry, index - place + StampedEntries);
        return stamps[0] == Stamps ? stamps.Slice(1 + (place * StampBytes), StampBytes) : [];
    }

    // A deleted file's times stay, and are not those of the next one in its entry.
    private static void ClearStamp(byte[] image, CpmGeometry geometry, int index) => StampOf(image, geometry, index).Clear();

    // When a file was last written: the second of its times, the days since 1977 ended, and the hour and minute in two
    // decimal digits each.
    private static DateTime? ModifiedAt(byte[] image, CpmGeometry geometry, int index)
    {
        ReadOnlySpan<byte> stamp = StampOf(image, geometry, index);
        if (stamp.IsEmpty) { return null; }
        int days = BinaryPrimitives.ReadUInt16LittleEndian(stamp[4..]);
        int hour = Decimal(stamp[6]);
        int minute = Decimal(stamp[7]);
        return days == 0 || hour > 23 || minute > 59
            ? null
            : new DateTime(1977, 12, 31, hour, minute, 0).AddDays(days);

        static int Decimal(byte digits) => (digits >> 4) > 9 || (digits & 0xF) > 9 ? int.MaxValue : ((digits >> 4) * 10) + (digits & 0xF);
    }

    /// <summary>
    ///  Gets the bytes in the blocks no file has.
    /// </summary>
    /// <param name="image">The disk image.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <returns>The free bytes.</returns>
    public static int FreeBytes(byte[] image, CpmGeometry geometry)
    {
        ArgumentNullException.ThrowIfNull(image);
        ArgumentNullException.ThrowIfNull(geometry);
        return Used(image, geometry).Count(used => !used) * geometry.BlockSize;
    }

    /// <summary>
    ///  Gets whether an image's directory reads as CP/M's: each entry unused, or a file's, with a user number, a
    ///  printable name, no more than 128 records in its last extent, and blocks the disk has.
    /// </summary>
    /// <param name="image">The disk image.</param>
    /// <param name="geometry">The geometry it may have.</param>
    /// <returns>Whether every entry is one of those; a disk with no files is CP/M's.</returns>
    public static bool IsDirectory(byte[] image, CpmGeometry geometry)
    {
        ArgumentNullException.ThrowIfNull(image);
        ArgumentNullException.ThrowIfNull(geometry);
        for (int index = 0; index < geometry.DirectoryEntries; index++)
        {
            ReadOnlySpan<byte> entry = Entry(image, geometry, index);
            if (entry[0] == Unused) { continue; }
            if (geometry.IsPlus && entry[0] is DiskLabel or Stamps) { continue; }
            if (entry[0] > LastUser) { return false; }
            foreach (byte character in entry[1..12])
            {
                if ((character & 0x7F) is < 0x20 or 0x7F) { return false; }
            }

            // A password's entry has the password there.
            if (entry[0] > LastUserOf(geometry)) { continue; }
            if (entry[15] > ExtentBytes / RecordSize) { return false; }
            foreach (int block in Blocks(entry, geometry))
            {
                if (block != 0 && !geometry.HasBlock(block)) { return false; }
            }
        }

        return true;
    }

    /// <summary>
    ///  Gets whether a name is one CP/M takes: 1 to a length of printable characters, none a space, a small letter or
    ///  one that CP/M gives another meaning on a command line.
    /// </summary>
    /// <param name="name">The name or type.</param>
    /// <param name="length">The most characters it may have: 8 for a name, 3 for a type.</param>
    /// <returns>Whether it is such a name.</returns>
    public static bool IsFileName(string name, int length) =>
        name is { Length: > 0 }
            && name.Length <= length
            && name.All(character => character is > ' ' and < '\x7F'
                && !char.IsAsciiLetterLower(character)
                && !NotInNames.Contains(character, StringComparison.Ordinal));

    /// <summary>
    ///  Gets whether a name is one a project's build puts on a disk: 1 to a length of capital letters and digits, from a letter,
    ///  a narrower rule than CP/M's own, so that every name it puts there is one a program and a launch can type.
    /// </summary>
    /// <param name="name">The name or type.</param>
    /// <param name="length">The most characters it may have: 8 for a name, 3 for a type.</param>
    /// <returns>Whether it is such a name.</returns>
    public static bool IsName(string name, int length) =>
        name is { Length: > 0 }
            && name.Length <= length
            && char.IsAsciiLetterUpper(name[0])
            && name.All(character => char.IsAsciiLetterUpper(character) || char.IsAsciiDigit(character));

    /// <summary>
    ///  Gets a file's name as CP/M shows it: its name and type with a dot between, or its name alone.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="type">The type, which may be empty.</param>
    /// <returns>The full name.</returns>
    internal static string Full(string name, string type) => type.Length == 0 ? name : $"{name}.{type}";

    // Whether an entry names a file, its name's and type's attribute bits left out.
    private static bool Matches(ReadOnlySpan<byte> entry, string name, string type) => Text(entry[1..9]) == name && Text(entry[9..12]) == type;

    // A name's or type's characters, without their attribute bits or the spaces that fill it out.
    private static string Text(ReadOnlySpan<byte> bytes)
    {
        Span<byte> text = stackalloc byte[bytes.Length];
        for (int index = 0; index < text.Length; index++) { text[index] = (byte)(bytes[index] & 0x7F); }
        return Encoding.ASCII.GetString(text).TrimEnd(' ');
    }

    // Refuses a change to a file with a read-only entry.
    private static void CheckWritable(byte[] image, CpmGeometry geometry, List<int> entries, string name, string type)
    {
        if (entries.Exists(index => IsReadOnly(Entry(image, geometry, index))))
        {
            throw new IOException($"{Full(name, type)} is read-only; CP/M's STAT {Full(name, type)} $R/W changes that.");
        }
    }

    // The directory entries of a file that must be there.
    private static List<int> Require(byte[] image, CpmGeometry geometry, string name, string type, int user)
    {
        List<int> entries = Find(image, geometry, name, type, user);
        return entries.Count != 0
            ? entries
            : throw new FileNotFoundException($"The disk has no {Full(name, type)}.", Full(name, type));
    }

    // The directory entries of a file.
    private static List<int> Find(byte[] image, CpmGeometry geometry, string name, string type, int user)
    {
        List<int> entries = [];
        for (int index = 0; index < geometry.DirectoryEntries; index++)
        {
            Span<byte> entry = Entry(image, geometry, index);
            if (entry[0] != Unused && entry[0] == user && Matches(entry, name, type)) { entries.Add(index); }
        }

        return entries;
    }

    // The blocks no file may take: those the allocation vector reserves, and every file's.
    private static bool[] Used(byte[] image, CpmGeometry geometry)
    {
        bool[] used = new bool[geometry.Blocks];
        used.AsSpan(0, geometry.DirectoryBlocks).Fill(value: true);
        for (int index = 0; index < geometry.DirectoryEntries; index++)
        {
            Span<byte> entry = Entry(image, geometry, index);
            if (entry[0] == Unused || (geometry.IsPlus && entry[0] > LastPlusUser)) { continue; }
            foreach (int block in Blocks(entry, geometry))
            {
                if (block < used.Length) { used[block] = true; }
            }
        }

        return used;
    }

    // The read-only attribute, the top bit of the type's first character.
    private static bool IsReadOnly(ReadOnlySpan<byte> entry) => (entry[9] & 0x80) != 0;

    // A system file: the top bit of its type's second character.
    private static bool IsSystem(ReadOnlySpan<byte> entry) => (entry[10] & 0x80) != 0;

    // The number of an entry's last 16K extent, whose high part's top bits the BDOS uses as flags in memory.
    private static int Extent(ReadOnlySpan<byte> entry) => ((entry[14] & 0x3F) * 32) + (entry[12] & 0x1F);

    /// <summary>
    ///  Gets where in a file one of its entries' last record ends.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <returns>The bytes up to there.</returns>
    internal static int End(ReadOnlySpan<byte> entry) => (Extent(entry) * ExtentBytes) + (entry[15] * RecordSize);

    private static Span<byte> Entry(byte[] image, CpmGeometry geometry, int index) =>
        image.AsSpan(geometry.BlockOffset(0) + (index * EntrySize), EntrySize);
}
