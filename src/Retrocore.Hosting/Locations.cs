// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  <c>locations.json</c>, in local data: this PC's data folders and the libraries outside them.
/// </summary>
/// <remarks>
///  <para>
///   Paths are one PC's, so they are kept here rather than in the roaming settings. What a later version writes and
///   this one does not know, at the top or in an entry, is kept as it was when the file is written again.
///  </para>
///  <code>
///   {
///     "dataFolders": [
///       { "path": "C:\\Users\\pat\\Documents\\Retrocore", "default": true },
///       { "path": "\\\\nas\\retro" }
///     ],
///     "libraries": [ { "path": "D:\\Mirrors\\asimov", "readOnly": true } ]
///   }
///  </code>
/// </remarks>
internal sealed class Locations
{
    private static readonly JsonSerializerOptions s_indented = new() { WriteIndented = true };

    // Refuses an object that names a key twice, anywhere in the file, as JsonObject would throw for it later.
    private static readonly JsonDocumentOptions s_strict = new() { AllowDuplicateProperties = false };

    // The file as it was read, for the keys this version does not know.
    private readonly JsonObject _read;

    /// <summary>
    ///  Initializes empty locations, as for a PC with no <c>locations.json</c>.
    /// </summary>
    internal Locations() : this([], [], []) { }

    private Locations(JsonObject read, List<DataFolderLocation> dataFolders, List<LibraryLocation> libraries)
    {
        _read = read;
        DataFolders = dataFolders;
        Libraries = libraries;
    }

    /// <summary>
    ///  Gets the data folders, in the order they are listed.
    /// </summary>
    internal List<DataFolderLocation> DataFolders { get; }

    /// <summary>
    ///  Gets the libraries outside the data folders, in the order they are listed.
    /// </summary>
    internal List<LibraryLocation> Libraries { get; }

    /// <summary>
    ///  Reads the locations, or none when there is no file.
    /// </summary>
    /// <param name="path">The file, <see cref="RetrocorePlaces.LocationsFile"/>.</param>
    /// <returns>The locations.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file is not JSON, names a key twice in an object, or is not of the shape above.
    /// </exception>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read.</exception>
    internal static Locations Load(string path)
    {
        if (!File.Exists(path)) { return new Locations(); }
        try
        {
            JsonObject read = JsonNode.Parse(File.ReadAllText(path), documentOptions: s_strict) as JsonObject
                ?? throw new InvalidDataException($"{path} is not a JSON object.");

            return new Locations(
                read,
                [.. Entries(read, "dataFolders", path).Select(entry => new DataFolderLocation(
                    Text(entry, "path", path),
                    Flag(entry, "default", path),
                    entry))],
                [.. Entries(read, "libraries", path).Select(entry => new LibraryLocation(
                    Text(entry, "path", path),
                    Flag(entry, "readOnly", path),
                    entry))]);
        }
        catch (JsonException exception)
        {
            throw new InvalidDataException($"{path} is not JSON: {exception.Message}", exception);
        }

    }

    /// <summary>
    ///  Writes the locations atomically: to a file of its own beside them, then moved over them, so a write that fails
    ///  leaves the file as it was.
    /// </summary>
    /// <param name="path">The file, <see cref="RetrocorePlaces.LocationsFile"/>.</param>
    /// <exception cref="IOException">The file cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal void Save(string path)
    {
        JsonObject root = (JsonObject)_read.DeepClone();
        root["dataFolders"] = new JsonArray([.. DataFolders.Select(folder => (JsonNode)folder.ToJson())]);
        root["libraries"] = new JsonArray([.. Libraries.Select(library => (JsonNode)library.ToJson())]);

        if (Path.GetDirectoryName(Path.GetFullPath(path)) is { Length: > 0 } directory)
        {
            Directory.CreateDirectory(directory);
        }

        string temporary = $"{path}.{Environment.ProcessId}.{Guid.NewGuid():N}.saving";
        try
        {
            File.WriteAllText(temporary, root.ToJsonString(s_indented));
            File.Move(temporary, path, overwrite: true);
        }
        finally
        {
            File.Delete(temporary);
        }
    }

    /// <summary>
    ///  Gets an entry as it is written: the keys it was read with, with the path and its flag set again.
    /// </summary>
    /// <param name="read">The entry as it was read, or null for a new one.</param>
    /// <param name="path">The entry's path.</param>
    /// <param name="flag">The flag's key, which is left out when it is false.</param>
    /// <param name="value">The flag.</param>
    /// <returns>The entry.</returns>
    internal static JsonObject Entry(JsonObject? read, string path, string flag, bool value)
    {
        JsonObject entry = read is null ? [] : (JsonObject)read.DeepClone();
        entry["path"] = path;
        if (value) { entry[flag] = true; } else { entry.Remove(flag); }
        return entry;
    }

    // A list's entries, each an object; a file without the list has none.
    private static IEnumerable<JsonObject> Entries(JsonObject read, string name, string path) => read[name] switch
    {
        null => [],
        JsonArray list => list.Select(entry => entry as JsonObject
            ?? throw new InvalidDataException($"{path}: each of {name} must be an object.")),
        _ => throw new InvalidDataException($"{path}: {name} must be a list."),
    };

    // An entry's text, which it must have.
    private static string Text(JsonObject entry, string name, string path) =>
        entry[name] is JsonValue value && value.TryGetValue(out string? text) && text.Length > 0
            ? text
            : throw new InvalidDataException($"{path}: an entry has no {name}.");

    // An entry's flag, false when it has none.
    private static bool Flag(JsonObject entry, string name, string path) => entry[name] switch
    {
        null => false,
        JsonValue value when value.TryGetValue(out bool flag) => flag,
        _ => throw new InvalidDataException($"{path}: {name} must be true or false."),
    };

}
