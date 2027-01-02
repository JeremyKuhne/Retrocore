// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A part of a ROM that the SDK builds.
/// </summary>
/// <param name="Image">What it is from.</param>
/// <param name="Start">Where it starts there.</param>
/// <param name="Size">Its size, or null for the rest.</param>
internal readonly record struct SdkPiece(SdkImage Image, int Start = 0, int? Size = null);
