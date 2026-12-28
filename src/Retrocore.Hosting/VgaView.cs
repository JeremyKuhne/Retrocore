// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  What a debug target says of a VGA, in whichever machine it is.
/// </summary>
internal static class VgaView
{
    /// <summary>
    ///  Gets the card's memory and ROM.
    /// </summary>
    internal static IReadOnlyList<DebugRegion> Regions { get; } =
    [
        new("VGA memory", 0xA_0000, 0x2_0000, "ram"),
        new("VGA BIOS", (int)Vga.BiosAddress, PcRoms.VgaBiosSize, "rom")
    ];

    /// <summary>
    ///  Gets the hardware row of the card.
    /// </summary>
    /// <param name="vga">The card.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(Vga vga) => new(
        "video",
        "Video",
        $"Video Graphics Array, 256 KB, {(vga.Monitor == VgaMonitor.Color ? "color" : "monochrome")} display",
        "IBM's PS/2 Display Adapter: text of 720×400 dots, and up to 640×480 with 16 colors or 320×200 with 256, of "
            + "262,144. The launch's displayAdapter and vgaMonitor options.");

    /// <summary>
    ///  Gets the monitors that show the card's picture.
    /// </summary>
    /// <param name="vga">The card.</param>
    /// <returns>The monitors, by <see cref="DebugScreens"/>' names.</returns>
    internal static IReadOnlyList<string> Screens(Vga vga) =>
        vga.Monitor == VgaMonitor.Monochrome ? DebugScreens.WhiteMonochrome : DebugScreens.WithColor;

    /// <summary>
    ///  Gets the page of text that the card shows.
    /// </summary>
    /// <param name="vga">The card.</param>
    /// <returns>The page, or null in a graphics mode.</returns>
    internal static PcTextPage? TextPage(Vga vga)
    {
        // The graphics controller's miscellaneous register: graphics in bit 0, and the window in bits 2 and 3.
        int window = vga.Memory.Graphics[6];
        ReadOnlySpan<byte> crtc = vga.Crtc.Registers;
        int lines = (((crtc[0x07] & 0x40) << 3) | ((crtc[0x07] & 0x02) << 7) | crtc[0x12]) + 1;
        return (window & 1) != 0 || (window & 8) == 0
            ? null
            : new(
                (window & 4) != 0 ? 0xB_8000u : 0xB_0000u,
                0x8000,
                (crtc[0x0C] << 8) | crtc[0x0D],
                crtc[0x13] * 2,
                crtc[0x01] + 1,
                lines / CharacterLines(crtc),
                // The sequencer's clocking mode register has a bit for the screen off.
                vga.IsPictureOn && (vga.Memory.Sequencer[1] & 0x20) == 0);
    }

    /// <summary>
    ///  Gets the mouse's steps for the picture's dots and lines. A character is 8 of the driver's dots by 8 of its lines,
    ///  whatever its size.
    /// </summary>
    /// <param name="vga">The card.</param>
    /// <returns>The steps across for some dots, and the steps down for some lines.</returns>
    internal static ((int Steps, int Dots) Across, (int Steps, int Lines) Down) MouseSteps(Vga vga)
    {
        ReadOnlySpan<byte> crtc = vga.Crtc.Registers;
        if (TextPage(vga) is not null)
        {
            return (vga.CharacterPixels == 9 ? (8, 9) : (1, 1), (16, CharacterLines(crtc)));
        }

        // A graphics mode that shows no line twice has 350 or 480 of them.
        return ((1, 1), (crtc[0x09] & 0x9F) == 0 ? (2, 1) : (1, 1));
    }

    // The lines of the frame that a character of text has. One of the register's bits shows each line twice.
    private static int CharacterLines(ReadOnlySpan<byte> crtc) =>
        ((crtc[0x09] & 0x1F) + 1) * ((crtc[0x09] & 0x80) != 0 ? 2 : 1);
}
