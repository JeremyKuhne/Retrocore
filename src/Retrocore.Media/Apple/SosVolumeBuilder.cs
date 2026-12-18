// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media;

/// <summary>
///  Builds a SOS volume from files, as Apple's disks lay one out: the boot loader in blocks 0 and 1, the volume
///  directory in blocks 2-5, the free-block bitmap from block 6, and the files after it, each in order. A volume is a
///  140K floppy's 280 blocks, or as many as a hard disk's, such as a ProFile's.
/// </summary>
/// <remarks>
///  <para>
///   A file of one block or less is a seedling, its one data block; a larger one a sapling, an index block naming up
///   to 256 data blocks by their low bytes in its first half and high bytes in its second; a larger one still a tree,
///   a master index block naming such index blocks in the same way. The bitmap marks a free block with a 1, from the
///   high bit of its first byte, one block for each 4,096 blocks of the volume. The directory has room for 51 files.
///  </para>
/// </remarks>
public sealed class SosVolumeBuilder
{
    private const int BlockSize = DiskBlocks.BlockSize;
    private const int FloppyBlocks = DiskBlocks.DiskSize / BlockSize;
    private const int BitsPerBlock = BlockSize * 8;
    private const int Directory = 2;
    private const int DirectoryBlocks = 4;
    private const int Bitmap = Directory + DirectoryBlocks;
    private const int EntryLength = 0x27;
    private const int EntriesPerBlock = 0x0D;
    private const int IndexEntries = 256;

    private readonly string _name;
    private readonly int _totalBlocks;
    private readonly byte[] _boot = new byte[2 * BlockSize];
    private readonly List<(string Name, int FileType, int AuxType, byte[] Data)> _files = [];

    /// <summary>
    ///  Starts a volume.
    /// </summary>
    /// <param name="name">
    ///  Its name, without the slash: 1-15 letters, digits and periods, starting with a letter.
    /// </param>
    /// <exception cref="ArgumentException">The name is not a SOS name.</exception>
    public SosVolumeBuilder(string name)
        : this(name, FloppyBlocks)
    {
    }

    /// <summary>
    ///  Starts a volume of a given size, such as a hard disk's.
    /// </summary>
    /// <param name="name">
    ///  Its name, without the slash: 1-15 letters, digits and periods, starting with a letter.
    /// </param>
    /// <param name="blocks">Its blocks: room for its directory and bitmap, up to 65,535.</param>
    /// <exception cref="ArgumentException">The name is not a SOS name.</exception>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  The volume is too small for its directory and bitmap, or too big.
    /// </exception>
    public SosVolumeBuilder(string name, int blocks)
    {
        _name = Name(name);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(blocks, 0xFFFF);
        _totalBlocks = blocks;
        ArgumentOutOfRangeException.ThrowIfLessThan(blocks, Bitmap + BitmapBlocks);
    }

    /// <summary>
    ///  Gets the volume's blocks.
    /// </summary>
    public int TotalBlocks => _totalBlocks;

    // The bitmap's blocks: a bit for each of the volume's blocks.
    private int BitmapBlocks => (_totalBlocks + BitsPerBlock - 1) / BitsPerBlock;

    /// <summary>
    ///  Gets the files added so far.
    /// </summary>
    public int Count => _files.Count;

    /// <summary>
    ///  Gets the blocks the volume uses so far, with its boot blocks, directory and bitmap.
    /// </summary>
    public int BlocksUsed => Bitmap + BitmapBlocks + _files.Sum(file => Blocks(file.Data.Length));

    /// <summary>
    ///  Copies the boot loader, blocks 0 and 1, from another volume, so the disk boots SOS.
    /// </summary>
    /// <param name="source">A volume that boots.</param>
    public void BootFrom(SosVolume source)
    {
        ArgumentNullException.ThrowIfNull(source);
        source.Block(0).CopyTo(_boot, 0);
        source.Block(1).CopyTo(_boot, BlockSize);
    }

    /// <summary>
    ///  Sets the boot loader from its bytes, such as SOS's bootstrap loader assembled from source, so the disk boots
    ///  SOS: block 0, and block 1 when given. SOS's loader is block 0 alone; the boot ROM reads only block 0, and the
    ///  loader reads block 1 without using it; Apple's SOS disks leave it zeros.
    /// </summary>
    /// <param name="loader">512 bytes for block 0, or 1,024 for blocks 0 and 1.</param>
    /// <exception cref="ArgumentException">The loader is not one or two blocks.</exception>
    public void BootFrom(ReadOnlySpan<byte> loader)
    {
        if (loader.Length is not (BlockSize or 2 * BlockSize))
        {
            throw new ArgumentException($"A boot loader is {BlockSize} or {2 * BlockSize} bytes; this one is {loader.Length}.", nameof(loader));
        }

        _boot.AsSpan().Clear();
        loader.CopyTo(_boot);
    }

    /// <summary>
    ///  Adds a file.
    /// </summary>
    /// <param name="name">Its name: 1-15 letters, digits and periods, starting with a letter.</param>
    /// <param name="fileType">Its SOS file type, such as <c>$0C</c> for a SOS system file.</param>
    /// <param name="auxType">Its auxiliary type.</param>
    /// <param name="data">Its contents.</param>
    /// <exception cref="ArgumentException">
    ///  The name is not a SOS name or is taken, or the type is not a byte.
    /// </exception>
    /// <exception cref="InvalidOperationException">The directory or the volume is full.</exception>
    public void Add(string name, int fileType, int auxType, ReadOnlySpan<byte> data)
    {
        name = Name(name);
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)fileType, 0xFFu, nameof(fileType));
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)auxType, 0xFFFFu, nameof(auxType));
        if (_files.Any(file => file.Name == name))
        {
            throw new ArgumentException($"The volume already has {name}.", nameof(name));
        }

        if (_files.Count == (DirectoryBlocks * EntriesPerBlock) - 1)
        {
            throw new InvalidOperationException($"The volume directory of /{_name} is full.");
        }

        if (BlocksUsed + Blocks(data.Length) > TotalBlocks)
        {
            throw new InvalidOperationException($"/{_name} has no room for {name}.");
        }

        _files.Add((name, fileType, auxType, data.ToArray()));
    }

    /// <summary>
    ///  Copies a file from another volume, with its type and auxiliary type.
    /// </summary>
    /// <param name="source">The volume.</param>
    /// <param name="name">The file's name there, which it keeps.</param>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    public void Add(SosVolume source, string name)
    {
        ArgumentNullException.ThrowIfNull(source);
        SosFileEntry entry = source.Files.FirstOrDefault(file => string.Equals(file.Name, name, StringComparison.OrdinalIgnoreCase))
            ?? throw new FileNotFoundException($"The volume /{source.Name} has no file {name}.", name);

        Add(entry.Name, entry.FileType, entry.AuxType, source.ReadFile(entry.Name));
    }

    /// <summary>
    ///  Builds the volume's disk image.
    /// </summary>
    /// <param name="proDosOrder">
    ///  Whether to write its sectors in ProDOS order (<c>.po</c>) rather than DOS order (<c>.dsk</c>); a volume
    ///  other than a floppy's is its blocks in order, as a ProFile's image (<c>.po</c> or <c>.hdv</c>) is.
    /// </param>
    /// <returns>The image: 143,360 bytes for a floppy, or 512 for each block.</returns>
    /// <exception cref="ArgumentException">A volume other than a floppy's is asked for in DOS order.</exception>
    public byte[] Build(bool proDosOrder)
    {
        if (!proDosOrder && _totalBlocks != FloppyBlocks)
        {
            throw new ArgumentException("Only a 140K floppy's volume has a DOS order.", nameof(proDosOrder));
        }

        byte[][] blocks = new byte[_totalBlocks][];
        for (int block = 0; block < _totalBlocks; block++) { blocks[block] = new byte[BlockSize]; }

        _boot.AsSpan(0, BlockSize).CopyTo(blocks[0]);
        _boot.AsSpan(BlockSize).CopyTo(blocks[1]);

        // The directory's blocks link to each other, back and forward.
        for (int block = Directory; block < Bitmap; block++)
        {
            Word(blocks[block], 0, block == Directory ? 0 : block - 1);
            Word(blocks[block], 2, block == Bitmap - 1 ? 0 : block + 1);
        }

        byte[] header = blocks[Directory];
        WriteName(header, 4, 0xF, _name);
        header[4 + 0x1E] = 0xC3;
        header[4 + 0x1F] = EntryLength;
        header[4 + 0x20] = EntriesPerBlock;
        Word(header, 4 + 0x21, _files.Count);
        Word(header, 4 + 0x23, Bitmap);
        Word(header, 4 + 0x25, _totalBlocks);

        int next = Bitmap + BitmapBlocks;
        for (int index = 0; index < _files.Count; index++)
        {
            (string name, int fileType, int auxType, byte[] data) = _files[index];
            int dataBlocks = Math.Max(1, (data.Length + BlockSize - 1) / BlockSize);
            int storage = Storage(data.Length);
            int key = next++;
            if (storage == 1)
            {
                Copy(data, 0, blocks[key]);
            }
            else if (storage == 2)
            {
                Index(data, key, 0, dataBlocks);
            }
            else
            {
                for (int sapling = 0; sapling * IndexEntries < dataBlocks; sapling++)
                {
                    int indexBlock = next++;
                    Point(blocks[key], sapling, indexBlock);
                    Index(data, indexBlock, sapling * IndexEntries, Math.Min(IndexEntries, dataBlocks - (sapling * IndexEntries)));
                }
            }

            // The header entry is the first of the first block's thirteen.
            int slot = index + 1;
            byte[] directory = blocks[Directory + (slot / EntriesPerBlock)];
            int entry = 4 + ((slot % EntriesPerBlock) * EntryLength);
            WriteName(directory, entry, storage, name);
            directory[entry + 0x10] = (byte)fileType;
            Word(directory, entry + 0x11, key);
            Word(directory, entry + 0x13, Blocks(data.Length));
            Word(directory, entry + 0x15, data.Length);
            directory[entry + 0x17] = (byte)(data.Length >> 16);
            directory[entry + 0x1E] = 0xE3;
            Word(directory, entry + 0x1F, auxType);
            Word(directory, entry + 0x25, Directory);
        }

        // The bitmap: a 1 for each free block.
        for (int block = next; block < _totalBlocks; block++)
        {
            blocks[Bitmap + (block / BitsPerBlock)][block % BitsPerBlock / 8] |= (byte)(0x80 >> (block % 8));
        }

        byte[] image = new byte[_totalBlocks * BlockSize];
        for (int block = 0; block < _totalBlocks; block++)
        {
            if (_totalBlocks == FloppyBlocks) { DiskBlocks.Write(image, proDosOrder, block, blocks[block]); }
            else { blocks[block].CopyTo(image, block * BlockSize); }
        }

        return image;

        // An index block naming the data blocks from one of the file's, each taking the next free block.
        void Index(byte[] data, int indexBlock, int first, int count)
        {
            for (int part = 0; part < count; part++)
            {
                int block = next++;
                Point(blocks[indexBlock], part, block);
                Copy(data, first + part, blocks[block]);
            }
        }
    }

    // Names a block in an index block: its low byte in the first half, its high byte in the second.
    private static void Point(byte[] index, int entry, int block)
    {
        index[entry] = (byte)block;
        index[IndexEntries + entry] = (byte)(block >> 8);
    }

    // A file's storage type: a seedling of a block, a sapling of up to an index block's 256, or a tree.
    private static int Storage(int length) => length <= BlockSize ? 1 : length <= IndexEntries * BlockSize ? 2 : 3;

    // The blocks a file takes: its data, an index block for each 256 of them when it has more than one, and a master
    // index block when it has more than 256.
    private static int Blocks(int length)
    {
        int data = Math.Max(1, (length + BlockSize - 1) / BlockSize);
        return Storage(length) switch
        {
            1 => 1,
            2 => data + 1,
            _ => data + ((data + IndexEntries - 1) / IndexEntries) + 1
        };
    }

    private static void Copy(byte[] data, int part, byte[] block)
    {
        int start = part * BlockSize;
        if (start < data.Length) { data.AsSpan(start, Math.Min(BlockSize, data.Length - start)).CopyTo(block); }
    }

    private static void Word(byte[] block, int offset, int value)
    {
        block[offset] = (byte)value;
        block[offset + 1] = (byte)(value >> 8);
    }

    private static void WriteName(byte[] block, int offset, int storage, string name)
    {
        block[offset] = (byte)((storage << 4) | name.Length);
        Encoding.ASCII.GetBytes(name, block.AsSpan(offset + 1));
    }

    // A SOS name, in capitals.
    private static string Name(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        string upper = name.ToUpperInvariant();
        return upper.Length is >= 1 and <= 15 && upper[0] is >= 'A' and <= 'Z' && upper.All(c => c is (>= 'A' and <= 'Z') or (>= '0' and <= '9') or '.')
            ? upper
            : throw new ArgumentException($"\"{name}\" is not a SOS name: 1-15 letters, digits and periods, starting with a letter.", nameof(name));
    }
}