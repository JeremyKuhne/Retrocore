// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  An LDOS, TRSDOS 6 or LS-DOS disk, whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A name is <c>NAME/EXT</c>, and may be given as <c>NAME.EXT</c>. A locked file is one with a password that someone
///   needs to delete it, so a file can be unlocked but not locked. The system's own files, which it finds by their
///   places on the disk, are not changed.
///  </para>
/// </remarks>
/// <param name="files">The files, which are in the order of <paramref name="entries"/>.</param>
/// <param name="entries">The files as the directory has them.</param>
/// <param name="disk">The disk they are on.</param>
/// <param name="image">Makes the image of the disk with a change.</param>
internal sealed class LdosFiles(
    FlatVolume files,
    IReadOnlyList<LdosFile> entries,
    LdosLayout disk,
    Func<Action<FloppyDisk>, byte[]> image) : SectorFiles(files), IRecoverableVolume
{
    // Where the GAT says which granules are locked out, and the cylinders it says that of.
    private const int LockedOut = 0x60;

    /// <summary>
    ///  The names that a TRS-80's systems take.
    /// </summary>
    internal static readonly NameRule TrsNames = NameRule.EightAndThree('/', char.IsAsciiLetterOrDigit, inPlace: null, fromLetter: true);

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        CheckOptions(options);
        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        byte[] data = contents.ToArray();
        if (index >= 0)
        {
            LdosFile file = Own(index);
            return Changed(layout => LdosChanges.Replace(layout, file, data));
        }

        (string name, string extension) = Parse(path);
        return Changed(layout => LdosChanges.Add(layout, name, extension, data));
    }

    /// <summary>
    ///  Refuses options that a TRS-80 file has no place for.
    /// </summary>
    /// <param name="options">The options, or null for none.</param>
    internal static void CheckOptions(MediaFileOptions? options)
    {
        if (options is null) { return; }
        if (options.Type is not null || options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A TRS-80 file has no type but its extension, and no address outside its contents.", nameof(options));
        }

        if (options.Locked) { throw NoPassword(); }
    }

    /// <inheritdoc/>
    protected override NameRule Names => TrsNames;

    /// <inheritdoc/>
    protected override void CheckName(string name) => _ = Parse(name);

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        LdosFile file = Unlocked(path);
        return Changed(layout => LdosChanges.Delete(layout, file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        LdosFile file = Unlocked(path);
        (string next, string extension) = Parse(name);
        int taken = Files.FindOther(name, Files.Require(path));
        return taken >= 0
            ? throw Taken(taken)
            : Changed(layout => LdosChanges.Rename(layout, file, next, extension));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        LdosFile file = Own(Files.Require(path));
        if (locked && !file.Locked) { throw NoPassword(); }
        return Changed(layout =>
        {
            if (!locked) { LdosChanges.Unlock(layout, file); }
        });
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (disk.Sectors, LdosDisk.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => disk.Read(index / disk.SectorsPerTrack, index % disk.SectorsPerTrack);

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents)
    {
        _ = Sector(index);
        return image(changed => disk.On(changed).Write(index / disk.SectorsPerTrack, index % disk.SectorsPerTrack, contents));
    }

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Shape.Count);
        byte[] table = disk.Read(disk.Directory, 0);
        for (int index = 0; index < Shape.Count; index++)
        {
            int granule = index % disk.SectorsPerTrack / disk.SectorsPerGranule;
            map.Mark(index, (table[index / disk.SectorsPerTrack] & (1 << granule)) == 0 ? SectorKind.Free : SectorKind.Used);
        }

        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < entries.Count; file++)
        {
            foreach ((int cylinder, int granule) in LdosDisk.Granules(disk, entries[file]))
            {
                int first = (cylinder * disk.SectorsPerTrack) + (granule * disk.SectorsPerGranule);
                for (int sector = 0; sector < disk.SectorsPerGranule; sector++)
                {
                    map.Claim(first + sector, paths[file]);
                }
            }
        }

        // Granules that the disk was made without, as their places were bad, are in use too.
        for (int index = 0; index < Shape.Count; index++)
        {
            (int cylinder, int granule) = (index / disk.SectorsPerTrack, index % disk.SectorsPerTrack / disk.SectorsPerGranule);
            bool isOut = disk.HasLockout && cylinder < LockedOut && (table[LockedOut + cylinder] & (1 << granule)) != 0;
            if (isOut && map.KindOf(index) == SectorKind.Used)
            {
                map.MarkUnclaimed(index, SectorKind.Outside);
            }
        }

        // The boot sector's granule and the directory's are in files too, BOOT/SYS and DIR/SYS, unless the disk has lost them.
        for (int sector = 0; sector < disk.SectorsPerGranule; sector++)
        {
            map.MarkUnclaimed(sector, SectorKind.System);
        }

        for (int sector = 0; sector < disk.DirectoryLength; sector++)
        {
            map.MarkUnclaimed((disk.Directory * disk.SectorsPerTrack) + sector, SectorKind.Directory);
        }

        return new("sector", HasTracks: true, disk.IsOlder ? disk.TrackSectors : disk.SectorsPerTrack, First: 0, LdosDisk.SectorSize, map.Build());
    }

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => LdosChanges.FollowsEveryEntry(disk);

    /// <inheritdoc/>
    public override bool CanSeparate(string path) =>
        !LdosChanges.IsSystem(entries[Files.Require(path)]) && base.CanSeparate(path) && KnowsEveryFile(exactly: false);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The file keeps its date, as its contents stay the same.
    ///  </para>
    /// </remarks>
    public override byte[] Separate(string path)
    {
        CheckEveryFile();
        LdosFile file = Unlocked(path);
        byte[] contents = Read(path);
        return Changed(layout => LdosChanges.Replace(layout, file, contents, isCopy: true));
    }

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => Changed(layout =>
    {
        byte[] table = layout.Read(layout.Directory, 0);
        foreach (int sector in sectors)
        {
            byte granule = (byte)(1 << (sector % layout.SectorsPerTrack / layout.SectorsPerGranule));
            ref byte cylinder = ref table[sector / layout.SectorsPerTrack];
            cylinder = (byte)(free ? cylinder & ~granule : cylinder | granule);
        }

        layout.Write(layout.Directory, 0, table);
    });

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Deleting a file leaves its entry but for the bit that says it is in use. A file in more pieces than an entry has
    ///   room for is not found, as deleting it clears the entries it goes on in.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0
        ? []
        : DeletedFiles.Whole(Map(), LdosChanges.Deleted(disk).Select(found => (
            found.IsWhole ? File(found.File) : null,
            (IReadOnlyCollection<int>)[.. found.Granules.SelectMany(at => Enumerable.Range(
                (at.Cylinder * disk.SectorsPerTrack) + (at.Granule * disk.SectorsPerGranule),
                disk.SectorsPerGranule))])));

    private DeletedFile File(LdosFile file) =>
        new(file.FullName, FreeName(file.FullName), file.Extension, file.Length, file.Sectors, file.Position);

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        CheckWhole();
        DeletedFiles.Require(this, file);
        if (name is not null) { CheckNew(name); }
        (string next, string extension) = Parse(name ?? file.Name);
        return Changed(layout => LdosChanges.Recover(layout, file.Place, next, extension));
    }

    /// <summary>
    ///  Gets the refusal to lock a file.
    /// </summary>
    /// <returns>The exception.</returns>
    internal static NotSupportedException NoPassword() =>
        new("A TRS-80 file is locked by a password, which Retrocore does not set; the systems' ATTRIB does.");

    /// <summary>
    ///  Gets a path as the volume lists it, from one with a dot for the slash, or a mark and no extension.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The path as listed, or as it was given when it is no LDOS file's.</returns>
    internal static string Listing(string path)
    {
        try
        {
            (string name, string extension) = Parse(path);
            return extension.Length == 0 ? name : $"{name}/{extension}";
        }
        catch (ArgumentException)
        {
            return path;
        }
    }

    private LdosFile Own(int index) => Own(Files.List()[index], entries[index]);

    /// <summary>
    ///  Refuses to change one of the system's files.
    /// </summary>
    /// <param name="listed">The file as it is listed.</param>
    /// <param name="file">The file as the directory has it.</param>
    /// <returns>The file.</returns>
    /// <exception cref="IOException">The file is the system's.</exception>
    internal static LdosFile Own(MediaFile listed, LdosFile file) => LdosChanges.IsSystem(file)
        ? throw new IOException($"'{listed.Path}' is one of the system's files, so it is not changed.")
        : file;

    private LdosFile Unlocked(string path)
    {
        int index = Files.Require(path);
        LdosFile file = Own(index);
        return file.Locked ? throw new IOException($"'{Files.List()[index].Path}' is locked.") : file;
    }

    private byte[] Changed(Action<LdosLayout> change)
    {
        CheckWhole();
        try
        {
            return image(changed => change(disk.On(changed)));
        }
        catch (InvalidOperationException exception)
        {
            throw new IOException(exception.Message, exception);
        }
    }

    /// <summary>
    ///  Gets a TRS-80 file's name and extension from a path.
    /// </summary>
    /// <param name="path">The path, in any case, with a slash or a dot before the extension.</param>
    /// <returns>The name, and the extension or an empty string.</returns>
    /// <exception cref="ArgumentException">The path is not one.</exception>
    internal static (string Name, string Extension) Parse(string path)
    {
        string full = path.ToUpperInvariant();
        int mark = full.AsSpan().IndexOfAny('/', '.');
        (string name, string extension) = mark < 0 ? (full, "") : (full[..mark], full[(mark + 1)..]);
        return LdosDisk.IsName(name, extension)
            ? (name, extension)
            : throw new ArgumentException($"'{path}' is not a TRS-80 file name: 1 to 8 letters and digits from a letter, then / and up to 3 more, also from a letter.", nameof(path));
    }
}
