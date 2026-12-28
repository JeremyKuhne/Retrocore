// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Media.Floppy;

namespace Retrocore.Desktop;

/// <summary>
///  A local folder, whose files a tab lists. The image explorer opens none, only the images in one.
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
        // The system's own hidden files are left out. A folder that cannot be read says so.
        EnumerationOptions options = new() { IgnoreInaccessible = false };
        List<MediaItem> items = [];
        FileSystemInfo[] entries = [.. new DirectoryInfo(Folder).EnumerateFileSystemInfos("*", options)];

        // A KryoFlux disk's tracks are a file each, and the first stands for the disk.
        HashSet<string> disks =
        [
            .. KryoFluxImage.OnePerDisk(entries.Select(entry => entry.Name).Where(KryoFluxImage.IsTrack).Order(StringComparer.OrdinalIgnoreCase))
        ];

        foreach (FileSystemInfo entry in entries)
        {
            cancellation.ThrowIfCancellationRequested();
            string path = entry.FullName;
            bool isFolder = entry is DirectoryInfo;
            bool isImage = !isFolder && (MediaImage.IsImageName(entry.Name) || disks.Contains(entry.Name));
            DateTime changed = entry.LastWriteTime;
            items.Add(new(
                isFolder ? MediaItemKind.Folder : isImage ? MediaItemKind.Image : MediaItemKind.File,
                entry.Name,
                isFolder ? "" : System.IO.Path.GetExtension(entry.Name).TrimStart('.').ToUpperInvariant(),
                entry is FileInfo { Exists: true } file ? file.Length : null)
            {
                Detail = changed.ToString("g", CultureInfo.CurrentCulture),
                DetailOrder = changed.Ticks,
                LocalPath = path,
                Open = isFolder || isImage ? () => Of(path) : null
            });
        }

        return new([.. items.OrderBy(item => item.Name, StringComparer.CurrentCultureIgnoreCase)], Count(items), []);
    }
}
