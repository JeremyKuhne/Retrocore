// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

/// <summary>
///  What a floppy controller reads of a sector whose data is partly weakly recorded.
/// </summary>
internal static class SectorNoise
{
    /// <summary>
    ///  The state a controller's noise starts from.
    /// </summary>
    internal const uint Seed = 0x1771_2793;

    /// <summary>
    ///  Gets a sector's data as it reads this time: any weakly recorded part of it, and its random bits, are noise.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <param name="noise">The state of a 32-bit xorshift generator, never 0.</param>
    /// <returns>The data.</returns>
    internal static byte[] Read(FloppySector sector, ref uint noise)
    {
        byte[] data = sector.Data.ToArray();
        for (int index = sector.WeakOffset ?? data.Length; index < data.Length; index++)
        {
            data[index] = Next(ref noise);
        }

        ReadOnlySpan<byte> random = sector.RandomBits.Span;
        for (int index = 0; index < random.Length; index++)
        {
            byte bits = random[index];
            if (bits != 0) { data[index] = (byte)((data[index] & ~bits) | (Next(ref noise) & bits)); }
        }

        return data;
    }

    private static byte Next(ref uint noise)
    {
        noise ^= noise << 13;
        noise ^= noise >> 17;
        noise ^= noise << 5;
        return (byte)(noise >> 24);
    }
}
