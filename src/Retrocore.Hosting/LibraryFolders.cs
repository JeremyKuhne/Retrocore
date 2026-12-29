// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Adds folders of images, and .zip files of one, to the libraries on this PC and takes them off, as a host's settings do: those in
///  <c>locations.json</c>, and what each folder's <c>library.retrocore</c> says it is.
/// </summary>
internal static class LibraryFolders
{
    /// <summary>
    ///  Gets whether a folder already says whether it is an archive or shared: it has a <c>library.retrocore</c>. A .zip
    ///  file is always an archive.
    /// </summary>
    /// <param name="folder">The folder's full path, or a .zip file's.</param>
    /// <returns>True when it has one, as a pack someone made does.</returns>
    internal static bool IsLibrary(string folder) => LibraryPack.IsPack(folder) || File.Exists(Path.Join(folder, MediaLibrary.FileName));

    /// <summary>
    ///  Lists a folder or a .zip file as a library. One with no <c>library.retrocore</c> gets one, named for the folder, with a number
    ///  when another library has that name; one that has its own is left as it is. A zip is never changed.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="folder">The folder or the .zip file.</param>
    /// <param name="archive">Whether a folder that is not a library yet becomes an archive.</param>
    /// <param name="compress">Whether such an archive stores its images compressed.</param>
    /// <returns>The library.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The folder is a library already, its own <c>library.retrocore</c> gives a name another library has, or it has none
    ///  and is in a read-only library, into which nothing is written.
    /// </exception>
    /// <exception cref="InvalidDataException"><c>locations.json</c> or the zip cannot be understood.</exception>
    /// <exception cref="IOException">The folder or zip is not there, or a file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read or written.</exception>
    internal static MediaLibrary Add(RetrocorePlaces places, string folder, bool archive, bool compress = false)
    {
        string root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder));
        bool pack = LibraryPack.IsPack(root);
        if (pack && !File.Exists(root)) { throw new FileNotFoundException($"{root} is not there."); }
        if (!pack && !Directory.Exists(root)) { throw new DirectoryNotFoundException($"{root} is not there."); }
        Locations locations = Locations.Load(places.LocationsFile);
        List<MediaLibrary> known = MediaLibrary.Find(places, []);
        if (known.FirstOrDefault(library => IsAt(library.Place, root)) is { } same)
        {
            throw new InvalidOperationException($"{root} is already the library {same.Name}.");
        }

        if (!IsLibrary(root))
        {
            RefuseReadOnly(root);
            string folderName = FolderName(root);
            string name = folderName;
            for (int number = 2; Has(name) is not null; number++) { name = $"{folderName} {number}"; }
            LibraryFile file = new(name) { Archive = archive, Compress = archive && compress };
            file.Save(Path.Join(root, MediaLibrary.FileName));
        }

        List<string> problems = [];
        if (pack) { LibraryPack.TryAgain(root); }
        MediaLibrary added = pack
            ? MediaLibrary.ReadZip(root, places.LocalData, problems, wait: true) ?? throw new InvalidDataException(string.Join(" ", problems))
            : MediaLibrary.Read(root, FolderName(root), IsReadOnly(root), []);

        if (pack && added.Id is not null && known.FirstOrDefault(library => library.Zip is null && library.Id == added.Id) is { } folderOfIt)
        {
            throw new InvalidOperationException($"{folderOfIt.Root} is the same library, {folderOfIt.Name}, in a folder, which is used instead.");
        }

        if (Has(added.Name) is { } other)
        {
            throw new InvalidOperationException(
                $"{other.Place} is already a library named {added.Name}. Change the name in one's {MediaLibrary.FileName} first.");
        }

        // Read again, as unpacking a zip can take a while.
        locations = Locations.Load(places.LocationsFile);
        if (!locations.Libraries.Exists(library => IsAt(library.Path, root)))
        {
            locations.Libraries.Add(new LibraryLocation(root));
            locations.Save(places.LocationsFile);
        }

        LibraryPack.Sweep(places.LocalData, locations);

        MediaLibraries.LookAgain();
        return added;

        MediaLibrary? Has(string name) =>
            known.FirstOrDefault(library => string.Equals(library.Name, name, StringComparison.OrdinalIgnoreCase));
    }

    /// <summary>
    ///  Takes a folder or a .zip file off the libraries. It and everything in it stay where they are. What a zip was
    ///  unpacked to goes a week later, as a machine can still have a disk of it.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="folder">The folder or the zip.</param>
    /// <exception cref="InvalidDataException"><c>locations.json</c> cannot be understood.</exception>
    /// <exception cref="IOException"><c>locations.json</c> cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException"><c>locations.json</c> cannot be read or written.</exception>
    internal static void Remove(RetrocorePlaces places, string folder)
    {
        Locations locations = Locations.Load(places.LocationsFile);
        if (locations.Libraries.RemoveAll(library => IsAt(library.Path, folder)) == 0) { return; }
        locations.Save(places.LocationsFile);
        if (LibraryPack.IsPack(folder)) { LibraryPack.Unlisted(Path.GetFullPath(folder), places.LocalData); }
        LibraryPack.Sweep(places.LocalData, locations);
        MediaLibraries.LookAgain();
    }

    /// <summary>
    ///  Extracts a library that is a .zip file to a folder, which takes its place in the list and can be edited. It is
    ///  still an archive, so machines go on with the copies they saved. The zip stays as it is.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="library">The library.</param>
    /// <param name="folder">The folder, which is made, or is there and empty.</param>
    /// <returns>The library in the folder.</returns>
    /// <exception cref="ArgumentException">The library is a folder already.</exception>
    /// <exception cref="InvalidOperationException">
    ///  The folder is in a read-only library, or another library has the library's name.
    /// </exception>
    /// <exception cref="InvalidDataException">The zip or <c>locations.json</c> cannot be understood.</exception>
    /// <exception cref="IOException">The folder has files in it, or a file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read or written.</exception>
    internal static MediaLibrary Extract(RetrocorePlaces places, MediaLibrary library, string folder)
    {
        if (library.Zip is not { } zip)
        {
            throw new ArgumentException($"{library.Name} is a folder already, {library.Root}.");
        }

        string root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder));
        RefuseReadOnly(root);
        if (File.Exists(root) || (Directory.Exists(root) && Directory.EnumerateFileSystemEntries(root).Any()))
        {
            throw new IOException($"{root} is there already, with files in it.");
        }

        if (MediaLibrary.Find(places, []).FirstOrDefault(other => string.Equals(other.Name, library.Name, StringComparison.OrdinalIgnoreCase)
            && !IsAt(other.Place, zip)) is { } same)
        {
            throw new InvalidOperationException($"{same.Place} is already a library named {same.Name}.");
        }

        Directory.CreateDirectory(Path.GetDirectoryName(root) ?? root);
        string making = $"{root}.{Guid.NewGuid():N}";
        LibraryPack.Unpack(zip, making);
        try
        {
            // It keeps the name that machines know it by, though its folder has another.
            string path = Path.Join(making, MediaLibrary.FileName);
            LibraryFile? file = LibraryFile.Load(path);
            if (file is not { Name: not null, Archive: true })
            {
                file ??= new();
                file.Name ??= library.Name;
                file.Archive = true;
                file.Save(path);
            }

            if (Directory.Exists(root)) { Directory.Delete(root); }
            Directory.Move(making, root);
        }
        catch
        {
            Directory.Delete(making, recursive: true);
            throw;
        }

        Locations locations = Locations.Load(places.LocationsFile);
        int at = locations.Libraries.FindIndex(listed => IsAt(listed.Path, zip));
        if (at < 0) { locations.Libraries.Add(new(root)); } else { locations.Libraries[at] = new(root); }
        locations.Save(places.LocationsFile);
        LibraryPack.Unlisted(zip, places.LocalData);
        MediaLibraries.LookAgain();
        return MediaLibrary.Read(root, library.Name, readOnly: false, []);
    }

    /// <summary>
    ///  Reads the .zip file that is to take another's place as a newer version of its library.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="library">The library, a .zip file.</param>
    /// <param name="zip">The other .zip file.</param>
    /// <returns>The library in it.</returns>
    /// <exception cref="ArgumentException">
    ///  The library is a folder, or the zip is the one that it is, or is of another library.
    /// </exception>
    /// <exception cref="InvalidOperationException">Another library has the name that it has in the zip.</exception>
    /// <exception cref="InvalidDataException">The zip cannot be used.</exception>
    /// <exception cref="FileNotFoundException">The zip is not there.</exception>
    internal static MediaLibrary NewerVersion(RetrocorePlaces places, MediaLibrary library, string zip)
    {
        string full = Path.GetFullPath(zip);
        if (library.Zip is null)
        {
            throw new ArgumentException($"{library.Name} is a folder, {library.Root}, which can have changes of yours. Only a .zip file is replaced.");
        }

        if (!File.Exists(full)) { throw new FileNotFoundException($"{full} is not there."); }
        if (IsAt(library.Zip, full)) { throw new ArgumentException($"{full} is what {library.Name} is now."); }
        List<string> problems = [];
        LibraryPack.TryAgain(full);
        MediaLibrary? read = LibraryPack.IsPack(full) ? MediaLibrary.ReadZip(full, places.LocalData, problems, wait: true) : null;

        // One that was unpacked before and is damaged now gives what it held then, with a problem.
        if (read is not { } newer || problems.Count != 0)
        {
            throw new InvalidDataException(problems.Count == 0 ? $"{full} is not a .zip file." : string.Join(" ", problems));
        }

        if (newer.Id is null || newer.Id != library.Id)
        {
            throw new ArgumentException($"{full} is another library, {newer.Name}, and not a version of {library.Name}. Add it as a library of its own.");
        }

        if (MediaLibrary.Find(places, []).FirstOrDefault(other => string.Equals(other.Name, newer.Name, StringComparison.OrdinalIgnoreCase)
            && !IsAt(other.Place, library.Zip)
            && !IsAt(other.Place, full)) is { } same)
        {
            throw new InvalidOperationException($"{same.Place} is already a library named {same.Name}.");
        }

        return newer;
    }

    /// <summary>
    ///  Lists a .zip file in the place of another, as a newer version of its library. Both files stay.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="library">The library.</param>
    /// <param name="zip">The other .zip file.</param>
    /// <returns>The library as it is now.</returns>
    /// <exception cref="ArgumentException">
    ///  The library is not a .zip file in the list, or the zip is no other version of it (<see cref="NewerVersion"/>).
    /// </exception>
    /// <exception cref="InvalidOperationException">Another library has the name that it has in the zip.</exception>
    /// <exception cref="InvalidDataException">The zip or <c>locations.json</c> cannot be understood.</exception>
    /// <exception cref="IOException">
    ///  The zip is not there, or <c>locations.json</c> cannot be read or written.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException"><c>locations.json</c> cannot be read or written.</exception>
    internal static MediaLibrary Replace(RetrocorePlaces places, MediaLibrary library, string zip)
    {
        MediaLibrary newer = NewerVersion(places, library, zip);
        Locations locations = Locations.Load(places.LocationsFile);
        locations.Libraries.RemoveAll(listed => IsAt(listed.Path, newer.Place));
        int at = locations.Libraries.FindIndex(listed => IsAt(listed.Path, library.Place));
        if (at < 0) { throw new ArgumentException($"{library.Place} is not in the list of libraries."); }
        locations.Libraries[at] = new(newer.Place);
        locations.Save(places.LocationsFile);
        LibraryPack.Unlisted(library.Place, places.LocalData);
        MediaLibraries.LookAgain();
        return newer;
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
    ///  It is read-only or in a library that is, or its <c>library.retrocore</c> is of a newer format; or it is to be shared
    ///  and stores its images compressed.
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
        if (!archive && file.Compress)
        {
            throw new InvalidOperationException(
                $"{library.Name} stores its images compressed, which machines can't write. Unpack them first, with 'retrocore library compress --undo'.");
        }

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

    /// <summary>
    ///  Gets whether two paths are of one library.
    /// </summary>
    /// <param name="path">A path, as <c>locations.json</c> gives it.</param>
    /// <param name="folder">Another.</param>
    /// <returns>True when they are.</returns>
    internal static bool IsAt(string path, string folder)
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
