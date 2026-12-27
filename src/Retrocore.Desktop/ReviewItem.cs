// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A detail that a program filled in, which waits for someone to review it.
/// </summary>
/// <param name="Library">The library it is in.</param>
/// <param name="Detail">The detail.</param>
/// <param name="Name">What the entry it is of is called.</param>
/// <param name="Heading">What the detail is called.</param>
/// <param name="CanEdit">Whether it is one that can be typed, as what a start does is not.</param>
internal sealed record ReviewItem(MediaLibrary Library, LibraryDetail Detail, string Name, string Heading, bool CanEdit = true)
{
    /// <summary>
    ///  Gets whether it is the name of a title or a library, which always has one.
    /// </summary>
    internal bool MustStay { get; init; }

    /// <summary>
    ///  Gets what tells it from other rows.
    /// </summary>
    internal string Key => $"review/{Library.Root}/{Detail.Entry}/{Detail.Key}";
}
