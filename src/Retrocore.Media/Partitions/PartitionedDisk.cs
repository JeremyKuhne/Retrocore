// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Media.Partitions;

/// <summary>
///  A hard disk with a partition table: its partitions, its free space, and the edits of them.
/// </summary>
/// <remarks>
///  <para>
///   Each edit gives a new image and changes nothing of this one. All that can refuse it is looked at first, and only the
///   table, the edited partition and the space that it takes change. A table that is damaged, or that Retrocore only
///   reads, is not edited: <see cref="EditProblem"/> says why.
///  </para>
///  <para>
///   Places and lengths are in blocks of 512 bytes.
///  </para>
/// </remarks>
public sealed class PartitionedDisk
{
    /// <summary>
    ///  The size of a block.
    /// </summary>
    public const int BlockSize = PartitionTable.BlockSize;

    // The first blocks of a partition, which are zeros once it is deleted, so that nothing takes it for a volume.
    private const int ClearedBlocks = 8;

    private const int LeastBlocks = 1024 * 1024 / BlockSize;
    private const int MostBlocks = int.MaxValue / BlockSize;

    private readonly byte[] _disk;
    private readonly PartitionTable _table;
    private readonly Func<byte[], byte[]> _container;
    private readonly bool _isBare;
    private readonly Dictionary<PartitionEntry, IMediaVolume?> _volumes = [];

    private PartitionedDisk(byte[] disk, PartitionTable table, Func<byte[], byte[]>? container)
    {
        _disk = disk;
        _table = table;
        _container = container ?? (changed => changed);
        _isBare = container is null;
        List<string> notes = [.. table.Notes];
        List<Partition> partitions = [];
        foreach (PartitionEntry entry in table.Entries)
        {
            IMediaVolume? volume = entry.IsMisplaced || table.RoleOf(entry) != PartitionRole.Volume
                ? null
                : table.Open(entry, BlocksOf(entry), changed => Replace((int)entry.Start, changed), notes);

            _volumes[entry] = volume;
            partitions.Add(new(
                entry.Number,
                entry.Name,
                entry.Type,
                table.RoleOf(entry),
                new((int)Math.Min(entry.Start, int.MaxValue), (int)Math.Min(entry.Length, int.MaxValue)),
                !entry.IsMisplaced && table.Starts(entry, volume, disk),
                table.DriveOf(entry),
                volume));
        }

        Partitions = partitions;
        Free = table.Free();
        Notes = notes;
        Advice = [.. table.Advice(_volumes)];
    }

    /// <summary>
    ///  Gets how the table is laid out.
    /// </summary>
    public PartitionScheme Scheme => _table.Scheme;

    /// <summary>
    ///  Gets the disk's blocks.
    /// </summary>
    public int Blocks => _table.Blocks;

    /// <summary>
    ///  Gets the partitions, in the table's order.
    /// </summary>
    public IReadOnlyList<Partition> Partitions { get; }

    /// <summary>
    ///  Gets the runs of blocks that no partition has.
    /// </summary>
    public IReadOnlyList<BlockRun> Free { get; }

    /// <summary>
    ///  Gets whether the table gives its partitions names, as Apple's does and an Atari's or an IBM PC's does not.
    /// </summary>
    public bool HasNames => _table.LongestName != 0;

    /// <summary>
    ///  Gets the damage in the table that nothing says how to mend. A disk that has some is not edited.
    /// </summary>
    public IReadOnlyList<string> Damage => _table.Damage;

    /// <summary>
    ///  Gets the faults in the table that <see cref="Repair"/> mends, and so does any edit.
    /// </summary>
    public IReadOnlyList<string> Faults => _table.Mendable;

    /// <summary>
    ///  Gets what the disk's partitions and its driver mean for its machine, such as that only the first volume shows.
    /// </summary>
    public IReadOnlyList<string> Advice { get; }

    /// <summary>
    ///  Gets the kinds of volume that a partition can be formatted as, the usual one for this disk first.
    /// </summary>
    public IReadOnlyList<string> Kinds => Partitions.Any(partition => partition.Volume is ProDosVolume)
        && !Partitions.Any(partition => partition.Volume is Macintosh.MacVolume)
            ? [.. _table.Kinds.Reverse()]
            : _table.Kinds;

    /// <summary>
    ///  Gets why the disk cannot be edited, or null when it can.
    /// </summary>
    public string? EditProblem => _table.Damage is [string damage, ..]
        ? $"The partition table is damaged, so it is not changed. {damage}"
        : _table.OnlyRead;

    /// <summary>
    ///  Gets whether the disk's size can be changed, which it cannot in an image of another format around the disk.
    /// </summary>
    public bool CanSetSize => _isBare && Scheme != PartitionScheme.Pc;

    /// <summary>
    ///  Gets what of the table and the volumes did not read.
    /// </summary>
    internal IReadOnlyList<string> Notes { get; }

    /// <summary>
    ///  Gets the volumes, in the table's order.
    /// </summary>
    internal IReadOnlyList<IMediaVolume> Volumes => [.. Partitions.Select(partition => partition.Volume).OfType<IMediaVolume>()];

    /// <summary>
    ///  Reads a disk with Apple's partition map.
    /// </summary>
    /// <param name="disk">The disk's blocks, which it keeps.</param>
    /// <param name="container">Makes the image with the disk's blocks changed, or null when they are the image.</param>
    /// <returns>The disk, or null when it has no such map.</returns>
    internal static PartitionedDisk? ReadApple(byte[] disk, Func<byte[], byte[]>? container) =>
        ApplePartitionTable.Read(disk) is { } table ? new(disk, table, container) : null;

    /// <summary>
    ///  Reads an Atari hard disk.
    /// </summary>
    /// <param name="disk">The disk's sectors, which it keeps.</param>
    /// <param name="container">Makes the image with the sectors changed, or null when they are the image.</param>
    /// <returns>The disk, or null when it has no such root sector.</returns>
    internal static PartitionedDisk? ReadAtari(byte[] disk, Func<byte[], byte[]>? container) =>
        AhdiPartitionTable.Read(disk) is { } table ? new(disk, table, container) : null;

    /// <summary>
    ///  Reads an IBM PC's fixed disk.
    /// </summary>
    /// <param name="disk">The disk's sectors, which it keeps.</param>
    /// <param name="container">Makes the image with the sectors changed, or null when they are the image.</param>
    /// <returns>The disk, or null when it has no master boot record with a partition table.</returns>
    internal static PartitionedDisk? ReadPc(byte[] disk, Func<byte[], byte[]>? container) =>
        PcPartitionTable.Read(disk) is { } table ? new(disk, table, container) : null;

    /// <summary>
    ///  Puts a table with no partitions on the disk in an image.
    /// </summary>
    /// <param name="image">The image, which is not changed: a hard disk's blocks alone, or a 2MG of them.</param>
    /// <param name="extension">The image's extension, with or without its dot, or null.</param>
    /// <param name="scheme">The scheme.</param>
    /// <param name="replace">Whether the disk can have a volume or a table, which it then has no more.</param>
    /// <param name="drives">The table of drives whose cylinders and heads an IBM PC's disk has.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">
    ///  The image is of another format, or its size suits no table, or the scheme is only read.
    /// </exception>
    /// <exception cref="InvalidDataException">The image is damaged.</exception>
    /// <exception cref="IOException">The disk has something, or the image is locked.</exception>
    public static byte[] CreateOn(
        byte[] image,
        string? extension,
        PartitionScheme scheme,
        bool replace = false,
        PcDriveTable drives = PcDriveTable.At)
    {
        ArgumentNullException.ThrowIfNull(image);
        IReadOnlyList<MediaReading> readings = MediaRecognizer.Read(image, extension);
        bool hasContents = readings.Any(reading => reading.Volumes.Count != 0 || reading.Partitions is not null);
        if (hasContents && !replace)
        {
            throw new IOException("The disk has a volume or a partition table already. What it has would be gone.");
        }

        if (!TwoImgContainer.IsTwoImg(image))
        {
            string kind = (extension ?? "").TrimStart('.').ToUpperInvariant();
            return kind is "IMG" or "HDA" or "HDV" or "PO" or "" && !Chd.ChdImage.IsChd(image)
                ? Create(image, scheme, drives)
                : throw new ArgumentException("The image is not of a hard disk's blocks alone. Such a one is .img, .hda, .hdv or .po.", nameof(image));
        }

        if (scheme is PartitionScheme.Atari or PartitionScheme.Pc)
        {
            string machine = scheme == PartitionScheme.Atari ? "An Atari ST's" : "An IBM PC's";
            throw new ArgumentException($"{machine} hard disk is an image of its blocks alone, and this is a 2MG.", nameof(image));
        }

        return TwoImgContainer.IsLocked(image)
            ? throw new IOException("The 2MG image is locked, so it is not changed.")
            : TwoImgContainer.Replace(image, Create(TwoImgContainer.Data(image, out _), scheme));
    }

    /// <summary>
    ///  Puts a table with no partitions on a disk. What the disk had is not found any more.
    /// </summary>
    /// <param name="disk">The disk's blocks, which are not changed.</param>
    /// <param name="scheme">The scheme.</param>
    /// <param name="drives">The table of drives whose cylinders and heads an IBM PC's disk has.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="ArgumentException">The disk's size suits no table, or the scheme is only read.</exception>
    public static byte[] Create(ReadOnlySpan<byte> disk, PartitionScheme scheme, PcDriveTable drives = PcDriveTable.At)
    {
        if (disk.Length % BlockSize != 0 || disk.Length / BlockSize < LeastBlocks)
        {
            throw new ArgumentException($"A hard disk's image has a whole number of {BlockSize}-byte blocks, and 1 MB or more.", nameof(disk));
        }

        // Each partition that is made clears its own first blocks, and these are where a volume of all the disk has its own.
        byte[] made = disk.ToArray();
        made.AsSpan(0, 64 * BlockSize).Clear();
        PartitionTable table = scheme switch
        {
            PartitionScheme.Apple => ApplePartitionTable.Create(made.Length / BlockSize),
            PartitionScheme.Atari => AhdiPartitionTable.Create(made),
            PartitionScheme.Pc => PcPartitionTable.Create(made, drives),
            _ => throw new ArgumentException("The older form of Apple's partition map is only read.", nameof(scheme))
        };

        table.Write(made);
        return made;
    }

    /// <summary>
    ///  Makes a partition in free space.
    /// </summary>
    /// <param name="length">Its blocks, or null for all of the longest free run, or of the run where it starts.</param>
    /// <param name="kind">One of <see cref="Kinds"/>, or null for the first.</param>
    /// <param name="name">The volume's name, and on an Apple disk the partition's, or null for the usual.</param>
    /// <param name="start">Its first block, or null for the first place with room.</param>
    /// <param name="formatted">Whether it gets an empty volume.</param>
    /// <param name="within">One of <see cref="Free"/> that it is to be in, or null for any.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">There is no such kind, or it takes no such name or size.</exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">There is no room on the disk or in the table, or the image is locked.</exception>
    public byte[] Add(int? length, string? kind = null, string? name = null, int? start = null, bool formatted = true, BlockRun? within = null)
    {
        if (length is <= 0)
        {
            throw new ArgumentOutOfRangeException(nameof(length), "A partition has at least one block.");
        }

        kind = Kind(kind);
        (byte[] disk, PartitionTable table) = Work();
        if (name is not null && table.LongestName == 0)
        {
            throw new ArgumentException("The disk's partitions have no name, and Retrocore gives their new volumes none.", nameof(name));
        }

        PartitionEntry entry = table.Add(length, start, kind, within);
        if (name is not null) { entry.Name = NameOf(name); }
        Span<byte> blocks = Slice(disk, entry.Start, entry.Length);
        if (formatted) { table.Format(entry, kind, name, VolumeNames(except: null)).CopyTo(blocks); }
        else { blocks[..Math.Min(blocks.Length, ClearedBlocks * BlockSize)].Clear(); }
        return Finish(disk, table);
    }

    /// <summary>
    ///  Gets the most blocks that a new partition can have in a free run.
    /// </summary>
    /// <param name="kind">One of <see cref="Kinds"/>.</param>
    /// <param name="within">One of <see cref="Free"/>.</param>
    /// <returns>
    ///  The blocks: fewer than the run's where the kind takes no more, or a root sector goes before them.
    /// </returns>
    /// <exception cref="ArgumentException">There is no such kind.</exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">There is no such run, or no place in the table.</exception>
    public int MostIn(string kind, BlockRun within)
    {
        ArgumentNullException.ThrowIfNull(kind);
        return EditProblem is { } problem
            ? throw new InvalidDataException(problem)
            : (int)Table(_disk).Add(length: null, start: null, Kind(kind), within).Length;
    }

    /// <summary>
    ///  Gets the runs of blocks with room for a partition, its own among them, where <see cref="Move"/> can put it.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <returns>The runs, in the order of their places.</returns>
    /// <exception cref="ArgumentException">The disk has no such partition.</exception>
    public IReadOnlyList<BlockRun> Room(int number)
    {
        _ = Find(number);
        PartitionEntry entry = _table.Entries.Single(entry => entry.Number == number);
        if (entry.IsMisplaced) { return []; }

        // An Atari's can have its root sector before it, which moves with it.
        BlockRun own = new((int)entry.First, (int)(entry.End - entry.First));
        int before = (int)(entry.Start - entry.First);
        List<BlockRun> joined = [];
        foreach (BlockRun run in Free.Append(own).OrderBy(run => run.Start))
        {
            if (joined.Count != 0 && joined[^1].End == run.Start)
            {
                joined[^1] = new(joined[^1].Start, run.End - joined[^1].Start);
            }
            else
            {
                joined.Add(run);
            }
        }

        return
        [
            .. joined.Where(run => run.Length >= own.Length && _table.CanBeAt(entry, new(run.Start, own.Length)))
                .Select(run => new BlockRun(run.Start + before, run.Length - before))
        ];
    }

    /// <summary>
    ///  Deletes a partition, whose blocks are free then.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The disk has no such partition, or it is the table or a driver.</exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">The rest would have no place in the table, or the image is locked.</exception>
    public byte[] Delete(int number)
    {
        (byte[] disk, PartitionTable table, PartitionEntry entry) = Work(number, "deleted");
        table.Entries.Remove(entry);
        Slice(disk, entry.First, Math.Min(entry.End, entry.Start + ClearedBlocks) - entry.First).Clear();
        return Finish(disk, table);
    }

    /// <summary>
    ///  Gives a partition an empty volume.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <param name="kind">One of <see cref="Kinds"/>, or null for the one that it has, or else the first.</param>
    /// <param name="name">
    ///  The volume's name, or null for the one it has where Retrocore can give that, or else the usual. An Atari's has
    ///  none.
    /// </param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">
    ///  The disk has no such partition, or it is the table, a driver or another system's, or the kind takes no such name
    ///  or size.
    /// </exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">The image is locked.</exception>
    public byte[] Format(int number, string? kind = null, string? name = null)
    {
        (byte[] disk, PartitionTable table, PartitionEntry entry) = Work(number, "formatted");
        CheckOwn(table, entry, "format");
        string? had = table.KindOf(Slice(disk, entry.Start, entry.Length));
        kind = kind is null && had is not null && table.Kinds.Contains(had) ? had : Kind(kind);
        IReadOnlyCollection<string> others = VolumeNames(number);
        if (name is null && kind == had)
        {
            string old = VolumeOf(number)?.Name ?? "";
            if (old.Length != 0 && table.Takes(kind, old, others)) { name = old; }
        }

        byte[] volume = table.Format(entry, kind, name, others);
        volume.CopyTo(Slice(disk, entry.Start, entry.Length));
        table.SetKind(entry, kind);
        return Finish(disk, table);
    }

    /// <summary>
    ///  Gets the lengths that a partition can be given where it is.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <returns>
    ///  The fewest and the most blocks: its own length for both when it cannot be resized, but for one that is larger than
    ///  its volume, which can lose what is after that.
    /// </returns>
    /// <exception cref="ArgumentException">The disk has no such partition.</exception>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="IOException">The volume is locked.</exception>
    public (int Least, int Most) Lengths(int number)
    {
        Partition partition = Find(number);
        int length = partition.Blocks.Length;
        if (partition.Volume is not IResizableVolume volume) { return (length, length); }
        int free = Free.FirstOrDefault(run => run.Start == partition.Blocks.End).Length;
        long least = (volume.LeastLength + BlockSize - 1) / BlockSize;
        return ((int)Math.Min(least, length), (int)Math.Max(length, Math.Min(volume.MostLength / BlockSize, length + free)));
    }

    /// <summary>
    ///  Moves a partition's end, and keeps its files.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <param name="length">Its blocks then.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The disk has no such partition, or it is the table or a driver.</exception>
    /// <exception cref="InvalidDataException">The table is not edited, or the volume is damaged.</exception>
    /// <exception cref="IOException">
    ///  The blocks after it are taken, or files are in those to go, or the volume cannot have the length, or the image is
    ///  locked.
    /// </exception>
    /// <exception cref="NotSupportedException">Retrocore resizes no such volume.</exception>
    public byte[] Resize(int number, int length)
    {
        (byte[] disk, PartitionTable table, PartitionEntry entry) = Work(number, "resized");
        CheckOwn(table, entry, "resize");
        IMediaVolume? volume = VolumeOf(number);
        if (volume is not IResizableVolume resizable)
        {
            throw new NotSupportedException(volume is null
                ? "The partition has no volume. Format it, or delete it and add one of the size."
                : $"Retrocore does not resize a {volume.FileSystem} volume. Add a partition of the size and copy the files to it.");
        }

        (int least, int most) = Lengths(number);
        if ((length < least || length > most) && resizable.LeastLength == resizable.MostLength)
        {
            throw new NotSupportedException(
                "Retrocore cannot give this volume another size. Add a partition of the size and copy the files to it.");
        }

        if (length < least)
        {
            throw new IOException($"The partition can be made as small as {PartitionTable.Size(least)}, which its volume and the files in it need.");
        }

        if (length > most)
        {
            string why = resizable.MostLength / BlockSize == most
                ? "Its volume cannot have more with the blocks that it has. Add a larger partition and copy the files to it."
                : "The space after that is taken.";

            throw new IOException($"The partition can be made as large as {PartitionTable.Size(most)}. {why}");
        }

        // A volume can have used the last blocks, which a resized one keeps for the copy of its information.
        long size = Math.Min((long)length * BlockSize, resizable.MostLength);
        if (size < resizable.LeastLength)
        {
            if (length == entry.Length) { return Finish(disk, table); }
            throw new IOException($"The volume needs {PartitionTable.Size(resizable.LeastLength / BlockSize)} to be resized.");
        }

        table.SetLength(entry, length);
        table.CheckLayout();

        // A volume can be smaller than its partition, and too small to have all of it.
        Span<byte> blocks = Slice(disk, entry.Start, length);
        byte[] resized = resizable.Resize(size);
        resized.CopyTo(blocks);
        blocks[resized.Length..].Clear();
        if (table.KindOf(Slice(disk, entry.Start, length)) is { } kind) { table.SetKind(entry, kind); }
        return Finish(disk, table);
    }

    /// <summary>
    ///  Moves a partition, as it is, to another place, which can have some of its own blocks.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <param name="start">Its first block then.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The disk has no such partition, or it is the table or a driver.</exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">The blocks there are taken, or the image is locked.</exception>
    public byte[] Move(int number, int start)
    {
        (byte[] disk, PartitionTable table, PartitionEntry entry) = Work(number, "moved");
        BlockRun old = new((int)entry.First, (int)(entry.End - entry.First));
        long before = entry.Start - entry.First;
        if (start < before) { throw new IOException("There is no room for the partition there."); }
        BlockRun moved = new((int)(start - before), old.Length);
        entry.Start = start;
        if (entry.Root is not null) { entry.Root = start - before; }
        table.Moved(entry);
        table.CheckLayout();
        Slice(_disk, old.Start, old.Length).CopyTo(Slice(disk, moved.Start, moved.Length));
        for (int block = old.Start; block < Math.Min(old.End, old.Start + before + ClearedBlocks); block++)
        {
            if (!moved.Contains(new(block, 1))) { Slice(disk, block, 1).Clear(); }
        }

        return Finish(disk, table);
    }

    /// <summary>
    ///  Gives a partition another name in the table. Its volume keeps its own.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <param name="name">The name.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">
    ///  The disk has no such partition, or it is the table or a driver, or the name does not fit the table.
    /// </exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">The image is locked.</exception>
    /// <exception cref="NotSupportedException">The table has no names.</exception>
    public byte[] Rename(int number, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        (byte[] disk, PartitionTable table, PartitionEntry entry) = Work(number, "renamed");
        if (table.LongestName == 0)
        {
            throw new NotSupportedException("The disk's partitions have no names.");
        }

        CheckText(name, table.LongestName, nameof(name));
        entry.Name = name;
        return Finish(disk, table);
    }

    /// <summary>
    ///  Gives a partition another type in the table. What is in it stays.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <param name="type">The type.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">
    ///  The disk has no such partition, or it is the table or a driver, or the type is not one for what is in it.
    /// </exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">The image is locked.</exception>
    public byte[] SetType(int number, string type)
    {
        ArgumentNullException.ThrowIfNull(type);
        (byte[] disk, PartitionTable table, PartitionEntry entry) = Work(number, "given another type");
        CheckText(type, table.LongestType, nameof(type));
        if (table.TypeProblem(entry, type, table.KindOf(Slice(disk, entry.Start, entry.Length))) is { } problem)
        {
            throw new ArgumentException(problem, nameof(type));
        }

        entry.Type = type;
        return Finish(disk, table);
    }

    /// <summary>
    ///  Makes the machine start from a partition.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The disk has no such partition, or it is the table or a driver.</exception>
    /// <exception cref="InvalidDataException">
    ///  The table is not edited, or the partition has nothing to start.
    /// </exception>
    /// <exception cref="IOException">The image is locked.</exception>
    public byte[] StartFrom(int number)
    {
        (byte[] disk, PartitionTable table, PartitionEntry entry) = Work(number, "started from");
        table.StartFrom(entry, VolumeOf(number), disk);
        return Finish(disk, table);
    }

    /// <summary>
    ///  Gets a partition's own bytes, which are an image of its volume.
    /// </summary>
    /// <param name="number">Its number.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="ArgumentException">The disk has no such partition.</exception>
    /// <exception cref="InvalidDataException">The partition runs past the disk's end.</exception>
    public byte[] Get(int number)
    {
        BlockRun blocks = Find(number).Blocks;
        return blocks.Start + (long)blocks.Length > Blocks
            ? throw new InvalidDataException("The partition runs past the disk's end.")
            : Slice(_disk, blocks.Start, blocks.Length).ToArray();
    }

    /// <summary>
    ///  Puts an image of a volume in a partition, with zeros after it when it is smaller.
    /// </summary>
    /// <param name="number">The partition's number.</param>
    /// <param name="contents">The image's blocks.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">
    ///  The disk has no such partition, or it is the table or a driver, or the image is no volume of its machine's.
    /// </exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">The image is larger than the partition, or the disk's image is locked.</exception>
    public byte[] Put(int number, ReadOnlySpan<byte> contents)
    {
        (byte[] disk, PartitionTable table, PartitionEntry entry) = Work(number, "written");
        if (contents.Length == 0 || contents.Length % BlockSize != 0)
        {
            throw new ArgumentException($"A volume's image has a whole number of {BlockSize}-byte blocks.", nameof(contents));
        }

        if (contents.Length / BlockSize > entry.Length)
        {
            throw new IOException(
                $"The image has {PartitionTable.Size(contents.Length / BlockSize)}, and the partition {PartitionTable.Size(entry.Length)}.");
        }

        // Another system's partition takes what it had, or anything else of its own.
        string? kind = table.KindOf(contents);
        if (kind is null && table.IsOwnType(entry))
        {
            throw new ArgumentException($"The image does not start with a volume of the kinds that this disk has ({string.Join(", ", table.Kinds)}).", nameof(contents));
        }

        Span<byte> blocks = Slice(disk, entry.Start, entry.Length);
        contents.CopyTo(blocks);
        blocks[contents.Length..].Clear();
        if (kind is not null) { table.SetKind(entry, kind); }
        return Finish(disk, table);
    }

    /// <summary>
    ///  Makes the disk larger, with free space at its end, or takes free space off.
    /// </summary>
    /// <param name="blocks">Its blocks then.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentOutOfRangeException">No hard disk has the size.</exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">A partition is in the part to go.</exception>
    /// <exception cref="NotSupportedException">
    ///  The disk is in an image of another format, or is an IBM PC's, whose BIOS knows its cylinders by its size.
    /// </exception>
    public byte[] SetSize(int blocks)
    {
        if (!_isBare)
        {
            throw new NotSupportedException("Only a disk whose image is its blocks alone can have another size. Convert this one first.");
        }

        if (Scheme == PartitionScheme.Pc)
        {
            throw new NotSupportedException(
                "An IBM PC's BIOS knows a disk by its size, so another would move its cylinders. Make a new disk of the size and copy the files to it.");
        }

        if (blocks is < LeastBlocks or > MostBlocks)
        {
            throw new ArgumentOutOfRangeException(nameof(blocks), $"A hard disk has {PartitionTable.Size(LeastBlocks)} to {PartitionTable.Size(MostBlocks)}.");
        }

        (byte[] disk, PartitionTable table) = Work();
        long least = table.Entries.Select(entry => entry.End).Concat(table.Reserved.Select(run => (long)run.End)).Max();
        if (least > blocks)
        {
            throw new IOException(
                $"A partition or the table is in the part to go: the disk can be made as small as {PartitionTable.Size(Math.Max(least, LeastBlocks))}.");
        }

        Array.Resize(ref disk, blocks * BlockSize);
        table.Blocks = blocks;
        return Finish(disk, table);
    }

    /// <summary>
    ///  Puts Apple's driver for a Macintosh's SCSI hard disks, version 7.3.5, on the disk, in place of the one that it has.
    /// </summary>
    /// <param name="driver">The driver.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">A driver has no such size.</exception>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">The disk or its map has no room for it, or the image is locked.</exception>
    /// <exception cref="NotSupportedException">The disk has no partition map of Apple's.</exception>
    public byte[] SetDriver(ReadOnlySpan<byte> driver)
    {
        const int MostBytes = 64 * 1024;
        if (driver.Length is 0 or > MostBytes)
        {
            throw new ArgumentException($"A driver has 1 to {MostBytes:N0} bytes.", nameof(driver));
        }

        (byte[] disk, PartitionTable table) = Work();
        if (table is not ApplePartitionTable map)
        {
            throw new NotSupportedException("Only a disk with Apple's partition map takes a Macintosh's driver.");
        }

        map.SetDriver(disk, driver);
        return Finish(disk, table);
    }

    /// <summary>
    ///  Writes the table again, which mends its <see cref="Faults"/>.
    /// </summary>
    /// <returns>The new image.</returns>
    /// <exception cref="InvalidDataException">The table is not edited.</exception>
    /// <exception cref="IOException">The table has no room, or the image is locked.</exception>
    public byte[] Repair()
    {
        (byte[] disk, PartitionTable table) = Work();
        return Finish(disk, table);
    }

    private static Span<byte> Slice(byte[] disk, long start, long length) =>
        disk.AsSpan((int)(start * BlockSize), (int)(length * BlockSize));

    private ReadOnlySpan<byte> BlocksOf(PartitionEntry entry) =>
        Slice(_disk, entry.Start, Math.Min(entry.End, Blocks) - entry.Start);

    private byte[] Replace(int start, byte[] changed)
    {
        byte[] disk = [.. _disk];
        changed.CopyTo(disk, (long)start * BlockSize);
        return _container(disk);
    }

    // A copy of the disk to change, and its table.
    private (byte[] Disk, PartitionTable Table) Work()
    {
        if (EditProblem is { } problem) { throw new InvalidDataException(problem); }
        byte[] disk = [.. _disk];
        return (disk, Table(disk));
    }

    // The table read again, to change.
    private PartitionTable Table(byte[] disk)
    {
        PartitionTable? table = Scheme switch
        {
            PartitionScheme.Atari => AhdiPartitionTable.Read(disk),
            PartitionScheme.Pc => PcPartitionTable.Read(disk),
            _ => ApplePartitionTable.Read(disk)
        };

        return table ?? throw new InvalidDataException("The disk has no partition table.");
    }

    private (byte[] Disk, PartitionTable Table, PartitionEntry Entry) Work(int number, string done)
    {
        PartitionRole role = Find(number).Role;
        if (role != PartitionRole.Volume)
        {
            throw new ArgumentException($"Partition {number} is the disk's {(role == PartitionRole.Driver ? "driver" : "partition table")}, which is not {done}.", nameof(number));
        }

        (byte[] disk, PartitionTable table) = Work();
        return (disk, table, table.Entries.Single(entry => entry.Number == number));
    }

    private byte[] Finish(byte[] disk, PartitionTable table)
    {
        table.CheckLayout();
        table.Write(disk);
        return _container(disk);
    }

    private Partition Find(int number) => Partitions.FirstOrDefault(partition => partition.Number == number)
        ?? throw new ArgumentException($"The disk has no partition {number}. It has {string.Join(", ", Partitions.Select(partition => partition.Number))}.", nameof(number));

    private IMediaVolume? VolumeOf(int number) => Find(number).Volume;

    private IReadOnlyCollection<string> VolumeNames(int? except) =>
    [
        .. Partitions.Where(partition => partition.Number != except && partition.Volume is not null)
            .Select(partition => partition.Volume?.Name ?? "")
    ];

    private string Kind(string? kind)
    {
        if (kind is null) { return Kinds[0]; }
        string found = kind.ToLowerInvariant();
        return Kinds.Contains(found)
            ? found
            : throw new ArgumentException($"'{kind}' is no kind of volume for this disk. The kinds are {string.Join(" and ", _table.Kinds)}.", nameof(kind));
    }

    private static void CheckOwn(PartitionTable table, PartitionEntry entry, string what)
    {
        if (!table.IsOwnType(entry))
        {
            throw new ArgumentException($"The partition is of the type {entry.Type}, which Retrocore does not {what}. Give it another type first.", nameof(entry));
        }
    }

    // A volume's name in the table, which has room for fewer kinds of characters.
    private string NameOf(string name)
    {
        string fits = string.Concat(name.Select(character => character is >= ' ' and <= '~' ? character : '_'));
        return fits.Length > _table.LongestName ? fits[.._table.LongestName] : fits;
    }

    private static void CheckText(string text, int longest, string parameter)
    {
        if (text.Length == 0 || text.Length > longest || !text.All(character => character is >= ' ' and <= '~'))
        {
            throw new ArgumentException($"'{text}' does not fit the table, which has room for 1 to {longest} ASCII characters.", parameter);
        }
    }
}
