// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  What a look through all the places ROMs come from found: every place that has each known ROM, and the ROMs that SDK
///  folders build.
/// </summary>
internal sealed class RomSurvey
{
    private readonly Dictionary<string, IReadOnlyList<RomFound>> _found = [];

    private RomSurvey(RomCatalog catalog, IReadOnlyList<RomPlace> places)
    {
        Catalog = catalog;
        Places = places;
        List<RomTarget> live = [];
        List<IRomSource> sources = [];
        foreach (RomPlace place in places.Where(place => place.IsOn))
        {
            if (place.Path is not { } path)
            {
                // It is built only when its bytes are read.
                sources.Add(new RomSdkSource(RomSdkBuilds.All(), has: RomSdkBuilds.HasSources));
                continue;
            }

            // Looked through once here, and not again for each ROM it doesn't have.
            IReadOnlyDictionary<RomKey, RomFile> files = RomScanner.BuiltIn.Scan(path);
            sources.Add(new RomFolderSource(path, RomScanner.BuiltIn, files));
            live.AddRange(RomProject.In(path)?.Targets ?? []);
        }

        sources.Add(new RomPatchSource(catalog, [.. sources]));

        // Of two folders that build one of the same name, the first is used.
        Live = [.. live.DistinctBy(target => target.Id)];
        foreach (RomEntry rom in catalog.Roms)
        {
            _found[rom.Id] = [.. sources.Select(source => source.Find(rom)).OfType<RomFound>()];
        }
    }

    /// <summary>
    ///  Gets the known ROMs and sets.
    /// </summary>
    internal RomCatalog Catalog { get; }

    /// <summary>
    ///  Gets the places, those that are off too.
    /// </summary>
    internal IReadOnlyList<RomPlace> Places { get; }

    /// <summary>
    ///  Gets the ROMs that SDK folders build.
    /// </summary>
    internal IReadOnlyList<RomTarget> Live { get; }

    /// <summary>
    ///  Looks through the places, which can take a while for large folders.
    /// </summary>
    /// <param name="catalog">The known ROMs and sets.</param>
    /// <param name="places">The places, in order.</param>
    /// <returns>What is there.</returns>
    internal static RomSurvey Look(RomCatalog catalog, IReadOnlyList<RomPlace> places) => new(catalog, places);

    /// <summary>
    ///  Gets where a ROM is.
    /// </summary>
    /// <param name="rom">The ROM.</param>
    /// <returns>The places that have it, in order, so the first is the one used.</returns>
    internal IReadOnlyList<RomFound> FoundIn(RomEntry rom) => _found.TryGetValue(rom.Id, out IReadOnlyList<RomFound>? found) ? found : [];

    /// <summary>
    ///  Gets a ROM that an SDK folder builds.
    /// </summary>
    /// <param name="id">Its id.</param>
    /// <returns>The ROM, or null when no place that is on builds it.</returns>
    internal RomTarget? LiveRom(string id) => Live.FirstOrDefault(target => target.Id == id);

    /// <summary>
    ///  Gets whether a set's ROM is there.
    /// </summary>
    /// <param name="choice">The set's choice for a socket, or null for an empty one.</param>
    /// <returns>Whether it is, as an empty socket's always is.</returns>
    internal bool Has(RomChoice? choice) => choice switch
    {
        null => true,
        { IsLive: true } => LiveRom(choice.Id) is not null,
        _ => Catalog.TryGetRom(choice.Id, out RomEntry? rom) && FoundIn(rom).Count != 0,
    };
}
