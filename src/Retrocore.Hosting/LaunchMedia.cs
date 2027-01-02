// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Hosting;

/// <summary>
///  The media a launch reads before restoring saved state: the Lisa's floppy and ProFile, the places for hard disks of
///  the Macintosh Plus and SE and the Atari ST, and the Apple II's and Apple IIgs's Retrocore Block Controller, whose
///  card the launch installs with its block <c>diskImage</c> or empty.
/// </summary>
/// <remarks>
///  <para>
///   A saved machine keeps slot 7's disk under <c>media</c> as it keeps any drive's, and the launch built from that
///   saved machine takes its <c>diskImage</c> from there, before the machine is built, so a restart or the next launch
///   reads the image the disk is now in rather than the launch's own, which may be gone.
///  </para>
/// </remarks>
internal static class LaunchMedia
{
    private const string BlockController = "blockController";

    /// <summary>
    ///  The option that names the launch's own cartridge, which <c>cartridgeBoard</c> and <c>cartridgeRam</c> are for,
    ///  in a restored session whose slot has another or none.
    /// </summary>
    internal const string LaunchCartridge = "launchCartridge";

    /// <summary>
    ///  The same for the second slot, for <c>cartridge2Board</c> and <c>cartridge2Ram</c>.
    /// </summary>
    internal const string SecondLaunchCartridge = "launchCartridge2";

    /// <summary>
    ///  Gets how paths compare as files do on this system: without case on Windows and macOS, by case elsewhere.
    /// </summary>
    internal static StringComparison PathComparison { get; } = OperatingSystem.IsWindows() || OperatingSystem.IsMacOS()
        ? StringComparison.OrdinalIgnoreCase
        : StringComparison.Ordinal;

    /// <summary>
    ///  Gets the launch options that each name one image a machine starts with.
    /// </summary>
    internal static IReadOnlyList<string> StartOptions { get; } =
    [
        "diskImage", "cassette", "cassette1", "cassette2", "tpdd", "dataPack1", "dataPack2", "cartridge", "cartridge2",
        "cartridgeGroms", "executable", "profile"
    ];

    /// <summary>
    ///  Gets the launch options that each list images, or a program's files.
    /// </summary>
    internal static IReadOnlyList<string> StartLists { get; } =
        ["disks", "disk35Images", "uniDiskImages", "hardDisks", "hd20Disks", "microdrives", "programFiles", "bcpl"];

    /// <summary>
    ///  Changes the paths of the images a machine starts with, wherever a set of options names them.
    /// </summary>
    /// <param name="options">The options, changed in place.</param>
    /// <param name="change">Gives a path's new one, or null to leave it.</param>
    internal static void ChangePaths(JsonObject options, Func<string, string?> change)
    {
        foreach (string option in StartOptions)
        {
            if (Text(options, option) is { } path && change(path) is { } changed) { options[option] = changed; }
        }

        foreach (string option in StartLists)
        {
            if (options[option] is not JsonArray list) { continue; }
            for (int index = 0; index < list.Count; index++)
            {
                if (list[index] is JsonValue value && value.TryGetValue(out string? path) && change(path) is { } changed)
                {
                    list[index] = changed;
                }
            }
        }
    }

    /// <summary>
    ///  Gets a launch with a copy of each image that it names compressed, or alone in an archive, in its place, as a drive
    ///  that one is inserted in has. These are the images of <see cref="StartOptions"/> and <see cref="StartLists"/>: not a
    ///  cartridge in a slot of a Multi-Pak, or a cartridge's list of files.
    /// </summary>
    /// <param name="configuration">The launch.</param>
    /// <returns>
    ///  The launch, or a changed copy of it. A gzip file that isn't there is named without its <c>.gz</c>, for what a
    ///  launch does by the name of an image that is gone.
    /// </returns>
    /// <exception cref="ArgumentException">An archive doesn't read, or doesn't have one image.</exception>
    internal static JsonObject Unpacked(JsonObject configuration)
    {
        JsonObject? launch = null;
        foreach (string option in StartOptions)
        {
            if (Text(configuration, option) is { } path && Taken(path) is { } copy)
            {
                Launch()[option] = copy;
            }
        }

        // A program's own files stay as they are.
        foreach (string option in StartLists.Where(option => option is not ("programFiles" or "bcpl")))
        {
            if (configuration[option] is not JsonArray list) { continue; }
            for (int index = 0; index < list.Count; index++)
            {
                if (list[index] is JsonValue value
                    && value.TryGetValue(out string? path)
                    && Taken(path) is { } copy
                    && Launch()[option] is JsonArray changed)
                {
                    changed[index] = copy;
                }
            }
        }

        return launch ?? configuration;

        JsonObject Launch() => launch ??= (JsonObject)configuration.DeepClone();

        static string? Taken(string path) => ArchivedImages.TakeOnly(path)
            ?? (PackedImage.IsGzip(path) && !File.Exists(path) && PackedImage.PlainPath(path) is var plain && plain != path ? plain : null);
    }

    /// <summary>
    ///  Gives the images a machine file's launch names by paths relative to the machine's folder their full paths, as
    ///  its drives' references have them, so a machine that has its images in its folder starts wherever the folder is.
    /// </summary>
    /// <param name="launch">The launch options, changed in place.</param>
    /// <param name="folder">The machine file's folder.</param>
    /// <param name="workspace">
    ///  The folder a launch's relative paths are otherwise to, or null for the current one: an image that is there and
    ///  not in the machine's folder is left to it.
    /// </param>
    internal static void Place(JsonObject launch, string folder, string? workspace) => ChangePaths(launch, path =>
    {
        if (path.Length == 0 || !MediaReferences.IsRelative(path)) { return null; }
        try
        {
            string own = Path.GetFullPath(Path.Join(folder, MediaReferences.Separated(path)));
            if (File.Exists(own) || Directory.Exists(own)) { return own; }
            string other = Path.GetFullPath(path, Path.GetFullPath(workspace ?? Environment.CurrentDirectory));
            return File.Exists(other) || Directory.Exists(other) ? null : own;
        }
        catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
        {
            // Not a path an image can have; the machine refuses it by name.
            return null;
        }
    });

    /// <summary>
    ///  Gets a launch configuration with the media a saved machine gives in place of its own.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <param name="saved">The saved machine, or null; a node that is not one gives nothing.</param>
    /// <returns>
    ///  The configuration, or a copy with saved Lisa drives, as many <c>hardDisks</c> or <c>hd20Disks</c> as a Macintosh
    ///  or an Atari ST had, CoCo, Dragon, Coleco, MSX, PCjr, Spectrum and Atari ST cartridges, or the saved slot 7 block image in place
    ///  of the launch's own, so a superseded launch image need not be read. Cartridge slots are ROM-only; split-file
    ///  launches stay their own.
    /// </returns>
    internal static JsonObject WithSaved(JsonObject configuration, JsonNode? saved)
    {
        if (Text(configuration, "machine") == DebugMachines.Lisa
            && saved is JsonObject lisaState
            && lisaState["media"] is JsonObject lisaMedia)
        {
            JsonObject launch = (JsonObject)configuration.DeepClone();
            if (SavedPath(lisaMedia, "floppy") is { } floppy)
            {
                launch["disks"] = new JsonArray(floppy);
            }
            else if (lisaMedia.ContainsKey("floppy") && lisaMedia["floppy"] is null)
            {
                launch["disks"] = new JsonArray();
            }

            if (SavedPath(lisaMedia, "profile") is { } profile) { launch["profile"] = profile; }
            else if (lisaMedia.ContainsKey("profile") && lisaMedia["profile"] is null)
            {
                launch.Remove("profile");
                launch.Remove("profileSize");
            }

            return launch;
        }

        // Each level is checked as an object: an indexer on another kind of node throws, and a saved machine of
        // another shape gives the launch nothing.
        if (saved is not JsonObject state || state["media"] is not JsonObject media)
        {
            return configuration;
        }

        switch (Text(configuration, "machine"))
        {
            case DebugMachines.Mac512K:
                return Hard20Places(configuration, media);
            case DebugMachines.MacPlus or DebugMachines.MacSE:
                JsonObject withScsi =
                    HardDiskPlaces(configuration, "hardDisks", media, MacBus.MostHardDisks, MacBus.HardDiskId);

                return Hard20Places(withScsi, media);
            case DebugMachines.AtariSt:
                JsonObject withCartridge = Cartridges(configuration, media);
                return HardDiskPlaces(withCartridge, "hardDisks", media, StBus.MostHardDisks, StBus.HardDiskId);
        }

        JsonObject moved = WithBlockController(Cartridges(configuration, media), state);
        bool iigs = Text(configuration, "machine") == DebugMachines.Apple2gs;
        if (media[BlockController] is not JsonObject slot
            || slot["path"] is not JsonValue value
            || !value.TryGetValue(out string? path)
            || !Path.IsPathFullyQualified(path)
            || !(iigs || ProFileMedia.IsBlockImage(path))
            || !File.Exists(path))
        {
            return moved;
        }

        // The launch's image is slot 7's only when it is a block image the launch does not give the Disk II: by name,
        // or by its ROM dumps with no controller named.
        // An Apple IIgs's floppy image is a drive's of the disk port, unless the launch names the controller.
        string? controller = Text(configuration, "diskController");
        if (Text(configuration, "diskImage") is not { } launched
            || !(iigs ? controller is not null || Apple2gsDebugTarget.MayBeHardDisk(launched) : ProFileMedia.IsBlockImage(launched))
            || controller == "diskII"
            || (controller is null && configuration["diskBootRom"] is not null)
            || (iigs && controller is null && Apple2gsDebugTarget.IsFloppy(launched))
            || string.Equals(Path.GetFullPath(launched), path, PathComparison))
        {
            return moved;
        }

        if (ReferenceEquals(moved, configuration)) { moved = (JsonObject)configuration.DeepClone(); }
        moved["diskImage"] = path;

        // The disk goes back in slot 7 whatever its size.
        if (iigs) { moved["diskController"] = BlockController; }
        return moved;
    }

    /// <summary>
    ///  Gets a launch of an Apple II, II Plus or IIe with the Retrocore Block Controller its saved machine has, which only
    ///  a launch installs: a launch whose hard disk image was left out as it is gone, or one that a state from another
    ///  machine is loaded into, would install none.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <param name="saved">The saved machine, or null.</param>
    /// <returns>
    ///  The configuration, or a copy with the controller, its slot empty, and without the launch's own floppy image: the
    ///  saved cards and media put a Disk II and its disks back.
    /// </returns>
    internal static JsonObject WithBlockController(JsonObject configuration, JsonNode? saved)
    {
        if (saved is not JsonObject state
            || state["cards"] is not JsonObject cards
            || Text(cards, "7") != BlockController
            || Text(configuration, "machine") is not (DebugMachines.Apple2 or DebugMachines.Apple2e)
            || Text(configuration, "model") is "iic" or "iic-plus"
            || configuration["dos"] is not null
            || configuration["diskBootRom"] is not null
            || Text(configuration, "diskController") == BlockController
            || (configuration["diskController"] is null
                && Text(configuration, "diskImage") is { } image
                && ProFileMedia.IsBlockImage(image)))
        {
            return configuration;
        }

        JsonObject launch = (JsonObject)configuration.DeepClone();
        launch.Remove("diskImage");
        launch["diskController"] = BlockController;
        return launch;
    }

    // The most that any Macintosh has; the launch refuses more than the model's.
    private static JsonObject Hard20Places(JsonObject configuration, JsonObject media) =>
        HardDiskPlaces(configuration, "hd20Disks", media, most: 4, MacHardDisk20Slot.DeviceId);

    // Gives a Macintosh or an Atari ST the places on a hard disk port that its saved media go in, those the launch
    // doesn't have empty.
    private static JsonObject HardDiskPlaces(
        JsonObject configuration,
        string option,
        JsonObject media,
        int most,
        Func<int, string> deviceId)
    {
        JsonArray? given = configuration[option] as JsonArray;
        int count = Math.Max(given?.Count ?? 0, 1);
        int needed = Enumerable.Range(1, most)
            .LastOrDefault(places => media.ContainsKey(deviceId(places - 1)));

        if (needed <= count) { return configuration; }
        JsonObject launch = (JsonObject)configuration.DeepClone();
        JsonArray disks = given is null ? [] : (JsonArray)given.DeepClone();
        while (disks.Count < needed) { disks.Add(item: null); }
        launch[option] = disks;
        return launch;
    }

    private static JsonObject Cartridges(JsonObject configuration, JsonObject media)
    {
        string? machine = Text(configuration, "machine");
        bool ports = machine is "coco" or "dragon";
        if (!ports && machine is not ("colecovision" or "atarist" or "msx" or "spectrum" or "pcjr"))
        {
            return configuration;
        }

        JsonObject moved = (JsonObject)configuration.DeepClone();
        bool changed = false;
        if (machine == "coco" && configuration["multiPak"] is JsonObject layout && layout["slots"] is JsonArray slots)
        {
            JsonObject copy = (JsonObject)layout.DeepClone();
            JsonArray fitted = (JsonArray)slots.DeepClone();
            copy["slots"] = fitted;
            for (int index = 0; index < 4; index++)
            {
                string id = MultiPakId(index);
                if (!media.ContainsKey(id)) { continue; }
                if (index < slots.Count
                    && slots[index] is JsonValue hardware
                    && hardware.TryGetValue(out string? kind)
                    && kind is "diskController" or "rs232Pak")
                {
                    continue;
                }

                if (Cartridge(media[id], out JsonNode? value))
                {
                    if (index >= slots.Count && value is null) { continue; }
                    while (fitted.Count <= index) { fitted.Add(item: null); }
                    fitted[index] = value;
                    changed = true;
                }
            }

            if (changed) { moved["multiPak"] = copy; }
        }
        else if (machine == "coco"
            && configuration["multiPak"] is null
            && ImplicitMultiPak(configuration, out bool disk, out bool rs232)
            && HasMultiPakMedia(media))
        {
            string? cartridge = configuration.String("cartridge");
            JsonNode? pack = cartridge is "diskController" or "rs232Pak"
                ? new JsonObject { ["path"] = cartridge }
                : configuration["cartridge"]?.DeepClone();

            JsonArray fitted = new(rs232 ? "rs232Pak" : null, null, pack, disk ? "diskController" : null);
            for (int index = 0; index < 4; index++)
            {
                string id = MultiPakId(index);
                if (index == 0 && rs232 || index == 3 && disk || !media.ContainsKey(id)) { continue; }
                if (Cartridge(media[id], out JsonNode? value))
                {
                    fitted[index] = value;
                    changed = true;
                }
            }

            if (changed)
            {
                moved.Remove("cartridge");
                moved.Remove("diskController");
                moved.Remove("rs232Pak");
                moved["multiPak"] = new JsonObject
                {
                    ["slots"] = fitted,
                    ["switch"] = cartridge is not null ? 3 : disk ? 4 : 1
                };
            }
        }
        else if (ports && configuration["multiPak"] is null
            || machine is "colecovision" or "msx" or "spectrum" or "pcjr" or "atarist"
                && configuration["cartridge"] is not JsonArray { Count: > 1 })
        {
            if (media.ContainsKey(CartridgeSlotIds.Cartridge)
                && (!ports
                    || configuration["cartridge"] is not null
                    || (!DiskController(configuration) && configuration.Bool("rs232Pak") != true))
                && Cartridge(media[CartridgeSlotIds.Cartridge], out JsonNode? value))
            {
                // The MSX's board and RAM file are the launch's cartridge's, which may come back.
                // A launch without one has no use for a board.
                if (machine == "msx") { KeepLaunched(configuration, moved, "cartridge", LaunchCartridge, value); }

                if (value is null) { moved.Remove("cartridge"); }
                else if (value is JsonObject pack)
                {
                    moved["cartridge"] = pack["path"]?.DeepClone();
                    if (ports && pack["autostart"] is { } autostart)
                    {
                        moved["autostart"] = autostart.DeepClone();
                    }
                }

                changed = true;
            }

            if (machine is "msx" or "pcjr"
                && media.ContainsKey(CartridgeSlotIds.SecondCartridge)
                && Cartridge(media[CartridgeSlotIds.SecondCartridge], out JsonNode? second))
            {
                if (machine == "msx")
                {
                    KeepLaunched(configuration, moved, "cartridge2", SecondLaunchCartridge, second);
                }

                if (second is null) { moved.Remove("cartridge2"); }
                else if (second is JsonObject pack) { moved["cartridge2"] = pack["path"]?.DeepClone(); }
                changed = true;
            }
        }

        return changed ? moved : configuration;
    }

    // Names the launch's own cartridge of an MSX's slot when the slot has another now.
    private static void KeepLaunched(JsonObject configuration, JsonObject moved, string option, string launched, JsonNode? now)
    {
        if (configuration[launched] is not null) { return; }
        if (configuration.FullPath(option) is not { } path) { moved.Remove($"{option}Board"); }
        else if (!string.Equals((now as JsonObject)?.String("path"), path, PathComparison)) { moved[launched] = path; }
    }

    private static string MultiPakId(int index) => index switch
    {
        0 => CartridgeSlotIds.MultiPakSlot1,
        1 => CartridgeSlotIds.MultiPakSlot2,
        2 => CartridgeSlotIds.MultiPakSlot3,
        _ => CartridgeSlotIds.MultiPakSlot4
    };

    private static bool HasMultiPakMedia(JsonObject media) =>
        media.ContainsKey(CartridgeSlotIds.MultiPakSlot1)
            || media.ContainsKey(CartridgeSlotIds.MultiPakSlot2)
            || media.ContainsKey(CartridgeSlotIds.MultiPakSlot3)
            || media.ContainsKey(CartridgeSlotIds.MultiPakSlot4);

    private static bool ImplicitMultiPak(JsonObject configuration, out bool disk, out bool rs232)
    {
        disk = DiskController(configuration);
        rs232 = configuration.Bool("rs232Pak") == true;
        int paks = (configuration.String("cartridge") is not null ? 1 : 0) + (disk ? 1 : 0) + (rs232 ? 1 : 0);
        return paks >= 2;
    }

    private static bool DiskController(JsonObject configuration)
    {
        bool disks = configuration["disks"] is JsonArray list
            && list.Any(path => path?.GetValueKind() == System.Text.Json.JsonValueKind.String);

        if (configuration["disks"] is JsonValue && configuration.String("disks") is { Length: > 0 }) { disks = true; }

        // A Dragon's launch that names its DOS fits the controller it runs on.
        bool dos = configuration.String("dragonDos") is not null || configuration.String("dosRom") is not null;
        if (dos && configuration.String("machine") == DebugMachines.Dragon) { disks = true; }
        return configuration.Bool("diskController") ?? disks;
    }

    private static bool Cartridge(JsonNode? saved, out JsonNode? value)
    {
        value = null;
        if (saved is null
            || saved is JsonValue nullValue && nullValue.GetValueKind() == System.Text.Json.JsonValueKind.Null)
        {
            return true;
        }

        if (saved is not JsonObject entry
            || entry.String("path") is not { } path
            || !Path.IsPathFullyQualified(path)
            || !File.Exists(path))
        {
            return false;
        }

        if (entry.String("sha256") is { } hash)
        {
            try
            {
                _ = MediaActions.CartridgeImage(path, hash);
            }
            catch (Exception error) when (error is ArgumentException or InvalidOperationException)
            {
                // Restore reports the saved revision's problem; the launch's image stays in place.
                return false;
            }
        }

        value = entry.Bool("autostart") is { } autostart
            ? new JsonObject { ["path"] = path, ["autostart"] = autostart }
            : new JsonObject { ["path"] = path };

        return true;
    }

    private static string? SavedPath(JsonObject media, string id) =>
        media[id] is JsonObject slot && Text(slot, "path") is { } path && Path.IsPathFullyQualified(path) && File.Exists(path)
            ? path
            : null;

    private static string? Text(JsonObject configuration, string name) =>
        configuration[name] is JsonValue value && value.TryGetValue(out string? text) ? text : null;
}
