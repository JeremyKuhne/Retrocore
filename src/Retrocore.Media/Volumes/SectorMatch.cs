// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A place on a disk that has what a <see cref="SectorSearch"/> looks for.
/// </summary>
/// <param name="Parts">
///  The bytes of it in each sector, in their order: one, or more where it goes on in a file's next sector.
/// </param>
public sealed record SectorMatch(IReadOnlyList<SectorPart> Parts);
