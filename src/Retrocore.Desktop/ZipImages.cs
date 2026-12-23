// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;

namespace Retrocore.Desktop;

/// <summary>
///  The disk, tape, cartridge and program images in a .zip file, and a copy of one to use.
/// </summary>
/// <remarks>
///  <para>
///   A machine needs a file it can write to, so an image is copied out once, to a folder of its own for the archive as
///   it is now, and the same copy is used again, with what was saved to it. The archive itself is never changed.
///  </para>
/// </remarks>
internal static class ZipImages
{
    // More than any image a machine here takes, so that a damaged or hostile archive can't fill the disk.
    private const long Longest = 512 * 1024 * 1024;

    /// <summary>
    ///  Gets the images in an archive that a machine takes.
    /// </summary>
    /// <param name="path">The archive.</param>
    /// <returns>Their names in it, folders included, in its order.</returns>
    /// <exception cref="InvalidDataException">It is not a .zip file.</exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static IReadOnlyList<string> List(string path)
    {
        using ZipArchive archive = ZipFile.OpenRead(path);
        return [.. archive.Entries
            .Where(entry => entry.Length is > 0 and <= Longest && IsImage(entry.FullName))
            .Select(entry => entry.FullName)];
    }

    /// <summary>
    ///  Copies an image out of an archive, unless it is there from before.
    /// </summary>
    /// <param name="path">The archive.</param>
    /// <param name="name">The image's name in it.</param>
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
        string partial = $"{copy}.{Guid.NewGuid():N}.partial";
        try
        {
            using (ZipArchive archive = ZipFile.OpenRead(path))
            {
                ZipArchiveEntry entry = archive.GetEntry(name) ?? throw new InvalidDataException($"{file.Name} no longer has {name}.");
                using Stream from = entry.Open();
                using FileStream to = File.Create(partial);
                byte[] buffer = new byte[81920];
                long total = 0;
                for (int read; (read = from.Read(buffer)) > 0;)
                {
                    total += read;

                    // What the archive says of its size need not be so.
                    if (total > Longest)
                    {
                        throw new InvalidDataException($"{name} is too large to be a disk, tape or cartridge image.");
                    }

                    to.Write(buffer, 0, read);
                }
            }

            File.Move(partial, copy);
        }
        finally
        {
            File.Delete(partial);
        }

        return copy;
    }

    /// <summary>
    ///  Gets an image's own name, without the folders it is in.
    /// </summary>
    /// <param name="name">Its name in the archive.</param>
    /// <returns>The file name.</returns>
    internal static string FileName(string name) => name[(name.LastIndexOfAny(['/', '\\']) + 1)..];

    // A Macintosh's archives have a second, hidden file for each, which only holds its Finder information.
    private static bool IsImage(string name) => !name.StartsWith("__MACOSX/", StringComparison.Ordinal)
        && !FileName(name).StartsWith("._", StringComparison.Ordinal)
        && (StartFile.Choices(FileName(name)).Count != 0 || StartFile.Extension(FileName(name)) == "hda");

    private static string Safe(string name)
    {
        string safe = string.Concat(name.Select(character =>
            char.IsControl(character) || "<>:\"/\\|?*".Contains(character) ? '_' : character)).TrimEnd('.', ' ');

        return safe.Length == 0 ? "image" : safe;
    }
}