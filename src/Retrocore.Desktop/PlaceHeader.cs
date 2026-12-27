// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  What is shown over a place's list: a library or a title, and what can be done with it.
/// </summary>
/// <param name="Title">Its name.</param>
/// <param name="Detail">What it is, in a line.</param>
/// <param name="Folder">Its folder, which Show Folder opens, or null for no such button.</param>
/// <param name="Starts">Whether the selected row can be started, with a Start button.</param>
/// <param name="Note">What to know before starting it, or null.</param>
/// <param name="Entry">The title, whose machines Continue goes back to, or null.</param>
/// <param name="Adds">
///  Whether <paramref name="Folder"/> is a library that images can be added to, with an Add Images button.
/// </param>
/// <param name="Reviews">Whether the selected rows are details to review, with buttons that do so.</param>
internal sealed record PlaceHeader(string Title, string Detail, string? Folder = null, bool Starts = false, string? Note = null, TitleEntry? Entry = null, bool Adds = false, bool Reviews = false)
{
    /// <summary>
    ///  Gets the title whose details Edit Details changes, or null for no such button.
    /// </summary>
    internal LibraryEntry? Edits { get; init; }

    /// <summary>
    ///  Gets the drive that the title selected is inserted in, or null for no such button.
    /// </summary>
    internal DriveFit? InsertsIn { get; init; }

    /// <summary>
    ///  Gets the cheat sheets, manuals and pictures that go with it, which open from here.
    /// </summary>
    internal IReadOnlyList<TitleExtra> Extras { get; init; } = [];

    /// <summary>
    ///  Gets the library that Make Pack makes a pack of, or null for no such button.
    /// </summary>
    internal MediaLibrary? Packs { get; init; }

    /// <summary>
    ///  Gets the library whose missing images Find Missing Images looks for, or null for no such button.
    /// </summary>
    internal MediaLibrary? Lacks { get; init; }

    /// <summary>
    ///  Gets the library that is a .zip file, which an Extract button extracts and another replaces, or null for no such button.
    /// </summary>
    internal MediaLibrary? Extracts { get; init; }
}
