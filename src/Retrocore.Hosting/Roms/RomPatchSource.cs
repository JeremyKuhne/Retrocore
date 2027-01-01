// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  Makes the ROMs that are published as patches, from the ROMs they are for wherever those come from.
/// </summary>
/// <param name="catalog">The library's ROMs.</param>
/// <param name="sources">The places ROMs come from, in order.</param>
internal sealed class RomPatchSource(RomCatalog catalog, IReadOnlyList<IRomSource> sources) : IRomSource
{
    /// <inheritdoc/>
    public string Name => "patches";

    /// <inheritdoc/>
    public RomFound? Find(RomEntry rom)
    {
        if (rom.Patch is not { } patch) { return null; }
        RomEntry original = catalog.Identify(patch.Base, out string? order) is { } known && order is null
            ? known
            : new(patch.BaseId, patch.Base, patch.BaseId, Description: null, rom.Fits, [], Sdk: null, []);

        foreach (IRomSource source in sources)
        {
            if (source.Find(original) is not { } found) { continue; }
            return new(rom.From ?? found.Source, Location: null, () => patch.Apply(found.Read()))
            {
                Note = $"Its patch, on {original.Id} from {found.Source}",
            };
        }

        return null;
    }
}
