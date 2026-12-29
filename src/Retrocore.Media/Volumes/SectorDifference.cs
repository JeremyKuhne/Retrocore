// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  Sectors that differ between two volumes and are of none of the files that do.
/// </summary>
/// <param name="Whose">What they are of, such as <c>of the system</c>, for a person to read.</param>
/// <param name="Indexes">Their places in the volumes' maps.</param>
public sealed record SectorDifference(string Whose, IReadOnlyList<int> Indexes);
