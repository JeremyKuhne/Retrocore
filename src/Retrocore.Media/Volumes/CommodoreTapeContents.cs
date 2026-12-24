// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  What is on a Commodore's tape.
/// </summary>
/// <param name="Pulses">Its pulses, in microseconds.</param>
/// <param name="Entries">Its files, by their pulses.</param>
/// <param name="Recordings">Its files, by their bytes.</param>
/// <param name="End">Where a mark of the tape's end starts, or the bytes end.</param>
/// <param name="HasOthers">Whether it has a recording, but no file that the kernal reads.</param>
internal sealed record CommodoreTapeContents(
    int[] Pulses,
    IReadOnlyList<CommodoreTapeEntry> Entries,
    IReadOnlyList<TapeRecording> Recordings,
    int End,
    bool HasOthers);
