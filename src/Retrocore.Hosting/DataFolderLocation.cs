// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A data folder <c>locations.json</c> lists.
/// </summary>
/// <param name="Path">The folder.</param>
/// <param name="IsDefault">
///  Whether it is the default data folder, where new machines are to go unless <c>RETROCORE_DATA_FOLDER</c> names another.
/// </param>
/// <param name="Read">The entry as it was read, for the keys this version does not know, or null for a new one.</param>
internal sealed record DataFolderLocation(string Path, bool IsDefault = false, JsonObject? Read = null)
{
    /// <summary>
    ///  Gets the entry as it is written.
    /// </summary>
    /// <returns>The entry.</returns>
    internal JsonObject ToJson() => Locations.Entry(Read, Path, "default", IsDefault);
}
