// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Appends bytes to a track as MFM: a clock bit, a 1 only between two data bits of 0, before each data bit.
/// </summary>
/// <param name="bits">The track's zeroed bits, which what does not fit is left out of.</param>
internal ref struct MfmBitWriter(Span<byte> bits)
{
    private readonly Span<byte> _bits = bits;
    private int _position;
    private int _last;

    /// <summary>
    ///  Gets whether the track is full.
    /// </summary>
    public readonly bool IsFull => _position >= _bits.Length * 8;

    /// <summary>
    ///  Appends a byte a number of times.
    /// </summary>
    /// <param name="count">The times.</param>
    /// <param name="value">The byte.</param>
    public void Fill(int count, byte value)
    {
        for (int i = 0; i < count; i++) { Byte(value); }
    }

    /// <summary>
    ///  Appends a byte.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void Byte(byte value)
    {
        for (int i = 7; i >= 0; i--)
        {
            int bit = (value >> i) & 1;
            Bit((bit | _last) == 0);
            Bit(bit != 0);
            _last = bit;
        }
    }

    /// <summary>
    ///  Appends the mark before an address or data field, $A1 without the clock in the middle of its four 0s.
    /// </summary>
    public void SyncMark() => Pattern(MfmBitReader.SyncMark, last: 1);

    /// <summary>
    ///  Appends the mark before the index mark, $C2 without a clock among its four 0s.
    /// </summary>
    public void IndexSyncMark() => Pattern(bits: 0x5224, last: 0);

    private void Pattern(uint bits, int last)
    {
        for (int i = 15; i >= 0; i--) { Bit(((bits >> i) & 1) != 0); }
        _last = last;
    }

    private void Bit(bool isSet)
    {
        if (isSet && !IsFull) { _bits[_position >> 3] |= (byte)(0x80 >> (_position & 7)); }
        _position++;
    }
}
