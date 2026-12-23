// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Atari;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk of Atari DOS 2.0 or 2.5, whose files can be changed.
/// </summary>
/// <param name="files">The files, which are in the order of <paramref name="entries"/>.</param>
/// <param name="entries">The files as the directory has them.</param>
/// <param name="read">Reads the disk again, to look at or to change.</param>
/// <param name="save">Makes the image of the disk from the changed one.</param>
internal sealed class AtariFiles(
    FlatVolume files,
    IReadOnlyList<AtariDosFile> entries,
    Func<AtariDosDisk> read,
    Func<AtariDisk, byte[]> save) : SectorFiles(files), ISystemVolume, IRecoverableVolume
{
    // What DUP.SYS is: DOS's menu, which DOS.SYS loads.
    private const string MenuName = "DUP.SYS";

    private static readonly NameRule s_names = NameRule.EightAndThree('.', AtariDosDisk.IsNameCharacter, inPlace: null, fromLetter: false);

    private readonly AtariDosDisk _disk = read();

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name) => _ = AtariDosDisk.EncodeName(name);

    /// <summary>
    ///  Gets a path as the volume lists it, from one with a period and no extension.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The path as listed, or as it was given when it has no period at its end.</returns>
    internal static string Listing(string path) => path is [_, .., '.'] ? path[..^1] : path;

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        // Only the name must start with a letter: an extension can be 001.
        string fitted = base.FitName(name, number);
        return char.IsAsciiLetter(fitted[0]) ? fitted : base.FitName($"A{fitted}", number);
    }

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Type is not (null or "") || options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("An Atari DOS file has no type, and its address is in its contents.", nameof(options));
        }

        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        byte[] name = index < 0 ? AtariDosDisk.EncodeName(path) : [];
        byte[] data = contents.ToArray();
        return Changed(disk => disk.Write(name, options.Locked, data, index < 0 ? null : entries[index]));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        AtariDosFile file = Unlocked(path);
        return Changed(disk => disk.Delete(file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        AtariDosFile file = Unlocked(path);
        byte[] next = AtariDosDisk.EncodeName(name);
        int taken = Files.FindOther(name, Files.Require(path));
        return taken >= 0 ? throw Taken(taken) : Changed(disk => disk.Rename(file, next));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        AtariDosFile file = entries[Files.Require(path)];
        return Changed(disk => disk.SetLocked(file, locked));
    }

    /// <inheritdoc/>
    public IReadOnlyList<string> SystemFiles =>
    [
        .. from name in (string[])[AtariDosDisk.SystemName, MenuName]
           where Files.List().Any(file => file.Name == name)
           select name
    ];

    /// <inheritdoc/>
    public byte[] CopyBoot(IMediaVolume system)
    {
        // The same DOS.SYS runs from either density, and says of the disk what its boot sectors do.
        if (system is not AtariFiles other)
        {
            bool isAtari = system.FileSystem.StartsWith("Atari DOS 2", StringComparison.Ordinal);
            throw NewImage.OtherSystem(system, isAtari ? system.FileSystem : FileSystem);
        }

        if (!other._disk.HasSystemBoot || !other.SystemFiles.Contains(AtariDosDisk.SystemName))
        {
            throw NewImage.NoSystem(system);
        }

        return Changed(disk => disk.CopyBoot(other._disk));
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (_disk.Disk.SectorCount, _disk.Disk.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index)
    {
        // The first three have 128 bytes in double density too.
        byte[] sector = new byte[Shape.Size];
        _disk.Disk.ReadSector(index + 1, sector);
        return sector;
    }

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents)
    {
        AtariDisk disk = read().Disk;
        int size = disk.SizeOf(index + 1);
        if (contents.AsSpan(size).ContainsAnyExcept((byte)0))
        {
            throw new InvalidDataException($"Sector {index + 1} has only {size} bytes, and the rest are zeros here.");
        }

        disk.WriteSector(index + 1, contents.AsSpan(0, size));
        return save(disk);
    }

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        const int PerTrack = 18;
        const int PerEnhancedTrack = 26;
        SectorMapBuilder map = new(Shape.Count);
        for (int sector = 1; sector <= Shape.Count; sector++)
        {
            SectorKind kind = sector switch
            {
                <= AtariDosDisk.BootSectors => SectorKind.System,
                AtariDosDisk.SecondTableSector when _disk.IsEnhanced => SectorKind.Directory,
                >= AtariDosDisk.TableSector and < AtariDosDisk.FirstDirectorySector + AtariDosDisk.DirectorySectors => SectorKind.Directory,
                _ when !_disk.IsForFiles(sector) => SectorKind.Outside,
                _ => _disk.SaysFree(sector) ? SectorKind.Free : SectorKind.Used
            };

            map.Mark(sector - 1, kind);
        }

        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < entries.Count; file++)
        {
            foreach (int sector in _disk.SectorsOf(entries[file]).Sectors)
            {
                map.Claim(sector - 1, paths[file]);
            }
        }

        return new(
            "sector",
            HasTracks: false,
            _disk.IsEnhanced ? PerEnhancedTrack : PerTrack,
            First: 1,
            Shape.Size,
            map.Build());
    }

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) =>
        Changed(disk => disk.Mark(sectors.Select(index => index + 1), free));

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => entries.All(file => file.IsClosed && HasAll(file, exactly));

    /// <inheritdoc/>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0
        ? []
        : DeletedFiles.Whole(Map(), _disk.DeletedEntries.Select(file => (File(file), Own(file))));

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        CheckWhole();
        CheckEveryFile();
        DeletedFiles.Require(this, file);
        if (name is not null) { CheckNew(name); }
        string next = name ?? file.Name;
        byte[]? encoded = next == file.Path ? null : AtariDosDisk.EncodeName(next);
        return Changed(disk => disk.Recover(disk.DeletedEntries.First(entry => entry.Place == file.Place), encoded));
    }

    // The places in the map of a file's sectors.
    private IReadOnlyCollection<int> Own(AtariDosFile file) => [.. _disk.SectorsOf(file).Sectors.Select(sector => sector - 1)];

    // A deleted file that all is there of, or null.
    private DeletedFile? File(AtariDosFile file) => file.IsLine || !HasAll(file, exactly: true)
        ? null
        : new(file.Name, FreeName(file.Name), "", _disk.ReadFile(file).Length, file.Count, file.Place);

    // Whether a file's sectors can all be followed, and are as many as its entry counts, or no fewer.
    private bool HasAll(AtariDosFile file, bool exactly)
    {
        (IReadOnlyList<int> own, string? problem) = _disk.SectorsOf(file);
        return problem is null && (exactly ? own.Count == file.Count : own.Count >= file.Count);
    }

    private AtariDosFile Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.List()[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : entries[index];
    }

    private byte[] Changed(Action<AtariDosDisk> change)
    {
        CheckWhole();
        AtariDosDisk disk = read();
        change(disk);
        return save(disk.Disk);
    }
}
