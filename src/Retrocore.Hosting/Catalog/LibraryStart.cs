// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  A release of a library's title ready to start: the machine with the release's images in its drives and the title's
///  settings, and what to type.
/// </summary>
/// <param name="Machine">The machine.</param>
/// <param name="Configuration">Its launch configuration.</param>
/// <param name="Script">What to type as it starts, or null when the software starts by itself or nothing says.</param>
/// <remarks>
///  <para>
///   A release says how it starts in its <c>starts</c>, each of which says only what Retrocore would not choose:
///  </para>
///  <code>
///   "starts": [
///     {
///       "id": "…", "name": "Start", "machine": "c64", "images": ["…"],
///       "settings": { "video": "pal", "diskSpeed": "normal" },
///       "startup": { "type": ["LOAD\"GAME\",8,1", "RUN"] }
///     }
///   ]
///  </code>
///  <para>
///   Without a machine it is the one the image is most likely for; or when the release names machines and that is none
///   of them, the first of those that takes the image. Without images it is the one whose use is <c>startup</c>, or the first; the others named go in the
///   drives after. Without a script it is the load command that the image is known to need.
///  </para>
///  <para>
///   The settings are only those that <see cref="Settings"/> gives, never a file or a network, so what someone else's
///   library starts reaches nothing outside the machine but the library's own images.
///  </para>
/// </remarks>
internal sealed record LibraryStart(CatalogMachine Machine, JsonObject Configuration, StartupScript? Script)
{
    /// <summary>
    ///  Gets the files of the images it starts with, the first drive's first.
    /// </summary>
    internal IReadOnlyList<string> Files { get; init; } = [];

    /// <summary>
    ///  Gets the title it is a start of, for the machine's file to keep, or null where that was not asked for.
    /// </summary>
    internal MachineTitle? Title { get; init; }

    // How fast the machine and its drives run, which every machine takes.
    private static readonly MachineChoice[] s_speeds =
    [
        new("speed", "Machine speed", [new("Real", 1), new("2 times", 2), new("4 times", 4), new("8 times", 8), new("As fast as it can", "max")], 1),
        new("diskSpeed", "Disk speed", [new("Normal", "normal"), new("Fast", "fast"), new("Skip", "skip")], "fast"),
        new("tapeSpeed", "Tape speed", [new("Normal", "normal"), new("Fast", "fast"), new("Skip", "skip")], "fast"),
    ];

    /// <summary>
    ///  Gets the settings a start can have for a machine.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>
    ///  The machine's own settings, without those that connect it to the local network, and its speeds.
    /// </returns>
    internal static IEnumerable<MachineChoice> Settings(CatalogMachine machine) => machine.Choices
        .Where(choice => choice.Values.All(value => value.Value is not "network"))
        .Concat(s_speeds);

    /// <summary>
    ///  Finds a catalog machine.
    /// </summary>
    /// <param name="id">Its id.</param>
    /// <returns>The machine.</returns>
    /// <exception cref="ArgumentException">There is none.</exception>
    internal static CatalogMachine MachineNamed(string id) =>
        MachineCatalog.ById(id) ?? throw new ArgumentException($"There is no machine {id}.");

    /// <summary>
    ///  Reads the value of a machine's setting.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="option">The setting, such as <c>video</c>.</param>
    /// <param name="value">The value, as the launch option has it or its text.</param>
    /// <returns>The setting and the value.</returns>
    /// <exception cref="ArgumentException">The machine has no such setting or the setting no such value.</exception>
    internal static (MachineChoice Choice, object Value) Setting(CatalogMachine machine, string option, JsonNode? value)
    {
        MachineChoice choice = Settings(machine).FirstOrDefault(each => each.Option == option)
            ?? throw new ArgumentException(
                $"{machine.Label} has no setting {option}. It has {string.Join(", ", Settings(machine).Select(each => each.Option))}.");

        string text = value?.ToString() ?? "";
        ChoiceValue chosen = choice.Values.FirstOrDefault(each =>
            string.Equals(MachineCatalog.Node(each.Value).ToString(), text, StringComparison.OrdinalIgnoreCase))
            ?? throw new ArgumentException(
                $"{option} is not {text} on {machine.Label}, but one of {string.Join(", ", choice.Values.Select(each => MachineCatalog.Node(each.Value)))}.");

        return (choice, chosen.Value);
    }

    /// <summary>
    ///  Works out how a release starts.
    /// </summary>
    /// <param name="release">The release.</param>
    /// <param name="start">Its start, or null for what Retrocore chooses.</param>
    /// <param name="first">
    ///  The image that goes in the first drive when the start names none, or null for the release's.
    /// </param>
    /// <param name="fileOf">Gets an image's file.</param>
    /// <returns>The machine, its configuration and the script.</returns>
    /// <exception cref="ArgumentException">
    ///  The release has no such image, no machine takes it, or its start cannot be understood.
    /// </exception>
    /// <exception cref="IOException">An image cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">An image cannot be read.</exception>
    internal static LibraryStart Of(JsonObject release, JsonObject? start, JsonObject? first, Func<JsonObject, string> fileOf)
    {
        List<JsonObject> all = [.. LibraryTitles.Images(release)];
        List<JsonObject> images = [.. LibraryTitles.Texts(start?["images"]).Select(id =>
            all.Find(image => string.Equals(LibraryTitles.Text(image, "id"), id, StringComparison.OrdinalIgnoreCase))
                ?? throw new ArgumentException($"The release has no image {id}."))];

        if (images.Count == 0)
        {
            images.Add(first
                ?? all.Find(image => string.Equals(LibraryTitles.Text(image, "use"), "startup", StringComparison.OrdinalIgnoreCase))
                ?? all.FirstOrDefault()
                ?? throw new ArgumentException("The release has no images."));
        }

        List<string> files = [.. images.Select(fileOf)];
        string path = files[0];
        StartFileChoice choice = Choose(release, start is null ? null : LibraryTitles.Text(start, "machine"), path);
        JsonObject configuration = StartFile.Configuration(choice, path);
        if (files.Count > 1)
        {
            if (configuration[MachineCatalog.Media(choice.Machine).DiskOption] is not JsonArray disks)
            {
                throw new ArgumentException($"{choice.Machine.Label} starts with only one image.");
            }

            foreach (string file in files[1..])
            {
                if (!StartFile.Choices(file).Any(each => each.Machine.Id == choice.Machine.Id && each.Kind == StartKind.Disk))
                {
                    throw new ArgumentException($"{Path.GetFileName(file)} is not a disk for {choice.Machine.Label}.");
                }

                disks.Add((JsonNode)file);
            }
        }

        (configuration, StartupScript? script) = Configure(choice.Machine, configuration, start);
        return new(choice.Machine, configuration, script ?? LoadScript.For(choice.Machine, choice.Kind, path))
        {
            Files = files
        };
    }

    /// <summary>
    ///  Gives a machine a start's settings and script.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="configuration">Its launch configuration.</param>
    /// <param name="start">The start, or null for none.</param>
    /// <returns>The configuration with them, and the script, or null when the start has none.</returns>
    /// <exception cref="ArgumentException">
    ///  The machine has no such setting or value, or the script cannot be understood.
    /// </exception>
    internal static (JsonObject Configuration, StartupScript? Script) Configure(
        CatalogMachine machine,
        JsonObject configuration,
        JsonObject? start)
    {
        if (start?["settings"] is JsonObject settings)
        {
            foreach ((string option, JsonNode? value) in settings)
            {
                (MachineChoice setting, object wanted) = Setting(machine, option, value);
                if (MachineCatalog.Refusal(machine.Label, configuration, setting, wanted) is { } refusal)
                {
                    throw new ArgumentException(refusal);
                }

                configuration = MachineCatalog.WithSetting(configuration, setting, wanted);
            }
        }

        if (start?[StartupScript.Option] is not { } startup) { return (configuration, null); }
        configuration[StartupScript.Option] = startup.DeepClone();
        return (configuration, StartupScript.Read(configuration));
    }

    // The machine and what the image is to it. An extension can be a cartridge's as well as a tape's or a disk's, which it
    // is before that, as only its address could tell.
    private static StartFileChoice Choose(JsonObject release, string? machine, string path)
    {
        IReadOnlyList<StartFileChoice> takes = StartFile.Choices(path);
        string name = Path.GetFileName(path);
        if (machine is not null)
        {
            CatalogMachine named = MachineNamed(machine);
            return For(named.Id) ?? throw new ArgumentException($"{named.Label} does not start with {name}.");
        }

        string[] machines = [.. LibraryTitles.Texts(release["machines"])];
        StartFileChoice? best = StartFile.Best(path);
        if (best is not null && (machines.Length == 0 || machines.Contains(best.Machine.Id, StringComparer.OrdinalIgnoreCase)))
        {
            return best;
        }

        return machines.Select(For).OfType<StartFileChoice>().FirstOrDefault()
            ?? best
            ?? throw new ArgumentException(StartFile.Refusal(path) ?? $"Say which machine {name} is for: it could be for several.");

        StartFileChoice? For(string id) => takes
            .Where(each => string.Equals(each.Machine.Id, id, StringComparison.OrdinalIgnoreCase))
            .OrderBy(each => each.Kind == StartKind.Cartridge)
            .FirstOrDefault();
    }
}
