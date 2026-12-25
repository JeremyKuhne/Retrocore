// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Chips;

// What the V9958 adds, with its registers 25-27: YJK colors, scrolling across, and commands in every mode. The
// registers are 0 after a reset, and do nothing in a V9938.
public partial class V9938
{
    // A color in the frame with this bit has five bits each of green (10-14), red (5-9) and blue (0-4).
    private const int IsDeepColor = 0x8000;

    // Register 25's mask over the left of the picture: 8 dots, or 16 of the modes with 512.
    private const int MaskedPixels = 16;

    private const int CharacterPixels = 16;

    private readonly bool _isV9958;

    // A line of the one or two pages that the picture scrolls over.
    private readonly ushort[] _pages;

    // The page of the pair that a picture scrolled over two is being drawn from, or null for register 2's own.
    private int? _drawnPage;

    private static uint[]? s_deepRgbaColors;

    private bool HasExtension(int bit) => _isV9958 && (_registers[25] & bit) != 0;

    private bool HasTwoPages => HasExtension(0x01);

    private bool IsLeftMasked => HasExtension(0x02);

    private bool IsYjk => HasExtension(0x08);

    // Whether a YJK dot's bit 3 marks it for a color of the palette.
    private bool HasYjkAttributes => HasExtension(0x10);

    // Outside GRAPHIC 4 to 7, register 25's CMD has the commands work as in GRAPHIC 7: a byte a dot and 256 to a line.
    private V9938Mode CommandMode =>
        HasExtension(0x40) && !IsBitmap(Mode) ? V9938Mode.Graphic7 : Mode;

    // Register 2, whose bit 5 is the page's lowest address bit: 15, or 16 in GRAPHIC 6 and 7.
    private int NameRegister => _drawnPage is { } page ? (_registers[2] & ~0x20) | (page << 5) : _registers[2];

    // The handbook counts the scrolling in every mode's dots, with no word on the text modes, whose characters aren't
    // the eight dots that register 26 moves by. That they don't scroll is MAME's reading (v9938.cpp). Register 25's
    // mask would only cover the border there, as their picture starts nine dots in.
    private bool IsScrolledAcross(V9938Mode mode) => _isV9958
        && mode is not (V9938Mode.Text1 or V9938Mode.Text2)
        && (HasTwoPages || (_registers[26] & 0x3F) != 0 || (_registers[27] & 7) != 0);

    // Register 26 moves the picture to the left by eight dots at a time, and register 27 to the right by one, or by 16
    // and two of the modes with 512. What leaves at the left comes back at the right, or with two pages the next page
    // does. The dots at the left that register 27 moves the picture away from show the backdrop.
    private bool DrawScrolledAcross(
        V9938Mode mode,
        int y,
        Span<ushort> picture,
        ReadOnlySpan<ushort> colors,
        ushort evenBackdrop,
        ushort oddBackdrop)
    {
        Span<ushort> pages = HasTwoPages ? _pages : _pages.AsSpan(0, PictureWidth);
        bool hasSprites = false;
        for (int start = 0; start < pages.Length; start += PictureWidth)
        {
            if (HasTwoPages) { _drawnPage = start / PictureWidth; }
            hasSprites = DrawPicture(mode, y, pages.Slice(start, PictureWidth), colors, evenBackdrop, oddBackdrop);
        }

        _drawnPage = null;
        if (!hasSprites) { return false; }

        int left = (_registers[26] & 0x3F) * CharacterPixels;
        int right = (_registers[27] & 7) * 2;
        for (int pixel = right; pixel < PictureWidth; pixel++)
        {
            picture[pixel] = pages[(left + pixel - right) & (pages.Length - 1)];
        }

        return true;
    }

    // Four dots share J and K, the color, in their bytes' bits 0-2, and each has its own Y, the brightness, in bits
    // 3-7. With attributes Y has only bits 4-7, and bit 3 marks a dot for which they are a color of the palette
    // instead. The handbook doesn't say what color 0 does then: here the backdrop shows through it, as in the other
    // modes.
    private void DrawYjk(int y, Span<ushort> picture, ushort backdrop)
    {
        int address = BitmapLine(y, wide: true);
        Span<int> dots = stackalloc int[4];
        for (int index = 0; index < 256; index += 4)
        {
            for (int dot = 0; dot < 4; dot++) { dots[dot] = ReadMemory(address & (~0xFF | (index + dot))); }
            int k = SignedChroma(dots[0], dots[1]);
            int j = SignedChroma(dots[2], dots[3]);
            for (int dot = 0; dot < 4; dot++)
            {
                int value = dots[dot];
                ushort color;
                if (HasYjkAttributes && (value & 0x08) != 0)
                {
                    color = value >> 4 == 0 && !IsColor0Solid ? backdrop : _palette[value >> 4];
                }
                else
                {
                    color = YjkColor(HasYjkAttributes ? (value >> 4) << 1 : value >> 3, j, k);
                }

                picture.Slice((index + dot) * 2, 2).Fill(color);
            }
        }
    }

    // Six bits, -32 to 31, of which the first dot has the low three.
    private static int SignedChroma(int low, int high) => ((((high & 7) << 3) | (low & 7)) ^ 0x20) - 0x20;

    // The handbook's formulas. It doesn't say how blue is rounded, but gives the colors there are: 19,268, or 12,499
    // with attributes. Dividing the whole sum, rather than its parts, gives exactly those.
    private static ushort YjkColor(int y, int j, int k)
    {
        int red = Math.Clamp(y + j, 0, 31);
        int green = Math.Clamp(y + k, 0, 31);
        int blue = Math.Clamp(((5 * y) - (2 * j) - k) >> 2, 0, 31);
        return (ushort)(IsDeepColor | (green << 10) | (red << 5) | blue);
    }

    private static uint GetRgba(ushort color) => (color & IsDeepColor) == 0
        ? s_rgbaColors[color]
        : (s_deepRgbaColors ??= CreateDeepRgbaColors())[color & ~IsDeepColor];

    private static uint[] CreateDeepRgbaColors()
    {
        uint[] colors = new uint[IsDeepColor];
        for (int color = 0; color < colors.Length; color++)
        {
            uint rgba = (Level(color >> 5) << 24) | (Level(color >> 10) << 16) | (Level(color) << 8) | 0xFF;
            colors[color] = BitConverter.IsLittleEndian ? BinaryPrimitives.ReverseEndianness(rgba) : rgba;
        }

        return colors;

        static uint Level(int bits) => (uint)((((bits & 31) * 255) + 15) / 31);
    }
}
