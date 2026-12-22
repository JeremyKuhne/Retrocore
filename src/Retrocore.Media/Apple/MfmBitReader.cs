// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Reads bytes from a track's MFM bits, up to twice around, so that a sector that the track's start is in is found.
/// </summary>
/// <param name="bits">The track's bits.</param>
/// <param name="bitCount">The bits in a revolution.</param>
internal ref struct MfmBitReader(ReadOnlySpan<byte> bits, int bitCount)
{
    /// <summary>
    ///  $A1 as a mark, without the clock in the middle of its four 0s: a pattern that no other bytes make.
    /// </summary>
    public const uint SyncMark = 0x4489;

    private const ulong ThreeMarks = ((ulong)SyncMark << 32) | (SyncMark << 16) | SyncMark;
    private const ulong ThreeBytes = 0xFFFF_FFFF_FFFF;
    private readonly ReadOnlySpan<byte> _bits = bits;

    /// <summary>
    ///  Gets or sets the next bit, counted on past the first revolution.
    /// </summary>
    public int Position { get; set; }

    /// <summary>
    ///  Goes to just past the next three marks.
    /// </summary>
    /// <returns>Whether there were any.</returns>
    public bool FindSyncMarks()
    {
        ulong last = 0;
        while (Position < 2 * bitCount)
        {
            last = ((last << 1) | Bit()) & ThreeBytes;
            if (last == ThreeMarks) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Reads bytes.
    /// </summary>
    /// <param name="bytes">Receives them.</param>
    public void Read(scoped Span<byte> bytes)
    {
        for (int i = 0; i < bytes.Length; i++)
        {
            uint value = 0;
            for (int bit = 0; bit < 8; bit++)
            {
                Bit();
                value = (value << 1) | Bit();
            }

            bytes[i] = (byte)value;
        }
    }

    private uint Bit()
    {
        int at = Position++ % bitCount;
        return ((uint)_bits[at >> 3] >> (7 - (at & 7))) & 1;
    }
}
