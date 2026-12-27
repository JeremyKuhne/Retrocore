// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A detail of an entry in a library's file, with where it is from.
/// </summary>
/// <param name="Entry">The id of the title, release, image or start, or null for the library itself.</param>
/// <param name="Key">The detail's key, such as <c>year</c>.</param>
/// <param name="Value">What it is, or null when the entry has none.</param>
/// <param name="Source">
///  Its entry in <c>sources</c>: where it was found, and whether someone accepted it. Null for a person's own.
/// </param>
internal sealed record LibraryDetail(string? Entry, string Key, JsonNode? Value, JsonNode? Source)
{
    /// <summary>
    ///  Gets the value as a person reads and types it, with commas between the parts of a list.
    /// </summary>
    internal string Text => Value switch
    {
        null => "",
        JsonArray list => string.Join(", ", list.Select(each => each?.ToString())),
        _ => Value.ToString()
    };

    /// <summary>
    ///  Gets where it was found, or null.
    /// </summary>
    internal string? From => (Source as JsonObject)?["from"]?.ToString();

    /// <summary>
    ///  Gives the detail as someone accepted it.
    /// </summary>
    /// <returns>The detail, which no longer waits to be reviewed.</returns>
    internal LibraryDetail Accepted()
    {
        // The source of a value that is gone says nothing.
        JsonNode? source = Value is null ? null : Source?.DeepClone();
        if (source is JsonObject said) { said["reviewed"] = true; }
        return this with { Source = source };
    }

    /// <summary>
    ///  Gets whether another has the same value and source.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>True when they are the same.</returns>
    internal bool IsAs(LibraryDetail other) => JsonNode.DeepEquals(Value, other.Value) && JsonNode.DeepEquals(Source, other.Source);
}
