// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The media a launch reads before restoring saved state: the Lisa's floppy and ProFile, and the Apple II's
///  Retrocore Block Controller, whose card the launch installs with its block <c>diskImage</c> or empty.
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
    ///  Gets how paths compare as files do on this system: without case on Windows and macOS, by case elsewhere.
    /// </summary>
    internal static StringComparison PathComparison { get; } = OperatingSystem.IsWindows() || OperatingSystem.IsMacOS()
        ? StringComparison.OrdinalIgnoreCase
        : StringComparison.Ordinal;

    /// <summary>
    ///  Gets a launch configuration with the media a saved machine gives in place of its own.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <param name="saved">The saved machine, or null; a node that is not one gives nothing.</param>
    /// <returns>
    ///  The configuration, or a copy with the saved Lisa drives or the saved slot 7 block image in place of the
    ///  launch's own, so a superseded launch image need not be read.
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
        if (saved is not JsonObject state
            || state["media"] is not JsonObject media
            || media[BlockController] is not JsonObject slot
            || slot["path"] is not JsonValue value
            || !value.TryGetValue(out string? path)
            || !Path.IsPathFullyQualified(path)
            || !BlockImage(path)
            || !File.Exists(path))
        {
            return configuration;
        }

        // The launch's image is slot 7's only when it is a block image the launch does not give the Disk II: by name,
        // or by its ROM dumps with no controller named.
        string? controller = Text(configuration, "diskController");
        if (Text(configuration, "diskImage") is not { } launched
            || !BlockImage(launched)
            || controller == "diskII"
            || (controller is null && configuration["diskBootRom"] is not null)
            || string.Equals(Path.GetFullPath(launched), path, PathComparison))
        {
            return configuration;
        }

        JsonObject moved = (JsonObject)configuration.DeepClone();
        moved["diskImage"] = path;
        return moved;
    }

    private static string? SavedPath(JsonObject media, string id) =>
        media[id] is JsonObject slot && Text(slot, "path") is { } path && Path.IsPathFullyQualified(path) && File.Exists(path)
            ? path
            : null;

    private static bool BlockImage(string path) => Path.GetExtension(path).ToLowerInvariant() is ".po" or ".hdv" or ".2mg";

    private static string? Text(JsonObject configuration, string name) =>
        configuration[name] is JsonValue value && value.TryGetValue(out string? text) ? text : null;
}
