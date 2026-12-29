// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  The disk, tape, cartridge and program images in a .zip file, and the disks in a ShrinkIt archive, itself in a .zip or not; and
///  a copy of one to use.
/// </summary>
/// <remarks>
///  <para>
///   A machine needs a file it can write to, so an image is copied out once, to a folder of its own for the archive as
///   it is now, and the same copy is used again, with what was saved to it. The archive itself is never changed.
///  </para>
///  <para>
///   A disk in a ShrinkIt archive has no file name. An archive's only disk is named as the archive is, one of several by its
///   volume's name, and each has the archive's own name before it when that is in a .zip: <c>disks/GAMES.SDK/GAMES.po</c>.
///  </para>
/// </remarks>
internal static class ArchivedImages
{
    // More than any image a machine here takes, so that a damaged or hostile image in an archive can't fill the disk.
    private const long Longest = 512 * 1024 * 1024;

    // An archive holds a few floppy disks, or a hard disk of at most 32 MB.
    private const long LongestShrinkIt = 64 * 1024 * 1024;

    // More than anyone packs in one, so that a small, hostile archive can't list a million.
    private const int MostDisks = 1000;

    // A larger disk than the 1.4 MB one is a hard disk.
    private const int LargestFloppy = 2880 * 512;

    /// <summary>
    ///  Gets whether a file is an archive that can have images in it, by its name.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Whether it is a .zip file or a ShrinkIt archive.</returns>
    internal static bool IsArchive(string path) => StartFile.Extension(path) == "zip" || IsShrinkIt(path);

    /// <summary>
    ///  Gets the images in an archive that a machine takes.
    /// </summary>
    /// <param name="path">The archive.</param>
    /// <param name="left">
    ///  Where to put the names of images that cannot be taken out and why, or null. An empty name is for part of a ShrinkIt
    ///  archive that does not read.
    /// </param>
    /// <returns>
    ///  Their names in it, folders included, in its order. A KryoFlux capture has a file for each track, of which one is
    ///  its disk's.
    /// </returns>
    /// <exception cref="InvalidDataException">It is not the archive its name says, or is damaged.</exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static IReadOnlyList<string> List(string path, List<(string Name, string Why)>? left = null)
    {
        if (IsShrinkIt(path)) { return [.. Disks(ReadShrinkIt(path), path, left).Select(disk => disk.Name)]; }
        List<string> images = [];
        using ZipArchive archive = ZipFile.OpenRead(path);
        foreach (ZipArchiveEntry entry in archive.Entries)
        {
            bool isShrinkIt = IsShrinkIt(entry.FullName);
            if (entry.Length == 0 || !(isShrinkIt || IsImage(entry.FullName))) { continue; }
            if (entry.Length > (isShrinkIt ? LongestShrinkIt : Longest))
            {
                left?.Add((entry.FullName, "It is too large to take out of the .zip."));
            }
            else if (!isShrinkIt)
            {
                images.Add(entry.FullName);
            }
            else
            {
                try
                {
                    List<(string Name, string Why)> inner = [];
                    images.AddRange(Disks(ReadShrinkIt(entry), entry.FullName, inner).Select(disk => $"{entry.FullName}/{disk.Name}"));
                    left?.AddRange(inner.Select(item => (entry.FullName, item.Why)));
                }
                catch (Exception exception) when (exception is IOException or InvalidDataException or NotSupportedException)
                {
                    // The .zip's other images can still be right.
                    left?.Add((entry.FullName, exception.Message));
                }
            }
        }

        return [.. KryoFluxImage.OnePerDisk(images)];
    }

    /// <summary>
    ///  Copies an image out of an archive, unless it is there from before: for a track of a KryoFlux capture all of them.
    /// </summary>
    /// <param name="path">The archive.</param>
    /// <param name="name">The image's name in it, as <see cref="List"/> gives it.</param>
    /// <param name="folder">The folder the copies are kept in.</param>
    /// <returns>The copy's path.</returns>
    /// <exception cref="InvalidDataException">The archive is damaged.</exception>
    /// <exception cref="IOException">The copy cannot be made.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static string Extract(string path, string name, string folder)
    {
        FileInfo file = new(path);

        // The copies are the archive's as it is now: one replaced by another of the same name has its own.
        string key = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(
            $"{file.FullName}|{file.Length}|{file.LastWriteTimeUtc.Ticks}|{name}")))[..12];

        // The image's own name alone, so that no name in the archive can put it elsewhere.
        string copy = Path.Join(folder, $"{Safe(Path.GetFileNameWithoutExtension(path))}-{key}", Safe(FileName(name)));
        if (File.Exists(copy)) { return copy; }
        Directory.CreateDirectory(Path.GetDirectoryName(copy) ?? folder);
        if (IsShrinkIt(path))
        {
            Unpack(ReadShrinkIt(path), path, name);
            return copy;
        }

        using ZipArchive archive = ZipFile.OpenRead(path);
        if (archive.GetEntry(name) is not { } image)
        {
            ZipArchiveEntry inner = archive.Entries.FirstOrDefault(entry =>
                IsShrinkIt(entry.FullName) && name.StartsWith($"{entry.FullName}/", StringComparison.Ordinal)) ?? throw Gone();

            Unpack(ReadShrinkIt(inner), inner.FullName, name[(inner.FullName.Length + 1)..]);
            return copy;
        }

        if (KryoFluxImage.IsTrack(name))
        {
            // Those of the same disk are the ones that the first leaves out of a list.
            foreach (ZipArchiveEntry track in archive.Entries.Where(entry => entry.FullName != name && KryoFluxImage.IsTrack(entry.FullName)))
            {
                if (KryoFluxImage.OnePerDisk([name, track.FullName]).Count() == 1)
                {
                    CopyOut(track, Path.Join(Path.GetDirectoryName(copy), Safe(FileName(track.FullName))));
                }
            }
        }

        // Last, as its being there says that all of it is.
        CopyOut(image, copy);
        return copy;

        void Unpack(byte[] bytes, string from, string disk)
        {
            ShrinkItRecord record = Disks(bytes, from, left: null).FirstOrDefault(item => item.Name == disk).Disk ?? throw Gone();
            byte[] blocks = record.ReadDisk();
            Write(copy, to => to.Write(blocks));
        }

        InvalidDataException Gone() => new($"{file.Name} no longer has {name}.");
    }

    // The disks in a ShrinkIt archive, each with a name of its own.
    private static List<(string Name, ShrinkItRecord Disk)> Disks(byte[] bytes, string archive, List<(string Name, string Why)>? left)
    {
        ShrinkItArchive read = ShrinkItArchive.Open(bytes);
        if (read.Problem is { } problem) { left?.Add(("", problem)); }
        if (read.Disks.Count > MostDisks)
        {
            throw new InvalidDataException("The ShrinkIt archive has too many disks to be right.");
        }

        List<(string Name, ShrinkItRecord Disk)> disks = [];
        HashSet<string> taken = [with(StringComparer.OrdinalIgnoreCase)];
        foreach ((int index, ShrinkItRecord disk) in read.Disks.Index())
        {
            string stem = read.Disks.Count == 1
                ? Path.GetFileNameWithoutExtension(FileName(archive))
                : FileName(disk.Name) is { Length: > 0 } own ? own : $"Disk {index + 1}";

            string unique = stem;
            for (int number = 2; !taken.Add(unique); number++) { unique = $"{stem} {number}"; }
            disks.Add(($"{unique}.{(disk.DiskLength > LargestFloppy ? "hdv" : "po")}", disk));
        }

        return disks;
    }

    private static bool IsShrinkIt(string name) => ShrinkItArchive.Extensions.Contains(StartFile.Extension(name)) && !IsHidden(name);

    private static byte[] ReadShrinkIt(string path) => new FileInfo(path).Length <= LongestShrinkIt
        ? File.ReadAllBytes(path)
        : throw new InvalidDataException($"{Path.GetFileName(path)} is too large to be a ShrinkIt archive.");

    private static byte[] ReadShrinkIt(ZipArchiveEntry entry)
    {
        using MemoryStream bytes = new();
        Copy(entry, bytes, LongestShrinkIt);
        return bytes.ToArray();
    }

    private static void CopyOut(ZipArchiveEntry entry, string copy) => Write(copy, to => Copy(entry, to, Longest));

    // Writes a file that is there only once it is whole.
    private static void Write(string copy, Action<Stream> write)
    {
        string partial = $"{copy}.{Guid.NewGuid():N}.partial";
        try
        {
            using (FileStream to = File.Create(partial)) { write(to); }
            File.Move(partial, copy, overwrite: true);
        }
        finally
        {
            File.Delete(partial);
        }
    }

    private static void Copy(ZipArchiveEntry entry, Stream to, long longest)
    {
        using Stream from = entry.Open();
        byte[] buffer = new byte[81920];
        long total = 0;
        for (int read; (read = from.Read(buffer)) > 0;)
        {
            total += read;

            // What the archive says of its size need not be so.
            if (total > longest)
            {
                throw new InvalidDataException($"{entry.FullName} is too large to be a disk, tape or cartridge image.");
            }

            to.Write(buffer, 0, read);
        }
    }

    /// <summary>
    ///  Gets an image's own name, without the folders it is in.
    /// </summary>
    /// <param name="name">Its name in the archive.</param>
    /// <returns>The file name.</returns>
    internal static string FileName(string name) => name[(name.LastIndexOfAny(['/', '\\']) + 1)..];

    /// <summary>
    ///  Gets whether a file in an archive or a folder is an image that a machine takes, by its name.
    /// </summary>
    /// <param name="name">Its name, folders included.</param>
    /// <returns>
    ///  Whether it is: not for the second, hidden file that a Macintosh makes for each, with its Finder information.
    /// </returns>
    internal static bool IsImage(string name) => !IsHidden(name)
        && StartFile.Choices(FileName(name)).Count != 0
        && (StartFile.Extension(name) != "raw" || KryoFluxImage.IsTrack(name));

    private static bool IsHidden(string name) =>
        name.StartsWith("__MACOSX/", StringComparison.Ordinal) || FileName(name).StartsWith("._", StringComparison.Ordinal);

    private static string Safe(string name)
    {
        string safe = string.Concat(name.Select(character =>
            char.IsControl(character) || "<>:\"/\\|?*".Contains(character) ? '_' : character)).TrimEnd('.', ' ');

        return safe.Length == 0 ? "image" : safe;
    }
}