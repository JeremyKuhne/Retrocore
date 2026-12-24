// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Alto;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A Xerox Alto disk pack whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   The files are the ones in the main directory. A name is listed without the period that ends it on the pack, and is
///   taken with or without it. A directory besides the main one is a file here, and is not followed.
///  </para>
/// </remarks>
internal sealed class AltoVolume : FlatFiles
{
    private static readonly NameRule s_whole = NameRule.Whole(
        AltoFileSystem.LongestName,
        AltoFileSystem.IsNameCharacter,
        fromLetter: false);

    // The Alto's own directory routines put a - for a character that a name cannot have.
    private static readonly NameRule s_names = s_whole with { InPlace = '-', KeepsCase = true };

    private readonly AltoFileSystem _files;

    private AltoVolume(AltoFileSystem files, FlatVolume volume) : base(volume) => _files = files;

    /// <summary>
    ///  Reads a Diablo pack.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="clock">What gives a changed file its dates, or null for the host's clock.</param>
    /// <returns>The volume, or null when the image is not a pack whose main directory reads.</returns>
    internal static AltoVolume? Read(byte[] image, TimeProvider? clock = null) =>
        AltoFileSystem.Open(image, clock) is { } files ? new(files, Listing(files, name: "")) : null;

    /// <summary>
    ///  Reads a Trident pack.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="clock">What gives a changed file its dates, or null for the host's clock.</param>
    /// <returns>
    ///  A volume for each file system whose main directory reads: up to three on a T-300, which are numbered as TFU numbers them.
    /// </returns>
    internal static IReadOnlyList<AltoVolume> ReadTrident(byte[] image, TimeProvider? clock = null)
    {
        if (!TridentPages.IsPack(image.Length)) { return []; }
        IReadOnlyList<TridentPages> systems = TridentPages.Systems(image);
        List<AltoVolume> volumes = [];
        foreach (TridentPages pages in systems)
        {
            if (AltoFileSystem.Open(pages, clock) is not { } files) { continue; }
            volumes.Add(new(files, Listing(files, systems.Count == 1 ? "" : $"File system {pages.System}")));
        }

        return volumes;
    }

    private static FlatVolume Listing(AltoFileSystem files, string name)
    {
        FlatVolume volume = new("Alto", name, new(files.FreePages, files.PageCount, files.PageBytes, "pages"))
        {
            Listing = path => path.EndsWith('.') ? path[..^1] : path,
            Own = [AltoFileSystem.DirectoryName, AltoFileSystem.DescriptorName]
        };

        if (files.Problem is { } problem) { volume.Report(problem); }
        foreach (AltoFile file in files.Files)
        {
            MediaFile listed = new(
                file.Name,
                file.Name,
                file.Id.IsDirectory ? "Directory" : "",
                file.Length,
                Sectors: file.Pages.Count,
                Modified: file.Written,
                Problem: file.Problem);

            if (file.Problem is null)
            {
                volume.AddUnread(listed, () => files.Read(file));
            }
            else
            {
                volume.Add(listed, contents: null);
            }
        }

        return volume;
    }

    /// <summary>
    ///  Gets the pack's kind, by its size.
    /// </summary>
    internal string Pack => _files.Pack;

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);

        // A period at the end is the pack's mark for it, not a part of the name.
        return base.FitName(name.TrimEnd(' ', '.'), number);
    }

    /// <inheritdoc/>
    protected override void CheckName(string name)
    {
        if (name.Length is 0 or > AltoFileSystem.LongestName || name.EndsWith('.') || !name.All(AltoFileSystem.IsNameCharacter))
        {
            throw new ArgumentException(
                $"'{name}' is not an Alto file's name: 1 to {AltoFileSystem.LongestName} letters, digits and + - . ! $.",
                nameof(name));
        }
    }

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        bool typed = !string.IsNullOrEmpty(options?.Type) || (options?.Address ?? options?.ExecutionAddress) is not null;
        if (typed) { throw new ArgumentException("An Alto file has no type or address.", nameof(options)); }
        if (options is { Locked: true }) { throw NoLocks(); }

        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        AltoFileSystem files = _files.Copy();
        if (index < 0)
        {
            path = Listed(path);
            CheckName(path);
            files.Add(path, contents);
        }
        else
        {
            files.Replace(Changeable(index), contents);
        }

        return files.Image;
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        AltoFile file = Changeable(Files.Require(path));
        if (_files.Boots(file)) { throw new IOException($"The pack starts '{file.Name}', so it is not deleted."); }
        AltoFileSystem files = _files.Copy();
        files.Delete(file);
        return files.Image;
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        int index = Files.Require(path);
        AltoFile file = Changeable(index);
        name = Listed(name);
        CheckName(name);
        int taken = Files.FindOther(name, index);
        if (taken >= 0) { throw Taken(taken); }
        AltoFileSystem files = _files.Copy();
        files.Rename(file, name);
        return files.Image;
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked) =>
        throw NoLocks();

    private static NotSupportedException NoLocks() => new("The Alto's file system has no locked files.");

    // A file to change: one that reads, and is not the file system's own.
    private AltoFile Changeable(int index)
    {
        AltoFile file = _files.Files[index];
        if (AltoFileSystem.IsOwn(file)) { throw new IOException($"'{file.Name}' is the file system's own."); }
        if (file.Id.IsDirectory) { throw new IOException($"'{file.Name}' is a directory."); }
        return file.Problem is null
            ? file
            : throw new InvalidDataException($"'{file.Name}' is damaged, so it is not changed. {file.Problem}");
    }
}
