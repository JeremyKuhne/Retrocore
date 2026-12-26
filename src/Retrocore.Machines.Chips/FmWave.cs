// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The sine wave of Yamaha's FM chips. A chip keeps it as attenuation, adds what lowers the slot, and turns the sum
///  into a level, so no multiplier is needed.
/// </summary>
/// <remarks>
///  <para>
///   How the chips do it is from Aaron Giles's ymfm (BSD-3-Clause), which THIRD-PARTY-NOTICES lists.
///  </para>
/// </remarks>
internal static class FmWave
{
    /// <summary>
    ///  The attenuation that halves a level (6 dB), the unit of <see cref="Level"/>.
    /// </summary>
    public const int Octave = 256;

    private static readonly ushort[] s_sine = MakeSine();
    private static readonly ushort[] s_levels = MakeLevels();

    /// <summary>
    ///  Gets the size of the sine at an angle, lowered by an attenuation. The caller gives it its sign.
    /// </summary>
    /// <param name="angle">The angle in 1024ths of a circle, of which bit 9 says that the sine is negative.</param>
    /// <param name="attenuation">How far to lower it, in 256ths of an octave of level.</param>
    /// <returns>The level, 0 to 8168.</returns>
    public static int Level(int angle, int attenuation)
    {
        int quarter = (angle & 0x100) != 0 ? ~angle & 0xFF : angle & 0xFF;
        int total = s_sine[quarter] + attenuation;
        return s_levels[total & (Octave - 1)] >> (total >> 8);
    }

    private static ushort[] MakeSine()
    {
        ushort[] sine = new ushort[256];
        for (int i = 0; i < sine.Length; i++)
        {
            sine[i] = (ushort)Math.Round(-Octave * Math.Log2(Math.Sin((i + 0.5) * Math.PI / 512)));
        }

        return sine;
    }

    private static ushort[] MakeLevels()
    {
        ushort[] levels = new ushort[Octave];
        for (int i = 0; i < levels.Length; i++)
        {
            levels[i] = (ushort)(4 * Math.Round(1024 * Math.Pow(2, (255 - i) / 256.0)));
        }

        return levels;
    }
}
