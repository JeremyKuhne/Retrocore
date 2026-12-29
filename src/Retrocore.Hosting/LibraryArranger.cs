// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Moves what a library's file says is where: images between releases, releases between titles, and one title into
///  another. The images themselves stay where they are in the library's folder.
/// </summary>
/// <remarks>
///  <para>
///   A release or a title that is left with nothing goes. What it said is then said where its last part went, but for
///   what is said otherwise there, such as a title's name, and for what tells releases
///   apart: their name, platform, machines, version and language.
///  </para>
/// </remarks>
/// <param name="library">The library.</param>
internal sealed class LibraryArranger(MediaLibrary library)
{
    // What a new title or release takes from the one it is made of, which is as true of it.
    private static readonly string[] s_shared = ["publisher", "developer", "year", "kind", "system", "tags", "platform", "machines", "version", "language"];

    // What tells releases apart, which is not said of a release because of an image that came to it.
    private static readonly string[] s_telling = ["name", "platform", "machines", "version", "language"];

    private readonly LibraryEditor _editor = new(library);

    /// <summary>
    ///  Gets the details that a release has of its title unless it says otherwise.
    /// </summary>
    internal static IReadOnlyList<string> OfTitle { get; } = ["publisher", "year"];

    /// <summary>
    ///  Moves titles into another, which keeps its name and what it says, and takes from them what it does not say.
    /// </summary>
    /// <param name="titles">The titles' ids.</param>
    /// <param name="into">The other's id.</param>
    /// <returns>What changed.</returns>
    /// <exception cref="ArgumentException">A title is not in the library, or there is nothing to move.</exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read or written.</exception>
    internal TitlesChange MoveTitles(IReadOnlyList<string> titles, string into) => Change(file =>
    {
        JsonObject to = Title(file, into);
        List<JsonObject> from = [.. titles.Distinct().Where(id => id != into).Select(id => Title(file, id))];
        if (from.Count == 0) { throw new ArgumentException("Select a title other than the one to move into."); }
        foreach (JsonObject title in from)
        {
            foreach (JsonObject release in LibraryTitles.Releases(title).ToList()) { MoveRelease(release, title, to); }
            Leave(file, title, to);
        }
    });

    /// <summary>
    ///  Moves releases to another title, or to a new one.
    /// </summary>
    /// <param name="releases">The releases' ids.</param>
    /// <param name="into">The title's id, or null for a new one.</param>
    /// <param name="name">The new title's name, or null for a title that is there.</param>
    /// <returns>What changed.</returns>
    /// <inheritdoc cref="MoveTitles(IReadOnlyList{string}, string)"/>
    internal TitlesChange MoveReleases(IReadOnlyList<string> releases, string? into, string? name) => Change(file =>
    {
        List<(JsonObject Title, JsonObject Release)> from = [.. releases.Distinct().Select(id => Release(file, id))];
        if (from.Count == 0) { throw new ArgumentException("Select a release."); }
        JsonObject to = into is null ? New(from[0].Title, name, "releases", s_shared) : Title(file, into);
        if (into is null) { file.Titles.Add(to); }
        from.RemoveAll(each => each.Title == to);
        if (from.Count == 0) { throw new ArgumentException("The releases are in that title already."); }
        foreach ((JsonObject title, JsonObject release) in from)
        {
            MoveRelease(release, title, to);
            if (!LibraryTitles.Releases(title).Any()) { Leave(file, title, to); }
        }
    });

    /// <summary>
    ///  Moves images to another release, or to a new one of the title that the first is in. A start whose images all
    ///  move goes with them, and any other start no longer has those that did. One that names none starts the image that
    ///  it did before.
    /// </summary>
    /// <param name="images">The images' ids.</param>
    /// <param name="into">The release's id, or null for a new one.</param>
    /// <param name="name">The new release's name, or null for a release that is there.</param>
    /// <returns>What changed.</returns>
    /// <inheritdoc cref="MoveTitles(IReadOnlyList{string}, string)"/>
    internal TitlesChange MoveImages(IReadOnlyList<string> images, string? into, string? name) => Change(file =>
    {
        List<(JsonObject Title, JsonObject Release, JsonObject Image)> from =
        [
            .. images.Distinct().Select(id => LibraryTitles.All(file.Titles).FirstOrDefault(each => Is(each.Image, id)) is
                {
                Image: not null
            } found
                ? found
                : throw Gone("image"))
        ];

        if (from.Count == 0) { throw new ArgumentException("Select an image."); }
        (JsonObject Title, JsonObject Release) to;
        if (into is null)
        {
            to = (from[0].Title, New(from[0].Release, name, "images", s_shared));
            LibraryEditor.ListIn(to.Title, "releases").Add((JsonNode)to.Release);
        }
        else
        {
            to = Release(file, into);
        }

        from.RemoveAll(each => each.Release == to.Release);
        if (from.Count == 0) { throw new ArgumentException("The images are in that release already."); }
        JsonObject? first = First(to.Release);
        foreach (IGrouping<JsonObject, (JsonObject Title, JsonObject Release, JsonObject Image)> group in from.GroupBy(each => each.Release))
        {
            JsonObject release = group.Key;
            JsonObject? began = First(release);
            Dictionary<string, string> moved = [with(StringComparer.OrdinalIgnoreCase)];
            foreach ((_, _, JsonObject image) in group)
            {
                moved[Id(image) ?? ""] = MoveImage(image, release, to.Release);
            }

            foreach (JsonObject start in LibraryTitles.Starts(release).ToList())
            {
                List<string> uses = [.. LibraryTitles.Texts(start["images"])];
                if (uses.Count == 0 && began is not null) { uses.Add(Id(began) ?? ""); }
                if (!uses.Exists(moved.ContainsKey)) { continue; }
                if (uses.TrueForAll(moved.ContainsKey))
                {
                    start["images"] = Ids(uses.Select(id => moved[id]));
                    MoveStart(start, release, to.Release);
                }
                else
                {
                    start["images"] = Ids(uses.Where(id => !moved.ContainsKey(id)));
                }
            }

            if (LibraryTitles.Images(release).Any()) { continue; }

            // A start of images that were gone from the release already.
            foreach (JsonObject start in LibraryTitles.Starts(release).ToList())
            {
                MoveStart(start, release, to.Release);
            }

            JsonObject title = group.First().Title;
            LibraryEditor.ListIn(title, "releases").Remove(release);
            MoveExtras(release, to.Release);

            // Nor is the publisher or year that it has of its title.
            Fill(to.Release, release, [.. s_telling, .. OfTitle.Where(key => to.Title[key] is not null)]);
            if (!LibraryTitles.Releases(title).Any()) { Leave(file, title, to.Title); }
        }

        // One moved in can be what the release begins with now.
        if (first is null || First(to.Release) == first) { return; }
        foreach (JsonObject start in LibraryTitles.Starts(to.Release))
        {
            if (!LibraryTitles.Texts(start["images"]).Any()) { start["images"] = Ids([Id(first) ?? ""]); }
        }
    });

    /// <summary>
    ///  Puts titles and items back as they were before a change, or as they were after it.
    /// </summary>
    /// <param name="change">
    ///  The change to make, which is another's <see cref="TitlesChange.Back"/> to take it back.
    /// </param>
    /// <returns>Whether it was made. It is not when any of them has changed since.</returns>
    /// <exception cref="ArgumentException">The library cannot say that.</exception>
    /// <inheritdoc cref="MoveTitles(IReadOnlyList{string}, string)"/>
    internal bool Put(TitlesChange change)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        return _editor.Exists && _editor.Change(file =>
        {
            HashSet<string?> before = [.. change.Was.Select(Id)];
            Dictionary<string, JsonObject> now = ById(file.Titles);
            if (!change.Was.All(title => now.TryGetValue(Id(title) ?? "", out JsonObject? there) && JsonNode.DeepEquals(title, there))
                || change.Now.Any(title => !before.Contains(Id(title)) && now.ContainsKey(Id(title) ?? ""))
                || change.Items.Any(item => !JsonNode.DeepEquals(item.Was, file.Items.GetValueOrDefault(item.Path))))
            {
                return false;
            }

            foreach (JsonObject title in change.Now)
            {
                int at = file.Titles.FindIndex(each => Id(each) == Id(title));
                if (at < 0)
                {
                    file.Titles.Add((JsonObject)title.DeepClone());
                }
                else
                {
                    file.Titles[at] = (JsonObject)title.DeepClone();
                }
            }

            foreach ((string path, _, JsonObject? item) in change.Items)
            {
                if (item is null) { file.Items.Remove(path); } else { file.Items[path] = (JsonObject)item.DeepClone(); }
            }

            HashSet<string?> after = [.. change.Now.Select(Id)];
            file.Titles.RemoveAll(title => before.Contains(Id(title)) && !after.Contains(Id(title)));

            // In the order they had, as the first of two titles with one image is what the image is said to be of.
            Dictionary<string, int> places = change.Order.Index().ToDictionary(each => each.Item, each => each.Index);
            List<JsonObject> ordered = [.. file.Titles.OrderBy(title => places.GetValueOrDefault(Id(title) ?? "", int.MaxValue))];
            file.Titles.Clear();
            file.Titles.AddRange(ordered);
            return true;
        });
    }

    /// <summary>
    ///  Changes a library's titles and items, and says what changed.
    /// </summary>
    /// <param name="change">The change.</param>
    /// <returns>What changed.</returns>
    /// <exception cref="ArgumentException">The library cannot say what it was changed to.</exception>
    /// <inheritdoc cref="MoveTitles(IReadOnlyList{string}, string)"/>
    internal TitlesChange Change(Action<LibraryFile> change)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        return _editor.Change(file =>
        {
            List<JsonObject> before = [.. file.Titles.Select(title => (JsonObject)title.DeepClone())];
            Dictionary<string, JsonObject> items = file.Items.ToDictionary(item => item.Key, item => (JsonObject)item.Value.DeepClone(), LibraryFile.PathComparer);
            change(file);
            Dictionary<string, JsonObject> were = ById(before);
            Dictionary<string, JsonObject> are = ById(file.Titles);
            return new TitlesChange(
                [.. before.Where(title => IsOther(title, are))],
                [.. file.Titles.Where(title => IsOther(title, were)).Select(title => (JsonObject)title.DeepClone())],
                [.. before.Select(title => Id(title) ?? "")],
                [.. file.Titles.Select(title => Id(title) ?? "")])
            {
                Items =
                [
                    .. items.Keys.Union(file.Items.Keys, LibraryFile.PathComparer)
                        .Select(path => (Path: path, Was: items.GetValueOrDefault(path), Now: file.Items.GetValueOrDefault(path)))
                        .Where(item => !JsonNode.DeepEquals(item.Was, item.Now))
                        .Select(item => (item.Path, item.Was, (JsonObject?)item.Now?.DeepClone()))
                ]
            };
        });

        static bool IsOther(JsonObject title, Dictionary<string, JsonObject> among) =>
            !among.TryGetValue(Id(title) ?? "", out JsonObject? there) || !JsonNode.DeepEquals(title, there);
    }

    private static Dictionary<string, JsonObject> ById(IEnumerable<JsonObject> titles) => titles.ToDictionary(title => Id(title) ?? "");

    // Moves a release to another title, or its images into the release there that it is the same as.
    private static void MoveRelease(JsonObject release, JsonObject from, JsonObject to)
    {
        KeepOfTitle(release, from, to);
        LibraryEditor.ListIn(from, "releases").Remove(release);
        JsonObject? same = LibraryTitles.Starts(release).Any()
            ? null
            : LibraryTitles.Releases(to).FirstOrDefault(each => !LibraryTitles.Starts(each).Any() && IsSame(each, release, to));

        if (same is null)
        {
            LibraryEditor.ListIn(to, "releases").Add((JsonNode)release);
            return;
        }

        foreach (JsonObject image in LibraryTitles.Images(release).ToList()) { _ = MoveImage(image, release, same); }
        Fill(same, release, []);
        MoveExtras(release, same);
    }

    // Moves what goes with an entry, but for a file that goes with the other already.
    private static void MoveExtras(JsonObject from, JsonObject to)
    {
        foreach (JsonObject extra in LibraryTitles.Extras(from).ToList())
        {
            LibraryEditor.ListIn(from, "extras").Remove(extra);
            if (LibraryTitles.Extras(to).FirstOrDefault(each => LibraryFile.PathComparer.Equals(LibraryTitles.Text(each, "path"), LibraryTitles.Text(extra, "path"))) is { } same)
            {
                Fill(same, extra, []);
            }
            else
            {
                LibraryEditor.ListIn(to, "extras").Add((JsonNode)extra);
            }
        }
    }

    /// <summary>
    ///  Has a release say what it had of its title, where another title says something else.
    /// </summary>
    /// <param name="release">The release.</param>
    /// <param name="from">The title it had.</param>
    /// <param name="to">The one it is to have.</param>
    internal static void KeepOfTitle(JsonObject release, JsonObject from, JsonObject to)
    {
        foreach (string key in OfTitle)
        {
            if (release[key] is null && from[key] is not null && !JsonNode.DeepEquals(from[key], to[key]))
            {
                Take(release, from, key);
            }
        }
    }

    // Whether two releases are one whose disks were taken for two: alike in what tells releases apart, and in what else
    // both say. One that says nothing of its publisher or year has its title's.
    private static bool IsSame(JsonObject one, JsonObject other, JsonObject title) => LibraryTitles.ReleaseKeys.All(key =>
    {
        JsonNode? first = one[key] ?? (OfTitle.Contains(key) ? title[key] : null);
        JsonNode? second = other[key] ?? (OfTitle.Contains(key) ? title[key] : null);
        return JsonNode.DeepEquals(first, second) || (!s_telling.Contains(key) && (first is null || second is null));
    });

    private static JsonObject New(JsonObject of, string? name, string list, IEnumerable<string> keys)
    {
        JsonObject made = new() { ["id"] = LibraryTitles.NewId() };
        if (name is { Length: > 0 }) { made["name"] = name; }
        foreach (string key in keys)
        {
            if (of[key] is not null) { Take(made, of, key); }
        }

        made[list] = new JsonArray();
        return made;
    }

    // Takes a title that is left with no releases out, with what it said said of another.
    private static void Leave(LibraryFile file, JsonObject title, JsonObject to)
    {
        if (title != to)
        {
            Fill(to, title, []);
            MoveExtras(title, to);
        }

        file.Titles.Remove(title);
    }

    /// <summary>
    ///  Has an entry say what another does, where it says nothing itself: what this version does not know too.
    /// </summary>
    /// <param name="to">The entry.</param>
    /// <param name="from">The other.</param>
    /// <param name="except">The details to leave.</param>
    internal static void Fill(JsonObject to, JsonObject from, IReadOnlyList<string> except)
    {
        foreach (string key in from.Select(each => each.Key).Except(["id", "sources", "releases", "images", "starts", "extras", .. except]).ToList())
        {
            if (to[key] is null && from[key] is not null) { Take(to, from, key); }
        }
    }

    /// <summary>
    ///  Has an entry say a detail as another does, with where it was found.
    /// </summary>
    /// <param name="to">The entry.</param>
    /// <param name="from">The other.</param>
    /// <param name="key">The detail's key.</param>
    internal static void Take(JsonObject to, JsonObject from, string key)
    {
        LibraryDetail detail = LibraryEditor.DetailOf(from, id: null, key);
        LibraryEditor.Give(to, key, detail.Value, detail.Source);
    }

    // Moves an image, or leaves it out when the release has it already. Gives the id it then has there.
    private static string MoveImage(JsonObject image, JsonObject from, JsonObject to)
    {
        LibraryEditor.ListIn(from, "images").Remove(image);
        JsonObject? there = LibraryTitles.Images(to).FirstOrDefault(each =>
            LibraryFile.PathComparer.Equals(LibraryTitles.Text(each, "path"), LibraryTitles.Text(image, "path")));

        if (there is null)
        {
            LibraryEditor.ListIn(to, "images").Add((JsonNode)image);
        }
        else
        {
            // The hash of a disk's sectors goes with that of its file.
            bool isSame = LibraryCopier.IsHash(LibraryCopier.HashOf(there), LibraryCopier.HashOf(image));
            Fill(there, image, isSame ? [] : ["sectorsSha256"]);
        }

        return Id(there ?? image) ?? "";
    }

    // Moves a start, with a number when the release has one of its name, as starts are chosen by it.
    private static void MoveStart(JsonObject start, JsonObject from, JsonObject to)
    {
        LibraryEditor.ListIn(from, "starts").Remove(start);

        KeepMachine(start, from, to);
        string name = LibraryTitles.Text(start, "name") ?? "Start";
        string numbered = name;
        for (int number = 2; LibraryTitles.Starts(to).Any(each => Named(each, numbered)); number++)
        {
            numbered = $"{name} {number}";
        }

        if (numbered != name) { start["name"] = numbered; }
        LibraryEditor.ListIn(to, "starts").Add((JsonNode)start);

        static bool Named(JsonObject each, string name) => string.Equals(LibraryTitles.Text(each, "name"), name, StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>
    ///  Has a start without a machine of its own name the one that its release is for, when another release is for others.
    /// </summary>
    /// <param name="start">The start.</param>
    /// <param name="from">The release it was of.</param>
    /// <param name="to">The other.</param>
    internal static void KeepMachine(JsonObject start, JsonObject from, JsonObject to)
    {
        if (start["machine"] is null
            && LibraryTitles.Texts(from["machines"]).ToList() is [string machine]
            && !JsonNode.DeepEquals(from["machines"], to["machines"]))
        {
            start["machine"] = machine;
        }
    }

    /// <summary>
    ///  Gets the image that a start which names none begins with, as <see cref="Catalog.LibraryStart"/> takes it.
    /// </summary>
    /// <param name="release">The release.</param>
    /// <returns>The image, or null when the release has none.</returns>
    internal static JsonObject? First(JsonObject release) =>
        LibraryTitles.Images(release).FirstOrDefault(image => string.Equals(LibraryTitles.Text(image, "use"), "startup", StringComparison.OrdinalIgnoreCase))
            ?? LibraryTitles.Images(release).FirstOrDefault();

    private static JsonArray Ids(IEnumerable<string> ids) => [.. ids.Select(id => (JsonNode)id)];

    private static JsonObject Title(LibraryFile file, string id) => file.Titles.Find(title => Is(title, id)) ?? throw Gone("title");

    private static (JsonObject Title, JsonObject Release) Release(LibraryFile file, string id)
    {
        foreach (JsonObject title in file.Titles)
        {
            if (LibraryTitles.Releases(title).FirstOrDefault(release => Is(release, id)) is { } release)
            {
                return (title, release);
            }
        }

        throw Gone("release");
    }

    private static ArgumentException Gone(string what) => new($"The {what} is not in the library any more.");

    private static bool Is(JsonObject entry, string id) => Id(entry) == id;

    private static string? Id(JsonObject entry) => LibraryTitles.Text(entry, "id");
}
