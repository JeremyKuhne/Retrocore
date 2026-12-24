// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Media.Commodore;

/// <summary>
///  A Commodore disk's file system, built on the host: DOS 2's, the 4040's layout, which the 1541 kept, in a D64 image's
///  683 sectors; the 1571's of two sides; and DOS 1's, the 2040's. It formats a blank disk and adds program and
///  sequential files, as the drive's <c>N</c> command and <c>SAVE</c> would, and reads back the files a disk holds.
/// </summary>
/// <remarks>
///  <para>
///   Track 18 holds the directory. Its sector 0 is the header: the first directory sector (18, 1), the format
///   (<c>A</c>), the BAM, the disk's name in 16 bytes padded with <c>$A0</c>, its two-byte ID at <c>$A2</c>, and the
///   DOS version, <c>2A</c>, at <c>$A5</c>. The BAM is four bytes a track, from <c>$04</c>: the free sectors, then a
///   bit for each sector, sector 0 in byte 1's bit 0, set where the sector is free. The directory's sectors hold
///   eight entries of 32 bytes: the file's type (<c>$82</c> a program, <c>$81</c> sequential, closed), its first
///   track and sector, its name padded with <c>$A0</c>, and its length in blocks at <c>$1E</c>. The first entry's
///   first two bytes link to the next directory sector, track 0 ending the chain.
///  </para>
///  <para>
///   A 1571's disk has <c>$80</c> in the header's byte 3. Its second side is tracks 36 to 70, whose counts of free
///   sectors are at <c>$DD</c> in the same header, and whose bits, three bytes a track, are in track 53's sector 0. The
///   rest of track 53 is not used, and the directory is all on track 18. DOS 1's disks have a 1 for the format, 20
///   sectors on tracks 18 to 24, and two spaces in place of a version. It has no locked and no relative files. These are
///   as the 1571 User's Guide's appendix C has them, and the drives' own ROM (<c>Dos1571.asm</c>, <c>Dos2040.asm</c>).
///  </para>
///  <para>
///   A file is a chain of blocks, each its next track and sector and 254 bytes; the last block's track is 0 and its
///   sector byte is the index of its last byte. A program file's first two bytes are its load address, as in a
///   <c>.prg</c> file. Blocks are taken from the track nearest the directory with a free sector, 17, then 19, 16, 20
///   and outwards, ten sectors apart within a track, or six on a 1571's disk, and directory sectors three apart, the 1541's intervals, though
///   not its exact order. Any order reads; it changes only how long a read waits for the next block to come round. A
///   file holds at least a byte: how the DOS writes and reads back an empty one is not checked here.
///  </para>
/// </remarks>
public sealed partial class CbmDosDisk
{
    /// <summary>
    ///  The directory's track.
    /// </summary>
    public const int DirectoryTrack = 18;

    /// <summary>
    ///  The bytes of data a block holds after its link.
    /// </summary>
    public const int BlockData = GcrLayout.SectorSize - 2;

    /// <summary>
    ///  The longest name a disk or a file takes.
    /// </summary>
    public const int MaximumNameLength = 16;

    private const byte Padding = 0xA0;
    private const byte Closed = 0x80;
    private const byte Locked = 0x40;
    private const int EntrySize = 32;
    private const int EntriesPerSector = GcrLayout.SectorSize / EntrySize;
    private const int FileInterleave = 10;
    private const int BackInterleave = 6;
    private const byte Dos1Mark = 1;
    private const byte Dos2Mark = (byte)'A';
    private const int DirectoryInterleave = 3;
    private const int NameOffset = 0x90;
    private const int IdOffset = 0xA2;

    private const int BackDirectoryTrack = DirectoryTrack + GcrLayout.Tracks;
    private const int BackCounts = 0xDD;
    private const byte DoubleSided = 0x80;

    private readonly byte[] _sectors;
    private readonly CommodoreLayout _layout;

    private CbmDosDisk(byte[] sectors, CommodoreLayout layout)
    {
        _sectors = sectors;
        _layout = layout;
    }

    /// <summary>
    ///  Formats a blank disk, as the drive's <c>N0:name,id</c> command does: an empty directory, and every sector free
    ///  but track 18's first two.
    /// </summary>
    /// <param name="name">The disk's name, 1 to 16 characters of PETSCII.</param>
    /// <param name="id">The disk's ID, two characters of PETSCII.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="ArgumentNullException">The name or ID is null.</exception>
    /// <exception cref="ArgumentException">
    ///  The name or ID is the wrong length or holds a character DOS reserves.
    /// </exception>
    public static CbmDosDisk Format(string name, string id) => Format(name, id, new(CommodoreDos.Dos2));

    /// <summary>
    ///  Formats a blank disk of any of the drives', as <see cref="Format(string, string)"/> does a 1541's.
    /// </summary>
    /// <param name="name">The disk's name, 1 to 16 characters of PETSCII.</param>
    /// <param name="id">The disk's ID, two characters of PETSCII.</param>
    /// <param name="layout">The disk's sectors.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="ArgumentNullException">The name or ID is null.</exception>
    /// <exception cref="ArgumentException">
    ///  The name or ID is the wrong length or holds a character DOS reserves.
    /// </exception>
    internal static CbmDosDisk Format(string name, string id, CommodoreLayout layout)
    {
        byte[] nameBytes = Petscii(name, nameof(name), 1, MaximumNameLength);
        byte[] idBytes = Petscii(id, nameof(id), 2, 2);
        CbmDosDisk disk = new(new byte[layout.Size], layout);
        Span<byte> header = disk.Sector(DirectoryTrack, 0);
        header[0] = DirectoryTrack;
        header[1] = 1;
        header[2] = layout.Dos == CommodoreDos.Dos1 ? Dos1Mark : Dos2Mark;
        header[3] = layout.Sides == 2 ? DoubleSided : (byte)0;
        for (int track = 1; track <= layout.Tracks; track++)
        {
            // The 1571 keeps the whole of the second side's directory track, of which it uses one sector.
            if (track == BackDirectoryTrack) { continue; }
            for (int sector = 0; sector < layout.SectorsOn(track); sector++)
            {
                disk.SetFree(track, sector, free: true);
            }
        }

        disk.SetFree(DirectoryTrack, 0, free: false);
        disk.SetFree(DirectoryTrack, 1, free: false);
        header.Slice(NameOffset, 0x1B).Fill(Padding);
        nameBytes.CopyTo(header[NameOffset..]);
        idBytes.CopyTo(header[IdOffset..]);

        // DOS 1 has two spaces where the later ones have their version.
        ReadOnlySpan<byte> version = layout.Dos == CommodoreDos.Dos1 ? [(byte)' ', (byte)' ', Padding] : [Padding, (byte)'2', (byte)'A'];
        version.CopyTo(header[0xA4..]);

        Span<byte> directory = disk.Sector(DirectoryTrack, 1);
        directory[1] = 0xFF;
        return disk;
    }

    /// <summary>
    ///  Reads a D64 image's file system, to read its files or add to them.
    /// </summary>
    /// <param name="image">The image's bytes, with or without error codes; the codes are not kept.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not a D64 image's size.</exception>
    public static CbmDosDisk FromD64(ReadOnlySpan<byte> image)
    {
        if (!D64Format.IsD64(image))
        {
            throw new InvalidDataException(
                $"A D64 image is {D64Format.Size} bytes, or {D64Format.SizeWithErrors} with error codes.");
        }

        return new(image[..D64Format.Size].ToArray(), new(CommodoreDos.Dos2));
    }

    /// <summary>
    ///  Reads the file system in a disk's sectors.
    /// </summary>
    /// <param name="sectors">The sectors in order. What is after them, such as error codes, is not kept.</param>
    /// <param name="layout">How they are numbered.</param>
    /// <returns>The disk.</returns>
    internal static CbmDosDisk From(ReadOnlySpan<byte> sectors, CommodoreLayout layout) => new(sectors[..layout.Size].ToArray(), layout);

    /// <summary>
    ///  Gets the DOS that a disk's header names, or null when track 18 has none that is known.
    /// </summary>
    /// <param name="sectors">The disk's sectors in order. The header's place is the same for each DOS.</param>
    /// <returns>The DOS.</returns>
    internal static CommodoreDos? HeaderDos(ReadOnlySpan<byte> sectors)
    {
        ReadOnlySpan<byte> header = sectors[(IndexOf(DirectoryTrack, 0) * GcrLayout.SectorSize)..];
        return (header[0], header[2]) switch
        {
            (DirectoryTrack, Dos2Mark) => CommodoreDos.Dos2,
            (DirectoryTrack, Dos1Mark) => CommodoreDos.Dos1,
            _ => null
        };
    }

    /// <summary>
    ///  Gets the tracks that the file system has: 70 when both the disk and its header have two sides.
    /// </summary>
    internal int Tracks => _layout.Sides == 2 && (Sector(DirectoryTrack, 0)[3] & DoubleSided) != 0 ? _layout.Tracks : GcrLayout.Tracks;

    /// <summary>
    ///  Gets the disk's name, without its padding.
    /// </summary>
    public string Name => Text(Sector(DirectoryTrack, 0).Slice(NameOffset, MaximumNameLength));

    /// <summary>
    ///  Gets the disk's ID.
    /// </summary>
    public string Id => Text(Sector(DirectoryTrack, 0).Slice(IdOffset, 2));

    /// <summary>
    ///  Gets the free blocks, as the directory's <c>BLOCKS FREE.</c> counts them: on every track but the directory's, and
    ///  on a 1571's disk its second side's 53.
    /// </summary>
    public int BlocksFree
    {
        get
        {
            int free = 0;
            for (int track = 1; track <= Tracks; track++)
            {
                if (!IsDirectoryTrack(track)) { free += Count(track); }
            }

            return free;
        }
    }

    /// <summary>
    ///  Gets the entries in use in the directory, in its order: every entry whose type byte is not zero, so a closed
    ///  <c>DEL</c> entry is listed, as the drive lists it.
    /// </summary>
    public IReadOnlyList<CbmDosFile> Files
    {
        get
        {
            List<CbmDosFile> files = [];
            foreach ((int track, int sector, int index) in Entries())
            {
                ReadOnlySpan<byte> entry = Entry(track, sector, index);
                if (entry[2] == 0) { continue; }
                files.Add(new(
                    Text(entry.Slice(5, MaximumNameLength)),
                    (CbmDosFileType)(entry[2] & 0x07),
                    (entry[2] & Closed) != 0,
                    entry[3],
                    entry[4],
                    entry[0x1E] | (entry[0x1F] << 8))
                {
                    IsLocked = HasLocks && (entry[2] & Locked) != 0,
                    Place = (sector * EntriesPerSector) + index,
                    Side = HasRelative ? (entry[0x15], entry[0x16]) : default,
                    RecordLength = HasRelative ? entry[0x17] : (byte)0
                });
            }

            return files;
        }
    }

    /// <summary>
    ///  Adds a program file.
    /// </summary>
    /// <param name="name">The file's name, 1 to 16 characters of PETSCII.</param>
    /// <param name="prg">
    ///  The file's bytes: its load address, low byte first, then the program, as a <c>.prg</c> file.
    /// </param>
    /// <exception cref="ArgumentException">
    ///  The name is empty, too long, holds a character DOS reserves or is taken by a listed entry, or the file is
    ///  shorter than its load address and a byte.
    /// </exception>
    /// <exception cref="ArgumentNullException">The name is null.</exception>
    /// <exception cref="IOException">The disk or its directory is full; the disk is unchanged.</exception>
    public void AddProgram(string name, ReadOnlySpan<byte> prg)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (prg.Length < 3)
        {
            throw new ArgumentException("A program file is its load address and at least a byte.", nameof(prg));
        }

        Add(name, CbmDosFileType.Program, prg);
    }

    /// <summary>
    ///  Adds a sequential file.
    /// </summary>
    /// <param name="name">The file's name, 1 to 16 characters of PETSCII.</param>
    /// <param name="data">The file's bytes, at least one.</param>
    /// <exception cref="ArgumentException">
    ///  The name is empty, too long, holds a character DOS reserves or is taken by a listed entry, or there are no
    ///  bytes.
    /// </exception>
    /// <exception cref="ArgumentNullException">The name is null.</exception>
    /// <exception cref="IOException">The disk or its directory is full; the disk is unchanged.</exception>
    public void AddSequential(string name, ReadOnlySpan<byte> data)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (data.IsEmpty) { throw new ArgumentException("A file holds at least a byte.", nameof(data)); }
        Add(name, CbmDosFileType.Sequential, data);
    }

    /// <summary>
    ///  Gets what stops the directory's chain before its end, or null: a link that leaves the directory's track or
    ///  loops. The files after it are not in <see cref="Files"/>.
    /// </summary>
    internal string? DirectoryProblem
    {
        get
        {
            (int track, int sector, _) = Entries()[^1];
            ReadOnlySpan<byte> last = Sector(track, sector);
            return last[0] == 0
                ? null
                : $"The directory breaks off: sector {sector} leads to track {last[0]}, sector {last[1]}.";
        }
    }

    /// <summary>
    ///  Reads a file's bytes by following its chain of blocks.
    /// </summary>
    /// <param name="name">The file's name, as <see cref="Files"/> gives it; the first entry with it is read.</param>
    /// <returns>The bytes; a program file's start with its load address.</returns>
    /// <exception cref="FileNotFoundException">No listed entry has the name.</exception>
    /// <exception cref="InvalidDataException">The chain leaves the disk or loops.</exception>
    public byte[] ReadFile(string name)
    {
        CbmDosFile file = Files.FirstOrDefault(entry => entry.Name == name)
            ?? throw new FileNotFoundException($"The disk has no file named {name}.", name);

        return ReadFile(file);
    }

    /// <summary>
    ///  Reads the bytes of a file <see cref="Files"/> gave, by following its chain of blocks.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The bytes; a program file's start with its load address.</returns>
    /// <exception cref="InvalidDataException">The chain leaves the disk or loops.</exception>
    public byte[] ReadFile(CbmDosFile file)
    {
        ArgumentNullException.ThrowIfNull(file);
        List<byte> data = [];
        int track = file.Track;
        int sector = file.Sector;
        for (int blocks = 0; ; blocks++)
        {
            if (blocks == _layout.Sectors || !IsSector(track, sector))
            {
                throw new InvalidDataException(
                    $"{file.Name}'s chain of blocks leaves the disk or loops, at track {track}, sector {sector}.");
            }

            ReadOnlySpan<byte> block = Sector(track, sector);
            if (block[0] == 0)
            {
                // The last block's second byte is its last byte's index, so 1 holds nothing.
                if (block[1] > 1) { data.AddRange(block[2..(block[1] + 1)]); }
                return [.. data];
            }

            data.AddRange(block[2..]);
            (track, sector) = (block[0], block[1]);
        }
    }

    /// <summary>
    ///  Gets the disk's sectors in order: a D64 image without error codes, or for the other drives' disks a D71 or D67.
    /// </summary>
    /// <returns>The image.</returns>
    public byte[] ToD64() => (byte[])_sectors.Clone();

    /// <summary>
    ///  Lays the disk out as the drive's head sees it, each track as its drive formats it, to put in an emulated drive.
    /// </summary>
    /// <returns>The disk.</returns>
    public CommodoreDisk ToDisk() => _layout.Sides == 2 ? D71Format.Read(_sectors) : D64Format.ReadSectors(_sectors, _layout.Dos);

    private void Add(string name, CbmDosFileType type, ReadOnlySpan<byte> data)
    {
        byte[] nameBytes = Petscii(name, nameof(name), 1, MaximumNameLength);
        string key = Text(nameBytes);
        if (Files.Any(file => file.Name == key))
        {
            throw new ArgumentException($"The disk already has a file named {key}.", nameof(name));
        }

        // Work on a copy, so a full disk or directory leaves the disk as it was.
        CbmDosDisk work = new((byte[])_sectors.Clone(), _layout);
        work.Store(nameBytes, (byte)(Closed | (int)type), data, there: null, new bool[_layout.Sectors]);
        work._sectors.CopyTo(_sectors, 0);
    }

    // The next free directory entry, adding a directory sector when the last is full; null when track 18 is full.
    private (int Track, int Sector, int Index)? FreeEntry(ReadOnlySpan<bool> blocked)
    {
        int last = 1;
        foreach ((int track, int sector, int index) in Entries())
        {
            if (Entry(track, sector, index)[2] == 0) { return (track, sector, index); }
            last = sector;
        }

        int sectors = _layout.SectorsOn(DirectoryTrack);
        for (int step = 0; step < sectors; step++)
        {
            int candidate = (last + DirectoryInterleave + step) % sectors;
            if (!IsFree(DirectoryTrack, candidate) || blocked[Index(DirectoryTrack, candidate)])
            {
                continue;
            }

            SetFree(DirectoryTrack, candidate, free: false);
            Span<byte> added = Sector(DirectoryTrack, candidate);
            added.Clear();
            added[1] = 0xFF;
            Span<byte> previous = Sector(DirectoryTrack, last);
            previous[0] = DirectoryTrack;
            previous[1] = (byte)candidate;
            return (DirectoryTrack, candidate, 0);
        }

        return null;
    }

    // Each directory entry's place, following the chain from 18, 1 while it stays on the directory's track.
    private List<(int Track, int Sector, int Index)> Entries()
    {
        List<(int, int, int)> entries = [];
        HashSet<int> seen = [];
        int track = DirectoryTrack;
        int sector = 1;
        while (track == DirectoryTrack && IsSector(track, sector) && seen.Add(sector))
        {
            for (int index = 0; index < EntriesPerSector; index++) { entries.Add((track, sector, index)); }
            ReadOnlySpan<byte> block = Sector(track, sector);
            (track, sector) = (block[0], block[1]);
        }

        return entries;
    }

    private ReadOnlySpan<byte> Entry(int track, int sector, int index) =>
        Sector(track, sector).Slice(index * EntrySize, EntrySize);

    // Takes a free sector for a file's next block: on the previous block's track, ten sectors on, or six on a 1571's
    // disk, while it has one free, else on the track nearest the directory that has one. Null when no track has.
    private (int Track, int Sector)? Allocate((int Track, int Sector)? previous, ReadOnlySpan<bool> blocked)
    {
        if (previous is { } last && Take(last.Track, last.Sector + (Tracks > GcrLayout.Tracks ? BackInterleave : FileInterleave), blocked) is { } next)
        {
            return next;
        }

        for (int distance = 1; distance < Tracks; distance++)
        {
            foreach (int candidate in (int[])[DirectoryTrack - distance, DirectoryTrack + distance])
            {
                if (candidate < 1 || candidate > Tracks || IsDirectoryTrack(candidate)) { continue; }
                if (Take(candidate, 0, blocked) is { } taken) { return taken; }
            }
        }

        return null;
    }

    // Takes the first free sector on a track at or after a sector, wrapping round. The DOS takes none on a track that
    // its count says is full, whatever the bits say.
    private (int Track, int Sector)? Take(int track, int from, ReadOnlySpan<bool> blocked)
    {
        int sectors = _layout.SectorsOn(track);
        for (int step = 0; step < sectors && Count(track) != 0; step++)
        {
            int sector = (from + step) % sectors;
            if (!IsFree(track, sector) || blocked[Index(track, sector)]) { continue; }
            SetFree(track, sector, free: false);
            return (track, sector);
        }

        return null;
    }

    // Whether the DOS has relative files. DOS 1 leaves whatever was in the bytes that later ones have for them.
    private bool HasRelative => _layout.Dos != CommodoreDos.Dos1;

    // Whether the DOS has locked files. DOS 1 passes over the bit.
    private bool HasLocks => _layout.Dos != CommodoreDos.Dos1;

    // Whether the DOS keeps a track for itself.
    private static bool IsDirectoryTrack(int track) => track is DirectoryTrack or BackDirectoryTrack;

    // A track's count of free sectors: before its bits, or for the second side in a table of their own.
    private ref byte Count(int track) =>
        ref Sector(DirectoryTrack, 0)[track > GcrLayout.Tracks ? BackCounts + track - GcrLayout.Tracks - 1 : 4 * track];

    // A track's three bytes of bits. The second side's are in its own directory track.
    private Span<byte> Bits(int track) => track > GcrLayout.Tracks
        ? Sector(BackDirectoryTrack, 0).Slice(3 * (track - GcrLayout.Tracks - 1), 3)
        : Sector(DirectoryTrack, 0).Slice((4 * track) + 1, 3);

    private bool IsFree(int track, int sector) => (Bits(track)[sector >> 3] & (1 << (sector & 7))) != 0;

    private void SetFree(int track, int sector, bool free)
    {
        if (IsFree(track, sector) == free) { return; }
        Span<byte> map = Bits(track);
        map[sector >> 3] ^= (byte)(1 << (sector & 7));

        // A count that was wrong stays one that the bits allow.
        int bits = BitOperations.PopCount((uint)(map[0] | (map[1] << 8) | (map[2] << 16)));
        ref byte count = ref Count(track);
        count = (byte)Math.Clamp(count + (free ? 1 : -1), 0, bits);
    }

    private bool IsSector(int track, int sector) =>
        track >= 1 && track <= Tracks && sector >= 0 && sector < _layout.SectorsOn(track);

    private int Index(int track, int sector) => _layout.IndexOf(track, sector);

    private Span<byte> Sector(int track, int sector) =>
        _sectors.AsSpan(Index(track, sector) * GcrLayout.SectorSize, GcrLayout.SectorSize);

    // A name or ID as the DOS stores it: upper case, each character its PETSCII code, refusing characters past ] (some
    // outside ASCII upper-case to one before it), the characters the DOS's command parser reads as punctuation or wildcards, a leading @
    // (save and replace) and a name of $ alone. A name of a file that a disk has can have the shifted characters too,
    // from $A1, each as the character with its code, which Text gives, and ^ and _, which are arrows.
    private static byte[] Petscii(string text, string parameter, int minimum, int maximum, bool shifted = false)
    {
        ArgumentNullException.ThrowIfNull(text, parameter);
        if (text.Length < minimum || text.Length > maximum)
        {
            throw new ArgumentException(
                minimum == maximum
                    ? $"The {parameter} is {minimum} characters."
                    : $"The {parameter} is {minimum} to {maximum} characters.",
                parameter);
        }

        // The DOS reads a name of $ as the directory.
        if (text == "$") { throw new ArgumentException("A name of $ is read as the directory.", parameter); }

        byte[] bytes = new byte[text.Length];
        for (int i = 0; i < text.Length; i++)
        {
            if (shifted && text[i] is (> (char)Padding and <= (char)0xFF) or '^' or '_')
            {
                bytes[i] = (byte)text[i];
                continue;
            }

            char c = char.ToUpperInvariant(text[i]);
            if (text[i] > 0x7F || c is < ' ' or > ']' or '"' or ',' or ':' or '*' or '?' or '=' || (i == 0 && c == '@'))
            {
                throw new ArgumentException($"'{text[i]}' cannot be in a name on a Commodore disk.", parameter);
            }

            bytes[i] = (byte)c;
        }

        return bytes;
    }

    // Stored bytes as text, up to the first padding byte.
    private static string Text(ReadOnlySpan<byte> bytes)
    {
        int end = bytes.IndexOf(Padding);
        ReadOnlySpan<byte> text = end < 0 ? bytes : bytes[..end];
        return string.Create(text.Length, text.ToArray(), (chars, source) =>
        {
            for (int i = 0; i < source.Length; i++) { chars[i] = (char)source[i]; }
        });
    }
}
