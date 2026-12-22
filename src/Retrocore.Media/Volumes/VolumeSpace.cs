// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume's room, in the unit its file system gives out.
/// </summary>
/// <param name="Free">The units that are free.</param>
/// <param name="Total">
///  The units the volume has, as its file system counts them; one that keeps its directory outside them, such as
///  Commodore's or RS-DOS's, leaves it out.
/// </param>
/// <param name="UnitBytes">A unit's bytes, as the file system uses it.</param>
/// <param name="Unit">The unit's name, in the plural, such as <c>sectors</c>.</param>
public sealed record VolumeSpace(int Free, int Total, int UnitBytes, string Unit);
