// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Tpdd;

// The changes that a file manager makes. Unlike the drive's, they take a file by its place in the directory, since a
// damaged one can have two with one name, and go by what every file has, not only by the table of what is in use.
public sealed partial class TpddDirectory
{
    // Sectors that files have, which are not given to another though the table says that they are free.
    private HashSet<int> _kept = [];

    /// <summary>
    ///  Gets whether the disk was formatted for files: its directories' own sectors are in use, or, when the table is
    ///  damaged there, it has files that are not empty, and each has all of its sectors.
    /// </summary>
    internal bool IsFormatted
    {
        get
        {
            bool isMarked = true;
            bool hasFiles = false;
            for (int bank = 0; bank < Banks; bank++)
            {
                isMarked &= IsUsed(bank);
                hasFiles |= List(bank).Any(file => file.Size != 0);
            }

            return isMarked || (hasFiles && HasEveryFile(exactly: false));
        }
    }

    /// <summary>
    ///  Gets how many sectors a new file can have: those that the table says are free and no file has.
    /// </summary>
    /// <returns>How many.</returns>
    internal int Room()
    {
        HashSet<int> kept = Kept(-1, -1);
        int room = 0;
        for (int sector = DirectorySectors; sector < _disk.SectorCount; sector++)
        {
            if (!IsUsed(sector) && !kept.Contains(sector)) { room++; }
        }

        return room;
    }

    /// <summary>
    ///  Gets the sectors of each of a bank's files, in the order of <see cref="List"/>.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <returns>Each file's sectors, in its order, fewer than it needs when they end early.</returns>
    internal IReadOnlyList<IReadOnlyList<int>> SectorsOfFiles(int bank) => [.. Blocks(bank).Select(block => Sectors(block))];

    /// <summary>
    ///  Gets whether the table says that a sector is in use.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether it does.</returns>
    internal bool SaysUsed(int sector) => IsUsed(sector);

    /// <summary>
    ///  Says in the table whether sectors are in use.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <param name="used">Whether they are.</param>
    internal void Mark(IReadOnlyList<int> sectors, bool used)
    {
        foreach (int sector in sectors) { SetUsed(sector, used); }
        WriteTables();
    }

    /// <summary>
    ///  Gets whether every file of every bank has all of its sectors.
    /// </summary>
    /// <param name="exactly">Whether each must also end at the sector that its control block says is its last.</param>
    /// <param name="exceptBank">The bank of a file to leave out, or -1.</param>
    /// <param name="exceptPosition">That file's place in the list.</param>
    /// <returns>Whether they do.</returns>
    internal bool HasEveryFile(bool exactly, int exceptBank = -1, int exceptPosition = -1)
    {
        for (int bank = 0; bank < Banks; bank++)
        {
            List<byte[]> blocks = Blocks(bank);
            for (int position = 0; position < blocks.Count; position++)
            {
                if (bank == exceptBank && position == exceptPosition) { continue; }
                byte[] block = blocks[position];
                int size = Size(block);
                List<int> sectors = Sectors(block);

                // An empty file has no last sector, and one that names a sector has lost its size.
                int last = sectors.Count == 0 ? 0 : sectors[^1];
                if (sectors.Count * TpddDisk.SectorSize < size || (exactly && last != block[TailOffset]))
                {
                    return false;
                }
            }
        }

        return true;
    }

    /// <summary>
    ///  Writes a file, or a new one in the place of another.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <param name="position">
    ///  The place in the list of the file to replace, which keeps its name and attribute, or -1.
    /// </param>
    /// <param name="name">A new file's name.</param>
    /// <param name="contents">The contents.</param>
    /// <exception cref="InvalidDataException">Another file's sectors cannot all be found.</exception>
    /// <exception cref="IOException">The directory or the disk has no room for it.</exception>
    internal void WriteFile(int bank, int position, string name, ReadOnlySpan<byte> contents)
    {
        if (!HasEveryFile(exactly: false, bank, position))
        {
            throw new InvalidDataException("Not every file can be followed, so what is free is not known.");
        }

        byte[] block = new byte[EntrySize];
        if (position >= 0)
        {
            Blocks(bank)[position].AsSpan(0, AttributeOffset + 1).CopyTo(block);
            DeleteFile(bank, position);
        }
        else
        {
            TpddNames.FromText(name).CopyTo(block, 0);

            // What the Model 100's DOSes give every file.
            block[AttributeOffset] = (byte)'F';
        }

        List<byte[]> blocks = Blocks(bank);
        if (blocks.Count >= DirectorySize)
        {
            throw new IOException($"The directory is full. It has {DirectorySize} files.");
        }

        _kept = Kept(-1, -1);
        int free = Room();
        int needed = (contents.Length + TpddDisk.SectorSize - 1) / TpddDisk.SectorSize;
        if (needed > free)
        {
            throw new IOException($"The disk has no room for the file, which needs {needed} sectors. {free} are free.");
        }

        BinaryPrimitives.WriteUInt16BigEndian(block.AsSpan(SizeOffset), (ushort)contents.Length);
        for (int index = 0; index < needed; index++)
        {
            int sector = Allocate();
            if (index == 0)
            {
                block[HeadOffset] = (byte)sector;
            }
            else
            {
                SetNext(block[TailOffset], sector);
            }

            block[TailOffset] = (byte)sector;
            int offset = index * TpddDisk.SectorSize;
            _disk.WriteData(sector, 0, contents.Slice(offset, Math.Min(TpddDisk.SectorSize, contents.Length - offset)));
        }

        Insert(blocks, block);
        WriteBlocks(bank, blocks);
        WriteTables();
    }

    /// <summary>
    ///  Deletes a file, and frees the sectors that no other has.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <param name="position">The file's place in the list.</param>
    internal void DeleteFile(int bank, int position)
    {
        List<byte[]> blocks = Blocks(bank);
        HashSet<int> others = Kept(bank, position);
        foreach (int sector in Sectors(blocks[position]))
        {
            if (!others.Contains(sector)) { Release(sector); }
        }

        blocks.RemoveAt(position);
        WriteBlocks(bank, blocks);
        WriteTables();
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <param name="position">The file's place in the list.</param>
    /// <param name="name">Its new name.</param>
    internal void RenameFile(int bank, int position, string name)
    {
        List<byte[]> blocks = Blocks(bank);
        byte[] block = blocks[position];
        blocks.RemoveAt(position);
        TpddNames.FromText(name).CopyTo(block, 0);
        Insert(blocks, block);
        WriteBlocks(bank, blocks);
        WriteTables();
    }

    // Writes the table that the first directory has to each, with the directories' own sectors in use and the count right,
    // as a damaged one can have neither.
    private void WriteTables()
    {
        byte[] table = _disk.Data(0).Slice(SpaceMapOffset, UsedCountOffset - SpaceMapOffset + 1).ToArray();
        byte used = 0;
        for (int sector = 0; sector < _disk.SectorCount; sector++)
        {
            (int index, byte mask) = Bit(sector);
            if (sector < DirectorySectors)
            {
                table[index] |= mask;
            }
            else if ((table[index] & mask) != 0)
            {
                used++;
            }
        }

        table[^1] = used;
        for (int directory = 0; directory < DirectorySectors; directory++)
        {
            _disk.WriteData(directory, SpaceMapOffset, table);
        }
    }

    // The sectors of every file but one, in every bank.
    private HashSet<int> Kept(int exceptBank, int exceptPosition)
    {
        HashSet<int> sectors = [];
        for (int bank = 0; bank < Banks; bank++)
        {
            IReadOnlyList<IReadOnlyList<int>> files = SectorsOfFiles(bank);
            for (int position = 0; position < files.Count; position++)
            {
                if (bank != exceptBank || position != exceptPosition)
                {
                    sectors.UnionWith(files[position]);
                }
            }
        }

        return sectors;
    }
}
