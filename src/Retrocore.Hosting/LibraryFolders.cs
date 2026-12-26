// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Adds folders of images to the libraries on this PC and takes them off, as a host's settings do: the folders in
///  <c>locations.json</c>, and what each folder's <c>library.retrocore</c> says it is.
/// </summary>
internal static class LibraryFolders
{
    /// <summary>
    ///  Gets whether a folder already says whether it is an archive or shared: it has a <c>library.retrocore</c>.
    /// </summary>
    /// <param name="folder">The folder's full path.</param>
    /// <returns>True when it has one, as a pack someone made does.</returns>
    internal static bool IsLibrary(string folder) => File.Exists(Path.Join(folder, MediaLibrary.FileName));

    /// <summary>
    ///  Lists a folder as a library. One with no <c>library.retrocore</c> gets one, named for the folder, with a number
    ///  when another library has that name; one that has its own is left as it is.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="folder">The folder.</param>
    /// <param name="archive">Whether a folder that is not a library yet becomes an archive.</param>
    /// <returns>The library.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The folder is a library already, its own <c>library.retrocore</c> gives a name another library has, or it has none
    ///  and is in a read-only library, into which nothing is written.
    /// </exception>
    /// <exception cref="InvalidDataException"><c>locations.json</c> cannot be understood.</exception>
    /// <exception cref="IOException">The folder is not there, or a file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read or written.</exception>
    internal static MediaLibrary Add(RetrocorePlaces places, string folder, bool archive)
    {
        string root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder));
        if (!Directory.Exists(root)) { throw new DirectoryNotFoundException($"{root} is not there."); }
        Locations locations = Locations.Load(places.LocationsFile);
        List<MediaLibrary> known = MediaLibrary.Find(places, []);
        if (known.FirstOrDefault(library => IsAt(library.Root, root)) is { } same)
        {
            throw new InvalidOperationException($"{root} is already the library {same.Name}.");
        }

        if (!IsLibrary(root))
        {
            RefuseReadOnly(root);
            string folderName = FolderName(root);
            string name = folderName;
            for (int number = 2; Has(name) is not null; number++) { name = $"{folderName} {number}"; }
            new LibraryFile(name) { Archive = archive }.Save(Path.Join(root, MediaLibrary.FileName));
        }

        MediaLibrary added = MediaLibrary.Read(root, FolderName(root), IsReadOnly(root), []);
        if (Has(added.Name) is { } other)
        {
            throw new InvalidOperationException(
                $"{other.Root} is already a library named {added.Name}. Change the name in one's {MediaLibrary.FileName} first.");
        }

        if (!locations.Libraries.Exists(library => IsAt(library.Path, root)))
        {
            locations.Libraries.Add(new LibraryLocation(root));
            locations.Save(places.LocationsFile);
        }

        MediaLibraries.LookAgain();
        return added;

        MediaLibrary? Has(string name) =>
            known.FirstOrDefault(library => string.Equals(library.Name, name, StringComparison.OrdinalIgnoreCase));
    }

    /// <summary>
    ///  Takes a folder off the libraries. The folder and everything in it stay where they are.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="folder">The folder.</param>
    /// <exception cref="InvalidDataException"><c>locations.json</c> cannot be understood.</exception>
    /// <exception cref="IOException"><c>locations.json</c> cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException"><c>locations.json</c> cannot be read or written.</exception>
    internal static void Remove(RetrocorePlaces places, string folder)
    {
        Locations locations = Locations.Load(places.LocationsFile);
        if (locations.Libraries.RemoveAll(library => IsAt(library.Path, folder)) == 0) { return; }
        locations.Save(places.LocationsFile);
        MediaLibraries.LookAgain();
    }

    /// <summary>
    ///  Gets whether <c>locations.json</c> lists a folder, so that it can be taken off, as a data folder's
    ///  <c>Software</c> cannot.
    /// </summary>
    /// <param name="locations">The locations.</param>
    /// <param name="folder">The folder.</param>
    /// <returns>True when it does.</returns>
    internal static bool IsListed(Locations locations, string folder) =>
        locations.Libraries.Exists(library => IsAt(library.Path, folder));

    /// <summary>
    ///  Makes a library an archive, whose images machines save copies of, or shared, whose images they write in place.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="archive">Whether it is an archive.</param>
    /// <exception cref="InvalidDataException">Its <c>library.retrocore</c> cannot be understood.</exception>
    /// <exception cref="InvalidOperationException">
    ///  It is read-only or in a library that is, or its <c>library.retrocore</c> is of a newer format.
    /// </exception>
    /// <exception cref="IOException">Its <c>library.retrocore</c> cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">
    ///  Its <c>library.retrocore</c> cannot be read or written.
    /// </exception>
    internal static void SetArchive(MediaLibrary library, bool archive)
    {
        RefuseReadOnly(library.Root);
        string path = Path.Join(library.Root, MediaLibrary.FileName);
        using FileStream _ = ImageWriter.Lock(MediaLibraries.RealPath(path) ?? path);
        LibraryFile file = LibraryFile.Load(path) ?? new(library.Name);
        file.Archive = archive;
        file.Save(path);
        MediaLibraries.LookAgain();
    }

    /// <summary>
    ///  Gets whether a library's <c>library.retrocore</c> may not be written, as the library is read-only or in one that
    ///  is.
    /// </summary>
    /// <param name="folder">The library's folder.</param>
    /// <returns>True when nothing is written into it.</returns>
    internal static bool IsReadOnly(string folder) =>
        MediaLibraries.WritesIntoReadOnly(Path.Join(folder, MediaLibrary.FileName));

    /// <summary>
    ///  Refuses to write into a library that is read-only or in one that is.
    /// </summary>
    /// <param name="folder">The library's folder.</param>
    /// <exception cref="InvalidOperationException">It is.</exception>
    internal static void RefuseReadOnly(string folder)
    {
        if (IsReadOnly(folder))
        {
            throw new InvalidOperationException($"{folder} is in a read-only library, into which nothing is written.");
        }
    }

    // A folder's name, or the whole path of a drive's root, which has none, as the libraries name one.
    private static string FolderName(string root) => Path.GetFileName(root) is { Length: > 0 } name ? name : root;

    private static bool IsAt(string path, string folder)
    {
        try
        {
            return string.Equals(
                Path.TrimEndingDirectorySeparator(Path.GetFullPath(path)),
                Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder)),
                LaunchMedia.PathComparison);
        }
        catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
        {
            return false;
        }
    }
}
