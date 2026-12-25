// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk of the TRS-80 Model II's TRSDOS 1.2 or 2.0 (<see cref="Model2Disk"/>), whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   Names, locks and the system's files are as on an LDOS disk (<see cref="LdosFiles"/>). A new file has no date, and
///   records of one byte, so that it ends where its bytes do. But one that fills its sectors, and is not text, has records
///   of a sector, as BASIC's programs do; and one that is a program, as TRSDOS's <c>DUMP</c> makes them, is marked as one
///   and is whole sectors, as TRSDOS 2.0 runs no other.
///  </para>
/// </remarks>
/// <param name="files">The files, which are in the order of <paramref name="entries"/>.</param>
/// <param name="entries">The files as the directory has them.</param>
/// <param name="sectors">The disk's sectors.</param>
/// <param name="image">Makes the image of the disk with a change.</param>
internal sealed class Model2Files(
    FlatVolume files,
    IReadOnlyList<Model2File> entries,
    byte[] sectors,
    Func<Action<FloppyDisk>, byte[]> image) : SectorFiles(files)
{
    // The end of the systems' names, as other machines have a TRSDOS too.
    private const string Machine = " (Model II)";

    private readonly Model2Disk _disk = Model2Disk.Open(sectors) ?? throw new InvalidDataException("The disk has no directory.");

    /// <summary>
    ///  Reads a disk of the Model II's TRSDOS 1.2 or 2.0.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="make">Makes the image of the disk with a change, or null when the image is only read.</param>
    /// <returns>The volume, or null when the disk is not theirs.</returns>
    internal static IMediaVolume? Read(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make)
    {
        byte[] sectors = new byte[Model2Disk.Tracks * Model2Disk.SectorsPerTrack * Model2Disk.SectorSize];
        List<int> missing = [];
        for (int index = 0; index < Count; index++)
        {
            if (Find(disk, index) is { } sector)
            {
                sector.Data.CopyTo(sectors.AsSpan(index * Model2Disk.SectorSize));
            }
            else
            {
                missing.Add(index);
            }
        }

        // The name is in the first sector, and all that says where the files are on the directory's track.
        if (missing.Contains(0) || Model2Disk.Open(sectors) is not { } opened || missing.Any(index => index / Model2Disk.SectorsPerTrack == opened.Directory))
        {
            return null;
        }

        int free = Enumerable.Range(0, Model2Disk.Granules).Count(granule =>
            !opened.IsReserved(granule / Model2Disk.GranulesPerTrack) && !opened.IsUsed(granule) && !opened.IsLockedOut(granule));

        FlatVolume volume = new(
            (opened.IsOlder ? "TRSDOS 1.2" : "TRSDOS 2.0") + Machine,
            opened.Name,
            new(free, Model2Disk.Granules, Model2Disk.SectorsPerGranule * Model2Disk.SectorSize, "granules"))
        {
            Listing = LdosFiles.Listing
        };

        Trs80Volumes.ReportMissing(volume, missing);
        IReadOnlyList<Model2File> entries = opened.Files();
        foreach (Model2File file in entries)
        {
            byte[]? contents = null;
            string? problem = file.HashFits ? null : Trs80Volumes.NoHash;
            try
            {
                contents = opened.Contents(file);
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            MediaFile listed = new(
                file.FullName,
                file.FullName,
                file.Extension,
                contents?.Length ?? 0,
                Locked: file.Locked,
                Sectors: opened.GranulesOf(file).Count,
                Hidden: file.IsSystem,
                Problem: problem);

            volume.Add(listed, contents, file.FullName.Replace('/', '.'));
        }

        return make is null ? volume : new Model2Files(volume, entries, sectors, make);
    }

    private const int Count = Model2Disk.Tracks * Model2Disk.SectorsPerTrack;

    private static int Size(int index) => index < Model2Disk.SectorsPerTrack ? Model2Disk.FirstTrackSectorSize : Model2Disk.SectorSize;

    private static FloppySector? Find(FloppyDisk disk, int index)
    {
        (int track, int number) = Math.DivRem(index, Model2Disk.SectorsPerTrack);
        return disk.Track(track, 0).FirstOrDefault(sector => sector.Sector == number + 1 && sector.Data.Length == Size(index));
    }

    private static FloppySector Require(FloppyDisk disk, int index) => Find(disk, index)
        ?? throw new InvalidDataException(
            $"The disk has no sector {(index % Model2Disk.SectorsPerTrack) + 1} on track {index / Model2Disk.SectorsPerTrack}.");

    /// <inheritdoc/>
    protected override NameRule Names => LdosFiles.TrsNames;

    /// <inheritdoc/>
    protected override void CheckName(string name) => _ = LdosFiles.Parse(name);

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        LdosFiles.CheckOptions(options);
        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        Model2File? there = index < 0 ? null : Own(index);
        (string name, string extension) = there is null ? LdosFiles.Parse(path) : (there.Name, there.Extension);
        byte[] data = contents.ToArray();
        return Changed((disk, bad) => disk.Write(name, extension, data, there, bad));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        Model2File file = Unlocked(path);
        return Changed((disk, _) => disk.Delete(file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        Model2File file = Unlocked(path);
        (string next, string extension) = LdosFiles.Parse(name);
        int taken = Files.FindOther(name, Files.Require(path));
        return taken >= 0
            ? throw Taken(taken)
            : Changed((disk, _) => disk.Rename(file, next, extension));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        Model2File file = Own(Files.Require(path));
        if (locked && !file.Locked) { throw LdosFiles.NoPassword(); }
        return Changed((disk, _) =>
        {
            if (!locked) { disk.Unlock(file); }
        });
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (Count, Model2Disk.SectorSize);

    /// <inheritdoc/>
    protected override int SizeOf(int index) => Size(index);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => sectors.AsSpan(index * Model2Disk.SectorSize, Size(index)).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) => image(disk =>
    {
        FloppySector sector = Require(disk, index);
        disk.Write(sector, contents, sector.DataAddressMark);
    });

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Count);
        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int index = 0; index < Count; index++)
        {
            map.Mark(index, KindOf(index));
        }

        for (int file = 0; file < entries.Count; file++)
        {
            foreach (int granule in _disk.GranulesOf(entries[file]))
            {
                for (int sector = 0; sector < Model2Disk.SectorsPerGranule; sector++)
                {
                    map.Claim(Model2Disk.SectorOf(granule, sector), paths[file]);
                }
            }
        }

        return new("sector", HasTracks: true, Model2Disk.SectorsPerTrack, First: 1, Model2Disk.SectorSize, map.Build());
    }

    // What the disk says of a sector, but for the files.
    private SectorKind KindOf(int index)
    {
        int track = index / Model2Disk.SectorsPerTrack;
        if (track == 0) { return SectorKind.System; }
        if (_disk.IsReserved(track)) { return SectorKind.Directory; }
        if (GranuleOf(index) is not { } granule || _disk.IsLockedOut(granule)) { return SectorKind.Outside; }
        return _disk.IsUsed(granule) ? SectorKind.Used : SectorKind.Free;
    }

    // The granule that a sector is in, or null for a track's last, which is in none.
    private static int? GranuleOf(int index)
    {
        (int track, int sector) = Math.DivRem(index, Model2Disk.SectorsPerTrack);
        int granule = sector / Model2Disk.SectorsPerGranule;
        return granule < Model2Disk.GranulesPerTrack ? (track * Model2Disk.GranulesPerTrack) + granule : null;
    }

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => Changed((disk, _) =>
    {
        foreach (int granule in sectors.Select(GranuleOf).OfType<int>()) { disk.Mark(granule, free); }
    });

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => _disk.FollowsEveryEntry();

    /// <inheritdoc/>
    public override bool CanSeparate(string path) => !entries[Files.Require(path)].IsSystem && base.CanSeparate(path);

    /// <inheritdoc/>
    public override byte[] Separate(string path)
    {
        Model2File file = Unlocked(path);
        byte[] contents = Read(path);
        return Changed((disk, bad) => disk.Write(file.Name, file.Extension, contents, file, bad, isCopy: true));
    }

    // The system finds its own files by their places on the disk.
    private Model2File Own(int index) => entries[index].IsSystem
        ? throw new IOException($"'{Files.List()[index].Path}' is one of the system's files, so it is not changed.")
        : entries[index];

    private Model2File Unlocked(string path)
    {
        int index = Files.Require(path);
        Model2File file = Own(index);
        return file.Locked ? throw new IOException($"'{Files.List()[index].Path}' is locked.") : file;
    }

    // Changes the disk's sectors, and writes those that differ.
    private byte[] Changed(Action<Model2Disk, Func<int, bool>> change)
    {
        CheckWhole();
        try
        {
            return image(disk => Write(disk, change));
        }
        catch (InvalidOperationException exception)
        {
            throw new IOException(exception.Message, exception);
        }
    }

    private void Write(FloppyDisk disk, Action<Model2Disk, Func<int, bool>> change)
    {
        FloppySector[] all = [.. Enumerable.Range(0, Count).Select(index => Require(disk, index))];
        byte[] changed = [.. sectors];
        Model2Disk opened = Model2Disk.Open(changed) ?? throw new InvalidDataException("The disk has no directory.");
        change(opened, index => all[index].CrcError);
        opened.UpdateCopy();
        for (int index = 0; index < all.Length; index++)
        {
            ReadOnlySpan<byte> data = changed.AsSpan(index * Model2Disk.SectorSize, Size(index));
            if (!all[index].Data.SequenceEqual(data)) { disk.Write(all[index], data, all[index].DataAddressMark); }
        }
    }
}
