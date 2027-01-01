// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  The file the person's own ROM sets are in: a catalog, beside their settings.
/// </summary>
/// <param name="path">Its full path. It need not be there yet.</param>
internal sealed class RomSetFile(string path)
{
    /// <summary>
    ///  The file's name.
    /// </summary>
    internal const string FileName = "roms.retrocore";

    private const string Prefix = "my-";

    /// <summary>
    ///  Gets the file the person's own sets are in, beside their settings.
    /// </summary>
    /// <param name="places">The places.</param>
    /// <returns>Its path.</returns>
    internal static string For(RetrocorePlaces places) => Path.Join(Path.GetDirectoryName(places.Settings), FileName);

    private static readonly JsonSerializerOptions s_indented = new() { WriteIndented = true };

    /// <summary>
    ///  Gets an id for a new set.
    /// </summary>
    /// <param name="catalog">The known sets.</param>
    /// <param name="name">Its name.</param>
    /// <returns>One no other set has.</returns>
    internal static string NewId(RomCatalog catalog, string name)
    {
        string plain = Prefix + string.Concat(name.Select(letter => char.IsAsciiLetterOrDigit(letter) ? char.ToLowerInvariant(letter) : '-')).Trim('-');
        string id = plain;
        for (int next = 2; catalog.TryGetSet(id, out _); next++) { id = $"{plain}-{next}"; }
        return id;
    }

    /// <summary>
    ///  Keeps a set, in place of the one with its id.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="roms">The ROMs it has that no catalog knows.</param>
    /// <exception cref="InvalidDataException">The file is not a catalog.</exception>
    /// <exception cref="IOException">It cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be written.</exception>
    internal void Save(RomSet set, IEnumerable<RomEntry> roms)
    {
        JsonObject root = Read();
        JsonObject chosen = [];
        foreach ((string socket, RomChoice rom) in set.Roms)
        {
            chosen[socket] = rom.IsLive ? new JsonObject { ["sdk"] = rom.Id } : rom.Id;
        }

        JsonObject entry = new() { ["name"] = set.Name };
        if (set.Description is not null) { entry["description"] = set.Description; }
        entry["hardware"] = set.Hardware.ToJsonArray();
        if (set.BasedOn is not null) { entry["basedOn"] = set.BasedOn; }
        entry["roms"] = chosen;
        Child(root, "sets")[set.Id] = entry;

        if (root["roms"] is not JsonArray list) { root["roms"] = list = []; }
        foreach (RomEntry rom in roms)
        {
            list.Add((JsonNode)new JsonObject
            {
                ["id"] = rom.Id,
                ["title"] = rom.Title,
                ["size"] = rom.Key.Size,
                ["sha256"] = rom.Key.Sha256,
                ["fits"] = rom.Fits.ToJsonArray(),
                ["names"] = rom.Names.ToJsonArray(),
            });
        }

        Write(root);
    }

    /// <summary>
    ///  Names a set again. The machines that have it keep it.
    /// </summary>
    /// <param name="id">Its id.</param>
    /// <param name="name">Its new name.</param>
    /// <exception cref="InvalidDataException">The file is not a catalog.</exception>
    /// <exception cref="IOException">It cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be written.</exception>
    internal void Rename(string id, string name)
    {
        JsonObject root = Read();
        if (root.Object("sets").Object(id) is not { } set) { return; }
        set["name"] = name;
        Write(root);
    }

    /// <summary>
    ///  Deletes a set. The ROMs it had stay known.
    /// </summary>
    /// <param name="id">Its id.</param>
    /// <exception cref="InvalidDataException">The file is not a catalog.</exception>
    /// <exception cref="IOException">It cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be written.</exception>
    internal void Delete(string id)
    {
        JsonObject root = Read();
        if (root.Object("sets")?.Remove(id) != true) { return; }
        if (root.Object("defaults") is { } defaults)
        {
            foreach (string hardware in defaults.Where(each => (string?)each.Value == id).Select(each => each.Key).ToArray())
            {
                defaults.Remove(hardware);
            }
        }

        Write(root);
    }

    /// <summary>
    ///  Makes a set the default of the hardware it is for.
    /// </summary>
    /// <param name="set">The set, the person's own or one of Retrocore's.</param>
    /// <param name="catalog">The known hardware.</param>
    internal void MakeDefault(RomSet set, RomCatalog catalog)
    {
        JsonObject root = Read();
        JsonObject defaults = Child(root, "defaults");
        foreach (string id in set.Hardware)
        {
            // The one the hardware came with needs no entry.
            bool isOriginal = catalog.TryGetHardware(id, out RomHardware? hardware) && hardware.DefaultSet == set.Id;
            if (isOriginal) { defaults.Remove(id); }
            else { defaults[id] = set.Id; }
        }

        if (defaults.Count == 0) { root.Remove("defaults"); }
        Write(root);
    }

    private JsonObject Read()
    {
        if (!File.Exists(path)) { return []; }
        try
        {
            return JsonNode.Parse(File.ReadAllText(path)) as JsonObject ?? throw new InvalidDataException($"{path} is not a JSON object.");
        }
        catch (JsonException exception)
        {
            throw new InvalidDataException($"{path} is not JSON: {exception.Message}", exception);
        }
    }

    private void Write(JsonObject root)
    {
        if (Path.GetDirectoryName(path) is { Length: > 0 } folder) { Directory.CreateDirectory(folder); }
        AtomicFile.WriteAllText(path, root.ToJsonString(s_indented));
    }

    private static JsonObject Child(JsonObject root, string name)
    {
        if (root[name] is JsonObject child) { return child; }
        JsonObject made = [];
        root[name] = made;
        return made;
    }
}
