// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Numerics;
using System.Text;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Makes a TrueType font of a <see cref="PrinterFont"/>: each character is its dots, all of them exactly in place.
/// </summary>
/// <remarks>
///  <para>
///   Built from Microsoft's <i>OpenType specification</i>, version 1.9.1: the tables that a font with TrueType outlines
///   needs. A dot is a glyph of its own, a circle of eight curves, and a character is a composite of it, so the files
///   are small. At 12 points a character is a tenth of an inch wide and the dots have the size that they have on paper.
///  </para>
/// </remarks>
internal static partial class TrueTypeFont
{
    // A 12-point em is 1/6 inch, so that an inch is 12,960 units, half a dot 108 and the space between two pins 180.
    private const int UnitsPerEm = 2160;
    private const int HalfDot = UnitsPerEm / 20;
    private const int PinPitch = UnitsPerEm / 12;
    private const int Advance = 12 * HalfDot;
    private const int Ascent = 1620;
    private const int Descent = UnitsPerEm - Ascent;

    // The seventh pin's dot stands on the baseline. A dot is 0.29 mm across.
    private const int BaselinePin = 6;
    private const int Radius = 74;

    // The glyph for characters that the font doesn't have, the dot, and then the characters.
    private const int DotGlyph = 1;
    private const int FirstCharacter = 2;

    // Composite glyph flags: words that are offsets, and more dots to come.
    private const int ArgumentsAreWords = 0x0001;
    private const int ArgumentsAreOffsets = 0x0002;
    private const int MoreComponents = 0x0020;

    /// <summary>
    ///  Makes a font file.
    /// </summary>
    /// <param name="font">The characters.</param>
    /// <param name="isBold">Whether each dot is struck again half a dot to the right, as emphasized ones are.</param>
    /// <param name="isItalic">Whether it has the slanted characters.</param>
    /// <returns>The file.</returns>
    internal static byte[] Write(PrinterFont font, bool isBold, bool isItalic)
    {
        PrinterGlyph[] characters = PrintedAccents.Add(isItalic ? font.Italic : font.Upright);
        TableData glyphs = new();
        TableData locations = new();
        TableData metrics = new();
        List<int> lefts = [];
        int right = 0;
        int mostDots = 1;
        locations.Long(0);
        Close(left: 0);
        AddDot(glyphs);
        Close(-Radius);
        foreach (PrinterGlyph character in characters)
        {
            List<(int X, int Y)> dots = Dots(character.Columns, isBold);
            if (dots.Count != 0)
            {
                right = Math.Max(right, dots.Max(dot => dot.X) + Radius);
                mostDots = Math.Max(mostDots, dots.Count);
                AddCharacter(glyphs, dots);
            }

            Close(dots.Count == 0 ? 0 : dots.Min(dot => dot.X) - Radius);
        }

        (string Tag, byte[] Data)[] tables =
        [
            ("OS/2", Os2(characters, isBold, isItalic)),
            ("cmap", CharacterMap(characters)),
            ("glyf", glyphs.ToArray()),
            ("head", Head(right, isBold, isItalic)),
            ("hhea", HorizontalHeader(lefts, right, characters.Length)),
            ("hmtx", metrics.ToArray()),
            ("loca", locations.ToArray()),
            ("maxp", MaximumProfile(characters.Length, mostDots)),
            ("name", Names(font.Family, isBold, isItalic)),
            ("post", Post(isItalic))
        ];

        return Assemble(tables);

        void Close(int left)
        {
            while (glyphs.Length % 4 != 0)
            {
                glyphs.Byte(0);
            }

            locations.Long((uint)glyphs.Length);
            metrics.Word(Advance);
            metrics.Word(left);
            lefts.Add(left);
        }
    }

    // The middles of a character's dots, each once.
    private static List<(int X, int Y)> Dots(IReadOnlyList<ushort> columns, bool isBold)
    {
        HashSet<(int X, int Y)> dots = [];
        for (int column = 0; column < columns.Count; column++)
        {
            for (uint pins = columns[column]; pins != 0; pins &= pins - 1)
            {
                int x = Radius + (column * HalfDot);
                int y = Radius + ((BaselinePin - BitOperations.TrailingZeroCount(pins)) * PinPitch);
                dots.Add((x, y));
                if (isBold) { dots.Add((x + HalfDot, y)); }
            }
        }

        return [.. dots.OrderBy(dot => dot.X).ThenBy(dot => dot.Y)];
    }

    // A circle about the origin: points on it every 45 degrees and, between them, the corners of the octagon around it.
    private static void AddDot(TableData glyphs)
    {
        const int Points = 16;
        glyphs.Word(1);
        glyphs.Word(-Radius);
        glyphs.Word(-Radius);
        glyphs.Word(Radius);
        glyphs.Word(Radius);
        glyphs.Word(Points - 1);
        glyphs.Word(0);

        // Clockwise, as an outline that is filled goes.
        List<int> xs = [];
        List<int> ys = [];
        for (int point = 0; point < Points; point++)
        {
            bool isOnCurve = point % 2 == 0;
            glyphs.Byte(isOnCurve ? 1 : 0);
            double angle = -point * Math.PI / 8;
            double radius = isOnCurve ? Radius : Radius / Math.Cos(Math.PI / 8);
            xs.Add((int)Math.Round(radius * Math.Cos(angle)));
            ys.Add((int)Math.Round(radius * Math.Sin(angle)));
        }

        foreach (List<int> places in (List<int>[])[xs, ys])
        {
            int last = 0;
            foreach (int place in places)
            {
                glyphs.Word(place - last);
                last = place;
            }
        }
    }

    private static void AddCharacter(TableData glyphs, List<(int X, int Y)> dots)
    {
        glyphs.Word(-1);
        glyphs.Word(dots.Min(dot => dot.X) - Radius);
        glyphs.Word(dots.Min(dot => dot.Y) - Radius);
        glyphs.Word(dots.Max(dot => dot.X) + Radius);
        glyphs.Word(dots.Max(dot => dot.Y) + Radius);
        for (int index = 0; index < dots.Count; index++)
        {
            int more = index == dots.Count - 1 ? 0 : MoreComponents;
            glyphs.Word(ArgumentsAreWords | ArgumentsAreOffsets | more);
            glyphs.Word(DotGlyph);
            glyphs.Word(dots[index].X);
            glyphs.Word(dots[index].Y);
        }
    }

    private static byte[] Head(int right, bool isBold, bool isItalic)
    {
        TableData table = new();
        table.Long(0x0001_0000);
        table.Long(0x0001_0000);

        // The checksum's adjustment, which Assemble fills in, and the magic number.
        table.Long(0);
        table.Long(0x5F0F_3CF5);
        table.Word(0x000B);
        table.Word(UnitsPerEm);

        // Made and changed on January 1, 2025, in seconds since 1904, so that the same font is always the same file.
        const uint Made = 3_818_534_400;
        table.Long(0);
        table.Long(Made);
        table.Long(0);
        table.Long(Made);
        table.Word(-Radius);
        table.Word((BaselinePin - 8) * PinPitch);
        table.Word(right);
        table.Word((BaselinePin * PinPitch) + (2 * Radius));
        table.Word((isBold ? 1 : 0) | (isItalic ? 2 : 0));
        table.Word(6);
        table.Word(2);
        table.Word(1);
        table.Word(0);
        return table.ToArray();
    }

    private static byte[] HorizontalHeader(List<int> lefts, int right, int characters)
    {
        TableData table = new();
        table.Long(0x0001_0000);
        table.Word(Ascent);
        table.Word(-Descent);
        table.Word(0);
        table.Word(Advance);
        table.Word(lefts.Min());
        table.Word(Advance - right);
        table.Word(right);
        table.Word(1);
        for (int index = 0; index < 7; index++)
        {
            table.Word(0);
        }

        table.Word(FirstCharacter + characters);
        return table.ToArray();
    }

    private static byte[] MaximumProfile(int characters, int mostDots)
    {
        TableData table = new();
        table.Long(0x0001_0000);
        table.Word(FirstCharacter + characters);
        table.Word(16);
        table.Word(1);
        table.Word(16 * mostDots);
        table.Word(mostDots);
        table.Word(2);
        for (int index = 0; index < 6; index++)
        {
            table.Word(0);
        }

        table.Word(mostDots);
        table.Word(1);
        return table.ToArray();
    }

    private static byte[] Os2(PrinterGlyph[] characters, bool isBold, bool isItalic)
    {
        TableData table = new();
        table.Word(4);
        table.Word(Advance);
        table.Word(isBold ? 700 : 400);
        table.Word(5);

        // It can be embedded and installed. Then small characters' and the strikeout's sizes and places.
        table.Word(0);
        ReadOnlySpan<int> sizes = [1296, 1404, 0, 302, 1296, 1404, 0, 972, 2 * Radius, 540];
        foreach (int size in sizes)
        {
            table.Word(size);
        }

        // The class, and the family of fonts whose characters are all as wide.
        table.Word(0);
        table.Bytes([2, 0, 5, 9, 0, 0, 0, 0, 0, 0]);

        // Basic Latin and Latin-1, and the box drawing characters, which are bit 43.
        table.Long(0x0000_0003);
        table.Long(1 << (43 - 32));
        table.Long(0);
        table.Long(0);
        table.Bytes("RTRO"u8);
        table.Word((isItalic ? 1 : 0) | (isBold ? 0x20 : 0) | (isItalic || isBold ? 0 : 0x40));
        table.Word(characters[0].Character);
        table.Word(characters[^1].Character);
        table.Word(Ascent);
        table.Word(-Descent);
        table.Word(0);
        table.Word(Ascent);
        table.Word(Descent);
        table.Long(1);
        table.Long(0);
        table.Word(4 * PinPitch);
        table.Word(6 * PinPitch);
        table.Word(0);
        table.Word(' ');
        table.Word(1);
        return table.ToArray();
    }

    private static byte[] Post(bool isItalic)
    {
        TableData table = new();
        table.Long(0x0003_0000);
        table.Long(isItalic ? unchecked((uint)(-10 << 16)) : 0);

        // The underline is the ninth pin's row.
        table.Word((BaselinePin - 8) * PinPitch + (2 * Radius));
        table.Word(2 * Radius);
        table.Long(1);
        for (int index = 0; index < 4; index++)
        {
            table.Long(0);
        }

        return table.ToArray();
    }

    // Format 4: segments of codes that follow each other, and one for the end.
    private static byte[] CharacterMap(PrinterGlyph[] characters)
    {
        List<(int First, int Last, int Glyph)> segments = [];
        for (int index = 0; index < characters.Length; index++)
        {
            int code = characters[index].Character;
            if (segments is [.., (int first, int last, int glyph)] && last == code - 1)
            {
                segments[^1] = (first, code, glyph);
            }
            else
            {
                segments.Add((code, code, FirstCharacter + index));
            }
        }

        segments.Add((0xFFFF, 0xFFFF, 0));
        int count = segments.Count;
        int search = (int)BitOperations.RoundUpToPowerOf2((uint)count + 1) / 2;
        TableData table = new();
        table.Word(0);
        table.Word(1);
        table.Word(3);
        table.Word(1);
        table.Long(12);
        table.Word(4);
        table.Word(16 + (8 * count));
        table.Word(0);
        table.Word(2 * count);
        table.Word(2 * search);
        table.Word(BitOperations.Log2((uint)search));
        table.Word(2 * (count - search));
        foreach ((_, int last, _) in segments)
        {
            table.Word(last);
        }

        table.Word(0);
        foreach ((int first, _, _) in segments)
        {
            table.Word(first);
        }

        foreach ((int first, _, int glyph) in segments)
        {
            table.Word(first == 0xFFFF ? 1 : glyph - first);
        }

        for (int index = 0; index < count; index++)
        {
            table.Word(0);
        }

        return table.ToArray();
    }

    private static byte[] Names(string family, bool isBold, bool isItalic)
    {
        string style = (isBold, isItalic) switch
        {
            (true, true) => "Bold Italic",
            (true, false) => "Bold",
            (false, true) => "Italic",
            _ => "Regular"
        };

        string full = style == "Regular" ? family : $"{family} {style}";
        (int Id, string Text)[] names =
        [
            (1, family),
            (2, style),
            (3, $"Retrocore: {full}"),
            (4, full),
            (5, "Version 1.0"),
            (6, $"{family}-{style}".Replace(" ", "", StringComparison.Ordinal))
        ];

        TableData table = new();
        TableData text = new();
        table.Word(0);
        table.Word(names.Length);
        table.Word(6 + (12 * names.Length));
        foreach ((int id, string name) in names)
        {
            byte[] bytes = Encoding.BigEndianUnicode.GetBytes(name);
            table.Word(3);
            table.Word(1);
            table.Word(0x0409);
            table.Word(id);
            table.Word(bytes.Length);
            table.Word(text.Length);
            text.Bytes(bytes);
        }

        table.Bytes(text.ToArray());
        return table.ToArray();
    }

    private static byte[] Assemble((string Tag, byte[] Data)[] tables)
    {
        int search = (int)BitOperations.RoundUpToPowerOf2((uint)tables.Length + 1) / 2;
        TableData file = new();
        file.Long(0x0001_0000);
        file.Word(tables.Length);
        file.Word(16 * search);
        file.Word(BitOperations.Log2((uint)search));
        file.Word(16 * (tables.Length - search));
        int offset = 12 + (16 * tables.Length);
        int head = 0;
        foreach ((string tag, byte[] data) in tables)
        {
            if (tag == "head") { head = offset; }
            file.Bytes(Encoding.ASCII.GetBytes(tag));
            file.Long(Sum(data));
            file.Long((uint)offset);
            file.Long((uint)data.Length);
            offset += (data.Length + 3) & ~3;
        }

        foreach ((_, byte[] data) in tables)
        {
            file.Bytes(data);
            while (file.Length % 4 != 0)
            {
                file.Byte(0);
            }
        }

        byte[] bytes = file.ToArray();
        BinaryPrimitives.WriteUInt32BigEndian(bytes.AsSpan(head + 8), unchecked(0xB1B0_AFBA - Sum(bytes)));
        return bytes;
    }

    private static uint Sum(ReadOnlySpan<byte> data)
    {
        uint sum = 0;
        for (int index = 0; index < data.Length; index++)
        {
            sum = unchecked(sum + ((uint)data[index] << (24 - (8 * (index & 3)))));
        }

        return sum;
    }
}
