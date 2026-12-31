// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What a line of a comparison shows.
/// </summary>
internal enum DiffLineKind : byte
{
    /// <summary>
    ///  A row that is the same on both sides, or a block's heading.
    /// </summary>
    Same,

    /// <summary>
    ///  Both sides of a row that differs, beside each other.
    /// </summary>
    Changed,

    /// <summary>
    ///  The first side's of a row that differs, inline.
    /// </summary>
    Removed,

    /// <summary>
    ///  The second side's.
    /// </summary>
    Added,

    /// <summary>
    ///  How many rows are hidden here that are the same.
    /// </summary>
    Hidden
}
