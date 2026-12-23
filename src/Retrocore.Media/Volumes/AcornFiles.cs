// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Acorn;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A side of an Acorn DFS disk, whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A file goes in the first gap that holds it, as the DFS's <c>SAVE</c> puts one, so a disk can have more free sectors
///   than any file it takes. A name without a directory is in <c>$</c>, the one that the DFS starts with.
///  </para>
/// </remarks>
/// <param name="files">The files, which are in the order of <paramref name="entries"/>.</param>
/// <param name="entries">The files as the catalogue has them.</param>
/// <param name="taken">How many of the disk's sectors each file has.</param>
/// <param name="image">The side's sectors, less those that the image leaves off its end.</param>
/// <param name="sectors">The disk's sectors, as its catalogue counts them.</param>
/// <param name="catalogue">How many sectors the catalogue has, or both that Watford's DFS makes.</param>
/// <param name="isLost">Whether the image lacks a sector that it should have, or has it with a bad checksum.</param>
/// <param name="save">Makes the image from the side's sectors and how many bytes of them it must have.</param>
internal sealed class AcornFiles(
    FlatVolume files,
    IReadOnlyList<AcornDfsEntry> entries,
    IReadOnlyList<int> taken,
    byte[] image,
    int sectors,
    int catalogue,
    Func<int, bool> isLost,
    Func<byte[], int, byte[]> save) : SectorFiles(files)
{
    // The name's part after the directory. An extension is left off, as a period is what ends the directory.
    private static readonly NameRule s_names = new(
        AcornDfsFile.MaximumNameLength + 1,
        AcornDfsFile.MaximumNameLength,
        LongestExtension: 0,
        Mark: '.',
        AcornDfsFile.IsNameCharacter,
        InPlace: null,
        FromLetter: false)
    {
        KeepsCase = true
    };

    /// <summary>
    ///  Gives a path as the volume lists it, with its directory.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The path, in <c>$</c> when it names no directory.</returns>
    internal static string WithDirectory(string path)
    {
        (char directory, string name) = Parts(path);
        return $"{directory}.{name}";
    }

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name)
    {
        (char directory, string own) = Parts(name);
        new AcornDfsFile(directory, own, 0, 0, []).Validate();
    }

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        (char directory, string own) = Parts(name);
        if (!AcornDfsFile.IsNameCharacter(directory)) { own = name; }
        return (number == 1 && Takes(name)) || own.Length == name.Length
            ? base.FitName(name, number)
            : $"{directory}.{s_names.Fit(own, number)}";
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A file has no type. One replaced keeps its addresses unless others are given. An execution address that is not
    ///   given is the load address, as <c>*SAVE</c> has it, and a new file given neither has zeros, as <c>*BUILD</c> gives.
    ///  </para>
    /// </remarks>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Type is not null)
        {
            throw new ArgumentException("An Acorn DFS file has no type.", nameof(options));
        }

        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        AcornDfsFile? there = index < 0 ? null : entries[index].File;
        uint load = options.Address is { } given ? Address(given) : there?.LoadAddress ?? 0;
        uint execute = options.ExecutionAddress is { } start
            ? Address(start)
            : options.Address is null && there is not null ? there.ExecutionAddress : load;

        (char directory, string name) = there is null ? Parts(path) : (there.Directory, there.Name);
        AcornDfsFile file = new(directory, name, load, execute, contents.ToArray(), options.Locked);
        return Changed(disk =>
        {
            AcornDfsEntry entry = disk.Store(file, index);
            int end = entry.StartSector + SectorsFor(file.Data.Length);
            for (int sector = entry.StartSector; sector < end; sector++) { CheckReads(sector); }
            return end * AcornDiskImage.SectorSize;
        });
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        int index = Unlocked(path);
        return Changed(disk =>
        {
            disk.RemoveAt(index);
            return 0;
        });
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        int index = Unlocked(path);

        // A name alone leaves the file in its directory.
        (char directory, string own) = Parts(name, entries[index].File.Directory);
        CheckName($"{directory}.{own}");
        int taken = Files.FindOther($"{directory}.{own}", index);
        if (taken >= 0) { throw Taken(taken); }
        return Changed(disk =>
        {
            disk.RenameAt(index, directory, own);
            return 0;
        });
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        int index = Files.Require(path);
        return Changed(disk =>
        {
            disk.SetLockedAt(index, locked);
            return 0;
        });
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape
    {
        get
        {
            const int Track = AcornDiskImage.SectorsPerTrack;
            return ((Math.Max(sectors, SectorsFor(image.Length)) + Track - 1) / Track * Track, AcornDiskImage.SectorSize);
        }
    }

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => Whole().AsSpan(index * AcornDiskImage.SectorSize, AcornDiskImage.SectorSize).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents)
    {
        CheckReads(index);
        int needed = (index + 1) * AcornDiskImage.SectorSize;
        CheckCut(entries, needed);
        return save(With(Whole(), index * AcornDiskImage.SectorSize, contents), needed);
    }

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Shape.Count);
        for (int index = 0; index < catalogue; index++) { map.Mark(index, SectorKind.Directory); }
        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < entries.Count; file++)
        {
            int start = entries[file].StartSector;
            for (int index = 0; index < taken[file]; index++)
            {
                map.Claim(start + index, paths[file]);
            }
        }

        for (int index = sectors; index < Shape.Count; index++)
        {
            map.Mark(index, SectorKind.Outside);
        }

        return new("sector", HasTracks: true, AcornDiskImage.SectorsPerTrack, First: 0, AcornDiskImage.SectorSize, map.Build());
    }

    private static int SectorsFor(int length) => (length + AcornDiskImage.SectorSize - 1) / AcornDiskImage.SectorSize;

    // A path's directory, or another when it has none, and the name.
    private static (char Directory, string Name) Parts(string path, char directory = '$') =>
        path.Length > 1 && path[1] == '.' ? (path[0], path[2..]) : (directory, path);

    // The DFS prints an address in six digits, whose first two are $FF in the I/O processor's memory.
    private static uint Address(long given) => given is >= 0xFF0000 and <= 0xFFFFFF
        ? (uint)given | 0xFF000000
        : given is >= 0 and <= uint.MaxValue && AcornDfsFile.IsCatalogueAddress((uint)given)
            ? (uint)given
            : throw new ArgumentException($"An Acorn DFS address is $0 to $2FFFF, or $FF0000 to $FFFFFF, not ${given:X}.", nameof(given));

    private int Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.List()[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : index;
    }

    // The side with the sectors that the image leaves off.
    private byte[] Whole()
    {
        byte[] whole = new byte[Shape.Count * AcornDiskImage.SectorSize];
        image.CopyTo(whole, 0);
        return whole;
    }

    // Makes a change, which gives how many bytes of the side the image must then have.
    private byte[] Changed(Func<AcornDfsDisk, int> change)
    {
        CheckWhole();
        AcornDfsDisk disk = AcornDfsDisk.Read(image);
        int needed;
        try
        {
            needed = change(disk);
        }
        catch (InvalidOperationException exception)
        {
            throw new IOException(exception.Message, exception);
        }

        // The file that ends where the image must is the one that was written.
        CheckCut(disk.Entries.Where(entry => (entry.StartSector + SectorsFor(entry.File.Data.Length)) * AcornDiskImage.SectorSize != needed), needed);
        return save(disk.ToImage(), needed);
    }

    // Refuses to make the image longer when it cuts a file short, which would then seem whole with zeros for its end.
    private void CheckCut(IEnumerable<AcornDfsEntry> kept, int needed)
    {
        if (needed <= image.Length) { return; }
        if (kept.FirstOrDefault(entry => IsCut(entry, image.Length)) is { } cut) { throw Cut(cut); }
    }

    /// <summary>
    ///  Gets whether an image ends before a file on it does.
    /// </summary>
    /// <param name="entry">The file.</param>
    /// <param name="length">How many bytes of the file's side the image has.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsCut(AcornDfsEntry entry, int length) =>
        entry.File.Data.Length != 0 && (entry.StartSector * AcornDiskImage.SectorSize) + entry.File.Data.Length > length;

    /// <summary>
    ///  Makes the refusal of a change that would hide that a file is cut short.
    /// </summary>
    /// <param name="entry">The file.</param>
    /// <returns>The exception.</returns>
    internal static InvalidDataException Cut(AcornDfsEntry entry) =>
        new($"The image ends before {entry.File.FullName} does, so nothing is put after it. Replace or delete that file first.");

    // Refuses to write where nothing would be kept, or where a bad sector would seem good.
    private void CheckReads(int index)
    {
        if (isLost(index))
        {
            (int track, int sector) = Math.DivRem(index, AcornDiskImage.SectorsPerTrack);
            throw new InvalidDataException($"The change needs sector {sector} of track {track}, which the image lacks or has damaged, so it is not made.");
        }
    }
}
