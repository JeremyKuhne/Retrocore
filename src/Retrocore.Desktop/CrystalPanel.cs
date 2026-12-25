// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.AtariST;

namespace Retrocore.Desktop;

/// <summary>
///  A machine's liquid crystal panel: its dots' proportions, colors and speed, for <see cref="LiquidCrystal"/>.
/// </summary>
/// <remarks>
///  <para>
///   The Model 100's is a reflective twisted nematic panel of 240 by 64 dots, 0.73 mm across and 0.8 mm apart, driven at
///   1/32 duty (Tandy, TRS-80 Model 100 Technical Reference Manual, "Specifications" and "LCD Panel"). The manual does not
///   give its response, so that is of Hitachi's LM200, a module of as many dots at the same duty: 150 ms typically to
///   darken or to clear (Hitachi, Liquid Crystal Display Modules, 1987, "Optical Data", notes 4 and 6).
///  </para>
///  <para>
///   The STacy's is a backlit supertwist panel, blue on white (ST-Log 35, August 1989, page 15, of the machines to be
///   sold; the prototype it saw was amber). No document of the panel itself was found, so its dots are of
///   Hitachi's LM252X, a module of as many: 0.33 mm across and 0.36 mm apart (the same book, the module's page). That
///   module's response, typically 250 ms to darken and 350 ms to clear, would all but hide a moving pointer, where the
///   same issue's report from COMDEX saw "a very subtle lag"; so the STacy's 80 ms is a choice, to look so.
///  </para>
///  <para>
///   No document gives the colors' values, which are chosen by eye too.
///  </para>
/// </remarks>
/// <param name="Clear">A clear dot's color, as sRGB.</param>
/// <param name="Dark">The hue of a dark dot, as sRGB, whose brightness the contrast sets.</param>
/// <param name="Gap">How much of the way from one dot to the next is bare.</param>
/// <param name="Darkening">The time a dot takes from a tenth to nine tenths of the way to dark.</param>
/// <param name="Clearing">The time a dot takes from a tenth to nine tenths of the way to clear.</param>
internal sealed record CrystalPanel(
    (byte Red, byte Green, byte Blue) Clear,
    (byte Red, byte Green, byte Blue) Dark,
    float Gap,
    TimeSpan Darkening,
    TimeSpan Clearing)
{
    /// <summary>
    ///  Gets the panel of the Model 100 and the Tandy 102, whose clear dots keep the machine's own color.
    /// </summary>
    internal static CrystalPanel Model100 { get; } = new(
        (0xA8, 0xB4, 0x98),
        (0xA8, 0xB4, 0x98),
        (0.8f - 0.73f) / 0.8f,
        TimeSpan.FromMilliseconds(150),
        TimeSpan.FromMilliseconds(150));

    /// <summary>
    ///  Gets the STacy's panel.
    /// </summary>
    internal static CrystalPanel Stacy { get; } = new(
        (0xD8, 0xDE, 0xDE),
        (0x48, 0x58, 0x90),
        (0.36f - 0.33f) / 0.36f,
        TimeSpan.FromMilliseconds(80),
        TimeSpan.FromMilliseconds(80));

    /// <summary>
    ///  Gets the panel a machine's picture is on.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="model">The name of the machine's model.</param>
    /// <param name="height">The frame's rows, or 0 before there is one.</param>
    /// <returns>The panel, or null for a picture a beam draws.</returns>
    /// <remarks>
    ///  <para>
    ///   The STacy's panel shows its monochrome picture, whose frame is 400 rows; with a color monitor on its port the
    ///   picture is the monitor's.
    ///  </para>
    /// </remarks>
    internal static CrystalPanel? Of(string machine, string? model, int height) => machine switch
    {
        "trs80-model100" => Model100,
        "atarist" when height == 400 && model == StModel.Stacy.Name => Stacy,
        _ => null
    };
}
