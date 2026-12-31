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
/// <param name="Left">How far into a triad the picture starts, in pixels.</param>
/// <param name="Top">How far into two rows of phosphors the picture starts, in pixels.</param>
/// <remarks>
///  <para>
///   A mask is a part of the tube, so it is laid out on the glass, the largest 4 by 3 picture that the space has room
///   for, and not on the machine's picture: what the machine shows, its dots across and the size it is drawn at change
///   nothing. A triad is a whole number of pixels, so the mask never beats with the screen's. The picture's dots fall
///   on it where they do, as a beam's did, so narrow ones differ a little in tint.
///  </para>
/// </remarks>
internal readonly record struct PictureMaskShape(int Pitch, int Row, int Left = 0, int Top = 0)
{
    // The triads across most monitors. The manuals at hand give no pitch (the 1701 and 1702's service manual, 314004-01,
    // says only a 13-inch in-line tube), so this is a round number for what crtdatabase.com lists: 0.42 mm for
    // Commodore's 1084S-P and 0.37 mm for the 11-inch AppleColor RGB, or about 630 across a 13-inch 4 by 3 picture and
    // 600 across an 11-inch one. IBM's 5153 is a little finer, at 0.38 mm, or about 695 across 13 inches, and has the
    // same number here.
    private const int MostTriads = 600;

    // The triads across a VGA's monitor: IBM's 8513 has a pitch of 0.28 mm on 212 mm (IBM's "8513 Color Monitor -
    // Technical Specifications", document VLAR-3X7QR9).
    private const int VgaTriads = 757;

    /// <summary>
    ///  Gets the triads across a machine's color monitor.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="frame">The frame's size, in dots and rows, which tells a VGA from the other adapters.</param>
    /// <returns>The triads.</returns>
    /// <remarks>
    ///  <para>
    ///   The EGA's 5154 has a finer mask than the CGA's 5153 (0.31 mm, IBM's Enhanced Color Display manual), but their
    ///   frames are alike in the modes of 200 lines, so both have the mask of most machines. A program
    ///   that gives a VGA a frame of just their size gets it too.
    ///  </para>
    /// </remarks>
    internal static int Across(string machine, PixelSize frame) =>
        machine is "ibmpc" or "tandy1000" && (frame.Width, frame.Height) is not ((704, 480) or (704, 382) or (752, 382))
            ? VgaTriads
            : MostTriads;

    /// <summary>
    ///  Lays a mask out on the glass.
    /// </summary>
    /// <param name="mask">The mask.</param>
    /// <param name="triads">The triads across the glass.</param>
    /// <param name="space">The space for the picture, in screen pixels.</param>
    /// <param name="picture">Where in the space the picture starts, in screen pixels.</param>
    /// <returns>The mask's shape, with no pitch where a triad would be under a pixel and a half wide.</returns>
    internal static PictureMaskShape On(PictureMask mask, int triads, Size space, PixelPoint picture)
    {
        // The space can come out a hair under a whole number of pixels where the display is scaled.
        double width = Math.Min(space.Width, space.Height * 4 / 3) + 0.001;
        int pitch = (int)Math.Round(width / triads);
        if (mask == PictureMask.None || pitch < 2) { return default; }

        // Rows of dots as close to each other as dots in a row are: half the square root of three of the pitch.
        int row = mask == PictureMask.Shadow ? (int)Math.Round(pitch * Math.Sqrt(3) / 2) : 0;
        int left = picture.X - (int)Math.Floor((space.Width - width) / 2 + 0.001);
        int top = picture.Y - (int)Math.Floor((space.Height - (width * 3 / 4)) / 2 + 0.001);
        return new PictureMaskShape(pitch, row, Within(left, pitch), row == 0 ? 0 : Within(top, 2 * row));
    }

    // What is left of a place, also one before the glass, after whole repeats of the mask.
    private static int Within(int place, int repeat) => ((place % repeat) + repeat) % repeat;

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
}
