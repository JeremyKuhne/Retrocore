// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using static System.Buffers.Binary.BinaryPrimitives;

namespace Retrocore.Tests;

/// <summary>
///  Reads the dots of a TrueType font's characters from its file, by the tables that a program draws text with.
/// </summary>
/// <param name="file">The font's file.</param>
internal sealed class TrueTypeGlyphs(byte[] file)
{
    private const int GlyphsAreWords = 0x0001;
    private const int OffsetsAreWords = 0x0002;
    private const int HasMore = 0x0020;

    /// <summary>
    ///  Gets what a character prints.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <param name="features">The tags of the features that are on, in the order that the font does them in.</param>
    /// <returns>The width, and the place of each dot in the font's units, up from the baseline.</returns>
    public (int Width, List<(int X, int Y)> Dots) Read(char character, params ReadOnlySpan<string> features) =>
        Read(new Rune(character), features);

    /// <inheritdoc cref="Read(char, ReadOnlySpan{string})"/>
    public (int Width, List<(int X, int Y)> Dots) Read(Rune character, params ReadOnlySpan<string> features)
    {
        int glyph = Glyph(character);
        glyph.Should().BePositive($"the font has {character}");
        foreach (string feature in features) { glyph = Substitute(glyph, feature); }

        List<(int X, int Y)> dots = [];
        Add(glyph, 0, 0, dots);
        return (Word(Table("hmtx") + (4 * glyph)), dots);
    }

    /// <summary>
    ///  Gets a name that the font has for Windows, in English.
    /// </summary>
    /// <param name="number">The name's number.</param>
    /// <returns>The name, or null.</returns>
    public string? Name(int number)
    {
        int table = Table("name");
        for (int record = table + 6; record < table + 6 + (12 * Word(table + 2)); record += 12)
        {
            if (Word(record) == 3 && Word(record + 6) == number)
            {
                return Encoding.BigEndianUnicode.GetString(file, table + Word(table + 4) + Word(record + 10), Word(record + 8));
            }
        }

        return null;
    }

    /// <summary>
    ///  Gets the name of a stylistic set, as a program lists it.
    /// </summary>
    /// <param name="feature">The set's tag.</param>
    /// <returns>The name, or null.</returns>
    public string? SetName(string feature)
    {
        int table = Feature(feature);
        return Name(Word(table + Word(table) + 2));
    }

    // The glyph by the map's segments, format 4, where each has the number to add to its codes.
    private int Glyph(Rune character)
    {
        if (!character.IsBmp) { return OtherGlyph(character.Value); }
        int map = Table("cmap");
        map += (int)Long(map + 8);
        Word(map).Should().Be(4);
        int size = Word(map + 6);
        int ends = map + 14;
        int starts = ends + size + 2;
        for (int segment = 0; segment < size; segment += 2)
        {
            if (Word(ends + segment) >= character.Value)
            {
                Word(starts + (2 * size) + segment).Should().Be(0, "a segment only adds");
                return Word(starts + segment) <= character.Value ? (character.Value + Word(starts + size + segment)) & 0xFFFF : 0;
            }
        }

        return 0;
    }

    // One of a code past two bytes, by the second map's groups, format 12.
    private int OtherGlyph(int code)
    {
        int map = Table("cmap");
        Word(map + 2).Should().Be(2);
        map += (int)Long(map + 16);
        Word(map).Should().Be(12);
        for (int group = map + 16; group < map + 16 + (12 * (int)Long(map + 12)); group += 12)
        {
            int first = (int)Long(group);
            if (code >= first && code <= Long(group + 4)) { return (int)Long(group + 8) + code - first; }
        }

        return 0;
    }

    private int Substitute(int glyph, string tag)
    {
        int feature = Feature(tag);
        Word(feature + 2).Should().Be(1);
        int lookups = Table("GSUB");
        lookups += Word(lookups + 8);
        int lookup = lookups + Word(lookups + 2 + (2 * Word(feature + 4)));
        (Word(lookup), Word(lookup + 4)).Should().Be((1, 1), "one glyph for another, by one subtable");
        int single = lookup + Word(lookup + 6);
        int coverage = single + Word(single + 2);
        (Word(single), Word(coverage)).Should().Be((1, 2), "a number to add to ranges of glyphs");
        for (int range = coverage + 4; range < coverage + 4 + (6 * Word(coverage + 2)); range += 6)
        {
            if (glyph >= Word(range) && glyph <= Word(range + 2)) { return (glyph + Word(single + 4)) & 0xFFFF; }
        }

        return glyph;
    }

    private int Feature(string tag)
    {
        int features = Table("GSUB");
        features += Word(features + 6);
        for (int record = features + 2; record < features + 2 + (6 * Word(features)); record += 6)
        {
            if (Encoding.ASCII.GetString(file, record, 4) == tag) { return features + Word(record + 4); }
        }

        throw new InvalidOperationException($"The font has no {tag}.");
    }

    // The parts of a glyph made of others are the same dot at other places, or glyphs of dots themselves.
    private void Add(int glyph, int x, int y, List<(int X, int Y)> dots)
    {
        int locations = Table("loca");
        bool isLong = Word(Table("head") + 50) == 1;
        int start = isLong ? (int)Long(locations + (4 * glyph)) : 2 * Word(locations + (2 * glyph));
        int end = isLong ? (int)Long(locations + (4 * glyph) + 4) : 2 * Word(locations + (2 * glyph) + 2);
        if (start == end) { return; }

        int place = Table("glyf") + start;
        if (Signed(place) >= 0)
        {
            Signed(place).Should().Be(1, "a dot is one outline");
            dots.Add((x + ((Signed(place + 2) + Signed(place + 6)) / 2), y + ((Signed(place + 4) + Signed(place + 8)) / 2)));
            return;
        }

        place += 10;
        int flags;
        do
        {
            flags = Word(place);
            (flags & OffsetsAreWords).Should().NotBe(0);
            int part = Word(place + 2);
            bool hasWords = (flags & GlyphsAreWords) != 0;
            int partX = hasWords ? Signed(place + 4) : (sbyte)file[place + 4];
            int partY = hasWords ? Signed(place + 6) : (sbyte)file[place + 5];
            place += hasWords ? 8 : 6;
            Add(part, x + partX, y + partY, dots);
        }
        while ((flags & HasMore) != 0);
    }

    private int Table(string tag)
    {
        for (int record = 12; record < 12 + (16 * Word(4)); record += 16)
        {
            if (Encoding.ASCII.GetString(file, record, 4) == tag) { return (int)Long(record + 8); }
        }

        throw new InvalidOperationException($"The font has no {tag} table.");
    }

    private int Word(int place) => ReadUInt16BigEndian(file.AsSpan(place));

    private int Signed(int place) => ReadInt16BigEndian(file.AsSpan(place));

    private uint Long(int place) => ReadUInt32BigEndian(file.AsSpan(place));
}
