// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What the hosts share in the roaming <c>settings.json</c> (<see cref="RetrocorePlaces.Settings"/>): the machines
///  starred, by id, under <c>machines</c>; the media history's settings under <c>media.history</c>, which VS Code
///  keeps in step with its own <c>retrocore.media.history.*</c>; and <c>media.mirrorUnsaved</c>, whether a machine's
///  unsaved media are copied beside its machine file (<see cref="UnsavedMirror"/>), which is on when not given.
/// </summary>
/// <remarks>
///  <para>
///   Roaming settings hold preferences and no paths, so a machine is starred by its id, which its file keeps however it
///   is moved or renamed. Retrocore Desktop keeps its own settings under <c>desktop</c>; each writer keeps every key it
///   does not write, holding <c>settings.json.lock</c> beside the file while it reads, merges and replaces it, as
///   Retrocore Desktop does, so two writers never lose each other's change. A file that is not JSON is left as it is.
///  </para>
///  <code>
///   {
///     "machines": { "starred": [ "0b7f…" ] },
///     "media": { "history": { "enabled": true, "size": 1024 }, "mirrorUnsaved": true },
///     "desktop": { … }
///   }
///  </code>
/// </remarks>
internal static class SharedSettings
{
    /// <summary>
    ///  The fewest megabytes the media history's size can be, as VS Code's <c>retrocore.media.history.size</c> allows.
    /// </summary>
    internal const int MinimumSize = 16;

    // Refuses an object that names a key twice, anywhere in the file, as JsonObject would throw for it later.
    private static readonly JsonDocumentOptions s_strict = new() { AllowDuplicateProperties = false };

    private static readonly JsonSerializerOptions s_indented = new()
    {
        WriteIndented = true,
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    /// <summary>
    ///  Gets the ids of the machines starred.
    /// </summary>
    /// <param name="path">The settings file.</param>
    /// <returns>The ids, none when the file is missing or cannot be read.</returns>
    internal static HashSet<string> Starred(string path)
    {
        HashSet<string> starred = [];
        if (Read(path) is { } root && root["machines"] is JsonObject machines && machines["starred"] is JsonArray list)
        {
            foreach (JsonNode? entry in list)
            {
                if (entry is JsonValue value && value.TryGetValue(out string? id)) { starred.Add(id); }
            }
        }

        return starred;
    }

    /// <summary>
    ///  Stars a machine, or takes its star away, keeping everything else the file holds.
    /// </summary>
    /// <param name="path">The settings file.</param>
    /// <param name="id">The machine's id.</param>
    /// <param name="starred">Whether it is starred.</param>
    /// <exception cref="InvalidDataException">
    ///  The file is there but is not a JSON object, so it is left alone.
    /// </exception>
    /// <exception cref="IOException">The file cannot be written, or another writer holds it past a moment.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal static void Star(string path, string id, bool starred) => Change(path, root =>
    {
        if (root["machines"] is not JsonObject machines)
        {
            machines = [];
            root["machines"] = machines;
        }

        List<string> ids = [.. (machines["starred"] as JsonArray ?? [])
            .Select(entry => entry is JsonValue value && value.TryGetValue(out string? text) ? text : null)
            .OfType<string>()
            .Distinct()];

        if (ids.Contains(id) == starred) { return false; }
        if (starred) { ids.Add(id); }
        else { ids.Remove(id); }

        machines["starred"] = new JsonArray([.. ids.Select(entry => (JsonNode)entry)]);
        return true;
    });

    /// <summary>
    ///  Gets whether a machine's unsaved media are copied into its <c>Unsaved\</c> folder: <c>media.mirrorUnsaved</c>,
    ///  true when the file does not give it as false.
    /// </summary>
    /// <param name="path">The settings file.</param>
    /// <returns>
    ///  Whether they are, or null when the file is there but cannot be read, after a moment for one being replaced, as
    ///  it may say false.
    /// </returns>
    internal static bool? MirrorUnsaved(string path)
    {
        JsonObject? settings = Read(path);
        for (int attempt = 0; settings is null && File.Exists(path) && attempt < 3; attempt++)
        {
            Thread.Sleep(100);
            settings = Read(path);
        }

        if (settings is null) { return File.Exists(path) ? null : true; }
        return !(settings["media"] is JsonObject media
            && media["mirrorUnsaved"] is JsonValue value
            && value.TryGetValue(out bool on)
            && !on);
    }

    /// <summary>
    ///  Answers the language server's <c>retrocore/settings/get</c>: the media history's settings the file holds.
    /// </summary>
    /// <param name="path">The settings file.</param>
    /// <returns>
    ///  <c>settings</c>, the file; <c>modified</c>, when it was last written, in milliseconds since 1970 (UTC), or null
    ///  when it is not there; <c>media</c>, <c>{ history: { enabled, size }, mirrorUnsaved }</c>, each left out when
    ///  the file does not give it, or gives what the setting cannot be (a size under 16 megabytes); and <c>error</c>
    ///  when the file is there but cannot be read as a JSON object.
    /// </returns>
    internal static JsonObject Describe(string path)
    {
        JsonObject history = [];
        JsonObject mediaAnswer = new() { ["history"] = history };
        JsonObject answer = new()
        {
            ["settings"] = path,
            ["modified"] = File.Exists(path)
                ? new DateTimeOffset(File.GetLastWriteTimeUtc(path)).ToUnixTimeMilliseconds()
                : null,
            ["media"] = mediaAnswer,
        };

        JsonObject root;
        try
        {
            if (!File.Exists(path)) { return answer; }
            root = JsonNode.Parse(File.ReadAllText(path), documentOptions: s_strict) as JsonObject
                ?? throw new InvalidDataException($"{path} is not a JSON object.");
        }
        catch (Exception exception)
            when (exception is JsonException or InvalidDataException or IOException or UnauthorizedAccessException)
        {
            answer["error"] = exception.Message;
            return answer;
        }

        if (root["media"] is JsonObject mirroring
            && mirroring["mirrorUnsaved"] is JsonValue mirror
            && mirror.TryGetValue(out bool mirrored))
        {
            mediaAnswer["mirrorUnsaved"] = mirrored;
        }

        if (root["media"] is JsonObject media && media["history"] is JsonObject given)
        {
            if (given["enabled"] is JsonValue enabled && enabled.TryGetValue(out bool on)) { history["enabled"] = on; }
            if (given["size"] is JsonValue size && size.TryGetValue(out int megabytes) && megabytes >= MinimumSize)
            {
                history["size"] = megabytes;
            }
        }

        return answer;
    }

    /// <summary>
    ///  Answers the language server's <c>retrocore/settings/set</c>: writes the media history's settings given, keeping
    ///  everything else the file holds, and only when they differ from what it holds.
    /// </summary>
    /// <param name="path">The settings file.</param>
    /// <param name="args">
    ///  <c>{ media: { history: { enabled, size }, mirrorUnsaved } }</c>, any setting left out to keep it.
    /// </param>
    /// <returns>What <see cref="Describe"/> answers after the write.</returns>
    /// <exception cref="ArgumentException">A setting given is not what it can be.</exception>
    /// <exception cref="InvalidDataException">
    ///  The file is there but is not a JSON object, so it is left alone.
    /// </exception>
    /// <exception cref="IOException">The file cannot be written, or another writer holds it past a moment.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal static JsonObject Set(string path, JsonObject args)
    {
        JsonObject? given = args["media"] is JsonObject media ? media["history"] as JsonObject : null;
        bool? enabled = null;
        int? size = null;
        bool? mirror = null;
        if (args["media"] is JsonObject mirroring && mirroring["mirrorUnsaved"] is { } mirrorUnsaved)
        {
            mirror = mirrorUnsaved is JsonValue value && value.TryGetValue(out bool flag)
                ? flag
                : throw new ArgumentException("media.mirrorUnsaved must be true or false.");
        }

        if (given?["enabled"] is { } on)
        {
            enabled = on is JsonValue value && value.TryGetValue(out bool flag)
                ? flag
                : throw new ArgumentException("media.history.enabled must be true or false.");
        }

        if (given?["size"] is { } megabytes)
        {
            size = megabytes is JsonValue value && value.TryGetValue(out int number) && number >= MinimumSize
                ? number
                : throw new ArgumentException(
                    $"media.history.size must be a whole number of megabytes, at least {MinimumSize}.");
        }

        if (enabled is not null || size is not null || mirror is not null)
        {
            Change(path, root =>
            {
                if (root["media"] is not JsonObject media)
                {
                    media = [];
                    root["media"] = media;
                }

                bool changed = false;
                if (mirror is { } copies
                    && !(media["mirrorUnsaved"] is JsonValue before && before.TryGetValue(out bool mirrored) && mirrored == copies))
                {
                    media["mirrorUnsaved"] = copies;
                    changed = true;
                }

                if (enabled is null && size is null) { return changed; }

                if (media["history"] is not JsonObject history)
                {
                    history = [];
                    media["history"] = history;
                }

                if (enabled is { } flag
                    && !(history["enabled"] is JsonValue held && held.TryGetValue(out bool was) && was == flag))
                {
                    history["enabled"] = flag;
                    changed = true;
                }

                if (size is { } number
                    && !(history["size"] is JsonValue kept && kept.TryGetValue(out int had) && had == number))
                {
                    history["size"] = number;
                    changed = true;
                }

                return changed;
            });
        }

        return Describe(path);
    }

    // Reads the file, changes it and writes it back while holding the lock file beside it, writing nothing when the
    // change says it changed nothing; a file that is there but is not a JSON object is left alone.
    private static void Change(string path, Func<JsonObject, bool> change)
    {
        if (Path.GetDirectoryName(Path.GetFullPath(path)) is { Length: > 0 } directory)
        {
            Directory.CreateDirectory(directory);
        }

        using FileStream held = Hold(path + ".lock");
        JsonObject root;
        if (File.Exists(path))
        {
            try
            {
                root = JsonNode.Parse(File.ReadAllText(path), documentOptions: s_strict) as JsonObject
                    ?? throw new InvalidDataException($"{path} is not a JSON object, so Retrocore leaves it alone.");
            }
            catch (JsonException exception)
            {
                throw new InvalidDataException($"{path} cannot be read as JSON, so Retrocore leaves it alone.", exception);
            }
        }
        else
        {
            root = [];
        }

        if (change(root)) { AtomicFile.WriteAllText(path, root.ToJsonString(s_indented)); }
    }

    // Takes the lock file beside the settings, waiting a little for another writer that holds it.
    private static FileStream Hold(string path)
    {
        for (int attempt = 0; ; attempt++)
        {
            try
            {
                return new FileStream(path, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None);
            }
            catch (IOException) when (attempt < 40)
            {
                Thread.Sleep(25);
            }
        }
    }

    // The file's object, or null when it is missing or is not a JSON object.
    private static JsonObject? Read(string path)
    {
        try
        {
            return File.Exists(path) ? JsonNode.Parse(File.ReadAllText(path), documentOptions: s_strict) as JsonObject : null;
        }
        catch (Exception exception) when (exception is JsonException or IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }
}
