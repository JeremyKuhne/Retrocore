// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Desktop;

/// <summary>
///  A file on one of two images that are compared.
/// </summary>
/// <param name="FileSystem">The image's file system.</param>
/// <param name="File">The file.</param>
/// <param name="Contents">Its bytes.</param>
internal sealed record ComparedFile(string FileSystem, MediaFile File, byte[] Contents)
{
    /// <summary>
    ///  Gets the address of its first byte.
    /// </summary>
    internal long Address => FilePreview.FirstAddress(FileSystem, File);

    /// <summary>
    ///  Makes one.
    /// </summary>
    /// <param name="fileSystem">The image's file system.</param>
    /// <param name="file">The file, or null when the image has none.</param>
    /// <param name="contents">Its bytes, or null when they can't be read.</param>
    /// <returns>The file, or null when either is.</returns>
    internal static ComparedFile? Of(string fileSystem, MediaFile? file, byte[]? contents) =>
        file is null || contents is null ? null : new(fileSystem, file, contents);

    /// <summary>
    ///  Makes its preview.
    /// </summary>
    /// <param name="kind">The form, or null for what its type says.</param>
    /// <returns>The preview.</returns>
    internal FilePreview Preview(FilePreviewKind? kind)
    {
        byte[] start = Contents.Length <= MediaItem.LongestPreview ? Contents : Contents[..MediaItem.LongestPreview];
        return kind switch
        {
            FilePreviewKind.Code => CodeListing.Of(FileSystem, File, start),
            FilePreviewKind.Text => new(FilePreviewKind.Text, FilePreview.AsText(FileSystem, File, start)),
            _ => FilePreview.Of(FileSystem, File, start)
        };
    }
}
