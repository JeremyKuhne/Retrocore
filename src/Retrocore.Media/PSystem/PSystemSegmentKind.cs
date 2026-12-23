// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  What a segment of a p-System IV.0 code file is, from its segment dictionary.
/// </summary>
public enum PSystemSegmentKind
{
    /// <summary>
    ///  Nothing: the dictionary's slot is empty.
    /// </summary>
    None = 0,

    /// <summary>
    ///  A program's outer segment.
    /// </summary>
    Program = 1,

    /// <summary>
    ///  A unit's outer segment.
    /// </summary>
    Unit = 2,

    /// <summary>
    ///  A segment procedure of a program or unit.
    /// </summary>
    Procedure = 3,

    /// <summary>
    ///  Assembled code, not linked to a program or unit yet.
    /// </summary>
    Separate = 4
}
