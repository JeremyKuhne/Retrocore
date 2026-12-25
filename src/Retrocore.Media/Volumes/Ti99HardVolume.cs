// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Media.Ti99;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files and directories of a TI-99/4A's hard disk (<see cref="Ti99HardTree"/>), which can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A TI's name can have a slash and never a period, and a slash here is between directories, so a name's slashes are
///   listed as periods, and a new name's periods are written as slashes. A directory can have a file and a directory
///   of one name. The second to have a path is listed with a number after it.
///  </para>
/// </remarks>
internal sealed class Ti99HardVolume : IDirectoryVolume, IRepairableVolume
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string FileSystemName = "TI-99/4A hard disk";

    private static readonly NameRule s_names = new(
        Ti99File.NameLength,
        Ti99File.NameLength,
        LongestExtension: 5,
        Mark: '.',
        character => character != '/' && Ti99Directory.IsNameCharacter(character),
        InPlace: '_',
        FromLetter: false);

    private readonly Ti99HardTree _tree;
    private readonly TimeProvider _clock;
    private readonly Func<byte[], byte[]> _container;
    private readonly List<Ti99HardEntry> _entries = [];

    private Ti99HardVolume(Ti99HardTree tree, TimeProvider clock, Func<byte[], byte[]> container)
    {
        _tree = tree;
        _clock = clock;
        _container = container;
        Add(tree.Root, "", [0]);
    }

    /// <summary>
    ///  Reads the volume of an image.
    /// </summary>
    /// <param name="image">The image, which is not changed.</param>
    /// <param name="clock">The clock that dates a change, or null for the computer's.</param>
    /// <param name="container">Makes the file that the changed image goes in, or null when it is the image.</param>
    /// <returns>The volume, or null when it has none.</returns>
    internal static Ti99HardVolume? Read(
        byte[] image,
        TimeProvider? clock = null,
        Func<byte[], byte[]>? container = null)
    {
        Ti99HardTree? tree = Ti99HardTree.Read(image);
        return tree is null ? null : new(tree, clock ?? TimeProvider.System, container ?? (changed => changed));
    }

    /// <inheritdoc/>
    public string FileSystem => FileSystemName;

    /// <inheritdoc/>
    public string Name => _tree.Root.Name;

    /// <inheritdoc/>
    public VolumeSpace? Space => new(
        _tree.FreeUnits,
        _tree.Units,
        _tree.UnitSectors * Ti99HardTree.SectorSize,
        _tree.UnitSectors == 1 ? "sectors" : "units");

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems => _tree.Root.Problem is { } problem ? [$"The root directory is damaged. {problem}"] : [];

    /// <inheritdoc/>
    public bool HasAppleTypes => false;

    /// <inheritdoc/>
    public bool KeepsCase => false;

    /// <inheritdoc/>
    public string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);

        // A floppy disk's name is taken whole, and a local one with an extension is made capitals, as for a floppy disk.
        string own = name.Replace('/', '.');
        if (number == 1 && own != name && IsName(own)) { return own; }
        bool isOwn = IsName(name) && (!name.Contains('.', StringComparison.Ordinal) || !name.Any(char.IsAsciiLetterLower));
        return number == 1 && isOwn ? name : s_names.Fit(name, number);
    }

    /// <inheritdoc/>
    public IReadOnlyList<MediaFile> List(string directory = "")
    {
        string path = MediaFileRules.Clean(directory);
        Ti99HardFolder folder = FolderAt(path);
        return folder.Problem is { } problem && path.Length != 0
            ? throw new InvalidDataException($"The directory '{path}' does not read. {problem}")
            : [.. _entries.Where(entry => entry.Holder == folder).Select(Info)];
    }

    private MediaFile Info(Ti99HardEntry entry)
    {
        int sectors = entry.Units.Count * _tree.UnitSectors;
        if (entry.File is not { } file)
        {
            return new(
                entry.Name,
                entry.Path,
                "DIR",
                IsDirectory: true,
                Sectors: sectors,
                Modified: entry.Folder is { } folder ? _tree.CreatedOf(folder) : null,
                Problem: entry.Problem);
        }

        bool reads = file.Problem is null;
        return new(
            entry.Name,
            entry.Path,
            file.Record.Type.ToString(),
            reads ? file.Record.Length : null,
            Locked: file.Record.IsLocked,
            Address: reads && file.Record.Type.IsProgram ? Ti99Volumes.AddressOf(_tree.ReadFile(file)) : null,
            Sectors: sectors,
            Modified: Ti99HardTree.UpdatedOf(file),
            Problem: file.Problem);
    }

    /// <inheritdoc/>
    public byte[] Read(string path) => _tree.ReadFile(Whole(path));

    /// <inheritdoc/>
    public HostFile Export(string path)
    {
        Ti99HardFile file = Whole(path);
        byte[] contents = _tree.ReadFile(file);

        // The form that a copy has counts its sectors in 16 bits.
        if (!CanKeep(file.Record.Type))
        {
            throw new NotSupportedException($"'{path}' has records of {file.Record.Type.RecordLength} bytes, which a copy in the TIFILES form has no place for.");
        }

        return file.Record.Allocated > ushort.MaxValue
            ? throw new NotSupportedException($"'{path}' has more than {ushort.MaxValue:N0} sectors, the most that a copy in the TIFILES form has.")
            : new(HostFile.SafeName(TiFilesFile.HostName(file.Record.Name)), TiFilesFile.Write(file.Record, contents));
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new file with no type given is a program. The contents of any other are sectors of its records. A file with
    ///   records of more than 255 bytes, or of none, is replaced only by one of another type.
    ///  </para>
    /// </remarks>
    public byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        options ??= new();
        (Ti99HardFolder folder, string name, Ti99HardEntry? there) = Place(path);
        MediaFileRules.Exists(there is null ? null : Info(there), overwrite);
        if (there is null) { CheckName(name); }
        byte[] data = contents.ToArray();
        if (there?.File?.Record.Type is { } old && !CanKeep(old) && (string.IsNullOrEmpty(options.Type) || options.Type == old.ToString()))
        {
            throw new NotSupportedException($"'{path}' has records of {old.RecordLength} bytes, which are only read.");
        }

        Ti99FileType type = Ti99Files.TypeOf(there?.File?.Record, options, data);
        return Changed(tree => tree.Write(folder, Stored(name), type, options.Locked, data, there?.File, Others(there), Now));
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A directory is deleted only when it is empty, as the controller does.
    ///  </para>
    /// </remarks>
    public byte[] Delete(string path)
    {
        Ti99HardEntry entry = Unlocked(path);
        if (entry.File is { } file)
        {
            bool isElsewhere = _entries.Exists(other => other != entry && other.File?.Unit == file.Unit);
            return Changed(tree => tree.Delete(entry.Holder, file, Others(entry), isElsewhere));
        }

        CheckSound(entry);
        return entry.Folder is { Files.Count: 0, Folders.Count: 0 } folder
            ? Changed(tree => tree.DeleteFolder(entry.Holder, folder, Others(entry)))
            : throw new IOException($"The directory '{entry.Path}' is not empty.");
    }

    /// <inheritdoc/>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        Ti99HardEntry entry = Unlocked(path);
        CheckName(name);
        CheckSound(entry);
        if (_entries.Find(other => other != entry && other.Holder == entry.Holder && MediaFileRules.Same(other.Name, name)) is { } taken)
        {
            throw Taken(taken);
        }

        return Changed(tree => tree.Rename(entry.Holder, entry.Unit, Stored(name)));
    }

    /// <inheritdoc/>
    public byte[] SetLocked(string path, bool locked)
    {
        Ti99HardEntry entry = Require(path);
        CheckSound(entry);
        return entry.File is { } file
            ? Changed(tree => tree.SetLocked(file, locked))
            : throw new IOException($"'{entry.Path}' is a directory, which has no lock.");
    }

    /// <inheritdoc/>
    public byte[] MakeDirectory(string path)
    {
        (Ti99HardFolder folder, string name, Ti99HardEntry? there) = Place(path);
        if (there is not null) { throw Taken(there); }
        CheckName(name);
        return Changed(tree => tree.MakeFolder(folder, Stored(name), Others(entry: null), Now));
    }

    /// <inheritdoc/>
    public SectorMap Map()
    {
        const int PerTrack = 32;
        SectorMapBuilder map = new(_tree.Sectors);
        for (int sector = 0; sector < _tree.Sectors; sector++)
        {
            int unit = sector / _tree.UnitSectors;
            map.Mark(
                sector,
                unit >= _tree.Units ? SectorKind.Outside : _tree.SaysFree(unit) ? SectorKind.Free : SectorKind.Used);
        }

        foreach (int sector in _tree.OwnUnits().SelectMany(SectorsOf)) { map.Mark(sector, SectorKind.Directory); }
        foreach (Ti99HardEntry entry in _entries)
        {
            IReadOnlyList<string> path = [entry.Path];
            foreach (int sector in entry.Units.SelectMany(SectorsOf)) { map.Claim(sector, path); }
        }

        // A formatted disk has nothing between its map and the first directory, and its map says that is in use.
        for (int sector = Ti99HardTree.OwnSectors; sector < Ti99HardTree.FirstSector; sector++)
        {
            if (map.KindOf(sector) == SectorKind.Used) { map.MarkUnclaimed(sector, SectorKind.System); }
        }

        return new("sector", HasTracks: false, PerTrack, First: 0, Ti99HardTree.SectorSize, map.Build());
    }

    /// <inheritdoc/>
    public byte[] ReadSector(int index)
    {
        SectorFiles.CheckSector(index, _tree.Sectors);
        return _tree.SectorAt(index);
    }

    /// <inheritdoc/>
    public byte[] WriteSector(int index, ReadOnlySpan<byte> contents)
    {
        SectorFiles.CheckSector(index, _tree.Sectors);
        SectorFiles.CheckSize(contents.Length, Ti99HardTree.SectorSize);
        byte[] changed = _tree.ToSectors();
        contents.CopyTo(changed.AsSpan(index * Ti99HardTree.SectorSize));
        return _container(changed);
    }

    /// <inheritdoc/>
    public bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public byte[] Mark(IReadOnlyList<int> sectors, bool free)
    {
        ArgumentNullException.ThrowIfNull(sectors);
        return Changed(tree =>
        {
            foreach (int unit in sectors.Select(sector => sector / tree.UnitSectors).Distinct())
            {
                tree.SetFree(unit, free);
            }
        });
    }

    /// <inheritdoc/>
    public bool KnowsEveryFile(bool exactly) => Problems.Count == 0
        && _entries.TrueForAll(entry => entry.Problem is null && !(exactly && entry.File is { } file && HasMore(file)));

    // Whether a file has more units than its count of sectors takes.
    private bool HasMore(Ti99HardFile file) => (file.Data.Count - 1) * _tree.UnitSectors >= file.Record.Allocated;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Records of more than 255 bytes, or of none, are only read.
    ///  </para>
    /// </remarks>
    public bool CanSeparate(string path) => Require(path) is { File: { Problem: null } file }
        && !file.Record.IsLocked
        && CanKeep(file.Record.Type);

    /// <inheritdoc/>
    public byte[] Separate(string path) => Write(path, Read(path), overwrite: true);

    private DateTime Now => _clock.GetLocalNow().DateTime;

    // The files and directories of a directory, each with what it has. One that another leads to already is not followed
    // again, or a damaged disk could go on for ever.
    private void Add(Ti99HardFolder folder, string path, HashSet<int> seen)
    {
        HashSet<string> parts = [];
        List<Ti99HardEntry> folders = [];
        foreach (int unit in folder.Folders)
        {
            Ti99HardFolder inner = _tree.FolderAt(unit);
            bool isFirst = seen.Add(unit);
            folders.Add(EntryOf(inner.Name, file: null, isFirst ? inner : inner with
            {
                Files = [],
                Folders = [],
                Problem = inner.Problem ?? "It leads to a directory that is already another's."
            }));
        }

        _entries.AddRange(folders);
        foreach (int unit in folder.Files)
        {
            Ti99HardFile file = _tree.FileAt(unit);
            _entries.Add(EntryOf(file.Record.Name, file, inner: null));
        }

        foreach (Ti99HardEntry entry in folders)
        {
            if (entry.Folder is { Problem: null } inner) { Add(inner, entry.Path, seen); }
        }

        Ti99HardEntry EntryOf(string stored, Ti99HardFile? file, Ti99HardFolder? inner)
        {
            string name = stored.Length == 0 ? " " : stored.Replace('/', '.');

            // No directory's path can be "." or "..".
            string plain = name.All(character => character == '.') ? new('_', name.Length) : name;
            string part = plain;
            for (int copy = 2; !parts.Add(part); copy++)
            {
                part = string.Create(CultureInfo.InvariantCulture, $"{plain}#{copy}");
            }

            return new(name, path.Length == 0 ? part : $"{path}/{part}", folder, file, inner);
        }
    }

    private IEnumerable<int> SectorsOf(int unit) => Enumerable.Range(unit * _tree.UnitSectors, _tree.UnitSectors);

    // The units that the volume and all but one have.
    private HashSet<int> Others(Ti99HardEntry? entry) => [.. _tree.OwnUnits(), .. _entries.Where(other => other != entry).SelectMany(other => other.Units)];

    // What a directory has at a part of a path. Two can have paths that are the same but for case.
    private Ti99HardEntry? In(Ti99HardFolder folder, string part, bool foldersOnly = false)
    {
        IEnumerable<Ti99HardEntry> inside = _entries.Where(entry =>
            ReferenceEquals(entry.Holder, folder) && (entry.Folder is not null || !foldersOnly));

        return inside.FirstOrDefault(entry => PartOf(entry) == part)
            ?? inside.FirstOrDefault(entry => MediaFileRules.Same(PartOf(entry), part));

        static string PartOf(Ti99HardEntry entry) => entry.Path[(entry.Path.LastIndexOf('/') + 1)..];
    }

    private Ti99HardEntry Require(string path)
    {
        string clean = MediaFileRules.Clean(path);
        int slash = clean.LastIndexOf('/');
        return In(FolderAt(slash < 0 ? "" : clean[..slash]), clean[(slash + 1)..]) ?? throw new FileNotFoundException($"The volume has no file '{path}'.", path);
    }

    private Ti99HardEntry Unlocked(string path)
    {
        Ti99HardEntry entry = Require(path);
        return entry.File?.Record.IsLocked == true ? throw new IOException($"'{entry.Path}' is locked.") : entry;
    }

    private Ti99HardFile Whole(string path)
    {
        Ti99HardEntry entry = Require(path);
        if (entry.File is not { } file) { throw new InvalidDataException($"'{path}' is a directory."); }
        return file.Problem is { } problem ? throw new InvalidDataException($"'{path}' does not read. {problem}") : file;
    }

    // Refuses a change in a record that is, or can be, something else's too.
    private void CheckSound(Ti99HardEntry entry)
    {
        if (entry.Problem is { } problem)
        {
            throw new InvalidDataException($"'{entry.Path}' is damaged, so it is not changed. {problem}");
        }

        HashSet<int> others = Others(entry);
        if (entry.File?.Records.Any(others.Contains) ?? others.Contains(entry.Unit))
        {
            throw new InvalidDataException($"The record of '{entry.Path}' is also another's, so it is not changed.");
        }
    }

    // Whether a file's records are ones that a floppy disk's can be too, which a copy says and a new file can have.
    private static bool CanKeep(Ti99FileType type) => type.IsProgram || type.RecordLength is > 0 and <= Ti99FileType.LongestFixed;

    private Ti99HardFolder FolderAt(string path)
    {
        Ti99HardFolder folder = _tree.Root;
        foreach (string part in path.Split('/', StringSplitOptions.RemoveEmptyEntries))
        {
            folder = In(folder, part, foldersOnly: true)?.Folder
                ?? throw new FileNotFoundException($"The volume has no directory '{path}'.", path);
        }

        return folder;
    }

    // The directory that a new file or directory goes in, its name, and what has its path.
    private (Ti99HardFolder Folder, string Name, Ti99HardEntry? There) Place(string path)
    {
        string clean = MediaFileRules.Clean(path);
        if (clean.Length == 0) { throw new ArgumentException("A file name is required.", nameof(path)); }
        int slash = clean.LastIndexOf('/');
        string parent = slash < 0 ? "" : clean[..slash];
        Ti99HardFolder folder = FolderAt(parent);
        return folder.Problem is { } problem && slash >= 0
            ? throw new InvalidDataException($"The directory '{parent}' is damaged, so it is not changed. {problem}")
            : (folder, clean[(slash + 1)..], In(folder, clean[(slash + 1)..]));
    }

    private static string Stored(string name) => name.Replace('.', '/');

    private static bool IsName(string name) => name.Length is not 0 and <= Ti99File.NameLength
        && name.All(character => character != '/' && (character == '.' || Ti99Directory.IsNameCharacter(character)))
        && name.Any(character => character != '.');

    private static void CheckName(string name)
    {
        if (!IsName(name))
        {
            throw new ArgumentException(
                $"'{name}' is not a name for a TI-99/4A's hard disk: one is 1 to {Ti99File.NameLength} characters without spaces, and a period in it is written as a slash.",
                nameof(name));
        }
    }

    private static IOException Taken(Ti99HardEntry entry) => new($"The volume already has '{entry.Path}'.");

    private byte[] Changed(Action<Ti99HardTree> change)
    {
        if (Problems is [string problem, ..])
        {
            throw new InvalidDataException($"The disk is damaged, so it is not changed. {problem}");
        }

        byte[] disk = _tree.ToSectors();
        change(Ti99HardTree.Read(disk) ?? throw new InvalidOperationException("The disk does not read again."));
        return _container(disk);
    }
}
