// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A place a tab of a media window shows: a local folder, an image or a directory on it, a search's results, or a
///  library's titles, one of them or a release.
/// </summary>
internal abstract class MediaLocation
{
    /// <summary>
    ///  Gets the tab's title.
    /// </summary>
    internal abstract string Title { get; }

    /// <summary>
    ///  Gets the whole path, shown over the list.
    /// </summary>
    internal abstract string Path { get; }

    /// <summary>
    ///  Gets the tab's Codicon.
    /// </summary>
    internal abstract string Icon { get; }

    /// <summary>
    ///  Gets whether it is on an image with changes that are not saved.
    /// </summary>
    internal virtual bool IsUnsaved => false;

    /// <summary>
    ///  Gets what tells it from every other place: a tab that has it is shown again rather than another opened.
    /// </summary>
    internal virtual string Key => Path;

    /// <summary>
    ///  Gets whether it lists what a library says it has, whose columns are texts.
    /// </summary>
    internal virtual bool IsLibrary => false;

    /// <summary>
    ///  Gets whether its last column is text, which starts at the left.
    /// </summary>
    internal virtual bool IsDetailText => IsLibrary;

    /// <summary>
    ///  Gets the first column's heading.
    /// </summary>
    internal virtual string NameHeading => "Name";

    /// <summary>
    ///  Gets the second column's heading.
    /// </summary>
    internal virtual string TypeHeading => "Type";

    /// <summary>
    ///  Gets the third column's heading.
    /// </summary>
    internal virtual string SizeHeading => "Size";

    /// <summary>
    ///  Gets the last column's heading.
    /// </summary>
    internal abstract string DetailHeading { get; }

    /// <summary>
    ///  Gets the title or release of a library that the place shows, by its library's folder and its id, a
    ///  release's after its title's and a slash, or null.
    /// </summary>
    internal virtual (string Root, string Id)? Shown => null;

    /// <summary>
    ///  Gets the widths of the name, type, size and detail columns in a pane, where the place has its own.
    /// </summary>
    /// <param name="width">The pane's width.</param>
    /// <returns>The widths, or null for those of its kind of place.</returns>
    internal virtual string? ColumnsFor(double width) => null;

    /// <summary>
    ///  Gets the place this one is in, with the name of this one's row there, or null at the top.
    /// </summary>
    internal virtual (MediaLocation Location, string Name)? Parent => null;

    /// <summary>
    ///  Gets the local path to search in: an image or a folder, or null for a place with none.
    /// </summary>
    internal virtual string? SearchPath => null;

    /// <summary>
    ///  Reads what it holds. It can take time, so it is called off the window's thread.
    /// </summary>
    /// <param name="cancellation">Stops it.</param>
    /// <returns>What it holds.</returns>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="InvalidDataException">It is damaged.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    internal abstract MediaListing List(CancellationToken cancellation);

    /// <summary>
    ///  Gets the same place with its image read again, as it is now.
    /// </summary>
    /// <returns>The place.</returns>
    /// <exception cref="IOException">The image cannot be read.</exception>
    /// <exception cref="InvalidDataException">It is no longer an image Retrocore reads.</exception>
    /// <exception cref="UnauthorizedAccessException">The image cannot be read.</exception>
    internal virtual MediaLocation Again() => this;

    /// <summary>
    ///  Gets the same place on its image with the changes the window has made to that, if it was read before them.
    /// </summary>
    /// <returns>The place, this one when it is as it was.</returns>
    /// <exception cref="IOException">The image cannot be read.</exception>
    /// <exception cref="InvalidDataException">It is no longer an image Retrocore reads.</exception>
    /// <exception cref="UnauthorizedAccessException">The image cannot be read.</exception>
    internal virtual MediaLocation Current() => this;

    /// <summary>
    ///  Opens a local path: a folder, or an image.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The place.</returns>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="InvalidDataException">The file is no image Retrocore reads.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    internal static MediaLocation Of(string path)
    {
        string full = System.IO.Path.GetFullPath(path);
        return Directory.Exists(full) ? new LocalLocation(full) : ImageLocation.Of(MediaImage.Open(full));
    }

    /// <summary>
    ///  Gets whether reading a file, a folder or an image can fail so, which is told, and is no fault of the app's.
    /// </summary>
    /// <param name="exception">What was thrown.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsReadFailure(Exception exception) =>
        exception is IOException or InvalidDataException or UnauthorizedAccessException or NotSupportedException or ArgumentException;

    /// <summary>
    ///  Counts rows as the line under a list does.
    /// </summary>
    /// <param name="items">The rows.</param>
    /// <returns>The counts, such as <c>2 folders, 1 file</c>.</returns>
    protected static string Count(IReadOnlyList<MediaItem> items)
    {
        int folders = items.Count(item => item.Kind is MediaItemKind.Folder);
        int files = items.Count - folders;
        string counted = $"{files:N0} {(files == 1 ? "file" : "files")}";
        return folders == 0 ? counted : $"{folders:N0} {(folders == 1 ? "folder" : "folders")}, {counted}";
    }
}
