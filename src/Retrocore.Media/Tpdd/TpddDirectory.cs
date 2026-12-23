// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Tpdd;

/// <summary>
///  The files on a <see cref="TpddDisk"/>, as the drive keeps them in operation mode.
/// </summary>
/// <remarks>
///  <para>
///   Tandy's <i>Portable Disk Drive Software Manual</i> (26-3808S, chapter 1): a directory is a sector's 40 file
///   control blocks of 31 bytes (the name, 24 bytes; the attribute; the size, two bytes, high first; two reserved;
///   and the file's first and last sectors) and then the 21-byte space management table at offset 1,240. Each file's
///   sectors are a chain: each sector's ID section names the file's next sector, and <c>$FF</c> ends it (the
///   manual's figure 1-9). A TPDD disk's directory is sector 0, its table two bits a sector (the first set for a sector
///   in use, the second reserved), and the chain is the ID section's first byte. A TPDD-2 disk has a directory for
///   each bank, bank 0's in sector 0 and bank 1's in sector 1, both with the same table, a bit a sector for all 160;
///   the chain is the ID section's second byte. The table's last byte counts the sectors files use; the directories'
///   own are not counted. The disks Tandy and Traveling Software shipped (TS-DOS's, and Disk Power's) bear this out.
///  </para>
///  <para>
///   The directory is kept sorted by name and attribute, with no empty blocks between files, as the TPDD's firmware
///   keeps it (its search for a name stops at the first block past it) and the shipped disks have it: a new or
///   renamed file's block goes in its place, and a deleted file's is closed up.
///  </para>
///  <para>
///   What the manual leaves open is as the drives' own disks show it, or as written here: a new file's name is padded
///   to 24 bytes with spaces; a sector for a file is the lowest one free; a TPDD disk's sector, once a file's, has
///   logical sector size code 0, as pdd.sh's dumps of disks real drives wrote show; and a TPDD-2 sector a file takes
///   has bit 7 of its ID section's first byte set, as the sectors the shipped TPDD-2 disks' files were written to
///   through the operation mode have (their boot files, written by sector, keep <c>$16</c>) (a fresh format's
///   <c>$16</c> becomes <c>$96</c>). A file whose chain ends before its size, as the utility disks' system files,
///   written by sector, do, goes on through the sectors after the chain's last toward the block's last sector, stopping
///   at one not in use or on another file's chain, which is how those files lie; a real drive may stop at the chain's
///   end. A control block is appended to only if its sectors hold its size, start and end at its first and last
///   sectors, are in use and are on no other file's chain; otherwise it is refused with a sector number error rather
///   than written through.
///  </para>
/// </remarks>
public sealed partial class TpddDirectory : TpddVolume
{
    /// <summary>
    ///  The offset of the space management table in a directory's sector.
    /// </summary>
    public const int SpaceMapOffset = 1240;

    /// <summary>
    ///  The bytes of a file control block.
    /// </summary>
    public const int EntrySize = 31;

    // The table's count of sectors in use, after its 20 bytes of bits.
    private const int UsedCountOffset = SpaceMapOffset + 20;
    private const int AttributeOffset = 24;
    private const int SizeOffset = 25;
    private const int HeadOffset = 29;
    private const int TailOffset = 30;
    private const byte EndOfChain = 0xFF;

    private readonly TpddDisk _disk;

    // The file being written: its directory's sector and control block.
    private int _writeDirectory = -1;
    private int _writeEntry = -1;

    /// <summary>
    ///  Reads the files on a disk.
    /// </summary>
    /// <param name="disk">The disk.</param>
    public TpddDirectory(TpddDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        _disk = disk;
    }

    /// <summary>
    ///  Gets the disk.
    /// </summary>
    public TpddDisk Disk => _disk;

    /// <inheritdoc/>
    public override TpddModel Model => _disk.Model;

    /// <inheritdoc/>
    public override int Banks => _disk.Model == TpddModel.Tpdd2 ? 2 : 1;

    /// <inheritdoc/>
    public override bool IsWriteProtected
    {
        get => _disk.IsWriteProtected;
        set => _disk.IsWriteProtected = value;
    }

    private bool IsTpdd2 => _disk.Model == TpddModel.Tpdd2;

    // The sectors that hold directories, which files never use.
    private int DirectorySectors => IsTpdd2 ? 2 : 1;

    /// <inheritdoc/>
    public override IReadOnlyList<TpddEntry> List(int bank)
    {
        CheckBank(bank);
        List<TpddEntry> entries = [];
        ReadOnlySpan<byte> directory = _disk.Data(bank);
        for (int index = 0; index < DirectorySize; index++)
        {
            ReadOnlySpan<byte> entry = directory.Slice(index * EntrySize, EntrySize);
            if (entry[0] == 0) { continue; }
            entries.Add(new(entry[..TpddEntry.NameSize].ToArray(), entry[AttributeOffset], Size(entry)));
        }

        return entries;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A TPDD-2 disk's banks share its sectors, so both report the disk's free sectors.
    ///  </para>
    /// </remarks>
    public override int FreeSectors(int bank)
    {
        CheckBank(bank);
        int free = 0;
        for (int sector = DirectorySectors; sector < _disk.SectorCount; sector++)
        {
            if (!IsUsed(sector)) { free++; }
        }

        return free;
    }

    /// <inheritdoc/>
    public override byte Read(int bank, ReadOnlySpan<byte> name, out byte[] data)
    {
        CheckBank(bank);
        data = [];
        if (FindEntry(bank, name) is not int index) { return TpddError.FileNotFound; }
        data = Contents(Entry(bank, index));
        return TpddError.None;
    }

    /// <summary>
    ///  Reads every file of a bank, those that share a name included.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <returns>Each file's entry and contents, which are short when its sectors end early.</returns>
    internal IReadOnlyList<(TpddEntry Entry, byte[] Contents)> Files(int bank)
    {
        IReadOnlyList<TpddEntry> entries = List(bank);
        List<byte[]> blocks = Blocks(bank);
        return [.. entries.Zip(blocks, (entry, block) => (entry, Contents(block)))];
    }

    private byte[] Contents(ReadOnlySpan<byte> entry)
    {
        int size = Size(entry);
        List<int> sectors = Sectors(entry);
        byte[] data = new byte[Math.Min(size, sectors.Count * TpddDisk.SectorSize)];
        for (int i = 0; i < sectors.Count; i++)
        {
            int offset = i * TpddDisk.SectorSize;
            int count = Math.Min(TpddDisk.SectorSize, data.Length - offset);
            _disk.Data(sectors[i])[..count].CopyTo(data.AsSpan(offset));
        }

        return data;
    }

    /// <inheritdoc/>
    public override byte Create(int bank, ReadOnlySpan<byte> name, byte attribute)
    {
        CheckBank(bank);
        EndWrite();
        if (!IsName(name)) { return TpddError.Parameter; }
        if (_disk.IsWriteProtected) { return TpddError.WriteProtected; }
        if (FindEntry(bank, name) is not null) { return TpddError.FileExists; }
        List<byte[]> entries = Blocks(bank);
        if (entries.Count >= DirectorySize) { return TpddError.DirectoryFull; }
        byte[] entry = new byte[EntrySize];
        Padded(name).CopyTo(entry, 0);
        entry[AttributeOffset] = attribute;
        _writeEntry = Insert(entries, entry);
        WriteBlocks(bank, entries);
        _writeDirectory = bank;
        return TpddError.None;
    }

    /// <inheritdoc/>
    public override byte BeginAppend(int bank, ReadOnlySpan<byte> name)
    {
        CheckBank(bank);
        EndWrite();
        if (FindEntry(bank, name) is not int index) { return TpddError.FileNotFound; }
        if (_disk.IsWriteProtected) { return TpddError.WriteProtected; }
        _writeDirectory = bank;
        _writeEntry = index;
        return TpddError.None;
    }

    /// <inheritdoc/>
    public override byte Append(ReadOnlySpan<byte> data)
    {
        if (_writeEntry < 0) { return TpddError.OpenFormatMismatch; }
        if (_disk.IsWriteProtected) { return TpddError.WriteProtected; }
        ReadOnlySpan<byte> entry = Entry(_writeDirectory, _writeEntry);
        int size = Size(entry);
        if (size + data.Length > TpddEntry.MaxSize) { return TpddError.FileTooLong; }

        // A file with data ends in a sector of the disk's files that is in use; a block that says otherwise is not
        // written through.
        int tail = entry[TailOffset];
        int head = entry[HeadOffset];
        if (size > 0 && !OwnsItsSectors(entry))
        {
            return TpddError.SectorNumber;
        }

        // The room left in the last sector, and the sectors still needed: all checked before anything is written.
        int room = size == 0 ? 0 : ((TpddDisk.SectorSize - (size % TpddDisk.SectorSize)) % TpddDisk.SectorSize);
        int needed = Math.Max(0, data.Length - room);
        needed = (needed + TpddDisk.SectorSize - 1) / TpddDisk.SectorSize;
        if (needed > FreeSectors(_writeDirectory)) { return TpddError.DiskFull; }

        int offset = size % TpddDisk.SectorSize;
        while (!data.IsEmpty)
        {
            if (size == 0 || offset == 0)
            {
                int sector = Allocate();
                if (size == 0) { head = sector; } else { SetNext(tail, sector); }
                tail = sector;
                offset = 0;
            }

            int count = Math.Min(TpddDisk.SectorSize - offset, data.Length);
            _disk.WriteData(tail, offset, data[..count]);
            data = data[count..];
            size += count;
            offset = (offset + count) % TpddDisk.SectorSize;
        }

        byte[] update = new byte[EntrySize - SizeOffset];
        BinaryPrimitives.WriteUInt16BigEndian(update, (ushort)size);
        update[HeadOffset - SizeOffset] = (byte)head;
        update[TailOffset - SizeOffset] = (byte)tail;
        _disk.WriteData(_writeDirectory, (_writeEntry * EntrySize) + SizeOffset, update);
        return TpddError.None;
    }

    /// <inheritdoc/>
    public override void EndWrite()
    {
        _writeDirectory = -1;
        _writeEntry = -1;
    }

    /// <inheritdoc/>
    public override byte Delete(int bank, ReadOnlySpan<byte> name)
    {
        CheckBank(bank);
        EndWrite();
        if (FindEntry(bank, name) is not int index) { return TpddError.FileNotFound; }
        if (_disk.IsWriteProtected) { return TpddError.WriteProtected; }
        foreach (int sector in Sectors(Entry(bank, index))) { Release(sector); }
        List<byte[]> entries = Blocks(bank);
        entries.RemoveAt(Position(bank, index));
        WriteBlocks(bank, entries);
        return TpddError.None;
    }

    /// <inheritdoc/>
    public override byte Rename(int bank, ReadOnlySpan<byte> name, ReadOnlySpan<byte> newName, byte attribute)
    {
        CheckBank(bank);
        EndWrite();
        if (!IsName(newName)) { return TpddError.Parameter; }
        if (FindEntry(bank, name) is not int index) { return TpddError.FileNotFound; }
        if (_disk.IsWriteProtected) { return TpddError.WriteProtected; }
        if (FindEntry(bank, newName) is int other && other != index) { return TpddError.FileExists; }
        List<byte[]> entries = Blocks(bank);
        int position = Position(bank, index);
        byte[] entry = entries[position];
        entries.RemoveAt(position);
        Padded(newName).CopyTo(entry, 0);
        entry[AttributeOffset] = attribute;
        Insert(entries, entry);
        WriteBlocks(bank, entries);
        return TpddError.None;
    }

    /// <inheritdoc/>
    public override byte Format()
    {
        EndWrite();
        if (_disk.IsWriteProtected) { return TpddError.WriteProtected; }
        _disk.FormatForFiles();
        return TpddError.None;
    }

    // The directory's blocks in use, in order.
    private List<byte[]> Blocks(int bank)
    {
        List<byte[]> entries = [];
        for (int index = 0; index < DirectorySize; index++)
        {
            ReadOnlySpan<byte> entry = Entry(bank, index);
            if (entry[0] != 0) { entries.Add(entry.ToArray()); }
        }

        return entries;
    }

    // Where a block is among those in use.
    private int Position(int bank, int index)
    {
        int position = 0;
        for (int i = 0; i < index; i++)
        {
            if (Entry(bank, i)[0] != 0) { position++; }
        }

        return position;
    }

    // Puts a block in its place by its name and attribute, as the drives keep their directories.
    private static int Insert(List<byte[]> entries, byte[] entry)
    {
        int position = 0;
        while (position < entries.Count && Key(entries[position]).SequenceCompareTo(Key(entry)) <= 0) { position++; }
        entries.Insert(position, entry);
        return position;
    }

    private static ReadOnlySpan<byte> Key(byte[] entry) => entry.AsSpan(0, TpddEntry.NameSize + 1);

    // Writes the blocks packed from the directory's start, the rest empty.
    private void WriteBlocks(int bank, List<byte[]> entries)
    {
        byte[] directory = new byte[DirectorySize * EntrySize];
        for (int i = 0; i < entries.Count; i++) { entries[i].CopyTo(directory, i * EntrySize); }
        _disk.WriteData(bank, 0, directory);
    }

    // A name a control block can hold: its first byte not zero, which marks an empty block, and not blank.
    private static bool IsName(ReadOnlySpan<byte> name) => !name.IsEmpty && name[0] != 0 && !TpddNames.Trim(name).IsEmpty;

    // A name as 24 bytes, padded with spaces as the DOSes pad theirs.
    private static byte[] Padded(ReadOnlySpan<byte> name)
    {
        byte[] padded = new byte[TpddEntry.NameSize];
        padded.AsSpan().Fill((byte)' ');
        name[..Math.Min(name.Length, TpddEntry.NameSize)].CopyTo(padded);
        return padded;
    }

    private bool IsFileSector(int sector) => sector >= DirectorySectors && sector < _disk.SectorCount;

    // A file's sectors, as many as its size needs: by its chain, then, where the chain ends first, the sectors after
    // the chain's last toward the block's last sector, stopping at one not in use or on another file's chain. Fewer
    // when neither reaches.
    private List<int> Sectors(ReadOnlySpan<byte> entry)
    {
        int needed = (Size(entry) + TpddDisk.SectorSize - 1) / TpddDisk.SectorSize;
        int tail = entry[TailOffset];
        List<int> sectors = [];
        int sector = entry[HeadOffset];
        while (sectors.Count < needed && IsFileSector(sector) && !sectors.Contains(sector))
        {
            sectors.Add(sector);
            sector = Next(sector);
        }

        if (sectors.Count == 0 || sectors.Count == needed) { return sectors; }

        HashSet<int> others = OtherChains(entry);
        for (int next = sectors[^1] + 1; sectors.Count < needed && next <= tail && IsFileSector(next); next++)
        {
            if (!IsUsed(next) || others.Contains(next)) { break; }
            sectors.Add(next);
        }

        return sectors;
    }

    // Whether a block's sectors hold its size, start and end at its first and last sectors, are all in use, and are on
    // no other file's chain.
    private bool OwnsItsSectors(ReadOnlySpan<byte> entry)
    {
        List<int> sectors = Sectors(entry);
        if (sectors.Count * TpddDisk.SectorSize < Size(entry)
            || sectors[0] != entry[HeadOffset]
            || sectors[^1] != entry[TailOffset])
        {
            return false;
        }

        HashSet<int> others = OtherChains(entry);
        return sectors.All(sector => IsUsed(sector) && !others.Contains(sector));
    }

    // The sectors on the chains of every file but one, in every directory.
    private HashSet<int> OtherChains(ReadOnlySpan<byte> entry)
    {
        HashSet<int> sectors = [];
        for (int directory = 0; directory < DirectorySectors; directory++)
        {
            for (int index = 0; index < DirectorySize; index++)
            {
                ReadOnlySpan<byte> other = Entry(directory, index);
                if (other[0] == 0 || other.SequenceEqual(entry)) { continue; }

                // The whole chain, however far it runs past the block's size.
                for (int sector = other[HeadOffset]; IsFileSector(sector) && sectors.Add(sector); sector = Next(sector))
                {
                }
            }
        }

        return sectors;
    }

    private static int Size(ReadOnlySpan<byte> entry) => BinaryPrimitives.ReadUInt16BigEndian(entry[SizeOffset..]);

    private ReadOnlySpan<byte> Entry(int bank, int index) => _disk.Data(bank).Slice(index * EntrySize, EntrySize);

    private int? FindEntry(int bank, ReadOnlySpan<byte> name)
    {
        for (int index = 0; index < DirectorySize; index++)
        {
            ReadOnlySpan<byte> entry = Entry(bank, index);
            if (entry[0] != 0 && TpddNames.Same(entry[..TpddEntry.NameSize], name)) { return index; }
        }

        return null;
    }

    // The ID section's byte that names the next sector.
    private int ChainOffset => IsTpdd2 ? 1 : 0;

    private int Next(int sector) => _disk.Id(sector)[ChainOffset];

    private void SetNext(int sector, int next) => _disk.WriteId(sector, ChainOffset, [(byte)next]);

    // A sector's bit in the table: two bits a sector on a TPDD disk, the first of them its own; one on a TPDD-2 disk.
    private (int Byte, byte Mask) Bit(int sector) => IsTpdd2
        ? (sector / 8, (byte)(0x80 >> (sector % 8)))
        : (sector / 4, (byte)(0x80 >> (2 * (sector % 4))));

    private bool IsUsed(int sector)
    {
        (int index, byte mask) = Bit(sector);
        return (_disk.Data(0)[SpaceMapOffset + index] & mask) != 0;
    }

    private int Allocate()
    {
        // Append counts the free sectors before it takes any.
        int sector = DirectorySectors;
        while (sector < _disk.SectorCount && (IsUsed(sector) || _kept.Contains(sector)))
        {
            sector++;
        }

        if (sector >= _disk.SectorCount) { throw new InvalidOperationException("The disk has no free sector."); }
        SetUsed(sector, used: true);
        SetNext(sector, EndOfChain);
        if (IsTpdd2)
        {
            _disk.WriteId(sector, 0, [(byte)(_disk.Id(sector)[0] | 0x80)]);
        }
        else
        {
            _disk.WriteExtra(sector, 0);
        }

        _disk.WriteData(sector, 0, new byte[TpddDisk.SectorSize]);
        return sector;
    }

    private void Release(int sector)
    {
        if (IsUsed(sector)) { SetUsed(sector, used: false); }
    }

    // Sets a sector's bit and the count of sectors in use, in each directory's copy of the table.
    private void SetUsed(int sector, bool used)
    {
        (int index, byte mask) = Bit(sector);
        ReadOnlySpan<byte> map = _disk.Data(0).Slice(SpaceMapOffset, 21);
        byte bits = (byte)(used ? map[index] | mask : map[index] & ~mask);
        byte count = (byte)Math.Clamp(map[20] + (used ? 1 : -1), 0, 0xFF);
        for (int directory = 0; directory < DirectorySectors; directory++)
        {
            _disk.WriteData(directory, SpaceMapOffset + index, [bits]);
            _disk.WriteData(directory, UsedCountOffset, [count]);
        }
    }
}
