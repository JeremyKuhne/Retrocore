// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk of a Commodore drive, or a 1581's partition, whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   Program, sequential and user files are written; a relative file, whose side sectors say where its records are, is
///   only renamed, locked and deleted. A file that another system gave more than the DOS does, as GEOS does, is only
///   renamed and locked, as the DOS would lose what it has.
///  </para>
/// </remarks>
/// <param name="files">The files, which are in the order of <paramref name="entries"/>.</param>
/// <param name="entries">The files as the directory has them.</param>
/// <param name="sectors">The disk's sectors.</param>
/// <param name="layout">How the sectors are numbered.</param>
/// <param name="isBad">Whether a sector did not read, or is marked damaged.</param>
/// <param name="image">Makes the image of the disk from its new sectors.</param>
internal sealed class CommodoreFiles(
    FlatVolume files,
    IReadOnlyList<CbmDosFile> entries,
    byte[] sectors,
    CommodoreLayout layout,
    Func<int, bool> isBad,
    Func<byte[], byte[]> image) : SectorFiles(files), IRecoverableVolume
{
    private static readonly NameRule s_names = NameRule.Whole(CbmDosDisk.MaximumNameLength, CbmDosDisk.IsNameCharacter, fromLetter: false);

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name) => _ = CbmDosDisk.EncodeName(name);

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        // The DOS reads these at a name's start as commands of their own.
        string fitted = base.FitName(name, number);
        return fitted[0] == '@' || fitted == "$" ? $"-{fitted[1..]}" : fitted;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A type is <c>PRG</c>, <c>SEQ</c> or <c>USR</c>. A new file without one is sequential when its contents are text, and
    ///   otherwise a program, whose first two bytes are its address.
    ///  </para>
    /// </remarks>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A Commodore program's address is the first two bytes of its contents.", nameof(options));
        }

        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        CbmDosFile? there = index < 0 ? null : entries[index];
        if (there is not null) { CheckOwn(there, "replaced"); }
        CbmDosFileType type = options.Type is { } given
            ? Kind(given)
            : there is not null ? there.Type : KindOf(contents);

        if (!IsWritten(type))
        {
            throw new NotSupportedException($"'{path}' is not a kind of file that Retrocore writes.");
        }

        if (options.Locked) { CheckLocks(); }
        byte[] name = there is null ? CbmDosDisk.EncodeName(path) : [];
        if (contents.IsEmpty)
        {
            throw new ArgumentException("A file on a Commodore disk has at least a byte.", nameof(contents));
        }

        byte[] data = contents.ToArray();
        return Changed(disk => disk.Write(name, type, options.Locked, data, there, isBad));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        CbmDosFile file = Unlocked(path);
        CheckOwn(file, "deleted");
        return Changed(disk => disk.Delete(file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        CbmDosFile file = Unlocked(path);
        byte[] next = CbmDosDisk.EncodeName(name);
        int taken = Files.FindOther(name, Files.Require(path));
        return taken >= 0 ? throw Taken(taken) : Changed(disk => disk.Rename(file.Place, next));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        CheckLocks();
        CbmDosFile file = entries[Files.Require(path)];
        return Changed(disk => disk.SetLocked(file, locked));
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (layout.Sectors, GcrLayout.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => sectors.AsSpan(index * GcrLayout.SectorSize, GcrLayout.SectorSize).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) => image(With(sectors, index * GcrLayout.SectorSize, contents));

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Shape.Count);
        CbmDosDisk disk = CbmDosDisk.From(sectors, layout);
        int[] lengths = [.. Enumerable.Range(1, layout.Tracks).Select(layout.SectorsOn)];
        for (int track = 1; track <= layout.Tracks; track++)
        {
            for (int sector = 0; sector < lengths[track - 1]; sector++)
            {
                // A disk that a 1541 formatted has nothing on its second side, and a partition is only some of the tracks. A
                // 1571 keeps the second side's directory track.
                map.Mark(
                    layout.IndexOf(track, sector),
                    track < layout.FirstTrack || track > disk.Tracks
                        ? SectorKind.Outside
                        : layout.IsReserved(track) && track != layout.DirectoryTrack
                            ? SectorKind.Directory
                            : disk.SaysFree(track, sector) ? SectorKind.Free : SectorKind.Used);
            }
        }

        foreach (int index in disk.DirectorySectors) { map.Mark(index, SectorKind.Directory); }
        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < entries.Count; file++)
        {
            foreach (int index in disk.SectorsOf(entries[file]).Sectors)
            {
                map.Claim(index, paths[file]);
            }
        }

        // What is free on the directory's track is for more of the directory, and is not among the blocks free.
        for (int sector = 0; sector < lengths[layout.DirectoryTrack - 1]; sector++)
        {
            int index = layout.IndexOf(layout.DirectoryTrack, sector);
            if (map.KindOf(index) == SectorKind.Free)
            {
                map.MarkUnclaimed(index, SectorKind.Directory);
            }
        }

        return new("sector", HasTracks: true, PerTrack: lengths.Max(), First: 0, GcrLayout.SectorSize, map.Build())
        {
            DirectoryLink = 2,
            LinkAtStart = 2,
            FirstTrack = 1,
            TrackLengths = lengths
        };
    }

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => Changed(disk =>
    {
        foreach (int index in sectors) { disk.Mark(index, free); }
    });

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly)
    {
        CbmDosDisk disk = CbmDosDisk.From(sectors, layout);
        return entries.All(file => file.IsClosed && !file.HasMore && HasAll(disk, file, exactly));
    }

    /// <inheritdoc/>
    public override bool CanSeparate(string path) =>
        !entries[Files.Require(path)].HasMore && IsWritten(entries[Files.Require(path)].Type) && base.CanSeparate(path) && Read(path).Length != 0;

    /// <inheritdoc/>
    public IReadOnlyList<DeletedFile> Deleted()
    {
        if (Problems.Count != 0) { return []; }
        CbmDosDisk disk = CbmDosDisk.From(sectors, layout);
        return DeletedFiles.Whole(Map(), disk.DeletedEntries().Select(file => (File(disk, file), Own(disk, file))));
    }

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        CheckWhole();
        CheckEveryFile();
        DeletedFiles.Require(this, file);
        if (name is not null) { CheckNew(name); }
        string next = name ?? file.Name;
        byte[]? encoded = next == file.Path ? null : CbmDosDisk.EncodeName(next);
        CbmDosFileType type = file.Type == TypeName(CbmDosFileType.Relative) ? CbmDosFileType.Relative : Kind(file.Type);
        return Changed(disk =>
        {
            disk.Recover(disk.DeletedEntries().First(entry => entry.Place == file.Place), type);
            if (encoded is not null) { disk.Rename(file.Place, encoded); }
        });
    }

    /// <summary>
    ///  Gets a type as the drive lists it.
    /// </summary>
    /// <param name="type">The type.</param>
    /// <returns>Its name.</returns>
    internal static string TypeName(CbmDosFileType type) => type switch
    {
        CbmDosFileType.Deleted => "DEL",
        CbmDosFileType.Sequential => "SEQ",
        CbmDosFileType.Program => "PRG",
        CbmDosFileType.User => "USR",
        CbmDosFileType.Relative => "REL",
        _ => $"${(int)type:X2}"
    };

    private static IReadOnlyCollection<int> Own(CbmDosDisk disk, CbmDosFile file) => disk.SectorsOf(file).Sectors;

    // A deleted file that all is there of, or null. The entry has lost its type.
    private DeletedFile? File(CbmDosDisk disk, CbmDosFile file)
    {
        if (file.IsLine || file.HasMore || !HasAll(disk, file, exactly: true)) { return null; }
        IReadOnlyList<int> own = disk.SectorsOf(file).Sectors;
        if (own.Any(isBad)) { return null; }
        byte[] contents = disk.ReadFile(file);
        bool relative = file.Type == CbmDosFileType.Relative;
        string type = TypeName(relative ? file.Type : KindOf(contents));
        return new(
            file.Name,
            FreeName(file.Name),
            type,
            contents.Length,
            own.Count,
            file.Place,
            relative ? null : $"The disk no longer has its type. {type} is what its contents look like.");
    }

    private static bool IsWritten(CbmDosFileType type) => type is CbmDosFileType.Program or CbmDosFileType.Sequential or CbmDosFileType.User;

    // Whether a file's sectors can all be followed, and are as many as its entry counts, or no fewer.
    private static bool HasAll(CbmDosDisk disk, CbmDosFile file, bool exactly)
    {
        (IReadOnlyList<int> own, bool whole) = disk.SectorsOf(file);
        return whole && (exactly ? own.Count == file.Blocks : own.Count >= file.Blocks);
    }

    private static CbmDosFileType Kind(string type) => type.ToUpperInvariant() switch
    {
        "PRG" => CbmDosFileType.Program,
        "SEQ" => CbmDosFileType.Sequential,
        "USR" => CbmDosFileType.User,
        _ => throw new ArgumentException($"A new file on a Commodore disk is PRG, SEQ or USR, not '{type}'.", nameof(type))
    };

    /// <summary>
    ///  Gets the type of a file that says none: sequential when its contents are text, or else a program.
    /// </summary>
    /// <param name="contents">Its contents.</param>
    /// <returns>The type.</returns>
    internal static CbmDosFileType KindOf(ReadOnlySpan<byte> contents)
    {
        foreach (byte value in contents)
        {
            // PETSCII's, or ASCII's as another computer's text has it.
            bool text = value is (>= 0x20 and < 0x7F) or (>= 0xC1 and <= 0xDA) or (byte)'\r' or (byte)'\n' or (byte)'\t';
            if (!text) { return CbmDosFileType.Program; }
        }

        return CbmDosFileType.Sequential;
    }

    private static void CheckOwn(CbmDosFile file, string what)
    {
        if (file.HasMore || (what == "replaced" && (file.IsPartition || file.Type == CbmDosFileType.Relative)))
        {
            string why = file.HasMore
                ? "has more than Commodore's DOS gives a file, as one of GEOS does"
                : file.IsPartition ? "is a partition" : "is a relative file";

            throw new NotSupportedException($"'{file.Name}' {why}, so it is not {what}.");
        }
    }

    private void CheckLocks()
    {
        if (layout.HasLocks) { return; }
        throw new NotSupportedException("Commodore's DOS 1 has no locked files.");
    }

    private CbmDosFile Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.List()[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : entries[index];
    }

    private byte[] Changed(Action<CbmDosDisk> change)
    {
        CheckWhole();
        CbmDosDisk disk = CbmDosDisk.From(sectors, layout);
        change(disk);
        return image(disk.ToD64());
    }
}
