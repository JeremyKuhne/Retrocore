// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;

namespace Retrocore.Desktop;

/// <summary>
///  The shape a machine's dots had on a 4 by 3 monitor, from its dot clock.
/// </summary>
/// <remarks>
///  <para>
///   Sampled at 12 3/11 MHz, a 525-line picture's samples are as wide as its lines are apart, and at 14.75 MHz a
///   625-line picture's are (Techwell TW9912 data sheet, "Output Resolution" and table 2, whose square formats those
///   are; SMPTE RP 187-1995, table 2, gives nearly the same: 160/177 for 13.5 MHz's samples). These machines send the
///   same lines in every field, so each of theirs is two of the picture's tall, and a dot is half the square rate over
///   the dot clock as wide as it is tall.
///  </para>
/// </remarks>
internal static class PictureShape
{
    // The square sampling rates, in hertz.
    private const double NtscSquareHertz = 135_000_000.0 / 11;
    private const double PalSquareHertz = 14_750_000;

    // The crystals: 14.31818 MHz in the NTSC machines, four times the color subcarrier, and 17.734472 MHz in the PAL 64
    // (Commodore 64 Service Manual, 314001-03, "Clock Circuits" and the parts lists).
    private const double NtscCrystalHertz = 315_000_000.0 / 22;
    private const double PalCrystalHertz = 17_734_472;

    // The VIC-II draws eight dots a cycle, and its cycle is the NTSC crystal over 14 (the service manual's 8.1818 MHz
    // dot clock) or the PAL crystal over 18.
    private const double VicNtscDotHertz = NtscCrystalHertz / 14 * 8;
    private const double VicPalDotHertz = PalCrystalHertz / 18 * 8;

    // The lines of the PAL VIC-II's frame; the NTSC chips' have 234 or 235.
    private const int VicPalLines = 272;

    /// <summary>
    ///  Gets how wide a dot is for its height.
    /// </summary>
    /// <param name="squareHertz">The rate that samples the television standard's picture square.</param>
    /// <param name="dotHertz">The machine's dot clock.</param>
    /// <returns>The width over the height.</returns>
    private static double Dot(double squareHertz, double dotHertz) => squareHertz / (2 * dotHertz);

    /// <summary>
    ///  Gets the width to height of a machine's picture.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="other">Whether the picture is the machine's second display, such as the 128's 80 columns.</param>
    /// <param name="height">The frame's lines.</param>
    /// <returns>The width over the height, or null for a machine whose dots have not been worked out.</returns>
    internal static double? Of(string machine, bool other, int height) => machine switch
    {
        // 384 dots across; the 128's 40 columns are the same picture from the same clocks.
        "c64" or "c128" when !other => 384 * (height == VicPalLines
            ? Dot(PalSquareHertz, VicPalDotHertz)
            : Dot(NtscSquareHertz, VicNtscDotHertz)) / height,

        // 560 dots at the crystal's rate, or 280 at half of it, by 192 lines (Apple IIe Technical Reference Manual,
        // chapter 7, "The Video Counters": 40 of a line's 65 cycles, and 192 of 262 lines, are displayed). The Apple-1
        // and the Apple III keep the same time; the III Plus's frame has two rows to a line.
        "apple1" or "apple2" or "apple3" => 560 * Dot(NtscSquareHertz, NtscCrystalHertz) / 192,
        _ => null
    };

    // How far from the monitor's shape a dot can be for a whole number of pixels across.
    private const double WholeDotTolerance = 0.02;

    /// <summary>
    ///  Gets the scan lines a machine's frame shows, as some frames have two rows to a line, for a machine whose display
    ///  doesn't say.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="height">The frame's rows.</param>
    /// <returns>The lines.</returns>
    internal static int Lines(string machine, int height) => machine switch
    {
        // The BBC Micro's 288 lines are two rows each, for its interlaced fields; the Atari ST's color frame draws its
        // 276 twice, and its monochrome one each of its 400; the PCjr's and the Tandy 1000's draw their 240 twice, the Amstrad
        // CPC's its 272; the Apple III Plus's interlaced picture has two rows to each of the
        // III's 192; an MSX2's draws its 294, or 243 on NTSC, twice, where the MSX's has 216 rows.
        "bbc" or "pcjr" or "tandy1000" or "cpc" => height / 2,
        "atarist" when height != 400 => height / 2,
        "apple3" when height == 384 => height / 2,
        "msx" when height != 216 => height / 2,
        _ => height
    };

    /// <summary>
    ///  Gets whether a machine's picture is drawn by a beam, as every one's is but those on a <see cref="CrystalPanel"/>.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="model">The name of the machine's model.</param>
    /// <param name="height">The frame's rows, or 0 before there is one.</param>
    /// <returns>True when it has scan lines to show.</returns>
    internal static bool HasBeam(string machine, string? model, int height) => CrystalPanel.Of(machine, model, height) is null;

    /// <summary>
    ///  Gets the largest size for a picture of a shape: each scan line a whole number of pixels tall once there is room
    ///  for two, so lines are alike and never blurred, and each dot a whole number across where that keeps the shape.
    /// </summary>
    /// <param name="space">The space for it, in screen pixels.</param>
    /// <param name="aspect">The picture's width over its height.</param>
    /// <param name="dots">The frame's dots across.</param>
    /// <param name="lines">The frame's scan lines.</param>
    /// <returns>The size, in screen pixels.</returns>
    internal static PixelSize Fit(Size space, double aspect, int dots, int lines)
    {
        // The space can come out a hair under a whole number of pixels where the display is scaled.
        double height = Math.Min(space.Height, space.Width / aspect) + 0.001;
        double line = Math.Floor(height / lines);
        if (line >= 2) { height = line * lines; }
        double width = height * aspect;
        double dot = width / dots;
        double whole = Math.Round(dot);
        if (whole >= 1 && Math.Abs((whole / dot) - 1) <= WholeDotTolerance && whole * dots <= space.Width + 0.001)
        {
            width = whole * dots;
        }

        return new PixelSize(Math.Max(1, (int)Math.Floor(width + 0.001)), Math.Max(1, (int)Math.Floor(height)));
    }

    /// <summary>
    ///  Gets the largest size at which each of a frame's dots is a whole number of pixels across, and each of its lines
    ///  the whole number down that is nearest to a 4:3 screen. Where that number is rounded up and too tall, the one
    ///  below serves when it is less than a third off.
    /// </summary>
    /// <param name="space">The space for it, in screen pixels.</param>
    /// <param name="frame">The frame, a pixel to a dot and a row to a line.</param>
    /// <returns>The size, in screen pixels, which is the frame's own when there is less space.</returns>
    internal static PixelSize WholeDots(Size space, PixelSize frame)
    {
        // The space can come out a hair under a whole number of pixels where the display is scaled.
        for (int across = (int)((space.Width + 0.001) / frame.Width); across >= 1; across--)
        {
            double shape = across * frame.Width * 3.0 / (frame.Height * 4);
            foreach (int down in (ReadOnlySpan<int>)[(int)Math.Floor(shape + 0.5), (int)shape])
            {
                if (down * 3 > shape * 2 && down * frame.Height <= space.Height + 0.001)
                {
                    return new(frame.Width * across, frame.Height * down);
                }
            }
        }

        return frame;
    }
}
