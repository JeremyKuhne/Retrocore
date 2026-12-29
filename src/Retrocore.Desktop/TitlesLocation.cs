// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  The titles of one library, or of every library together.
/// </summary>
/// <param name="root">The library's folder, or null for every library.</param>
/// <param name="name">The library's name, or null likewise.</param>
internal sealed class TitlesLocation(string? root = null, string? name = null) : MediaLocation
{
    /// <summary>
    ///  What the titles of every library are called.
    /// </summary>
    internal const string All = "All Titles";

    /// <summary>
    ///  Gets the library's folder, or null for every library.
    /// </summary>
    internal string? Root => root;

    /// <summary>
    ///  Gets the drive whose titles are the only ones listed, or null for all.
    /// </summary>
    internal DriveFit? Fit { get; init; }

    /// <inheritdoc/>
    internal override string Title => Fit is { } fit ? $"For {fit.Name}" : name ?? All;

    /// <inheritdoc/>
    internal override string Path => Fit is { } fit ? $"{All} › For {fit.Name}" : name is null ? All : $"Libraries › {name}";

    /// <inheritdoc/>
    internal override string Key => Fit is { } fit ? $"titles/for/{fit.Owner}/{fit.Id}" : $"titles/{root}";

    /// <inheritdoc/>
    internal override string Icon => root is null ? "extensions" : "library";

    /// <inheritdoc/>
    internal override string TypeHeading => "Publisher";

    /// <inheritdoc/>
    internal override string SizeHeading => "Year";

    /// <inheritdoc/>
    internal override string DetailHeading => "Platforms";

    /// <inheritdoc/>
    internal override bool IsLibrary => true;

    /// <inheritdoc/>
    internal override string? SearchPath => root;

    /// <summary>
    ///  Opens a library: its titles, or its folder when it has none or its file cannot be read.
    /// </summary>
    /// <param name="root">The library's folder.</param>
    /// <returns>The place.</returns>
    /// <exception cref="IOException">The library is not in the list any more.</exception>
    internal static MediaLocation Open(string root)
    {
        LibraryFile? file = null;
        try
        {
            file = LibraryFile.Load(System.IO.Path.Join(root, MediaLibrary.FileName));
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            // Its images are still there to see, and All Titles says what is wrong with it.
        }

        if (file is not { Titles.Count: > 0 }) { return new LocalLocation(root); }
        return new TitlesLocation(root, Libraries(root, []) is [{ } library] ? library.Name : file.Name ?? System.IO.Path.GetFileName(root));
    }

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        List<string> problems = [];
        List<MediaLibrary> libraries = Libraries(root, problems);
        (List<TitleEntry> entries, List<(MediaLibrary, JsonObject)> images) = Read(libraries, problems, cancellation);
        ILookup<string, string> titled = entries
            .SelectMany(entry => LibraryTitles.Releases(entry.Title).SelectMany(LibraryTitles.Images)
                .Select(image => (entry.Library.Root, Path: LibraryTitles.Text(image, "path") ?? "")))
            .ToLookup(image => image.Root, image => image.Path);

        if (Fit is { } fit)
        {
            entries.RemoveAll(entry => fit.ImagesOf(entry).Count == 0);
            images.RemoveAll(loose => LibraryTitles.Text(loose.Item2, "file") is not { } file || !fit.Takes(file) || !fit.Runs(loose.Item2));
        }

        List<MediaItem> items = [.. entries.Select(Row)];

        // As Not in a Title lists them.
        int loose = images.GroupBy(image => image.Item1.Root)
            .Sum(library => UntitledImages.Among([.. titled[library.Key]], library.Select(image => LibraryTitles.Text(image.Item2, "path")).OfType<string>()).Count());

        string titles = $"{items.Count:N0} {(items.Count == 1 ? "title" : "titles")}";
        string summary = loose == 0 ? titles : $"{titles}, and {loose:N0} {(loose == 1 ? "image" : "images")} in no title";
        int missing = root is not null && libraries is [{ } only] ? MissingOf(only) : 0;
        if (missing != 0) { summary += $", {missing:N0} {(missing == 1 ? "image" : "images")} missing"; }
        PlaceHeader? header = root is not null && libraries is [{ } one]
            ? new(one.Name, one.Zip is not null ? "A pack, in a .zip file. Machines save to copies of their own."
                : one.Archive ? "An archive. Machines save to copies of their own."
                    : LibraryFolders.IsReadOnly(one.Root) ? "A shared library that is read-only. Machines can't save to its images."
                        : "A shared library. Machines save to its images.", one.Root, Adds: !LibraryFolders.IsReadOnly(one.Root))
            {
                Extracts = one.Zip is null ? null : one,
                Packs = one.Zip is null ? one : null,
                Lacks = missing != 0 && (one.Zip is not null || !LibraryFolders.IsReadOnly(one.Root)) ? one : null
            }

            : Fit is { } drive
                ? new(Title, $"The titles with a disk or tape that {drive.Name} takes.") { InsertsIn = drive }
                : null;

        return new([.. items.OrderBy(item => item.Name, StringComparer.CurrentCultureIgnoreCase)], summary, problems)
        {
            Header = header,
            Startable = folders => Startable(libraries, folders)
        };
    }

    /// <summary>
    ///  Reads the titles of libraries, and their images in no title.
    /// </summary>
    /// <param name="libraries">The libraries.</param>
    /// <param name="problems">Where to say what cannot be read.</param>
    /// <param name="cancellation">Stops it.</param>
    /// <returns>The titles, and the other images, each library's in turn.</returns>
    internal static (List<TitleEntry> Titles, List<(MediaLibrary Library, JsonObject Image)> Loose) Read(
        IEnumerable<MediaLibrary> libraries,
        List<string> problems,
        CancellationToken cancellation)
    {
        List<TitleEntry> titles = [];
        List<(MediaLibrary, JsonObject)> loose = [];
        ILookup<string, StartedMachine> machines = StartedMachine.Find();
        foreach (MediaLibrary library in libraries)
        {
            cancellation.ThrowIfCancellationRequested();
            JsonObject found = new LibrarySearch().Find([library], RetrocorePlaces.Current.LocalData, problems);
            titles.AddRange((found["titles"] as JsonArray ?? []).OfType<JsonObject>().Select(title => new TitleEntry(library, title, Release: null)
            {
                Machines = [.. machines[LibraryTitles.Text(title, "id") ?? ""]]
            }));

            loose.AddRange((found["images"] as JsonArray ?? []).OfType<JsonObject>().Select(image => (library, image)));
        }

        return (titles, loose);
    }

    // The keys of the releases that start on a machine whose ROMs are there. A library that cannot be read has none, as
    // its list says why.
    private static HashSet<string> Startable(IEnumerable<MediaLibrary> libraries, IReadOnlyList<string> romFolders)
    {
        HashSet<string> keys = [];
        Dictionary<string, bool> has = [];
        foreach (MediaLibrary library in libraries)
        {
            try
            {
                foreach ((string id, (LibraryStart? start, _)) in new LibraryEditor(library).EveryStart(RetrocorePlaces.Current.LocalData))
                {
                    if (start is null) { continue; }
                    JsonObject bare = MachineRoms.Bare(start);
                    string key = bare.ToJsonString();
                    if (!has.TryGetValue(key, out bool runs)) { has[key] = runs = MachineRoms.Has(bare, romFolders); }

                    if (runs) { keys.Add(TitleEntry.KeyOfRelease(library.Root, id)); }
                }
            }
            catch (Exception exception) when (IsReadFailure(exception))
            {
            }
        }

        return keys;
    }

    /// <summary>
    ///  Finds the libraries.
    /// </summary>
    /// <param name="root">The folder of the only one wanted, or null for all.</param>
    /// <param name="problems">Where to say what of all of them cannot be read.</param>
    /// <returns>The libraries.</returns>
    /// <exception cref="IOException">The one wanted is not in the list any more.</exception>
    internal static List<MediaLibrary> Libraries(string? root, List<string> problems)
    {
        // What is wrong with the others is not said of the one wanted.
        List<MediaLibrary> libraries = MediaLibrary.Find(RetrocorePlaces.Current, root is null ? problems : []);
        if (root is null) { return libraries; }
        return libraries.Find(library => string.Equals(library.Root, root, LaunchMedia.PathComparison)) is { } wanted
            ? [wanted]
            : throw new IOException($"{root} is not in the list of libraries any more.");
    }

    private static MediaItem Row(TitleEntry entry)
    {
        bool hasNumber = int.TryParse(entry.Title["year"]?.ToString(), CultureInfo.InvariantCulture, out int year);
        return new(
            MediaItemKind.Title,
            entry.Name,
            LibraryTitles.Text(entry.Title, "publisher") ?? LibraryTitles.Text(entry.Title, "developer") ?? "",
            hasNumber ? year : null)
        {
            Entry = entry,
            Described = new(entry.Library, entry.Title, LibraryTitles.TitleKeys, entry.Name),
            Describe = entry.Describe,
            Amount = entry.Title["year"]?.ToString() ?? "",
            Detail = string.Join(", ", entry.Platforms),
            Words = LibrarySearch.Words(entry.Title),
            Open = entry.Open
        };
    }

    // How many images a library describes, in its titles or not, and does not have.
    private static int MissingOf(MediaLibrary library)
    {
        try
        {
            return new MissingImages(library, RetrocorePlaces.Current.LocalData).Missing().Count;
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            // The list says what is wrong with it.
            return 0;
        }
    }
}
