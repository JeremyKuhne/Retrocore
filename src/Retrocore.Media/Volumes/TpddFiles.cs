// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Tpdd;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files of a bank of a Portable Disk Drive's disk, which can be changed.
/// </summary>
/// <remarks>
///  <para>
///   The drive takes any name of 24 bytes. The Model 100's own are 6 characters and an extension of 2, and its DOSes put
///   spaces before the period of a shorter one, as in <c>NOTE  .DO</c>, so a new file's name is written that way.
///  </para>
/// </remarks>
/// <param name="files">The files, as they are listed and read.</param>
/// <param name="image">The disk's image, which no change is made to.</param>
/// <param name="bank">The bank.</param>
internal sealed class TpddFiles(FlatVolume files, byte[] image, int bank) : SectorFiles(files)
{
    private const int StemLength = 6;

    private static readonly NameRule s_names = new(
        Longest: StemLength + 3,
        StemLength,
        LongestExtension: 2,
        Mark: '.',
        Allows: character => character is > ' ' and <= '~' and not ('.' or '/'),
        InPlace: null,
        FromLetter: false);

    private readonly TpddDirectory _directory = new(TpddDisk.Load(image));

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <summary>
    ///  Gets a name as the Model 100's DOSes write it, with the spaces that its period follows.
    /// </summary>
    /// <param name="name">The name, with the spaces or without.</param>
    /// <returns>The name with them, in capitals, or the same one when it is not a Model 100's.</returns>
    internal static string Padded(string name) => IsModel100(name)
        ? NameRule.Capitals($"{name[..^3],-StemLength}{name[^3..]}")
        : name;

    // Whether a name has up to 6 characters, a period and an extension of 2.
    private static bool IsModel100(string name) => name.IndexOf('.') is > 0 and <= StemLength and int mark
        && name.Length - mark == 3
        && !name.AsSpan(mark + 1).Contains('.');

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The drive takes other names, but the Model 100 lists only those of its own form, and it knows a file's kind by the extension, so a local
    ///   BASIC program or text gets the one it has there. A name of its form is given in capitals, as <see cref="Write"/> has it.
    ///   A name without an extension stays, as the drive's own system files have none.
    ///  </para>
    /// </remarks>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        string extension = Path.GetExtension(name);
        if (number == 1 && Takes(name))
        {
            if (IsModel100(name)) { return NameRule.Capitals(name); }
            if (!name.Contains('.')) { return name; }
        }

        string stem = name[..^extension.Length];
        extension = extension.ToUpperInvariant() switch
        {
            ".BAS" => ".BA",
            ".TXT" => ".DO",
            _ => extension
        };

        return s_names.Fit($"{stem.Replace('.', '-')}{extension}", number);
    }

    /// <inheritdoc/>
    protected override void CheckName(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (name.Length is 0 or > TpddEntry.NameSize || name[^1] == ' ' || name.Any(character => character is < ' ' or > '~' or '/'))
        {
            throw new ArgumentException(
                $"'{name}' is not a name for a Portable Disk Drive's file: it is 1 to {TpddEntry.NameSize} ASCII characters, none a slash and the last no space.",
                nameof(name));
        }
    }

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (!string.IsNullOrEmpty(options.Type))
        {
            throw new ArgumentException("A Model 100 file's type is its name's extension: BA, DO or CO.", nameof(options));
        }

        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A Model 100 program has its addresses in its contents.", nameof(options));
        }

        if (options.Locked) { throw NoLocks(); }
        if (contents.Length > TpddEntry.MaxSize)
        {
            throw new ArgumentException($"A Portable Disk Drive's file has up to {TpddEntry.MaxSize:N0} bytes.", nameof(contents));
        }

        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        if (index < 0) { CheckName(path); }
        byte[] data = contents.ToArray();
        return Changed(changed => changed.WriteFile(bank, index, Padded(path), data));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        int index = Files.Require(path);
        return Changed(changed => changed.DeleteFile(bank, index));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        int index = Files.Require(path);
        CheckName(name);
        int taken = Files.FindOther(name, index);
        return taken >= 0 ? throw Taken(taken) : Changed(changed => changed.RenameFile(bank, index, Padded(name)));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        Files.Require(path);
        throw NoLocks();
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (_directory.Disk.SectorCount, TpddDisk.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => _directory.Disk.Data(index).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents)
    {
        TpddDisk disk = TpddDisk.Load(image);
        disk.WriteData(index, 0, contents);
        return disk.ToImage();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The two banks of a Portable Disk Drive 2's disk have one table. A sector of the other bank's files is outside
    ///   this one, so it is not one that no file has. When a file here has it too, both have it.
    ///  </para>
    /// </remarks>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Shape.Count);
        for (int sector = 0; sector < Shape.Count; sector++)
        {
            map.Mark(
                sector,
                !_directory.IsFormatted
                    ? SectorKind.Outside
                    : sector < _directory.Banks
                        ? SectorKind.Directory
                        : _directory.SaysUsed(sector) ? SectorKind.Used : SectorKind.Free);
        }

        if (!_directory.IsFormatted) { return Map(map); }

        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        IReadOnlyList<IReadOnlyList<int>> files = _directory.SectorsOfFiles(bank);
        for (int file = 0; file < paths.Count; file++)
        {
            foreach (int sector in files[file]) { map.Claim(sector, paths[file]); }
        }

        for (int other = 0; other < _directory.Banks; other++)
        {
            if (other != bank) { MarkOther(map, other, files); }
        }

        return Map(map);
    }

    // Says what the other bank's files have.
    private void MarkOther(SectorMapBuilder map, int other, IReadOnlyList<IReadOnlyList<int>> files)
    {
        HashSet<int> own = [.. files.SelectMany(sectors => sectors)];
        IReadOnlyList<TpddEntry> entries = _directory.List(other);
        IReadOnlyList<IReadOnlyList<int>> theirs = _directory.SectorsOfFiles(other);
        for (int file = 0; file < entries.Count; file++)
        {
            string[] path = [$"{entries[file].Text} of bank {other}"];
            foreach (int sector in theirs[file])
            {
                if (own.Contains(sector))
                {
                    map.Claim(sector, path);
                }
                else
                {
                    map.Mark(sector, SectorKind.Outside);
                }
            }
        }
    }

    // Both drives' tracks have two sectors.
    private static SectorMap Map(SectorMapBuilder map) =>
        new("sector", HasTracks: false, PerTrack: 2, First: 0, TpddDisk.SectorSize, map.Build());

    /// <inheritdoc/>
    public override bool CanMark(bool free) => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every change puts right the table's count, its bits for the directory, and the other bank's copy of it.
    ///  </para>
    /// </remarks>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => Changed(changed => changed.Mark(sectors, used: !free));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Of two files in two banks, the one that is here.
    ///  </para>
    /// </remarks>
    public override bool CanSeparate(string path) =>
        Files.Find(path) >= 0 && base.CanSeparate(path) && KnowsEveryFile(exactly: false);

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => _directory.HasEveryFile(exactly);

    private static NotSupportedException NoLocks() => new("A Portable Disk Drive's disk has no locked files.");

    private byte[] Changed(Action<TpddDirectory> change)
    {
        CheckWhole();
        TpddDirectory changed = new(TpddDisk.Load(image));
        change(changed);
        return changed.Disk.ToImage();
    }
}
