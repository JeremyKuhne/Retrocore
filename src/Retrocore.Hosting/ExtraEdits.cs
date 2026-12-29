// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Changes the cheat sheets, manuals and pictures that a library's titles have already.
/// </summary>
internal static class ExtraEdits
{
    /// <summary>
    ///  The key of the picture that a title is shown by, which is true.
    /// </summary>
    internal const string Cover = "cover";

    /// <summary>
    ///  Finds one in the title that has it.
    /// </summary>
    /// <param name="titles">The titles.</param>
    /// <param name="id">Its id.</param>
    /// <returns>The title, what has it, which is the title or a release, and itself; or null when it is gone.</returns>
    internal static (JsonObject Title, JsonObject Owner, JsonObject Extra)? Find(IEnumerable<JsonObject> titles, string id)
    {
        foreach (JsonObject title in titles)
        {
            foreach (JsonObject owner in LibraryTitles.Releases(title).Prepend(title))
            {
                if (LibraryTitles.Extras(owner).FirstOrDefault(extra => LibraryTitles.Text(extra, "id") == id) is { } found)
                {
                    return (title, owner, found);
                }
            }
        }

        return null;
    }

    /// <summary>
    ///  Says what a picture is of.
    /// </summary>
    /// <param name="file">The library's file.</param>
    /// <param name="id">The picture's id.</param>
    /// <param name="kind">The kind, one of <see cref="LibraryExtras.Kinds"/> that a picture can be.</param>
    /// <exception cref="ArgumentException">It is not in the library any more.</exception>
    internal static void SetKind(LibraryFile file, string id, string kind) => Existing(file, id).Extra["kind"] = kind;

    /// <summary>
    ///  Sets its notes, as a person's own.
    /// </summary>
    /// <param name="file">The library's file.</param>
    /// <param name="id">Its id.</param>
    /// <param name="notes">The notes, or null for none.</param>
    /// <exception cref="ArgumentException">It is not in the library any more.</exception>
    internal static void SetNotes(LibraryFile file, string id, string? notes) =>
        LibraryEditor.Give(Existing(file, id).Extra, "notes", notes, source: null);

    /// <summary>
    ///  Moves it between a title and its releases.
    /// </summary>
    /// <param name="file">The library's file.</param>
    /// <param name="id">Its id.</param>
    /// <param name="release">The release's id, or null for the title, which is all of them.</param>
    /// <exception cref="ArgumentException">It or the release is not in the library any more.</exception>
    internal static void Move(LibraryFile file, string id, string? release)
    {
        (JsonObject title, JsonObject owner, JsonObject extra) = Existing(file, id);
        JsonObject into = release is null
            ? title
            : LibraryTitles.Releases(title).FirstOrDefault(each => LibraryTitles.Text(each, "id") == release)
                ?? throw new ArgumentException("The release is not in the library any more.");

        if (into == owner) { return; }
        Take(owner, extra);
        LibraryEditor.ListIn(into, "extras").Add((JsonNode)extra);
    }

    /// <summary>
    ///  Makes a picture the one that its title is shown by.
    /// </summary>
    /// <param name="file">The library's file.</param>
    /// <param name="id">The picture's id.</param>
    /// <exception cref="ArgumentException">It is not in the library any more.</exception>
    internal static void ShowFirst(LibraryFile file, string id)
    {
        (JsonObject title, _, JsonObject extra) = Existing(file, id);
        foreach (JsonObject other in LibraryTitles.AllExtras(title)) { other.Remove(Cover); }
        extra[Cover] = true;
    }

    /// <summary>
    ///  Takes it out of its title. Its file stays in the library's folder.
    /// </summary>
    /// <param name="file">The library's file.</param>
    /// <param name="id">Its id.</param>
    /// <exception cref="ArgumentException">It is not in the library any more.</exception>
    internal static void Remove(LibraryFile file, string id)
    {
        (_, JsonObject owner, JsonObject extra) = Existing(file, id);
        Take(owner, extra);
    }

    private static (JsonObject Title, JsonObject Owner, JsonObject Extra) Existing(LibraryFile file, string id) =>
        Find(file.Titles, id) ?? throw new ArgumentException("It is not in the library any more.");

    private static void Take(JsonObject owner, JsonObject extra)
    {
        JsonArray list = LibraryEditor.ListIn(owner, "extras");
        list.Remove(extra);
        if (list.Count == 0) { owner.Remove("extras"); }
    }
}
