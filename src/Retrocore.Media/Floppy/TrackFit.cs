// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  How full a track is that <see cref="TrackCells"/> lays out.
/// </summary>
internal enum TrackFit
{
    /// <summary>
    ///  Its gaps are those of IBM's formats, or shorter after each sector.
    /// </summary>
    Usual,

    /// <summary>
    ///  Its gaps are the least that a controller reads and writes with, as in an Atari ST's format of 11 sectors.
    /// </summary>
    Tight,

    /// <summary>
    ///  It has no gaps, which no controller formats.
    /// </summary>
    Packed
}
