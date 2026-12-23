// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A sector for <see cref="AtariTracksTests"/> to build an ATX image of.
/// </summary>
/// <param name="Number">Its number.</param>
/// <param name="Status">Its status.</param>
/// <param name="Place">Its place on the track, in 8 µs units.</param>
/// <param name="Fill">The byte its data is full of.</param>
/// <param name="Weak">Its first weakly recorded byte, or null.</param>
/// <param name="Size">The size code of a long one, or null.</param>
internal readonly record struct AtxTestSector(byte Number, byte Status, int Place, byte Fill, int? Weak = null, int? Size = null);
