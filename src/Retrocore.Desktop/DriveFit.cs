// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A drive of a machine, by which images are chosen for it.
/// </summary>
/// <param name="Owner">The machine, as the session knows it whether it runs or not.</param>
/// <param name="Id">The drive's id.</param>
/// <param name="Name">The drive's name, such as <c>Drive 8</c>.</param>
/// <param name="Formats">The extensions the drive takes, without their dot.</param>
/// <param name="Machine">The catalog's machine, or null for any.</param>
internal sealed record DriveFit(string Owner, string Id, string Name, IReadOnlyList<string> Formats, string? Machine)
{
    /// <summary>
    ///  Gets whether the drive takes a file, by its extension.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Whether it does.</returns>
    internal bool Takes(string path) => Formats.Contains(PackedImage.KindOf(path).TrimStart('.'), StringComparer.OrdinalIgnoreCase);

    /// <summary>
    ///  Gets whether another is the same drive, for the same images.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsSame(DriveFit other) =>
        (Owner, Id, Machine) == (other.Owner, other.Id, other.Machine) && Formats.SequenceEqual(other.Formats);

    /// <summary>
    ///  Gets whether an image that a library lists runs on the machine.
    /// </summary>
    /// <param name="image">The image, as <see cref="MediaLibrary.Browse"/> gives it.</param>
    /// <returns>Whether it does.</returns>
    internal bool Runs(JsonObject image) =>
        Machine is null || MediaLibraries.RunsOn((image["hardware"] as JsonObject)?["machines"], Machine);

    /// <summary>
    ///  Finds the libraries' images for the drive and the machine.
    /// </summary>
    /// <returns>What <see cref="MediaLibraries.Images"/> gives.</returns>
    internal JsonObject Images() => MediaLibraries.Images(new JsonObject
    {
        ["formats"] = new JsonArray([.. Formats.Select(format => (JsonNode)format)]),
        ["machine"] = Machine,
    });

    /// <summary>
    ///  Gets a title's images for the drive and the machine.
    /// </summary>
    /// <param name="entry">The title, as the libraries' search gives it, or one release of it.</param>
    /// <returns>The release and full path of each that is there.</returns>
    internal IReadOnlyList<(JsonObject Release, JsonObject Image, string File)> ImagesOf(TitleEntry entry)
    {
        List<(JsonObject, JsonObject, string)> found = [];
        IEnumerable<JsonObject> releases = entry.Release is { } only ? [only] : LibraryTitles.Releases(entry.Title);
        foreach (JsonObject release in releases)
        {
            if (Machine is not null && !MediaLibraries.RunsOn(release["machines"], Machine)) { continue; }
            foreach (JsonObject image in LibraryTitles.Images(release))
            {
                if (LibraryTitles.Text(image, "file") is { } file && Takes(file)) { found.Add((release, image, file)); }
            }
        }

        return found;
    }
}
