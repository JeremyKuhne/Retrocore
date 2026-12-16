// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A library outside the data folders that <c>locations.json</c> lists.
/// </summary>
/// <param name="Path">The library's folder.</param>
/// <param name="ReadOnly">Whether nothing is ever written into it.</param>
/// <param name="Read">The entry as it was read, for the keys this version does not know, or null for a new one.</param>
internal sealed record LibraryLocation(string Path, bool ReadOnly = false, JsonObject? Read = null)
{
    /// <summary>
    ///  Gets the entry as it is written.
    /// </summary>
    /// <returns>The entry.</returns>
    internal JsonObject ToJson() => Locations.Entry(Read, Path, "readOnly", ReadOnly);
}
