// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The column a list in the media window is sorted by.
/// </summary>
internal enum MediaSort
{
    /// <summary>
    ///  The place's own order: a disk's directory order, a local folder's names.
    /// </summary>
    None,

    /// <summary>
    ///  By name.
    /// </summary>
    Name,

    /// <summary>
    ///  By type.
    /// </summary>
    Type,

    /// <summary>
    ///  By length.
    /// </summary>
    Size,

    /// <summary>
    ///  By address or time.
    /// </summary>
    Detail
}
