// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using System.Text.Json.Nodes;
using HostCatalog = Retrocore.Hosting.Project.CatalogMachine;

namespace Retrocore.Desktop;

/// <summary>
///  A launch configuration as a machine file's setup: its catalog machine, its settings and what it runs, as
///  <see cref="MachineLibrary.Create"/> takes them; and a machine file's settings changed as the app changes its
///  configuration.
/// </summary>
/// <remarks>
///  <para>
///   The app's Start Machine and New Machine make a launch configuration from the catalog
///   (<see cref="MachineCatalog.Configuration(CatalogMachine, StartKind, string?)"/>), which is what the extension's
///   <c>setupConfiguration</c> makes of a setup; a machine file holds the setup, and <see cref="MachineRun.Apply"/>
///   makes the same configuration of it again. So the file chosen to start with is its run, and every other option its
///   settings.
///  </para>
/// </remarks>
internal static class DesktopSetup
{
    // The options a machine file gives itself, or its launch does, rather than its settings.
    private static readonly string[] s_own = ["name", "machine", "model", "rom", "type", "request", "recoveryId", "machineState", "machineFile", "workspaceFolder", "stopOnEntry"];

    /// <summary>
    ///  Gets what <see cref="MachineLibrary.Create"/> takes to make a machine file of a launch configuration:
    ///  <c>name</c>, <c>machine</c> (the catalog's id), <c>options</c> and <c>run</c>.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <returns>The arguments.</returns>
    /// <exception cref="ArgumentException">The catalog has no machine the configuration starts.</exception>
    internal static JsonObject Of(JsonObject configuration)
    {
        CatalogMachine machine = MachineCatalog.Find(configuration)
            ?? throw new ArgumentException($"Retrocore has no machine '{configuration["machine"]}' with the model and ROM given.");

        if (HostCatalog.Find(machine.Id) is null)
        {
            throw new ArgumentException($"There is no machine '{machine.Id}'.");
        }

        JsonObject options = [];
        foreach ((string key, JsonNode? value) in configuration)
        {
            if (!s_own.Contains(key)) { options[key] = value?.DeepClone(); }
        }

        JsonObject? run = TakeRun(machine, options);
        string name = configuration["name"] is JsonValue named && named.TryGetValue(out string? text) && !string.IsNullOrWhiteSpace(text)
            ? text
            : machine.Label;

        return new JsonObject
        {
            ["name"] = name,
            ["machine"] = machine.Id,
            ["options"] = options,
            ["run"] = run,
        };
    }

    /// <summary>
    ///  Gets a machine file's settings for a configuration changed from its launch, as a setting changed off changes it:
    ///  each option the file's machine and run do not give, or give otherwise.
    /// </summary>
    /// <param name="file">The machine file.</param>
    /// <param name="configuration">The configuration, as its launch with the setting changed.</param>
    /// <param name="folders">The user's folders and variables, for the file's variables.</param>
    /// <param name="folder">The machine file's folder, which its own images' paths are relative to.</param>
    /// <returns>Its settings, or null for none.</returns>
    /// <exception cref="InvalidDataException">The file's machine or run is not one this version can launch.</exception>
    internal static JsonObject? OptionsOf(MachineFile file, JsonObject configuration, PlaceFolders folders, string folder)
    {
        MachineFile bare = MachineFile.Parse(file.ToText());
        bare.Options = null;
        bare.State = null;
        JsonObject plain = bare.Launch(folders, workspaceFolder: null);
        LaunchMedia.Place(plain, folder, workspace: null);
        JsonObject options = [];
        foreach ((string key, JsonNode? value) in configuration)
        {
            if (s_own.Contains(key)) { continue; }
            if (plain.ContainsKey(key) && JsonNode.DeepEquals(plain[key], value)) { continue; }
            options[key] = value?.DeepClone();
        }

        // An image in the machine's own folder stays relative to it, so the folder can move.
        LaunchMedia.ChangePaths(options, path => MediaLibrary.Inside(folder, path));
        return options.Count == 0 ? null : options;
    }

    // Takes the file a configuration starts with out of its options, as the run that puts it there: an executable, a
    // cartridge, a disk or a tape, as the catalog's Configuration puts each.
    private static JsonObject? TakeRun(CatalogMachine machine, JsonObject options)
    {
        MachineMedia media = MachineCatalog.Media(machine);
        string family = machine.Configuration["machine"];
        if (Text(options["executable"]) is { } executable)
        {
            options.Remove("executable");
            return Run("executable", executable);
        }

        if (Text(options["cartridge"]) is { } cartridge)
        {
            options.Remove("cartridge");
            if (family is not ("vic20" or "c64") && Text(options["basicCartridge"]) == "none")
            {
                options.Remove("basicCartridge");
            }

            return Run("cartridge", cartridge);
        }

        // The same option Start Machine used: the Model 100 and Tandy 102's TPDD is scalar, not a disks list.
        if (media.DiskOption != "disks" && Text(options[media.DiskOption]) is { } scalarDisk)
        {
            options.Remove(media.DiskOption);
            return Run("disk", scalarDisk);
        }

        if (media.DiskOption == "disks"
            && options["disks"] is JsonArray
        {
            Count: 1
        } disks
            && Text(disks[0]) is { } disk
            && (family != "bbc" || options["boot"] is JsonValue boot && boot.TryGetValue(out bool booted) && booted))
        {
            options.Remove("disks");
            if (family == "bbc") { options.Remove("boot"); }
            return Run("disk", disk);
        }

        if (Text(options[media.TapeOption]) is { } tape)
        {
            options.Remove(media.TapeOption);
            return Run("tape", tape);
        }

        return null;
    }

    private static JsonObject Run(string kind, string path) => new() { ["kind"] = kind, ["path"] = path };

    private static string? Text(JsonNode? node) => node is JsonValue value && value.TryGetValue(out string? text) ? text : null;
}
