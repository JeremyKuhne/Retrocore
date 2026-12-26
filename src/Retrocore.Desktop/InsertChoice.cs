// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  What a drive's <b>Insert</b> offers: a file to look for, a library's image, or another library to add.
/// </summary>
/// <param name="File">The library's image, or null for the others.</param>
/// <param name="AddsLibrary">Whether it adds a library, rather than opening a file.</param>
internal sealed record InsertChoice(string? File, bool AddsLibrary = false)
{
    /// <summary>
    ///  Gets the item that looks for a file, first in the list.
    /// </summary>
    internal static QuickPickItem<InsertChoice> OpenFile { get; } = new()
    {
        Label = "Open File...",
        Description = "Browse for an image file",
        Icon = "folder-opened",
        Value = new(File: null),
    };

    /// <summary>
    ///  Gets the item that adds a library, last in the list.
    /// </summary>
    internal static QuickPickItem<InsertChoice> AddLibrary { get; } = new()
    {
        Label = "Add Library...",
        Description = "List a folder of disks and tapes here",
        Icon = "add",
        Last = true,
        Value = new(File: null, AddsLibrary: true),
    };

    /// <summary>
    ///  Gets all that a drive's Insert offers: a file, the libraries' images, and another library.
    /// </summary>
    /// <param name="formats">The drive's formats.</param>
    /// <param name="machine">The catalog's machine, or null for any.</param>
    /// <returns>The items; none when no library has an image for it, so a file is looked for at once.</returns>
    internal static IReadOnlyList<QuickPickItem<InsertChoice>> All(IEnumerable<string> formats, string? machine) =>
        FromLibraries(formats, machine) is { Count: > 0 } images ? [OpenFile, .. images, AddLibrary] : [];

    /// <summary>
    ///  Gets the libraries' images that a drive takes and a machine runs.
    /// </summary>
    /// <param name="formats">The drive's formats.</param>
    /// <param name="machine">The catalog's machine, or null for any.</param>
    /// <returns>The items, with the libraries' own order; none when no library has one.</returns>
    internal static IReadOnlyList<QuickPickItem<InsertChoice>> FromLibraries(IEnumerable<string> formats, string? machine)
    {
        JsonObject images = MediaLibraries.Images(new JsonObject
        {
            ["formats"] = new JsonArray([.. formats.Select(format => (JsonNode)format)]),
            ["machine"] = machine,
        });

        return [.. (images["images"] as JsonArray ?? []).OfType<JsonObject>().Select(Item).OfType<QuickPickItem<InsertChoice>>()];
    }

    /// <summary>
    ///  Gets a library's image as an item, as VS Code's Insert shows it: its title and side; its library and folder, so
    ///  typing a folder finds its images; and its publisher, year, tags and path.
    /// </summary>
    /// <param name="image">The image, as <see cref="MediaLibraries.Images"/> gives it.</param>
    /// <returns>The item, or null for an image with no file.</returns>
    internal static QuickPickItem<InsertChoice>? Item(JsonObject image)
    {
        if (Text(image["file"]) is not { } file) { return null; }
        string path = Text(image["path"]) ?? file;
        int slash = path.LastIndexOf('/');
        string? side = Text(image["sideName"]) ?? (Text(image["side"]) is { } number ? $"Side {number}" : null);
        string title = string.Join(": ", ((string?[])[Text(image["title"]) ?? path[(slash + 1)..], Text(image["subtitle"])]).OfType<string>());
        IEnumerable<string?> tags = image["tags"] is JsonArray list ? list.Select(Text) : [];
        string?[] detail = [Text(image["publisher"]) ?? Text(image["developer"]), Text(image["year"]), .. tags, path];
        return new()
        {
            Label = side is null ? title : $"{title} ({side})",
            Description = slash < 0 ? Text(image["library"]) : $"{Text(image["library"])} · {path[..slash]}",
            Detail = string.Join(" · ", detail.OfType<string>()),
            Icon = image["inCloud"]?.GetValueKind() == JsonValueKind.True ? "cloud" : null,
            Value = new(file),
        };
    }

    // A value as text, as a library's own items can give any of its keys any value.
    private static string? Text(JsonNode? value) => value?.GetValueKind() switch
    {
        JsonValueKind.String => value.GetValue<string>() is { Length: > 0 } text ? text : null,
        JsonValueKind.Number => value.ToJsonString(),
        _ => null,
    };
}
