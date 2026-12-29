// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's own folder, its machine file's, as media's actions use it: where a disk from an archive is saved as the
///  machine's own copy, and which copies the machine has of which images.
/// </summary>
/// <remarks>
///  <para>
///   The machine file keeps the copies beside its media, as <c>copies</c>: each copy's <c>path</c> in the machine's
///   folder, and the image it was made <c>of</c>, as the file refers to a library's image. They stay when the disk leaves
///   its drive, so side 1 put in again is the machine's side 1, with what was saved on it. An archive whose name another
///   library has is named by the image's full path instead:
///  </para>
///  <code>
///   "copies": [
///     { "path": "Disks/quest 1.dsk", "of": { "library": "Games", "path": "Quest/quest 1.dsk", "sha256": "…" } }
///   ]
///  </code>
/// </remarks>
internal sealed class MachineHome
{
    /// <summary>
    ///  The key of a machine's saved state that holds its copies.
    /// </summary>
    internal const string Key = "copies";

    private readonly JsonArray _copies;

    // Whether the machine's state has a list, which is then kept when it empties, so it is not taken for one unknown.
    private bool _listed;

    /// <summary>
    ///  Initializes a machine's folder.
    /// </summary>
    /// <param name="folder">The folder's full path.</param>
    /// <param name="state">The machine's saved state, whose copies it has, or null.</param>
    internal MachineHome(string folder, JsonObject? state)
    {
        Folder = folder;
        _copies = state?[Key] is JsonArray copies ? (JsonArray)copies.DeepClone() : [];
        _listed = _copies.Count != 0;
    }

    /// <summary>
    ///  Gets the folder's full path.
    /// </summary>
    internal string Folder { get; }

    /// <summary>
    ///  Gets the copies as the machine's state keeps them, or null when it never had one.
    /// </summary>
    internal JsonArray? Copies => _listed ? (JsonArray)_copies.DeepClone() : null;

    /// <summary>
    ///  Gets a path for a new copy of an image: under the image's name, numbered when that is taken, in the folder's
    ///  <c>Tapes</c> or <c>Disks</c>.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="tape">Whether it is a tape's.</param>
    /// <returns>The full path, where there is no file.</returns>
    internal string NewPath(string image, bool tape) => FreePath(Path.Join(Folder, tape ? "Tapes" : "Disks"), Path.GetFileName(image));

    /// <summary>
    ///  Gets a file's path in a folder, with a number when its name is taken.
    /// </summary>
    /// <param name="folder">The folder, which need not be there.</param>
    /// <param name="name">The file's name.</param>
    /// <returns>The path, where there is neither a file nor a folder.</returns>
    internal static string FreePath(string folder, string name)
    {
        string path = Path.Join(folder, name);
        for (int number = 2; File.Exists(path) || Directory.Exists(path); number++)
        {
            path = Path.Join(folder, $"{Path.GetFileNameWithoutExtension(name)} {number}{Path.GetExtension(name)}");
        }

        return path;
    }

    /// <summary>
    ///  Keeps that an image just written in the folder is the machine's copy of an image in an archive, or of what
    ///  another of its copies is a copy of, and no longer of any other. One outside the folder, and one of an image in
    ///  no archive, is not kept.
    /// </summary>
    /// <param name="copy">The copy's full path.</param>
    /// <param name="original">The full path of the image it was made of, or null for none.</param>
    /// <param name="sha256">The SHA-256 of that image as it was read.</param>
    internal void Add(string copy, string? original, string? sha256)
    {
        if (MediaLibrary.Inside(Folder, copy) is not { } inside) { return; }
        JsonObject? of = original is null ? null : Reference(original);
        if (of is not null)
        {
            of["sha256"] = sha256;
        }
        else if (original is not null && MediaLibrary.Inside(Folder, original) is { } earlier)
        {
            of = (JsonObject?)_copies.LastOrDefault(known => string.Equals(PathOf(known), earlier, LaunchMedia.PathComparison))?["of"]?.DeepClone();
        }

        // The file at a path is one image's copy: one written over another's copy takes its place.
        for (int index = _copies.Count - 1; index >= 0; index--)
        {
            if (string.Equals(PathOf(_copies[index]), inside, LaunchMedia.PathComparison)) { _copies.RemoveAt(index); }
        }

        if (of is null) { return; }
        _listed = true;
        _copies.Add((JsonNode)new JsonObject { ["path"] = inside, ["of"] = of });
    }

    /// <summary>
    ///  Finds the machine's copy of an image: the newest that is still there.
    /// </summary>
    /// <param name="original">The image's full path.</param>
    /// <returns>The copy's full path, or null for none.</returns>
    internal string? CopyOf(string original)
    {
        if (_copies.Count == 0 || Reference(original) is not { } of) { return null; }
        string? full = MediaLibraries.InArchive(original) is { } found ? found.Archive.FullPathOf(found.Inside) : null;
        for (int index = _copies.Count - 1; index >= 0; index--)
        {
            if (_copies[index]?["of"] is JsonObject made
                && Same(made, of, "library", StringComparison.OrdinalIgnoreCase)
                && (Same(made, of, "path", LaunchMedia.PathComparison) || WasAt(made, of))
                && PathOf(_copies[index]) is { } inside
                && MediaReferences.IsRelative(inside)
                && Path.GetFullPath(Path.Join(Folder, MediaReferences.Separated(inside))) is { } copy
                && File.Exists(copy))
            {
                return copy;
            }
        }

        return null;

        bool WasAt(JsonObject made, JsonObject of) => full is not null
            && made.String("path") is { } was
            && of.String("path") is { } now
            && PackedImage.WasAt(was, now, full);
    }

    /// <summary>
    ///  Finds what one of the machine's copies is a copy of.
    /// </summary>
    /// <param name="copy">The copy's full path.</param>
    /// <returns>
    ///  The image's <c>library</c> and its <c>path</c> inside it, or its full <c>path</c> alone, or null for a file that
    ///  is no such copy.
    /// </returns>
    internal JsonObject? OriginalOf(string copy) => MediaLibrary.Inside(Folder, copy) is { } inside
        ? (JsonObject?)_copies.LastOrDefault(known => string.Equals(PathOf(known), inside, LaunchMedia.PathComparison))?["of"]?.DeepClone()
        : null;

    private static bool Same(JsonObject one, JsonObject other, string key, StringComparison comparison) =>
        string.Equals(one.String(key), other.String(key), comparison);

    private static string? PathOf(JsonNode? copy) => copy is JsonObject entry ? entry.String("path") : null;

    // How the machine's state names an image in an archive: the archive's name and the path inside it, or, when another
    // library has that name, the full path.
    private static JsonObject? Reference(string image) => MediaLibraries.InArchive(image) switch
    {
        null => null,
        { Named: true } found => new() { ["library"] = found.Archive.Name, ["path"] = found.Inside },
        { } found => new() { ["path"] = found.Archive.FullPathOf(found.Inside) },
    };
}
