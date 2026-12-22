// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume's room, in the unit its own directory command counts.
/// </summary>
/// <param name="Free">The units that are free.</param>
/// <param name="Total">
///  The units the volume has. Those of its directory and system are included, but for a Commodore disk's directory track
///  and a Portable Disk Drive's directory sectors.
/// </param>
/// <param name="UnitBytes">A unit's bytes, as the file system uses it.</param>
/// <param name="Unit">The unit's name, in the plural, such as <c>sectors</c>.</param>
public sealed record VolumeSpace(int Free, int Total, int UnitBytes, string Unit);
