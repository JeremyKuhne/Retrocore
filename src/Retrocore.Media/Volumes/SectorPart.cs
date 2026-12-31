// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  Some of a sector's bytes.
/// </summary>
/// <param name="Sector">The sector's place in the volume's map.</param>
/// <param name="Offset">The first byte's offset in the sector.</param>
/// <param name="Length">How many bytes there are.</param>
public readonly record struct SectorPart(int Sector, int Offset, int Length);
