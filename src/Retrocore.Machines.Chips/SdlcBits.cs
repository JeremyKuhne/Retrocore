// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The checksum of SDLC frames and the bits their bytes take on the line.
/// </summary>
/// <remarks>
///  <para>
///   The checksum is the CRC-CCITT polynomial's, with each byte's low bit first, as the line has it. It usually starts
///   with ones, and is sent inverted, low byte first (Zilog's SCC Technical Manual, sections 5.3.1 and 5.3.2).
///  </para>
/// </remarks>
internal static class SdlcBits
{
    /// <summary>
    ///  What the checksum of a frame with its own checksum comes to: <c>0001110100001111</c>, the first bit lowest.
    /// </summary>
    public const ushort Good = 0xF0B8;

    /// <summary>
    ///  The checksum's start with all ones.
    /// </summary>
    public const ushort Ones = 0xFFFF;

    private const ushort Polynomial = 0x8408;

    // A 0 goes between after this many ones, so that a frame never has a flag in it.
    private const int MostOnes = 5;

    /// <summary>
    ///  Adds a byte to a checksum.
    /// </summary>
    /// <param name="checksum">The checksum so far.</param>
    /// <param name="value">The byte.</param>
    /// <returns>The new checksum.</returns>
    public static ushort Add(ushort checksum, byte value)
    {
        int result = checksum ^ value;
        for (int bit = 0; bit < 8; bit++)
        {
            result = (result & 1) != 0 ? (result >> 1) ^ Polynomial : result >> 1;
        }

        return (ushort)result;
    }

    /// <summary>
    ///  Counts the bits a character of a frame takes on the line, with the zeros put into it.
    /// </summary>
    /// <param name="value">The character.</param>
    /// <param name="bits">How many bits it has.</param>
    /// <param name="ones">How many ones the line had last, which this brings up to date.</param>
    /// <returns>The number of bits.</returns>
    public static int Count(byte value, int bits, ref int ones)
    {
        int count = bits;
        for (int bit = 0; bit < bits; bit++)
        {
            ones = ((value >> bit) & 1) != 0 ? ones + 1 : 0;
            if (ones == MostOnes)
            {
                ones = 0;
                count++;
            }
        }

        return count;
    }
}
