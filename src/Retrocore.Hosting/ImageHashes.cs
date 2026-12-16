// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Security.Cryptography;

namespace Retrocore.Hosting;

/// <summary>
///  Images' SHA-256 hashes, as a machine file's library references keep them, each read once while the image's length
///  and time stay the same.
/// </summary>
internal static class ImageHashes
{
    private static readonly ConcurrentDictionary<string, (long Length, DateTime Written, string Sha256)> s_known =
        new(LaunchMedia.PathComparison == StringComparison.OrdinalIgnoreCase ? StringComparer.OrdinalIgnoreCase : StringComparer.Ordinal);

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

            using FileStream stream = new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            string sha256 = Convert.ToHexStringLower(SHA256.HashData(stream));
            s_known[path] = (info.Length, info.LastWriteTimeUtc, sha256);
            return sha256;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            return null;
        }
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
