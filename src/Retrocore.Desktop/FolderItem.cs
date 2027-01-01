// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A folder in a <see cref="FolderList"/>.
/// </summary>
/// <param name="Path">Its full path.</param>
/// <param name="Missing">Whether it is not there now, as one on a network drive that is offline.</param>
/// <param name="IsDefault">Whether it is the default one, which can't be taken off the list.</param>
/// <param name="Note">What is said after its name, or null.</param>
/// <param name="Title">Its name when it isn't a folder's, or null.</param>
/// <param name="Detail">What is said under its name in place of its path, or null.</param>
internal sealed record FolderItem(string Path, bool Missing = false, bool IsDefault = false, string? Note = null, string? Title = null, string? Detail = null)
{
    /// <summary>
    ///  Gets its name: the last part of its path, or all of a drive's.
    /// </summary>
    internal string Name
    {
        get
        {
            if (Title is not null) { return Title; }
            string name = System.IO.Path.GetFileName(System.IO.Path.TrimEndingDirectorySeparator(Path));
            return name.Length > 0 ? name : Path;
        }
    }
}