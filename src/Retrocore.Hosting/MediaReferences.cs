// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  How a machine file refers to the images in its drives, and finding them again on this PC.
/// </summary>
/// <remarks>
///  <para>
///   A drive's entry refers to its image in one of three ways:
///  </para>
///  <list type="bullet">
///   <item>
///    <b>In a library</b>: <c>{ "library": "Software", "path": "Apple II/dos33.dsk", "sha256": "…" }</c>, the library's
///    name (<see cref="MediaLibrary"/>), the path inside it and the image's SHA-256. Each PC's <c>locations.json</c>
///    says where the library is. A path that no longer resolves is found again by its hash within the library, and a
///    launch that writes the machine file updates it; several images with the hash are named, and none is chosen.
///   </item>
///   <item>
///    <b>Relative</b>: to the machine's folder, as its own <c>Disks/Scratch.woz</c>, or a repository's
///    <c>../disks/build.dsk</c>.
///   </item>
///   <item>
///    <b>Absolute</b>: anything else, which is one PC's, and reported when it is not there.
///   </item>
///  </list>
///  <para>
///   An image the machine puts in a drive is referred to as its machine file's own when it is in the machine's folder,
///   as in a library when it is a file in one, relative when the machine and the image are in one git repository, and
///   by its full path otherwise.
///  </para>
/// </remarks>
internal sealed class MediaReferences
{
    private readonly IReadOnlyList<MediaLibrary> _libraries;

    /// <summary>
    ///  Initializes the references of a machine file.
    /// </summary>
    /// <param name="machineFile">The machine file's full path.</param>
    /// <param name="libraries">The libraries on this PC.</param>
    internal MediaReferences(string machineFile, IReadOnlyList<MediaLibrary> libraries)
    {
        MachineFolder = Path.GetDirectoryName(Path.GetFullPath(machineFile)) ?? "";
        _libraries = libraries;
        Repository = RepositoryOf(MachineFolder);
    }

    /// <summary>
    ///  Gets the references of a machine file, with the libraries on this PC.
    /// </summary>
    /// <param name="machineFile">The machine file's full path.</param>
    /// <param name="folders">The user's folders and variables, which say where the libraries are.</param>
    /// <param name="problems">Where to say what is wrong with the libraries.</param>
    /// <returns>The references.</returns>
    internal static MediaReferences For(string machineFile, PlaceFolders folders, List<string> problems)
    {
        RetrocorePlaces places = new(folders);
        List<MediaLibrary> found = MediaLibrary.Find(places, problems);

        // While what a pack was unpacked to is there, a machine goes on with its disks.
        IEnumerable<MediaLibrary> kept = LibraryPack.Kept(places.LocalData, found)
            .Where(library => !found.Exists(other => string.Equals(other.Name, library.Name, StringComparison.OrdinalIgnoreCase)));

        return new(machineFile, [.. found, .. kept]);
    }

    /// <summary>
    ///  Gets the machine's folder, which its relative references are to.
    /// </summary>
    internal string MachineFolder { get; }

    /// <summary>
    ///  Gets the git repository the machine is in, its top folder, or null when it is in none.
    /// </summary>
    internal string? Repository { get; }

    /// <summary>
    ///  Finds the image a drive's entry refers to, its variables already put in.
    /// </summary>
    /// <param name="entry">The drive's entry, as the machine file has it.</param>
    /// <param name="search">
    ///  Whether to look for an image no longer at its path in its library by its hash, which reads the library's images
    ///  of its kind; otherwise it is not found.
    /// </param>
    /// <returns>Where the image is, or why it cannot be found.</returns>
    internal MediumPlace Resolve(JsonObject entry, bool search = true)
    {
        if (entry["path"] is not JsonValue pathValue || !pathValue.TryGetValue(out string? path))
        {
            return MediumPlace.None;
        }

        // A path from the root of a drive, or a full path, is one PC's: it is the image's, found or not.
        if (!IsRelative(path)) { return MediumPlace.At(path); }

        string? libraryName = entry["library"] is JsonValue libraryValue && libraryValue.TryGetValue(out string? name) ? name : null;
        if (libraryName is null)
        {
            try
            {
                return MediumPlace.At(Path.GetFullPath(Path.Join(MachineFolder, Separated(path))));
            }
            catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
            {
                return MediumPlace.Missing($"{path} is not a path an image can have.");
            }
        }

        if (Library(libraryName) is not { } library)
        {
            return MediumPlace.Missing($"{path} is in the library {libraryName}, which is not on this PC: add it in locations.json.");
        }

        if (library.FullPathOf(path) is not { } full)
        {
            return MediumPlace.Missing($"{path} is not a path inside the library {library.Name}.");
        }

        if (File.Exists(full) || Directory.Exists(full))
        {
            if (library.Zip is not null) { LibraryPack.Touch(library.Root); }
            return MediumPlace.At(full);
        }

        string? sha256 = entry["sha256"] is JsonValue hashValue && hashValue.TryGetValue(out string? hash) ? hash : null;

        // One that was compressed since, or unpacked, is beside where it was.
        if (sha256 is not null
            && PackedImage.OtherForm(path) is { } beside
            && library.FullPathOf(beside) is { } other
            && string.Equals(ImageHashes.Of(other), sha256, StringComparison.OrdinalIgnoreCase))
        {
            return MediumPlace.Found(other, beside);
        }

        if (!search)
        {
            return MediumPlace.Missing($"{path} is no longer in the library {library.Name}.");
        }

        if (sha256 is null)
        {
            return MediumPlace.Missing($"{path} is no longer in the library {library.Name}, and the machine file has no hash to find it by.");
        }

        List<string> found = library.FindByHash(sha256, PackedImage.KindOf(path));
        return found.Count switch
        {
            0 => MediumPlace.Missing($"{path} is no longer in the library {library.Name}, and no image there has its hash."),
            1 when library.FullPathOf(found[0]) is { } at => MediumPlace.Found(at, found[0]),
            1 => MediumPlace.Missing(
                $"{path} is no longer in the library {library.Name}, and the image with its hash, {found[0]}, "
                    + "cannot be named by a machine file."),
            _ => MediumPlace.Missing(
                $"{path} is no longer in the library {library.Name}, and {found.Count} images there have its hash: "
                    + $"{string.Join(", ", found)}. Put the one wanted in the drive, and the machine keeps it."),
        };
    }

    /// <summary>
    ///  Gets how a machine file refers to an image the machine put in a drive.
    /// </summary>
    /// <param name="path">The image's full path, as the machine captures it.</param>
    /// <returns>The drive's entry, without its lock.</returns>
    internal JsonObject Refer(string path)
    {
        if (!Path.IsPathFullyQualified(path)) { return new() { ["path"] = path }; }
        if (MediaLibrary.Inside(MachineFolder, path) is { } own) { return new() { ["path"] = own }; }
        if (File.Exists(path))
        {
            foreach (MediaLibrary library in _libraries)
            {
                if (library.PathOf(path) is { } inside)
                {
                    JsonObject entry = new() { ["library"] = library.Name, ["path"] = inside };
                    if (ImageHashes.Of(path) is { } sha256) { entry["sha256"] = sha256; }
                    return entry;
                }
            }
        }

        // A disk of a zip that is no longer in the list, or not there, is still known by its library's name.
        // One that a machine has an unpacked copy of is named as the compressed image in the library.
        if (MediaLibraries.InArchive(path) is { Named: true } pack
            && (pack.Archive.Zip is not null || PackedImage.IsCompressed(pack.Inside)))
        {
            JsonObject entry = new() { ["library"] = pack.Archive.Name, ["path"] = pack.Inside };
            if (ImageHashes.Of(path) is { } sha256) { entry["sha256"] = sha256; }
            return entry;
        }

        return new() { ["path"] = PathTo(path) };
    }

    /// <summary>
    ///  Gets a path to a file by itself: relative in the machine's git repository, and full otherwise.
    /// </summary>
    /// <param name="path">The file's full path.</param>
    /// <returns>The path.</returns>
    internal string PathTo(string path) => Repository is not null && MediaLibrary.Inside(Repository, path) is not null
        ? Path.GetRelativePath(MachineFolder, path).Replace(Path.DirectorySeparatorChar, '/')
        : path;

    /// <summary>
    ///  Gets whether a drive's entry refers to an image in a library, whose hash the machine file keeps.
    /// </summary>
    /// <param name="entry">The drive's entry.</param>
    /// <returns>Whether it does.</returns>
    internal static bool InLibrary(JsonNode? entry) =>
        entry is JsonObject value
            && value["library"] is JsonValue library
            && library.TryGetValue(out string? _)
            && value["path"] is JsonValue path
            && path.TryGetValue(out string? text)
            && IsRelative(text);

    /// <summary>
    ///  Gets whether a path a machine file gives is relative, to the machine's folder or inside a library: one from the
    ///  root of a drive, as <c>/home/pat/a.dsk</c> on Windows, or with a Windows drive or share, as <c>C:\Disks\a.dsk</c>
    ///  on Linux, is one PC's path, though not a full one here.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>Whether it is relative.</returns>
#pragma warning disable TOUKI0033 // A rooted path is another PC's, never one relative to the machine.
    internal static bool IsRelative(string path) =>
        !Path.IsPathRooted(path)
            && !path.StartsWith('\\')
            && !(path.Length >= 2 && char.IsAsciiLetter(path[0]) && path[1] == ':');
#pragma warning restore TOUKI0033

    /// <summary>
    ///  Gets a relative path a machine file gives with this system's separator, as a file written on Windows may give
    ///  <c>\</c> between folders, which is a character of a name on Linux and macOS: a machine file cannot name a file
    ///  whose name has one.
    /// </summary>
    /// <param name="path">The relative path.</param>
    /// <returns>The path.</returns>
    internal static string Separated(string path) => path.Replace('\\', '/').Replace('/', Path.DirectorySeparatorChar);

    // A library by its name, which compares without case.
    private MediaLibrary? Library(string name) =>
        _libraries.FirstOrDefault(library => string.Equals(library.Name, name, StringComparison.OrdinalIgnoreCase));

    /// <summary>
    ///  Gets the git repository a folder is in: the nearest folder holding <c>.git</c>, a folder or, for a worktree or
    ///  submodule, a file.
    /// </summary>
    /// <param name="folder">The folder, a full path.</param>
    /// <returns>The repository's top folder, or null when the folder is in none.</returns>
    internal static string? RepositoryOf(string folder)
    {
        for (DirectoryInfo? at = new(folder); at is not null; at = at.Parent)
        {
            string git = Path.Join(at.FullName, ".git");
            if (Directory.Exists(git) || File.Exists(git)) { return at.FullName; }
        }

        return null;
    }
}
