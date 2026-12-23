// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk of the Model III's TRSDOS 1.3, whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   Names, locks and the system's files are as on an LDOS disk (<see cref="LdosFiles"/>). A new file has no date.
///  </para>
/// </remarks>
/// <param name="files">The files, which are in the order of <paramref name="entries"/>.</param>
/// <param name="entries">The files as the directory has them.</param>
/// <param name="sectors">The disk's sectors.</param>
/// <param name="image">Makes the image of the disk with a change.</param>
internal sealed class Trsdos13Files(
    FlatVolume files,
    IReadOnlyList<LdosFile> entries,
    byte[] sectors,
    Func<Action<FloppyDisk>, byte[]> image) : SectorFiles(files)
{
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
        LdosFile? there = index < 0 ? null : Own(index);
        (string name, string extension) = there is null ? LdosFiles.Parse(path) : (there.Name, there.Extension);
        byte[] data = contents.ToArray();
        return Changed((disk, bad) => Trsdos13Disk.Write(disk, name, extension, data, there, bad));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        LdosFile file = Unlocked(path);
        return Changed((disk, _) => Trsdos13Disk.Delete(disk, file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        LdosFile file = Unlocked(path);
        (string next, string extension) = LdosFiles.Parse(name);
        int taken = Files.FindOther(name, Files.Require(path));
        return taken >= 0
            ? throw Taken(taken)
            : Changed((disk, _) => Trsdos13Disk.Rename(disk, file, next, extension));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        LdosFile file = Own(Files.Require(path));
        if (locked && !file.Locked) { throw LdosFiles.NoPassword(); }
        return Changed((disk, _) =>
        {
            if (!locked) { Trsdos13Disk.Unlock(disk, file); }
        });
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (sectors.Length / LdosDisk.SectorSize, LdosDisk.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => sectors.AsSpan(index * LdosDisk.SectorSize, LdosDisk.SectorSize).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) =>
        image(disk => NumberedSectors.Write(disk, index, Trsdos13Disk.SectorsPerTrack, contents));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The files of a system disk that its directory does not name have no entries, so whatever else is in use there is
    ///   taken as theirs.
    ///  </para>
    /// </remarks>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Shape.Count);
        ReadOnlySpan<byte> table = Trsdos13Disk.Table(sectors);
        IReadOnlySet<int> reserved = Trsdos13Disk.Reserved(sectors);
        bool hasSystem = Trsdos13Disk.HasSystem(sectors);
        for (int index = 0; index < Shape.Count; index++)
        {
            map.Mark(index, Trsdos13Disk.IsUsed(table, index / Trsdos13Disk.SectorsPerGranule) ? SectorKind.Used : SectorKind.Free);
        }

        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < entries.Count; file++)
        {
            foreach (int granule in Trsdos13Disk.GranulesOf(sectors, entries[file]))
            {
                for (int sector = 0; sector < Trsdos13Disk.SectorsPerGranule; sector++)
                {
                    map.Claim((granule * Trsdos13Disk.SectorsPerGranule) + sector, paths[file]);
                }
            }
        }

        // The directory's track, the boot sector's and the system's granules, and the tracks that FORMAT found flawed.
        for (int index = 0; index < Shape.Count; index++)
        {
            if (index / Trsdos13Disk.SectorsPerTrack == sectors[1])
            {
                map.Mark(index, SectorKind.Directory);
            }
            else if (reserved.Contains(index / Trsdos13Disk.SectorsPerGranule))
            {
                map.Mark(index, SectorKind.System);
            }
            else if (Trsdos13Disk.IsFlawed(table, index / Trsdos13Disk.SectorsPerGranule))
            {
                map.MarkUnclaimed(index, SectorKind.Outside);
            }
            else if (hasSystem && map.KindOf(index) == SectorKind.Used)
            {
                map.MarkUnclaimed(index, SectorKind.System);
            }
        }

        return new("sector", HasTracks: true, Trsdos13Disk.SectorsPerTrack, First: 1, LdosDisk.SectorSize, map.Build());
    }

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => Changed((disk, _) =>
    {
        foreach (int sector in sectors)
        {
            Trsdos13Disk.Mark(disk, sector / Trsdos13Disk.SectorsPerGranule, free);
        }
    });

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => Trsdos13Disk.FollowsEveryEntry(sectors);

    /// <inheritdoc/>
    public override bool CanSeparate(string path) => !LdosChanges.IsSystem(entries[Files.Require(path)]) && base.CanSeparate(path);

    private LdosFile Own(int index) => LdosFiles.Own(Files.List()[index], entries[index]);

    private LdosFile Unlocked(string path)
    {
        LdosFile file = Own(Files.Require(path));
        return file.Locked ? throw new IOException($"'{Files.List()[Files.Require(path)].Path}' is locked.") : file;
    }

    // Changes the disk's sectors, and writes those that differ.
    private byte[] Changed(Action<byte[], Func<int, bool>> change)
    {
        CheckWhole();
        try
        {
            return image(disk => NumberedSectors.Change(disk, sectors, Trsdos13Disk.SectorsPerTrack, LdosDisk.SectorSize, change));
        }
        catch (InvalidOperationException exception)
        {
            throw new IOException(exception.Message, exception);
        }
    }
}
