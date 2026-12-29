// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Retrocore.Hosting.Catalog;
using Retrocore.Media.Floppy;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  Sorts files, folders and archives of images into titles for a library, by what each image says of itself and then by its
///  file name, and adds them.
/// </summary>
/// <remarks>
///  <para>
///   Sorting changes no library, but for its index in local data. The images in a .zip or ShrinkIt archive are copied out, to a folder that is deleted with this.
///  </para>
/// </remarks>
internal sealed partial class ImageSorter : DisposableBase
{
    private static StringComparer LabelComparer
    {
        get;
    } = StringComparer.Create(CultureInfo.InvariantCulture, CompareOptions.IgnoreCase | CompareOptions.NumericOrdering);

    private const string NoCapture = "A KryoFlux capture, with a file for each track, is not sorted.";

    // A small archive can hold far more than the disk has room for.
    private const long MostCopied = 4L * 1024 * 1024 * 1024;

    private readonly MediaLibrary _library;
    private readonly string _localData;
    private readonly List<MediaLibrary> _others = [];
    private long _copied;
    private LibraryFile? _file;
    private readonly string _copies = Path.Join(Path.GetTempPath(), $"retrocore-sort-{Guid.NewGuid():N}");

    /// <summary>
    ///  Gets or sets whether files copied into the library are named after their titles, as <see cref="ImageOf.NamesFiles"/> says.
    /// </summary>
    internal bool NamesFiles { get; set; }

    /// <summary>
    ///  Makes a sorter for a library.
    /// </summary>
    /// <param name="library">The library to sort for.</param>
    /// <param name="localData">Local data's folder, where the libraries' indexes are kept.</param>
    internal ImageSorter(MediaLibrary library, string localData)
    {
        _library = library;
        NamesFiles = library.Archive;
        _localData = localData;
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        try
        {
            if (Directory.Exists(_copies)) { Directory.Delete(_copies, recursive: true); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // It is in the system's folder for such files.
        }
    }

    /// <summary>
    ///  Sorts images.
    /// </summary>
    /// <param name="paths">
    ///  The files, folders and archives; none for the library's own images that no title has.
    /// </param>
    /// <param name="others">
    ///  The libraries whose images are not to be added again, the library itself among them or not.
    /// </param>
    /// <param name="cancellation">Stops it.</param>
    /// <param name="progress">Told how many images are read, and of how many; or null.</param>
    /// <returns>The titles found, and what is not added.</returns>
    /// <exception cref="FileNotFoundException">One of the paths is not there.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">A path or the library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    internal SortedImages Sort(IReadOnlyList<string> paths, IEnumerable<MediaLibrary> others, CancellationToken cancellation, IProgress<(int Read, int Of)>? progress = null)
    {
        LibraryFile file = _file = new LibraryEditor(_library).Read();
        _others.AddRange(others.Where(other => !LibraryFile.PathComparer.Equals(other.Root, _library.Root)));
        LibraryIndex index = LibraryIndex.Refresh(_library, _localData);
        Dictionary<string, string> known = [with(StringComparer.OrdinalIgnoreCase)];
        Dictionary<string, string> disks = [with(StringComparer.OrdinalIgnoreCase)];
        Dictionary<string, string> compared = [with(LibraryFile.PathComparer)];
        HashSet<string> titled = [with(LibraryFile.PathComparer), .. MediaLibrary.Titled(file.Titles, index).Keys];
        Know(_library, file, index, onlyTitled: true);
        foreach (MediaLibrary other in _others)
        {
            cancellation.ThrowIfCancellationRequested();
            try
            {
                Know(other, new LibraryEditor(other).Read(), LibraryIndex.Refresh(other, _localData), onlyTitled: false);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                // Its images may then be added again.
            }
        }

        List<(string File, string? Why)> left = [];
        List<(string Path, string From, string Name)> files = paths.Count == 0
            ? [.. Untitled(index, titled, left)]
            : [.. paths.SelectMany(path => FilesIn(path, left, cancellation))];

        List<(string Image, string Library, bool IsSameFile)> already = [];
        List<(string Image, string Same)> twice = [];
        Dictionary<string, string> seen = [with(StringComparer.OrdinalIgnoreCase)];
        List<FoundImage> found = [];
        foreach ((int at, (string path, string from, string name)) in files.Index())
        {
            cancellation.ThrowIfCancellationRequested();
            progress?.Report((at, files.Count));
            try
            {
                string sha256 = ImageHashes.Of(path) ?? throw new IOException("It cannot be read.");
                if (seen.TryGetValue(sha256, out string? same))
                {
                    twice.Add((from, same));
                    continue;
                }

                seen[sha256] = from;
                if (known.TryGetValue(sha256, out string? library))
                {
                    already.Add((from, library, IsSameFile: true));
                    continue;
                }

                if (disks.Count != 0 && ImageHashes.SectorsOf(path) is { } sectors && disks.TryGetValue(sectors, out library))
                {
                    already.Add((from, library, IsSameFile: false));
                    continue;
                }

                found.Add(Describe(path, from, name, PackedImage.IsCompressed(path) ? ArchivedImages.Extract(path, PackedImage.NameIn(path), _copies) : path));
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                left.Add((from, exception.Message));
            }
        }

        FindNear(found, compared, cancellation, progress);
        return new([.. Titles(Versions(Sides(found), file), file)], already, twice, left);

        // One so large that the index has no hash of it is known by its title's.
        void Know(MediaLibrary library, LibraryFile from, LibraryIndex images, bool onlyTitled)
        {
            foreach ((string path, List<(JsonObject Title, JsonObject Release, JsonObject Image)> of) in MediaLibrary.Titled(from.Titles, images))
            {
                IndexedImage? read = images.Images.GetValueOrDefault(path);
                bool isRead = read?.Sha256 is not null;
                JsonObject image = of[0].Image;
                string? sha256 = isRead ? read?.Sha256 : LibraryTitles.Text(image, "sha256");
                string? sectors = isRead ? read?.SectorsSha256 : LibraryTitles.Text(image, "sectorsSha256");
                if (sha256 is not null) { known.TryAdd(sha256, library.Name); }
                if (sectors is not null) { disks.TryAdd(sectors, library.Name); }

                if (read?.InCloud == false && library.FullPathOf(path) is { } full)
                {
                    string? edition = LibraryTitles.Text(of[0].Release, "name");
                    string? label = LibraryTitles.Images(of[0].Release).Skip(1).Any() ? LibraryTitles.Text(image, "label") : null;
                    string name = $"{LibraryTitles.Text(of[0].Title, "name")}{(edition is null ? "" : $" {edition}")}";
                    compared.TryAdd(full, label is null ? name : $"{name}, {label}");
                }
            }

            if (onlyTitled) { return; }
            foreach ((string path, IndexedImage image) in images.Images)
            {
                // A library inside another has its own images.
                if (library.IsInner(path)) { continue; }
                if (image.Sha256 is { } sha256) { known.TryAdd(sha256, library.Name); }
                if (image.SectorsSha256 is { } sectors) { disks.TryAdd(sectors, library.Name); }
                if (!image.InCloud && library.FullPathOf(path) is { } full)
                {
                    compared.TryAdd(full, Path.GetFileName(path));
                }
            }
        }
    }

    // Says of each image found which of the libraries' or of the others found is nearly the same.
    private static void FindNear(
        List<FoundImage> found,
        Dictionary<string, string> compared,
        CancellationToken cancellation,
        IProgress<(int Read, int Of)>? progress)
    {
        if (found.Count == 0) { return; }
        (string Path, string Name)[] images = [.. compared.Select(image => (image.Key, image.Value)), .. found.Select(image => (image.Path, Path.GetFileName(image.From)))];
        IReadOnlySet<ulong>?[] sectors = new IReadOnlySet<ulong>?[images.Length];
        int read = 0;
        Parallel.For(0, images.Length, new ParallelOptions { CancellationToken = cancellation }, at =>
        {
            try
            {
                sectors[at] = NearCopies.Read(images[at].Path);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                // It is then compared with none.
            }

            progress?.Report((Interlocked.Increment(ref read), images.Length));
        });

        NearCopies copies = new();
        foreach ((int at, (string path, string name)) in images.Index())
        {
            copies.Add(name, path, sectors[at]);
        }

        for (int at = 0; at < found.Count; at++)
        {
            if (sectors[compared.Count + at] is not { } own) { continue; }
            NearCopy? near = copies.Find(own, except: compared.Count + at);
            found[at] = found[at] with { Near = near };
        }
    }

    /// <summary>
    ///  Adds a title that was sorted to the library, with all of its images or none. An image outside the library is copied
    ///  into it.
    /// </summary>
    /// <param name="title">The title, as it was sorted or as someone changed it.</param>
    /// <returns>What was added.</returns>
    /// <exception cref="ArgumentException">
    ///  The library has several titles of the name, or an image is none it can have.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">A file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal AddedImages Add(SortedTitle title) => new LibraryEditor(_library).Add(
        [.. title.Images.Select(image => image.Path)],
        new ImageOf(title.Name, Release: title.Release, Platform: title.Platform)
        {
            Publisher = title.Publisher,
            Year = title.Year,
            Sources = title.Sources,
            Labels = [.. title.Images.Select(image => (image.Label, image.LabelFrom))],
            IsExact = true,
            NamesFiles = NamesFiles
        },
        _localData);

    /// <summary>
    ///  Adds a title as <see cref="Add"/> does, and deletes the files that its images were copied from once the library has them.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <param name="keep">The files to leave where they are, such as a disk that a machine is using.</param>
    /// <returns>The files that are left where they were, and why.</returns>
    /// <exception cref="ArgumentException">As <see cref="Add"/>.</exception>
    /// <exception cref="InvalidOperationException">Likewise.</exception>
    /// <exception cref="InvalidDataException">Likewise.</exception>
    /// <exception cref="IOException">Likewise. No file was deleted.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal IReadOnlyList<(string File, string Why)> Move(SortedTitle title, IReadOnlySet<string> keep)
    {
        AddedImages added = Add(title);
        Dictionary<string, string> there = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (string path in added.Images.Select(image => LibraryTitles.Text(image, "path")).OfType<string>().Concat(added.Already))
        {
            // Read back, as the original goes.
            if (_library.FullPathOf(path) is { } full && ImageHashes.Of(full) is { } sha256) { there[sha256] = full; }
        }

        // A link can give a file another path than the one that says what is using it.
        HashSet<string> kept = [with(LibraryFile.PathComparer), .. keep, .. keep.Select(MediaLibraries.RealPath).OfType<string>()];
        List<(string File, string Why)> left = [];
        foreach (string path in title.Images.Select(image => image.Path).Where(CanMove))
        {
            try
            {
                string? real = MediaLibraries.RealPath(path);
                if (kept.Contains(path) || (real is not null && kept.Contains(real)))
                {
                    left.Add((path, "It is in a drive, or has changes that are not saved."));
                }
                else if (_others.Find(other => IsIn(other, path) || (real is not null && IsIn(other, real))) is { } other)
                {
                    left.Add((path, $"It is in the library {other.Name}."));
                }
                else if (ImageHashes.Of(path) is not { } sha256)
                {
                    left.Add((path, "It can't be read now."));
                }
                else if (!there.TryGetValue(sha256, out string? copy))
                {
                    left.Add((path, "It changed as it was copied."));
                }
                else if (!Remove(path, copy))
                {
                    left.Add((path, "The library uses this file itself."));
                }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                left.Add((path, exception.Message));
            }
        }

        return left;

        static bool IsIn(MediaLibrary other, string path) => other.PathOf(path) is not null
            || (MediaLibraries.RealPath(other.Root) is { } root && MediaLibrary.Inside(root, path) is not null);
    }

    /// <summary>
    ///  Deletes a file that a library has a copy of, unless the two are one file, which a link or another name for a drive
    ///  can give a second path: the copy can then not be read once this one is renamed.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="copy">The copy of it.</param>
    /// <returns>Whether it was deleted.</returns>
    /// <exception cref="IOException">It cannot be deleted.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static bool Remove(string path, string copy)
    {
        string aside = $"{path}.{Guid.NewGuid():N}";
        File.Move(path, aside);
        try
        {
            if (!Reads(copy))
            {
                File.Move(aside, path);
                return false;
            }

            File.Delete(aside);
        }
        catch
        {
            File.Move(aside, path);
            throw;
        }

        return true;

        // A link to the file is still there without it, so the file is opened.
        static bool Reads(string file)
        {
            try
            {
                using FileStream stream = File.OpenRead(file);
                return true;
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                return false;
            }
        }
    }

    /// <summary>
    ///  Gets whether an image is a file of its own outside the library, which it can be moved from.
    /// </summary>
    /// <param name="path">The image's path, as <see cref="SortedImage.Path"/> has it.</param>
    /// <returns>False for one taken out of an archive or in the library already.</returns>
    internal bool CanMove(string path) => !IsInLibrary(path) && MediaLibrary.Inside(_copies, path) is null;

    /// <summary>
    ///  Gets whether an image is in the library already.
    /// </summary>
    /// <param name="path">The image's path, likewise.</param>
    /// <returns>True when it is a file of the library's.</returns>
    internal bool IsInLibrary(string path) => _library.PathOf(path) is not null;

    /// <summary>
    ///  Says what the library has of a title's name, as the images were sorted.
    /// </summary>
    /// <param name="name">The title's name.</param>
    /// <param name="release">The release's name, or null.</param>
    /// <param name="platform">The platform, or null.</param>
    /// <returns>Why someone should look, or null when it has no such title.</returns>
    internal string? InLibrary(string name, string? release, string? platform) => _file is { } file ? InLibrary(file, name, release, platform) : null;

    private static string? InLibrary(LibraryFile file, string name, string? release, string? platform)
    {
        List<JsonObject> same =
        [
            .. file.Titles.Where(title => string.Equals(LibraryTitles.Text(title, "name"), name, StringComparison.OrdinalIgnoreCase))
        ];

        if (same.Count != 1) { return same.Count == 0 ? null : "The library has several titles of this name"; }
        bool joins = LibraryTitles.Releases(same[0]).Any(each =>
            string.Equals(LibraryTitles.Text(each, "name"), release, StringComparison.OrdinalIgnoreCase)
                && string.Equals(LibraryTitles.Text(each, "platform"), platform, StringComparison.OrdinalIgnoreCase));

        return joins ? "The library has this release, which these would be added to" : "The library has a title of this name, which this would be a release of";
    }

    // The library's own images that are in no title, and in left the captures.
    private List<(string Path, string From, string Name)> Untitled(LibraryIndex index, HashSet<string> titled, List<(string File, string? Why)> left)
    {
        List<(string Path, string From, string Name)> files = [];

        // Those with a title come first, so that the other tracks of a capture that has one are left out with it.
        IEnumerable<string> untitled = index.Images
            .Where(image => !image.Value.InCloud && !titled.Contains(image.Key) && !_library.IsInner(image.Key))
            .Select(image => image.Key)
            .Order(StringComparer.Ordinal);

        foreach (string path in KryoFluxImage.OnePerDisk(titled.Concat(untitled)).Where(path => !titled.Contains(path)))
        {
            if (KryoFluxImage.IsTrack(path))
            {
                left.Add((path, NoCapture));
            }
            else if (ArchivedImages.IsImage(PackedImage.PlainPath(path)) && _library.FullPathOf(path) is { } full)
            {
                files.Add((full, path, Path.GetFileName(PackedImage.PlainPath(path))));
            }
        }

        return files;
    }

    // The images that a path given is or has, and in left what else it has.
    private List<(string Path, string From, string Name)> FilesIn(string path, List<(string File, string? Why)> left, CancellationToken cancellation)
    {
        List<(string Path, string From, string Name)> files = [];
        string full = Path.GetFullPath(path);
        if (File.Exists(full))
        {
            Take(full, path);
            return files;
        }

        if (!Directory.Exists(full)) { throw new FileNotFoundException($"{path} is not there."); }

        // As a library lists its files: not past links, nor hidden files.
        MediaLibrary folder = MediaLibrary.Read(full, full, readOnly: true, []);
        // In the order of their names without extensions, so that of two that are the same, maze.dsk is before maze copy.dsk.
        IOrderedEnumerable<string> entries = folder.Entries()
            .Select(entry => entry.Path)
            .OrderBy(entry => Path.ChangeExtension(entry, extension: null), StringComparer.Ordinal)
            .ThenBy(entry => entry, StringComparer.Ordinal);

        foreach (string entry in KryoFluxImage.OnePerDisk(entries))
        {
            cancellation.ThrowIfCancellationRequested();
            if (folder.FullPathOf(entry) is { } inside) { Take(inside, Path.Join(path, entry)); }
        }

        return files;

        void Take(string file, string from)
        {
            string plain = PackedImage.PlainPath(file);
            if (plain != file && ArchivedImages.IsImage(plain) && !KryoFluxImage.IsTrack(plain) && _library.PathOf(file) is not null)
            {
                // The library's own, which stays as it is.
                files.Add((file, from, Path.GetFileName(plain)));
            }
            else if (ArchivedImages.IsArchive(file))
            {
                Open(file, from);
            }
            else if (KryoFluxImage.IsTrack(file))
            {
                left.Add((from, NoCapture));
            }
            else if (ArchivedImages.IsImage(Path.GetFileName(file)))
            {
                files.Add((file, from, Path.GetFileName(file)));
            }
            else
            {
                left.Add((from, null));
            }
        }

        void Open(string archive, string from)
        {
            try
            {
                List<(string Name, string Why)> unread = [];
                IReadOnlyList<string> images = ArchivedImages.List(archive, unread);
                left.AddRange(unread.Select(item => (item.Name.Length == 0 ? from : $"{from}/{item.Name}", (string?)item.Why)));
                foreach (string image in images)
                {
                    cancellation.ThrowIfCancellationRequested();
                    try
                    {
                        TakeOut(archive, from, image, isOnly: images.Count + unread.Count == 1);
                    }
                    catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
                    {
                        // The archive's other images can still be right.
                        left.Add(($"{from}/{image}", exception.Message));
                    }
                }

                if (images.Count + unread.Count == 0) { left.Add((from, null)); }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                left.Add((from, exception.Message));
            }
        }

        void TakeOut(string archive, string from, string image, bool isOnly)
        {
            string own = ArchivedImages.FileName(image);
            if (KryoFluxImage.IsTrack(image))
            {
                left.Add(($"{from}/{image}", NoCapture));
                return;
            }

            if (_copied > MostCopied)
            {
                throw new IOException("The archives have more than can be taken out at once.");
            }

            string copy = ArchivedImages.Extract(archive, image, _copies);
            _copied += new FileInfo(copy).Length;

            // An archive of one image is often named better than it. The image in a gzip file has that file's name already,
            // and is in its folder, with the disk's other sides.
            bool named = isOnly && !PackedImage.IsGzip(archive) && !ImageName.Of(Path.GetFileNameWithoutExtension(own)).IsDescribed;
            string shown = isOnly && PackedImage.IsGzip(archive) ? from : $"{from}/{image}";
            files.Add((copy, shown, named ? Path.GetFileNameWithoutExtension(archive) + Path.GetExtension(own) : own));
        }
    }

    // What an image is, from its contents, which a compressed one has in a copy, and its name.
    private static FoundImage Describe(string path, string from, string file, string contents)
    {
        JsonObject says = LibraryEditor.Describe(contents);
        ImageName name = ImageName.Of(Path.GetFileNameWithoutExtension(file));
        string? volume = name is { IsPlain: true, IsDescribed: false } ? VolumeOf(contents) : null;
        string? own = LibraryTitles.Text(says, "title");
        string? side = LibraryTitles.Text(says, "sideName") ?? LibraryTitles.Text(says, "side");
        string? version = LibraryTitles.Text(says, "version");
        string? publisher = LibraryTitles.Text(says, "publisher");
        int? year = int.TryParse(says["year"]?.ToString(), out int said) ? said : null;
        (string? platform, bool isNamed) = PlatformOf(contents, says);
        HashSet<string> fromImage = [];
        if (isNamed) { fromImage.Add("platform"); }
        if (side is not null) { fromImage.Add("label"); }
        if (version is not null && name.Marks is null) { fromImage.Add("release"); }
        if (publisher is not null) { fromImage.Add("publisher"); }
        if (year is not null) { fromImage.Add("year"); }
        string release = string.Join(' ', new[] { version ?? name.Version, name.Marks }.OfType<string>());
        return new(path, from, name, Path.GetDirectoryName(from) ?? "")
        {
            Title = own ?? volume ?? name.Title,
            Source = own is not null ? "image" : volume is not null ? "volume name" : "file name",
            Label = side ?? name.Label,
            Release = release.Length == 0 ? null : release,
            Platform = platform,
            Publisher = publisher ?? name.Publisher,
            Year = year ?? name.Year,
            FromImage = fromImage,
        };
    }

    // The volume's name, when it says more than that the disk is one.
    private static string? VolumeOf(string path)
    {
        try
        {
            return StartFile.Volume(path)?.Name.Trim() is
                {
                Length: > 0
            } volume && !ImageName.Of(volume).IsPlain ? volume : null;
        }
        catch (InvalidDataException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Gets the platform an image is most likely for.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <param name="says">What it says of itself.</param>
    /// <returns>
    ///  The platform, or null, and whether the image names it, rather than Retrocore telling it from the contents and the extension.
    /// </returns>
    internal static (string? Platform, bool IsNamed) PlatformOf(string path, JsonObject says)
    {
        IEnumerable<CatalogMachine> named = LibraryTitles.Texts((says["hardware"] as JsonObject)?["machines"])
            .Select(MachineCatalog.ById)
            .OfType<CatalogMachine>();

        if (named.FirstOrDefault() is { } first) { return (LibraryPlatform.Of(first), true); }
        string[] platforms = [.. StartFile.Choices(path).Select(choice => LibraryPlatform.Of(choice.Machine)).Distinct()];
        return (platforms.Length == 1 ? platforms[0] : StartFile.Best(path) is { } best ? LibraryPlatform.Of(best.Machine) : null, false);
    }

    // Takes files beside each other whose names differ only in a last letter, a, b and so on, for one title's sides. A
    // last number is as likely to be a sequel's.
    private static List<FoundImage> Sides(List<FoundImage> found)
    {
        List<FoundImage> sorted = [.. found];
        IEnumerable<IGrouping<(string, string, string), FoundImage>> groups = found
            .Where(image => image is
                {
                Label: null, Source: "file name", Name.IsDescribed: false, Title.Length: > 3
            } && char.IsAsciiLetter(image.Title[^1]))
            .GroupBy(image => (image.Folder, PackedImage.KindOf(image.Path).ToUpperInvariant(), image.Title[..^1].ToUpperInvariant()));

        foreach (IGrouping<(string, string, string), FoundImage> group in groups)
        {
            List<FoundImage> sides = [.. group.OrderBy(image => char.ToUpperInvariant(image.Title[^1]))];
            if (sides.Count < 2 || sides.Where((image, at) => char.ToUpperInvariant(image.Title[^1]) != 'A' + at).Any())
            {
                continue;
            }

            foreach (FoundImage side in sides)
            {
                sorted[sorted.IndexOf(side)] = side with
                {
                    Title = side.Title[..^1].TrimEnd(' ', '-', '_'),
                    Label = $"Side {char.ToUpperInvariant(side.Title[^1])}",
                    Guessed = true
                };
            }
        }

        return sorted;
    }

    // Takes files whose names differ from a version on, as Apple DOS 3.1 Master and Apple DOS 3.2 Utility do, for releases of
    // one title, which the library can have already. A version has a point, as a number alone is as likely to be a sequel's.
    private static List<FoundImage> Versions(List<FoundImage> found, LibraryFile file)
    {
        HashSet<string> titles =
        [
            with(StringComparer.OrdinalIgnoreCase),
            .. file.Titles.Select(title => LibraryTitles.Text(title, "name")).OfType<string>(),
            .. found.Select(image => image.Title)
        ];

        Match?[] versions = [.. found.Select(image => image.Source == "file name" ? VersionInside().Match(image.Title) : null)];
        HashSet<string> several =
        [
            with(StringComparer.OrdinalIgnoreCase),
            .. versions
                .Where(match => match is { Success: true })
                .OfType<Match>()
                .GroupBy(match => match.Groups["title"].Value, StringComparer.OrdinalIgnoreCase)
                .Where(group => titles.Contains(group.Key)
                    || group.Select(match => match.Groups["version"].Value).Distinct(StringComparer.OrdinalIgnoreCase).Count() > 1)
                .Select(group => group.Key)
        ];

        List<FoundImage> sorted = [];
        foreach ((FoundImage image, Match? match) in found.Zip(versions))
        {
            if (match is not { Success: true } || !several.Contains(match.Groups["title"].Value))
            {
                sorted.Add(image);
                continue;
            }

            string version = match.Groups["version"].Value;
            sorted.Add(image with
            {
                Title = match.Groups["title"].Value,
                Release = image.Release is null ? version : $"{version} {image.Release}",
                GuessedVersion = true,
                FromImage = image.FromImage.Where(key => key != "release").ToHashSet()
            });
        }

        return sorted;
    }

    [GeneratedRegex(@"^(?<title>.*?[A-Za-z].*?)[\s_-]+v?(?<version>[0-9]+(\.[0-9]+)+[a-z]?([\s_-].*)?)$", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex VersionInside();

    // Whether images of one name are the disks of one release: each has a label of its own, and all are of one format. Those of several
    // platforms are otherwise a release for each, as a platform is guessed from each image alone.
    private static bool IsOneSet(FoundImage[] images) => images.Length > 1
        && images.All(image => image.Label is not null)
        && AreApart(images)
        && images.Select(image => PackedImage.KindOf(image.Path).ToUpperInvariant()).Distinct().Count() == 1;

    private static bool AreApart(FoundImage[] images) =>
        images.Select(image => image.Label?.ToUpperInvariant()).Distinct().Count() == images.Length;

    // Images of one name with several years or several publishers are of several works or editions, and those that say
    // neither are one more of them.
    private static IEnumerable<IEnumerable<FoundImage>> Editions(IEnumerable<FoundImage> images)
    {
        int years = images.Select(image => image.Year).OfType<int>().Distinct().Count();
        int publishers = images.Select(image => image.Publisher).OfType<string>().Distinct(StringComparer.OrdinalIgnoreCase).Count();
        return years > 1 || publishers > 1 ? images.GroupBy(image => (image.Year, image.Publisher?.ToUpperInvariant())) : [images];
    }

    private static IEnumerable<SortedTitle> Titles(List<FoundImage> found, LibraryFile file)
    {
        ILookup<(string, string?), FoundImage[]> releases = found
            .GroupBy(image => (image.Title.ToUpperInvariant(), image.Release?.ToUpperInvariant()))
            .SelectMany(Editions)
            .Select(edition => edition.OrderBy(image => image.Label, LabelComparer).ToArray())
            .SelectMany(images => IsOneSet(images) ? [images] : images.GroupBy(image => image.Platform).Select(platform => platform.ToArray()))
            .ToLookup(images => (images[0].Title.ToUpperInvariant(), images[0].Release?.ToUpperInvariant()));

        return releases
            .SelectMany(group => group.Select(images => TitleOf(
                images,
                file,
                isAlone: group.Count(others => others[0].Platform == images[0].Platform) == 1)))
            .OrderBy(title => title.Name, StringComparer.CurrentCultureIgnoreCase)
            .ThenBy(title => title.Release, StringComparer.CurrentCultureIgnoreCase)
            .ThenBy(title => title.Platform, StringComparer.CurrentCultureIgnoreCase);
    }

    private static SortedTitle TitleOf(FoundImage[] images, LibraryFile file, bool isAlone)
    {
        FoundImage first = Array.Find(images, image => image.Source == "image") ?? images[0];
        FoundImage? publisher = Array.Find(images, image => image.Publisher is not null);
        FoundImage? year = Array.Find(images, image => image.Year is not null);
        string? release = images[0].Release;
        bool fromName = From(images[0], "release") == "file name";
        List<string> look = [];
        if (!isAlone)
        {
            // They would be one release, so what tells them apart is in its name.
            string apart = string.Join(' ', new[]
            {
                year?.Year?.ToString(CultureInfo.InvariantCulture), publisher?.Publisher
            }.OfType<string>());

            if (apart.Length != 0)
            {
                fromName = (release is not null && fromName)
                    || (year is not null && From(year, "year") == "file name")
                    || (publisher is not null && From(publisher, "publisher") == "file name");

                release = release is null ? apart : $"{release} ({apart})";
            }

            look.Add(SortedTitle.SameName);
        }

        if (InLibrary(file, first.Title, release, images[0].Platform) is { } has) { look.Add(has); }
        if (images[0].Platform is null) { look.Add(SortedTitle.NoPlatform); }
        if (images.Select(image => image.Platform).Distinct().Count() > 1)
        {
            look.Add(SortedTitle.MixedPlatforms);
        }

        if (images.Any(image => image.Guessed)) { look.Add(SortedTitle.GuessedSides); }
        if (images.Any(image => image.GuessedVersion)) { look.Add(SortedTitle.GuessedVersion); }
        if (!AreApart(images)) { look.Add(SortedTitle.NotApart); }
        SortedImage[] sorted = [.. images.Select(image => new SortedImage(image.Path, image.From, image.Label)
        {
            LabelFrom = From(image, "label"), Near = image.Near
        })];

        if (first.Source == "volume name")
        {
            look.Add(SortedTitle.VolumeName);
        }
        else if (first.Source == "file name" && !first.Name.IsDescribed)
        {
            look.Add(SortedTitle.FileName);
        }

        // Of the details that there are.
        Dictionary<string, string> sources = new() { ["name"] = first.Source };
        if (release is not null) { sources["release"] = fromName ? "file name" : "image"; }
        if (images[0].Platform is not null)
        {
            sources["platform"] = images[0].FromImage.Contains("platform") ? "image" : "Retrocore";
        }

        if (publisher is not null) { sources["publisher"] = From(publisher, "publisher"); }
        if (year is not null) { sources["year"] = From(year, "year"); }

        SortedTitle title = new(
            first.Title,
            release,
            images[0].Platform,
            publisher?.Publisher,
            year?.Year,
            sources,
            sorted,
            look);

        return title with { Look = [.. title.NearCopies, .. look] };

        static string From(FoundImage? image, string key) => image?.FromImage.Contains(key) == true ? "image" : "file name";
    }
}
