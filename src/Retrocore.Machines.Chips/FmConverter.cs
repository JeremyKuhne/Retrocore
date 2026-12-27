// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The number that Yamaha's FM chips send to their converters, the YM3012 and the YM3014: 10 bits with the sign, and
///  3 bits of shift.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>YM2151 User Manual</i>, section 2.1.8, and the YM3812's application manual, figure 3-4.
///  </para>
/// </remarks>
internal static class FmConverter
{
    /// <summary>
    ///  Limits a sum to 16 bits and drops the bits that the chip doesn't send.
    /// </summary>
    /// <param name="sum">The channels' sum.</param>
    /// <returns>The level the converter makes, -32768 to 32767.</returns>
    public static int Convert(int sum)
    {
        int limited = Math.Clamp(sum, short.MinValue, short.MaxValue);
        int shift = Math.Max(23 - BitOperations.LeadingZeroCount((uint)(limited ^ (limited >> 31))), 0);
        return limited >> shift << shift;
    }
}
