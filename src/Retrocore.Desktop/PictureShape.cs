// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The shape a machine's dots had on a 4 by 3 monitor, from its dot clock.
/// </summary>
/// <remarks>
///  <para>
///   Sampled at 12 3/11 MHz, a 525-line picture's samples are as wide as its lines are apart, and at 14.75 MHz a
///   625-line picture's are (Techwell TW9912 data sheet, "Output Resolution" and table 2, whose square formats those
///   are; SMPTE RP 187-1995, table 2, gives nearly the same: 160/177 for 13.5 MHz's samples). These machines send the same lines in every field, so each of theirs is two of the
///   picture's tall, and a dot is half the square rate over the dot clock as wide as it is tall.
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
}
