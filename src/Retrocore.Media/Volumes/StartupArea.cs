// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  What a disk's own tracks for the system have on them, apart from its files.
/// </summary>
/// <param name="HasSystem">Whether they have the volume's own system, which starts a machine.</param>
/// <param name="HasCode">
///  Whether the first sector has anything in it, which is another system's when it isn't the volume's.
/// </param>
/// <param name="IsOriginal">Whether the system is just as on a master of its maker's.</param>
/// <param name="Runs">The name of the program that the system runs first, or null when that isn't known.</param>
/// <param name="File">That program's path on the volume, or null when it isn't there.</param>
/// <param name="Used">How many of the sectors kept for the system have something in them.</param>
/// <param name="Kept">How many are kept for the system.</param>
/// <param name="CatalogUsed">How many of the catalog's sectors have files.</param>
/// <param name="Catalog">How many sectors the catalog has.</param>
/// <param name="Spare">How many sectors are kept for a system that isn't there, and could be given to files.</param>
public sealed record StartupArea(
    bool HasSystem,
    bool HasCode,
    bool IsOriginal,
    string? Runs,
    string? File,
    int Used,
    int Kept,
    int CatalogUsed,
    int Catalog,
    int Spare);
