// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A machine's CP/M disk, whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A file's type is the end of its name, so it is given no other, nor an address. A locked file is a read-only one, as
///   CP/M's <c>STAT NAME.TYP $R/O</c> makes it. A file of a user number over 15, which no <c>USER</c> command reaches,
///   is the system's, as the SoftCard III's CP/M has one, and is not changed.
///  </para>
/// </remarks>
/// <param name="files">The files, which are in the order of <paramref name="names"/>.</param>
/// <param name="names">Each file's user number, name and type, as the directory has them.</param>
/// <param name="records">The disk's records, in CP/M's order.</param>
/// <param name="geometry">The disk's geometry.</param>
/// <param name="image">Makes the image of a disk with changed records.</param>
internal sealed class CpmFiles(
    FlatVolume files,
    List<(int User, string Name, string Type)> names,
    byte[] records,
    CpmGeometry geometry,
    Func<byte[], byte[]> image) : SectorFiles(files), ISystemVolume, IRecoverableVolume
{
    private const int LastUser = 15;
    private const int SystemUser = 31;
    private const int EntryBytes = 32;
    private const byte Unused = 0xE5;
    private const string PlusSystem = "CPM+.SYS";
    private const string PlusCommands = "CCP.COM";

    private static readonly NameRule s_names = NameRule.EightAndThree('.', character => CpmDisk.IsFileName($"{character}", 1), '-', fromLetter: false);

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Type is not null || options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A CP/M file has no type but the end of its name, and no address.", nameof(options));
        }

        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        (int user, string name, string type) = index < 0 ? Parse(path, defaultUser: 0) : Own(index);
        byte[] data = contents.ToArray();
        return Changed(changed =>
        {
            if (index < 0)
            {
                CpmDisk.Add(changed, geometry, name, type, data, user, IsBad);
            }
            else
            {
                CpmDisk.Replace(changed, geometry, name, type, data, user, IsBad);
            }

            if (options.Locked) { CpmDisk.SetReadOnly(changed, geometry, name, type, user, readOnly: true); }
        });
    }

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A user number before the name, as in <c>3:NAME.TYP</c>, stays.
    ///  </para>
    /// </remarks>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        int colon = name.IndexOf(':', StringComparison.Ordinal);
        bool hasUser = colon > 0 && int.TryParse(name.AsSpan(0, colon), NumberStyles.None, CultureInfo.InvariantCulture, out int user) && user <= LastUser;
        return hasUser ? $"{name[..(colon + 1)]}{base.FitName(name[(colon + 1)..], number)}" : base.FitName(name, number);
    }

    /// <inheritdoc/>
    protected override void CheckName(string name) => _ = Parse(name, defaultUser: 0);

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        (int user, string name, string type) = Own(Files.Require(path));
        return Changed(changed => CpmDisk.Delete(changed, geometry, name, type, user));
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new name with another user number before it, as in <c>3:NAME.TYP</c>, gives the file to that user; without
    ///   one it stays the same user's.
    ///  </para>
    /// </remarks>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        int index = Files.Require(path);
        (int user, string name, string type) old = Own(index);
        (int user, string name, string type) next = Parse(name, old.user);
        int taken = Files.FindOther(Shown(next), index);
        return taken >= 0
            ? throw Taken(taken)
            : Changed(changed => CpmDisk.Rename(changed, geometry, old, next));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        (int user, string name, string type) = Own(Files.Require(path));
        return Changed(changed => CpmDisk.SetReadOnly(changed, geometry, name, type, user, locked));
    }

    /// <summary>
    ///  Gets a path as the volume lists it, from one with user 0's number, or with a dot and no type.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The path as listed, or as it was given when it is no CP/M file's.</returns>
    internal static string Listing(string path)
    {
        try
        {
            return Shown(Parse(path, defaultUser: 0));
        }
        catch (ArgumentException)
        {
            return path;
        }
    }

    private static string Shown((int User, string Name, string Type) file)
    {
        string name = CpmDisk.Full(file.Name, file.Type);
        return file.User == 0 ? name : $"{file.User}:{name}";
    }

    // A file's own names, when it is one that is changed.
    private (int User, string Name, string Type) Own(int index) => names[index].User <= LastUser
        ? names[index]
        : throw new IOException($"'{Files.List()[index].Path}' is the system's, a user's over {LastUser}, so it is not changed.");

    /// <inheritdoc/>
    public override bool CanSeparate(string path) => names[Files.Require(path)].User <= LastUser && base.CanSeparate(path);

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (records.Length / CpmDisk.RecordSize, CpmDisk.RecordSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => records.AsSpan(index * CpmDisk.RecordSize, CpmDisk.RecordSize).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) => image(With(records, index * CpmDisk.RecordSize, contents));

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Shape.Count);
        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int index = 0; index < geometry.DirectoryEntries; index++)
        {
            ReadOnlySpan<byte> entry = records.AsSpan(DirectoryStart + (index * EntryBytes), EntryBytes);
            int file = CpmDisk.KeyOf(entry, geometry) is { } key ? names.IndexOf(key) : -1;
            if (file < 0) { continue; }
            foreach (int block in CpmDisk.Blocks(entry, geometry))
            {
                if (block != 0 && geometry.HasBlock(block))
                {
                    Each(Block(block), record => map.Claim(record, paths[file]));
                }
            }
        }

        int end = geometry.BlockOffset(geometry.Blocks - 1) + geometry.BlockSize;
        foreach (Range part in System)
        {
            Each(part, record => map.MarkUnclaimed(record, SectorKind.System));
        }

        Each(DirectoryStart..geometry.BlockOffset(DirectoryBlocks), record => map.Mark(record, SectorKind.Directory));
        Each(end..records.Length, record => map.Mark(record, SectorKind.Outside));
        return new("record", geometry.HasTracks, geometry.TrackBytes / CpmDisk.RecordSize, First: 0, CpmDisk.RecordSize, map.Build());

        Range Block(int block) => geometry.BlockOffset(block)..(geometry.BlockOffset(block) + geometry.BlockSize);

        static void Each(Range bytes, Action<int> use)
        {
            for (int at = bytes.Start.Value; at < bytes.End.Value; at += CpmDisk.RecordSize)
            {
                use(at / CpmDisk.RecordSize);
            }
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Deleting a file changes only the first byte of each of its entries, its user number.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<DeletedFile> Deleted()
    {
        if (Problems.Count != 0) { return []; }
        IReadOnlyList<IReadOnlyList<int>> files = CpmDisk.Deleted(records, geometry);
        HashSet<int> theirs = [.. files.SelectMany(entries => entries)];

        // An entry that was never used is all the same byte, which does not say what blocks it had.
        IEnumerable<(DeletedFile? File, IReadOnlyCollection<int> Sectors)> rest = Enumerable.Range(0, geometry.DirectoryEntries)
            .Where(index => !theirs.Contains(index) && Entry(index) is [Unused, ..] entry && entry.AsSpan().ContainsAnyExcept(Unused) && !CpmDisk.IsDeletedPassword(entry, geometry))
            .Select(index => ((DeletedFile?)null, SectorsOf(Blocks(index))));

        return DeletedFiles.Whole(Map(), files.Select(entries => (File(entries), SectorsOf([.. entries.SelectMany(Blocks)]))).Concat(rest));
    }

    // A deleted file, unless its entries name blocks that the disk has not, or one twice, which are not those it had.
    private DeletedFile? File(IReadOnlyList<int> entries)
    {
        int[] blocks = [.. entries.SelectMany(Blocks)];
        if (!blocks.All(geometry.HasBlock) || blocks.Distinct().Count() != blocks.Length)
        {
            return null;
        }

        byte[] first = Entry(entries[0]);
        byte[] last = Entry(entries[^1]);
        (_, string name, string type) = CpmDisk.KeyOf([0, .. first.AsSpan(1)], geometry) ?? default;
        string full = CpmDisk.Full(name, type);
        string[] doubts =
        [
            .. entries.Count > 1 ? ["It has several entries, which may be left from two files with its name."] : (string[])[],
            .. CpmDisk.IsFull(last, geometry) ? ["It may have been longer, as its last entry is full."] : (string[])[]
        ];

        string? doubt = doubts.Length == 0 ? null : string.Join(' ', doubts);
        return new(full, FreeName(full), type, CpmDisk.End(last), Sectors: 0, entries[0], doubt);
    }

    private int[] Blocks(int entry) => [.. CpmDisk.Blocks(Entry(entry), geometry).Where(block => block != 0)];

    // The records of those of some blocks that the disk has.
    private IReadOnlyCollection<int> SectorsOf(int[] blocks) =>
    [
        .. blocks.Distinct().Where(geometry.HasBlock).SelectMany(block => Enumerable.Range(
            geometry.BlockOffset(block) / CpmDisk.RecordSize,
            geometry.BlockSize / CpmDisk.RecordSize))
    ];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The file is user 0's, whoever's it was, unless its new name has another's number before it.
    ///  </para>
    /// </remarks>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        CheckWhole();
        DeletedFiles.Require(this, file);
        string next = name ?? file.Name;
        if (name is not null) { CheckNew(name); }
        (int user, string name, string type)? key = next == file.Path ? null : Parse(next, defaultUser: 0);
        IReadOnlyList<int> entries = CpmDisk.Deleted(records, geometry).First(entries => entries[0] == file.Place);
        return Changed(changed => CpmDisk.Recover(changed, geometry, entries, key));
    }

    private byte[] Entry(int index) => records.AsSpan(DirectoryStart + (index * EntryBytes), EntryBytes).ToArray();

    // The blocks that the directory's entries are in.
    private int DirectoryBlocks => ((geometry.DirectoryEntries * EntryBytes) + geometry.BlockSize - 1) / geometry.BlockSize;

    // The system is on the reserved tracks, and on some machines goes on in the blocks after the directory's that no file
    // may take.
    private IEnumerable<Range> System
    {
        get
        {
            yield return ..DirectoryStart;
            if (DirectoryBlocks < geometry.DirectoryBlocks)
            {
                yield return geometry.BlockOffset(DirectoryBlocks)..geometry.BlockOffset(geometry.DirectoryBlocks);
            }
        }
    }

    private ReadOnlySpan<byte> Records => records;

    /// <summary>
    ///  Gets what the disk has outside its records to start its system, or null for nothing.
    /// </summary>
    internal CpmOutside? Outside { get; init; }

    /// <summary>
    ///  Gets whether no file's data is put in a block, as it did not read, is marked damaged, or is a copy protection's,
    ///  or null when all are good.
    /// </summary>
    internal Func<int, bool>? IsBad { get; init; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   CP/M Plus's are the system itself, which the loader in ROM or on the disk finds by its name, and its CCP.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<string> SystemFiles => geometry.IsPlus && Files.Find(PlusSystem) >= 0
        ? [PlusSystem, .. Files.Find(PlusCommands) >= 0 ? [PlusCommands] : (string[])[]]
        : [];

    /// <inheritdoc/>
    public byte[] CopyBoot(IMediaVolume system)
    {
        if (system is not CpmFiles other
            || other.FileSystem != FileSystem
            || (other.Outside is { } theirs && Outside is { } ours ? !ours.Takes(theirs.Bytes) : other.Records.Length != records.Length))
        {
            throw NewImage.OtherSystem(system, FileSystem);
        }

        if (geometry.IsPlus)
        {
            if (other.SystemFiles.Count == 0) { throw NewImage.NoSystem(system); }
        }
        else
        {
            NewImage.CheckBoot(system, other.Records);
        }

        return Changed(
            changed =>
            {
                foreach (Range part in System) { other.Records[part].CopyTo(changed.AsSpan(part)); }
                foreach (byte[] entry in other.SystemEntries) { AddEntry(changed, entry); }
            },
            other.Outside);
    }

    // A SoftCard III's system disk keeps files off its system tracks, which are blocks to it, by giving them to a file of
    // user 31. Its entries go with the system.
    private IEnumerable<byte[]> SystemEntries => geometry.ReservedBlocks == 0
        ? []
        : Enumerable.Range(0, geometry.DirectoryEntries)
            .Select(index => records.AsSpan(DirectoryStart + (index * EntryBytes), EntryBytes).ToArray())
            .Where(IsSystemEntry);

    private bool IsSystemEntry(byte[] entry)
    {
        ReadOnlySpan<byte> blocks = entry.AsSpan(EntryBytes / 2);
        if (entry[0] != SystemUser || !blocks.ContainsAnyExcept((byte)0)) { return false; }
        foreach (byte block in blocks)
        {
            if (block != 0 && (block < geometry.Blocks || !geometry.HasBlock(block))) { return false; }
        }

        return true;
    }

    private int DirectoryStart => geometry.ReservedTracks * geometry.TrackBytes;

    // Puts an entry in the first place that is free.
    private void AddEntry(byte[] changed, byte[] entry)
    {
        for (int index = 0; index < geometry.DirectoryEntries; index++)
        {
            Span<byte> place = changed.AsSpan(DirectoryStart + (index * EntryBytes), EntryBytes);
            if (place[0] != Unused) { continue; }
            entry.CopyTo(place);
            return;
        }

        throw new IOException("The directory is full.");
    }

    private byte[] Changed(Action<byte[]> change, CpmOutside? outside = null)
    {
        byte[] changed = [.. records];
        try
        {
            change(changed);
        }
        catch (InvalidOperationException exception)
        {
            throw new IOException(exception.Message, exception);
        }

        return Outside is { } own && outside is not null ? own.Image(changed, outside.Bytes) : image(changed);
    }

    // The user, name and type a new name gives, in capitals, as CP/M's command line would make it.
    private static (int User, string Name, string Type) Parse(string path, int defaultUser)
    {
        int user = defaultUser;
        string full = path;
        int colon = path.IndexOf(':', StringComparison.Ordinal);
        if (colon >= 0)
        {
            full = path[(colon + 1)..];
            if (!int.TryParse(path.AsSpan(0, colon), NumberStyles.None, CultureInfo.InvariantCulture, out user) || user > LastUser)
            {
                throw new ArgumentException($"'{path}' is not a CP/M file: before a colon goes a user number, 0-15, as in 3:NAME.TYP.", nameof(path));
            }
        }

        full = full.ToUpperInvariant();
        int dot = full.IndexOf('.', StringComparison.Ordinal);
        (string name, string type) = dot < 0 ? (full, "") : (full[..dot], full[(dot + 1)..]);
        CpmDisk.CheckName(name, type);
        return (user, name, type);
    }
}
