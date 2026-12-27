// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A change of a detail in a library.
/// </summary>
/// <param name="Library">The library.</param>
/// <param name="Was">The detail as it was seen.</param>
/// <param name="Now">The detail as it is to be, or as it became.</param>
internal sealed record DetailChange(MediaLibrary Library, LibraryDetail Was, LibraryDetail Now)
{
    /// <summary>
    ///  Gets the change that takes this one back.
    /// </summary>
    internal DetailChange Back => new(Library, Now, Was);
}
