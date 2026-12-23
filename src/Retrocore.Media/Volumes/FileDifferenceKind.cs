// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  How a file differs between two volumes.
/// </summary>
public enum FileDifferenceKind
{
    /// <summary>
    ///  Only the first volume has it.
    /// </summary>
    OnlyFirst,

    /// <summary>
    ///  Only the second volume has it.
    /// </summary>
    OnlySecond,

    /// <summary>
    ///  Both have it, and it is not the same on both.
    /// </summary>
    Changed,

    /// <summary>
    ///  The second volume has the same contents under another name.
    /// </summary>
    Renamed
}
