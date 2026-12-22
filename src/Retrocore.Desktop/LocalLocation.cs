// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Desktop;

/// <summary>
///  A local folder in the media window.
/// </summary>
/// <param name="folder">Its full path.</param>
internal sealed class LocalLocation(string folder) : MediaLocation
{
    /// <summary>
    ///  Gets its path.
    /// </summary>
    internal string Folder { get; } = folder;

    /// <inheritdoc/>
    internal override string Title
    {
        get
        {
            // A drive's root has no name of its own.
            string name = System.IO.Path.GetFileName(Trimmed);
            return name.Length == 0 ? Folder : name;
        }
    }

    /// <inheritdoc/>
    internal override string Path => Folder;

    /// <inheritdoc/>
    internal override string Icon => "folder";

    /// <inheritdoc/>
    internal override string DetailHeading => "Modified";

    /// <inheritdoc/>
    internal override string? SearchPath => Folder;

    /// <inheritdoc/>
    internal override (MediaLocation Location, string Name)? Parent =>
        Directory.GetParent(Trimmed) is { } parent ? (new LocalLocation(parent.FullName), Title) : null;

    private string Trimmed => System.IO.Path.TrimEndingDirectorySeparator(Folder);

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        // A file that cannot be asked about is left out, as the system's own hidden ones are.
        EnumerationOptions options = new() { IgnoreInaccessible = true };
        List<MediaItem> items = [];
        foreach (FileSystemInfo entry in new DirectoryInfo(Folder).EnumerateFileSystemInfos("*", options))
        {
            cancellation.ThrowIfCancellationRequested();
            string path = entry.FullName;
            bool isFolder = entry is DirectoryInfo;
            bool isImage = !isFolder && MediaImage.IsImageName(entry.Name);
            DateTime changed = entry.LastWriteTime;
            items.Add(new(
                isFolder ? MediaItemKind.Folder : isImage ? MediaItemKind.Image : MediaItemKind.File,
                entry.Name,
                isFolder ? "" : System.IO.Path.GetExtension(entry.Name).TrimStart('.').ToUpperInvariant(),
                (entry as FileInfo)?.Length)
            {
                Detail = changed.ToString("g", CultureInfo.CurrentCulture),
                DetailOrder = changed.Ticks,
                LocalPath = path,

                // Any file can be tried as an image; one that is none says so.
                Open = () => Of(path)
            });
        }

        return new([.. items.OrderBy(item => item.Name, StringComparer.CurrentCultureIgnoreCase)], Count(items), []);
    }
}
