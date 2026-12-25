// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

// The screen modes. A table's registers give the high bits of its addresses, and the low bits the data book has as 1
// are a mask: a 0 there keeps that address bit 0.
public partial class V9938
{
    private const int AllBits = VideoMemorySize - 1;

    // The text modes' picture starts nine dots into the other modes'.
    private const int TextMargin = (TextStartClock - PictureStartClock) / 2;

    private int NameTable => ((NameRegister << 10) | 0x3FF) & AllBits;

    private int PatternTable => ((_registers[4] << 11) | 0x7FF) & AllBits;

    private int ColorTable => ((_registers[10] << 14) | (_registers[3] << 6) | 0x3F) & AllBits;

    // Whether color 0 is a color of its own rather than transparent.
    private bool IsColor0Solid => (_registers[8] & 0x20) != 0;

    // Draws a row of the frame: a line of the picture between its borders, or a line of border.
    private void DrawRow(int line, bool inPicture, Span<ushort> row, bool updateStatus)
    {
        V9938Mode mode = Mode;
        (ushort evenBackdrop, ushort oddBackdrop) = GetBackdrop(mode);
        FillBackdrop(row, evenBackdrop, oddBackdrop);
        if (!inPicture || !IsScreenOn) { return; }

        // The backdrop shows through color 0.
        Span<ushort> colors = stackalloc ushort[16];
        _palette.CopyTo(colors);
        if (!IsColor0Solid) { colors[0] = evenBackdrop; }

        Span<ushort> picture = row.Slice(Border - (Signed(_registers[18]) * 2), PictureWidth);
        int y = (line + _registers[23]) & 0xFF;
        bool hasSprites = IsScrolledAcross(mode)
            ? DrawScrolledAcross(mode, y, picture, colors, evenBackdrop, oddBackdrop)
            : DrawPicture(mode, y, picture, colors, evenBackdrop, oddBackdrop);

        if (!hasSprites) { return; }
        DrawSprites(mode, line, picture, updateStatus);
        if (IsLeftMasked) { FillBackdrop(picture[..MaskedPixels], evenBackdrop, oddBackdrop); }
    }

    // Draws a line of what a screen mode's tables hold, and gives whether the mode has sprites to go over it.
    private bool DrawPicture(
        V9938Mode mode,
        int y,
        Span<ushort> picture,
        ReadOnlySpan<ushort> colors,
        ushort evenBackdrop,
        ushort oddBackdrop)
    {
        switch (mode)
        {
            case V9938Mode.Graphic1:
            case V9938Mode.Graphic2:
            case V9938Mode.Graphic3:
                DrawPatterns(mode, y, picture, colors);
                break;
            case V9938Mode.Multicolor:
                DrawMulticolor(y, picture, colors);
                break;
            case V9938Mode.Text1:
                DrawText1(y, picture, colors);
                return false;
            case V9938Mode.Text2:
                DrawText2(y, picture, colors);
                return false;
            case V9938Mode.Graphic4:
                DrawGraphic4(y, picture, colors);
                break;
            case V9938Mode.Graphic5:
                DrawGraphic5(y, picture, colors, oddBackdrop);
                break;
            case V9938Mode.Graphic6:
                DrawGraphic6(y, picture, colors);
                break;
            case V9938Mode.Graphic7 when IsYjk:
                DrawYjk(y, picture, evenBackdrop);
                break;
            case V9938Mode.Graphic7:
                DrawGraphic7(y, picture, evenBackdrop);
                break;
            default:
                return false;
        }

        return true;
    }

    private static void FillBackdrop(Span<ushort> row, ushort evenBackdrop, ushort oddBackdrop)
    {
        if (evenBackdrop == oddBackdrop)
        {
            row.Fill(evenBackdrop);
            return;
        }

        for (int index = 0; index < row.Length; index += 2)
        {
            row[index] = evenBackdrop;
            row[index + 1] = oddBackdrop;
        }
    }

    // Register 7's color, or two that take turns across the line in GRAPHIC 5.
    private (ushort Even, ushort Odd) GetBackdrop(V9938Mode mode)
    {
        int color = _registers[7];
        return mode switch
        {
            V9938Mode.Graphic5 => (_palette[(color >> 2) & 3], _palette[color & 3]),
            V9938Mode.Graphic7 => (DirectColor(color), DirectColor(color)),
            _ => (_palette[color & 15], _palette[color & 15])
        };
    }

    // GRAPHIC 7's byte: green in bits 5-7, red in 2-4 and blue in 0-1.
    private static ushort DirectColor(int value) => Color(value >> 2, value >> 5, s_blueLevels[value & 3]);

    // Two bits of blue out of the three the outputs have: the low one is set when both are (MAME's v9938.cpp). The data
    // book's fixed sprite colors, whose blue is 0, 2 or 7, agree.
    private static readonly byte[] s_blueLevels = [0, 2, 4, 7];

    private void DrawPatterns(V9938Mode mode, int y, Span<ushort> picture, ReadOnlySpan<ushort> colors)
    {
        int names = (NameTable & ~0x3FF) + ((y >> 3) << 5);
        for (int column = 0; column < 32; column++)
        {
            int name = ReadMemory(names + column);
            int pattern;
            int color;
            if (mode == V9938Mode.Graphic1)
            {
                pattern = ReadMemory((PatternTable & ~0x7FF) + (name << 3) + (y & 7));
                color = ReadMemory((ColorTable & ~0x3F) + (name >> 3));
            }
            else
            {
                // A third of the screen, 64 lines, has its own 256 patterns.
                int offset = 0x1_E000 | ((y & 0xC0) << 5) | (name << 3) | (y & 7);
                pattern = ReadMemory(PatternTable & offset);
                color = ReadMemory(ColorTable & offset);
            }

            ushort one = colors[color >> 4];
            ushort zero = colors[color & 15];
            for (int dot = 0; dot < 8; dot++)
            {
                picture.Slice(((column * 8) + dot) * 2, 2).Fill((pattern & (0x80 >> dot)) != 0 ? one : zero);
            }
        }
    }

    private void DrawMulticolor(int y, Span<ushort> picture, ReadOnlySpan<ushort> colors)
    {
        int names = (NameTable & ~0x3FF) + ((y >> 3) << 5);
        for (int column = 0; column < 32; column++)
        {
            int name = ReadMemory(names + column);
            int blocks = ReadMemory((PatternTable & ~0x7FF) + (name << 3) + ((y >> 2) & 7));
            picture.Slice(column * 16, 8).Fill(colors[blocks >> 4]);
            picture.Slice((column * 16) + 8, 8).Fill(colors[blocks & 15]);
        }
    }

    private void DrawText1(int y, Span<ushort> picture, ReadOnlySpan<ushort> colors)
    {
        int names = (NameTable & ~0x3FF) + ((y >> 3) * 40);
        ushort one = colors[_registers[7] >> 4];
        ushort zero = colors[_registers[7] & 15];
        for (int column = 0; column < 40; column++)
        {
            int pattern = ReadMemory((PatternTable & ~0x7FF) + (ReadMemory(names + column) << 3) + (y & 7));
            for (int dot = 0; dot < 6; dot++)
            {
                picture.Slice(TextMargin + (((column * 6) + dot) * 2), 2)
                    .Fill((pattern & (0x80 >> dot)) != 0 ? one : zero);
            }
        }
    }

    private void DrawText2(int y, Span<ushort> picture, ReadOnlySpan<ushort> colors)
    {
        for (int column = 0; column < 80; column++)
        {
            int position = ((y >> 3) * 80) + column;
            int name = ReadMemory(NameTable & (0x1_F000 | position));
            int pattern = ReadMemory((PatternTable & ~0x7FF) + (name << 3) + (y & 7));

            // The color table has a bit for each character, which marks it for register 12's colors.
            int marks = ReadMemory(ColorTable & (0x1_FE00 | (position >> 3)));
            bool marked = _alternate && (marks & (0x80 >> (position & 7))) != 0;
            int color = marked ? _registers[12] : _registers[7];
            for (int dot = 0; dot < 6; dot++)
            {
                picture[TextMargin + (column * 6) + dot] =
                    colors[(pattern & (0x80 >> dot)) != 0 ? color >> 4 : color & 15];
            }
        }
    }

    // Whether the bitmap modes show the even page of the pair register 2 names the odd one of: for part of the time
    // with register 13, and in every first field with register 9's bit 2.
    private bool ShowsEvenPage =>
        !HasTwoPages && (_alternate || ((_registers[9] & 0x04) != 0 && !_drawsSecondField));

    // The address of a bitmap's line: 128 bytes a line and four pages of 32 KB, or 256 and two of 64 KB, whose page bit
    // is register 2's bit 5 too.
    private int BitmapLine(int y, bool wide)
    {
        int table = wide ? ((NameRegister << 11) | 0x7FF) & AllBits : NameTable;
        int line = wide ? 0x1_0000 | (y << 8) : 0x1_8000 | (y << 7);
        if (ShowsEvenPage) { line &= wide ? ~0x1_0000 : ~0x8000; }
        return table & (line | (wide ? 0xFF : 0x7F));
    }

    private void DrawGraphic4(int y, Span<ushort> picture, ReadOnlySpan<ushort> colors)
    {
        int address = BitmapLine(y, wide: false);
        for (int index = 0; index < 128; index++)
        {
            int dots = ReadMemory(address & (~0x7F | index));
            picture.Slice(index * 4, 2).Fill(colors[dots >> 4]);
            picture.Slice((index * 4) + 2, 2).Fill(colors[dots & 15]);
        }
    }

    private void DrawGraphic5(int y, Span<ushort> picture, ReadOnlySpan<ushort> colors, ushort oddBackdrop)
    {
        int address = BitmapLine(y, wide: false);
        for (int index = 0; index < 128; index++)
        {
            int dots = ReadMemory(address & (~0x7F | index));
            for (int dot = 0; dot < 4; dot++)
            {
                int color = (dots >> (6 - (dot * 2))) & 3;
                picture[(index * 4) + dot] =
                    color == 0 && !IsColor0Solid && (dot & 1) != 0 ? oddBackdrop : colors[color];
            }
        }
    }

    private void DrawGraphic6(int y, Span<ushort> picture, ReadOnlySpan<ushort> colors)
    {
        int address = BitmapLine(y, wide: true);
        for (int index = 0; index < 256; index++)
        {
            int dots = ReadMemory(address & (~0xFF | index));
            picture[index * 2] = colors[dots >> 4];
            picture[(index * 2) + 1] = colors[dots & 15];
        }
    }

    private void DrawGraphic7(int y, Span<ushort> picture, ushort backdrop)
    {
        int address = BitmapLine(y, wide: true);
        for (int index = 0; index < 256; index++)
        {
            int color = ReadMemory(address & (~0xFF | index));
            picture.Slice(index * 2, 2).Fill(color == 0 && !IsColor0Solid ? backdrop : DirectColor(color));
        }
    }
}
