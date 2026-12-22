// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  A sector as a flux decoder found it: its ID field and, when one followed, its data field, each with whether its
///  CRC matched.
/// </summary>
/// <param name="Track">The track number in the ID field.</param>
/// <param name="Side">The side number in the ID field.</param>
/// <param name="Sector">The sector number in the ID field.</param>
/// <param name="SizeCode">The ID field's size code.</param>
/// <param name="DoubleDensity">Whether the sector is recorded in MFM.</param>
/// <param name="IdCrcError">Whether the ID field's CRC did not match.</param>
/// <param name="DataAddressMark">
///  The data field's mark, <c>$F8</c>-<c>$FB</c>, or 0 when no data field followed.
/// </param>
/// <param name="Data">The data field, or null when none followed.</param>
/// <param name="DataCrcError">Whether the data field's CRC did not match.</param>
/// <param name="Time">The time of the ID mark's last cell from the capture's start, in nanoseconds.</param>
public sealed record FluxSector(
    byte Track,
    byte Side,
    byte Sector,
    byte SizeCode,
    bool DoubleDensity,
    bool IdCrcError,
    byte DataAddressMark,
    byte[]? Data,
    bool DataCrcError,
    double Time);