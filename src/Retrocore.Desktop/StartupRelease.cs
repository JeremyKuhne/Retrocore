// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  A release as the editor of how it starts needs it: its starts, and its images with the machines that take them.
/// </summary>
/// <param name="Library">The library.</param>
/// <param name="Release">The release, as the library's file has it.</param>
/// <param name="Images">Its images.</param>
internal sealed record StartupRelease(MediaLibrary Library, JsonObject Release, IReadOnlyList<StartupImage> Images)
{
    /// <summary>
    ///  Gets the release's id.
    /// </summary>
    internal string Id => LibraryTitles.Text(Release, "id") ?? "";

    /// <summary>
    ///  Reads a release from its library. It reads the images too, so not on the UI thread.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="id">The release's id.</param>
    /// <returns>The release.</returns>
    /// <exception cref="ArgumentException">The library has no such release any more.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The library cannot be read.</exception>
    internal static StartupRelease Read(MediaLibrary library, string id)
    {
        LibraryEditor editor = new(library);
        LibraryIndex index = LibraryIndex.Refresh(library, RetrocorePlaces.Current.LocalData);
        JsonObject release = LibraryEditor.Find(editor.Read(), id).Entry;
        return new(library, release, [.. LibraryTitles.Images(release).Select(image =>
        {
            string path = LibraryTitles.Text(image, "path") ?? "";
            string name = LibraryTitles.Place(image) ?? Path.GetFileName(path);
            string of = LibraryTitles.Text(image, "id") ?? "";
            CatalogMachine[] takes = [.. StartFile.Choices(path).Select(choice => choice.Machine).Distinct()];
            try
            {
                JsonObject only = new() { ["images"] = new JsonArray(of) };
                return new StartupImage(of, name, takes, LibraryStart.Of(release, only, first: null, each => editor.FileOf(each, index)).Machine);
            }
            catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
            {
                // One that is not there, or that no machine is likely for, still has the machines its name says.
                return new StartupImage(of, name, takes, Likely: null);
            }
        })]);
    }

    /// <summary>
    ///  Gets the image that goes in the first drive when a start names none.
    /// </summary>
    internal StartupImage? First
    {
        get
        {
            JsonObject? first = LibraryTitles.Images(Release)
                .OrderBy(image => string.Equals(LibraryTitles.Text(image, "use"), "startup", StringComparison.OrdinalIgnoreCase) ? 0 : 1)
                .FirstOrDefault();

            return first is null ? null : ImageOf(LibraryTitles.Text(first, "id"));
        }
    }

    /// <summary>
    ///  Gets one of its images.
    /// </summary>
    /// <param name="id">The image's id.</param>
    /// <returns>The image, or null when it has none of that id.</returns>
    internal StartupImage? ImageOf(string? id) =>
        Images.FirstOrDefault(image => string.Equals(image.Id, id, StringComparison.OrdinalIgnoreCase));

    /// <summary>
    ///  Gets the machine a start is for.
    /// </summary>
    /// <param name="start">The start.</param>
    /// <returns>
    ///  The one it names, or the one its first image is most likely for, or null when neither is known.
    /// </returns>
    internal CatalogMachine? MachineOf(JsonObject start)
    {
        if (LibraryTitles.Text(start, "machine") is { } named) { return MachineCatalog.ById(named); }
        StartupImage? first = LibraryTitles.Texts(start["images"]).FirstOrDefault() is { } image ? ImageOf(image) : First;
        return first?.Likely;
    }
}
