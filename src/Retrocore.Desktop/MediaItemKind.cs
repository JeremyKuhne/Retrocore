// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What a row of the media window's lists is.
/// </summary>
internal enum MediaItemKind
{
    /// <summary>
    ///  A local folder, or a directory on a volume.
    /// </summary>
    Folder,

    /// <summary>
    ///  A volume of an image that has several.
    /// </summary>
    Volume,

    /// <summary>
    ///  A local file that may be an image, by its extension.
    /// </summary>
    Image,

    /// <summary>
    ///  A title of a library.
    /// </summary>
    Title,

    /// <summary>
    ///  A release of a library's title.
    /// </summary>
    Release,

    /// <summary>
    ///  A detail in a library that waits to be reviewed.
    /// </summary>
    Detail,

    /// <summary>
    ///  Any other file.
    /// </summary>
    File
}
