// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  The bytes that <see cref="TrackCells"/> writes between a track's fields.
/// </summary>
/// <param name="Lead">Those before the first sector, where the track has no index mark.</param>
/// <param name="IdZeros">The zeros before an ID mark.</param>
/// <param name="IdGap">Gap 2, after an ID field.</param>
/// <param name="DataZeros">The zeros before a data mark.</param>
/// <param name="Shortest">The least of gap 3, after a sector.</param>
/// <param name="Longest">The most of gap 3.</param>
internal sealed record TrackGaps(int Lead, int IdZeros, int IdGap, int DataZeros, int Shortest, int Longest)
{
    // The longest gap 3s are IBM's for 256-byte sectors in MFM and 128-byte ones in FM. The first two shortest let a
    // controller turn a write off in time for the next sector.
    private static readonly TrackGaps s_mfm = new(Lead: 32, IdZeros: 12, IdGap: 22, DataZeros: 12, Shortest: 16, Longest: 54);
    private static readonly TrackGaps s_fm = new(Lead: 16, IdZeros: 6, IdGap: 11, DataZeros: 6, Shortest: 8, Longest: 27);
    private static readonly TrackGaps s_tightMfm = new(Lead: 10, IdZeros: 3, IdGap: 22, DataZeros: 12, Shortest: 1, Longest: 1);
    private static readonly TrackGaps s_tightFm = new(Lead: 8, IdZeros: 2, IdGap: 11, DataZeros: 6, Shortest: 1, Longest: 1);
    private static readonly TrackGaps s_none = new(Lead: 0, IdZeros: 0, IdGap: 0, DataZeros: 0, Shortest: 0, Longest: 0);

    /// <summary>
    ///  Gets the gaps of an encoding.
    /// </summary>
    /// <param name="fit">How full the track is.</param>
    /// <param name="doubleDensity">Whether it is MFM.</param>
    /// <returns>The gaps.</returns>
    internal static TrackGaps For(TrackFit fit, bool doubleDensity) => fit switch
    {
        TrackFit.Usual => doubleDensity ? s_mfm : s_fm,
        TrackFit.Tight => doubleDensity ? s_tightMfm : s_tightFm,
        _ => s_none
    };
}
