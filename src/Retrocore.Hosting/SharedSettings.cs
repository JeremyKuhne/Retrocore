// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What the hosts share in the roaming <c>settings.json</c> (<see cref="RetrocorePlaces.Settings"/>): for now, the
///  machines starred, by id, under <c>machines</c>.
/// </summary>
/// <remarks>
///  <para>
///   Roaming settings hold preferences and no paths, so a machine is starred by its id, which its file keeps however it
///   is moved or renamed. Retrocore Desktop keeps its own settings under <c>desktop</c>; each writer keeps every key it
///   does not write, holding <c>settings.json.lock</c> beside the file while it reads, merges and replaces it, as
///   Retrocore Desktop does, so two writers never lose each other's change. A file that is not JSON is left as it is.
///  </para>
///  <code>
///   { "machines": { "starred": [ "0b7f…" ] }, "desktop": { … } }
///  </code>
/// </remarks>
internal static class SharedSettings
{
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
        if (Read(path) is { } root && root["machines"]?["starred"] is JsonArray list)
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
    internal static void Star(string path, string id, bool starred)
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
                root = JsonNode.Parse(File.ReadAllText(path)) as JsonObject
                    ?? throw new InvalidDataException($"{path} is not a JSON object, so Retrocore leaves it alone.");
            }
            catch (JsonException exception)
            {
                throw new InvalidDataException($"{path} is not JSON, so Retrocore leaves it alone.", exception);
            }
        }
        else
        {
            root = [];
        }

        if (root["machines"] is not JsonObject machines)
        {
            machines = [];
            root["machines"] = machines;
        }

        List<string> ids = [.. (machines["starred"] as JsonArray ?? [])
            .Select(entry => entry is JsonValue value && value.TryGetValue(out string? text) ? text : null)
            .OfType<string>()
            .Distinct()];

        if (ids.Contains(id) == starred) { return; }
        if (starred) { ids.Add(id); }
        else { ids.Remove(id); }

        machines["starred"] = new JsonArray([.. ids.Select(entry => (JsonNode)entry)]);
        AtomicFile.WriteAllText(path, root.ToJsonString(s_indented));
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
            return File.Exists(path) ? JsonNode.Parse(File.ReadAllText(path)) as JsonObject : null;
        }
        catch (Exception exception) when (exception is JsonException or IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }
}
