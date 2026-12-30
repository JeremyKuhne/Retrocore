// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  What the libraries say of an image file: the library it is in, and its title there.
/// </summary>
/// <param name="File">The image's file, or null for a disk or tape that has none.</param>
/// <param name="Library">The library it is in, or null for none.</param>
/// <param name="IsFixed">Whether that library is read-only.</param>
internal sealed record ImageFacts(string? File, MediaLibrary? Library, bool IsFixed)
{
    // Listing the directories of a large disk to count its files stops here.
    private const int MostDirectories = 500;

    /// <summary>
    ///  Gets what is said of a disk or tape with no file.
    /// </summary>
    internal static ImageFacts None { get; } = new(File: null, Library: null, IsFixed: false);

    /// <summary>
    ///  Gets the title it is of, or null.
    /// </summary>
    internal JsonObject? Title { get; private init; }

    private JsonObject? Release { get; init; }

    private JsonObject? Image { get; init; }

    /// <summary>
    ///  Gets the title as its details are edited, or null when it is of none.
    /// </summary>
    internal LibraryEntry? Entry => Library is { } library && Title is { } title
        ? new(library, title, LibraryTitles.TitleKeys, LibraryTitles.Text(title, "name") ?? "")
        : null;

    /// <summary>
    ///  Gets what is known of an image whose library doesn't read.
    /// </summary>
    internal static ImageFacts Unread { get; } = None with { IsUnread = true };

    private bool IsUnread { get; init; }

    /// <summary>
    ///  Gets why its details can't be edited, or null when they can, or when it can be added to a library for them.
    /// </summary>
    internal string? Blocked => this switch
    {
        { IsUnread: true } => "Its library can't be read. The media library says why.",
        { File: null } => "Save it as an image first. Its details are kept in a library.",
        { IsFixed: true, Library: { } library } => $"{library.Name} is read-only, so its details can't be changed",
        _ => null
    };

    /// <summary>
    ///  Gets what the button that edits them does.
    /// </summary>
    internal string EditTip => Title is null ? "Add to Library…" : "Edit…";

    /// <summary>
    ///  Reads what the libraries say of an image.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <param name="originalOf">
    ///  Gives what a file is a machine's own copy of, as <see cref="MachineHome.OriginalOf"/> does.
    /// </param>
    /// <returns>What they say.</returns>
    internal static ImageFacts Of(string path, Func<string, JsonObject?> originalOf)
    {
        string file = path;
        if (originalOf(path) is { } original && LibraryTitles.Text(original, "path") is { } inside)
        {
            // A machine's own copy of an archive's image is of the title that image is.
            file = LibraryTitles.Text(original, "library") is not { } name
                ? inside
                : MediaLibraries.Named(name)?.FullPathOf(inside) ?? path;
        }

        if (ArchivedImages.LibraryImageOf(file) is { } compressed) { file = compressed; }

        // The archive can have been compressed, or unpacked, since the copy was made.
        if (!System.IO.File.Exists(file) && PackedImage.OtherForm(file) is { } other && System.IO.File.Exists(other))
        {
            file = other;
        }

        MediaLibrary? library = MediaLibraries.Of(file);
        string? at = library?.PathOf(file);
        if (library is null || at is null) { return new(file, Library: null, IsFixed: false); }
        bool isFixed = library.Zip is not null || LibraryFolders.IsReadOnly(library.Root);
        ImageFacts facts = new(file, library, isFixed);
        foreach ((JsonObject title, JsonObject release, JsonObject image) in LibraryTitles.All(new LibraryEditor(library).Read().Titles))
        {
            if (string.Equals(LibraryTitles.Text(image, "path"), at, LaunchMedia.PathComparison))
            {
                return facts with { Title = title, Release = release, Image = image };
            }
        }

        return facts;
    }

    /// <summary>
    ///  Says what an image holds, such as <c>DOS 3.3, 27 files, 49 of 560 sectors free</c>.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The words.</returns>
    internal static string HoldsOf(MediaImage image)
    {
        if (image.Volumes.Count == 0) { return image.IsRecording ? "A recording" : "No files that Retrocore reads"; }
        if (image.Volumes.Count > 1)
        {
            return $"{image.Volumes.Count} volumes: {string.Join(", ", image.Volumes.Select(each => each.FileSystem).Distinct())}";
        }

        IMediaVolume volume = image.Volumes[0];
        int files = CountOf(volume);
        string room = volume.Space is { } space ? $", {space.Free:N0} of {space.Total:N0} {space.Unit} free" : "";
        return $"{volume.FileSystemVersion}, {files:N0} {(files == 1 ? "file" : "files")}{room}";
    }

    /// <summary>
    ///  Gets what a disk says of itself: its system, whether that starts a machine and with what, and how the image is kept.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="number">
    ///  The volume's number, from 1, or null for a list of them or an image that no files read from.
    /// </param>
    /// <param name="select">Selects a file by its path.</param>
    /// <param name="rename">Asks for the volume's new name.</param>
    /// <returns>The rows.</returns>
    internal static IReadOnlyList<InfoRow> DiskRows(MediaImage image, int? number, Action<string> select, Action rename)
    {
        List<InfoRow> rows = [];
        if (number is not { } shown)
        {
            Add("Holds", HoldsOf(image));
            AddFormat(image.Readings.Count == 0 ? "" : image.Readings[0].Format);
            return rows;
        }

        IMediaVolume volume = image.Volumes[shown - 1];
        string system = volume.FileSystemVersion;
        if (volume is IStartupVolume disk) { AddStartup(disk.Startup()); }
        else { Add("System", system); }
        if (volume is IRenamableVolume && image.Key is not null && ImageEdits.CanChange(image))
        {
            rows.Add(new("Volume", volume.Name, File: null)
            {
                Act = (rename, "Change the Volume…")
            });
        }
        else if (volume.Name.Length != 0)
        {
            Add("Volume", volume.Name);
        }

        AddFormat(image.ReadingOf(shown).Format);
        return rows;

        void Add(string name, string text) => rows.Add(new(name, text, File: null));

        void AddFormat(string format) =>
            Add("Format", image.Path is { } path && PackedImage.IsPacked(path) ? $"{format}, compressed" : format);

        void AddStartup(StartupArea area)
        {
            if (area.HasSystem)
            {
                Add("System", area.IsOriginal ? $"{system}, Apple's original" : system);
                Add("Starts up", "Yes");
            }
            else
            {
                Add("System", $"None, formatted for {system}");
                Add("Starts up", area.HasCode ? "It has startup code, but not Apple's DOS" : "No");
            }

            if (area is { Runs: { } runs, File: { } file })
            {
                rows.Add(new("Runs first", runs, File: null)
                {
                    Act = (() => select(file), "Select the program")
                });
            }
            else if (area.Runs is { } missing)
            {
                Add("Runs first", $"{missing}, which isn't on this disk");
            }

            if (area.HasSystem) { Add("System space", $"{area.Used} of {area.Kept} sectors used"); }
            else if (area.Spare != 0)
            {
                Add("System space", $"Tracks 1 and 2 are kept for DOS but empty: room for {area.Spare} more sectors of files");
            }

            Add("Catalog", $"{area.CatalogUsed} of {area.Catalog} sectors used");
        }
    }

    private static int CountOf(IMediaVolume volume)
    {
        int files = 0;
        int listed = 0;
        Queue<string> directories = new([""]);
        while (directories.TryDequeue(out string? directory) && listed++ < MostDirectories)
        {
            foreach (MediaFile file in volume.List(directory))
            {
                if (file.IsDirectory) { directories.Enqueue(file.Path); }
                else { files++; }
            }
        }

        return files;
    }

    /// <summary>
    ///  Gets the rows to show, each only when there is something to say.
    /// </summary>
    /// <param name="file">The file to show, which can be a machine's own copy of <see cref="File"/>, or null.</param>
    /// <param name="holds">What it holds, or null when that isn't known.</param>
    /// <param name="isNamed">Whether the file's name shows already, so that only its folder is told.</param>
    /// <returns>The rows.</returns>
    internal IReadOnlyList<InfoRow> Rows(string? file, string? holds, bool isNamed)
    {
        List<InfoRow> rows = [];
        string? publisher = Said("publisher");
        string? developer = Said("developer");
        Add("Published", string.Join(", ", new[] { publisher ?? developer, Said("year") }.OfType<string>()));
        if (publisher is not null && developer != publisher) { Add("Developer", developer); }
        if (Release is { } release) { Add("Edition", LibraryTitles.Edition(release)); }
        Add("Needs", Said("system"));
        Add("Notes", Said("notes"));
        if (file is not null)
        {
            // A drive's root has no name of its own.
            string whole = Path.GetDirectoryName(file) ?? file;
            string folder = Path.GetFileName(whole);
            if (folder.Length == 0) { folder = whole; }
            rows.Add(isNamed ? new("Folder", folder, file) : new("File", Path.GetFileName(file), file));
        }

        Add("Holds", holds);
        return rows;

        void Add(string name, string? text)
        {
            if (!string.IsNullOrWhiteSpace(text)) { rows.Add(new(name, text, File: null)); }
        }

        // The image's own words come before its release's, and those before its title's.
        string? Said(string key) => new[] { Image, Release, Title }
            .Select(entry => entry?[key]?.ToString())
            .FirstOrDefault(text => !string.IsNullOrWhiteSpace(text));
    }
}
