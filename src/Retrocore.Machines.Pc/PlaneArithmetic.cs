// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What the graphics controllers of the Enhanced Graphics Adapter and the VGA do to four planes at once.
/// </summary>
/// <remarks>
///  <para>
///   A byte of each plane makes 32 bits, plane 0's the lowest.
///  </para>
/// </remarks>
internal static class PlaneArithmetic
{
    /// <summary>
    ///  Makes each of the low four bits the eight of its plane.
    /// </summary>
    /// <param name="planes">The bits.</param>
    /// <returns>The four planes' bytes.</returns>
    internal static uint Spread(int planes) => (((uint)(planes & 0x0F) * 0x00204081) & 0x01010101) * 0xFF;

    /// <summary>
    ///  Puts the same byte in each plane.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <returns>The four planes' bytes.</returns>
    internal static uint Repeat(byte value) => value * 0x01010101u;

    /// <summary>
    ///  Compares eight pixels with a color, for read mode 1.
    /// </summary>
    /// <param name="cell">The planes' bytes.</param>
    /// <param name="color">The color compare register.</param>
    /// <param name="compared">The color don't care register, whose 1s make a plane count.</param>
    /// <returns>A byte with a 1 for each pixel that has the color.</returns>
    internal static byte Compare(uint cell, int color, int compared)
    {
        uint different = (cell ^ Spread(color)) & Spread(compared);
        different |= different >> 16;
        different |= different >> 8;
        return (byte)~different;
    }

    /// <summary>
    ///  Makes write mode 0's data: the processor's byte, rotated, but in the planes whose set/reset is enabled that
    ///  plane's set/reset bit.
    /// </summary>
    /// <param name="value">The processor's byte.</param>
    /// <param name="rotation">The data rotate register.</param>
    /// <param name="set">The set/reset register.</param>
    /// <param name="enable">The enable set/reset register.</param>
    /// <returns>The planes' bytes.</returns>
    internal static uint SetOrRotate(byte value, int rotation, int set, int enable)
    {
        uint enabled = Spread(enable);
        return (Repeat(byte.RotateRight(value, rotation & 7)) & ~enabled) | (Spread(set) & enabled);
    }

    /// <summary>
    ///  Combines data with the latches: by the data rotate register's function where the bit mask has a 1, and the
    ///  latches alone where it has a 0.
    /// </summary>
    /// <param name="data">The planes' bytes.</param>
    /// <param name="latches">The latches.</param>
    /// <param name="function">The data rotate register.</param>
    /// <param name="mask">The bit mask.</param>
    /// <returns>The planes' bytes.</returns>
    internal static uint Combine(uint data, uint latches, int function, byte mask)
    {
        data = ((function >> 3) & 3) switch
        {
            1 => data & latches,
            2 => data | latches,
            3 => data ^ latches,
            _ => data
        };

        uint bits = Repeat(mask);
        return (data & bits) | (latches & ~bits);
    }
}
