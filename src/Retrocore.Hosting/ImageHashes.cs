// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Images' SHA-256 hashes, as a machine file's library references keep them, each read once while the image's length
///  and time stay the same. Those of a compressed image are the image's, so they stay the same when it is compressed.
/// </summary>
internal static class ImageHashes
{
    private static readonly ConcurrentDictionary<string, (long Length, DateTime Written, string Sha256)> s_known =
        new(LibraryFile.PathComparer);

    private static readonly ConcurrentDictionary<string, (long Length, DateTime Written, string? Sha256)> s_sectors =
        new(LibraryFile.PathComparer);

    /// <summary>
    ///  Gets an image's SHA-256, in lower-case hexadecimal.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>Its hash, or null when it is not a file that can be read now.</returns>
    internal static string? Of(string path)
    {
        try
        {
            FileInfo info = new(path);
            if (!info.Exists) { return null; }
            if (s_known.TryGetValue(path, out var known) && known.Length == info.Length && known.Written == info.LastWriteTimeUtc)
            {
                return known.Sha256;
            }

            string sha256 = Hash(path);
            s_known[path] = (info.Length, info.LastWriteTimeUtc, sha256);
            return sha256;
        }
        catch (Exception exception) when (IsUnreadable(exception))
        {
            return null;
        }
    }

    // The hash of an image, unpacked as it is read when it is compressed.
    private static string Hash(string path)
    {
        using FileStream file = Open(path);
        if (!PackedImage.IsCompressed(path)) { return Convert.ToHexStringLower(SHA256.HashData(file)); }
        using SHA256 hash = SHA256.Create();
        using (CryptoStream image = new(Stream.Null, hash, CryptoStreamMode.Write))
        {
            PackedImage.Unpack(file, image, PackedImage.Longest, Path.GetFileName(path));
        }

        return Convert.ToHexStringLower(hash.Hash ?? []);
    }

    private static FileStream Open(string path) => new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);

    private static bool IsUnreadable(Exception exception) =>
        exception is IOException or InvalidDataException or UnauthorizedAccessException or ArgumentException or NotSupportedException;

    /// <summary>
    ///  Gets the hash of the sectors of the disk in an image (<see cref="SectorHash"/>).
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>
    ///  The hash, or null when it has none, is larger than what a library's index reads, or can't be read now.
    /// </returns>
    internal static string? SectorsOf(string path)
    {
        try
        {
            FileInfo info = new(path);
            if (!info.Exists || info.Length > LibraryIndex.MostRead) { return null; }
            if (s_sectors.TryGetValue(path, out var known) && known.Length == info.Length && known.Written == info.LastWriteTimeUtc)
            {
                return known.Sha256;
            }

            byte[] image;
            using (FileStream stream = Open(path))
            using (MemoryStream bytes = new())
            {
                if (PackedImage.IsCompressed(path))
                {
                    PackedImage.Unpack(stream, bytes, LibraryIndex.MostRead, Path.GetFileName(path));
                }
                else
                {
                    stream.CopyTo(bytes);
                }

                image = bytes.ToArray();
            }

            string? sha256 = SectorHash.Of(image, PackedImage.KindOf(path));
            s_sectors[path] = (info.Length, info.LastWriteTimeUtc, sha256);
            return sha256;
        }
        catch (Exception exception) when (IsUnreadable(exception))
        {
            return null;
        }
    }

    /// <summary>
    ///  Puts an image's hashes in what a library says of it.
    /// </summary>
    /// <param name="image">What the library says, changed in place.</param>
    /// <param name="sha256">The image's SHA-256.</param>
    /// <param name="sectors">Its sectors' hash, or null for none.</param>
    internal static void Keep(JsonObject image, string sha256, string? sectors)
    {
        image["sha256"] = sha256;
        if (sectors is null) { image.Remove("sectorsSha256"); }
        else { image["sectorsSha256"] = sectors; }
    }

    /// <summary>
    ///  Gets an image's length and time now, which change when it is written, so a reference's hash is read again only
    ///  then.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>Its length and time, or null when it is not a file now.</returns>
    internal static (long Length, DateTime Written)? Stamp(string path)
    {
        try
        {
            FileInfo info = new(path);
            return info.Exists ? (info.Length, info.LastWriteTimeUtc) : null;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            return null;
        }
    }
}
