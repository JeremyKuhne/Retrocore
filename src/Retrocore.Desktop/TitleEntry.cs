// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  What a row of the media window is of in a library: a title, or one release of it.
/// </summary>
/// <param name="Library">The library.</param>
/// <param name="Title">The title.</param>
/// <param name="Release">The release, or null for the whole title.</param>
internal sealed record TitleEntry(MediaLibrary Library, JsonObject Title, JsonObject? Release)
{
    /// <summary>
    ///  Gets how the release starts, where that was looked for.
    /// </summary>
    internal LibraryStart? Start { get; init; }

    /// <summary>
    ///  Gets the machines started from it before, the last used first.
    /// </summary>
    internal IReadOnlyList<StartedMachine> Machines { get; init; } = [];

    /// <summary>
    ///  Gets the title's name.
    /// </summary>
    internal string Name => LibraryTitles.Text(Title, "name") ?? "";

    /// <summary>
    ///  Gets the title's name with its release's, for one release or a title with one.
    /// </summary>
    internal string Label => One is { } release ? $"{Name}, {Edition(release)}" : Name;

    /// <summary>
    ///  Gets the platforms of the title's releases, each once.
    /// </summary>
    internal IEnumerable<string> Platforms =>
        LibraryTitles.Releases(Title).Select(release => LibraryTitles.Text(release, "platform")).OfType<string>().Distinct();

    /// <summary>
    ///  Opens the title's page.
    /// </summary>
    /// <returns>The place.</returns>
    internal TitleLocation Open() => new(Library.Root, Library.Name, LibraryTitles.Text(Title, "id") ?? "", Name);

    /// <summary>
    ///  Works out how the release starts, as its library is now. It reads the library, so not on the UI thread.
    /// </summary>
    /// <param name="start">Which of its starts, by name, or null for its first.</param>
    /// <returns>How it starts.</returns>
    /// <exception cref="ArgumentException">The title has several releases, or it cannot start.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">A file is gone or cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read.</exception>
    internal LibraryStart Starting(string? start)
    {
        string release = Startable ?? throw new ArgumentException($"{Name} has several releases.");
        return new LibraryEditor(Library).Starting(release, start, RetrocorePlaces.Current.LocalData, file => file) with
        {
            Title = new(Library.Name, LibraryTitles.Text(Title, "id") ?? "", release, start)
        };
    }

    /// <summary>
    ///  Gets one of the title's releases.
    /// </summary>
    /// <param name="id">The release's id.</param>
    /// <returns>It, or null when the title has none of that id.</returns>
    internal TitleEntry? ReleaseOf(string id) => LibraryTitles.Releases(Title)
        .FirstOrDefault(release => string.Equals(LibraryTitles.Text(release, "id"), id, StringComparison.OrdinalIgnoreCase)) is { } found
            ? this with
            {
                Release = found,
                Start = null,
                Machines = [.. Machines.Where(machine => string.Equals(machine.Title.Release, id, StringComparison.OrdinalIgnoreCase))]
            }

            : null;

    /// <summary>
    ///  Gets the id of the release that is started, or null for a title with several, which opens to choose one.
    /// </summary>
    internal string? Startable => One is { } release ? LibraryTitles.Text(release, "id") : null;

    /// <summary>
    ///  Gets what tells it from every other title and release.
    /// </summary>
    internal string Key => Release is null
        ? KeyOf(Library.Root, LibraryTitles.Text(Title, "id"))
        : KeyOfRelease(Library.Root, LibraryTitles.Text(Release, "id"));

    private JsonObject? One => Release ?? (LibraryTitles.Releases(Title).ToList() is [{ } only] ? only : null);

    /// <summary>
    ///  Gets the names of the release's starts, when it has more than one to choose from.
    /// </summary>
    internal IReadOnlyList<string> Starts => (One is not { } release ? [] : LibraryTitles.Starts(release)
        .Select(start => LibraryTitles.Text(start, "name"))
        .OfType<string>()
        .ToList()) is { Count: > 1 } several ? several : [];

    /// <summary>
    ///  Gets a title's <see cref="Key"/>.
    /// </summary>
    /// <param name="root">Its library's folder.</param>
    /// <param name="id">Its id.</param>
    /// <returns>The key.</returns>
    internal static string KeyOf(string root, string? id) => $"title/{root}/{id}";

    /// <summary>
    ///  Gets a release's <see cref="Key"/>.
    /// </summary>
    /// <param name="root">Its library's folder.</param>
    /// <param name="id">Its id.</param>
    /// <returns>The key.</returns>
    internal static string KeyOfRelease(string root, string? id) => $"release/{root}/{id}";

    /// <summary>
    ///  Gets a release's name as a person knows it, such as <c>Commodore 64, 1.1</c>.
    /// </summary>
    /// <param name="release">The release.</param>
    /// <returns>Its platform and its own name, of which it can lack either.</returns>
    internal static string Edition(JsonObject release)
    {
        string edition = string.Join(", ", new[]
        {
            LibraryTitles.Text(release, "platform"), LibraryTitles.Text(release, "name")
        }

            .Where(part => !string.IsNullOrEmpty(part)));

        return edition.Length == 0 ? "Release" : edition;
    }

    /// <summary>
    ///  Gets who published a title and when, such as <c>Infocom, 1980</c>.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <returns>What is known of the two; empty for neither.</returns>
    internal static string By(JsonObject title) => string.Join(", ", new[]
    {
        LibraryTitles.Text(title, "publisher") ?? LibraryTitles.Text(title, "developer"),
        title["year"]?.ToString()
    }.Where(part => !string.IsNullOrEmpty(part)));

    /// <summary>
    ///  Says all that the library does, for the preview.
    /// </summary>
    /// <returns>The details, a line each.</returns>
    internal string Describe()
    {
        List<string> lines = [Name];
        Add(lines, Title, "");
        lines.Add($"Library: {Library.Name}");
        foreach (JsonObject release in Release is null ? LibraryTitles.Releases(Title) : [Release])
        {
            lines.Add("");
            lines.Add(Edition(release));
            Add(lines, release, "  ");
            foreach (JsonObject image in LibraryTitles.Images(release))
            {
                string place = LibraryTitles.Place(image) is { } label ? $"{label}: " : "";
                lines.Add($"  {place}{LibraryTitles.Text(image, "path")}{(image["missing"] is null ? "" : "  (missing)")}");
            }
        }

        if (Start is { } start)
        {
            lines.Add("");
            lines.Add($"Starts on: {start.Machine.Label}");
            string typed = string.Join(", ", (start.Script?.Steps ?? []).Select(step => step.Text?.Trim()).Where(text => !string.IsNullOrEmpty(text)));
            if (typed.Length != 0) { lines.Add($"Types: {typed}"); }
        }

        return string.Join(Environment.NewLine, lines);
    }

    private static void Add(List<string> lines, JsonObject entry, string indent)
    {
        foreach ((string key, string label) in s_said)
        {
            string value = entry[key] is JsonArray several ? string.Join(", ", LibraryTitles.Texts(several)) : entry[key]?.ToString() ?? "";
            if (value.Length != 0) { lines.Add($"{indent}{label}: {value}"); }
        }

        int toReview = LibraryEditor.Unreviewed(entry).Count();
        if (toReview != 0) { lines.Add($"{indent}{toReview} {(toReview == 1 ? "detail" : "details")} to review"); }
    }

    private static readonly (string Key, string Label)[] s_said =
    [
        ("publisher", "Publisher"), ("developer", "Developer"), ("year", "Year"), ("kind", "Kind"), ("version", "Version"),
        ("language", "Language"), ("system", "Needs"), ("tags", "Tags"), ("notes", "Notes"), ("origin", "From"), ("rights", "Rights")
    ];
}
