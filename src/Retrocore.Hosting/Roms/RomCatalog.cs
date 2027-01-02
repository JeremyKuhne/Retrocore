// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using System.Globalization;
using System.Reflection;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  The hardware with ROM chips, the known ROMs and the sets they make up.
/// </summary>
/// <remarks>
///  <para>
///   Retrocore's own catalog is built in. A <c>roms.retrocore</c> file has the same shape, and adds to it; an id or a
///   ROM that both have keeps the built-in description.
///  </para>
///  <code>
///   {
///     "hardware": { "disk2": { "name": "Disk II", "defaultSet": "disk2-16", "sockets": { "p5": { "name": "P5", "size": 256 } } } },
///     "roms": [ { "id": "341-0027", "title": "Boot ROM", "size": 256, "sha256": "DE1E...", "fits": ["disk2/p5"], "names": [] } ],
///     "sets": { "disk2-16": { "name": "16-sector", "hardware": ["disk2"], "roms": { "p5": "341-0027" } } }
///   }
///  </code>
/// </remarks>
internal sealed class RomCatalog
{
    private const string BuiltInSuffix = ".roms.retrocore";
    private const int LargestRom = 16 * 1024 * 1024;

    private static readonly JsonDocumentOptions s_strict = new() { AllowDuplicateProperties = false };
    private static readonly Lazy<RomCatalog> s_builtIn = new(LoadBuiltIn);

    // The last one asked for with the person's sets, as each machine built asks for it.
    private static Tuple<string, RomCatalog>? s_last;

    private readonly Dictionary<string, RomHardware> _hardware = [];
    private readonly Dictionary<string, RomEntry> _roms = [];
    private readonly Dictionary<string, RomSet> _sets = [];
    private readonly Dictionary<RomKey, (RomEntry Rom, string? Order)> _keys = [];
    private readonly Dictionary<string, string> _defaults = [];

    /// <summary>
    ///  Gets Retrocore's own catalog.
    /// </summary>
    internal static RomCatalog BuiltIn => s_builtIn.Value;

    /// <summary>
    ///  Gets the hardware.
    /// </summary>
    internal IReadOnlyCollection<RomHardware> Hardware => _hardware.Values;

    /// <summary>
    ///  Gets the ROMs.
    /// </summary>
    internal IReadOnlyCollection<RomEntry> Roms => _roms.Values;

    /// <summary>
    ///  Gets the sizes that a known ROM's file can have. A file of any other size need not be read.
    /// </summary>
    internal HashSet<int> Sizes { get; } = [];

    /// <summary>
    ///  Reads a catalog.
    /// </summary>
    /// <param name="json">The catalog's text.</param>
    /// <param name="name">What to call it in an error, such as its path.</param>
    /// <returns>The catalog.</returns>
    /// <exception cref="InvalidDataException">It is not JSON, or not of the shape above.</exception>
    internal static RomCatalog Parse(string json, string name)
    {
        RomCatalog catalog = new();
        catalog.Add(json, name);
        return catalog;
    }

    /// <summary>
    ///  Gets a piece of hardware.
    /// </summary>
    /// <param name="id">Its id.</param>
    /// <param name="hardware">The hardware.</param>
    /// <returns>Whether there is one.</returns>
    internal bool TryGetHardware(string id, [NotNullWhen(returnValue: true)] out RomHardware? hardware) => _hardware.TryGetValue(id, out hardware);

    /// <summary>
    ///  Gets a ROM.
    /// </summary>
    /// <param name="id">Its id.</param>
    /// <param name="rom">The ROM.</param>
    /// <returns>Whether there is one.</returns>
    internal bool TryGetRom(string id, [NotNullWhen(returnValue: true)] out RomEntry? rom) => _roms.TryGetValue(id, out rom);

    /// <summary>
    ///  Gets a set.
    /// </summary>
    /// <param name="id">Its id.</param>
    /// <param name="set">The set.</param>
    /// <returns>Whether there is one.</returns>
    internal bool TryGetSet(string id, [NotNullWhen(returnValue: true)] out RomSet? set) => _sets.TryGetValue(id, out set);

    /// <summary>
    ///  Gets the ROM a file's bytes are.
    /// </summary>
    /// <param name="key">The bytes' key.</param>
    /// <param name="order">The order the bytes are in when it isn't the chip's own, else null.</param>
    /// <returns>The ROM, or null when it is not a known one.</returns>
    internal RomEntry? Identify(RomKey key, out string? order)
    {
        bool found = _keys.TryGetValue(key, out (RomEntry Rom, string? Order) known);
        order = known.Order;
        return found ? known.Rom : null;
    }

    /// <summary>
    ///  Gets the sets that go in a piece of hardware's sockets: those made for it first, then those made for other
    ///  hardware with the same board.
    /// </summary>
    /// <param name="hardware">The hardware.</param>
    /// <returns>The sets.</returns>
    internal IEnumerable<RomSet> SetsFor(RomHardware hardware) => _sets.Values
        .Where(set => set.Hardware.Any(id => _hardware.TryGetValue(id, out RomHardware? other) && other.Board == hardware.Board))
        .OrderBy(set => set.Hardware.Contains(hardware.Id) ? 0 : 1);

    /// <summary>
    ///  Gets the ROMs made for a socket.
    /// </summary>
    /// <param name="hardware">The hardware.</param>
    /// <param name="socket">The socket.</param>
    /// <returns>The ROMs.</returns>
    internal IEnumerable<RomEntry> RomsFor(RomHardware hardware, RomSocket socket) =>
        _roms.Values.Where(rom => rom.Fits.Contains($"{hardware.Board}/{socket.Id}"));

    /// <summary>
    ///  Gets a socket's name as a ROM's <c>fits</c> has it, by the hardware whose board a model has: <c>cpc464/system</c>
    ///  for <c>cpc6128/system</c>.
    /// </summary>
    /// <param name="fit">The hardware's id and the socket's.</param>
    /// <returns>The name, or what was given for hardware that isn't known.</returns>
    internal string OnBoard(string fit) =>
        fit.Split('/') is [string id, string socket] && _hardware.TryGetValue(id, out RomHardware? hardware)
            ? $"{hardware.Board}/{socket}"
            : fit;

    /// <summary>
    ///  Gets the socket a ROM says it fits.
    /// </summary>
    /// <param name="fit">The board's id, a slash and the socket's id, such as <c>apple2-iie/ef</c>.</param>
    /// <returns>The socket, or null when there is none.</returns>
    internal RomSocket? SocketOf(string fit) => _hardware.Values
        .Where(hardware => fit.StartsWith($"{hardware.Board}/", StringComparison.Ordinal))
        .SelectMany(hardware => hardware.Sockets)
        .FirstOrDefault(socket => fit.EndsWith($"/{socket.Id}", StringComparison.Ordinal));

    /// <summary>
    ///  Gets the ROM a set has in a socket, from the set it is based on when it names none itself.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="socket">The socket's id.</param>
    /// <returns>The ROM, or null when the set leaves the socket empty.</returns>
    /// <exception cref="InvalidDataException">The set is based on one that is not there, or on itself.</exception>
    internal RomChoice? RomOf(RomSet set, string socket)
    {
        HashSet<string> seen = [];
        for (RomSet each = set; ; )
        {
            if (each.Roms.TryGetValue(socket, out RomChoice? rom)) { return rom; }
            if (each.BasedOn is not { } based) { return null; }
            if (!seen.Add(each.Id)) { throw new InvalidDataException($"The ROM set {set.Name} is based on itself."); }
            each = _sets.TryGetValue(based, out RomSet? next)
                ? next
                : throw new InvalidDataException($"The ROM set {each.Name} is based on {based}, which isn't in the library.");
        }
    }

    /// <summary>
    ///  Gets whether a set is another, or is based on it, directly or through others.
    /// </summary>
    /// <param name="set">The set's id, or null for none.</param>
    /// <param name="other">The other's.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsBasedOn(string? set, string other)
    {
        HashSet<string> seen = [];
        string? each = set;
        while (each is not null && each != other && seen.Add(each)) { each = _sets.GetValueOrDefault(each)?.BasedOn; }
        return each == other;
    }

    /// <summary>
    ///  Gets the set that a set is based on in the end, one of Retrocore's own.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <returns>Its id, or the set's own when it is based on none.</returns>
    internal string RootOf(RomSet set)
    {
        HashSet<string> seen = [];
        RomSet each = set;
        while (each.BasedOn is { } based && seen.Add(each.Id) && _sets.TryGetValue(based, out RomSet? next))
        {
            each = next;
        }

        return each.Id;
    }

    /// <summary>
    ///  Gets Retrocore's own catalog with the person's sets added, and the ROMs published in the places ROMs come from.
    /// </summary>
    /// <param name="path">Their <see cref="RomSetFile"/>, or null for none.</param>
    /// <param name="places">The places, or null for none.</param>
    /// <returns>
    ///  The catalog. A file that isn't there or can't be read adds nothing to it, and a set based on one that isn't there
    ///  is left out. Of two ROMs with one id, the first place's is in it.
    /// </returns>
    internal static RomCatalog With(string? path, IEnumerable<RomPlace>? places = null)
    {
        string? text = null;
        try
        {
            if (path is not null && File.Exists(path)) { text = File.ReadAllText(path); }
        }
        catch (Exception exception) when (LaunchRoms.IsUnreadable(exception))
        {
            // The same as none.
        }

        List<(string Place, string Text)> published = [];
        foreach (string place in (places ?? []).Where(place => place.IsOn).Select(place => place.Path).OfType<string>())
        {
            if (RomPackage.CatalogIn(place) is { } found) { published.Add((place, found)); }
        }

        if (text is null && published.Count == 0) { return BuiltIn; }
        string from = string.Join('\0', [path ?? "", text ?? "", .. published.Select(each => $"{each.Place}\0{each.Text}")]);
        if (s_last is { } last && last.Item1 == from) { return last.Item2; }
        RomCatalog catalog = LoadBuiltIn();
        if (text is not null && path is not null)
        {
            try
            {
                catalog.Add(text, path, isOwn: true);
                catalog.RemoveBroken();
            }
            catch (Exception exception) when (LaunchRoms.IsUnreadable(exception))
            {
                if (published.Count == 0) { return BuiltIn; }
                catalog = LoadBuiltIn();
            }
        }

        foreach ((string place, string json) in published)
        {
            try
            {
                catalog.Add(json, place, from: place);
            }
            catch (Exception exception) when (LaunchRoms.IsUnreadable(exception))
            {
                // Its ROMs before the one that is wrong are there.
            }
        }

        s_last = Tuple.Create(from, catalog);
        return catalog;
    }

    /// <summary>
    ///  Gets the set hardware has when none is chosen for it.
    /// </summary>
    /// <param name="hardware">The hardware.</param>
    /// <returns>The id of the person's default, or the one the hardware came with.</returns>
    internal string DefaultOf(RomHardware hardware) => _defaults.TryGetValue(hardware.Id, out string? set) && _sets.ContainsKey(set)
        ? set
        : hardware.DefaultSet;

    // Takes out the sets that are based on one that isn't there or on themselves, as a file changed by hand can have. A
    // machine that has one says that its set isn't in the library.
    private void RemoveBroken()
    {
        foreach (RomSet set in _sets.Values.Where(set => set.IsOwn).ToArray())
        {
            HashSet<string> seen = [];
            RomSet? each = set;
            while (each?.BasedOn is { } based)
            {
                each = seen.Add(each.Id) ? _sets.GetValueOrDefault(based) : null;
            }

            if (each is null) { _sets.Remove(set.Id); }
        }
    }

    private static RomCatalog LoadBuiltIn()
    {
        RomCatalog catalog = new();
        Assembly assembly = typeof(RomCatalog).Assembly;
        foreach (string name in assembly.GetManifestResourceNames().Where(name => name.EndsWith(BuiltInSuffix, StringComparison.Ordinal)))
        {
            using Stream stream = assembly.GetManifestResourceStream(name) ?? throw new InvalidOperationException($"{name} is not built in.");
            using StreamReader reader = new(stream);
            catalog.Add(reader.ReadToEnd(), name);
        }

        return catalog;
    }

    // A place's catalog, whose path is given, adds only ROMs.
    private void Add(string json, string name, bool isOwn = false, string? from = null)
    {
        JsonObject read;
        try
        {
            read = JsonNode.Parse(json, documentOptions: s_strict) as JsonObject ?? throw new InvalidDataException($"{name} is not a JSON object.");
        }
        catch (JsonException exception)
        {
            throw new InvalidDataException($"{name} is not JSON: {exception.Message}", exception);
        }

        try
        {
            if (from is not null)
            {
                foreach (JsonNode? node in read["roms"]?.AsArray() ?? [])
                {
                    AddRom(Rom(Object(node)) with { From = from });
                }

                return;
            }

            foreach ((string id, JsonNode? node) in read["hardware"]?.AsObject() ?? [])
            {
                JsonObject entry = Object(node);
                string board = entry.String("board") ?? id;
                IReadOnlyList<RomSocket> sockets = entry["sockets"] is { } own
                    ? [.. own.AsObject().Select(socket => Socket(socket.Key, Object(socket.Value)))]
                    : _hardware.TryGetValue(board, out RomHardware? shared)
                        ? shared.Sockets
                        : throw new InvalidDataException($"{name}: {id} has no sockets, and there is no {board}.");

                _hardware.TryAdd(id, new(id, Required(entry, "name"), board, Required(entry, "defaultSet"), sockets, entry.String("place"), entry.String("model")));
            }

            foreach ((string id, JsonNode? set) in read["defaults"]?.AsObject() ?? []) { _defaults[id] = Text(set); }
            foreach (JsonNode? node in read["roms"]?.AsArray() ?? [])
            {
                AddRom(Rom(Object(node)));
            }

            foreach ((string id, JsonNode? node) in read["sets"]?.AsObject() ?? [])
            {
                JsonObject entry = Object(node);
                _sets.TryAdd(id, new(
                    id,
                    Required(entry, "name"),
                    entry.String("description"),
                    Strings(entry, "hardware"),
                    entry.String("basedOn"),
                    (entry["roms"]?.AsObject() ?? []).ToDictionary(rom => rom.Key, rom => Choice(rom.Value)),
                    isOwn));
            }
        }
        catch (InvalidOperationException exception)
        {
            // A value of another kind than the shape's.
            throw new InvalidDataException($"{name} is not a catalog of ROMs: {exception.Message}", exception);
        }

        JsonObject Object(JsonNode? node) => node as JsonObject ?? throw new InvalidDataException($"{name}: an entry is not an object.");

        string Required(JsonObject entry, string key) => entry.String(key) is { Length: > 0 } value
            ? value
            : throw new InvalidDataException($"{name}: an entry has no {key}.");

        int Size(JsonObject entry) => entry.Int("size") is > 0 and <= LargestRom and int size
            ? size
            : throw new InvalidDataException($"{name}: an entry has no size, or one over {LargestRom:N0} bytes.");

        int Address(string text) => int.TryParse(text.AsSpan().TrimStart('$'), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out int address) && address >= 0
            ? address
            : throw new InvalidDataException($"{name}: '{text}' isn't an address such as $C000.");

        RomKey Key(JsonObject entry, int size) => new(size, Required(entry, "sha256").ToUpperInvariant());

        RomSocket Socket(string id, JsonObject entry) => new(
            id,
            Required(entry, "name"),
            Size(entry),
            entry.String("address") is { } address ? Address(address) : 0,
            entry.String("kind") == "logic",
            entry.Bool("optional") ?? false,
            entry.String("description"),
            entry.Int("every") ?? 1,
            entry.String("upper") is { } upper ? Address(upper) : null);

        RomEntry Rom(JsonObject entry)
        {
            int size = Size(entry);
            return new(
                Required(entry, "id"),
                Key(entry, size),
                Required(entry, "title"),
                entry.String("description"),
                Strings(entry, "fits"),
                Strings(entry, "names"),
                entry.String("sdk"),
                [
                    .. (entry["readings"]?.AsArray() ?? [])
                        .Select(Object)
                        .Select(reading => new RomReading(Key(reading, reading["size"] is null ? size : Size(reading)), Required(reading, "order")))
                        .Where(reading => RomOrders.Knows(reading.Order)),
                ])
            {
                Patch = entry["patch"] is { } patch ? RomPatch.Read(Object(patch), size) : null,
            };
        }
    }

    private void AddRom(RomEntry rom)
    {
        if (!_roms.TryAdd(rom.Id, rom)) { return; }
        Sizes.Add(rom.Key.Size);
        _keys.TryAdd(rom.Key, (rom, null));
        foreach (RomReading reading in rom.Readings)
        {
            Sizes.Add(reading.Key.Size);
            _keys.TryAdd(reading.Key, (rom, reading.Order));
        }
    }

    // A ROM's id, or { "sdk": "my-iie-fixes/firmware" } for a live one.
    private static RomChoice Choice(JsonNode? value) => value.String("sdk") is { } live ? new(live, IsLive: true) : new(Text(value), IsLive: false);

    private static string Text(JsonNode? value) => (string?)value ?? throw new InvalidOperationException("null isn't text.");

    private static string[] Strings(JsonObject entry, string key) => [.. (entry[key]?.AsArray() ?? []).Select(Text)];
}
