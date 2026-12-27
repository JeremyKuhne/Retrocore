// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A title, a release or an image of a library, whose details can be changed.
/// </summary>
/// <param name="Library">The library.</param>
/// <param name="Entry">The entry in its file.</param>
/// <param name="Keys">The details that it can have.</param>
/// <param name="Name">What to call it.</param>
internal sealed record LibraryEntry(MediaLibrary Library, JsonObject Entry, IReadOnlyList<string> Keys, string Name)
{
    /// <summary>
    ///  Gets whether it always has a name, as a title does.
    /// </summary>
    internal bool MustHaveName => ReferenceEquals(Keys, LibraryTitles.TitleKeys);

    /// <summary>
    ///  Gets the details it can have, by key, those that it has none of too.
    /// </summary>
    internal IEnumerable<LibraryDetail> Details => Keys.Select(key => LibraryEditor.DetailOf(Entry, LibraryTitles.Text(Entry, "id"), key));
}
