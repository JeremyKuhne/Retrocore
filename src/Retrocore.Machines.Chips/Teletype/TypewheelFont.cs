// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Chips.Teletype;

/// <summary>
///  The Model 33's type, drawn from the outlines of a TrueType font as the ink each pixel of a character's cell takes.
/// </summary>
/// <remarks>
///  <para>
///   The font is TTY33MA-Book, Michael Barnes's drawing of the MA typewheel's characters (see THIRD-PARTY-NOTICES.txt). It is
///   the project's file, unchanged, and has an up arrow at $5E and a left arrow at $5F, as the typewheel does.
///  </para>
///  <para>
///   The file's layout is that of Apple's TrueType Reference Manual: <c>cmap</c> format 4 finds a character's outline through
///   <c>loca</c>, and <c>glyf</c> has its quadratic curves. None of the characters is made of others.
///  </para>
/// </remarks>
internal sealed class TypewheelFont
{
    // The samples in a pixel each way.
    private const int Samples = 8;

    // The lines a curve is drawn as.
    private const int CurveSteps = 6;

    private readonly byte[] _file;
    private readonly int _unitsPerEm;
    private readonly bool _longOffsets;
    private readonly int _characters;
    private readonly int _locations;
    private readonly int _outlines;

    private TypewheelFont(byte[] file)
    {
        _file = file;
        int head = Table("head"u8);
        _unitsPerEm = U16(head + 18);
        _longOffsets = U16(head + 50) != 0;
        _locations = Table("loca"u8);
        _outlines = Table("glyf"u8);
        _characters = Characters(Table("cmap"u8));
    }

    /// <summary>
    ///  Gets the font in the assembly.
    /// </summary>
    internal static TypewheelFont Instance { get; } = Load();

    /// <summary>
    ///  Draws a character.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <param name="width">The cell's width in pixels, which is a tenth of an inch.</param>
    /// <param name="height">The cell's height in pixels.</param>
    /// <param name="baseline">The pixels from the cell's top to the line the capitals stand on.</param>
    /// <returns>The ink in each pixel of the cell, from 0 to 255, by rows.</returns>
    internal byte[] Draw(char character, int width, int height, int baseline)
    {
        // The characters are 610 units wide, a tenth of an inch of the typewheel's line.
        const double Advance = 610;
        double scale = width / Advance;
        List<(double X0, double Y0, double X1, double Y1)> edges = [];
        foreach (List<(double X, double Y)> contour in Contours(character))
        {
            for (int at = 0; at < contour.Count; at++)
            {
                (double x0, double y0) = contour[at];
                (double x1, double y1) = contour[(at + 1) % contour.Count];
                if (y0 != y1) { edges.Add((x0 * scale, baseline - (y0 * scale), x1 * scale, baseline - (y1 * scale))); }
            }
        }

        int[] counts = new int[width * height];
        List<(double X, int Winding)> crossings = [];
        for (int sample = 0; sample < height * Samples; sample++)
        {
            double y = (sample + 0.5) / Samples;
            crossings.Clear();
            foreach ((double x0, double y0, double x1, double y1) in edges)
            {
                if ((y0 <= y) == (y1 <= y)) { continue; }
                crossings.Add((x0 + ((y - y0) * (x1 - x0) / (y1 - y0)), y1 > y0 ? 1 : -1));
            }

            crossings.Sort(static (left, right) => left.X.CompareTo(right.X));
            int winding = 0;
            for (int at = 0; at + 1 < crossings.Count; at++)
            {
                winding += crossings[at].Winding;
                if (winding == 0) { continue; }
                int from = Math.Max(0, (int)Math.Ceiling((crossings[at].X * Samples) - 0.5));
                int to = Math.Min(width * Samples, (int)Math.Ceiling((crossings[at + 1].X * Samples) - 0.5));
                for (int x = from; x < to; x++)
                {
                    counts[(sample / Samples * width) + (x / Samples)]++;
                }
            }
        }

        return [.. counts.Select(static count => (byte)(count * 255 / (Samples * Samples)))];
    }

    private static TypewheelFont Load()
    {
        using Stream? stream = typeof(TypewheelFont).Assembly.GetManifestResourceStream("Retrocore.Machines.Chips.TTY33MA-Book.ttf");
        if (stream is null) { throw new InvalidOperationException("The Teletype's font is missing."); }
        byte[] file = new byte[stream.Length];
        stream.ReadExactly(file);
        return new(file);
    }

    private int U16(int at) => BinaryPrimitives.ReadUInt16BigEndian(_file.AsSpan(at));

    private int S16(int at) => BinaryPrimitives.ReadInt16BigEndian(_file.AsSpan(at));

    private int U32(int at) => checked((int)BinaryPrimitives.ReadUInt32BigEndian(_file.AsSpan(at)));

    private int Table(ReadOnlySpan<byte> name)
    {
        int tables = U16(4);
        for (int table = 0; table < tables; table++)
        {
            int at = 12 + (table * 16);
            if (_file.AsSpan(at, 4).SequenceEqual(name)) { return U32(at + 8); }
        }

        throw new InvalidDataException("The font has no table it needs.");
    }

    // The Unicode characters' format 4 table.
    private int Characters(int table)
    {
        int count = U16(table + 2);
        for (int index = 0; index < count; index++)
        {
            int at = table + U32(table + 4 + (index * 8) + 4);
            if (U16(table + 4 + (index * 8)) is 0 or 3 && U16(at) == 4) { return at; }
        }

        throw new InvalidDataException("The font has no table of Unicode characters.");
    }

    private int Glyph(char character)
    {
        int doubled = U16(_characters + 6);
        int ends = _characters + 14;
        int starts = ends + doubled + 2;
        int deltas = starts + doubled;
        int ranges = deltas + doubled;
        for (int segment = 0; segment < doubled; segment += 2)
        {
            if (character > U16(ends + segment)) { continue; }
            int start = U16(starts + segment);
            if (character < start) { return 0; }
            int range = U16(ranges + segment);
            int glyph = range == 0 ? character : U16(ranges + segment + range + ((character - start) * 2));
            return glyph == 0 ? 0 : (glyph + U16(deltas + segment)) & 0xFFFF;
        }

        return 0;
    }

    // A character's closed outlines, with its curves as short lines, in the font's units.
    private List<List<(double X, double Y)>> Contours(char character)
    {
        int glyph = Glyph(character);
        int from = _longOffsets ? U32(_locations + (glyph * 4)) : U16(_locations + (glyph * 2)) * 2;
        int next = _longOffsets ? U32(_locations + (glyph * 4) + 4) : U16(_locations + (glyph * 2) + 2) * 2;
        if (from == next) { return []; }
        int at = _outlines + from;
        int contours = S16(at);
        if (contours < 0) { throw new InvalidDataException("The font's character is made of others."); }
        int ends = at + 10;
        int points = U16(ends + ((contours - 1) * 2)) + 1;
        int flagsAt = ends + (contours * 2);
        flagsAt += 2 + U16(flagsAt);
        byte[] flags = new byte[points];
        for (int point = 0; point < points;)
        {
            byte flag = _file[flagsAt++];
            int repeat = (flag & 8) != 0 ? _file[flagsAt++] : 0;
            for (; repeat >= 0; repeat--)
            {
                flags[point++] = flag;
            }
        }

        int[] across = Coordinates(flags, ref flagsAt, 2, 16);
        int[] up = Coordinates(flags, ref flagsAt, 4, 32);
        List<List<(double X, double Y)>> outlines = [];
        int first = 0;
        for (int contour = 0; contour < contours; contour++)
        {
            int last = U16(ends + (contour * 2));
            outlines.Add(Outline(flags, across, up, first, last - first + 1));
            first = last + 1;
        }

        return outlines;
    }

    private int[] Coordinates(byte[] flags, ref int at, int shortFlag, int sameFlag)
    {
        int[] values = new int[flags.Length];
        int value = 0;
        for (int point = 0; point < flags.Length; point++)
        {
            bool same = (flags[point] & sameFlag) != 0;
            if ((flags[point] & shortFlag) != 0)
            {
                value += same ? _file[at] : -_file[at];
                at++;
            }
            else if (!same)
            {
                value += S16(at);
                at += 2;
            }

            values[point] = value;
        }

        return values;
    }

    // Two control points in a row have a point of the line halfway between them.
    private static List<(double X, double Y)> Outline(byte[] flags, int[] across, int[] up, int first, int count)
    {
        List<(double X, double Y)> line = [];
        (double X, double Y) At(int index) => (across[first + (index % count)], up[first + (index % count)]);
        bool On(int index) => (flags[first + (index % count)] & 1) != 0;
        static (double X, double Y) Middle((double X, double Y) a, (double X, double Y) b) => ((a.X + b.X) / 2, (a.Y + b.Y) / 2);

        for (int point = 0; point < count; point++)
        {
            if (On(point))
            {
                line.Add(At(point));
                continue;
            }

            (double X, double Y) control = At(point);
            (double X, double Y) start = On(point + count - 1) ? At(point + count - 1) : Middle(At(point + count - 1), control);
            (double X, double Y) end = On(point + 1) ? At(point + 1) : Middle(control, At(point + 1));
            for (int step = 0; step < CurveSteps; step++)
            {
                double t = (double)step / CurveSteps;
                double s = 1 - t;
                line.Add((
                    (s * s * start.X) + (2 * s * t * control.X) + (t * t * end.X),
                    (s * s * start.Y) + (2 * s * t * control.Y) + (t * t * end.Y)));
            }

            if (!On(point + 1)) { line.Add(end); }
        }

        return line;
    }
}
