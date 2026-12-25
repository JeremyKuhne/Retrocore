// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  The 256 colours GTIA can make: 16 hues in bits 4-7 and 16 luminances in bits 0-3, of which the colour registers
///  reach the even ones.
/// </summary>
/// <remarks>
///  <para>
///   An approximation from the colour encoding: hue 0 is grey, and hues 1-15 step about 23 degrees apart around the
///   colour wheel from the colour burst's orange through red, purple, blue, cyan and green to yellow, at one
///   saturation, as a television shows them. Luminance is linear from near black to white.
///  </para>
/// </remarks>
internal static class AtariPalette
{
    /// <summary>
    ///  The strength of the hues, as a fraction of white: the length of their U and V.
    /// </summary>
    internal const double Saturation = 0.22;

    /// <summary>
    ///  Makes the palette as RGBA, <c>0xAABBGGRR</c>.
    /// </summary>
    /// <param name="standard">The television standard.</param>
    /// <returns>The 256 colours.</returns>
    public static uint[] Create(AtariVideoStandard standard)
    {
        uint[] palette = new uint[256];
        for (int value = 0; value < 256; value++)
        {
            (double y, double u, double v) = Signal((byte)value, standard);
            double r = y + (1.140 * v);
            double g = y - (0.395 * u) - (0.581 * v);
            double b = y + (2.032 * u);
            palette[value] = 0xFF000000u | (Channel(b) << 16) | (Channel(g) << 8) | Channel(r);
        }

        return palette;
    }

    /// <summary>
    ///  Gets a colour as a television's luminance and colour differences.
    /// </summary>
    /// <param name="value">The colour value: the hue in bits 4-7 and the luminance in bits 0-3.</param>
    /// <param name="standard">The television standard.</param>
    /// <returns>The luminance, 0 to 1, and U and V, blue and red less luminance.</returns>
    internal static (double Y, double U, double V) Signal(byte value, AtariVideoStandard standard)
    {
        int hue = value >> 4;
        double y = 0.04 + ((value & 0x0F) / 15.0 * 0.92);
        if (hue == 0) { return (y, 0, 0); }
        double step = standard == AtariVideoStandard.Pal ? 23.5 : 23.0;
        double angle = (150 - ((hue - 1) * step)) * Math.PI / 180;
        return (y, Math.Cos(angle) * Saturation, Math.Sin(angle) * Saturation);
    }

    private static uint Channel(double level) => (uint)Math.Round(Math.Clamp(level, 0, 1) * 255);
}
