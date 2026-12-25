// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  A sector's data field in the cells of an <see cref="HfeTrack"/>.
/// </summary>
/// <param name="Track">The track number in the ID field.</param>
/// <param name="Side">The side number in the ID field.</param>
/// <param name="Sector">The sector number in the ID field.</param>
/// <param name="SizeCode">The size code in the ID field.</param>
/// <param name="DoubleDensity">Whether it is MFM.</param>
/// <param name="Step">How many of the track's cells one of the encoding's takes.</param>
/// <param name="MarkEnd">The last cell of the data mark.</param>
/// <param name="Mark">The data mark.</param>
/// <param name="Data">The data.</param>
/// <param name="IsGood">Whether its CRC matches.</param>
internal sealed record HfeField(
    byte Track,
    byte Side,
    byte Sector,
    byte SizeCode,
    bool DoubleDensity,
    int Step,
    int MarkEnd,
    byte Mark,
    byte[] Data,
    bool IsGood);
