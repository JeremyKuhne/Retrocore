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
///   What the manual leaves open is as the drives' own disks show it, or as written here: a new file takes the first
///   empty control block; a sector for a file is the lowest one free; a TPDD disk's sector, once a file's, has logical
///   sector size code 0, as pdd.sh's dumps of disks real drives wrote show; and a TPDD-2 sector keeps the first byte
///   of its ID section. A file whose chain ends before its size reads to the chain's end.
///  </para>
/// </remarks>
public sealed class TpddDirectory : TpddVolume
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
    public override bool IsWriteProtected => _disk.IsWriteProtected;

    private bool IsTpdd2 => _disk.Model == TpddModel.Tpdd2;

    // The sectors that hold directories, which files never use.
    private int DirectorySectors => IsTpdd2 ? 2 : 1;

    /// <inheritdoc/>
    public override IReadOnlyList<TpddEntry> List(int bank)
    {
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
    public override int FreeSectors(int bank)
    {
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
        data = [];
        if (FindEntry(bank, name) is not int index) { return TpddError.FileNotFound; }
        ReadOnlySpan<byte> entry = Entry(bank, index);
        int size = Size(entry);
        data = new byte[size];
        int read = 0;
        int sector = entry[HeadOffset];
        for (int step = 0; read < size && step < _disk.SectorCount; step++)
        {
            if (sector < DirectorySectors || sector >= _disk.SectorCount) { break; }
            int count = Math.Min(TpddDisk.SectorSize, size - read);
            _disk.Data(sector)[..count].CopyTo(data.AsSpan(read));
            read += count;
            sector = Next(sector);
        }

        if (read < size) { data = data[..read]; }
        return TpddError.None;
    }

    /// <inheritdoc/>
    public override byte Create(int bank, ReadOnlySpan<byte> name, byte attribute)
    {
        EndWrite();
        if (_disk.IsWriteProtected) { return TpddError.WriteProtected; }
        if (FindEntry(bank, name) is not null) { return TpddError.OpenFormatMismatch; }
        int index = -1;
        for (int i = 0; i < DirectorySize; i++)
        {
            if (Entry(bank, i)[0] == 0) { index = i; break; }
        }

        if (index < 0) { return TpddError.DirectoryFull; }
        byte[] entry = new byte[EntrySize];
        name[..Math.Min(name.Length, TpddEntry.NameSize)].CopyTo(entry);
        entry[AttributeOffset] = attribute;
        _disk.WriteData(bank, index * EntrySize, entry);
        _writeDirectory = bank;
        _writeEntry = index;
        return TpddError.None;
    }

    /// <inheritdoc/>
    public override byte BeginAppend(int bank, ReadOnlySpan<byte> name)
    {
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

        // The room left in the last sector, and the sectors still needed: all checked before anything is written.
        int tail = entry[TailOffset];
        int room = size == 0 ? 0 : ((TpddDisk.SectorSize - (size % TpddDisk.SectorSize)) % TpddDisk.SectorSize);
        int needed = Math.Max(0, data.Length - room);
        needed = (needed + TpddDisk.SectorSize - 1) / TpddDisk.SectorSize;
        if (needed > FreeSectors(_writeDirectory)) { return TpddError.DiskFull; }

        int head = entry[HeadOffset];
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
        EndWrite();
        if (FindEntry(bank, name) is not int index) { return TpddError.FileNotFound; }
        if (_disk.IsWriteProtected) { return TpddError.WriteProtected; }
        ReadOnlySpan<byte> entry = Entry(bank, index);
        int sectors = (Size(entry) + TpddDisk.SectorSize - 1) / TpddDisk.SectorSize;
        int sector = entry[HeadOffset];
        for (int i = 0; i < sectors && sector >= DirectorySectors && sector < _disk.SectorCount; i++)
        {
            int next = Next(sector);
            Release(sector);
            sector = next;
        }

        _disk.WriteData(bank, index * EntrySize, new byte[EntrySize]);
        return TpddError.None;
    }

    /// <inheritdoc/>
    public override byte Rename(int bank, ReadOnlySpan<byte> name, ReadOnlySpan<byte> newName, byte attribute)
    {
        EndWrite();
        if (FindEntry(bank, name) is not int index) { return TpddError.FileNotFound; }
        if (_disk.IsWriteProtected) { return TpddError.WriteProtected; }
        if (FindEntry(bank, newName) is int other && other != index) { return TpddError.FileExists; }
        byte[] update = new byte[TpddEntry.NameSize + 1];
        newName[..Math.Min(newName.Length, TpddEntry.NameSize)].CopyTo(update);
        update[AttributeOffset] = attribute;
        _disk.WriteData(bank, index * EntrySize, update);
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
        int sector = DirectorySectors;
        while (IsUsed(sector))
        {
            // Append counts the free sectors before it takes any.
            sector++;
            Debug.Assert(sector < _disk.SectorCount);
        }

        SetUsed(sector, used: true);
        SetNext(sector, EndOfChain);
        if (!IsTpdd2) { _disk.WriteExtra(sector, 0); }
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
        byte count = (byte)(map[20] + (used ? 1 : -1));
        for (int directory = 0; directory < DirectorySectors; directory++)
        {
            _disk.WriteData(directory, SpaceMapOffset + index, [bits]);
            _disk.WriteData(directory, UsedCountOffset, [count]);
        }
    }
}
