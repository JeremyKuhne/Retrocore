// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  Where the image explorer's box finds what is typed in it.
/// </summary>
internal enum FindWhere
{
    /// <summary>
    ///  In the names of files.
    /// </summary>
    Names,

    /// <summary>
    ///  In what files hold too, as text and BASIC listings.
    /// </summary>
    Files,

    /// <summary>
    ///  In every sector of the disk, as text.
    /// </summary>
    SectorText,

    /// <summary>
    ///  In every sector of the disk, as bytes in hex.
    /// </summary>
    SectorBytes
}
