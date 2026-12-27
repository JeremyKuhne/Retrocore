// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json.Nodes;
using Retrocore.Hosting.Catalog;
using Retrocore.Media.Floppy;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  Sorts files, folders and .zip files of images into titles for a library, by what each image says of itself and then by its
///  file name, and adds them.
/// </summary>
/// <remarks>
///  <para>
///   Sorting changes no library, but for its index in local data. The images in a .zip are copied out, to a folder that is deleted with this.
///  </para>
/// </remarks>
internal sealed class ImageSorter : DisposableBase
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
    private long _copied;
    private readonly string _copies = Path.Join(Path.GetTempPath(), $"retrocore-sort-{Guid.NewGuid():N}");

    /// <summary>
    ///  Makes a sorter for a library.
    /// </summary>
    /// <param name="library">The library to sort for.</param>
    /// <param name="localData">Local data's folder, where the libraries' indexes are kept.</param>
    internal ImageSorter(MediaLibrary library, string localData)
    {
        _library = library;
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
    ///  The files, folders and .zip files; none for the library's own images that no title has.
    /// </param>
    /// <param name="others">
    ///  The libraries whose images are not to be added again, the library itself among them or not.
    /// </param>
    /// <param name="cancellation">Stops it.</param>
    /// <returns>The titles found, and what is not added.</returns>
    /// <exception cref="FileNotFoundException">One of the paths is not there.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">A path or the library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    internal SortedImages Sort(IReadOnlyList<string> paths, IEnumerable<MediaLibrary> others, CancellationToken cancellation)
    {
        LibraryFile file = new LibraryEditor(_library).Read();
        LibraryIndex index = LibraryIndex.Refresh(_library, _localData);
        Dictionary<string, string> known = [with(StringComparer.OrdinalIgnoreCase)];
        HashSet<string> titled = [with(LibraryFile.PathComparer), .. MediaLibrary.Titled(file.Titles, index).Keys];
        Know(_library, file, index, onlyTitled: true);
        foreach (MediaLibrary other in others.Where(other => !LibraryFile.PathComparer.Equals(other.Root, _library.Root)))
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

        List<(string Image, string Library)> already = [];
        List<(string Image, string Same)> twice = [];
        Dictionary<string, string> seen = [with(StringComparer.OrdinalIgnoreCase)];
        List<FoundImage> found = [];
        foreach ((string path, string from, string name) in files)
        {
            cancellation.ThrowIfCancellationRequested();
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
                    already.Add((from, library));
                    continue;
                }

                found.Add(Describe(path, from, name));
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                left.Add((from, exception.Message));
            }
        }

        return new([.. Titles(Sides(found), file)], already, twice, left);

        // One so large that the index has no hash of it is known by its title's.
        void Know(MediaLibrary library, LibraryFile from, LibraryIndex images, bool onlyTitled)
        {
            foreach ((string path, List<(JsonObject Title, JsonObject Release, JsonObject Image)> of) in MediaLibrary.Titled(from.Titles, images))
            {
                if ((images.Images.GetValueOrDefault(path)?.Sha256 ?? LibraryTitles.Text(of[0].Image, "sha256")) is { } sha256)
                {
                    known.TryAdd(sha256, library.Name);
                }
            }

            if (onlyTitled) { return; }
            foreach ((string path, IndexedImage image) in images.Images)
            {
                // A library inside another has its own images.
                if (image.Sha256 is { } sha256 && !library.IsInner(path)) { known.TryAdd(sha256, library.Name); }
            }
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
            Labels = [.. title.Images.Select(image => (image.Label, (string?)image.LabelFrom))],
            IsExact = true
        },
        _localData);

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
            else if (ZipImages.IsImage(path) && _library.FullPathOf(path) is { } full)
            {
                files.Add((full, path, Path.GetFileName(path)));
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
        foreach (string entry in KryoFluxImage.OnePerDisk(folder.Entries().Select(entry => entry.Path).Order(StringComparer.Ordinal)))
        {
            cancellation.ThrowIfCancellationRequested();
            if (folder.FullPathOf(entry) is { } inside) { Take(inside, Path.Join(path, entry)); }
        }

        return files;

        void Take(string file, string from)
        {
            if (StartFile.Extension(file) == "zip")
            {
                Open(file, from);
            }
            else if (KryoFluxImage.IsTrack(file))
            {
                left.Add((from, NoCapture));
            }
            else if (ZipImages.IsImage(Path.GetFileName(file)))
            {
                files.Add((file, from, Path.GetFileName(file)));
            }
            else
            {
                left.Add((from, null));
            }
        }

        void Open(string zip, string from)
        {
            try
            {
                List<string> large = [];
                IReadOnlyList<string> images = ZipImages.List(zip, large);
                foreach (string image in large)
                {
                    left.Add(($"{from}/{image}", "It is too large to take out of the .zip."));
                }

                foreach (string image in images)
                {
                    cancellation.ThrowIfCancellationRequested();
                    try
                    {
                        TakeOut(zip, from, image, isOnly: images.Count + large.Count == 1);
                    }
                    catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
                    {
                        // The archive's other images can still be right.
                        left.Add(($"{from}/{image}", exception.Message));
                    }
                }

                if (images.Count + large.Count == 0) { left.Add((from, null)); }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                left.Add((from, exception.Message));
            }
        }

        void TakeOut(string zip, string from, string image, bool isOnly)
        {
            string own = ZipImages.FileName(image);
            if (KryoFluxImage.IsTrack(image))
            {
                left.Add(($"{from}/{image}", NoCapture));
                return;
            }

            if (_copied > MostCopied)
            {
                throw new IOException("The .zip files have more than can be taken out at once.");
            }

            string copy = ZipImages.Extract(zip, image, _copies);
            _copied += new FileInfo(copy).Length;

            // An archive of one image is often named better than it.
            bool named = isOnly && !ImageName.Of(Path.GetFileNameWithoutExtension(own)).IsDescribed;
            files.Add((copy, $"{from}/{image}", named ? Path.GetFileNameWithoutExtension(zip) + Path.GetExtension(own) : own));
        }
    }

    private static FoundImage Describe(string path, string from, string file)
    {
        JsonObject says = LibraryEditor.Describe(path);
        ImageName name = ImageName.Of(Path.GetFileNameWithoutExtension(file));
        string? volume = name is { IsPlain: true, IsDescribed: false } ? VolumeOf(path) : null;
        string? own = LibraryTitles.Text(says, "title");
        string? side = LibraryTitles.Text(says, "sideName") ?? LibraryTitles.Text(says, "side");
        string? version = LibraryTitles.Text(says, "version");
        string? publisher = LibraryTitles.Text(says, "publisher");
        int? year = int.TryParse(says["year"]?.ToString(), out int said) ? said : null;
        (string? platform, bool isNamed) = PlatformOf(path, says);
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

    // The platform, and whether the image names it, rather than Retrocore telling it from the contents and the extension.
    private static (string? Platform, bool IsNamed) PlatformOf(string path, JsonObject says)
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
            .GroupBy(image => (image.Folder, Path.GetExtension(image.Path).ToUpperInvariant(), image.Title[..^1].ToUpperInvariant()));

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

    // Whether images of one name are the disks of one release: each has a label of its own, and all are of one format. Those of several
    // platforms are otherwise a release for each, as a platform is guessed from each image alone.
    private static bool IsOneSet(FoundImage[] images) => images.Length > 1
        && images.All(image => image.Label is not null)
        && AreApart(images)
        && images.Select(image => Path.GetExtension(image.Path).ToUpperInvariant()).Distinct().Count() == 1;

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

            look.Add("Others here have this name");
        }

        List<JsonObject> same =
        [
            .. file.Titles.Where(title => string.Equals(LibraryTitles.Text(title, "name"), first.Title, StringComparison.OrdinalIgnoreCase))
        ];

        if (same.Count > 1) { look.Add("The library has several titles of this name"); }
        if (same.Count == 1)
        {
            bool joins = LibraryTitles.Releases(same[0]).Any(each =>
                string.Equals(LibraryTitles.Text(each, "name"), release, StringComparison.OrdinalIgnoreCase)
                    && string.Equals(LibraryTitles.Text(each, "platform"), images[0].Platform, StringComparison.OrdinalIgnoreCase));

            look.Add(joins ? "The library has this release, which these would be added to" : "The library has a title of this name, which this would be a release of");
        }

        if (images[0].Platform is null) { look.Add("It could be for several platforms"); }
        if (images.Select(image => image.Platform).Distinct().Count() > 1)
        {
            look.Add("Its disks could be for different platforms");
        }

        if (images.Any(image => image.Guessed)) { look.Add("The sides are guessed from the names"); }
        if (!AreApart(images)) { look.Add("Nothing says which disk is which"); }
        if (first.Source == "volume name")
        {
            look.Add("The title is the volume's name");
        }
        else if (first.Source == "file name" && !first.Name.IsDescribed)
        {
            look.Add("The title is only the file's name");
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

        return new(
            first.Title,
            release,
            images[0].Platform,
            publisher?.Publisher,
            year?.Year,
            sources,
            [.. images.Select(image => new SortedImage(image.Path, image.From, image.Label)
            {
                LabelFrom = From(image, "label")
            })],
            look);

        static string From(FoundImage? image, string key) => image?.FromImage.Contains(key) == true ? "image" : "file name";
    }
}
