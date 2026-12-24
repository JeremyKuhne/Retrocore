// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Ti99;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files of a TI-99/4A's disk, which can be changed.
/// </summary>
/// <param name="files">The files, as they are listed and read.</param>
/// <param name="directory">The disk that they are on, which no change is made to.</param>
/// <param name="save">Makes the image from changed sectors.</param>
internal sealed class Ti99Files(FlatVolume files, Ti99Directory directory, Func<byte[], byte[]> save)
    : SectorFiles(files), IRecoverableVolume
{
    private static readonly NameRule s_names = new(
        Ti99File.NameLength,
        Ti99File.NameLength,
        LongestExtension: 5,
        Mark: '/',
        Ti99Directory.IsNameCharacter,
        InPlace: '_',
        FromLetter: false);

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name) => Ti99Directory.CheckName(name);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new file with no type given is a program. The contents of any other are sectors of its records.
    ///  </para>
    /// </remarks>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        Ti99File? there = index < 0 ? null : directory.Files[index];
        byte[] data = contents.ToArray();

        Ti99FileType type = TypeOf(there, options, data);
        return Changed(changed => changed.Write(path, type, options.Locked, data, there));
    }

    /// <summary>
    ///  Gets the type that a file is written with.
    /// </summary>
    /// <param name="there">The file that it replaces, or null for a new file.</param>
    /// <param name="options">What is said of it.</param>
    /// <param name="contents">Its contents.</param>
    /// <returns>The type.</returns>
    /// <exception cref="ArgumentException">
    ///  It is no type, or the contents are not its records, or an address is given.
    /// </exception>
    internal static Ti99FileType TypeOf(Ti99File? there, MediaFileOptions options, byte[] contents)
    {
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("The address of a TI-99/4A's program is in its contents.", nameof(options));
        }

        // The type that a file has already can be one that no new file is given.
        Ti99FileType type = there?.Type ?? Ti99FileType.Program;
        if (!string.IsNullOrEmpty(options.Type) && options.Type != type.ToString())
        {
            type = Ti99FileType.Parse(options.Type);
        }

        return type.IsProgram || Ti99Records.Read(type, contents) is not null
            ? type
            : throw new ArgumentException($"The contents are not records of {type}, as a disk's sectors have them.", nameof(contents));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        Ti99File file = Unlocked(path);
        return Changed(changed => changed.Delete(file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        Ti99File file = Unlocked(path);
        CheckName(name);
        int taken = Files.FindOther(name, Files.Require(path));
        return taken >= 0 ? throw Taken(taken) : Changed(changed => changed.Rename(file, name));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        Ti99File file = directory.Files[Files.Require(path)];
        return Changed(changed => changed.SetLocked(file, locked));
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (directory.Present, Ti99Directory.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) =>
        directory.ToSectors().AsSpan(index * Ti99Directory.SectorSize, Ti99Directory.SectorSize).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) =>
        save(With(directory.ToSectors(), index * Ti99Directory.SectorSize, contents));

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        const int PerTrack = 9;
        SectorMapBuilder map = new(directory.Present);
        for (int sector = 0; sector < directory.Present; sector++)
        {
            map.Mark(
                sector,
                sector < Ti99Directory.FirstRecord
                    ? SectorKind.Directory
                    : directory.SaysFree(sector) ? SectorKind.Free : SectorKind.Used);
        }

        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < directory.Files.Count; file++)
        {
            foreach (int sector in directory.SectorsOf(directory.Files[file]))
            {
                if (sector < directory.Present) { map.Claim(sector, paths[file]); }
            }
        }

        return new("sector", HasTracks: false, PerTrack, First: 0, Ti99Directory.SectorSize, map.Build());
    }

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => Changed(changed =>
    {
        foreach (int sector in sectors) { changed.SetFree(sector, free); }
    });

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => directory.Files.All(file => directory.ProblemOf(file) is null);

    /// <inheritdoc/>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0
        ? []
        : DeletedFiles.Whole(
            Map(),
            directory.DeletedFiles.Select(file => ((DeletedFile?)File(file), (IReadOnlyCollection<int>)directory.SectorsOf(file))));

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        CheckWhole();
        CheckEveryFile();
        DeletedFiles.Require(this, file);
        if (name is not null) { CheckNew(name); }
        string next = name ?? file.Name;
        return Changed(changed => changed.Recover(
            changed.DeletedFiles.First(deleted => deleted.Place == file.Place),
            next == file.Path ? null : next));
    }

    private DeletedFile File(Ti99File file) =>
        new(file.Name, FreeName(file.Name), file.Type.ToString(), file.Length, file.Allocated + 1, file.Place);

    private Ti99File Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.List()[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : directory.Files[index];
    }

    private byte[] Changed(Action<Ti99Directory> change)
    {
        CheckWhole();
        Ti99Directory changed = Ti99Directory.Read(directory.ToSectors())
            ?? throw new InvalidOperationException("The disk does not read again.");

        change(changed);
        return save(changed.ToSectors());
    }
}
