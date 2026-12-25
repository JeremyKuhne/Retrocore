// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;
using Touki.Text;

namespace Retrocore.Media.Fat;

/// <summary>
///  A volume with a file allocation table, as GEMDOS on the Atari ST and MS-DOS have them: directories of names of 8
///  characters and 3, and files whose clusters the table links.
/// </summary>
/// <remarks>
///  <para>
///   The volume is as Atari's <em>GEMDOS Reference Manual</em> (1990), "Volume Structure" and "Fattrib", and <em>AHDI
///   3.00 Release Notes</em> (1989), "Boot Sectors", describe it. A new or changed file's changed attribute is set, as
///   <em>Rainbow TOS Release Notes</em> (Atari, 1991) says of TOS 1.04. A search ends at the first entry that was never
///   used, whose first byte is 0, as on MS-DOS; the manual has only the <c>$E5</c> of a deleted file.
///  </para>
///  <para>
///   A name with a character above <c>$7E</c>, which GEMDOS doesn't take but desktops in other languages let in, shows
///   Atari's letters, those at <c>$80</c> to <c>$A5</c>, and any other as its number, as in <c>$E1</c>. Parts of long
///   names that other systems leave beside a file's own are not listed or changed.
///  </para>
///  <para>
///   The two copies of the table are written alike. When they differ the last is read (<see cref="FatTable"/>), and
///   the volume is not changed. A file or directory that shares a cluster with another is not written, deleted or added
///   to, nor are the entries in such a directory changed. A cluster that a damaged file leads to is not given to another,
///   though the table says that it is free.
///  </para>
///  <para>
///   Sectors that a floppy disk doesn't have are zeros here. A file or directory with one does not read, and the volume
///   is not changed.
///  </para>
/// </remarks>
internal sealed class FatVolume : IDirectoryVolume, ISectorVolume, IResizableVolume
{
    private const byte Deleted = 0xE5;
    private const int DiskSector = 512;
    private const int StemLength = 8;
    private const int NameLength = 11;
    private const int AttributesAt = 11;
    private const int ModifiedAt = 22;
    private const int ClusterAt = 26;
    private const int LengthAt = 28;

    // Atari's letters from $80 up.
    private const string Letters = "ÇüéâäàåçêëèïîìÄÅÉæÆôöòûùÿÖÜ¢£¥ßƒáíóúñÑ";
    private const int FirstLetter = 0x80;

    // The punctuation that a name can have: what the manual lists, without the characters that MS-DOS refuses.
    private const string Punctuation = "!#$%&'()-@^_`{}~";

    private static readonly NameRule s_names = NameRule.EightAndThree('.', IsNameCharacter, '_', fromLetter: false);

    private readonly byte[] _image;
    private readonly FatShape _shape;
    private readonly FatMedium _medium;
    private readonly FatTable _table;
    private readonly Func<byte[], byte[]> _container;
    private readonly TimeProvider _clock;

    // The disk's 512-byte sectors that are missing, by their places in the volume.
    private readonly IReadOnlySet<int> _missing;

    // The entry that holds each directory, by its first cluster; null until something asks.
    private Dictionary<int, int>? _holders;

    private FatVolume(
        byte[] image,
        FatShape shape,
        FatMedium medium,
        Func<byte[], byte[]> container,
        TimeProvider clock,
        IReadOnlySet<int> missing)
    {
        _image = image;
        _shape = shape;
        _medium = medium;
        _table = new(image, shape);
        _container = container;
        _clock = clock;
        _missing = missing;
        Name = Entries(Root(), labels: true).FirstOrDefault(IsLabel) is { } label
            ? Text(image.AsSpan(label.Offset, NameLength))
            : "";
    }

    /// <summary>
    ///  Reads a volume.
    /// </summary>
    /// <param name="image">The volume's bytes, copied for it.</param>
    /// <param name="medium">What it is on.</param>
    /// <param name="container">
    ///  Makes the image that a change gives of the changed bytes, or null when they are it.
    /// </param>
    /// <param name="clock">The clock that dates a change, or null for the computer's.</param>
    /// <param name="missing">
    ///  The 512-byte sectors that the disk doesn't have, by their places in the volume, or null for none.
    /// </param>
    /// <returns>The volume, or null when its boot sector and table are no such volume's.</returns>
    internal static FatVolume? Read(
        ReadOnlySpan<byte> image,
        FatMedium medium,
        Func<byte[], byte[]>? container = null,
        TimeProvider? clock = null,
        IEnumerable<int>? missing = null)
    {
        if (FatShape.Read(image, medium) is not { } shape) { return null; }
        long sectors = shape.Length / DiskSector;
        HashSet<int> within = [.. (missing ?? []).Where(sector => sector < sectors)];
        return new(image.ToArray(), shape, medium, container ?? (changed => changed), clock ?? TimeProvider.System, within);
    }

    /// <summary>
    ///  The name of the file system of an MSX's disk, which MSX-DOS and Disk BASIC format.
    /// </summary>
    internal const string Msx = "MSX-DOS";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An MSX's disks have the 12-bit tables of an Atari ST's, and are told by the jump to itself, <c>$EB $FE $90</c>, that
    ///   the MSX's ROM starts a boot sector with.
    ///  </para>
    /// </remarks>
    public string FileSystem => _shape.IsWide
        ? "FAT16"
        : _image is [0xEB, 0xFE, 0x90, ..] ? Msx : "FAT12";

    /// <inheritdoc/>
    public string Name { get; }

    /// <inheritdoc/>
    public VolumeSpace? Space => new(_table.FreeClusters, _shape.Clusters, _shape.ClusterSize, "clusters");

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems
    {
        get
        {
            List<string> problems = [];
            if (_missing.Count != 0)
            {
                problems.Add($"The disk lacks sectors of the volume, which read as zeros: {_missing.Count:N0}.");
            }

            if (!_table.IsWhole)
            {
                problems.Add("The two copies of the file allocation table differ. The last is read.");
            }

            return problems;
        }
    }

    /// <inheritdoc/>
    public bool HasAppleTypes => false;

    /// <inheritdoc/>
    public bool KeepsCase => false;

    /// <inheritdoc/>
    public string Listed(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        return path.Replace('\\', '/').ToUpperInvariant();
    }

    /// <inheritdoc/>
    public string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return number == 1 && IsName(name) ? name : s_names.Fit(name, number);
    }

    /// <inheritdoc/>
    public IReadOnlyList<MediaFile> List(string directory = "")
    {
        string path = PathOf(directory);
        return
        [
            .. Parts(DirectoryAt(path))
                .Select(item => Info(item.Entry, path.Length == 0 ? item.Part : $"{path}/{item.Part}"))
        ];
    }

    private MediaFile Info(FatEntry entry, string path)
    {
        List<int> chain = _table.Follow(entry.Cluster, out string? problem);
        return new(
            entry.Name,
            path,
            entry.IsDirectory ? "DIR" : "",
            entry.IsDirectory ? null : entry.Length,
            entry.IsDirectory,
            entry.IsLocked,
            Sectors: chain.Count,
            Hidden: (entry.Attributes & (FatAttributes.Hidden | FatAttributes.System)) != 0,
            Modified: entry.Modified,
            Problem: ProblemOf(entry, chain, problem));
    }

    /// <inheritdoc/>
    public byte[] Read(string path)
    {
        FatEntry entry = Require(PathOf(path));
        if (entry.IsDirectory) { throw new InvalidDataException($"'{path}' is a directory."); }
        List<int> chain = _table.Follow(entry.Cluster, out string? problem);
        if (ProblemOf(entry, chain, problem) is { } damage)
        {
            throw new InvalidDataException($"'{path}' does not read. {damage}");
        }

        byte[] contents = new byte[entry.Length];
        for (int at = 0; at < contents.Length; at += _shape.ClusterSize)
        {
            int length = Math.Min(_shape.ClusterSize, contents.Length - at);
            Cluster(chain[at / _shape.ClusterSize])[..length].CopyTo(contents.AsSpan(at));
        }

        return contents;
    }

    /// <inheritdoc/>
    public HostFile Export(string path) => new(HostFile.SafeName(Require(PathOf(path)).Name), Read(path));

    /// <inheritdoc/>
    public byte[] Write(
        string path,
        ReadOnlySpan<byte> contents,
        MediaFileOptions? options = null,
        bool overwrite = false)
    {
        options ??= new();
        if (options.Type is not null || options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A file here has no type or address.", nameof(options));
        }

        FatVolume work = Copy();
        (FatEntry? holder, string name, FatEntry? existing) = work.Place(path);
        if (existing is not null)
        {
            MediaFileRules.Exists(Info(existing, PathOf(path)), overwrite);
            work._table.Release(work.Own(existing));
        }

        List<int> chain = work.Take((contents.Length + _shape.ClusterSize - 1) / _shape.ClusterSize, existing);
        work._table.Link(chain);
        for (int i = 0; i < chain.Count; i++)
        {
            Span<byte> cluster = work.Cluster(chain[i]);
            ReadOnlySpan<byte> part = contents[(i * _shape.ClusterSize)..];
            if (part.Length > cluster.Length) { part = part[..cluster.Length]; }
            part.CopyTo(cluster);
            cluster[part.Length..].Clear();
        }

        Span<byte> entry = existing is null ? work.NewEntry(holder, name) : work.EntryAt(existing.Offset);
        FatAttributes attributes = (FatAttributes)entry[AttributesAt] | FatAttributes.Changed;
        if (options.Locked) { attributes |= FatAttributes.ReadOnly; }
        entry[AttributesAt] = (byte)attributes;
        Put(entry, ClusterAt, chain.Count == 0 ? 0 : chain[0]);
        BinaryPrimitives.WriteInt32LittleEndian(entry[LengthAt..], contents.Length);
        Stamp(entry);
        return _container(work._image);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A directory is deleted only when it is empty, as GEMDOS does.
    ///  </para>
    /// </remarks>
    public byte[] Delete(string path)
    {
        FatVolume work = Copy();
        FatEntry entry = work.Changeable(path);
        if (entry.IsDirectory && work.Entries(work.Directory(entry)).Any())
        {
            throw new IOException($"The directory '{entry.Name}' is not empty.");
        }

        work._table.Release(work.Own(entry));
        work.EntryAt(entry.Offset)[0] = Deleted;
        return _container(work._image);
    }

    /// <inheritdoc/>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        CheckName(name);
        FatVolume work = Copy();
        FatEntry entry = work.Changeable(path);
        string parent = ParentOf(PathOf(path)).Parent;
        if (work.Entries(work.DirectoryAt(parent))
            .Any(other => other.Offset != entry.Offset && MediaFileRules.Same(other.Name, name)))
        {
            throw new IOException($"The directory already has '{name.ToUpperInvariant()}'.");
        }

        PutName(work.EntryAt(entry.Offset), name);
        return _container(work._image);
    }

    /// <inheritdoc/>
    public byte[] SetLocked(string path, bool locked)
    {
        FatVolume work = Copy();
        string clean = PathOf(path);
        FatEntry entry = work.Require(clean);
        work.OwnHolder(work.HolderAt(ParentOf(clean).Parent));
        if (entry.IsDirectory) { throw new IOException($"'{entry.Name}' is a directory, which has no lock."); }
        work.EntryAt(entry.Offset)[AttributesAt] = (byte)(locked
            ? entry.Attributes | FatAttributes.ReadOnly
            : entry.Attributes & ~FatAttributes.ReadOnly);

        return _container(work._image);
    }

    /// <inheritdoc/>
    public byte[] MakeDirectory(string path)
    {
        FatVolume work = Copy();
        (FatEntry? holder, string name, FatEntry? existing) = work.Place(path);
        if (existing is not null) { throw new IOException($"The volume already has '{existing.Name}'."); }
        List<int> chain = work.Take(1);
        work._table.Link(chain);
        Span<byte> cluster = work.Cluster(chain[0]);
        cluster.Clear();

        // Its first two entries are its own and its parent's, whose cluster is 0 when that is the root.
        PutDirectory(cluster, ".", chain[0]);
        PutDirectory(cluster[FatShape.EntrySize..], "..", holder?.Cluster ?? 0);
        PutDirectory(work.NewEntry(holder, name), name, chain[0]);
        return _container(work._image);
    }

    /// <inheritdoc/>
    public SectorMap Map()
    {
        SectorMapBuilder map = new(_shape.Sectors);
        for (int sector = 0; sector < _shape.FirstData; sector++)
        {
            map.Mark(sector, sector < _shape.Reserved ? SectorKind.System : SectorKind.Directory);
        }

        int end = _shape.FirstData + (_shape.Clusters * _shape.ClusterSectors);
        for (int sector = end; sector < _shape.Sectors; sector++)
        {
            map.Mark(sector, SectorKind.Outside);
        }

        foreach (int cluster in _table.All())
        {
            SectorKind used = _table.IsBad(cluster) ? SectorKind.System : SectorKind.Used;
            foreach (int sector in SectorsOf(cluster))
            {
                map.Mark(sector, _table.IsFree(cluster) ? SectorKind.Free : used);
            }
        }

        foreach ((FatEntry entry, string path) in Tree())
        {
            IReadOnlyList<string> file = [path];
            foreach (int cluster in _table.Follow(entry.Cluster, out _))
            {
                foreach (int sector in SectorsOf(cluster)) { map.Claim(sector, file); }
            }
        }

        return new("sector", HasTracks: false, PerTrack: 16, First: 0, _shape.SectorSize, map.Build());
    }

    /// <inheritdoc/>
    public byte[] ReadSector(int index)
    {
        SectorFiles.CheckSector(index, _shape.Sectors);
        return _image.AsSpan(index * _shape.SectorSize, _shape.SectorSize).ToArray();
    }

    /// <inheritdoc/>
    public byte[] WriteSector(int index, ReadOnlySpan<byte> contents)
    {
        SectorFiles.CheckSector(index, _shape.Sectors);
        SectorFiles.CheckSize(contents.Length, _shape.SectorSize);
        byte[] changed = [.. _image];
        contents.CopyTo(changed.AsSpan(index * _shape.SectorSize));
        return _container(changed);
    }

    private IEnumerable<int> SectorsOf(int cluster) =>
        Enumerable.Range(_shape.Place(cluster) / _shape.SectorSize, _shape.ClusterSectors);

    private Span<byte> Cluster(int cluster) => _image.AsSpan(_shape.Place(cluster), _shape.ClusterSize);

    private Span<byte> EntryAt(int offset) => _image.AsSpan(offset, FatShape.EntrySize);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only a hard disk's partition with a table of 16-bit entries can be resized. One with sectors of more than 512
    ///   bytes stays a big one, of 16 MB or more.
    ///  </para>
    /// </remarks>
    public long LeastLength
    {
        get
        {
            CheckWhole();
            if (!CanResize) { return _shape.Length; }
            int last = _table.All().Where(cluster => !_table.IsFree(cluster)).DefaultIfEmpty(FatShape.FirstCluster).Max();
            long least = _shape.Place(last) + (long)_shape.ClusterSize;
            const long Big = (long)AhdiPartitionTable.BigPartition * DiskSector;
            return _shape.SectorSize == DiskSector ? least : Math.Max(least, Math.Min(Big, _shape.Length));
        }
    }

    /// <inheritdoc/>
    public long MostLength => CanResize
        ? Math.Max(_shape.Length, (long)FatFormatter.MostSectors * _shape.SectorSize)
        : _shape.Length;

    private bool CanResize => _medium == FatMedium.Partition && _shape.IsWide;

    /// <inheritdoc/>
    public byte[] Resize(long length)
    {
        if (length % DiskSector != 0 || length < LeastLength || length > Math.Min(MostLength, Array.MaxLength))
        {
            throw new ArgumentOutOfRangeException(nameof(length), $"The volume cannot have {length:N0} bytes.");
        }

        // The tables stay as they are where they have room, or else what follows them moves by what they need.
        byte[] image = new byte[length];
        FatShape shape = _shape with { Sectors = (int)(length / _shape.SectorSize) };
        while (CanResize && shape.TableSectors * shape.SectorSize < (shape.Clusters + FatShape.FirstCluster) * 2)
        {
            shape = shape with { TableSectors = shape.TableSectors + 1 };
        }

        // Where longer tables would take more than the volume grows by, it stays as it is, with room after it.
        if (shape == _shape || (length > _shape.Length && shape.Clusters < _shape.Clusters))
        {
            _image.AsSpan(0, (int)_shape.Length).CopyTo(image);
            return image;
        }

        _image.AsSpan(0, _shape.Reserved * _shape.SectorSize).CopyTo(image);
        Span<byte> boot = image.AsSpan(0, DiskSector);
        bool isRun = AhdiPartitionTable.IsRun(boot);
        Put(boot, 0x13, shape.Sectors);
        Put(boot, 0x16, shape.TableSectors);
        AhdiPartitionTable.Seal(boot, isRun);

        // What is past the last cluster's entry is nobody's, so it can be anything.
        int clusters = Math.Min(shape.Clusters, _shape.Clusters);
        for (int table = 0; table < shape.Tables; table++)
        {
            _image.AsSpan((_shape.Reserved + (table * _shape.TableSectors)) * _shape.SectorSize, (clusters + FatShape.FirstCluster) * 2)
                .CopyTo(image.AsSpan((shape.Reserved + (table * shape.TableSectors)) * shape.SectorSize));
        }

        _image.AsSpan(_shape.Root, _shape.Place(FatShape.FirstCluster + clusters) - _shape.Root).CopyTo(image.AsSpan(shape.Root));
        return image;
    }

    // Refuses a volume whose files lead to clusters that are free, or past the end, where a new size could put others.
    private void CheckWhole()
    {
        _ = Copy();
        foreach ((FatEntry entry, string path) in Tree())
        {
            _ = _table.Follow(entry.Cluster, out string? problem);
            if (problem is not null)
            {
                throw new InvalidDataException($"The volume is damaged, so it is not resized. '{path}' does not read: {problem}");
            }
        }
    }

    // The volume to make a change in, unless this one is damaged.
    private FatVolume Copy() => Problems is [string problem, ..]
        ? throw new InvalidDataException($"The volume is damaged, so it is not changed. {problem}")
        : new((byte[])_image.Clone(), _shape, _medium, _container, _clock, _missing);

    private string PathOf(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        return MediaFileRules.Clean(Listed(path));
    }

    private static (string Parent, string Name) ParentOf(string path)
    {
        int slash = path.LastIndexOf('/');
        return slash < 0 ? ("", path) : (path[..slash], path[(slash + 1)..]);
    }

    // Why an entry does not read, or null.
    private string? ProblemOf(FatEntry entry, List<int> chain, string? problem)
    {
        if (problem is not null) { return problem; }
        foreach (int cluster in chain)
        {
            int first = _shape.Place(cluster) / DiskSector;
            if (Enumerable.Range(first, _shape.ClusterSize / DiskSector).Any(_missing.Contains))
            {
                return $"Its cluster {cluster} has a sector that is not on the disk.";
            }
        }

        if (entry.IsDirectory)
        {
            if (chain.Count == 0) { return "It has no cluster for its entries."; }
            return Holds(entry) ? null : "It leads to a directory that is already another's.";
        }

        long needed = (entry.Length + _shape.ClusterSize - 1) / _shape.ClusterSize;
        return chain.Count < needed ? $"Its length needs {needed} clusters, and it has {chain.Count}." : null;
    }

    private static bool IsLabel(FatEntry entry) =>
        (entry.Attributes & (FatAttributes.Label | FatAttributes.Directory)) == FatAttributes.Label;

    // Where the root directory's entries are, in the volume's bytes.
    private List<int> Root() =>
    [
        .. Enumerable.Range(0, _shape.RootEntries).Select(index => _shape.Root + (index * FatShape.EntrySize))
    ];

    // Where a directory's entries are.
    private List<int> Directory(FatEntry entry)
    {
        List<int> chain = _table.Follow(entry.Cluster, out string? problem);
        if (ProblemOf(entry, chain, problem) is { } damage)
        {
            throw new InvalidDataException($"The directory '{entry.Name}' does not read. {damage}");
        }

        return [.. chain.SelectMany(Slots)];
    }

    private IEnumerable<int> Slots(int cluster) => Enumerable
        .Range(0, _shape.ClusterSize / FatShape.EntrySize)
        .Select(index => _shape.Place(cluster) + (index * FatShape.EntrySize));

    private List<int> DirectoryAt(string path) => HolderAt(path) is { } holder ? Directory(holder) : Root();

    // The entry of the directory at a path, or null for the root.
    private FatEntry? HolderAt(string path)
    {
        if (path.Length == 0) { return null; }
        FatEntry? holder = null;
        foreach (string part in path.Split('/'))
        {
            holder = Find(holder is null ? Root() : Directory(holder), part)?.Entry
                ?? throw new FileNotFoundException($"The volume has no directory '{path}'.", path);

            if (!holder.IsDirectory) { throw new FileNotFoundException($"'{part}' is a file, not a directory.", path); }
        }

        return holder;
    }

    private (FatEntry Entry, string Part)? Find(List<int> directory, string part)
    {
        foreach ((FatEntry entry, string own) in Parts(directory))
        {
            if (MediaFileRules.Same(own, part)) { return (entry, own); }
        }

        return null;
    }

    private FatEntry Require(string path)
    {
        (string parent, string name) = ParentOf(path);
        return Find(DirectoryAt(parent), name)?.Entry
            ?? throw new FileNotFoundException($"The volume has no file '{path}'.", path);
    }

    // Where a new file or directory goes, and what has its name there.
    private (FatEntry? Holder, string Name, FatEntry? Existing) Place(string path)
    {
        string clean = PathOf(path);
        if (clean.Length == 0) { throw new ArgumentException("A file name is required.", nameof(path)); }
        (string parent, string name) = ParentOf(clean);
        FatEntry? holder = HolderAt(parent);
        FatEntry? existing = Find(holder is null ? Root() : Directory(holder), name)?.Entry;
        if (existing is null) { CheckName(name); }
        OwnHolder(holder);
        return (holder, name, existing);
    }

    private FatEntry Changeable(string path)
    {
        string clean = PathOf(path);
        if (clean.Length == 0) { throw new FileNotFoundException("The volume's root is not a file.", path); }
        FatEntry entry = Require(clean);
        if (entry.IsLocked) { throw new IOException($"'{entry.Name}' is locked."); }
        OwnHolder(HolderAt(ParentOf(clean).Parent));
        return entry;
    }

    // Refuses a change in a directory that shares a cluster, as its entries can be another file's contents.
    private void OwnHolder(FatEntry? holder)
    {
        if (holder is not null) { _ = Own(holder); }
    }

    // Finds free clusters for a file, none of which another leads to. The one it replaces has given its own back.
    private List<int> Take(int count, FatEntry? replaced = null)
    {
        HashSet<int> kept =
        [
            .. Tree()
                .Where(item => item.Entry.Offset != replaced?.Offset)
                .SelectMany(item => _table.Reached(item.Entry.Cluster))
        ];

        return _table.Find(count, kept);
    }

    // A file's clusters, which must be no other's.
    private List<int> Own(FatEntry entry)
    {
        List<int> chain = _table.Follow(entry.Cluster, out string? problem);
        if (problem is not null)
        {
            throw new InvalidDataException($"'{entry.Name}' is damaged, so it is not changed. {problem}");
        }

        HashSet<int> own = [.. chain];
        foreach ((FatEntry other, string path) in Tree())
        {
            if (other.Offset != entry.Offset && _table.Follow(other.Cluster, out _).Any(own.Contains))
            {
                throw new InvalidDataException($"'{entry.Name}' shares a cluster with '{path}', so it is not changed.");
            }
        }

        return chain;
    }

    // Every file and directory, those in a directory that does not read aside.
    private IEnumerable<(FatEntry Entry, string Path)> Tree()
    {
        Queue<(List<int> Slots, string Path)> directories = new([(Root(), "")]);
        while (directories.TryDequeue(out (List<int> Slots, string Path) directory))
        {
            foreach ((FatEntry entry, string part) in Parts(directory.Slots))
            {
                string path = directory.Path.Length == 0 ? part : $"{directory.Path}/{part}";
                yield return (entry, path);
                if (entry.IsDirectory && Holds(entry))
                {
                    directories.Enqueue(([.. _table.Follow(entry.Cluster, out _).SelectMany(Slots)], path));
                }
            }
        }
    }

    // Whether an entry is the one that holds its directory: the first to lead there, from the root down. A damaged one
    // can lead to the directory it is in, and following it would go on for ever.
    private bool Holds(FatEntry entry)
    {
        _holders ??= Holders();
        return _holders.TryGetValue(entry.Cluster, out int offset) && offset == entry.Offset;
    }

    private Dictionary<int, int> Holders()
    {
        Dictionary<int, int> holders = [];
        Queue<List<int>> directories = new([Root()]);
        while (directories.TryDequeue(out List<int>? slots))
        {
            foreach (FatEntry entry in Entries(slots))
            {
                if (!entry.IsDirectory || !holders.TryAdd(entry.Cluster, entry.Offset)) { continue; }
                directories.Enqueue([.. _table.Follow(entry.Cluster, out _).SelectMany(Slots)]);
            }
        }

        return holders;
    }

    // A directory's entries, each with its own part of a path: its name, unless an earlier entry has it or no path can
    // hold it. No legal name has the colon that tells these apart.
    private IEnumerable<(FatEntry Entry, string Part)> Parts(List<int> directory)
    {
        HashSet<string> parts = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (FatEntry entry in Entries(directory))
        {
            bool fits = entry.Name.Length != 0 && !entry.Name.Contains('/');
            string name = fits ? entry.Name : HostFile.SafeName(entry.Name);
            string part = name;
            for (int copy = 2; !parts.Add(part); copy++) { part = $"{name}:{copy}"; }
            yield return (entry, part);
        }
    }

    // A directory's entries that are files and directories, without its own and its parent's, or with the volume's
    // name.
    private IEnumerable<FatEntry> Entries(List<int> directory, bool labels = false)
    {
        foreach (int offset in directory)
        {
            FatEntry? entry = EntryOf(offset);
            if (entry is null) { yield break; }
            byte first = _image[offset];
            bool isLongName = (entry.Attributes & FatAttributes.LongName) == FatAttributes.LongName;
            if (first is Deleted or (byte)'.' || isLongName) { continue; }
            if (labels || !IsLabel(entry)) { yield return entry; }
        }
    }

    // An entry, or null for one that was never used, which no used one follows.
    private FatEntry? EntryOf(int offset)
    {
        ReadOnlySpan<byte> entry = EntryAt(offset);
        if (entry[0] == 0) { return null; }
        string stem = Text(entry[..StemLength]);
        string extension = Text(entry[StemLength..NameLength]);
        int time = Word(entry, ModifiedAt);
        int date = Word(entry, ModifiedAt + 2);
        bool isDirectory = ((FatAttributes)entry[AttributesAt] & FatAttributes.Directory) != 0;
        return new(
            extension.Length == 0 ? stem : $"{stem}.{extension}",
            (FatAttributes)entry[AttributesAt],
            Word(entry, ClusterAt),
            isDirectory ? 0 : BinaryPrimitives.ReadUInt32LittleEndian(entry[LengthAt..]),
            Date(date, time),
            offset);
    }

    private static string Text(ReadOnlySpan<byte> bytes)
    {
        using ValueStringBuilder text = new(stackalloc char[NameLength * 3]);
        foreach (byte value in bytes.TrimEnd((byte)' '))
        {
            if (value is >= (byte)' ' and < 0x7F) { text.Append((char)value); }
            else if (value >= FirstLetter && value - FirstLetter < Letters.Length)
            {
                text.Append(Letters[value - FirstLetter]);
            }
            else { text.Append($"${value:X2}"); }
        }

        return text.ToString();
    }

    // The days since 1980 as 7 bits of years, 4 of the month and 5 of the day, and the time as 5 of the hour, 6 of the
    // minute and 5 of two seconds.
    private static DateTime? Date(int date, int time)
    {
        (int year, int month, int day) = (1980 + (date >> 9), (date >> 5) & 15, date & 31);
        (int hour, int minute, int second) = (time >> 11, (time >> 5) & 63, (time & 31) * 2);
        bool isDate = month is >= 1 and <= 12 && day >= 1 && day <= DateTime.DaysInMonth(year, month);
        return isDate && hour < 24 && minute < 60 && second < 60
            ? new(year, month, day, hour, minute, second)
            : null;
    }

    private void Stamp(Span<byte> entry)
    {
        DateTime now = _clock.GetLocalNow().DateTime;
        Put(entry, ModifiedAt, (now.Hour << 11) | (now.Minute << 5) | (now.Second / 2));
        Put(entry, ModifiedAt + 2, (Math.Clamp(now.Year - 1980, 0, 127) << 9) | (now.Month << 5) | now.Day);
    }

    private void PutDirectory(Span<byte> entry, string name, int cluster)
    {
        PutName(entry, name);
        entry[AttributesAt] = (byte)FatAttributes.Directory;
        Put(entry, ClusterAt, cluster);
        Stamp(entry);
    }

    // Takes an entry of a directory for a new file: a deleted one's, or the first never used, or in a directory other
    // than the root one in a new cluster.
    private Span<byte> NewEntry(FatEntry? holder, string name)
    {
        List<int> directory = holder is null ? Root() : Directory(holder);
        int index = directory.FindIndex(offset => _image[offset] is 0 or Deleted);
        if (index < 0)
        {
            if (holder is null) { throw new IOException($"The root directory is full ({_shape.RootEntries} files)."); }
            int added = Take(1)[0];
            Cluster(added).Clear();
            _table.Link([.. _table.Follow(holder.Cluster, out _), added]);
            index = directory.Count;
            directory.AddRange(Slots(added));
        }
        else if (_image[directory[index]] == 0 && index + 1 < directory.Count)
        {
            // What follows the last entry need not have been cleared.
            _image[directory[index + 1]] = 0;
        }

        Span<byte> entry = EntryAt(directory[index]);
        entry.Clear();
        PutName(entry, name);
        return entry;
    }

    private static void PutName(Span<byte> entry, string name)
    {
        entry[..NameLength].Fill((byte)' ');
        string upper = name.ToUpperInvariant();

        // A directory's own first two entries are named for periods alone.
        int mark = upper[0] == '.' ? -1 : upper.IndexOf('.', StringComparison.Ordinal);
        Encoding.ASCII.GetBytes(mark < 0 ? upper : upper.AsSpan(0, mark), entry);
        if (mark >= 0) { Encoding.ASCII.GetBytes(upper.AsSpan(mark + 1), entry[StemLength..]); }
    }

    private static bool IsNameCharacter(char character) =>
        char.IsAsciiLetterOrDigit(character) || Punctuation.Contains(character, StringComparison.Ordinal);

    private static bool IsName(string name)
    {
        string[] parts = name.Split('.');
        return parts.Length <= 2
            && parts[0].Length is >= 1 and <= StemLength
            && (parts.Length == 1 || parts[1].Length is >= 1 and <= NameLength - StemLength)
            && parts.All(part => part.All(IsNameCharacter));
    }

    private static void CheckName(string name)
    {
        if (!IsName(name))
        {
            throw new ArgumentException(
                $"'{name}' is not a file's name here: 1 to 8 letters, digits and {Punctuation}, and up to 3 more after "
                    + "a period.",
                nameof(name));
        }
    }

    private static int Word(ReadOnlySpan<byte> bytes, int offset) =>
        BinaryPrimitives.ReadUInt16LittleEndian(bytes[offset..]);

    private static void Put(Span<byte> bytes, int offset, int value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(bytes[offset..], (ushort)value);
}
