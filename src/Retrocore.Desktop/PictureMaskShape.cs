// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;

namespace Retrocore.Desktop;

/// <summary>
///  A mask laid out on the screen's pixels, for <see cref="PictureShaders"/> to draw.
/// </summary>
/// <param name="Pitch">The pixels from one triad to the next, or 0 to show no mask.</param>
/// <param name="Row">The pixels a row of phosphors is tall, or 0 for stripes.</param>
/// <remarks>
///  <para>
///   A triad is a whole number of pixels, so the mask itself never beats with the screen's, and where the picture's dots
///   are whole pixels too, a whole number of triads to a dot where one is near the right size, so every dot has the
///   same tint. Otherwise dots narrower than a few triads differ in tint, in a pattern that repeats across the
///   picture, faint as the tints of neighbors even out.
///  </para>
/// </remarks>
internal readonly record struct PictureMaskShape(int Pitch, int Row)
{
    // The triads across a picture. The manuals at hand give no pitch (the 1701 and 1702's service manual, 314004-01, says
    // only a 13-inch in-line tube), so this is a round number for what crtdatabase.com lists: 0.42 mm for Commodore's
    // 1084S-P and 0.37 mm for the 11-inch AppleColor RGB, or about 630 across a 13-inch 4 by 3 picture and 600 across an
    // 11-inch one.
    private const double Triads = 600;

    // How much wider than that a triad can be to fit the dots.
    private const double MostWider = 2;

    /// <summary>
    ///  Lays a mask out on a picture.
    /// </summary>
    /// <param name="mask">The mask.</param>
    /// <param name="dots">The frame's dots across.</param>
    /// <param name="size">The picture's size in screen pixels.</param>
    /// <returns>The mask's shape, with no pitch where a dot has no room for a triad, which needs two pixels.</returns>
    internal static PictureMaskShape On(PictureMask mask, int dots, PixelSize size)
    {
        int room = size.Width / dots;
        if (mask == PictureMask.None || room < 2) { return default; }
        double wanted = size.Width / Triads;
        int pitch = Math.Clamp((int)Math.Round(wanted), 2, room);
        if (size.Width % dots == 0)
        {
            int best = 0;
            for (int part = 2; part <= room && part <= Math.Max(2, wanted * MostWider); part++)
            {
                if (room % part == 0 && (best == 0 || Off(part, wanted) < Off(best, wanted))) { best = part; }
            }

            if (best != 0) { pitch = best; }
        }

        // Rows of dots as close to each other as dots in a row are: half the square root of three of the pitch.
        return new PictureMaskShape(pitch, mask == PictureMask.Shadow ? (int)Math.Round(pitch * Math.Sqrt(3) / 2) : 0);
    }

    /// <summary>
    ///  Gets how far the mask's wave goes below and above its mean on the pixels it is drawn on.
    /// </summary>
    /// <returns>The most below and above, for a wave from -1 to 1.</returns>
    internal (float Below, float Above) Reach()
    {
        double below = 0;
        double above = 0;
        for (int row = 0; row < (Row == 0 ? 1 : 2); row++)
        {
            for (int x = 0; x < Pitch; x++)
            {
                for (int phosphor = -1; phosphor <= 1; phosphor++)
                {
                    double wave = Math.Cos(2 * Math.PI * (((x + (row * Pitch / 2.0)) / Pitch) - (phosphor / 3.0)));
                    below = Math.Max(below, -wave);
                    above = Math.Max(above, wave);
                }
            }
        }

        return ((float)below, (float)above);
    }

    // How many times too wide or too narrow a triad is.
    private static double Off(double pitch, double wanted) => Math.Max(pitch / wanted, wanted / pitch);
}
