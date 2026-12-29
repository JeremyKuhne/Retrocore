// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;

namespace Retrocore.Hosting;

/// <summary>
///  A library that is a .zip of its folder, as someone sends one, used without extracting it first.
/// </summary>
/// <remarks>
///  <para>
///   The zip stays where it is and is never changed. What it holds is unpacked once to a folder in local data,
///   <c>Packs\</c>, into which nothing else is written (<see cref="MediaLibraries"/>), and that folder is the library's.
///   It is unpacked again when the zip's length or time changed. What the zip held before is used until that is done, and
///   while the zip cannot be used.
///  </para>
///  <para>
///   The folder stays for a week once the zip is on no list, as a machine can still have a disk from it
///   (<see cref="Kept"/>).
///  </para>
///  <para>
///   A zip can be from a stranger, so each name in it must be one inside the folder, no file may be longer than the zip
///   says, and all of them must fit on the disk with room to spare. Only the files' contents are used: a link in it
///   becomes a file with the link's text.
///  </para>
/// </remarks>
internal static class LibraryPack
{
    /// <summary>
    ///  The folder of local data that the zips are unpacked to.
    /// </summary>
    internal const string Folder = "Packs";

    private const string Stamped = ".stamp";

    // More files than any library has, so that a hostile zip can't fill the disk with empty ones.
    private const int MostFiles = 100_000;

    // What is left free on the disk.
    private const long Spare = 1024L * 1024 * 1024;

    // How long a zip that could not be read is not tried again while it stays as it is. A damaged one is not at all.
    private static readonly TimeSpan s_again = TimeSpan.FromMinutes(5);

    // How long a zip that changed is waited for, before what it held is used meanwhile.
    private static readonly TimeSpan s_wait = TimeSpan.FromSeconds(2);

    // How long another host's unpacking is waited for.
    private static readonly TimeSpan s_others = TimeSpan.FromMinutes(10);

    // How long what a zip on no list was unpacked to stays.
    private static readonly TimeSpan s_stays = TimeSpan.FromDays(7);

    private static readonly Lock s_unpacking = new();
    private static readonly Dictionary<string, (string Stamp, DateTime Until, string Problem)> s_failed = [with(LibraryFile.PathComparer)];
    private static readonly Dictionary<string, Task<string?>> s_running = [with(LibraryFile.PathComparer)];

    // Names of devices, which Windows does not allow for a file, whatever its extension.
    private static readonly HashSet<string> s_devices =
    [
        with(StringComparer.OrdinalIgnoreCase), "CON", "PRN", "AUX", "NUL",
        .. Enumerable.Range(1, 9).SelectMany(number => (string[])[$"COM{number}", $"LPT{number}"])
    ];

    /// <summary>
    ///  Gets whether a library's path is a .zip file rather than a folder.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>True when it is, there or not.</returns>
    internal static bool IsPack(string path) =>
        string.Equals(Path.GetExtension(path), ".zip", StringComparison.OrdinalIgnoreCase) && !Directory.Exists(path);

    /// <summary>
    ///  Gets the folder a zip is unpacked to.
    /// </summary>
    /// <param name="zip">The zip's full path.</param>
    /// <param name="localData">Local data's folder.</param>
    /// <returns>The folder, there or not.</returns>
    internal static string FolderOf(string zip, string localData)
    {
        string normalized = LaunchMedia.PathComparison == StringComparison.OrdinalIgnoreCase ? zip.ToUpperInvariant() : zip;
        string key = Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(normalized)))[..12];
        string name = Safe(Path.GetFileNameWithoutExtension(zip));
        return Path.Join(localData, Folder, $"{name[..Math.Min(name.Length, 60)]}-{key}");
    }

    /// <summary>
    ///  Unpacks a zip to its folder in local data, unless what is there is the zip's as it is now.
    /// </summary>
    /// <param name="zip">The zip's full path.</param>
    /// <param name="localData">Local data's folder.</param>
    /// <param name="problems">Where to say why it could not be unpacked.</param>
    /// <param name="wait">
    ///  Whether to wait until it is unpacked. Otherwise one that takes long goes on, while the folder has what the zip held
    ///  before.
    /// </param>
    /// <returns>
    ///  The folder: with what the zip held before when it cannot be unpacked now, or null when there is nothing.
    /// </returns>
    internal static string? Unpacked(string zip, string localData, List<string> problems, bool wait = false)
    {
        string folder = FolderOf(zip, localData);
        Task<string?>? running;
        bool started = false;
        lock (s_unpacking)
        {
            if (ImageHashes.Stamp(zip) is not { } now) { return null; }
            string stamp = $"{now.Length}:{now.Written.Ticks}";
            if (IsCurrent(folder, stamp))
            {
                Touch(folder);
                return folder;
            }

            if (s_failed.TryGetValue(zip, out (string Stamp, DateTime Until, string Problem) failed)
                && failed.Stamp == stamp
                && DateTime.UtcNow < failed.Until)
            {
                problems.Add(failed.Problem);
                return Directory.Exists(folder) ? folder : null;
            }

            if (!s_running.TryGetValue(zip, out running))
            {
                started = true;
                s_running[zip] = running = Task.Run(() => Refresh(zip, folder, stamp));
            }
        }

        // The callers hold the libraries' lock, which drives and windows wait for.
        if (!wait && !running.Wait(started ? s_wait : TimeSpan.Zero))
        {
            bool before = Directory.Exists(folder);
            problems.Add($"{zip} is being unpacked. {(before ? "What it held before is used" : "Its library is not there")} until then.");
            return before ? folder : null;
        }

        if (running.GetAwaiter().GetResult() is { } problem) { problems.Add(problem); }
        return Directory.Exists(folder) ? folder : null;
    }

    /// <summary>
    ///  Unpacks the listed zips that changed, and waits for them, as a command that ends soon has to.
    /// </summary>
    /// <param name="places">The user's places.</param>
    internal static void Wait(RetrocorePlaces places)
    {
        try
        {
            Locations locations = Locations.Load(places.LocationsFile);
            Sweep(places.LocalData, locations);
            foreach (LibraryLocation library in locations.Libraries.Where(library => IsPack(library.Path)))
            {
                Unpacked(Path.GetFullPath(library.Path), places.LocalData, [], wait: true);
            }
        }
        catch (Exception exception) when (exception is InvalidDataException
            or IOException
            or UnauthorizedAccessException
            or ArgumentException
            or NotSupportedException)
        {
            // Finding the libraries says why.
        }
    }

    /// <summary>
    ///  Has a zip that could not be unpacked tried again.
    /// </summary>
    /// <param name="zip">The zip's full path.</param>
    internal static void TryAgain(string zip)
    {
        lock (s_unpacking) { s_failed.Remove(zip); }
    }

    /// <summary>
    ///  Gets the libraries that zips were unpacked to and that are on no list now, or whose zip is not there, which a
    ///  machine can still have a disk of.
    /// </summary>
    /// <param name="localData">Local data's folder.</param>
    /// <param name="listed">The libraries found.</param>
    /// <returns>The libraries, each an archive.</returns>
    internal static List<MediaLibrary> Kept(string localData, IReadOnlyList<MediaLibrary> listed) =>
    [
        .. Folders(localData)
            .Where(folder => listed.All(library => !LibraryFile.PathComparer.Equals(library.Root, folder)))
            .Select(folder => (Folder: folder, Zip: ZipOf(folder)))
            .Where(folder => folder.Zip is not null)
            .Select(folder => MediaLibrary.Read(folder.Folder, Path.GetFileNameWithoutExtension(folder.Zip) ?? "", readOnly: true, []) with
            {
                Archive = true, Zip = folder.Zip
            })
    ];

    /// <summary>
    ///  Deletes what zips that are on no list were unpacked to, a week after they were last used. The zips stay.
    /// </summary>
    /// <param name="localData">Local data's folder.</param>
    /// <param name="locations">The list.</param>
    internal static void Sweep(string localData, Locations locations)
    {
        foreach (string folder in Folders(localData))
        {
            try
            {
                // By the folder's name too, as it is another's when the zip was on another path.
                if (locations.Libraries.Exists(library => IsPack(library.Path)
                    && LibraryFile.PathComparer.Equals(FolderOf(Path.GetFullPath(library.Path), localData), folder)))
                {
                    continue;
                }

                DateTime used = File.GetLastWriteTimeUtc(StampFile(folder));
                if (DateTime.UtcNow - used < s_stays) { continue; }
                using FileStream _ = ImageWriter.Lock(folder);
                RemoveLeft(folder);

                // It is no zip's any more, as only some of it can be left.
                AtomicFile.WriteAllText(StampFile(folder), "");
                File.SetLastWriteTimeUtc(StampFile(folder), used);
                Directory.Delete(folder, recursive: true);
                File.Delete(StampFile(folder));
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
            {
                // A file of it that is open now stays until the next time.
            }
        }
    }

    /// <summary>
    ///  Counts the week that a folder stays from now, at most once a day.
    /// </summary>
    /// <param name="folder">The folder that a zip was unpacked to.</param>
    internal static void Touch(string folder)
    {
        try
        {
            string stamp = StampFile(folder);
            if (DateTime.UtcNow - File.GetLastWriteTimeUtc(stamp) > TimeSpan.FromDays(1))
            {
                File.SetLastWriteTimeUtc(stamp, DateTime.UtcNow);
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // It is counted from an earlier day.
        }
    }

    /// <summary>
    ///  Counts a zip's week on no list from now.
    /// </summary>
    /// <param name="zip">The zip's full path.</param>
    /// <param name="localData">Local data's folder.</param>
    internal static void Unlisted(string zip, string localData)
    {
        try
        {
            string stamp = StampFile(FolderOf(zip, localData));
            if (File.Exists(stamp)) { File.SetLastWriteTimeUtc(stamp, DateTime.UtcNow); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // It is counted from when it was unpacked.
        }
    }

    // The folders that zips are unpacked to, without those being made or replaced.
    private static List<string> Folders(string localData)
    {
        try
        {
            string packs = Path.Join(localData, Folder);
            return Directory.Exists(packs)
                ? [.. Directory.EnumerateFiles(packs).Where(file => file.EndsWith(Stamped, StringComparison.Ordinal)).Select(file => file[..^Stamped.Length]).Where(Directory.Exists)]
                : [];
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return [];
        }
    }

    /// <summary>
    ///  Unpacks a zip.
    /// </summary>
    /// <param name="zip">The zip.</param>
    /// <param name="folder">The folder to unpack it to, which is made. When that fails, nothing of it is left.</param>
    /// <exception cref="InvalidDataException">
    ///  It is not a .zip file, it is damaged, or a name in it is not one inside a folder.
    /// </exception>
    /// <exception cref="IOException">
    ///  It cannot be read, the folder is there already, or it does not fit on the disk.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read, or the folder cannot be written.</exception>
    internal static void Unpack(string zip, string folder)
    {
        if (Path.Exists(folder)) { throw new IOException($"{folder} is there already."); }
        using ZipArchive archive = ZipFile.OpenRead(zip);
        List<(ZipArchiveEntry Entry, string Path)> files = Files(archive, folder);
        Directory.CreateDirectory(folder);
        try
        {
            // As a zip can say anything of its files' lengths, their sum is kept from going over.
            long room = FreeAt(folder) - Spare;
            long needed = 0;
            foreach ((ZipArchiveEntry entry, _) in files)
            {
                needed = entry.Length > long.MaxValue - needed ? long.MaxValue : needed + entry.Length;
            }

            if (needed > room)
            {
                throw new IOException($"What it holds takes {needed / (1024 * 1024):N0} MB, for which the disk of {folder} has no room.");
            }

            foreach ((ZipArchiveEntry entry, string path) in files)
            {
                Directory.CreateDirectory(Path.GetDirectoryName(path) ?? folder);
                using Stream from = entry.Open();
                using FileStream to = new(path, FileMode.CreateNew);
                CopyOut(from, to, entry);
            }
        }
        catch
        {
            Directory.Delete(folder, recursive: true);
            throw;
        }
    }

    // The room on a folder's disk; a network's folder can't be asked, and says so when it is full.
    private static long FreeAt(string folder)
    {
        try
        {
            return new DriveInfo(folder).AvailableFreeSpace;
        }
        catch (ArgumentException)
        {
            return long.MaxValue;
        }
    }

    // The zip's files and where each goes. One made of a folder, rather than of what is in it, has everything in that.
    private static List<(ZipArchiveEntry Entry, string Path)> Files(ZipArchive archive, string folder)
    {
        List<(ZipArchiveEntry Entry, string Name)> files =
        [
            .. archive.Entries
                .Select(entry => (Entry: entry, Name: entry.FullName.Replace('\\', '/')))
                .Where(file => !file.Name.EndsWith('/') && !IsFinders(file.Name))
        ];

        if (files.Count > MostFiles)
        {
            throw new InvalidDataException($"It has {files.Count:N0} files, more than a library can have.");
        }

        string top = "";
        if (files.Count != 0 && files[0].Name.IndexOf('/') is > 0 and int slash)
        {
            string first = files[0].Name[..(slash + 1)];
            bool alone = files.TrueForAll(file => file.Name.StartsWith(first, StringComparison.Ordinal));
            if (alone && files.Exists(file => file.Name == first + MediaLibrary.FileName)) { top = first; }
        }

        HashSet<string> names = [];
        HashSet<string> taken = [with(LibraryFile.PathComparer)];
        List<(ZipArchiveEntry Entry, string Path)> placed = [];
        foreach ((ZipArchiveEntry entry, string name) in files)
        {
            string inside = name[top.Length..];
            string[] parts = inside.Split('/');
            if (!MediaReferences.IsRelative(inside) || parts.Any(part => part is "" or "." or ".." || part.Contains('\0')))
            {
                throw new InvalidDataException($"It has a file named {name}, which is not a name inside a folder.");
            }

            // A name that this system does not allow becomes one that it does; the library finds the image by its hash.
            string path = Path.GetFullPath(Path.Join([folder, .. parts.Select(Safe)]));
            if (MediaLibrary.Inside(folder, path) is null)
            {
                throw new InvalidDataException($"It has a file named {name}, which is not a name inside a folder.");
            }

            if (!names.Add(name)) { throw new InvalidDataException($"It has more than one file named {name}."); }

            // Names that are one only on this system.
            string free = path;
            for (int number = 2; !taken.Add(free); number++)
            {
                free = Path.Join(Path.GetDirectoryName(path), $"{Path.GetFileNameWithoutExtension(path)} ({number}){Path.GetExtension(path)}");
            }

            path = free;
            placed.Add((entry, path));
        }

        return placed;
    }

    // Whether a file is one that a Macintosh makes beside each, with its Finder information.
    private static bool IsFinders(string name) => name.StartsWith("__MACOSX/", StringComparison.Ordinal)
        || ArchivedImages.FileName(name).StartsWith("._", StringComparison.Ordinal)
        || ArchivedImages.FileName(name) == ".DS_Store";

    private static void CopyOut(Stream from, FileStream to, ZipArchiveEntry entry)
    {
        byte[] buffer = new byte[81920];
        long left = entry.Length;
        for (int read; (read = from.Read(buffer)) > 0;)
        {
            left -= read;
            if (left < 0) { break; }
            to.Write(buffer, 0, read);
        }

        if (left != 0) { throw new InvalidDataException($"{entry.FullName} in it is damaged."); }
    }

    // Unpacks a zip that changed, and gives why it could not.
    private static string? Refresh(string zip, string folder, string stamp)
    {
        (string Stamp, DateTime Until, string Problem)? failed = null;
        try
        {
            Replace(zip, folder, stamp);
            lock (s_unpacking) { s_failed.Remove(zip); }
        }
        catch (Exception exception) when (exception is InvalidDataException
            or IOException
            or UnauthorizedAccessException
            or NotSupportedException
            or InvalidOperationException
            or ArgumentException)
        {
            string meanwhile = Directory.Exists(folder) ? " as it is now, so what it held before is used" : "";
            failed = (
                stamp,
                exception is InvalidDataException or NotSupportedException ? DateTime.MaxValue : DateTime.UtcNow + s_again,
                $"{zip} cannot be used as a library{meanwhile}: {exception.Message}");

            lock (s_unpacking) { s_failed[zip] = failed.Value; }
        }
        finally
        {
            lock (s_unpacking) { s_running.Remove(zip); }
        }

        return failed?.Problem;
    }

    // Unpacks beside the folder, then puts that in its place, so that what was there stays when it fails.
    private static void Replace(string zip, string folder, string stamp)
    {
        using FileStream? held = LockUnlessDone(folder, stamp);
        if (held is null || IsCurrent(folder, stamp)) { return; }
        RemoveLeft(folder);
        string making = $"{folder}.{Guid.NewGuid():N}";
        Unpack(zip, making);
        string before = $"{making}.before";
        try
        {
            // Its last line says which zip the folder is of, also while a new one is put in its place.
            AtomicFile.WriteAllText(StampFile(folder), $"\n{zip}");
            if (Directory.Exists(folder)) { Directory.Move(folder, before); }
            try
            {
                Directory.Move(making, folder);
            }
            catch
            {
                if (Directory.Exists(before)) { Directory.Move(before, folder); }
                throw;
            }
        }
        catch
        {
            Directory.Delete(making, recursive: true);
            throw;
        }

        AtomicFile.WriteAllText(StampFile(folder), $"{stamp}\n{zip}");
        RemoveLeft(folder);
    }

    // Takes the folder's lock, waiting for another host that is unpacking the zip; null when that one has done it.
    private static FileStream? LockUnlessDone(string folder, string stamp)
    {
        DateTime until = DateTime.UtcNow + s_others;
        while (true)
        {
            try
            {
                return ImageWriter.Lock(folder);
            }
            catch (IOException exception) when (ImageWriter.IsTransient(exception) && DateTime.UtcNow < until)
            {
                // Taking it waits a moment itself.
                if (IsCurrent(folder, stamp)) { return null; }
            }
        }
    }

    // Deletes what was there before, or was left when Retrocore stopped while it unpacked the zip.
    private static void RemoveLeft(string folder)
    {
        try
        {
            string packs = Path.GetDirectoryName(folder) ?? "";
            if (!Directory.Exists(packs)) { return; }

            // Not with a pattern, as one that ends in .* finds the folder itself too.
            foreach (string left in Directory.GetDirectories(packs).Where(each => each.StartsWith(folder + ".", LaunchMedia.PathComparison)))
            {
                Directory.Delete(left, recursive: true);
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // A file of it that is open now stays, in a folder that nothing uses, until the next time.
        }
    }

    private static bool IsCurrent(string folder, string stamp)
    {
        try
        {
            return Directory.Exists(folder) && File.Exists(StampFile(folder)) && File.ReadLines(StampFile(folder)).FirstOrDefault() == stamp;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return false;
        }
    }

    // The zip that a folder is of, or null when it does not say.
    private static string? ZipOf(string folder)
    {
        try
        {
            return File.ReadLines(StampFile(folder)).Skip(1).FirstOrDefault() is { Length: > 0 } zip ? zip : null;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    // A file beside the folder that says which zip the folder is of: its length and time, and its path.
    private static string StampFile(string folder) => folder + Stamped;

    private static string Safe(string name)
    {
        char[] refused = Path.GetInvalidFileNameChars();
        string safe = string.Concat(name.Select(character => refused.Contains(character) ? '_' : character));
        if (OperatingSystem.IsWindows())
        {
            safe = safe.TrimEnd('.', ' ');
            if (s_devices.Contains(safe.Split('.')[0].TrimEnd())) { safe = $"_{safe}"; }
        }

        return safe.Length == 0 ? "_" : safe;
    }
}
