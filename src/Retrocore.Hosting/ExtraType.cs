// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What a file that goes with a library's titles is (<see cref="LibraryExtras"/>).
/// </summary>
internal enum ExtraType
{
    /// <summary>
    ///  Markdown.
    /// </summary>
    Text,

    /// <summary>
    ///  A PDF.
    /// </summary>
    Pdf,

    /// <summary>
    ///  A picture.
    /// </summary>
    Picture,
}
