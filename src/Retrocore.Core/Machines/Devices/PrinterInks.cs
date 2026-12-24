// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  The colors of <see cref="PrinterInk"/>.
/// </summary>
public static class PrinterInks
{
    /// <summary>
    ///  How many colors there are: one for each way to have the inks on top of each other, and bare paper.
    /// </summary>
    internal const int Count = 16;

    /// <summary>
    ///  How many inks there are.
    /// </summary>
    internal const int Kinds = 4;

    private const int BytesPerColor = 3;

    /// <summary>
    ///  Gets the colors by the inks' bits: red, green and blue for each. They are guesses at what a ribbon looks like.
    /// </summary>
    internal static ReadOnlySpan<byte> Palette =>
    [
        0xFF, 0xFF, 0xFF,
        0xF5, 0xD0, 0x00,
        0xD0, 0x10, 0x60,
        0xE8, 0x60, 0x10,
        0x00, 0x78, 0xC8,
        0x10, 0x90, 0x40,
        0x5A, 0x28, 0x90,
        0x40, 0x30, 0x30,

        // With black on top.
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    ];

    /// <summary>
    ///  Gets the color of inks on top of each other.
    /// </summary>
    /// <param name="inks">The inks.</param>
    /// <returns>The color's red, green and blue.</returns>
    public static (byte Red, byte Green, byte Blue) Color(PrinterInk inks)
    {
        ReadOnlySpan<byte> color = Palette.Slice(((int)inks & (Count - 1)) * BytesPerColor, BytesPerColor);
        return (color[0], color[1], color[2]);
    }
}
