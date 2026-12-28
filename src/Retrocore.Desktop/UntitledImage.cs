// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  An image of a library that is in no title.
/// </summary>
/// <param name="Library">The library.</param>
/// <param name="Image">The image, as <see cref="UntitledImages.Of"/> gives it.</param>
/// <param name="Platform">The platform it is most likely for, or null.</param>
internal sealed record UntitledImage(MediaLibrary Library, JsonObject Image, string? Platform)
{
    /// <summary>
    ///  Gets the image's folder inside the library, which is empty at its top.
    /// </summary>
    internal string Folder => Path.GetDirectoryName(Image.String("path"))?.Replace('\\', '/') ?? "";

    /// <summary>
    ///  Gets what the image says it holds, such as <c>DOS 3.3, volume 254</c>, or null.
    /// </summary>
    internal string? Holds => Image.String("fileSystem") is not { } system
        ? null
        : LibraryTitles.Text(Image, "volume") is { } volume ? $"{system}, volume {volume}" : system;

    /// <summary>
    ///  Gets whether it can be sorted into a title: its library can be changed, and its bytes are here.
    /// </summary>
    internal bool CanSort => Image["inCloud"] is null && !LibraryFolders.IsReadOnly(Library.Root);
}
