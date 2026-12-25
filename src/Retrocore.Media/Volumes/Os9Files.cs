// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk of OS-9 for the 6809, whose files and directories can be changed.
/// </summary>
/// <param name="files">The files, in the order of the disk's.</param>
/// <param name="disk">The disk.</param>
/// <param name="change">
///  Makes the image of the disk from what a change makes of its sectors, given them and what says whether one is bad.
/// </param>
/// <param name="write">Makes the image of the disk with one sector changed.</param>
internal sealed class Os9Files(
    FlatVolume files,
    Os9Disk disk,
    Func<Func<byte[], Func<int, bool>, byte[]>, byte[]> change,
    Func<int, byte[], byte[]> write) : SectorFiles(files), IDirectoryVolume, IRecoverableVolume
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string System = "OS-9";

    private const string Module = "module";
    private const string Data = "data";

    // The 5-inch disks have up to 80 tracks, and an image can leave the last ones off.
    private const int MostTracks = 96;

    private static readonly NameRule s_names = NameRule.Whole(Os9Disk.LongestName, Os9Disk.IsNameCharacter, fromLetter: true) with
    {
        InPlace = '_',
        KeepsCase = true
    };

    /// <summary>
    ///  Reads a floppy.
    /// </summary>
    /// <param name="floppy">The floppy.</param>
    /// <param name="make">Makes the image of the floppy with a change, or null when the image is only read.</param>
    /// <returns>The volume, or null when the disk is not OS-9's.</returns>
    internal static IMediaVolume? Read(FloppyDisk floppy, Func<Action<FloppyDisk>, byte[]>? make)
    {
        FloppySector? first = floppy.Cylinders == 0 ? null : floppy.Track(0, 0).FirstOrDefault(sector => sector.Sector == 1);
        Os9Shape? known = first is null ? null : Os9Disk.ShapeOf(first.Data);
        if (known is not { TrackSectors: > 0 } shape || shape.Sides > floppy.Sides) { return null; }

        // What sector 0 says of the tracks has to be so of one of them, as another system's sector could say anything.
        int longest = Enumerable.Range(0, floppy.Cylinders)
            .Max(cylinder => floppy.Track(cylinder, 0).Count(sector => sector.Data.Length == Os9Disk.SectorSize));

        if (shape.TrackSectors > longest) { return null; }
        int perTrack = shape.TrackSectors * shape.Sides;
        int tracks = (shape.Sectors + perTrack - 1) / perTrack;
        if (tracks > MostTracks) { return null; }
        (byte[] whole, IReadOnlyList<int> lacking) = NumberedSectors.Read(floppy, tracks, perTrack, Os9Disk.SectorSize, shape.Sides);
        byte[] sectors = whole[..(shape.Sectors * Os9Disk.SectorSize)];
        int missing = lacking.Count(sector => sector < shape.Sectors);
        return Read(
            sectors,
            missing,
            make is null
                ? null
                : changed => make(written => NumberedSectors.Change(
                    written,
                    sectors,
                    perTrack,
                    Os9Disk.SectorSize,
                    (bytes, isBad) => changed(bytes, isBad).CopyTo(bytes, 0),
                    shape.Sides)),
            make is null
                ? null
                : (sector, contents) => make(written => NumberedSectors.Write(written, sector, perTrack, contents, shape.Sides)));
    }

    /// <summary>
    ///  Reads a disk that is its sectors alone, by number, as a hard disk's image is.
    /// </summary>
    /// <param name="image">The image, which can go on past the disk's end.</param>
    /// <returns>The volume, or null when the image is not an OS-9 disk.</returns>
    internal static IMediaVolume? Read(byte[] image)
    {
        Os9Shape? known = image.Length < Os9Disk.SectorSize ? null : Os9Disk.ShapeOf(image.AsSpan(0, Os9Disk.SectorSize));
        if (known is not { } shape) { return null; }
        long length = (long)shape.Sectors * Os9Disk.SectorSize;
        if (length > image.Length) { return null; }
        byte[] rest = image[(int)length..];
        return Read(
            image[..(int)length],
            missing: 0,
            changed => [.. changed(image[..(int)length], _ => false), .. rest],
            (sector, contents) => With(image, sector * Os9Disk.SectorSize, contents));
    }

    private static IMediaVolume? Read(
        byte[] sectors,
        int missing,
        Func<Func<byte[], Func<int, bool>, byte[]>, byte[]>? change,
        Func<int, byte[], byte[]>? write)
    {
        if (Os9Disk.Read(sectors) is not { } disk) { return null; }
        int free = Enumerable.Range(0, disk.Shape.Sectors).Count(disk.IsFree);
        VolumeSpace space = new(free, disk.Shape.Sectors, Os9Disk.SectorSize, "sectors");
        FlatVolume volume = new(System, disk.Name, space) { HasDirectories = true };
        if (missing != 0) { volume.Report($"{missing} of the disk's sectors are missing, and read as zeros."); }
        if (disk.Root.Problem is { } problem) { volume.Report($"The root directory does not read. {problem}"); }
        if (disk.IsTangled)
        {
            volume.Report("The files have far more sectors than the disk does, so some are not read.");
        }

        foreach (Os9File file in disk.Files) { Add(volume, disk, file); }
        return change is null || write is null ? volume : new Os9Files(volume, disk, change, write);
    }

    /// <summary>
    ///  Gets the clock that files' dates come from.
    /// </summary>
    internal TimeProvider Clock { get; set; } = TimeProvider.System;

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name) => Os9Disk.CheckName(name);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new module, such as a program, gets the attributes to run it, and another file those to read and write it.
    ///  </para>
    /// </remarks>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        path = path.Trim('/');
        options ??= new();
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("An OS-9 file has no address.", nameof(options));
        }

        if (options.Type is { Length: > 0 } type && !type.Equals(TypeOf(contents), StringComparison.OrdinalIgnoreCase))
        {
            throw new ArgumentException($"An OS-9 file's type is in its contents, which here are {TypeOf(contents)}, not '{type}'.", nameof(options));
        }

        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.All[index], overwrite);
        Os9File? there = index < 0 ? null : disk.Files[index];
        if (there is { IsDirectory: true }) { throw new IOException($"'{there.Path}' is a directory."); }
        (int parent, string name) = there is null ? Place(path) : (there.Parent, there.Name);
        if (there is null) { CheckName(name); }
        byte[] data = contents.ToArray();
        return Changed((changed, now, isBad) => changed.Write(parent, name, data, options.Locked, there, now, isBad));
    }

    /// <inheritdoc/>
    public byte[] MakeDirectory(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        path = path.Trim('/');
        if (Files.Find(path) is >= 0 and int taken) { throw Taken(taken); }
        (int parent, string name) = Place(path);
        CheckName(name);
        return Changed((changed, now, isBad) => changed.MakeDirectory(parent, name, now, isBad));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        Os9File file = Unlocked(path);

        // A directory's second entry goes, and leaves the first with its files.
        bool isSecond = file is { IsDirectory: true, Problem: not null }
            && disk.Files.Append(disk.Root).Any(other => other.Descriptor == file.Descriptor && other.Problem is null);

        if (file.IsDirectory && !isSecond)
        {
            if (file.Problem is { } problem)
            {
                throw new IOException($"'{file.Path}' could have files that are not listed, so it is not deleted. {problem}");
            }

            if (disk.Files.Any(other => other.Parent == file.Descriptor))
            {
                throw new IOException($"'{file.Path}' has files, so it is not deleted.");
            }
        }

        return Changed((changed, now, _) => changed.Delete(file, now));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        Os9File file = Unlocked(path);
        CheckName(name);
        int end = file.Path.LastIndexOf('/') + 1;
        int taken = Files.FindOther(file.Path[..end] + name, Files.Require(path));
        return taken >= 0
            ? throw Taken(taken)
            : Changed((changed, now, _) => changed.Rename(file, name, now));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        Os9File file = disk.Files[Files.Require(path)];
        return file.Descriptor == 0
            ? throw new InvalidDataException($"'{file.Path}' does not read. {file.Problem}")
            : Changed((changed, _, _) => changed.SetLocked(file, locked));
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (disk.Shape.Sectors, Os9Disk.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => disk.Sector(index).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) => write(index, contents);

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(disk.Shape.Sectors);
        HashSet<int> root = [.. disk.SectorsOf(disk.Root)];
        for (int sector = 0; sector < disk.Shape.Sectors; sector++)
        {
            SectorKind kind = disk.IsFree(sector) ? SectorKind.Free : SectorKind.Used;
            if (disk.IsMap(sector) || root.Contains(sector)) { kind = SectorKind.Directory; }
            else if (disk.IsSystem(sector)) { kind = SectorKind.System; }
            map.Mark(sector, kind);
        }

        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < paths.Count; file++)
        {
            if (disk.Files[file].Descriptor == 0) { continue; }
            foreach (int sector in disk.SectorsOf(disk.Files[file])) { map.Claim(sector, paths[file]); }
        }

        return new(
            "sector",
            HasTracks: disk.Shape.TrackSectors != 0,
            Math.Max(disk.Shape.TrackSectors, 1) * disk.Shape.Sides,
            First: 0,
            Os9Disk.SectorSize,
            map.Build());
    }

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => disk.Files.All(file => file.Problem is null);

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => Changed((changed, _, _) => changed.Mark(sectors, free));

    /// <inheritdoc/>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0
        ? []
        : DeletedFiles.Whole(
            Map(),
            disk.DeletedFiles().Select(file => ((DeletedFile?)Found(file), (IReadOnlyCollection<int>)disk.SectorsOf(file))));

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        CheckWhole();
        CheckEveryFile();
        DeletedFiles.Require(this, file);
        Os9File found = disk.DeletedFiles().First(deleted => deleted.Descriptor == file.Place && deleted.Path == file.Path);
        string next = name ?? file.Name;
        CheckName(next);
        return Files.Find(Beside(found, next)) is >= 0 and int taken
            ? throw Taken(taken)
            : Changed((changed, _, _) => changed.Recover(found, next));
    }

    private static string TypeOf(ReadOnlySpan<byte> contents) => Os9Disk.IsModule(contents) ? Module : Data;

    private static void Add(FlatVolume volume, Os9Disk disk, Os9File file)
    {
        byte[]? contents = file.Problem is null && !file.IsDirectory ? disk.Contents(file) : null;
        volume.Add(
            new(
                file.Name,
                file.Path,
                file.IsDirectory ? "DIR" : contents is null ? "" : TypeOf(contents),
                file.IsDirectory ? null : file.Length,
                IsDirectory: file.IsDirectory,
                Locked: file.IsLocked && file.Descriptor != 0,
                Sectors: file.Descriptor == 0 ? null : disk.SectorsOf(file).Count,
                Modified: file.Modified,
                Problem: file.Problem),
            contents,
            file.Name);
    }

    private static string Beside(Os9File file, string name) => file.Path[..(file.Path.LastIndexOf('/') + 1)] + name;

    // Deleting writes over the first character of the name, so an X is in its place.
    private DeletedFile Found(Os9File file) => new(
        file.Path,
        DeletedFiles.FreeName(this, $"X{file.Name[1..]}", free => Files.Find(Beside(file, free)) >= 0),
        TypeOf(disk.Contents(file)),
        file.Length,
        disk.SectorsOf(file).Count,
        file.Descriptor,
        "The disk no longer has the first letter of its name.");

    // The directory that a new file goes in, by its descriptor, and the file's name there.
    private (int Parent, string Name) Place(string path)
    {
        int end = path.LastIndexOf('/');
        if (end < 0) { return (disk.Root.Descriptor, path); }
        Os9File parent = disk.Files[Files.Require(path[..end])];
        return parent is { IsDirectory: true, Problem: null }
            ? (parent.Descriptor, path[(end + 1)..])
            : throw new FileNotFoundException($"'{parent.Path}' is not a directory that reads.", path);
    }

    private Os9File Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.All[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : disk.Files[index];
    }

    private byte[] Changed(Action<Os9Disk, DateTime, Func<int, bool>> how)
    {
        CheckWhole();
        DateTime now = Clock.GetLocalNow().DateTime;
        return change((sectors, isBad) =>
        {
            Os9Disk changed = Os9Disk.Read(sectors) ?? throw new InvalidOperationException("The disk does not read again.");
            how(changed, now, isBad);
            return changed.ToSectors();
        });
    }
}
