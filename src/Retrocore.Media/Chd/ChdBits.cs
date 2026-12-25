// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Chd;

/// <summary>
///  Reads bits, the high bit of each byte first.
/// </summary>
/// <param name="bytes">The bytes.</param>
internal ref struct ChdBits(ReadOnlySpan<byte> bytes)
{
    private readonly ReadOnlySpan<byte> _bytes = bytes;
    private long _position;

    /// <summary>
    ///  Gets whether more bits were read than there are. Those past the end are zeros.
    /// </summary>
    internal readonly bool IsPastEnd => _position > _bytes.Length * 8L;

    /// <summary>
    ///  Reads a bit.
    /// </summary>
    /// <returns>The bit.</returns>
    internal uint Bit()
    {
        long at = _position >> 3;
        uint bit = at < _bytes.Length ? (uint)(_bytes[(int)at] >> (int)(7 - (_position & 7))) & 1 : 0;
        _position++;
        return bit;
    }

    /// <summary>
    ///  Reads a number.
    /// </summary>
    /// <param name="count">Its bits, up to 64.</param>
    /// <returns>The number.</returns>
    internal ulong Read(int count)
    {
        ulong value = 0;
        while (count > 0)
        {
            int inByte = (int)(_position & 7);
            int taken = Math.Min(8 - inByte, count);
            long at = _position >> 3;
            uint part = at < _bytes.Length ? (uint)_bytes[(int)at] : 0;
            value = (value << taken) | ((part >> (8 - inByte - taken)) & ((1u << taken) - 1));
            _position += taken;
            count -= taken;
        }

        return value;
    }

    /// <summary>
    ///  Reads a number with a sign, in two's complement.
    /// </summary>
    /// <param name="count">Its bits, up to 64; none is 0.</param>
    /// <returns>The number.</returns>
    internal long ReadSigned(int count) => count == 0 ? 0 : (long)(Read(count) << (64 - count)) >> (64 - count);

    /// <summary>
    ///  Counts the zeros before the next one, and reads that too.
    /// </summary>
    /// <returns>The zeros.</returns>
    /// <exception cref="InvalidDataException">There is no other one.</exception>
    internal uint Unary()
    {
        uint zeros = 0;
        while (Bit() == 0)
        {
            if (IsPastEnd) { throw new InvalidDataException("The compressed data is cut short."); }
            zeros++;
        }

        return zeros;
    }

    /// <summary>
    ///  Goes to the next whole byte.
    /// </summary>
    internal void Align() => _position = (_position + 7) & ~7L;
}
