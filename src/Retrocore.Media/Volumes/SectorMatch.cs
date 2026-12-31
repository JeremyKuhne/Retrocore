// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  What <see cref="SectorSearch"/> found in a sector.
/// </summary>
/// <param name="Offset">The first place's offset in the sector.</param>
/// <param name="Length">How many bytes it has.</param>
/// <param name="Before">What is before it there, as characters or in hex as it was sought.</param>
/// <param name="Found">What was found.</param>
/// <param name="After">What is after it.</param>
/// <param name="Count">How many places in the sector have it.</param>
public sealed record SectorMatch(int Offset, int Length, string Before, string Found, string After, int Count);
