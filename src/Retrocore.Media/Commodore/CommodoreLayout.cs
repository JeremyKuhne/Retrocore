// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  How a Commodore disk's sectors are numbered: those of one side or of a 1571's two, its second side's tracks 36 to 70.
/// </summary>
/// <param name="Dos">The DOS whose sectors the tracks have.</param>
/// <param name="Sides">The sides, 1 or 2.</param>
internal readonly record struct CommodoreLayout(CommodoreDos Dos, int Sides = 1)
{
    /// <summary>
    ///  Gets the tracks of all of its sides.
    /// </summary>
    internal int Tracks => GcrLayout.Tracks * Sides;

    /// <summary>
    ///  Gets its sectors.
    /// </summary>
    internal int Sectors => GcrLayout.SectorCount(Dos) * Sides;

    /// <summary>
    ///  Gets the bytes that its sectors hold.
    /// </summary>
    internal int Size => Sectors * GcrLayout.SectorSize;

    /// <summary>
    ///  Gets a track's sectors.
    /// </summary>
    /// <param name="track">The track, from 1.</param>
    /// <returns>How many.</returns>
    internal int SectorsOn(int track) => GcrLayout.SectorsOn(OnSide(track), Dos);

    /// <summary>
    ///  Gets a sector's place in an image of the sectors in order.
    /// </summary>
    /// <param name="track">The track, from 1.</param>
    /// <param name="sector">The sector.</param>
    /// <returns>Its place, from 0.</returns>
    internal int IndexOf(int track, int sector) =>
        ((track - 1) / GcrLayout.Tracks * GcrLayout.SectorCount(Dos)) + GcrLayout.FirstSector(OnSide(track), Dos) + sector;

    /// <summary>
    ///  Finds the sector at a place.
    /// </summary>
    /// <param name="index">The place, from 0.</param>
    /// <returns>Its track, from 1, and its number.</returns>
    internal (int Track, int Sector) At(int index)
    {
        int track = 1;
        while (track < Tracks && IndexOf(track + 1, 0) <= index) { track++; }
        return (track, index - IndexOf(track, 0));
    }

    private static int OnSide(int track) => ((track - 1) % GcrLayout.Tracks) + 1;
}
