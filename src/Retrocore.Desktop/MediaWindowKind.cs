// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  Which of the two windows of media a <see cref="MediaWindow"/> is.
/// </summary>
internal enum MediaWindowKind
{
    /// <summary>
    ///  The media library: the libraries and their titles, to find, start, describe and sort.
    /// </summary>
    Library,

    /// <summary>
    ///  The image explorer: the files on disk, hard disk and tape images, and in local folders.
    /// </summary>
    Explorer,
}
