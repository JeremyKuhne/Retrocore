// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Media.Floppy;

/// <summary>
///  The copies of one sector that a flux image's revolutions read, at one place on the track.
/// </summary>
/// <param name="place">
///  Where on the track the sector is, as a fraction of a revolution from the index, or from the first capture's start when it has none.
/// </param>
internal sealed class FluxSectorCopies(double place) : List<FluxSector>
{
    /// <summary>
    ///  Gets where on the track the sector is, as a fraction of a revolution.
    /// </summary>
    public double Place { get; } = place;

    /// <summary>
    ///  Gets whether a sector has these copies' ID and density.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether it matches.</returns>
    public bool Matches(FluxSector sector)
    {
        if (Count == 0) { return false; }
        FluxSector first = this[0];
        return (first.Track, first.Side, first.Sector, first.SizeCode, first.DoubleDensity)
            == (sector.Track, sector.Side, sector.Sector, sector.SizeCode, sector.DoubleDensity);
    }

    /// <summary>
    ///  Gets whether other copies have these copies' ID and density.
    /// </summary>
    /// <param name="other">The other copies.</param>
    /// <returns>Whether they match.</returns>
    public bool SameId(FluxSectorCopies other) => other.Count > 0 && Matches(other[0]);

    /// <summary>
    ///  Gets the copy to keep: the first whose data CRC matched, else the data and mark most copies with a good ID read.
    /// </summary>
    /// <returns>The copy, or null when no copy with a good ID had data.</returns>
    public FluxSector? Best()
    {
        List<(FluxSector Copy, byte[] Data)> read = [];
        foreach (FluxSector copy in this)
        {
            if (!copy.IdCrcError && copy.Data is { } data) { read.Add((copy, data)); }
        }

        if (read.Count == 0) { return null; }
        return read.FirstOrDefault(copy => !copy.Copy.DataCrcError).Copy
            ?? read.GroupBy(copy => Convert.ToHexString(copy.Data) + copy.Copy.DataAddressMark.ToString("X2", CultureInfo.InvariantCulture))
                .OrderByDescending(group => group.Count())
                .First()
                .First()
                .Copy;
    }
}