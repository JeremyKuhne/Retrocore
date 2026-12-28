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
///   are small. At 12 points a character is a tenth of an inch wide, but in a proportional font, and the dots have the
///   size that an Epson's have on paper, whichever printer's font it is.
///  </para>
/// </remarks>
internal static partial class TrueTypeFont
{
    /// <summary>
    ///  The major part of the fonts' version. Raise the version when a font changes, so that a system that has an
    ///  older one installed can tell, and the fonts can be released again.
    /// </summary>
    internal const int MajorVersion = 1;

    /// <summary>
    ///  The minor part of the fonts' version, a single digit.
    /// </summary>
    internal const int MinorVersion = 0;

    /// <summary>
    ///  How many units an em has. A 12-point em is 1/6 inch, so that an inch is 12,960 units, half a dot 108 and 1/72
    ///  inch 180.
    /// </summary>
    internal const int UnitsPerEm = 2160;

    /// <summary>
    ///  How far lines reach above the baseline, in units.
    /// </summary>
    internal const int Ascent = 1620;

    /// <summary>
    ///  How far lines reach below the baseline, in units.
    /// </summary>
    internal const int Descent = UnitsPerEm - Ascent;

    private const int UnitsPerInch = 6 * UnitsPerEm;
    private const int HalfDot = UnitsPerInch / 120;
    private const int Advance = UnitsPerInch / 10;

    // The seventh pin's dot stands on the baseline.
    private const int BaselinePin = 6;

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
        int radius = Radius(font);
        PrinterGlyph[] characters = PrintedAccents.Add(isItalic ? font.Italic : font.Upright);
        TableData glyphs = new();
        TableData locations = new();
        TableData metrics = new();
        List<int> lefts = [];
        int right = 0;
        int mostDots = 1;
        int widthUnit = UnitsPerInch / font.WidthsPerInch;
        locations.Long(0);
        int leastRight = Advance;
        Close(left: 0, Advance);
        AddDot(glyphs, radius);
        Close(-radius, Advance);
        foreach (PrinterGlyph character in characters)
        {
            List<(int X, int Y)> dots = Dots(character.Columns, font, isBold);
            if (dots.Count != 0)
            {
                int end = dots.Max(dot => dot.X) + radius;
                right = Math.Max(right, end);
                leastRight = Math.Min(leastRight, (character.Width * widthUnit) - end);
                mostDots = Math.Max(mostDots, dots.Count);
                AddCharacter(glyphs, dots, radius);
            }

            Close(dots.Count == 0 ? 0 : dots.Min(dot => dot.X) - radius, character.Width * widthUnit);
        }

        (string Tag, byte[] Data)[] tables =
        [
            ("OS/2", Os2(font, characters, isBold, isItalic)),
            ("cmap", CharacterMap(characters)),
            ("glyf", glyphs.ToArray()),
            ("head", Head(right, font, isBold, isItalic)),
            ("hhea", HorizontalHeader(lefts, characters.Max(character => character.Width) * widthUnit, right, leastRight, characters.Length)),
            ("hmtx", metrics.ToArray()),
            ("loca", locations.ToArray()),
            ("maxp", MaximumProfile(characters.Length, mostDots)),
            ("name", Names(font, isBold, isItalic)),
            ("post", Post(font, isItalic))
        ];

        return Assemble(tables);

        void Close(int left, int width)
        {
            while (glyphs.Length % 4 != 0)
            {
                glyphs.Byte(0);
            }

            locations.Long((uint)glyphs.Length);
            metrics.Word(width);
            metrics.Word(left);
            lefts.Add(left);
        }
    }

    // The middles of a character's dots, each once.
    private static List<(int X, int Y)> Dots(IReadOnlyList<uint> columns, PrinterFont font, bool isBold)
    {
        int radius = Radius(font);
        HashSet<(int X, int Y)> dots = [];
        for (int column = 0; column < columns.Count; column++)
        {
            for (uint pins = columns[column]; pins != 0; pins &= pins - 1)
            {
                int pin = BitOperations.TrailingZeroCount(pins);
                int x = radius + (column * UnitsPerInch / font.ColumnsPerInch);
                int y = radius + (font.IsFine
                    ? Pins(font, BaselinePin - (pin / 2)) - (pin % 2 * UnitsPerInch / font.StepsPerInch)
                    : Pins(font, BaselinePin - pin));

                dots.Add((x, y));
                if (isBold) { dots.Add((x + HalfDot, y)); }
            }
        }

        return [.. dots.OrderBy(dot => dot.X).ThenBy(dot => dot.Y)];
    }

    // How far apart pins are, the first and the last of so many spaces.
    private static int Pins(PrinterFont font, int count) => count * UnitsPerInch / font.PinsPerInch;

    private static int Radius(PrinterFont font) => (int)Math.Round(font.DotMillimeters / 25.4 * UnitsPerInch / 2);

    // A circle about the origin: points on it every 45 degrees and, between them, the corners of the octagon around it.
    private static void AddDot(TableData glyphs, int radius)
    {
        const int Points = 16;
        glyphs.Word(1);
        glyphs.Word(-radius);
        glyphs.Word(-radius);
        glyphs.Word(radius);
        glyphs.Word(radius);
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
            double distance = isOnCurve ? radius : radius / Math.Cos(Math.PI / 8);
            xs.Add((int)Math.Round(distance * Math.Cos(angle)));
            ys.Add((int)Math.Round(distance * Math.Sin(angle)));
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

    private static void AddCharacter(TableData glyphs, List<(int X, int Y)> dots, int radius)
    {
        glyphs.Word(-1);
        glyphs.Word(dots.Min(dot => dot.X) - radius);
        glyphs.Word(dots.Min(dot => dot.Y) - radius);
        glyphs.Word(dots.Max(dot => dot.X) + radius);
        glyphs.Word(dots.Max(dot => dot.Y) + radius);
        for (int index = 0; index < dots.Count; index++)
        {
            int more = index == dots.Count - 1 ? 0 : MoreComponents;
            glyphs.Word(ArgumentsAreWords | ArgumentsAreOffsets | more);
            glyphs.Word(DotGlyph);
            glyphs.Word(dots[index].X);
            glyphs.Word(dots[index].Y);
        }
    }

    private static byte[] Head(int right, PrinterFont font, bool isBold, bool isItalic)
    {
        TableData table = new();
        table.Long(0x0001_0000);

        // The version, with 16 bits of fraction.
        table.Long((uint)((MajorVersion << 16) + (MinorVersion * 0x1_0000 / 10)));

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
        table.Word(-Radius(font));

        // No dot is below the underline's row, in the second pass if there is one.
        table.Word(Pins(font, BaselinePin - font.UnderlineRow) - (font.IsFine ? UnitsPerInch / font.StepsPerInch : 0));
        table.Word(right);
        table.Word(Pins(font, BaselinePin) + (2 * Radius(font)));
        table.Word((isBold ? 1 : 0) | (isItalic ? 2 : 0));
        table.Word(6);
        table.Word(2);
        table.Word(1);
        table.Word(0);
        return table.ToArray();
    }

    private static byte[] HorizontalHeader(List<int> lefts, int widest, int right, int leastRight, int characters)
    {
        TableData table = new();
        table.Long(0x0001_0000);
        table.Word(Ascent);
        table.Word(-Descent);
        table.Word(0);
        table.Word(Math.Max(Advance, widest));
        table.Word(lefts.Min());
        table.Word(leastRight);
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

    private static byte[] Os2(PrinterFont font, PrinterGlyph[] characters, bool isBold, bool isItalic)
    {
        TableData table = new();
        table.Word(4);
        table.Word((int)characters.Average(character => character.Width * UnitsPerInch / font.WidthsPerInch));
        table.Word(isBold ? 700 : 400);
        table.Word(5);

        // It can be embedded and installed. Then small characters' and the strikeout's sizes and places.
        table.Word(0);
        ReadOnlySpan<int> sizes = [1296, 1404, 0, 302, 1296, 1404, 0, 972, 2 * Radius(font), 540];
        foreach (int size in sizes)
        {
            table.Word(size);
        }

        // The class, and in the family whether all the characters are as wide.
        table.Word(0);
        table.Bytes([2, 0, 5, font.IsProportional ? (byte)3 : (byte)9, 0, 0, 0, 0, 0, 0]);

        // Which blocks of Unicode the characters are from.
        foreach (uint bits in UnicodeRanges(characters))
        {
            table.Long(bits);
        }

        table.Bytes("RTRO"u8);
        table.Word((isItalic ? 1 : 0) | (isBold ? 0x20 : 0) | (isItalic || isBold ? 0 : 0x40));
        table.Word(characters[0].Character.Value);
        table.Word(Math.Min(characters[^1].Character.Value, 0xFFFF));
        table.Word(Ascent);
        table.Word(-Descent);
        table.Word(0);
        table.Word(Ascent);
        table.Word(Descent);
        table.Long(1);
        table.Long(0);
        table.Word(Pins(font, 4));
        table.Word(Pins(font, 6));
        table.Word(0);
        table.Word(' ');
        table.Word(1);
        return table.ToArray();
    }

    private static byte[] Post(PrinterFont font, bool isItalic)
    {
        TableData table = new();
        table.Long(0x0003_0000);
        table.Long(isItalic ? unchecked((uint)(-10 << 16)) : 0);

        table.Word(Pins(font, BaselinePin - font.UnderlineRow) + (2 * Radius(font)));
        table.Word(2 * Radius(font));
        table.Long(font.IsProportional ? 0u : 1);
        for (int index = 0; index < 4; index++)
        {
            table.Long(0);
        }

        return table.ToArray();
    }

    // The bits that the OS/2 table's ulUnicodeRange fields have for blocks of Unicode.
    private static uint[] UnicodeRanges(PrinterGlyph[] characters)
    {
        uint[] ranges = new uint[4];
        foreach (PrinterGlyph character in characters)
        {
            int bit = character.Character.Value switch
            {
                < '\u0080' => 0,
                < '\u0100' => 1,
                < '\u0180' => 2,
                < '\u0250' => 3,
                >= '\u0370' and < '\u0400' => 7,
                >= '\u2000' and < '\u2070' => 31,
                >= '\u2070' and < '\u20A0' => 32,
                >= '\u20A0' and < '\u20D0' => 33,
                >= '\u2100' and < '\u2150' => 35,
                >= '\u2190' and < '\u2200' => 37,
                >= '\u2200' and < '\u2300' => 38,
                >= '\u2300' and < '\u2400' => 39,
                >= '\u2500' and < '\u2580' => 43,
                >= '\u2580' and < '\u25A0' => 44,
                >= '\u25A0' and < '\u2600' => 45,
                >= '\u2600' and < '\u2700' => 46,
                >= '\u2700' and < '\u27C0' => 47,
                >= '\uE000' and < '\uF900' => 60,
                > '\uFFFF' => 57,
                _ => -1
            };

            if (bit >= 0) { ranges[bit / 32] |= 1u << (bit % 32); }
        }

        return ranges;
    }

    // Format 4 for the characters of two bytes and, for a font with others too, format 12 for all of them.
    private static byte[] CharacterMap(PrinterGlyph[] characters)
    {
        List<(int First, int Last, int Glyph)> groups = [];
        for (int index = 0; index < characters.Length; index++)
        {
            int code = characters[index].Character.Value;
            if (groups is [.., (int first, int last, int glyph)] && last == code - 1)
            {
                groups[^1] = (first, code, glyph);
            }
            else
            {
                groups.Add((code, code, FirstCharacter + index));
            }
        }

        byte[] segments = Segments([.. groups.Where(group => group.Last <= 0xFFFF), (0xFFFF, 0xFFFF, 0)]);
        bool hasOthers = groups[^1].Last > 0xFFFF;
        int offset = hasOthers ? 20 : 12;
        TableData table = new();
        table.Word(0);
        table.Word(hasOthers ? 2 : 1);
        table.Word(3);
        table.Word(1);
        table.Long((uint)offset);
        if (hasOthers)
        {
            table.Word(3);
            table.Word(10);
            table.Long((uint)(offset + segments.Length));
        }

        table.Bytes(segments);
        if (hasOthers)
        {
            table.Word(12);
            table.Word(0);
            table.Long((uint)(16 + (12 * groups.Count)));
            table.Long(0);
            table.Long((uint)groups.Count);
            foreach ((int first, int last, int glyph) in groups)
            {
                table.Long((uint)first);
                table.Long((uint)last);
                table.Long((uint)glyph);
            }
        }

        return table.ToArray();
    }

    // Format 4: segments of codes that follow each other, and one for the end.
    private static byte[] Segments((int First, int Last, int Glyph)[] segments)
    {
        int count = segments.Length;
        int search = (int)BitOperations.RoundUpToPowerOf2((uint)count + 1) / 2;
        TableData table = new();
        table.Word(4);
        table.Word(16 + (8 * count));
        table.Word(0);
        table.Word(2 * count);
        table.Word(2 * search);
        table.Word(BitOperations.Log2((uint)search));
        table.Word(2 * (count - search));
        foreach ((_, int last, _) in segments) { table.Word(last); }
        table.Word(0);
        foreach ((int first, _, _) in segments) { table.Word(first); }
        foreach ((int first, _, int glyph) in segments)
        {
            table.Word(first == 0xFFFF ? 1 : glyph - first);
        }

        for (int index = 0; index < count; index++) { table.Word(0); }
        return table.ToArray();
    }

    /// <summary>
    ///  Gets a font's PostScript name, which no other font has.
    /// </summary>
    /// <param name="family">The name of the font's family.</param>
    /// <param name="isBold">Whether it is the bold one.</param>
    /// <param name="isItalic">Whether it is the slanted one.</param>
    /// <returns>The name.</returns>
    internal static string PostScriptName(string family, bool isBold, bool isItalic) =>
        $"{family}-{Style(isBold, isItalic)}".Replace(" ", "", StringComparison.Ordinal);

    private static string Style(bool isBold, bool isItalic) => (isBold, isItalic) switch
    {
        (true, true) => "Bold Italic",
        (true, false) => "Bold",
        (false, true) => "Italic",
        _ => "Regular"
    };

    private static byte[] Names(PrinterFont font, bool isBold, bool isItalic)
    {
        string family = font.Family;
        string style = Style(isBold, isItalic);
        string full = style == "Regular" ? family : $"{family} {style}";
        (int Id, string Text)[] names =
        [
            (0, "Copyright (c) 2025 Jeremy W Kuhne"),
            (1, family),
            (2, style),
            (3, $"Retrocore: {full}"),
            (4, full),
            (5, $"Version {MajorVersion}.{MinorVersion}"),
            (6, PostScriptName(family, isBold, isItalic)),
            (10, $"{font.Description} {font.Source}"),
            (13, "Licensed under the MIT License.")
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
