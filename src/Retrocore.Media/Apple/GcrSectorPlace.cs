// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Where a track of an Apple 3.5-inch disk has a sector.
/// </summary>
/// <param name="Sector">The sector.</param>
/// <param name="Format">The format byte of its address field.</param>
/// <param name="Start">
///  The bit that the first of its data field's nibbles starts at, after the mark and the sector.
/// </param>
/// <param name="IsWhole">Whether the nibbles have no bits between them.</param>
internal readonly record struct GcrSectorPlace(int Sector, byte Format, int Start, bool IsWhole);
