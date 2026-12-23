// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  Bits found in a sound, without a long silence between them.
/// </summary>
/// <param name="Bits">
///  The bits, each with the frame that it starts at, and whether the bit before it took longer than it should.
/// </param>
/// <param name="End">The frame after the last one.</param>
internal sealed record SoundBits(List<(bool IsOne, int Frame, bool IsLate)> Bits, int End)
{
    /// <summary>
    ///  Gives where a bit starts.
    /// </summary>
    /// <param name="bit">The bit, or the count of them for the end. One before the first is where that one is.</param>
    /// <returns>The frame.</returns>
    internal int FrameAt(int bit) => bit < Bits.Count ? Bits[Math.Max(bit, 0)].Frame : End;

    /// <summary>
    ///  Gives eight bits as a byte, the most significant one first.
    /// </summary>
    /// <param name="bit">The first of them.</param>
    /// <returns>The byte.</returns>
    internal byte ByteAt(int bit)
    {
        int value = 0;
        for (int at = bit; at < bit + 8; at++)
        {
            value = (value << 1) | (Bits[at].IsOne ? 1 : 0);
        }

        return (byte)value;
    }
}
