// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  How a comparison is laid out.
/// </summary>
internal enum DiffLayout : byte
{
    /// <summary>
    ///  Both sides beside each other.
    /// </summary>
    Both,

    /// <summary>
    ///  In one column, with each difference's first side over its second.
    /// </summary>
    Inline,

    /// <summary>
    ///  Only the first side.
    /// </summary>
    Left,

    /// <summary>
    ///  Only the second side.
    /// </summary>
    Right
}
