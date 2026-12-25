// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media;

/// <summary>
///  A volume of the UCSD p-System's file system: Apple Pascal's, from a 140K disk image in either sector order, or
///  any p-System's, from an image of any size whose blocks are in order.
/// </summary>
/// <remarks>
///  <para>
///   Blocks 2-5 hold the directory: a 26-byte volume header (the volume's name, its size in blocks and how many files
///   it has), then a 26-byte entry for each file, in block order. A file is a run of blocks, from its first block to
///   the one before the next, and its entry says how much of the last block it uses. The Apple III's Pascal keeps its
///   files on SOS volumes instead (<see cref="SosVolume"/>).
///  </para>
///  <para>
///   The words are in the order of the processor that wrote them: the TMS 9900 of a TI-99/4A has the most significant
///   byte first. A volume can have a duplicate of its directory in blocks 6-9, which each change to the directory is
///   made in too, and its header then says that block 10 is the first after the directory (TI's <i>UCSD p-System
///   Filer</i> manual, 1981, section 6.2; TIFILER81).
///  </para>
/// </remarks>
public sealed class PascalVolume
{
    private const int DirectoryBlock = 2;
    private const int DirectoryBlocks = 4;

    // The first block after the directory, and after its duplicate where it has one.
    private const int DirectoryEnd = DirectoryBlock + DirectoryBlocks;
    private const int DuplicateEnd = DirectoryEnd + DirectoryBlocks;
    private const int EntrySize = 26;
    private const int MaximumFiles = (DirectoryBlocks * DiskBlocks.BlockSize / EntrySize) - 1;

    private readonly byte[] _image;
    private readonly bool _proDosOrder;

    private PascalVolume(byte[] image, bool proDosOrder, bool mostFirst)
    {
        _image = image;
        _proDosOrder = proDosOrder;
        IsMostFirst = mostFirst;
        byte[] directory = Directory();
        FirstFileBlock = Word(directory, 2);
        Name = Encoding.ASCII.GetString(directory, 7, directory[6]);
        Blocks = Word(directory, 14);
        int count = Math.Min(Word(directory, 16), MaximumFiles);
        List<PascalFileEntry> files = [with(count)];
        for (int index = 1; index <= count; index++)
        {
            int offset = index * EntrySize;
            int length = Math.Min((int)directory[offset + 6], 15);
            files.Add(new PascalFileEntry(
                Encoding.ASCII.GetString(directory, offset + 7, length),
                Word(directory, offset),
                Word(directory, offset + 2),
                (PascalFileKind)(Word(directory, offset + 4) & 0xF),
                Word(directory, offset + 22),
                Date(Word(directory, offset + 24))));
        }

        Files = files;
        Problem = ProblemOf(Word(directory, 16));
    }

    /// <summary>
    ///  Gets the volume's name, such as <c>APPLE1</c>.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the volume's size in blocks.
    /// </summary>
    public int Blocks { get; }

    /// <summary>
    ///  Gets whether the directory's words have their most significant byte first, as a TI-99/4A's do.
    /// </summary>
    public bool IsMostFirst { get; }

    /// <summary>
    ///  Gets the first block that a file can have: 6, or 10 on a volume with a duplicate of its directory.
    /// </summary>
    internal int FirstFileBlock { get; }

    /// <summary>
    ///  Gets the files, in directory order.
    /// </summary>
    public IReadOnlyList<PascalFileEntry> Files { get; }

    /// <summary>
    ///  Gets what is wrong with the directory, so that what is free is not known, or null.
    /// </summary>
    internal string? Problem { get; }

    /// <summary>
    ///  Reads a volume from a 140K disk image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="proDosOrder">
    ///  Whether its sectors are in ProDOS order (<c>.po</c>) rather than DOS order (<c>.dsk</c>).
    /// </param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">The image is not 140K or holds no Pascal volume.</exception>
    public static PascalVolume Read(byte[] image, bool proDosOrder)
    {
        ArgumentNullException.ThrowIfNull(image);
        return image.Length != DiskBlocks.DiskSize
            ? throw new InvalidDataException($"A 140K disk image is {DiskBlocks.DiskSize} bytes; this one is {image.Length}.")
            : Order(DiskBlocks.Read(image, proDosOrder, DirectoryBlock)) is false
                ? new(image, proDosOrder, mostFirst: false)
                : throw new InvalidDataException("The image has no Apple Pascal directory at block 2.");
    }

    /// <summary>
    ///  Reads a volume from an image whose blocks are in order, as a sector dump of a TI-99/4A disk has them.
    /// </summary>
    /// <param name="image">The image, of any size.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">The image holds no volume.</exception>
    public static PascalVolume Read(byte[] image)
    {
        ArgumentNullException.ThrowIfNull(image);
        return OrderOf(image) is { } mostFirst
            ? new(image, proDosOrder: true, mostFirst)
            : throw new InvalidDataException("The image has no p-System directory at block 2.");
    }

    /// <summary>
    ///  Says whether an image whose blocks are in order holds a volume.
    /// </summary>
    /// <param name="image">The image, of any size.</param>
    /// <returns>True when block 2 starts a volume's directory.</returns>
    public static bool IsVolume(ReadOnlySpan<byte> image) => OrderOf(image) is not null;

    /// <summary>
    ///  Says whether a 140K image holds a Pascal volume.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="proDosOrder">Whether its sectors are in ProDOS order.</param>
    /// <returns>True when block 2 starts a Pascal volume header.</returns>
    public static bool IsPascalVolume(byte[] image, bool proDosOrder)
    {
        ArgumentNullException.ThrowIfNull(image);
        return image.Length == DiskBlocks.DiskSize && Order(DiskBlocks.Read(image, proDosOrder, DirectoryBlock)) is false;
    }

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="name">Its name, in any case.</param>
    /// <returns>Its contents, as long as the directory says it is.</returns>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    public byte[] ReadFile(string name)
    {
        PascalFileEntry entry = Files.FirstOrDefault(file => string.Equals(file.Name, name, StringComparison.OrdinalIgnoreCase))
            ?? throw new FileNotFoundException($"The volume {Name}: has no file {name}.", name);

        return ReadFile(entry);
    }

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="entry">Its directory entry.</param>
    /// <returns>Its contents.</returns>
    /// <exception cref="InvalidDataException">The entry's blocks are outside the volume.</exception>
    public byte[] ReadFile(PascalFileEntry entry)
    {
        ArgumentNullException.ThrowIfNull(entry);
        if (entry.NextBlock > BlocksPresent || entry.FirstBlock > entry.NextBlock || entry.BytesInLastBlock > DiskBlocks.BlockSize)
        {
            throw new InvalidDataException($"{entry.Name}'s blocks are outside the volume.");
        }

        byte[] data = new byte[entry.Length];
        for (int block = entry.FirstBlock; block < entry.NextBlock; block++)
        {
            int offset = (block - entry.FirstBlock) * DiskBlocks.BlockSize;
            Block(block).AsSpan(0, Math.Min(DiskBlocks.BlockSize, data.Length - offset)).CopyTo(data.AsSpan(offset));
        }

        return data;
    }

    /// <summary>
    ///  Writes a file onto a Pascal volume in an image, replacing a file of the same name, in the first run of free
    ///  blocks long enough for it, as the Filer does.
    /// </summary>
    /// <param name="image">The 140K image, which is changed.</param>
    /// <param name="proDosOrder">Whether its sectors are in ProDOS order.</param>
    /// <param name="name">The file's name, up to 15 characters, such as <c>SYSTEM.WRK.TEXT</c>.</param>
    /// <param name="kind">What the file holds.</param>
    /// <param name="data">Its contents.</param>
    /// <param name="modified">The date to give it, or none.</param>
    /// <exception cref="InvalidDataException">The image holds no Pascal volume.</exception>
    /// <exception cref="IOException">The volume has no room for the file, or its directory is full.</exception>
    public static void WriteFile(byte[] image, bool proDosOrder, string name, PascalFileKind kind, ReadOnlySpan<byte> data, DateOnly? modified = null)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (name.Length is 0 or > 15)
        {
            throw new ArgumentException("A file's name is 1-15 characters.", nameof(name));
        }

        PascalVolume volume = Read(image, proDosOrder);
        volume.WriteFile(volume.IndexOf(name), name, kind, data, modified);
    }

    /// <summary>
    ///  Writes a file onto this volume, in its image.
    /// </summary>
    /// <param name="replaced">The place in <see cref="Files"/> of the file it replaces, or -1.</param>
    /// <param name="name">A new file's name, 1-15 characters. One replaced keeps its own.</param>
    /// <param name="kind">What the file holds.</param>
    /// <param name="data">Its contents.</param>
    /// <param name="modified">The date to give it, or none.</param>
    /// <exception cref="IOException">The volume has no room for the file, or its directory is full.</exception>
    internal void WriteFile(int replaced, string name, PascalFileKind kind, ReadOnlySpan<byte> data, DateOnly? modified)
    {
        name = name.ToUpperInvariant();
        List<PascalFileEntry> files = [.. Files];
        List<byte[]> entries = Entries();
        byte[] entry = new byte[EntrySize];
        SetName(entry, name);
        if (replaced >= 0)
        {
            // The length and characters of the name stay as they are, in any case.
            entries[replaced].AsSpan(6, 16).CopyTo(entry.AsSpan(6));
            files.RemoveAt(replaced);
            entries.RemoveAt(replaced);
        }

        if (files.Count >= MaximumFiles) { throw new IOException($"The directory of {Name}: is full."); }

        int blocks = Math.Max(1, (data.Length + DiskBlocks.BlockSize - 1) / DiskBlocks.BlockSize);
        int start = FirstFileBlock;
        int position = 0;
        while (position < files.Count && files[position].FirstBlock - start < blocks)
        {
            start = Math.Max(start, files[position].NextBlock);
            position++;
        }

        if (start + blocks > Blocks)
        {
            throw new IOException($"{Name}: has no {blocks} free blocks in a row for {name}.");
        }

        for (int block = 0; block < blocks; block++)
        {
            byte[] content = new byte[DiskBlocks.BlockSize];
            int offset = block * DiskBlocks.BlockSize;
            if (offset < data.Length)
            {
                data[offset..Math.Min(data.Length, offset + DiskBlocks.BlockSize)].CopyTo(content);
            }

            DiskBlocks.Write(_image, _proDosOrder, start + block, content);
        }

        SetWord(entry, 0, start);
        SetWord(entry, 2, start + blocks);
        SetWord(entry, 4, (int)kind);
        SetWord(entry, 22, data.Length == 0 ? 0 : data.Length - ((blocks - 1) * DiskBlocks.BlockSize));
        SetWord(entry, 24, modified is { } date ? date.Month | (date.Day << 4) | ((date.Year % 100) << 9) : 0);
        entries.Insert(position, entry);
        WriteDirectory(entries);
    }

    /// <summary>
    ///  Removes a file from this volume, in its image.
    /// </summary>
    /// <param name="index">The file's place in <see cref="Files"/>.</param>
    internal void DeleteFile(int index)
    {
        List<byte[]> entries = Entries();
        entries.RemoveAt(index);
        WriteDirectory(entries);
    }

    /// <summary>
    ///  Renames a file on this volume, in its image. Its kind stays, whatever the name ends in.
    /// </summary>
    /// <param name="index">The file's place in <see cref="Files"/>.</param>
    /// <param name="name">The new name, 1-15 characters.</param>
    internal void RenameFile(int index, string name)
    {
        List<byte[]> entries = Entries();
        SetName(entries[index], name.ToUpperInvariant());
        WriteDirectory(entries);
    }

    /// <summary>
    ///  Removes a file from a Pascal volume in an image, freeing its blocks, as the Filer's R(emove) does.
    /// </summary>
    /// <param name="image">The 140K image, which is changed.</param>
    /// <param name="proDosOrder">Whether its sectors are in ProDOS order.</param>
    /// <param name="name">The file's name, in any case.</param>
    /// <returns>Whether the volume had the file.</returns>
    /// <exception cref="InvalidDataException">The image holds no Pascal volume.</exception>
    public static bool DeleteFile(byte[] image, bool proDosOrder, string name)
    {
        PascalVolume volume = Read(image, proDosOrder);
        int index = volume.IndexOf(name);
        if (index < 0) { return false; }
        volume.DeleteFile(index);

        // A damaged directory can have the name again.
        _ = DeleteFile(image, proDosOrder, name);
        return true;
    }

    /// <summary>
    ///  Makes an empty Pascal volume, as the Filer's Z(ero) does, on a 140K image with no boot blocks.
    /// </summary>
    /// <param name="name">The volume's name, 1-7 characters.</param>
    /// <param name="proDosOrder">Whether the image's sectors are in ProDOS order.</param>
    /// <returns>The image.</returns>
    /// <exception cref="ArgumentException">The name is not 1-7 characters.</exception>
    public static byte[] Format(string name, bool proDosOrder)
    {
        byte[] image = new byte[DiskBlocks.DiskSize];
        Format(image, name, proDosOrder, mostFirst: false);
        return image;
    }

    /// <summary>
    ///  Puts an empty volume, with no duplicate of its directory, on an image. Its other blocks stay as they are.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="name">The volume's name, 1-7 characters.</param>
    /// <param name="proDosOrder">Whether its blocks are in order, as on every image that is not of 140K.</param>
    /// <param name="mostFirst">Whether its words have their most significant byte first.</param>
    /// <exception cref="ArgumentException">The name is not 1-7 characters.</exception>
    internal static void Format(byte[] image, string name, bool proDosOrder, bool mostFirst)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (name.Length is 0 or > 7)
        {
            throw new ArgumentException("A volume's name is 1-7 characters.", nameof(name));
        }

        byte[] header = new byte[DiskBlocks.BlockSize];
        SetWord(header, 2, DirectoryEnd, mostFirst);
        header[6] = (byte)name.Length;
        Encoding.ASCII.GetBytes(name.ToUpperInvariant()).CopyTo(header, 7);
        SetWord(header, 14, image.Length / DiskBlocks.BlockSize, mostFirst);
        DiskBlocks.Write(image, proDosOrder, DirectoryBlock, header);
        for (int block = DirectoryBlock + 1; block < DirectoryEnd; block++)
        {
            DiskBlocks.Write(image, proDosOrder, block, new byte[DiskBlocks.BlockSize]);
        }
    }

    private int IndexOf(string name)
    {
        for (int index = 0; index < Files.Count; index++)
        {
            if (string.Equals(Files[index].Name, name, StringComparison.OrdinalIgnoreCase)) { return index; }
        }

        return -1;
    }

    // The files' directory entries, as they are.
    private List<byte[]> Entries()
    {
        byte[] directory = Directory();
        return [.. Files.Select((_, index) => directory.AsSpan((index + 1) * EntrySize, EntrySize).ToArray())];
    }

    private byte[] Directory()
    {
        byte[] directory = new byte[DirectoryBlocks * DiskBlocks.BlockSize];
        for (int block = 0; block < DirectoryBlocks; block++)
        {
            Block(DirectoryBlock + block).CopyTo(directory, block * DiskBlocks.BlockSize);
        }

        return directory;
    }

    // Rewrites the directory with its files' entries. The header keeps all but its count of files.
    private void WriteDirectory(List<byte[]> entries)
    {
        byte[] directory = Directory();
        directory.AsSpan(EntrySize).Clear();
        SetWord(directory, 16, entries.Count);
        for (int index = 0; index < entries.Count; index++)
        {
            entries[index].CopyTo(directory, (index + 1) * EntrySize);
        }

        for (int block = 0; block < DirectoryBlocks; block++)
        {
            Span<byte> content = directory.AsSpan(block * DiskBlocks.BlockSize, DiskBlocks.BlockSize);
            DiskBlocks.Write(_image, _proDosOrder, DirectoryBlock + block, content);
            if (FirstFileBlock == DuplicateEnd)
            {
                DiskBlocks.Write(_image, _proDosOrder, DirectoryEnd + block, content);
            }
        }
    }

    private static void SetName(byte[] entry, string name)
    {
        entry[6] = (byte)name.Length;
        entry.AsSpan(7, 15).Clear();
        Encoding.ASCII.GetBytes(name, entry.AsSpan(7));
    }

    /// <summary>
    ///  Reads a block.
    /// </summary>
    /// <param name="block">The block number, 0-279 on a 140K disk.</param>
    /// <returns>Its 512 bytes.</returns>
    public byte[] Block(int block) => DiskBlocks.Read(_image, _proDosOrder, block);

    // The blocks that the image has, whatever the volume says.
    private int BlocksPresent => _image.Length / DiskBlocks.BlockSize;

    private static bool? OrderOf(ReadOnlySpan<byte> image) =>
        image.Length < DirectoryEnd * DiskBlocks.BlockSize || image.Length % DiskBlocks.BlockSize != 0
            ? null
            : Order(image[(DirectoryBlock * DiskBlocks.BlockSize)..]);

    // Whether a directory's words have their most significant byte first, or null when it isn't a directory: its header
    // starts at block 0, ends at block 6 or, with a duplicate, 10, and has a name of 1-7 characters.
    private static bool? Order(ReadOnlySpan<byte> directory)
    {
        int length = directory[6];
        if (length is 0 or > 7 || directory.Slice(7, length).ContainsAnyExceptInRange((byte)' ', (byte)'~'))
        {
            return null;
        }

        return (directory[0], directory[1], directory[2], directory[3]) switch
        {
            (0, 0, 0, DirectoryEnd or DuplicateEnd) => true,
            (0, 0, DirectoryEnd or DuplicateEnd, 0) => false,
            _ => null
        };
    }

    // What is wrong with the header's counts, or with the runs of blocks, which are in order and apart.
    private string? ProblemOf(int count)
    {
        if (count > MaximumFiles) { return $"The directory counts {count} files, but holds {MaximumFiles}."; }
        if (Blocks > BlocksPresent)
        {
            return $"The volume says it has {Blocks} blocks, more than its disk.";
        }

        int next = FirstFileBlock;
        foreach (PascalFileEntry file in Files)
        {
            if (file.FirstBlock < next || file.NextBlock < file.FirstBlock || file.NextBlock > Blocks)
            {
                return $"{file.Name} has the blocks from {file.FirstBlock} to before {file.NextBlock}, which do not follow the file before it or are not on the disk.";
            }

            next = file.NextBlock;
        }

        return null;
    }

    /// <summary>
    ///  Reads a directory's date: the month in bits 0-3, the day in 4-8 and the year of the century in 9-15, 0 to 39
    ///  being 2000 to 2039 as ProDOS has them.
    /// </summary>
    /// <param name="value">The word.</param>
    /// <returns>The date, or null when it isn't one.</returns>
    internal static DateOnly? Date(int value)
    {
        int month = value & 0xF;
        int day = (value >> 4) & 0x1F;
        int year = value >> 9;
        year += year < 40 ? 2000 : 1900;
        return month is >= 1 and <= 12 && day >= 1 && day <= DateTime.DaysInMonth(year, month) ? new DateOnly(year, month, day) : null;
    }

    private int Word(ReadOnlySpan<byte> data, int offset) => PSystemSegment.Word(data[offset..], IsMostFirst);

    private void SetWord(byte[] data, int offset, int value) => SetWord(data, offset, value, IsMostFirst);

    private static void SetWord(byte[] data, int offset, int value, bool mostFirst)
    {
        if (mostFirst)
        {
            BinaryPrimitives.WriteUInt16BigEndian(data.AsSpan(offset), (ushort)value);
        }
        else
        {
            BinaryPrimitives.WriteUInt16LittleEndian(data.AsSpan(offset), (ushort)value);
        }
    }
}
