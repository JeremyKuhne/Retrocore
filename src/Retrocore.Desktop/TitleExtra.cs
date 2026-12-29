// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A cheat sheet, manual or picture that goes with a library's title.
/// </summary>
/// <param name="Library">The library.</param>
/// <param name="Extra">What the library says of it.</param>
/// <param name="Edition">The release that it is of, where a title has several, or null.</param>
internal sealed record TitleExtra(MediaLibrary Library, JsonObject Extra, string? Edition)
{
    /// <summary>
    ///  Gets its kind, such as <see cref="LibraryExtras.CheatSheet"/>.
    /// </summary>
    internal string Kind => LibraryTitles.Text(Extra, "kind") ?? "";

    /// <summary>
    ///  Gets whether it is the picture chosen to show the title by.
    /// </summary>
    internal bool IsCover => Extra[ExtraEdits.Cover] is JsonValue value && value.TryGetValue(out bool isCover) && isCover;

    /// <summary>
    ///  Gets its path inside the library.
    /// </summary>
    internal string Path => LibraryTitles.Text(Extra, "path") ?? "";

    /// <summary>
    ///  Gets the type of its file by its name, or null for one that is not shown.
    /// </summary>
    internal ExtraType? Type => LibraryExtras.TypeOf(Path);

    /// <summary>
    ///  Gets its name, with its release's where the title has several.
    /// </summary>
    internal string Name => Edition is null ? LibraryExtras.NameOf(Extra) : $"{LibraryExtras.NameOf(Extra)}, {Edition}";

    /// <summary>
    ///  Finds what goes with a title and its releases.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="title">The title.</param>
    /// <returns>Those that are shown, the title's own first.</returns>
    internal static IReadOnlyList<TitleExtra> Of(MediaLibrary library, JsonObject title)
    {
        List<JsonObject> releases = [.. LibraryTitles.Releases(title)];
        return
        [
            .. LibraryTitles.Extras(title).Select(extra => new TitleExtra(library, extra, Edition: null))
                .Concat(releases.SelectMany(release => LibraryTitles.Extras(release)
                    .Select(extra => new TitleExtra(library, extra, releases.Count == 1 ? null : LibraryTitles.Edition(release)))))
                .Where(extra => extra.Type is not null)
        ];
    }

    /// <summary>
    ///  Picks the picture that a title is known by: the one chosen, its box, or else a screen, a label or a map.
    /// </summary>
    /// <param name="extras">What goes with the title.</param>
    /// <returns>The picture, or null when it has none.</returns>
    internal static TitleExtra? PictureOf(IReadOnlyList<TitleExtra> extras) => PicturesOf(extras).FirstOrDefault();

    /// <summary>
    ///  Gets a title's pictures, the one it is known by first.
    /// </summary>
    /// <param name="extras">What goes with the title.</param>
    /// <returns>The pictures.</returns>
    internal static IReadOnlyList<TitleExtra> PicturesOf(IReadOnlyList<TitleExtra> extras) =>
    [
        .. extras.Where(extra => extra.Type == ExtraType.Picture).OrderBy(extra => extra.IsCover ? -1 : extra.Kind switch
        {
            "box" => 0,
            "screenshot" => 1,
            "label" => 2,
            "map" => 3,
            _ => 4,
        })
    ];

    /// <summary>
    ///  Finds its file, once it is checked to be what the library says. It reads the file, so not on the UI thread.
    /// </summary>
    /// <returns>The file's full path.</returns>
    /// <exception cref="IOException">It is missing, a link, not what it says, or cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    internal string Find() => new LibraryExtras(Library).FileOf(Extra);
}
