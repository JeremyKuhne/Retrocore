// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  The shape of an OS-9 disk, as its first sector gives it.
/// </summary>
/// <param name="Sectors">Its sectors.</param>
/// <param name="Cluster">The sectors that one bit of its map is for.</param>
/// <param name="MapBytes">The map's bytes.</param>
/// <param name="Root">The sector of the root directory's descriptor.</param>
/// <param name="TrackSectors">The sectors on one side of a track.</param>
/// <param name="Sides">The sides.</param>
internal readonly record struct Os9Shape(int Sectors, int Cluster, int MapBytes, int Root, int TrackSectors, int Sides);
