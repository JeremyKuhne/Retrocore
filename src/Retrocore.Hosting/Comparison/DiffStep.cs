// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  Where the best alignment of two lists up to an element of each comes from.
/// </summary>
internal enum DiffStep : byte
{
    /// <summary>
    ///  The first list's element differs, and what is before it lined up.
    /// </summary>
    First,

    /// <summary>
    ///  The second's does.
    /// </summary>
    Second,

    /// <summary>
    ///  The two are the same.
    /// </summary>
    Both
}
