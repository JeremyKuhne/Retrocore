// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Chd;

/// <summary>
///  What a hunk's entry in a CHD's map says of its bytes.
/// </summary>
internal enum ChdHunkKind
{
    /// <summary>
    ///  They are compressed.
    /// </summary>
    Compressed,

    /// <summary>
    ///  They are there as they are.
    /// </summary>
    Stored,

    /// <summary>
    ///  They are zeros, as they were never written.
    /// </summary>
    Zeros,

    /// <summary>
    ///  They are eight bytes, over and over.
    /// </summary>
    Repeated,

    /// <summary>
    ///  They are another hunk's.
    /// </summary>
    Same
}
