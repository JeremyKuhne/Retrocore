// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  Chooses the ROMs of a machine's hardware from its configuration's <c>roms</c>.
/// </summary>
/// <remarks>
///  <para>
///   A piece of hardware is named by its id, or by its id, <c>@</c> and its slot for one card of several. Hardware with
///   no set of its own has its default set.
///  </para>
///  <code>
///   "roms": {
///     "sets": { "apple2-iie-enhanced": "apple2-iie-original", "disk2@5": "disk2-13" },
///     "chips": { "apple2-iie-enhanced/ef": "342-0303-A", "apple2-iie-enhanced/video": { "file": "my-video.bin" } }
///   }
///  </code>
///  <para>
///   A chip's <c>{ "sdk": "my-iie-fixes/firmware" }</c> is a live ROM: what an SDK folder among the places builds from its
///   sources as they are now, whatever its hash.
///  </para>
/// </remarks>
/// <param name="catalog">The known ROMs and sets.</param>
/// <param name="roms">The configuration's <c>roms</c>, or null for the defaults.</param>
/// <param name="sources">The places to look in, in order.</param>
internal sealed class RomSelector(RomCatalog catalog, JsonObject? roms, IReadOnlyList<IRomSource> sources)
{
    /// <summary>
    ///  Gets the known ROMs and sets.
    /// </summary>
    internal RomCatalog Catalog => catalog;

    // Patches are applied last, as a place that has the whole ROM needs no other.
    private readonly IReadOnlyList<IRomSource> _sources = [.. sources, new RomPatchSource(catalog, sources)];

    /// <summary>
    ///  Chooses a piece of hardware's ROMs and finds them.
    /// </summary>
    /// <param name="id">The hardware's id.</param>
    /// <param name="slot">The slot it is in, or null for the machine itself.</param>
    /// <param name="usual">The set it has when none is chosen, or null for its own default.</param>
    /// <returns>The choice. A ROM no place has is marked missing.</returns>
    /// <exception cref="ArgumentException">There is no such hardware in the library.</exception>
    internal RomSelection Select(string id, int? slot = null, string? usual = null)
    {
        RomHardware hardware = catalog.TryGetHardware(id, out RomHardware? known)
            ? known
            : throw new ArgumentException($"{id} isn't hardware in the ROM library.", nameof(id));

        string key = slot is { } number ? $"{id}@{number}" : id;
        JsonObject? sets = roms.Object("sets");
        string? chosen = sets.String(key) ?? sets.String(id);
        string standard = usual ?? catalog.DefaultOf(hardware);
        string wanted = chosen ?? standard;
        RomSet set = catalog.TryGetSet(wanted, out RomSet? named)
            ? named
            : new(wanted, wanted, Description: null, [id], BasedOn: null, new Dictionary<string, RomChoice>());

        JsonObject? chips = roms.Object("chips");
        return new(
            key,
            hardware,
            slot,
            set,
            IsSetGone: named is null,
            IsDefault: chosen is null,
            standard,
            [.. hardware.Sockets.Select(Socket)],
            [.. sources.Select(source => source.Name)]);

        RomChip Socket(RomSocket socket) => Chip(set, socket, chips?[$"{key}/{socket.Id}"] ?? chips?[$"{id}/{socket.Id}"]);
    }

    // A chosen file's bytes, in the chip's order when it is a dump known to be in another.
    private byte[] Bytes(string file)
    {
        byte[] bytes = File.ReadAllBytes(file);
        _ = catalog.Identify(RomKey.Of(bytes), out string? order);
        return order is null ? bytes : RomOrders.Restore(order, bytes);
    }

    private RomChip Chip(RomSet set, RomSocket socket, JsonNode? chosen)
    {
        if (chosen.String("file") is { } path)
        {
            string file = Path.GetFullPath(path);
            FileInfo info = new(file);
            string? problem = info.Exists && info.Length != socket.Size
                ? $"{file} has {info.Length:N0} bytes, and the socket takes {socket.Size:N0}"
                : null;

            RomFound? found = info.Exists && problem is null ? new(file, file, () => Bytes(file)) : null;
            return new(socket, Rom: null, found, IsOverride: true, file, Live: null, problem);
        }

        if (chosen.String("sdk") is { } live) { return Live(socket, live); }

        RomChoice? choice = chosen is JsonValue value && value.TryGetValue(out string? text)
            ? new(text, IsLive: false)
            : catalog.RomOf(set, socket.Id);

        if (choice is { IsLive: true }) { return Live(socket, choice.Id) with { IsOverride = false }; }
        string? id = choice?.Id;
        if (id is null) { return new(socket, Rom: null, Found: null, IsOverride: false, File: null); }
        if (!catalog.TryGetRom(id, out RomEntry? rom))
        {
            return new(socket, Rom: null, Found: null, chosen is not null, File: id, Live: null, $"{id} isn't in the ROM library");
        }

        return new(
            socket,
            rom,
            _sources.Select(source => source.Find(rom)).FirstOrDefault(found => found is not null),
            IsOverride: chosen is not null,
            File: null);
    }

    // Builds a live ROM. One that can't be built is missing, so the machine is there to be changed.
    private RomChip Live(RomSocket socket, string id)
    {
        RomTarget? target = sources.OfType<RomFolderSource>()
            .SelectMany(source => RomProject.In(source.Name)?.Targets ?? [])
            .FirstOrDefault(target => target.Id == id);

        if (target is null)
        {
            return Failed($"no SDK folder that is switched on builds {id}");
        }

        try
        {
            RomBuild built = target.Build();
            byte[] bytes = built.Bytes;
            RomFound found = new(target.Folder, Location: null, () => bytes)
            {
                Sources = built.Sources,
                Address = target.Address,
            };

            return bytes.Length == socket.Size
                ? new(socket, Rom: null, found, IsOverride: true, File: null, target)
                : Failed($"{target.DisplayName} builds {bytes.Length:N0} bytes, and the socket takes {socket.Size:N0}");
        }
        catch (Exception exception) when (LaunchRoms.IsUnreadable(exception))
        {
            return Failed($"{target.DisplayName} can't be built: {exception.Message}");
        }

        RomChip Failed(string problem) => new(socket, Rom: null, Found: null, IsOverride: true, File: id, target, problem);
    }
}
