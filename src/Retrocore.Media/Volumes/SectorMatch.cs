// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A place on a disk that has what a <see cref="SectorSearch"/> looks for.
/// </summary>
/// <param name="Sector">The sector's place in the volume's map.</param>
/// <param name="Offset">The offset in the sector.</param>
/// <param name="Length">How many bytes it has.</param>
public readonly record struct SectorMatch(int Sector, int Offset, int Length);
