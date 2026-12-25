// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Partitions;

/// <summary>
///  Apple's partition map, of the Macintosh's SCSI disks and the Apple II's.
/// </summary>
/// <remarks>
///  <para>
///   Block 0 has the drivers' places, and its signature is <c>ER</c>. The map is from block 1, in one of two forms, as
///   <em>Inside Macintosh</em>, Volume V, "Disk Partitioning", has them: a block for each partition, or, in the older
///   form of Volume IV, all in one, 12 bytes each to one of zeros. The map is a partition too, and so is the free space,
///   so an edit writes the entries of the free space anew, after the others.
///  </para>
///  <para>
///   Types are compared without their case, spaces and underscores, as Apple's HD SC Partition for the Apple II names a
///   partition <c>Apple PRODOS</c>. Its entry for the free space starts past the disk's end, which is not damage.
///  </para>
///  <para>
///   What new entries have beside a place, a name and a type is what Apple HD SC Setup of System 6.0.8 gives them.
///  </para>
/// </remarks>
internal sealed class ApplePartitionTable : PartitionTable
{
    /// <summary>
    ///  The type of the disk's free space.
    /// </summary>
    private const string FreeType = "Apple_Free";

    private const string MapType = "Apple_partition_map";
    private const string MacintoshKind = "hfs";
    private const string ProDosKind = "prodos";
    private const string FlatKind = "mfs";
    private const ushort DriverMap = 0x4552;
    private const ushort EntryMark = 0x504D;
    private const ushort OldMark = 0x5453;
    private const int MostEntries = 1024;

    // Block 0's size of a block and count of them.
    private const int BlockSizeAt = 2;
    private const int BlockCountAt = 4;

    // An entry's fields: the count of entries, the partition's place, its name and type, and its data's length and status.
    private const int CountAt = 4;
    private const int StartAt = 8;
    private const int LengthAt = 12;
    private const int NameAt = 16;
    private const int TypeAt = 48;
    private const int TextLength = 32;
    private const int DataLengthAt = 84;
    private const int StatusAt = 88;
    private const int MapLength = 63;

    // How a driver starts: its bytes, their sum, the processor it is for, and its own settings.
    private const int BootSizeAt = 96;
    private const int BootSumAt = 116;
    private const int ProcessorAt = 120;
    private const int SettingsAt = 136;
    private const uint DriverStatus = 0x7F;
    private const int DriverLength = 32;

    // Block 0's list of drivers, each of which has a place, a length and a system.
    private const int DriverCountAt = 16;
    private const int DriversAt = 18;
    private const int DriverSize = 8;
    private const int MostDrivers = 60;
    private const ushort MacintoshSystem = 1;

    // A 140K disk's.
    private const int LeastProDosBlocks = 280;
    private const uint VolumeStatus = 0xB7;
    private const uint OtherStatus = 0x37;

    // Where a Macintosh volume's information has its System Folder's number, and what its start code begins with.
    private const int SystemFolder = 1024 + 92;
    private const ushort StartCode = 0x4C4B;

    private readonly bool _isOld;

    private ApplePartitionTable(int blocks, bool isOld)
        : base(blocks)
    {
        _isOld = isOld;
    }

    /// <inheritdoc/>
    internal override PartitionScheme Scheme => _isOld ? PartitionScheme.AppleOld : PartitionScheme.Apple;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Kinds { get; } = [MacintoshKind, ProDosKind];

    /// <inheritdoc/>
    internal override int LongestName => TextLength;

    /// <inheritdoc/>
    internal override int LongestType => TextLength;

    /// <inheritdoc/>
    internal override IEnumerable<BlockRun> Reserved => _isOld ? [new(0, 2)] : [new(0, 1)];

    /// <summary>
    ///  Reads a disk's map.
    /// </summary>
    /// <param name="disk">The disk's blocks.</param>
    /// <returns>The map, or null when the disk has none.</returns>
    internal static ApplePartitionTable? Read(ReadOnlySpan<byte> disk)
    {
        if (disk.Length < 2 * BlockSize || Word(disk, 0) != DriverMap) { return null; }
        ushort mark = Word(disk, BlockSize);
        if (mark is not (EntryMark or OldMark)) { return null; }
        ApplePartitionTable table = new(disk.Length / BlockSize, mark == OldMark);
        if (table._isOld) { table.ReadOld(disk.Slice(BlockSize, BlockSize)); } else { table.ReadEntries(disk); }
        return table;
    }

    /// <summary>
    ///  Makes the map of a disk with no partitions, and no driver.
    /// </summary>
    /// <param name="blocks">The disk's blocks.</param>
    /// <returns>The map.</returns>
    internal static ApplePartitionTable Create(int blocks)
    {
        ApplePartitionTable table = new(blocks, isOld: false);
        PartitionEntry map = new()
        {
            Name = "Apple",
            Type = MapType,
            Start = 1
        };

        BinaryPrimitives.WriteUInt32BigEndian(map.Sector.AsSpan(StatusAt), OtherStatus);
        table.SetLength(map, MapLength);
        table.Entries.Add(map);
        return table;
    }

    private void ReadEntries(ReadOnlySpan<byte> disk)
    {
        if (Word(disk, BlockSizeAt) != BlockSize)
        {
            OnlyRead = $"The disk's blocks have {Word(disk, BlockSizeAt)} bytes, and Retrocore changes only partitions of disks with {BlockSize}.";
        }

        uint said = Long(disk, BlockSize + CountAt);
        int most = (int)Math.Min(said, MostEntries);
        List<BlockRun> free = [];
        bool isFreeOutside = false;
        bool isAgreed = true;
        int found = 0;
        for (; found < most && (found + 2) * BlockSize <= disk.Length; found++)
        {
            ReadOnlySpan<byte> sector = disk.Slice((found + 1) * BlockSize, BlockSize);
            if (Word(sector, 0) != EntryMark) { break; }
            isAgreed &= Long(sector, CountAt) == said;
            PartitionEntry entry = new()
            {
                Number = found + 1,
                Name = Text(sector.Slice(NameAt, TextLength)),
                Type = Text(sector.Slice(TypeAt, TextLength)),
                Start = Long(sector, StartAt),
                Length = Long(sector, LengthAt),
                Sector = sector.ToArray()
            };

            if (Same(entry.Type, FreeType))
            {
                isFreeOutside |= entry.End > Blocks;
                if (entry.End <= Blocks) { free.Add(new((int)entry.Start, (int)entry.Length)); }
                continue;
            }

            Entries.Add(entry);
        }

        // An entry after one that is gone means that the one gone was lost, and not that there are fewer.
        bool isBroken = false;
        for (int block = found + 2; block <= most && (block + 1) * BlockSize <= disk.Length; block++)
        {
            isBroken |= Word(disk, block * BlockSize) == EntryMark;
        }

        if (isBroken)
        {
            Damage.Add($"The map's entry {found + 1} of {said} is lost.");
        }
        else if (found == said && IsAnother(disk, found + 1))
        {
            Damage.Add($"The map says that it has {said} entries, and it goes on after them.");
        }
        else if (found != said)
        {
            Mendable.Add($"The map says that it has {said} entries, and it has {found}.");
        }
        else if (!isAgreed)
        {
            Mendable.Add("The map's entries differ on how many there are.");
        }

        FindMisplaced();
        PartitionEntry? map = Entries.Find(entry => RoleOf(entry) == PartitionRole.Table);
        if (map is null)
        {
            OnlyRead ??= "The map has no entry for itself, so how much room it has isn't known.";
        }
        else if (map.Start != 1 || map.Length < found)
        {
            Damage.Add("The map's entry for itself does not have all of the map.");
        }

        long lost = Free().Sum(run => run.Length - free.Where(run.Overlaps).Sum(part => Math.Min(part.End, run.End) - Math.Max(part.Start, run.Start)));
        if (lost > 0 && !isFreeOutside)
        {
            Mendable.Add($"The map leaves out {lost:N0} blocks that are free.");
        }
    }

    // Whether the block after the last entry that the map says it has is one too, whose own count has it, and not free space.
    private static bool IsAnother(ReadOnlySpan<byte> disk, int number)
    {
        if ((number + 1) * BlockSize > disk.Length) { return false; }
        ReadOnlySpan<byte> sector = disk.Slice(number * BlockSize, BlockSize);
        return Word(sector, 0) == EntryMark && Long(sector, CountAt) >= number && !Same(Text(sector.Slice(TypeAt, TextLength)), FreeType);
    }

    // Each partition's place, and then four letters that say what it is.
    private void ReadOld(ReadOnlySpan<byte> map)
    {
        const int EntrySize = 12;
        OnlyRead = "The disk has the older form of Apple's partition map, which Retrocore only reads.";
        for (int offset = 2; offset + EntrySize <= BlockSize; offset += EntrySize)
        {
            ReadOnlySpan<byte> entry = map.Slice(offset, EntrySize);
            if (!entry.ContainsAnyExcept((byte)0)) { break; }
            Entries.Add(new()
            {
                Number = Entries.Count + 1,
                Type = Text(entry[8..]),
                Start = Long(entry, 0),
                Length = Long(entry, 4)
            });
        }

        FindMisplaced();
    }

    /// <inheritdoc/>
    internal override PartitionRole RoleOf(PartitionEntry entry) => RoleOf(entry.Type);

    private static PartitionRole RoleOf(string type) => Plain(type) switch
    {
        "APPLEPARTITIONMAP" => PartitionRole.Table,
        string plain when plain.StartsWith("APPLEDRIVER", StringComparison.Ordinal) => PartitionRole.Driver,
        _ => PartitionRole.Volume
    };

    /// <inheritdoc/>
    internal override IMediaVolume? Open(
        PartitionEntry entry,
        ReadOnlySpan<byte> blocks,
        Func<byte[], byte[]> container,
        List<string> notes)
    {
        string? kind = KindOf(blocks);
        if (kind is null) { return null; }
        try
        {
            return kind switch
            {
                MacintoshKind => HfsVolume.Read(blocks, container),
                FlatKind => MfsVolume.Read(blocks, container),
                _ => ProDosVolume.Read(blocks, container)
            };
        }
        catch (InvalidDataException exception)
        {
            notes.Add($"Partition {entry.Number}'s {(kind == ProDosKind ? "ProDOS" : "Macintosh")} volume does not open: {exception.Message}");
            return null;
        }
    }

    /// <inheritdoc/>
    internal override string? KindOf(ReadOnlySpan<byte> blocks)
    {
        if (HfsVolume.IsVolume(blocks)) { return MacintoshKind; }
        if (MfsVolume.IsVolume(blocks)) { return FlatKind; }
        return ProDosVolume.IsVolume(blocks) ? ProDosKind : null;
    }

    /// <inheritdoc/>
    internal override bool Takes(string kind, string name, IReadOnlyCollection<string> others) => kind == MacintoshKind
        ? MacFormatter.NameProblem(name) is null
        : !others.Contains(name, StringComparer.OrdinalIgnoreCase);

    /// <inheritdoc/>
    internal override byte[] Format(string kind, string? name, int blocks, IReadOnlyCollection<string> others)
    {
        if (kind == MacintoshKind)
        {
            name ??= "Untitled";
            if (MacFormatter.NameProblem(name) is { } problem)
            {
                throw new ArgumentException(problem, nameof(name));
            }

            return MacFormatter.Volume(name, blocks);
        }

        if (blocks is < LeastProDosBlocks or > ushort.MaxValue)
        {
            throw new ArgumentException(
                $"A ProDOS volume has {LeastProDosBlocks} to {ushort.MaxValue:N0} blocks, and this would have {blocks:N0}.",
                nameof(blocks));
        }

        // Two volumes of one name are one to ProDOS.
        for (int number = 1; name is null; number++)
        {
            string free = $"PRODOS{number}";
            if (!others.Contains(free, StringComparer.OrdinalIgnoreCase)) { name = free; }
        }

        name = name.ToUpperInvariant();
        return others.Contains(name, StringComparer.OrdinalIgnoreCase)
            ? throw new ArgumentException($"The disk has a volume {name} already, and ProDOS does not keep two of one name apart.", nameof(name))
            : new SosVolumeBuilder(name, blocks).Build(proDosOrder: true);
    }

    /// <inheritdoc/>
    internal override void SetKind(PartitionEntry entry, string kind) => entry.Type = TypeOf(kind);

    private static string TypeOf(string kind) => kind switch
    {
        MacintoshKind => "Apple_HFS",
        FlatKind => "Apple_MFS",
        _ => "Apple_PRODOS"
    };

    /// <inheritdoc/>
    internal override bool IsOwnType(PartitionEntry entry) => KindOfType(entry.Type) is not null;

    private static string? KindOfType(string type) =>
        ((IEnumerable<string>)[MacintoshKind, FlatKind, ProDosKind]).FirstOrDefault(kind => Same(TypeOf(kind), type));

    /// <inheritdoc/>
    internal override string? TypeProblem(PartitionEntry entry, string type, string? kind)
    {
        if (Same(type, FreeType) || RoleOf(type) != PartitionRole.Volume)
        {
            return $"The type {type} is for the table, a driver or free space.";
        }

        return kind is not null && KindOfType(type) is { } other && other != kind
            ? $"The partition has {(kind == ProDosKind ? "a ProDOS" : $"an {kind.ToUpperInvariant()}")} volume, whose type is {TypeOf(kind)}."
            : null;
    }

    private static int MostOf(string kind) => kind == ProDosKind ? ushort.MaxValue : int.MaxValue;

    /// <inheritdoc/>
    internal override PartitionEntry Add(int? length, int? start, string kind, BlockRun? within)
    {
        List<BlockRun> free = Free().FindAll(run => within is not { } wanted || run == wanted);
        BlockRun place;
        if (length is null && start is null)
        {
            place = free.Count == 0 ? throw NoRoom(length, start) : free.MaxBy(run => run.Length);
            place = place with { Length = Math.Min(place.Length, MostOf(kind)) };
        }
        else if (start is { } first)
        {
            BlockRun run = free.Find(run => run.Start <= first && first < run.End);
            int rest = run.Length == 0 ? 0 : run.End - first;
            place = new(first, length ?? Math.Min(rest, MostOf(kind)));
            if (rest <= 0 || rest < place.Length) { throw NoRoom(length, start); }
        }
        else
        {
            place = new(free.Find(run => run.Length >= length).Start, length ?? 0);
            if (place.Start == 0) { throw NoRoom(length, start); }
        }

        PartitionEntry entry = new()
        {
            Name = kind == ProDosKind ? "ProDOS" : "MacOS",
            Start = place.Start
        };

        BinaryPrimitives.WriteUInt32BigEndian(entry.Sector.AsSpan(StatusAt), VolumeStatus);
        SetLength(entry, place.Length);
        SetKind(entry, kind);
        Entries.Add(entry);
        return entry;
    }

    /// <summary>
    ///  Puts Apple's driver for SCSI hard disks, version 7.3.5, on the disk, in place of one for the same.
    /// </summary>
    /// <param name="disk">The disk, whose blocks it changes, but for the map's.</param>
    /// <param name="driver">The driver.</param>
    /// <exception cref="IOException">The disk has no room for it.</exception>
    /// <remarks>
    ///  <para>
    ///   The driver looks for its own entry in the map, by its name and by the settings there, which no document has. They
    ///   are as Apple's program writes them.
    ///  </para>
    /// </remarks>
    internal void SetDriver(Span<byte> disk, ReadOnlySpan<byte> driver)
    {
        // Other systems' drivers, and those for other kinds of disk, stay.
        List<PartitionEntry> old = Entries.FindAll(entry => Plain(entry.Type) is "APPLEDRIVER" or "APPLEDRIVER43");
        int index = Entries.FindIndex(entry => old.Contains(entry) || RoleOf(entry) == PartitionRole.Volume);
        Entries.RemoveAll(old.Contains);
        List<BlockRun> free = Free();
        int needed = (driver.Length + BlockSize - 1) / BlockSize;
        BlockRun run = old.Find(entry => entry.Length >= needed && free.Exists(run => run.Contains(Whole(entry)))) is { } same
            ? Whole(same)
            : free.Find(run => run.Length >= Math.Max(needed, DriverLength));

        if (run.Length == 0) { run = free.Find(run => run.Length >= needed); }
        if (run.Length == 0)
        {
            throw new IOException($"The driver needs {Size(needed)} of free space in one piece. Move or resize a partition to make some.");
        }

        List<byte[]> kept = OtherDrivers(disk, old);
        foreach (PartitionEntry entry in old)
        {
            disk.Slice((int)entry.Start * BlockSize, (int)entry.Length * BlockSize).Clear();
        }

        PartitionEntry own = new()
        {
            Name = "Macintosh",
            Type = "Apple_Driver43",
            Start = run.Start
        };

        SetLength(own, Math.Min(run.Length, Math.Max(needed, DriverLength)));
        Span<byte> sector = own.Sector;
        BinaryPrimitives.WriteUInt32BigEndian(sector[StatusAt..], DriverStatus);
        BinaryPrimitives.WriteInt32BigEndian(sector[BootSizeAt..], driver.Length);
        BinaryPrimitives.WriteUInt32BigEndian(sector[BootSumAt..], DriverSum(driver));
        "68000"u8.CopyTo(sector[ProcessorAt..]);
        ReadOnlySpan<byte> settings = [0, 1, 6, 0, 0, 0, 0, 16, 0, 0, 0, 1, 0, 7];
        settings.CopyTo(sector[SettingsAt..]);
        Entries.Insert(index < 0 ? Entries.Count : index, own);

        Span<byte> blocks = disk.Slice(run.Start * BlockSize, (int)own.Length * BlockSize);
        blocks.Clear();
        driver.CopyTo(blocks);

        disk[DriverCountAt..(DriversAt + (MostDrivers * DriverSize))].Clear();
        BinaryPrimitives.WriteUInt16BigEndian(disk[DriverCountAt..], (ushort)(kept.Count + 1));
        BinaryPrimitives.WriteInt32BigEndian(disk[DriversAt..], run.Start);
        BinaryPrimitives.WriteUInt16BigEndian(disk[(DriversAt + 4)..], (ushort)needed);
        BinaryPrimitives.WriteUInt16BigEndian(disk[(DriversAt + 6)..], MacintoshSystem);
        for (int next = 0; next < kept.Count; next++)
        {
            kept[next].CopyTo(disk[(DriversAt + ((next + 1) * DriverSize))..]);
        }
    }

    private static BlockRun Whole(PartitionEntry entry) => new((int)entry.Start, (int)entry.Length);

    // Block 0's drivers that are another system's and not in the partitions to go.
    private static List<byte[]> OtherDrivers(ReadOnlySpan<byte> disk, List<PartitionEntry> old)
    {
        List<byte[]> kept = [];
        int count = Math.Min((int)Word(disk, DriverCountAt), MostDrivers);
        for (int index = 0; index < count && kept.Count < MostDrivers - 1; index++)
        {
            ReadOnlySpan<byte> driver = disk.Slice(DriversAt + (index * DriverSize), DriverSize);
            uint start = Long(driver, 0);
            if (Word(driver, 6) != MacintoshSystem && !old.Exists(entry => entry.Start <= start && start < entry.End))
            {
                kept.Add(driver.ToArray());
            }
        }

        return kept;
    }

    // What the ROM checks before it runs a driver.
    private static ushort DriverSum(ReadOnlySpan<byte> driver)
    {
        ushort sum = 0;
        foreach (byte value in driver) { sum = ushort.RotateLeft((ushort)(sum + value), 1); }
        return sum == 0 ? ushort.MaxValue : sum;
    }

    /// <inheritdoc/>
    internal override void SetLength(PartitionEntry entry, int length)
    {
        // The data can be less than the partition, as A/UX's is, and never more.
        Span<byte> data = entry.Sector.AsSpan(DataLengthAt);
        if (BinaryPrimitives.ReadUInt32BigEndian(data) is uint had && (had == entry.Length || had > length))
        {
            BinaryPrimitives.WriteInt32BigEndian(data, length);
        }

        entry.Length = length;
    }

    /// <inheritdoc/>
    internal override bool Starts(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk) =>
        StartProblem(entry, volume, disk) is null && entry == Entries[FirstLike(entry, disk)];

    /// <inheritdoc/>
    internal override void StartFrom(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk)
    {
        if (StartProblem(entry, volume, disk) is { } problem) { throw new InvalidDataException(problem); }

        // The machine takes its volumes in the map's order.
        int first = FirstLike(entry, disk);
        Entries.Remove(entry);
        Entries.Insert(first, entry);
    }

    // The first partition with a volume of the same machine's, a Macintosh's or an Apple II's. Others are passed over.
    private int FirstLike(PartitionEntry entry, ReadOnlySpan<byte> disk)
    {
        for (int index = 0; index < Entries.Count; index++)
        {
            if (Entries[index] == entry || IsProDos(Entries[index], disk) == IsProDos(entry, disk)) { return index; }
        }

        return Entries.IndexOf(entry);
    }

    // Whether a partition's volume is a ProDOS one or a Macintosh one, or null when it has neither.
    private bool? IsProDos(PartitionEntry entry, ReadOnlySpan<byte> disk)
    {
        if (entry.IsMisplaced || RoleOf(entry) != PartitionRole.Volume) { return null; }
        int start = (int)entry.Start * BlockSize;
        int end = (int)Math.Min(entry.End, Blocks) * BlockSize;
        return KindOf(disk[start..end]) is { } kind ? kind == ProDosKind : null;
    }

    private static string? StartProblem(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk)
    {
        ReadOnlySpan<byte> blocks = volume is null ? [] : disk[((int)entry.Start * BlockSize)..];
        return volume switch
        {
            null => "The partition has no volume to start from.",
            ProDosVolume when !blocks[..BlockSize].ContainsAnyExcept((byte)0) => "The volume has no start code in its first block.",
            ProDosVolume when !volume.List().Any(file => file.Name == "PRODOS") => "The volume has no file PRODOS to start.",
            ProDosVolume => null,
            _ when Word(blocks, 0) != StartCode => "The volume has no start code in its first blocks. Apple's Installer puts it there.",
            HfsVolume when Long(blocks, SystemFolder) == 0 => "The volume has no System Folder to start.",
            _ => null
        };
    }

    /// <inheritdoc/>
    internal override IEnumerable<string> Advice(IReadOnlyDictionary<PartitionEntry, IMediaVolume?> volumes)
    {
        int count = volumes.Values.Count(volume => volume is MacVolume);
        if (count == 0 || _isOld) { yield break; }
        List<PartitionEntry> drivers = Entries.FindAll(entry => RoleOf(entry) == PartitionRole.Driver);
        if (drivers.Count == 0)
        {
            yield return "The disk has no driver, and a Macintosh shows no volume of a disk without one.";
        }
        else if (count > 1 && drivers.TrueForAll(entry => Same(entry.Type, "Apple_Driver")))
        {
            yield return "The disk's driver is of an older kind. That of System 6.0.8 shows only the first Macintosh volume, and Apple's 7.3.5 shows all.";
        }
    }

    /// <inheritdoc/>
    internal override void Write(Span<byte> disk)
    {
        long room = Entries.Find(entry => RoleOf(entry) == PartitionRole.Table)?.Length ?? 0;
        List<PartitionEntry> all = [.. Entries];
        foreach (BlockRun run in Free())
        {
            PartitionEntry free = new()
            {
                Name = "Extra",
                Type = FreeType,
                Start = run.Start
            };

            BinaryPrimitives.WriteUInt32BigEndian(free.Sector.AsSpan(StatusAt), OtherStatus);
            SetLength(free, run.Length);
            all.Add(free);
        }

        if (all.Count > room)
        {
            throw new IOException($"The partition map has room for {room} entries, and this needs {all.Count}, those of the free space included.");
        }

        BinaryPrimitives.WriteUInt16BigEndian(disk, DriverMap);
        BinaryPrimitives.WriteUInt16BigEndian(disk[BlockSizeAt..], BlockSize);
        BinaryPrimitives.WriteInt32BigEndian(disk[BlockCountAt..], Blocks);
        for (int index = 0; index < all.Count; index++)
        {
            PartitionEntry entry = all[index];
            Span<byte> sector = disk.Slice((index + 1) * BlockSize, BlockSize);
            entry.Sector.CopyTo(sector);
            BinaryPrimitives.WriteUInt16BigEndian(sector, EntryMark);
            BinaryPrimitives.WriteInt32BigEndian(sector[CountAt..], all.Count);
            BinaryPrimitives.WriteUInt32BigEndian(sector[StartAt..], (uint)entry.Start);
            BinaryPrimitives.WriteUInt32BigEndian(sector[LengthAt..], (uint)entry.Length);

            // Another system can have something after the zero that ends a text.
            Put(sector.Slice(NameAt, TextLength), entry.Name);
            Put(sector.Slice(TypeAt, TextLength), entry.Type);
        }

        // Entries of the map as it was, of which there can have been more.
        for (int block = all.Count + 1; block <= room && Word(disk, block * BlockSize) == EntryMark; block++)
        {
            disk.Slice(block * BlockSize, BlockSize).Clear();
        }

        static void Put(Span<byte> field, string text)
        {
            if (Text(field) == text) { return; }
            field.Clear();
            Encoding.Latin1.GetBytes(text, field);
        }
    }

    private static bool Same(string type, string other) => Plain(type) == Plain(other);

    private static string Plain(string type) => type
        .Replace("_", "", StringComparison.Ordinal)
        .Replace(" ", "", StringComparison.Ordinal)
        .ToUpperInvariant();

    private static ushort Word(ReadOnlySpan<byte> bytes, int offset) => BinaryPrimitives.ReadUInt16BigEndian(bytes[offset..]);

    private static uint Long(ReadOnlySpan<byte> bytes, int offset) => BinaryPrimitives.ReadUInt32BigEndian(bytes[offset..]);
}
