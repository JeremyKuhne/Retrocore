// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting.Catalog;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  What the language server answers of the libraries' titles, for VS Code's Libraries view: the titles, how each release
///  starts, a machine made to start one, and the files that go with them.
/// </summary>
/// <remarks>
///  <para>
///   A library is named by its folder, the <c>root</c> that <see cref="MediaLibraries.List"/> gives, and a title, a
///   release or a file that goes with one by its id. Only <see cref="Add"/> writes anything into one.
///  </para>
/// </remarks>
internal static class TitleRequests
{
    /// <summary>
    ///  Answers <c>retrocore/libraries/titles</c>: the titles of a library, or of every library.
    /// </summary>
    /// <param name="parameters"><c>library</c>, the library's folder, every library when left out.</param>
    /// <returns>
    ///  <c>{ "titles": [{ "library", "libraryName", "id", "name", "by", "kind", "platforms", "releases", "words" }],
    ///  "images": [{ "path", "place", "file", "medium" }], "problems": [...] }</c>: the titles by name, with how many
    ///  releases each has and all that is said of it, to search, and the images in no title.
    /// </returns>
    /// <exception cref="ArgumentException">The library is not in the list.</exception>
    internal static JsonObject Titles(JsonObject parameters)
    {
        List<string> problems = [];
        List<JsonObject> titles = [];
        JsonArray images = [];
        IEnumerable<MediaLibrary> libraries = parameters.String("library") is null
            ? MediaLibrary.Find(RetrocorePlaces.Current, problems)
            : [Library(parameters)];

        foreach (MediaLibrary library in libraries)
        {
            JsonObject found = new LibrarySearch().Find([library], RetrocorePlaces.Current.LocalData, problems);
            titles.AddRange(Objects(found["titles"]).Select(title => new JsonObject
            {
                ["library"] = library.Root,
                ["libraryName"] = library.Name,
                ["id"] = LibraryTitles.Text(title, "id"),
                ["name"] = LibraryTitles.Text(title, "name") ?? "",
                ["by"] = LibraryTitles.By(title),
                ["kind"] = LibraryTitles.Text(title, "kind"),
                ["platforms"] = LibraryTitles.Releases(title)
                    .Select(release => LibraryTitles.Text(release, "platform"))
                    .OfType<string>()
                    .Distinct()
                    .ToJsonArray(),
                ["releases"] = LibraryTitles.Releases(title).Count(),
                ["words"] = LibrarySearch.Words(title),
            }));

            foreach (JsonObject image in Objects(found["images"]))
            {
                images.Add((JsonNode)Image(image, reads: false));
            }
        }

        return new JsonObject
        {
            ["titles"] = new JsonArray([.. titles.OrderBy(title => LibraryTitles.Text(title, "name") ?? "", StringComparer.CurrentCultureIgnoreCase)]),
            ["images"] = images,
            ["problems"] = problems.ToJsonArray(),
        };
    }

    /// <summary>
    ///  Answers <c>retrocore/libraries/title</c>: one title, with its releases and how they start.
    /// </summary>
    /// <param name="parameters"><c>library</c>, the library's folder, and <c>title</c>, the title's id.</param>
    /// <returns>
    ///  <c>{ "id", "name", "by", "releases": [{ "id", "name", "machine", "starts", "problem", "images", "extras" }],
    ///  "extras": [{ "id", "name", "kind", "path" }], "machines": [{ "path", "name", "release" }] }</c>: a release's
    ///  <c>machine</c> is the one it starts on, or <c>problem</c> says why it can't, and <c>starts</c> has the names of its
    ///  starts when there are several to choose from; <c>machines</c> are those started from it before, the last used first.
    /// </returns>
    /// <exception cref="ArgumentException">The library is not in the list, or the title is not in it.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The library cannot be read.</exception>
    internal static JsonObject Title(JsonObject parameters)
    {
        MediaLibrary library = Library(parameters);
        string id = parameters.String("title") ?? "";
        JsonObject title = Objects(new LibrarySearch().Find([library], RetrocorePlaces.Current.LocalData, [])["titles"])
            .FirstOrDefault(each => LibraryTitles.Text(each, "id") == id)
            ?? throw new ArgumentException($"The title is not in {library.Name} any more.");

        Dictionary<string, (LibraryStart? Start, string? Problem)> starts = new LibraryEditor(library).StartsOf(id, RetrocorePlaces.Current.LocalData);
        JsonArray releases = [];
        foreach (JsonObject release in LibraryTitles.Releases(title))
        {
            string of = LibraryTitles.Text(release, "id") ?? "";
            (LibraryStart? start, string? problem) = starts.GetValueOrDefault(of);
            List<string> names = [.. LibraryTitles.Starts(release).Select(each => LibraryTitles.Text(each, "name")).OfType<string>()];
            JsonObject entry = new()
            {
                ["id"] = of,
                ["name"] = LibraryTitles.Edition(release),
                ["starts"] = (names.Count > 1 ? names : []).ToJsonArray(),
                ["images"] = new JsonArray([.. LibraryTitles.Images(release).Select(image => Image(image, reads: true))]),
                ["extras"] = Extras(release),
            };

            if (start is null) { entry["problem"] = problem ?? "It is not in the library any more."; }
            else { entry["machine"] = start.Machine.Label; }
            releases.Add((JsonNode)entry);
        }

        return new JsonObject
        {
            ["id"] = id,
            ["name"] = LibraryTitles.Text(title, "name") ?? "",
            ["by"] = LibraryTitles.By(title),
            ["releases"] = releases,
            ["extras"] = Extras(title),
            ["machines"] = new JsonArray([.. StartedMachine.Find()[id].Select(machine => new JsonObject
            {
                ["path"] = machine.Path, ["name"] = machine.Name, ["release"] = machine.Title.Release
            })]),
        };
    }

    /// <summary>
    ///  Answers <c>retrocore/libraries/start</c>: makes a quick start of a release, which starts with its images in and what
    ///  it needs typed.
    /// </summary>
    /// <param name="parameters">
    ///  <c>library</c>, the library's folder; <c>title</c> and <c>release</c>, their ids; and <c>start</c>, the name of the
    ///  release's start, its first when left out.
    /// </param>
    /// <returns>The machine, as <see cref="MachineLibrary.Create"/> gives it.</returns>
    /// <exception cref="ArgumentException">The library or the release is not there, or it cannot start.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">A file is gone, cannot be read or cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static JsonObject Start(JsonObject parameters)
    {
        MediaLibrary library = Library(parameters);
        LibraryEditor editor = new(library);
        string id = parameters.String("title") ?? "";
        string of = parameters.String("release") ?? "";
        JsonObject title = editor.Read().Titles.Find(each => LibraryTitles.Text(each, "id") == id
            && LibraryTitles.Releases(each).Any(release => LibraryTitles.Text(release, "id") == of))
            ?? throw new ArgumentException($"The title is not in {library.Name} any more.");

        string? name = parameters.String("start");
        LibraryStart start = editor.Starting(of, name, RetrocorePlaces.Current.LocalData, file => file);
        JsonObject configuration = (JsonObject)start.Configuration.DeepClone();
        configuration["name"] = $"{LibraryTitles.Text(title, "name")} on {start.Machine.Label}";
        JsonObject args = LaunchSetup.Of(configuration);
        args["recent"] = true;
        args[MachineTitle.Key] = new MachineTitle(library.Name, id, of, name).ToJson();
        return MachineLibrary.Current.Create(args);
    }

    /// <summary>
    ///  Answers <c>retrocore/libraries/extra</c>: finds a cheat sheet, a manual or a picture to open, which is really what
    ///  its name says.
    /// </summary>
    /// <param name="parameters">
    ///  <c>library</c>, the library's folder, <c>title</c>, the title's id, and <c>extra</c>, the file's.
    /// </param>
    /// <returns><c>{ "file", "name", "type" }</c>, its type being <c>text</c>, <c>pdf</c> or <c>picture</c>.</returns>
    /// <exception cref="ArgumentException">The library or the file is not there.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The file is missing, is not what its name says or cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read.</exception>
    internal static JsonObject Extra(JsonObject parameters)
    {
        MediaLibrary library = Library(parameters);
        string id = parameters.String("extra") ?? "";
        JsonObject extra = new LibraryEditor(library).Read().Titles
            .Where(title => LibraryTitles.Text(title, "id") == parameters.String("title"))
            .SelectMany(LibraryTitles.AllExtras)
            .FirstOrDefault(each => LibraryTitles.Text(each, "id") == id)
            ?? throw new ArgumentException($"The file is not in {library.Name} any more.");

        string file = new LibraryExtras(library).FileOf(extra);
        return new JsonObject
        {
            ["file"] = file,
            ["name"] = LibraryExtras.NameOf(extra),
            ["type"] = LibraryExtras.TypeOf(file)?.ToString().ToLowerInvariant(),
        };
    }

    /// <summary>
    ///  Answers <c>retrocore/libraries/add</c>: lists a folder of images, or a .zip file of a library, as a library.
    /// </summary>
    /// <param name="parameters">
    ///  <c>path</c>, the folder or the .zip file, and <c>archive</c>, whether a folder that does not say becomes an
    ///  archive.
    /// </param>
    /// <returns>
    ///  <c>{ "ask": true }</c>, and nothing is done, when the folder does not say what it is and <c>archive</c> is left
    ///  out; else <c>{ "name", "root" }</c>.
    /// </returns>
    /// <exception cref="ArgumentException">There is no path, or it can't be a library.</exception>
    /// <exception cref="InvalidOperationException">
    ///  It is in the list already, or another library has its name.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">It is not there, or a file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static JsonObject Add(JsonObject parameters)
    {
        string path = parameters.FullPath("path") ?? throw new ArgumentException("There is no folder to add.");
        if (parameters.Bool("archive") is not { } archive)
        {
            if (!LibraryFolders.IsLibrary(path)) { return new JsonObject { ["ask"] = true }; }
            archive = true;
        }

        MediaLibrary added = LibraryFolders.Add(RetrocorePlaces.Current, path, archive);
        return new JsonObject { ["name"] = added.Name, ["root"] = added.Root };
    }

    private static MediaLibrary Library(JsonObject parameters)
    {
        string? root = parameters.FullPath("library");
        return MediaLibrary.Find(RetrocorePlaces.Current, []).Find(library => string.Equals(library.Root, root, LaunchMedia.PathComparison))
            ?? throw new ArgumentException($"{root} is not in the list of libraries any more.");
    }

    // An image, whose file is null when the library does not have it, or it is a link. What it is of is read from it only
    // for a title's few: a library can have thousands in no title.
    private static JsonObject Image(JsonObject image, bool reads)
    {
        string path = LibraryTitles.Text(image, "path") ?? "";

        // It can have been moved since the library named it. A link in someone else's library could lead to any file of
        // the user's.
        string? file = LibraryTitles.Text(image, "file") is { } found && KryoFluxImage.Files(found).All(each => each.LinkTarget is null)
            ? found
            : null;

        return new JsonObject
        {
            ["path"] = path,
            ["place"] = LibraryTitles.Place(image),
            ["file"] = file,
            ["medium"] = file is null ? null : ImageMedia.Named(file, reads),
        };
    }

    private static JsonArray Extras(JsonObject entry) => [.. LibraryTitles.Extras(entry).Select(extra => new JsonObject
    {
        ["id"] = LibraryTitles.Text(extra, "id"),
        ["name"] = LibraryExtras.NameOf(extra),
        ["kind"] = LibraryTitles.Text(extra, "kind"),
        ["path"] = LibraryTitles.Text(extra, "path"),
    })];

    private static IEnumerable<JsonObject> Objects(JsonNode? list) => (list as JsonArray ?? []).OfType<JsonObject>();
}
