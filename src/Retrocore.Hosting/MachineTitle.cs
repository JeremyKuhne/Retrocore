// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The library's title that a machine was started from, which its <see cref="MachineFile"/> keeps so that the title can
///  lead back to it.
/// </summary>
/// <remarks>
///  <para>
///   The ids are what finds the title again, in whichever library has it: a library renamed, copied or packed keeps
///   them. The library's name is for people who read the file.
///  </para>
///  <code>
///   "title": { "library": "Games", "id": "…", "release": "…", "start": "Two drives" }
///  </code>
/// </remarks>
/// <param name="Library">The library's name.</param>
/// <param name="Id">The title's id.</param>
/// <param name="Release">The release's id.</param>
/// <param name="Start">The name of the release's start, or null for its first.</param>
internal sealed record MachineTitle(string Library, string Id, string Release, string? Start)
{
    /// <summary>
    ///  The machine file's key for it.
    /// </summary>
    internal const string Key = "title";

    /// <summary>
    ///  Reads a machine file's title.
    /// </summary>
    /// <param name="value">What the file has.</param>
    /// <returns>The title, or null for none or for what names no title and release.</returns>
    internal static MachineTitle? Read(JsonNode? value) =>
        Text(value, "id") is { } id && Text(value, "release") is { } release
            ? new(Text(value, "library") ?? "", id, release, Text(value, "start"))
            : null;

    /// <summary>
    ///  Gets it as a machine file has it.
    /// </summary>
    /// <returns>A new object.</returns>
    internal JsonObject ToJson()
    {
        JsonObject title = new() { ["library"] = Library, ["id"] = Id, ["release"] = Release };
        if (Start is not null) { title["start"] = Start; }
        return title;
    }

    // A value of another kind is no reason not to have the machine.
    private static string? Text(JsonNode? value, string key) =>
        value is JsonObject title && title[key] is JsonValue text && text.TryGetValue(out string? given) ? given : null;
}
