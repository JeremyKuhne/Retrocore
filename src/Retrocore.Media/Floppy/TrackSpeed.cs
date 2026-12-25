// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  How fast a drive writes a track, and how much of one there is.
/// </summary>
/// <param name="Rate">The thousands of bits a second in MFM, each of two cells.</param>
/// <param name="Rpm">The revolutions a minute.</param>
/// <param name="Bytes">The bytes that hold a revolution's cells, eight in each.</param>
internal sealed record TrackSpeed(int Rate, int Rpm, int Bytes);
