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
    ///  Gets the machines to choose from for a start: those that take its first image, and the one it names even where
    ///  that takes none.
    /// </summary>
    /// <param name="start">The start.</param>
    /// <returns>The machines, or all there are where the image says nothing.</returns>
    internal List<CatalogMachine> MachinesFor(JsonObject start)
    {
        IReadOnlyList<CatalogMachine> takes = FirstOf(start)?.Machines ?? [];
        List<CatalogMachine> machines = [.. takes.Count != 0 ? takes : MachineCatalog.Machines];
        if (LibraryTitles.Text(start, "machine") is { } named && MachineCatalog.ById(named) is { } its && !machines.Contains(its))
        {
            machines.Insert(0, its);
        }

        return machines;
    }

    /// <summary>
    ///  Gets the image that a start has in the first drive.
    /// </summary>
    /// <param name="start">The start.</param>
    /// <returns>The image, or null when the release has none.</returns>
    internal StartupImage? FirstOf(JsonObject start) =>
        LibraryTitles.Texts(start["images"]).FirstOrDefault() is { } image ? ImageOf(image) : First;

    /// <summary>
    ///  Chooses the machine of a start, as a person does. Settings that it has none of go.
    /// </summary>
    /// <param name="start">The start.</param>
    /// <param name="machine">The machine's id, or null for the one Retrocore chooses.</param>
    internal void SetMachine(JsonObject start, string? machine)
    {
        LibraryEditor.Give(start, "machine", machine, source: null);
        DropOthers(start);
    }

    /// <summary>
    ///  Takes out the settings that a start's machine has none of, as after another image or machine is chosen.
    /// </summary>
    /// <param name="start">The start.</param>
    internal void DropOthers(JsonObject start)
    {
        if (start["settings"] is not JsonObject had || MachineOf(start) is not { } now) { return; }
        JsonObject settings = (JsonObject)had.DeepClone();
        foreach ((string option, JsonNode? value) in had)
        {
            try
            {
                LibraryStart.Setting(now, option, value);
            }
            catch (ArgumentException)
            {
                settings.Remove(option);
            }
        }

        if (settings.Count != had.Count)
        {
            LibraryEditor.Give(start, "settings", settings.Count == 0 ? null : settings, source: null);
        }
    }

    /// <summary>
    ///  Gets the starts to keep. One that says nothing is what Retrocore chooses, which needs none.
    /// </summary>
    /// <param name="starts">The starts.</param>
    /// <returns>Those to keep.</returns>
    internal static IReadOnlyList<JsonObject> ToKeep(IReadOnlyList<JsonObject> starts) =>
        starts is [{ Count: 2 } only] && LibraryTitles.Text(only, "name") == PlainName ? [] : starts;

    /// <summary>
    ///  What a start is called that was given no other name.
    /// </summary>
    internal const string PlainName = "Start";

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
        return FirstOf(start)?.Likely;
    }
}
