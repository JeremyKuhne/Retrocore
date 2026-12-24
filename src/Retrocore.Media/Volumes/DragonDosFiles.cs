// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A Dragon's DragonDOS disk, whose files can be changed.
/// </summary>
/// <param name="files">The files, in the order of the disk's.</param>
/// <param name="disk">The disk.</param>
/// <param name="image">Makes the image of the disk with a change.</param>
internal sealed class DragonDosFiles(
    FlatVolume files,
    DragonDosDisk disk,
    Func<Action<FloppyDisk>, byte[]> image) : SectorFiles(files), IRecoverableVolume
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string System = "DragonDOS";

    private const string Basic = "BASIC";
    private const string Machine = "machine";
    private const string Data = "data";

    private static readonly NameRule s_names = NameRule.EightAndThree('.', DragonDosDisk.IsNameCharacter, '-', fromLetter: false);

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="make">Makes the image of the disk with a change, or null when the image is only read.</param>
    /// <returns>The volume, or null when the disk is not DragonDOS's.</returns>
    internal static IMediaVolume? Read(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make)
    {
        const int DirectoryTrack = 20;
        FloppySector? map = disk.Cylinders <= DirectoryTrack
            ? null
            : disk.Track(DirectoryTrack, 0).FirstOrDefault(sector => sector.Sector == 1 && sector.Data.Length == DragonDosDisk.SectorSize);

        if (map is null || DragonDosDisk.Shape(map.Data) is not { } shape || shape.Sides > disk.Sides)
        {
            return null;
        }

        int perTrack = shape.Sides * DragonDosDisk.SideSectors;
        (byte[] sectors, IReadOnlyList<int> missing) =
            NumberedSectors.Read(disk, shape.Tracks, perTrack, DragonDosDisk.SectorSize, shape.Sides);

        if (missing.Any(sector => sector / perTrack == DirectoryTrack && sector % perTrack < DragonDosDisk.SideSectors)
            || DragonDosDisk.Read(sectors, shape.Sides) is not { } dragon)
        {
            return null;
        }

        int[] own = [.. Enumerable.Range(0, dragon.Mapped).Where(sector => !dragon.IsDirectory(sector))];
        VolumeSpace space = new(own.Count(dragon.IsFree), own.Length, DragonDosDisk.SectorSize, "sectors");
        FlatVolume volume = new(System, "", space) { Listing = Listing };

        if (missing.Count != 0)
        {
            volume.Report($"{missing.Count} of the disk's sectors are missing, and read as zeros.");
        }

        foreach (DragonDosFile file in dragon.Files) { Add(volume, dragon, file); }
        return make is null ? volume : new DragonDosFiles(volume, dragon, make);
    }

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name) => _ = DragonDosDisk.Parse(name);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A program's type and addresses are in the header that its contents start with, and not given beside them.
    ///  </para>
    /// </remarks>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A DragonDOS file has no address outside its contents.", nameof(options));
        }

        if (options.Type is { } type && !type.Equals(TypeOf(contents), StringComparison.OrdinalIgnoreCase))
        {
            throw new ArgumentException(
                $"A DragonDOS file's type is in its contents, which here are {TypeOf(contents)}, not '{type}'.",
                nameof(options));
        }

        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        DragonDosFile? there = index < 0 ? null : disk.Files[index];
        (string name, string extension) = there is null ? DragonDosDisk.Parse(path) : (there.Name, there.Extension);
        byte[] data = contents.ToArray();
        return Changed((changed, isBad) => changed.Write(name, extension, options.Locked, data, there, isBad));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        DragonDosFile file = Unlocked(path);
        return Changed((changed, _) => changed.Delete(file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        DragonDosFile file = Unlocked(path);
        (string next, string extension) = DragonDosDisk.Parse(name);
        int taken = Files.FindOther(name, Files.Require(path));
        return taken >= 0
            ? throw Taken(taken)
            : Changed((changed, _) => changed.Rename(file, next, extension));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        DragonDosFile file = disk.Files[Files.Require(path)];
        return Changed((changed, _) => changed.Protect(file, locked));
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (disk.Count, DragonDosDisk.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => disk.Sector(index).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) =>
        image(floppy => NumberedSectors.Write(floppy, index, disk.TrackSectors, contents, disk.Sides));

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(disk.Count);
        for (int sector = 0; sector < disk.Count; sector++)
        {
            SectorKind kind = disk.IsFree(sector) ? SectorKind.Free : SectorKind.Used;
            map.Mark(sector, sector >= disk.Mapped ? SectorKind.Outside : disk.IsDirectory(sector) ? SectorKind.Directory : kind);
        }

        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < paths.Count; file++)
        {
            foreach (int sector in disk.Files[file].Sectors()) { map.Claim(sector, paths[file]); }
        }

        return new("sector", HasTracks: true, disk.TrackSectors, First: 1, DragonDosDisk.SectorSize, map.Build());
    }

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => disk.Files.All(file => file.Problem is null);

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => Changed((changed, _) => changed.Mark(sectors, free));

    /// <inheritdoc/>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0
        ? []
        : DeletedFiles.Whole(
            Map(),
            disk.DeletedFiles().Select(file => (Find(file), (IReadOnlyCollection<int>)[.. file.Sectors()])));

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        CheckWhole();
        CheckEveryFile();
        DeletedFiles.Require(this, file);
        if (name is not null) { CheckNew(name); }
        string next = name ?? file.Name;
        return Changed((changed, _) =>
        {
            DragonDosFile found = changed.DeletedFiles().First(deleted => deleted.Entries[0] == file.Place);
            changed.Recover(found);
            if (next == file.Path) { return; }
            (string stem, string extension) = DragonDosDisk.Parse(next);
            changed.Rename(found, stem, extension);
        });
    }

    private DeletedFile? Find(DragonDosFile file)
    {
        if (file.Problem is not null) { return null; }
        // The last bytes of an entry that is full can be another's number, and that one a newer file's by now.
        string? doubt = file.IsFull && file.LastBytes != 0
            ? "The file may have gone on in another entry of the directory, which is gone, and then its end is too."
            : file.Entries.Count > 1
                ? "The disk no longer says whether the file goes on in another entry of the directory, but it looks as if it does."
                : null;

        return new(file.Shown, FreeName(file.Shown), TypeOf(disk.Contents(file)), file.Length, file.SectorCount, file.Entries[0], doubt);
    }

    private static string TypeOf(ReadOnlySpan<byte> contents) => !DragonDosProgram.HasHeader(contents) ? Data : contents[1] == 1 ? Basic : Machine;

    private static void Add(FlatVolume volume, DragonDosDisk disk, DragonDosFile file)
    {
        byte[]? contents = file.Problem is null ? disk.Contents(file) : null;
        bool isMachine = contents is not null && TypeOf(contents) == Machine;
        volume.Add(
            new(
                file.Shown,
                file.Shown,
                contents is null ? "" : TypeOf(contents),
                contents?.Length,
                Locked: file.IsProtected,
                Address: isMachine ? Word(contents, 2) : null,
                ExecutionAddress: isMachine ? Word(contents, 6) : null,
                Sectors: file.SectorCount,
                Problem: file.Problem),
            contents);
    }

    private static long Word(ReadOnlySpan<byte> contents, int at) => (contents[at] << 8) | contents[at + 1];

    // A path as the volume lists it, from one with a slash for the dot.
    private static string Listing(string path)
    {
        try
        {
            (string name, string extension) = DragonDosDisk.Parse(path);
            return extension.Length == 0 ? name : $"{name}.{extension}";
        }
        catch (ArgumentException)
        {
            return path;
        }
    }

    private DragonDosFile Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.List()[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : disk.Files[index];
    }

    // Changes the sectors, and writes those that differ.
    private byte[] Changed(Action<DragonDosDisk, Func<int, bool>> change)
    {
        CheckWhole();
        byte[] before = disk.All();
        return image(floppy => NumberedSectors.Change(
            floppy,
            before,
            disk.TrackSectors,
            DragonDosDisk.SectorSize,
            (sectors, isBad) =>
            {
                DragonDosDisk changed = DragonDosDisk.Read(sectors, disk.Sides)
                    ?? throw new InvalidOperationException("The disk does not read again.");

                change(changed, isBad);
                changed.ToSectors().CopyTo(sectors, 0);
            },
            disk.Sides));
    }
}
