// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Shared path and replacement rules for media filesystems.
/// </summary>
internal static class MediaFileRules
{
    /// <summary>
    ///  Cleans a filesystem path without allowing traversal.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The relative path.</returns>
    internal static string Clean(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        string clean = path.Trim('/');
        if (clean.Length == 0) { return ""; }
        if (clean.Split('/').Any(part => part.Length == 0 || part is "." or ".."))
        {
            throw new ArgumentException($"'{path}' is not a filesystem path.", nameof(path));
        }

        return clean;
    }

    /// <summary>
    ///  Compares filesystem names without case.
    /// </summary>
    /// <param name="left">The first name.</param>
    /// <param name="right">The second name.</param>
    /// <returns>Whether they match.</returns>
    internal static bool Same(string left, string right) => string.Equals(left, right, StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Refuses replacement of a directory, locked file or unconfirmed duplicate.
    /// </summary>
    /// <param name="file">The existing entry, when present.</param>
    /// <param name="overwrite">Whether replacement was requested.</param>
    internal static void Exists(MediaFile? file, bool overwrite)
    {
        if (file is null) { return; }
        if (file.IsDirectory) { throw new IOException($"'{file.Path}' is a directory."); }
        if (file.Locked) { throw new IOException($"'{file.Path}' is locked."); }
        if (!overwrite)
        {
            throw new IOException($"The volume already has '{file.Path}'; use --overwrite to replace it.");
        }
    }
}
