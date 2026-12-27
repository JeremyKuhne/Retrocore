// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What moving images, releases or titles changed in a library, which can be put back.
/// </summary>
/// <param name="Was">The titles as they were. One that is only in <paramref name="Now"/> is new.</param>
/// <param name="Now">The titles as they became. One that is only in <paramref name="Was"/> is gone.</param>
/// <param name="OrderWas">The ids of all of the library's titles in the order they had.</param>
/// <param name="Order">The ids in the order they have.</param>
internal sealed record TitlesChange(
    IReadOnlyList<JsonObject> Was,
    IReadOnlyList<JsonObject> Now,
    IReadOnlyList<string> OrderWas,
    IReadOnlyList<string> Order)
{
    /// <summary>
    ///  Gets the library's items that changed (<see cref="LibraryFile.Items"/>), by path, as they were and as they became,
    ///  null for none.
    /// </summary>
    internal IReadOnlyList<(string Path, JsonObject? Was, JsonObject? Now)> Items { get; init; } = [];

    /// <summary>
    ///  Gets the change that takes this one back.
    /// </summary>
    internal TitlesChange Back => new(Now, Was, Order, OrderWas)
    {
        Items = [.. Items.Select(item => (item.Path, item.Now, item.Was))]
    };
}
