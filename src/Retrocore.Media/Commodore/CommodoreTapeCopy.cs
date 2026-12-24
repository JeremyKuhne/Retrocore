// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  One of a block's two copies, as it reads from a tape's pulses.
/// </summary>
/// <param name="IsFirst">Whether its countdown says that it is the first.</param>
/// <param name="Bytes">Its bytes after the countdown, the last its checksum, or -1 for each that did not read.</param>
/// <param name="End">The pulse after its last byte, or after the two pulses that end a first copy.</param>
/// <param name="IsCut">Whether silence or the tape's end is where more of it can have been.</param>
internal sealed record CommodoreTapeCopy(bool IsFirst, int[] Bytes, int End, bool IsCut)
{
    /// <summary>
    ///  Gets whether every byte read, and they add up to the checksum. One that is cut can do so by chance.
    /// </summary>
    internal bool IsWhole => !Bytes.Contains(-1) && Bytes.Aggregate(0, (sum, value) => sum ^ value) == 0;

    /// <summary>
    ///  Gets how many bytes did not read.
    /// </summary>
    internal int Lost => Bytes.Count(value => value < 0);
}
