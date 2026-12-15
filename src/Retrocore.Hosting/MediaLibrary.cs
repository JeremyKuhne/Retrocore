// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Enumeration;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A library of disk and tape images: a folder, organized however its owner likes, which a machine file's media refer
///  to by the library's name and the path inside it, so the machine works on a PC whose library is somewhere else.
/// </summary>
/// <remarks>
///  <para>
///   Each data folder's <c>Software</c> is one, and so is each folder <c>locations.json</c>'s <c>libraries</c> names.
///   A library is named by its <c>library.retrocore</c>'s <c>name</c>; without one, the default data folder's is
///   <c>Software</c>, another data folder's is named for that data folder, and any other for its own folder, or by its
///   full path for a drive's root. Names
///   compare without case, and two libraries of one name are reported, the second not used until one is renamed.
///  </para>
///  <para>
///   Only the name and id are read here: indexing a library, its metadata, read-only and locked libraries in the default
///   lock and inserting from a library come with libraries of their own.
///  </para>
/// </remarks>
/// <param name="Name">The library's name, which machine files refer to it by.</param>
/// <param name="Id">Its <c>library.retrocore</c>'s id, or null.</param>
/// <param name="Root">Its folder, a full path.</param>
/// <param name="ReadOnly">Whether <c>locations.json</c> marks it read-only.</param>
internal sealed record MediaLibrary(string Name, string? Id, string Root, bool ReadOnly = false)
{
    /// <summary>
    ///  The file at a library's root that names it.
    /// </summary>
    internal const string FileName = "library.retrocore";

    /// <summary>
    ///  The folder of a data folder that is its library.
    /// </summary>
    internal const string DataFolderLibrary = "Software";

    // Files whose bytes are in the cloud only, as OneDrive's files-on-demand keeps them, which reading would download:
    // FILE_ATTRIBUTE_RECALL_ON_OPEN and FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS, with Offline.
    private const FileAttributes InTheCloud = FileAttributes.Offline | (FileAttributes)0x40000 | (FileAttributes)0x400000;

    /// <summary>
    ///  Finds the libraries on this PC: each data folder's <c>Software</c> that is there, the default data folder's
    ///  first, then those <c>locations.json</c> names.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="problems">
    ///  Where to say what is wrong: a <c>locations.json</c> or <c>library.retrocore</c> that cannot be read, or two
    ///  libraries of one name.
    /// </param>
    /// <returns>The libraries, each name once.</returns>
    internal static List<MediaLibrary> Find(RetrocorePlaces places, List<string> problems)
    {
        Locations locations;
        try
        {
            locations = Locations.Load(places.LocationsFile);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            problems.Add($"locations.json cannot be read, so only the default data folder's library is found: {exception.Message}");
            locations = new Locations();
        }

        List<(string Root, string Name, bool ReadOnly)> candidates = [];
        string defaultFolder = FullPath(places.DefaultDataFolder(locations)) ?? "";
        if (defaultFolder.Length != 0)
        {
            candidates.Add((Path.Join(defaultFolder, DataFolderLibrary), DataFolderLibrary, false));
        }

        foreach (DataFolderLocation folder in locations.DataFolders)
        {
            if (FullPath(folder.Path) is not { } full) { continue; }
            string name = Path.GetFileName(Path.TrimEndingDirectorySeparator(full));
            candidates.Add((Path.Join(full, DataFolderLibrary), name.Length == 0 ? full : name, false));
        }

        foreach (LibraryLocation library in locations.Libraries)
        {
            if (FullPath(library.Path) is not { } full) { continue; }
            string name = Path.GetFileName(Path.TrimEndingDirectorySeparator(full));
            candidates.Add((full, name.Length == 0 ? full : name, library.ReadOnly));
        }

        List<MediaLibrary> found = [];
        foreach ((string root, string fallback, bool readOnly) in candidates)
        {
            if (found.Any(library => Same(library.Root, root)) || !Directory.Exists(root)) { continue; }
            MediaLibrary library = Read(root, fallback, readOnly, problems);
            MediaLibrary? first = found.FirstOrDefault(other => string.Equals(other.Name, library.Name, StringComparison.OrdinalIgnoreCase));
            if (first is not null)
            {
                problems.Add($"Two libraries are named {library.Name}: {first.Root} and {library.Root}. "
                    + $"Machines refer to a library by its name, so {library.Root} is not used until one is renamed.");

                continue;
            }

            found.Add(library);
        }

        return found;
    }

    /// <summary>
    ///  Reads a library's name and id from its <c>library.retrocore</c>, keeping the name given when it has none.
    /// </summary>
    /// <param name="root">The library's folder.</param>
    /// <param name="name">Its name when its file gives none.</param>
    /// <param name="readOnly">Whether it is read-only.</param>
    /// <param name="problems">Where to say a file that cannot be read.</param>
    /// <returns>The library.</returns>
    internal static MediaLibrary Read(string root, string name, bool readOnly, List<string> problems)
    {
        string file = Path.Join(root, FileName);
        if (!File.Exists(file)) { return new(name, Id: null, root, readOnly); }
        try
        {
            JsonDocumentOptions strict = new() { AllowDuplicateProperties = false };
            JsonObject read = JsonNode.Parse(File.ReadAllText(file), documentOptions: strict) as JsonObject
                ?? throw new JsonException("It is not a JSON object.");

            string? given = read["name"] is JsonValue value && value.TryGetValue(out string? text) && !string.IsNullOrWhiteSpace(text)
                ? text.Trim()
                : null;

            string? id = read["id"] is JsonValue idValue && idValue.TryGetValue(out string? idText) ? idText : null;
            return new(given ?? name, id, root, readOnly);
        }
        catch (Exception exception) when (exception is JsonException or IOException or UnauthorizedAccessException)
        {
            problems.Add($"{file} cannot be read, so the library is named {name}: {exception.Message}");
            return new(name, Id: null, root, readOnly);
        }
    }

    /// <summary>
    ///  Gets an image's path inside the library, as a machine file refers to it: relative to its folder, with
    ///  <c>/</c> between folders.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>Its path inside the library, or null when it is not in the library.</returns>
    internal string? PathOf(string path) => Inside(Root, path);

    /// <summary>
    ///  Gets the full path of an image a machine file names in the library.
    /// </summary>
    /// <param name="inside">The path inside the library, with <c>/</c> or <c>\</c> between folders.</param>
    /// <returns>The full path, or null when the path is not one inside the library.</returns>
    internal string? FullPathOf(string inside)
    {
        if (inside.Length == 0 || !MediaReferences.IsRelative(inside)) { return null; }
        try
        {
            string full = Path.GetFullPath(Path.Join(Root, MediaReferences.Separated(inside)));
            return Inside(Root, full) is null ? null : full;
        }
        catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Finds the library's images with a SHA-256, as an image moved within the library is found again. Only images
    ///  named with the same extension are read, and none whose bytes are in the cloud only, so finding one does not
    ///  download the library.
    /// </summary>
    /// <param name="sha256">The image's SHA-256, in hexadecimal.</param>
    /// <param name="extension">The extension the image had, such as <c>.woz</c>.</param>
    /// <returns>Each image found, by its path inside the library, in order.</returns>
    internal List<string> FindByHash(string sha256, string extension)
    {
        List<string> found = [];
        try
        {
            // Not past a link or junction, which can loop; OneDrive's folders are reparse points too, with no target.
            FileSystemEnumerable<string> files = new(
                Root,
                (ref FileSystemEntry entry) => entry.ToFullPath(),
                new EnumerationOptions
                {
                    RecurseSubdirectories = true,
                    IgnoreInaccessible = true,

                    // A link of a kind .NET does not report as one, which is followed, is followed no deeper than this.
                    MaxRecursionDepth = 32,
                    AttributesToSkip = FileAttributes.Hidden | FileAttributes.System | InTheCloud,
                })
            {
                ShouldIncludePredicate = (ref FileSystemEntry entry) => !entry.IsDirectory,
                ShouldRecursePredicate = (ref FileSystemEntry entry) =>
                    (entry.Attributes & FileAttributes.ReparsePoint) == 0 || !IsLink(entry.ToFullPath()),
            };

            foreach (string file in files)
            {
                bool kind = string.Equals(Path.GetExtension(file), extension, StringComparison.OrdinalIgnoreCase);
                if (kind && string.Equals(ImageHashes.Of(file), sha256, StringComparison.OrdinalIgnoreCase) && PathOf(file) is { } inside)
                {
                    found.Add(inside);
                }
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // A library that cannot be searched now finds nothing more.
        }

        found.Sort(StringComparer.Ordinal);
        return found;
    }

    // Whether a folder is a link or junction to another, which a search does not follow; one that cannot be read as one
    // is taken as one.
    private static bool IsLink(string folder)
    {
        try
        {
            return new DirectoryInfo(folder).LinkTarget is not null;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return true;
        }
    }

    /// <summary>
    ///  Gets a path relative to a folder it is inside, with <c>/</c> between folders.
    /// </summary>
    /// <param name="folder">The folder, a full path.</param>
    /// <param name="path">The path, a full path.</param>
    /// <returns>The relative path, or null when the path is not inside the folder.</returns>
    internal static string? Inside(string folder, string path)
    {
        // A drive's root, as E:\ or /, ends in its separator already.
        string root = Path.EndsInDirectorySeparator(folder) ? folder : folder + Path.DirectorySeparatorChar;
        string normalized = path.Replace(Path.AltDirectorySeparatorChar, Path.DirectorySeparatorChar);
        string normalizedRoot = root.Replace(Path.AltDirectorySeparatorChar, Path.DirectorySeparatorChar);
        if (normalized.Length <= normalizedRoot.Length || !normalized.StartsWith(normalizedRoot, LaunchMedia.PathComparison))
        {
            return null;
        }

        return normalized[normalizedRoot.Length..].Replace(Path.DirectorySeparatorChar, '/');
    }

    // Whether two full paths name one folder, as the system compares names.
    private static bool Same(string one, string other) => string.Equals(
        Path.TrimEndingDirectorySeparator(one),
        Path.TrimEndingDirectorySeparator(other),
        LaunchMedia.PathComparison);

    // A folder's full path, or null for one no folder can have.
    private static string? FullPath(string path)
    {
        try
        {
            return Path.GetFullPath(path);
        }
        catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
        {
            return null;
        }
    }
}
