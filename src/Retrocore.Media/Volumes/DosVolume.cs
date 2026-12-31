// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A DOS 3.3 or 3.2 volume whose files can be changed.
/// </summary>
/// <param name="files">The volume's files, in catalog order.</param>
/// <param name="disk">The disk's sectors, in DOS's order.</param>
/// <param name="sectorsPerTrack">16 or 13.</param>
/// <param name="image">Makes the image of changed sectors, in DOS's order.</param>
/// <param name="renumber">
///  Gives an image's sectors another volume number, or null when the image doesn't keep one for them.
/// </param>
internal sealed partial class DosVolume(FlatVolume files, byte[] disk, int sectorsPerTrack, Func<byte[], byte[]> image, Func<byte[], byte, byte[]>? renumber = null)
    : SectorFiles(files), ISystemVolume, IRecoverableVolume, IStartupVolume, IRenamableVolume
{
    private static readonly NameRule s_names = NameRule.Whole(DosFile.MaximumNameLength, character => character is >= ' ' and < '\x7F' and not ',', fromLetter: true);

    /// <inheritdoc/>
    public override bool HasAppleTypes => true;

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);

        // DOS pads a name with spaces, so it cannot end in one.
        path = path.TrimEnd(' ');
        options ??= new();
        if (options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A DOS file has no execution address.", nameof(options));
        }

        DosDiskEditor editor = Editor();
        int index = Files.Find(path);
        MediaFile? existing = index < 0 ? null : Files.List()[index];
        MediaFileRules.Exists(existing, overwrite);
        DosFileType type = options.Type is { } named
            ? AppleVolumes.DosType(named)
            : (DosFileType)(existing?.TypeCode ?? (int)DosFileType.Binary);

        // A binary file too damaged to give its address would lose it without a word.
        bool wasBinary = existing?.TypeCode == (int)DosFileType.Binary;
        if (type == DosFileType.Binary && wasBinary && (options.Address ?? existing?.Address) is null)
        {
            throw new ArgumentException($"The address of '{existing?.Path}' does not read, so give the new file one.", nameof(options));
        }

        byte[] stored = Stored(type, options.Address ?? existing?.Address ?? 0, contents);
        editor.Write(index < 0 ? null : index, new(path, type, stored, options.Locked));
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name)
    {
        // DOS pads a name with spaces, so none ends in one.
        _ = name.EndsWith(' ')
            ? throw new ArgumentException($"'{name}' ends in a space, which DOS does not keep.", nameof(name))
            : DosDiskLayout.EncodeName(name);
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        DosDiskEditor editor = Editor();
        editor.Delete(Unlocked(path));
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        name = name.TrimEnd(' ');
        DosDiskEditor editor = Editor();
        int index = Unlocked(path);
        int taken = Files.FindOther(name, index);
        if (taken >= 0) { throw Taken(taken); }
        editor.Rename(index, name);
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        DosDiskEditor editor = Editor();
        editor.SetLocked(Files.Require(path), locked);
        return image(editor.Disk);
    }

    private ReadOnlySpan<byte> System => disk.AsSpan(0, DosDisk.DosTrackCount * sectorsPerTrack * DosDisk.SectorSize);

    /// <inheritdoc/>
    public IReadOnlyList<string> SystemFiles => [];

    /// <inheritdoc/>
    public byte[] CopyBoot(IMediaVolume system)
    {
        // DOS is on tracks 0 to 2, which no file takes.
        ReadOnlySpan<byte> from = system is DosVolume other ? other.System : [];
        if (from.Length != System.Length) { throw NewImage.OtherSystem(system, FileSystem); }
        NewImage.CheckBoot(system, from);
        byte[] changed = [.. disk];
        from.CopyTo(changed);
        return image(changed);
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (disk.Length / DosDisk.SectorSize, DosDisk.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => disk.AsSpan(index * DosDisk.SectorSize, DosDisk.SectorSize).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) => image(With(disk, index * DosDisk.SectorSize, contents));

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Shape.Count);
        ReadOnlySpan<byte> table = disk.AsSpan(At(DosDisk.CatalogTrack, 0) * DosDisk.SectorSize, DosDisk.SectorSize);
        for (int index = 0; index < Shape.Count; index++)
        {
            // Four bytes a track, the highest sector in the first byte's top bit.
            int entry = DosDiskLayout.FreeMap + (index / sectorsPerTrack * 4);
            int bit = 16 - sectorsPerTrack + (index % sectorsPerTrack);
            bool free = entry + 1 < table.Length && (((table[entry] << 8) | table[entry + 1]) & (1 << bit)) != 0;
            map.Mark(index, free ? SectorKind.Free : SectorKind.Used);
        }

        map.Mark(At(DosDisk.CatalogTrack, 0), SectorKind.Directory);
        List<int> listing = Chain(table[1], table[2]);
        foreach (int sector in listing)
        {
            map.Mark(sector, SectorKind.Directory);
        }

        IReadOnlyList<DosCatalogEntry> catalog = DosDisk.Catalog(disk, sectorsPerTrack, out _);
        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < catalog.Count; file++)
        {
            foreach (int sector in Chain(catalog[file].Track, catalog[file].Sector))
            {
                map.Claim(sector, paths[file], isContents: false);
                ReadOnlySpan<byte> list = disk.AsSpan(sector * DosDisk.SectorSize, DosDisk.SectorSize);
                for (int pair = DosDiskLayout.FirstPair; pair < list.Length; pair += 2)
                {
                    if ((list[pair] | list[pair + 1]) != 0)
                    {
                        map.Claim(At(list[pair], list[pair + 1]), paths[file]);
                    }
                }
            }
        }

        // DOS is on tracks 0 to 2, but a disk without it can give them to files.
        for (int index = 0; index < DosDisk.DosTrackCount * sectorsPerTrack; index++)
        {
            if (map.KindOf(index) == SectorKind.Used) { map.MarkUnclaimed(index, SectorKind.System); }
        }

        return new("sector", HasTracks: true, sectorsPerTrack, First: 0, DosDisk.SectorSize, map.Build())
        {
            DirectoryLink = 3,
            Parts = Parts(map, listing)
        };
    }

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free)
    {
        DosDiskEditor editor = Editor();
        foreach (int sector in sectors) { editor.Mark(sector, free); }
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A sector of the catalog's track that is in use for nothing can be one that the catalog no longer leads to.
    ///  </para>
    /// </remarks>
    public override bool KnowsEveryFile(bool exactly)
    {
        const int Catalog = DosDisk.CatalogTrack;
        return Editor().FollowsEveryFile(exactly)
            && !VolumeCheck.Lost(Map()).Any(sector => sector / sectorsPerTrack == Catalog);
    }

    /// <inheritdoc/>
    public override bool CanSeparate(string path) => KnowsEveryFile(exactly: false) && Editor().SharesSectors(Files.Require(path));

    /// <inheritdoc/>
    public override byte[] Separate(string path)
    {
        CheckEveryFile();
        DosDiskEditor editor = Editor();
        editor.Separate(Files.Require(path));
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0
        ? []
        : DeletedFiles.Whole(Map(), Editor().Deleted().Select(found => (found.IsWhole ? File(found.Entry) : null, found.Sectors)));

    private DeletedFile File(DosCatalogEntry entry) =>
        new(entry.Name, FreeName(entry.Name), AppleVolumes.Type(entry.Type).Letter, Length: null, entry.Sectors, entry.Place);

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        DosDiskEditor editor = Editor();
        DeletedFiles.Require(this, file);
        string next = name?.TrimEnd(' ') ?? file.Name;
        if (name is not null) { CheckNew(next); }
        editor.Recover(file.Place, next == file.Path ? null : next);
        return image(editor.Disk);
    }

    // A sector's place, or -1 when the disk has none there.
    private int At(int track, int sector) =>
        sector < sectorsPerTrack && ((track + 1) * sectorsPerTrack) <= Shape.Count ? (track * sectorsPerTrack) + sector : -1;

    // The sectors that lead on from one, each naming the next, as far as they can be followed.
    private List<int> Chain(int track, int sector)
    {
        List<int> chain = [];
        while (track != 0 && At(track, sector) is >= 0 and int at && !chain.Contains(at))
        {
            chain.Add(at);
            (track, sector) = (disk[(at * DosDisk.SectorSize) + 1], disk[(at * DosDisk.SectorSize) + 2]);
        }

        return chain;
    }

    private DosDiskEditor Editor() => Problems.Count == 0
        ? new(disk, sectorsPerTrack)
        : throw new InvalidDataException($"The disk is damaged, so it is not changed. {Problems[0]}");

    // A file's place in the catalog, unless it is locked.
    private int Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.List()[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : index;
    }

    // Contents as DOS stores them: a binary file's after its address and length, a program's after its length.
    private static byte[] Stored(DosFileType type, long address, ReadOnlySpan<byte> contents)
    {
        bool binary = type == DosFileType.Binary;
        if (!binary && type is not (DosFileType.AppleSoft or DosFileType.IntegerBasic)) { return contents.ToArray(); }
        if (contents.Length > 0xFFFF)
        {
            throw new ArgumentException("A DOS program or binary file holds at most 65,535 bytes.", nameof(contents));
        }

        byte[] length = [(byte)contents.Length, (byte)(contents.Length >> 8)];
        if (!binary) { return [.. length, .. contents]; }
        return address is >= 0 and <= 0xFFFF
            ? [(byte)address, (byte)(address >> 8), .. length, .. contents]
            : throw new ArgumentException("A DOS file's address is 0 to 65,535.", nameof(address));
    }
}
