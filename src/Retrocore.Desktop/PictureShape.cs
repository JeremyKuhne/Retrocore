// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Retrocore.Machines.Chips.Teletype;

namespace Retrocore.Desktop;

/// <summary>
///  The shape each machine's picture had on its monitor, from its dot clock or its monitor's measurements.
/// </summary>
/// <remarks>
///  <para>
///   Sampled at 12 3/11 MHz, a 525-line picture's samples are as wide as its lines are apart, and at 14.75 MHz a
///   625-line picture's are (Techwell TW9912 data sheet, "Output Resolution" and table 2, whose square formats those
///   are; SMPTE RP 187-1995, table 2, gives nearly the same: 160/177 for 13.5 MHz's samples). Machines that keep a
///   television's time send the same lines in every field, so each of theirs is two of the picture's tall, and a dot is
///   half the square rate over the dot clock as wide as it is tall.
///  </para>
///  <para>
///   A monitor of its own shape or time has the size that its documents give or have it adjusted to. The PET's, the TRS-80
///   Model I's and IBM's 5151 have none in the manuals that were found, so theirs is from photographs and films of the
///   machines: the distance between the text's columns over that between its rows, good to a few percent. Each monitor
///   had its own adjustment too. IBM's 5154 has none either, and is taken to fill a 4:3 screen.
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

    // The PET's 320 by 200 dots measured 1.34, 1.47, 1.47 and 1.67 times as wide as tall on three 2001s and a 4032; a
    // television's would be 1.23.
    private const double PetDot = 1.47 * 200 / 320;

    // The Model I's 384 by 192 dots measured 1.22 and 1.24 on two of Radio Shack's monitors, the second seen from the side.
    private const double ModelOneDot = 1.22 * 192 / 384;

    // The IBM monitors' 350-line pictures. The 5154's 640 dots measured 1.36 on one and, seen from above, 1.46 on another,
    // and are taken as 4:3, as the VGA's monitors show 350, 400 and 480 lines at the same height (Personal System/2
    // Hardware Interface Technical Reference, May 1988, figure 99). The 5151's 720 are 1.47 in IBM's own film for new
    // owners; another, whose picture left much of the tube empty above and below, measured 1.8.
    private const double EgaDot = 4.0 / 3 * 350 / 640;
    private const double MonochromeDot = 1.47 * 350 / 720;

    // The rows of the EGA's frame that its 350-line picture is on, with as much border as the monochrome display's has,
    // and the first of them.
    private const int EgaTallRows = 382;
    private const int EgaTallTop = 49;

    /// <summary>
    ///  Gets how wide a dot is for its height.
    /// </summary>
    /// <param name="fiftyHertz">Whether the picture is a 625-line television's rather than a 525-line one's.</param>
    /// <param name="dotHertz">The machine's dot clock.</param>
    /// <returns>The width over the height.</returns>
    private static double Dot(bool fiftyHertz, double dotHertz) => (fiftyHertz ? PalSquareHertz : NtscSquareHertz) / (2 * dotHertz);

    /// <summary>
    ///  Gets the width to height of a machine's picture.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="other">Whether the picture is the machine's second display, such as the 128's 80 columns.</param>
    /// <param name="frame">The frame's size, in dots and rows.</param>
    /// <param name="lines">The frame's scan lines.</param>
    /// <param name="fiftyHertz">Whether the machine draws 50 pictures a second, as those for PAL do.</param>
    /// <returns>The width over the height, or null for a machine that isn't known.</returns>
    internal static double? Of(string machine, bool other, PixelSize frame, int lines, bool fiftyHertz)
    {
        return machine switch
        {
            // The 128's 80 columns have a 16 MHz crystal of their own (its 310378 schematics, Y1).
            "c128" when other => Television(16_000_000),
            "c64" or "c128" => Television(fiftyHertz ? VicPalDotHertz : VicNtscDotHertz),

            // Four dots a cycle, which is the crystal over 14, or the PAL color subcarrier over 4.
            "vic20" => Television(fiftyHertz ? 4_433_618 : NtscCrystalHertz / 14 * 4),

            // The Videoterm has a clock of its own, and lines and pictures as long as a television's.
            "apple2" when frame.Width == 720 => Television(17_430_000),

            // 560 dots at the crystal's rate, or 280 at half of it, by 192 lines (Apple IIe Technical Reference Manual,
            // chapter 7, "The Video Counters": 40 of a line's 65 cycles, and 192 of 262 lines, are displayed). The Apple-1
            // and the Apple III keep the same time; the III Plus's frame has two rows to a line.
            "apple1" or "apple2" or "apple3" => 560 * Dot(fiftyHertz: false, NtscCrystalHertz) / 192,

            // 640 dots at the crystal's rate. The CoCo 3, the Sol and the CGA, below, have the same.
            "apple2gs" or "pcjr" or "sol" => Television(NtscCrystalHertz),

            // The 6847's 256 dots have half its board's crystal, 14.31818 MHz, or 14.218 MHz in the Dragon for PAL
            // (Dragon Data's drawing CD 41505).
            "coco" or "dragon" => Television((fiftyHertz ? 14_218_000 : NtscCrystalHertz) / (frame.Width == 704 ? 1 : 2)),

            // Four dots a processor cycle: 14.31818 or 14.18757 MHz over 8 (Altirra Hardware Reference Manual, "Pixel
            // aspect ratios", has the same shapes).
            "atari800" => Television((fiftyHertz ? 14_187_576 : NtscCrystalHertz) / 2),

            // The 9918A's and 9928A's 256 dots, and the 9929A's for PAL, have half of 10.738635 MHz. The V9938's
            // frame has two to each.
            "ti99-4a" or "colecovision" or "adam" => Television(NtscCrystalHertz * 3 / 8),
            "msx" => Television(NtscCrystalHertz * 3 / (frame.Width == 568 ? 4 : 8)),

            // The 48K Spectrum's 14 MHz over 2 (its service manual); the 128's is 1.3% faster.
            "spectrum" => Television(7_000_000),

            // Two dots a T-state of 3.25 MHz.
            "zx81" or "jupiterace" => Television(6_500_000),
            "cpc" or "bbc" => Television(16_000_000),

            "pet" => frame.Width * PetDot / lines,
            "trs80-model1" => frame.Width * ModelOneDot / lines,

            // The VIO's 12.2304 MHz is of a monitor with a television's time (IMSAI's manual of the VIO-D, figure III-5).
            "imsai" when frame.Width == 560 => Television(12_230_400),

            // 64 by 16 or 80 by 24 characters on 8 by 6 inches (TRS-80 Model III Service Manual, "Width" and "Vertical
            // Size"; the Model 4P's has 6 by 4.5). The Model II's frame has room for 288 lines, of which its 80 by 24 are 240
            // on as many inches (Model II Technical Reference Manual, the same adjustments).
            "trs80-model3" => 8 / 6.0,
            "trs80-model2" => 8 / 6.0 * 240 / 288,

            // A screen of H's is 7 by 4 7/8 inches (Kaypro Technical Manual, 1484-F, "Video Alignment").
            "kaypro2" => 7 / 4.875,

            // The Teletype's paper has square pixels: 150 an inch each way.
            "altair" when IsPaper(machine, frame.Height) => frame.Width / (double)frame.Height,

            // The ADM-3A's 80 by 24 characters are on 8.3 by 5.8 inches (Lear Siegler's ADM 3A/3A+ Maintenance Manual,
            // "Display Area").
            "altair" or "imsai" or "osi400" => 8.3 / 5.8,

            // The SC1224's 640 by 200 are on 210 by 150 mm, and the SM124's 640 by 400 on 210 by 131, square
            // (Monitor Summary Specifications, Atari, 14 May 1986). The STacy's panel has square dots too.
            "atarist" => frame.Height == 400
                ? 640 / 400.0
                : frame.Width * (210 / 640.0) / (lines * (150 / 200.0)),

            // An adapter for a color monitor keeps a television's time in its modes of 200 lines, and the EGA's are of 350
            // when each row is a line. The VGA's 640 dots by 480 lines are square, and its modes of 720 dots take as long
            // to draw and those of fewer lines are as tall, with borders alike.
            "ibmpc" when frame.Width == 752 && frame.Height == 382 => frame.Width * MonochromeDot / frame.Height,
            "ibmpc" when frame.Width == 704 && frame.Height == EgaTallRows => frame.Width * EgaDot / frame.Height,
            "ibmpc" or "tandy1000" => frame.Width == 704 && frame.Height == 480
                ? Television(NtscCrystalHertz)
                : 656.0 / 496,

            // The Lisa's dots are 90 to the inch across and 60 down, the Macintosh's 72 each way (Inside Macintosh, volume II),
            // and the Alto's 606 by 808 fill a screen of about 8.5 by 11 inches (Alto Hardware Manual, May 1979).
            "lisa" => 720 / 90.0 / (364 / 60.0),
            "mac128k" or "mac512k" or "macplus" or "macse" => 512 / 342.0,
            "alto" => 606 / 808.0,

            // The panel's 240 by 64 dots are 0.8 mm apart each way (TRS-80 Model 100 Technical Reference Manual).
            "trs80-model100" => 240 / 64.0,
            _ => null
        };

        double Television(double dotHertz) => frame.Width * Dot(fiftyHertz, dotHertz) / lines;
    }

    /// <summary>
    ///  Gets the rows of a machine's frame to show. The EGA's frame has as many for its 350-line modes as for its others,
    ///  and those on the monitor are as tall, so the empty ones above and below are left out.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="frame">The frame's size, in dots and rows.</param>
    /// <param name="lines">The frame's scan lines, or 0 when its display doesn't say.</param>
    /// <returns>The first row and the number of them.</returns>
    internal static (int Top, int Rows) Shown(string machine, PixelSize frame, int lines) =>
        machine == "ibmpc" && lines == 480 && frame is { Width: 704, Height: 480 }
            ? (EgaTallTop, EgaTallRows)
            : (0, frame.Height);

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

        // The 128's 80 columns with more rows than a field has lines, such as 640 by 400, must be interlaced for a
        // monitor with a television's time to show them.
        "c128" when height > 312 => height / 2,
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
    internal static bool HasBeam(string machine, string? model, int height) =>
        CrystalPanel.Of(machine, model, height) is null && !IsPaper(machine, height);

    /// <summary>
    ///  Gets whether a machine's picture is a Teletype's paper rather than a screen's.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="height">The frame's rows, or 0 before there is one.</param>
    /// <returns>True for paper.</returns>
    internal static bool IsPaper(string machine, int height) => machine == "altair" && height == Teletype33.Height;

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
    ///  Gets a picture's size made wider or narrower, and as tall as it was. It gets no wider than the space.
    /// </summary>
    /// <param name="size">The size, in screen pixels, which fits the space.</param>
    /// <param name="width">How many times as wide to make it.</param>
    /// <param name="space">The space for it, in screen pixels.</param>
    /// <returns>The size, in screen pixels.</returns>
    internal static PixelSize Widened(PixelSize size, double width, Size space)
    {
        int widest = Math.Max(1, (int)(space.Width + 0.001));
        return new(Math.Clamp((int)Math.Round(size.Width * width), 1, widest), size.Height);
    }

    /// <summary>
    ///  Gets the size of a picture that <see cref="Fit"/> sized, or, where its lines are not whole pixels and so blend
    ///  into each other, the one with whole dots when that fits, which keeps text as sharp as Sharp does.
    /// </summary>
    /// <param name="fitted">The size that <see cref="Fit"/> gave.</param>
    /// <param name="lines">The frame's scan lines.</param>
    /// <param name="whole">The size with whole dots, in screen pixels.</param>
    /// <param name="space">The space for it, in screen pixels.</param>
    /// <returns>The size, in screen pixels.</returns>
    internal static PixelSize Unblended(PixelSize fitted, int lines, PixelSize whole, Size space) =>
        fitted.Height % lines == 0 || whole.Width > space.Width + 0.001 || whole.Height > space.Height + 0.001
            ? fitted
            : whole;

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
