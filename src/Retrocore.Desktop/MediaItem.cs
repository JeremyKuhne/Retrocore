// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A row of the media windows' lists: a local file or folder, a file or directory on an image, or an image's volume.
/// </summary>
/// <param name="Kind">What it is.</param>
/// <param name="Name">Its name.</param>
/// <param name="Type">Its type, as its file system gives it, or a local file's extension.</param>
/// <param name="Size">Its length in bytes, or a title's year, which the column sorts by, or null.</param>
internal sealed record MediaItem(MediaItemKind Kind, string Name, string Type = "", long? Size = null)
{
    /// <summary>
    ///  The most of a file that a preview is made from, in bytes, which is more than the window shows of any.
    /// </summary>
    internal const int LongestPreview = 1024 * 1024;

    /// <summary>
    ///  Gets the last column: an address on an image, what a library says, or the time of the last change of a file.
    /// </summary>
    internal string Detail { get; init; } = "";

    /// <summary>
    ///  Gets what the last column sorts by.
    /// </summary>
    internal long DetailOrder { get; init; }

    /// <summary>
    ///  Gets the size column's text when it is not the size, or null.
    /// </summary>
    internal string? Amount { get; init; }

    /// <summary>
    ///  Gets the title or release of a library it is, or null for any other row.
    /// </summary>
    internal TitleEntry? Entry { get; init; }

    /// <summary>
    ///  Gets the image of a library that is in no title that it is, or null for any other row.
    /// </summary>
    internal UntitledImage? Untitled { get; init; }

    /// <summary>
    ///  Gets the details of it that wait to be reviewed, of which any other row has none.
    /// </summary>
    internal IReadOnlyList<ReviewItem> Reviews { get; init; } = [];

    /// <summary>
    ///  Gets what tells a row with details to review from others, or null for any other row.
    /// </summary>
    internal string? ReviewKey { get; init; }

    /// <summary>
    ///  Gets the entry of a library whose details can be changed, or null.
    /// </summary>
    internal LibraryEntry? Described { get; init; }

    /// <summary>
    ///  Gets what gives the text a library says of it, which is its only preview, or null for a file.
    /// </summary>
    internal Func<string>? Describe { get; init; }

    /// <summary>
    ///  Gets what tells it from another row of its name, or null for nothing. A row that opens a title or a release has
    ///  the <see cref="MediaLocation.Key"/> of that place.
    /// </summary>
    internal string? Key => ReviewKey ?? Entry?.Key ?? File?.Path ?? LocalPath;

    /// <summary>
    ///  Gets what a filter looks in besides its name.
    /// </summary>
    internal string Words { get; init; } = "";

    /// <summary>
    ///  Gets whether the file is locked.
    /// </summary>
    internal bool Locked { get; init; }

    /// <summary>
    ///  Gets whether it is the program that its disk runs first.
    /// </summary>
    internal bool IsStartup { get; init; }

    /// <summary>
    ///  Gets what is wrong with it, or null.
    /// </summary>
    internal string? Problem { get; init; }

    /// <summary>
    ///  Gets the local path, or null for something on an image.
    /// </summary>
    internal string? LocalPath { get; init; }

    /// <summary>
    ///  Gets the icon of the drive it is the disk or tape of, or null for any other row.
    /// </summary>
    internal string? DriveIcon { get; init; }

    /// <summary>
    ///  Gets the path of the image a file or directory is on, or null for a local one or a machine's drive.
    /// </summary>
    internal string? Image { get; init; }

    /// <summary>
    ///  Gets the volume a file or directory is on, or null for a local one.
    /// </summary>
    internal IMediaVolume? Volume { get; init; }

    /// <summary>
    ///  Gets the number of the volume a file or directory is on, from 1, or 0 for a local one.
    /// </summary>
    internal int VolumeNumber { get; init; }

    /// <summary>
    ///  Gets the volume's own record of it, or null for a local one.
    /// </summary>
    internal MediaFile? File { get; init; }

    /// <summary>
    ///  Gets the place it opens, or null when it opens nothing. An image is read as this is called.
    /// </summary>
    internal Func<MediaLocation>? Open { get; init; }

    /// <summary>
    ///  Gets whether it opens to a list of its own.
    /// </summary>
    internal bool IsContainer => Kind != MediaItemKind.File;

    /// <summary>
    ///  Makes a row of a volume's file or directory.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="volume">The volume's number, from 1.</param>
    /// <param name="file">The file.</param>
    /// <returns>The row.</returns>
    internal static MediaItem Of(MediaImage image, int volume, MediaFile file) =>
        new(file.IsDirectory ? MediaItemKind.Folder : MediaItemKind.File, file.Name, file.Type, file.IsDirectory ? null : file.Length)
        {
            Detail = file.Address is not { } address ? "" : address > 0xFFFF ? $"${address:X8}" : $"${address:X4}",
            DetailOrder = file.Address ?? -1,
            Locked = file.Locked,
            Image = image.Path,
            Problem = file.Problem,
            Volume = image.Volumes[volume - 1],
            VolumeNumber = volume,
            File = file,
            Open = file.IsDirectory ? () => new ImageLocation(image, volume, file.Path) : null
        };

    /// <summary>
    ///  Shows what it holds: a file as its type says, or as asked; an image as its format and volumes.
    /// </summary>
    /// <param name="kind">The form asked for, or null for the one its type says.</param>
    /// <returns>The preview, or null for a folder or volume.</returns>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="InvalidDataException">It is damaged.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    /// <exception cref="NotSupportedException">Its volume cannot read it.</exception>
    internal FilePreview? Preview(FilePreviewKind? kind)
    {
        if (Kind is MediaItemKind.Folder or MediaItemKind.Volume) { return null; }
        if (Describe is { } describe) { return new(FilePreviewKind.Text, describe()); }
        if (Kind == MediaItemKind.Image && kind is null && LocalPath is { } path)
        {
            MediaImage image = MediaImage.Open(path);
            return AsDocument(image) ?? new(FilePreviewKind.Text, image.Description);
        }

        string fileSystem = Volume?.FileSystem ?? "";
        MediaFile file = File ?? new(Name, Name, Type);
        byte[] contents = Contents();
        return kind switch
        {
            FilePreviewKind.Code => CodeListing.Of(fileSystem, file, contents),
            FilePreviewKind.Bytes => FilePreview.Bytes(fileSystem, file, contents),
            FilePreviewKind.Text => new(FilePreviewKind.Text, FilePreview.AsText(fileSystem, file, contents)),
            _ => FilePreview.Of(fileSystem, file, contents)
        };
    }

    /// <summary>
    ///  Gets whether its file system says what processor its instructions are for.
    /// </summary>
    internal bool HasCode => CodeListing.Knows(Volume?.FileSystem ?? "", File ?? new(Name, Name, Type));

    /// <summary>
    ///  Gets whether this is a document though its name ends like an image's: a Model 100 document's ends in .DO too.
    /// </summary>
    /// <returns>Whether it is no image, and reads as text.</returns>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="InvalidDataException">It is too large to be an image.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    internal bool IsDocument() => Kind == MediaItemKind.Image && LocalPath is { } path && AsDocument(MediaImage.Open(path)) is not null;

    private FilePreview? AsDocument(MediaImage image)
    {
        FilePreview? preview = image.Volumes.Count == 0 ? FilePreview.Of("", new(Name, Name, Type), Contents()) : null;
        return preview?.Kind == FilePreviewKind.Text ? preview : null;
    }

    /// <summary>
    ///  Reads the file, or the start of a long one, as <see cref="Preview"/> shows it.
    /// </summary>
    /// <returns>The bytes.</returns>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="InvalidDataException">It is damaged.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    /// <exception cref="NotSupportedException">Its volume cannot read it.</exception>
    internal byte[] Contents()
    {
        if (Volume is not null && File is not null)
        {
            byte[] whole = Volume.Read(File.Path);
            return whole.Length <= LongestPreview ? whole : whole[..LongestPreview];
        }

        // An image as the window has changed it, though that is not saved.
        if (LocalPath is { } path && ImageEdits.Find(path) is { IsChanged: true } edit)
        {
            return edit.Bytes[..Math.Min(edit.Bytes.Length, LongestPreview)];
        }

        using FileStream local = new(
            LocalPath ?? throw new InvalidOperationException($"{Name} is nowhere."),
            FileMode.Open,
            FileAccess.Read,
            FileShare.ReadWrite | FileShare.Delete);

        byte[] start = new byte[Math.Min(local.Length, LongestPreview)];
        int read = local.ReadAtLeast(start, start.Length, throwOnEndOfStream: false);
        return start[..read];
    }
}
