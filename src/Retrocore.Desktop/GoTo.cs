// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  The rows of <b>Go To</b>, the one box that finds a machine, a library's title or an image by any words of it.
/// </summary>
internal static class GoTo
{
    // How many platforms a title's row names before it counts the rest.
    private const int MostPlatforms = 2;

    /// <summary>
    ///  Gets the rows for the disks and tapes in the drives of the machine shown.
    /// </summary>
    /// <param name="devices">Its drives.</param>
    /// <param name="machine">Its name.</param>
    /// <returns>A row for each that can be opened.</returns>
    internal static List<QuickPickItem<GoToChoice>> Drives(IReadOnlyList<DeviceState> devices, string machine) =>
    [
        .. devices.Where(device => device is { CanBrowse: true, Media: not null }).Select(device => Item(
            new(GoToKind.Drive, device.Id),
            Path.GetFileName(device.Media?.Label) is { Length: > 0 } name ? name : device.Info.Name,
            $"In {device.Info.Name}",
            "device-desktop",
            machine))
    ];

    /// <summary>
    ///  Gets every row: the machines, the titles of the libraries, then the images. It reads files, so not on the UI
    ///  thread. What cannot be read is left out, as the places that list it say why.
    /// </summary>
    /// <param name="machines">Lists the machines, as <see cref="MachineLibrary.List"/> does.</param>
    /// <param name="drives">The rows for the drives.</param>
    /// <param name="recent">The files of the images opened last.</param>
    /// <returns>The rows, with a heading over each kind.</returns>
    internal static IReadOnlyList<QuickPickItem<GoToChoice>> Items(
        Func<JsonObject> machines,
        IReadOnlyList<QuickPickItem<GoToChoice>> drives,
        IReadOnlyList<string> recent)
    {
        List<TitleEntry> titles = [];
        List<(MediaLibrary Library, JsonObject Image)> loose = [];
        Try(() => (titles, loose) = TitlesLocation.Read(TitlesLocation.Libraries(root: null, []), [], CancellationToken.None));
        List<QuickPickItem<GoToChoice>> saved = [];
        Try(() => saved = Machines(machines()));

        HashSet<string> files = [with(DesktopMachines.PathComparer)];
        List<QuickPickItem<GoToChoice>> images = [.. drives];
        foreach ((MediaLibrary library, JsonObject image) in loose)
        {
            if (image.String("file") is { } file && files.Add(file))
            {
                images.Add(Image(file, library.Name, library.Name));
            }
        }

        images.AddRange(recent.Where(path => files.Add(path) && File.Exists(path)).Select(path =>
            Image(path, Path.GetFileName(Path.GetDirectoryName(path)) ?? "", "Opened lately")));

        return
        [
            .. Under("Your machines", saved),
            .. Under("Titles", [.. titles.OrderBy(title => title.Name, StringComparer.CurrentCultureIgnoreCase).Select(Title)]),
            .. Under("Images", images),
            new() { Label = "Media library", Separator = true, Kept = true, Last = true },
            new()
            {
                Label = TitlesLocation.All,
                Typed = typed => typed.Length == 0 ? "Show All Titles" : $"Show All Titles With “{typed}”",
                Icon = "extensions",
                Last = true,
                Value = new(GoToKind.Titles)
            }

        ];

        static QuickPickItem<GoToChoice> Image(string file, string place, string from) =>
            Item(new(GoToKind.Image, file), Path.GetFileName(file), place, icon: null, from == place ? "" : from, image: file);
    }

    private static List<QuickPickItem<GoToChoice>> Machines(JsonObject list)
    {
        HashSet<string> files = [with(DesktopMachines.PathComparer)];
        return
        [
            .. Entries(list["recent"])
                .Concat((list["dataFolders"] as JsonArray ?? []).OfType<JsonObject>().SelectMany(folder => Entries(folder["machines"])))
                .Where(entry => entry["problem"] is null && LibraryTitles.Text(entry, "path") is { } path && files.Add(path))
                .Select(entry =>
                    {
                        string path = LibraryTitles.Text(entry, "path") ?? "";
                        string? id = LibraryTitles.Text(entry, "machine");
                        return Item(
                            new(GoToKind.Machine, path),
                            LibraryTitles.Text(entry, "name") ?? Path.GetFileName(path).Replace(MachineFile.Extension, "", StringComparison.OrdinalIgnoreCase),
                            LibraryTitles.Text(entry, "description") ?? "",
                            "vm",
                            id is null ? "" : MachineCatalog.ById(id)?.Label ?? id);
                    })
        ];

        static IEnumerable<JsonObject> Entries(JsonNode? machines) => (machines as JsonArray ?? []).OfType<JsonObject>();
    }

    private static QuickPickItem<GoToChoice> Title(TitleEntry entry)
    {
        List<string> platforms = [.. entry.Platforms];
        string named = string.Join(", ", platforms.Take(MostPlatforms));
        return Item(
            new(GoToKind.Title, Entry: entry),
            entry.Name,
            LibraryTitles.By(entry.Title),
            "play",
            platforms.Count > MostPlatforms ? $"{named} and {platforms.Count - MostPlatforms} more" : named,
            LibrarySearch.Words(entry.Title));
    }

    private static QuickPickItem<GoToChoice> Item(
        GoToChoice choice,
        string label,
        string description,
        string? icon,
        string trailing,
        string words = "",
        string? image = null) => new()
        {
            Label = label,
            Description = description,
            Icon = icon,
            Image = image,
            Trailing = trailing,
            Words = $"{label}\n{description}\n{trailing}\n{words}",
            Value = choice
        };

    private static IEnumerable<QuickPickItem<GoToChoice>> Under(string heading, List<QuickPickItem<GoToChoice>> items) =>
        items.Count == 0 ? [] : [new() { Label = heading, Separator = true, Kept = true }, .. items];

    private static void Try(Action read)
    {
        try
        {
            read();
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
        }
    }
}
