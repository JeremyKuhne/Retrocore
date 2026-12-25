// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Lisa;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk of the Lisa's operating system, whose files and catalogs can be changed.
/// </summary>
/// <param name="files">The files, in the order of the disk's.</param>
/// <param name="disk">The disk.</param>
/// <param name="device">The disk's blocks and tags, which stay as they are.</param>
/// <param name="container">Makes the image of the disk from its changed blocks and tags.</param>
internal sealed class LisaFiles(
    FlatVolume files,
    LisaDisk disk,
    TaggedBlockDevice device,
    Func<TaggedBlockDevice, byte[]> container) : SectorFiles(files), IDirectoryVolume, IRecoverableVolume
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string System = "Lisa";

    private static readonly NameRule s_names = NameRule.Whole(LisaDisk.LongestName, LisaDisk.IsNameCharacter, fromLetter: false) with
    {
        InPlace = '_',
        KeepsCase = true
    };

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="device">Its blocks and tags.</param>
    /// <param name="format">The image's format.</param>
    /// <param name="container">Makes the image of the disk from its changed blocks and tags.</param>
    /// <returns>
    ///  The reading, whose note says so when the disk has a version that is not read, or null when it is not a Lisa's.
    /// </returns>
    internal static MediaReading? Read(TaggedBlockDevice device, string format, Func<TaggedBlockDevice, byte[]> container)
    {
        if (LisaDisk.Read(device) is not { } disk)
        {
            return LisaDisk.OtherVersion(device) is { } version
                ? new(format, [], [$"The disk has version {version} of the Lisa's file system, which is not read."])
                : null;
        }

        int free = Enumerable.Range(0, disk.Pages).Count(disk.IsFree);
        VolumeSpace space = new(free, disk.Pages, LisaDisk.PageSize, "blocks");
        FlatVolume volume = new(System, disk.Name, space) { HasDirectories = true };
        foreach (string problem in disk.Problems) { volume.Report(problem); }
        foreach (LisaFile file in disk.Files)
        {
            volume.Add(
                new(
                    file.Name,
                    file.Path,
                    file.IsCatalog ? "DIR" : TypeOf(file.Name),
                    file.IsCatalog ? null : file.Length,
                    IsDirectory: file.IsCatalog,
                    Locked: file.IsLocked,
                    Sectors: file.Hint == 0 ? null : LisaDisk.PagesOf(file).Count,
                    Modified: file.Modified,
                    Problem: file.Problem),
                file.Problem is null && !file.IsCatalog ? disk.Contents(file) : null,
                file.Name);
        }

        return new(format, [new LisaFiles(volume, disk, device, container)], []);
    }

    /// <summary>
    ///  Gets the clock that files' dates come from.
    /// </summary>
    internal TimeProvider Clock { get; set; } = TimeProvider.System;

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name) => LisaDisk.CheckName(name);

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        path = path.Trim('/');
        options ??= new();
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A Lisa file has no address.", nameof(options));
        }

        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.All[index], overwrite);
        LisaFile? there = index < 0 ? null : disk.Files[index];
        if (there is { IsCatalog: true }) { throw new IOException($"'{there.Path}' is a catalog."); }
        (int parent, string name) = there is null ? Place(path) : (there.Parent, there.Name);
        if (there is null) { CheckName(name); }
        if (options.Type is { Length: > 0 } type && !type.Equals(TypeOf(name), StringComparison.OrdinalIgnoreCase))
        {
            throw new ArgumentException($"A Lisa file has no type but the end of its name, which '{type}' is not.", nameof(options));
        }

        byte[] data = contents.ToArray();
        return Changed((changed, now) => changed.Write(parent, name, data, options.Locked, there, now));
    }

    /// <inheritdoc/>
    public byte[] MakeDirectory(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        path = path.Trim('/');
        if (Files.Find(path) is >= 0 and int taken) { throw Taken(taken); }
        (int parent, string name) = Place(path);
        CheckName(name);
        if (path.Count(character => character == '/') >= LisaDisk.DeepestCatalog)
        {
            throw new IOException($"Catalogs more than {LisaDisk.DeepestCatalog} deep are not made here.");
        }

        return Changed((changed, now) => changed.MakeCatalog(parent, name, now));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        LisaFile file = Unlocked(path);
        return file is { IsCatalog: true, Problem: null } && disk.Files.Any(other => other.Parent == file.Number)
            ? throw new IOException($"'{file.Path}' has files, so it is not deleted.")
            : Changed((changed, _) => changed.Delete(file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        LisaFile file = Unlocked(path);
        CheckName(name);
        return Files.FindOther(Beside(file, name), Files.Require(path)) is >= 0 and int taken
            ? throw Taken(taken)
            : Changed((changed, _) => changed.Rename(file, name));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        LisaFile file = disk.Files[Files.Require(path)];
        if (file.IsCatalog) { throw new NotSupportedException("A Lisa catalog has no safety switch."); }
        return file.Hint == 0
            ? throw new InvalidDataException($"'{file.Path}' does not read. {file.Problem}")
            : Changed((changed, _) => changed.SetLocked(file, locked));
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (disk.Blocks, LisaDisk.PageSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => disk.Block(index);

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents)
    {
        (TaggedBlockDevice copy, LisaDisk changed) = Copy();
        changed.SetBlock(index, contents);
        return container(copy);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every block that the file system numbers is in it. The first ones, before its own, are for the code that the Lisa
    ///   starts from.
    ///  </para>
    /// </remarks>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(disk.Blocks);
        int first = disk.FirstBlock;
        for (int block = 0; block < disk.Blocks; block++)
        {
            int page = block - first;
            SectorKind kind = SectorKind.System;
            if (page >= 0 && page < disk.Pages && !disk.IsSystem(page))
            {
                kind = disk.IsFree(page) ? SectorKind.Free : SectorKind.Used;
            }

            map.Mark(block, kind);
        }

        foreach (int page in disk.CatalogPages) { map.Mark(first + page, SectorKind.Directory); }
        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < paths.Count; file++)
        {
            foreach (int page in LisaDisk.PagesOf(disk.Files[file])) { map.Claim(first + page, paths[file]); }
        }

        return new("block", HasTracks: false, PerTrack: 16, First: 0, LisaDisk.PageSize, map.Build());
    }

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => disk.IsRead && disk.Files.All(file => file.Problem is null);

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => Changed((changed, _) => changed.Mark(sectors, free));

    /// <inheritdoc/>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0
        ? []
        : DeletedFiles.Whole(
            Map(),
            disk.DeletedFiles().Select(file => ((DeletedFile?)Found(file), (IReadOnlyCollection<int>)[.. LisaDisk.PagesOf(file).Select(page => disk.FirstBlock + page)])));

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        CheckWhole();
        CheckEveryFile();
        DeletedFiles.Require(this, file);
        LisaFile found = disk.DeletedFiles().First(deleted => deleted.Hint == file.Place);
        string next = name ?? file.Name;
        CheckName(next);
        return Files.Find(Beside(found, next)) is >= 0 and int taken
            ? throw Taken(taken)
            : Changed((changed, _) => changed.Recover(found, next));
    }

    // The end of a name, which the Workshop's programs tell files by.
    private static string TypeOf(string name)
    {
        int end = name.LastIndexOf('.') + 1;
        return end != 0 && name.Length - end is > 0 and <= 5 && name.AsSpan(end).IndexOfAnyExceptInRange('0', 'z') < 0
            ? NameRule.Capitals(name[end..])
            : "";
    }

    private static string Beside(LisaFile file, string name) => file.Path[..(file.Path.LastIndexOf('/') + 1)] + name;

    private DeletedFile Found(LisaFile file) => new(
        file.Path,
        DeletedFiles.FreeName(this, file.Name, free => Files.Find(Beside(file, free)) >= 0),
        TypeOf(file.Name),
        file.Length,
        LisaDisk.PagesOf(file).Count,
        file.Hint,
        Doubt: null);

    // The catalog that a new file goes in, by its number, and the file's name there.
    private (int Parent, string Name) Place(string path)
    {
        int end = path.LastIndexOf('/');
        if (end < 0) { return (0, path); }
        LisaFile parent = disk.Files[Files.Require(path[..end])];
        return parent is { IsCatalog: true, Problem: null }
            ? (parent.Number, path[(end + 1)..])
            : throw new FileNotFoundException($"'{parent.Path}' is not a catalog that reads.", path);
    }

    private LisaFile Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.All[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : disk.Files[index];
    }

    private (TaggedBlockDevice Device, LisaDisk Disk) Copy()
    {
        TaggedBlockDevice copy = new(device.Data, device.Tags, device.TagSize);
        return (copy, LisaDisk.Read(copy) ?? throw new InvalidOperationException("The disk does not read again."));
    }

    private byte[] Changed(Action<LisaDisk, DateTime> how)
    {
        CheckWhole();
        DateTime now = Clock.GetLocalNow().DateTime;
        (TaggedBlockDevice copy, LisaDisk changed) = Copy();
        how(changed, now);
        return container(copy);
    }
}
