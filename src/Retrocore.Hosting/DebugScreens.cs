// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  The monitors a machine's video can be shown on, by the names the launch's <c>screen</c> option and the
///  <c>retro/screen</c> request take.
/// </summary>
internal static class DebugScreens
{
    /// <summary>
    ///  A color monitor or television.
    /// </summary>
    internal const string Color = "color";

    /// <summary>
    ///  A composite monitor that shows patterns of fine dots as the machine's artifact colors and leaves other detail
    ///  sharp, where <see cref="Color"/> shows each dot in its own color. On a PAL 64, one that blends each line's color with
    ///  the line above's. On the Apple IIgs, its RGB monitor with Super Hi-Res's fine stripes blended.
    /// </summary>
    internal const string Composite = "composite";

    /// <summary>
    ///  A color television of the time, which takes all fine detail for color, so text has colored fringes too.
    /// </summary>
    internal const string Television = "tv";

    /// <summary>
    ///  An RGB color monitor, on a IIe's RGB card: colors without the composite signal's fringing.
    /// </summary>
    internal const string Rgb = "rgb";

    /// <summary>
    ///  A black and white monochrome monitor.
    /// </summary>
    internal const string White = "white";

    /// <summary>
    ///  A green-phosphor monochrome monitor.
    /// </summary>
    internal const string Green = "green";

    /// <summary>
    ///  An amber-phosphor monochrome monitor.
    /// </summary>
    internal const string Amber = "amber";

    /// <summary>
    ///  Gets the monitors of a machine with color video, color first.
    /// </summary>
    internal static IReadOnlyList<string> WithColor { get; } = [Color, White, Green, Amber];

    /// <summary>
    ///  Gets the monitors of a machine that sends its colors itself and doesn't make them from patterns of dots, so that a
    ///  composite monitor shows plain color and only a television differs.
    /// </summary>
    internal static IReadOnlyList<string> WithTelevision { get; } = [Color, Television, White, Green, Amber];

    /// <summary>
    ///  Gets the monitors of a machine whose composite signal can be decoded, and of the Apple IIgs, plain color
    ///  first.
    /// </summary>
    internal static IReadOnlyList<string> WithComposite { get; } = [Color, Composite, Television, White, Green, Amber];

    /// <summary>
    ///  Gets the monitors of an Apple II or II Plus, an Apple III, an NTSC Atari 8-bit and a PAL 64: the composite one
    ///  first, as its default, as plain color shows as stripes what is meant to be a solid color.
    /// </summary>
    internal static IReadOnlyList<string> CompositeFirst { get; } = [Composite, Color, Television, White, Green, Amber];

    /// <summary>
    ///  Gets the monitors of a IIe, which takes an RGB card, or a IIc, which takes an adapter.
    /// </summary>
    internal static IReadOnlyList<string> Apple2Rgb { get; } = [Composite, Color, Television, Rgb, White, Green, Amber];

    /// <summary>
    ///  Gets the monitors of a machine whose video has no color, green first, as its default.
    /// </summary>
    internal static IReadOnlyList<string> Monochrome { get; } = [Green, White, Amber];

    /// <summary>
    ///  Gets the monitors of a machine whose own monochrome display is white, first as its default.
    /// </summary>
    internal static IReadOnlyList<string> WhiteMonochrome { get; } = [White, Green, Amber];

    /// <summary>
    ///  Gets the one monitor of a machine shown on its own black and white panel, which leaves nothing to choose.
    /// </summary>
    internal static IReadOnlyList<string> Panel { get; } = [White];

    /// <summary>
    ///  Names a monitor for the user, as the menus that choose one show it.
    /// </summary>
    /// <param name="machine">The launch's machine option, such as <c>apple2gs</c>.</param>
    /// <param name="screen">The monitor's name in a launch.</param>
    /// <returns>The name to show, or <paramref name="screen"/> for a monitor it doesn't know.</returns>
    /// <remarks>
    ///  <para>
    ///   An Apple IIgs's <see cref="Color"/> is its RGB monitor, so it has the name that a IIe's <see cref="Rgb"/> has.
    ///   The extension's display panel (display.ts) gives the same names, which a test checks.
    ///  </para>
    /// </remarks>
    internal static string DisplayName(string machine, string screen) => screen switch
    {
        Color when machine == "apple2gs" => "Color RGB",
        Color => "Color",
        Composite => "Color composite",
        Television => "Color TV",
        Rgb => "Color RGB",
        White => "Black and white",
        Green => "Green",
        Amber => "Amber",
        _ => screen
    };

    /// <summary>
    ///  Says how a machine's picture looks on a monitor, to help choose one.
    /// </summary>
    /// <param name="machine">The launch's machine option, such as <c>apple2</c>.</param>
    /// <param name="screen">The monitor's name.</param>
    /// <param name="screens">The machine's monitors.</param>
    /// <returns>A sentence or two, or an empty string for a monitor it doesn't know.</returns>
    /// <remarks>
    ///  <para>
    ///   The extension's display panel (display.ts) says the same, which a test checks.
    ///  </para>
    /// </remarks>
    internal static string Describe(string machine, string screen, IReadOnlyList<string> screens)
    {
        bool apple2 = machine == "apple2";
        bool color = screens.Contains(Color);
        return screen switch
        {
            Color when apple2 => "Each hi-res dot in its own color. Sharp, but filled areas look striped.",
            Color when machine == "apple3" => "As Color composite, but filled hi-res areas in Apple II emulation look striped.",
            Color when machine is "apple2gs" or "ibmpc" or "pcjr" or "tandy1000" => "An RGB monitor: each pixel in its own color, with sharp edges.",
            Color when machine == "coco" && screens.Contains(Composite) => "Sharp, with fine patterns colored a pair of dots at a time.",
            Color => "Each pixel in its own color, with sharp edges.",
            Composite when machine == "apple2gs" => "Color RGB, with the fine stripes of Super Hi-Res blended into solid colors. Text stays sharp.",
            Composite when machine == "apple3" => "Filled hi-res areas in Apple II emulation are solid colors, and text stays sharp.",
            Composite when machine == "c64" => "Two colors on alternate lines blend into one, as on any PAL set, and text stays sharp.",
            Composite when apple2 => "Filled areas are solid colors, and text stays sharp.",
            Composite => "Fine patterns become solid colors, as many games expect, and text stays sharp.",
            Television when screens.Contains(Composite) && machine != "apple2gs" => "A television of the time: softer, with colored fringes.",
            Television when machine == "c128" => "A television of the time, for the 40 columns: softer, with colors that run into their neighbors.",
            Television => "A television of the time: softer, with colors that run into their neighbors.",
            Rgb => "An RGB monitor: solid colors, exact edges and no fringes.",
            White or Green or Amber when apple2 => "A monochrome monitor. Every dot is sharp, which is best for 80 columns and double hi-res text.",
            White when color => "A black and white monitor: colors become shades of gray.",
            Green when color => "A green monitor: colors become shades of green.",
            Amber when color => "An amber monitor: colors become shades of amber.",
            White => "A black and white screen.",
            Green => "A green screen.",
            Amber => "An amber screen.",
            _ => ""
        };
    }

    /// <summary>
    ///  Checks that a machine can be shown on a monitor.
    /// </summary>
    /// <param name="screen">The monitor's name.</param>
    /// <param name="screens">The machine's monitors.</param>
    /// <returns>The monitor's name.</returns>
    /// <exception cref="ArgumentException">The machine has no such monitor.</exception>
    internal static string Require(string screen, IReadOnlyList<string> screens) => screens.Contains(screen)
        ? screen
        : throw new ArgumentException(screens.Count == 1
            ? $"screen must be {screens[0]} on this machine."
            : $"screen must be {string.Join(", ", screens.SkipLast(1))} or {screens[^1]} on this machine.");

    /// <summary>
    ///  Gets the monitor that the color/graphics adapter, the PCjr or the Tandy 1000 draws for.
    /// </summary>
    /// <param name="screen">The monitor's name.</param>
    /// <returns>
    ///  The monitor; the RGB one for a monochrome one, whose phosphor <see cref="Show(Span{byte}, string)"/> lights.
    /// </returns>
    internal static CgaMonitor PcMonitor(string screen) => screen switch
    {
        Composite => CgaMonitor.Composite,
        Television => CgaMonitor.Television,
        _ => CgaMonitor.Rgb
    };

    /// <summary>
    ///  Shows a frame of a machine that has <see cref="Television"/> as its monitor does.
    /// </summary>
    /// <param name="pixels">The frame's RGBA pixels, changed in place.</param>
    /// <param name="width">The pixels in a row, a dot each.</param>
    /// <param name="screen">The monitor's name.</param>
    /// <param name="television">The machine's television, made when it is first shown on one.</param>
    /// <param name="dotHertz">The dot clock in hertz.</param>
    /// <param name="lineDots">The dots in a whole scan line, blanking and all.</param>
    internal static void Show(
        Span<byte> pixels,
        int width,
        string screen,
        ref CompositeTelevision? television,
        double dotHertz,
        int lineDots)
    {
        if (screen != Television)
        {
            Show(pixels, screen);
            return;
        }

        television ??= new(dotHertz, lineDots);
        television.Show(pixels, width);
    }

    /// <summary>
    ///  Shows RGBA video on a monochrome monitor: each pixel lit in the phosphor's color by its brightness, so
    ///  white at the machines' 240 lights the phosphor fully. A color monitor leaves the pixels as they are.
    /// </summary>
    /// <param name="rgba">The pixels, changed in place.</param>
    /// <param name="screen">The monitor.</param>
    internal static void Show(Span<byte> rgba, string screen)
    {
        // The phosphors the Apple II's monochrome video draws in.
        (int red, int green, int blue) = screen switch
        {
            White => (240, 240, 240),
            Green => (51, 255, 102),
            Amber => (255, 176, 0),
            _ => (-1, -1, -1)
        };

        if (red < 0) { return; }

        for (int i = 0; i + 3 < rgba.Length; i += 4)
        {
            // Rec. 601 luma, in thousandths, scaled so the machines' white (240) is full brightness.
            int luma = (299 * rgba[i]) + (587 * rgba[i + 1]) + (114 * rgba[i + 2]);
            rgba[i] = Lit(red, luma);
            rgba[i + 1] = Lit(green, luma);
            rgba[i + 2] = Lit(blue, luma);
        }
    }

    private static byte Lit(int phosphor, int luma) => (byte)Math.Min(255, phosphor * luma / 240_000);
}
