// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A place in the list of those ROMs are looked for in: a folder, a file, or Retrocore's SDK.
/// </summary>
/// <param name="Path">The folder's or file's full path, or null for Retrocore's SDK.</param>
/// <param name="IsOn">Whether it is looked in.</param>
internal sealed record RomPlace(string? Path, bool IsOn = true)
{
    /// <summary>
    ///  What stands for Retrocore's SDK where a folder's path would be.
    /// </summary>
    internal const string SdkKey = "sdk";

    /// <summary>
    ///  Gets what the place is known by in its list: its path, or <see cref="SdkKey"/>.
    /// </summary>
    internal string Key => Path ?? SdkKey;

    /// <summary>
    ///  Gets the place as it is kept.
    /// </summary>
    /// <returns>
    ///  <c>{ "path": "D:\\ROMs" }</c> or <c>{ "sdk": true }</c>, with <c>"off": true</c> when it is off.
    /// </returns>
    internal JsonObject ToJson()
    {
        JsonObject place = Path is null ? new() { ["sdk"] = true } : new() { ["path"] = Path };
        if (!IsOn) { place["off"] = true; }
        return place;
    }

    /// <summary>
    ///  Reads a list of places. Retrocore's SDK is last in one that doesn't have it.
    /// </summary>
    /// <param name="list">The list, or null for a new one.</param>
    /// <returns>The places. What isn't one is left out.</returns>
    internal static List<RomPlace> Read(JsonArray? list)
    {
        List<RomPlace> places = [];
        foreach (JsonNode? node in list ?? [])
        {
            // A value of another kind, as in a file changed by hand, counts as none.
            JsonObject? entry = node as JsonObject;
            bool isOn = !IsSet(entry, "off");
            string? path = entry?["path"] is JsonValue value && value.TryGetValue(out string? text) ? text : null;
            if (IsSet(entry, "sdk")) { places.Add(new(Path: null, isOn)); }
            else if (path is not null && System.IO.Path.IsPathFullyQualified(path)) { places.Add(new(path, isOn)); }
        }

        if (places.All(place => place.Path is not null)) { places.Add(new(Path: null)); }
        return [.. places.DistinctBy(place => place.Key)];

        static bool IsSet(JsonObject? entry, string key) => entry?[key] is JsonValue value && value.TryGetValue(out bool isSet) && isSet;
    }
}
