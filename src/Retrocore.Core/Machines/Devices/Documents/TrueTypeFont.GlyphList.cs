// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

internal static partial class TrueTypeFont
{
    /// <summary>
    ///  The glyphs of a font, in the order of their numbers.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The characters follow the glyph for those that the font doesn't have and the dot. Then, in a font with modes,
    ///   come the same characters in each mode, the underlines, and everything underlined, always in the same order. So
    ///   what a feature puts in a glyph's place is as far from it for all of them.
    ///  </para>
    /// </remarks>
    private sealed class GlyphList
    {
        private readonly PrinterFont _font;
        private readonly bool _isBold;
        private readonly int _radius;
        private readonly List<Shape> _all;

        /// <summary>
        ///  Creates the list, without characters.
        /// </summary>
        /// <param name="font">The font.</param>
        /// <param name="isBold">Whether each dot is struck again a little to the right.</param>
        public GlyphList(PrinterFont font, bool isBold)
        {
            _font = font;
            _isBold = isBold || font.IsEmphasized;
            _radius = Radius(font);
            _all = [new([], [], Advance, Depth: 0), new([(0, 0)], [], Advance, Depth: 0)];
        }

        /// <summary>
        ///  Gets the glyphs.
        /// </summary>
        public List<Shape> All => _all;

        /// <summary>
        ///  Gets where the right edge of the character that reaches furthest is.
        /// </summary>
        public int Right => Characters.Select(shape => shape.Right(_radius)).Append(0).Max();

        /// <summary>
        ///  Gets the least space that a character has right of its dots.
        /// </summary>
        public int LeastRight =>
            Characters.Select(shape => shape.Width - shape.Right(_radius)).Append(Advance).Min();

        private IEnumerable<Shape> Characters => _all.Skip(FirstCharacter).Where(shape => shape.Dots.Count != 0);

        /// <summary>
        ///  Adds characters.
        /// </summary>
        /// <param name="characters">The characters.</param>
        /// <param name="mode">How they are printed.</param>
        public void Add(IReadOnlyList<PrinterGlyph> characters, PrinterFontMode mode)
        {
            foreach (PrinterGlyph character in characters)
            {
                _all.Add(Struck(Dots(character, _font, mode, IsStruckBold(mode)), Width(_font, character, mode)));
            }
        }

        /// <summary>
        ///  Adds the characters in the font's modes, and all of it underlined, as far as the font is to have them.
        /// </summary>
        /// <param name="characters">The characters, which are already there in the normal mode.</param>
        /// <param name="isItalic">Whether they are the slanted ones.</param>
        /// <param name="parts">What the font is to have.</param>
        /// <returns>What the font's features do: the modes' in their order, and then the underline's.</returns>
        public List<Substitution> AddModes(PrinterGlyph[] characters, bool isItalic, PrinterFontParts parts)
        {
            List<(PrinterFontMode Mode, int First, int Count)> added =
                [(PrinterFontMode.Normal, FirstCharacter, characters.Length)];

            List<Substitution> features = [];
            for (int index = 0; index < _font.Modes.Count; index++)
            {
                if (!parts.HasMode(index)) { continue; }
                PrinterFontMode chosen = _font.Modes[index];
                IReadOnlyList<PrinterGlyph> changed = isItalic ? chosen.Italic : chosen.Upright;
                if (changed.Count != 0)
                {
                    foreach (PrinterGlyph character in changed)
                    {
                        int usual = FirstCharacter + Array.FindIndex(characters, other => other.Character == character.Character);
                        features.Add(new(chosen.Set, usual, Count: 1, _all.Count));
                    }

                    added.Add((chosen, _all.Count, changed.Count));
                    Add(changed, chosen);
                    continue;
                }

                PrinterFontMode mode = _isBold ? chosen.WhenEmphasized ?? chosen : chosen;
                int place = added.FindIndex(other => other.Mode == mode);
                if (place < 0)
                {
                    place = added.Count;
                    added.Add((mode, _all.Count, characters.Length));

                    // What is struck twice is two of what is struck once, if that is there.
                    int once = mode.IsDoubleStrike && mode.SmallPin is null
                        ? added.FindIndex(other => IsOnceOf(other.Mode, mode))
                        : -1;

                    if (once < 0) { Add(characters, mode); }
                    else { AddDoubleStrike(added[once].First, characters.Length); }
                }

                features.Add(new(chosen.Set, FirstCharacter, characters.Length, added[place].First));
            }

            if (parts.HasUnderline && _font.HasUnderline) { features.Add(AddUnderlined(added)); }
            return features;
        }

        private bool IsStruckBold(PrinterFontMode mode) => _isBold && !mode.IsNeverEmphasized;

        // Whether all the characters are struck once in one mode as they are twice in the other.
        private static bool IsOnceOf(PrinterFontMode once, PrinterFontMode twice) =>
            !once.IsDoubleStrike
                && once.SmallPin is null
                && once.HalfDot == twice.HalfDot
                && once.IsWide == twice.IsWide
                && once.Upright.Count + once.Italic.Count == 0;

        private void AddDoubleStrike(int first, int count)
        {
            int step = PassStep(_font);
            for (int glyph = first; glyph < first + count; glyph++)
            {
                Shape once = _all[glyph];
                _all.Add(once.Dots.Count == 0
                    ? once
                    : new(
                        [.. once.Dots, .. once.Dots.Select(dot => (dot.X, dot.Y - step))],
                        [(glyph, 0, 0), (glyph, 0, -step)],
                        once.Width,
                        once.Depth + 1));
            }
        }

        // Each character and its underline are one glyph, so that a program that writes a PDF knows which character it
        // is: with the underline as a glyph of its own, Word's have a blank after each letter.
        private Substitution AddUnderlined(List<(PrinterFontMode Mode, int First, int Count)> added)
        {
            int count = _all.Count - FirstCharacter;
            Dictionary<(int, double, bool), int> underlines = [];
            List<int> own = [];
            foreach ((PrinterFontMode mode, int first, int length) in added)
            {
                for (int glyph = first; glyph < first + length; glyph++)
                {
                    (int, double, bool) kind = (_all[glyph].Width, mode.HalfDot, mode.IsDoubleStrike);
                    if (!underlines.TryGetValue(kind, out int underline))
                    {
                        underline = _all.Count;
                        underlines.Add(kind, underline);
                        _all.Add(Struck(Underline(_all[glyph].Width, mode), _all[glyph].Width));
                    }

                    own.Add(underline);
                }
            }

            int start = _all.Count;
            for (int index = 0; index < count; index++)
            {
                Shape character = _all[FirstCharacter + index];
                Shape underline = _all[own[index]];
                bool isBlank = character.Dots.Count == 0;
                _all.Add(new(
                    [.. character.Dots, .. underline.Dots],
                    isBlank ? [(own[index], 0, 0)] : [(FirstCharacter + index, 0, 0), (own[index], 0, 0)],
                    character.Width,
                    Math.Max(character.Depth, underline.Depth) + 1));
            }

            return new(Set: null, FirstCharacter, count, start);
        }

        private List<(int X, int Y)> Underline(int width, PrinterFontMode mode)
        {
            List<(int X, int Y)> dots = [];
            int y = _radius + Pins(_font, BaselinePin - _font.UnderlineRow);
            if (_font.IsUnderscored)
            {
                PrinterGlyph line = _font.Upright.First(glyph => glyph.Character.Value == '_');
                return Dots(line, _font, mode, IsStruckBold(mode));
            }

            int end = _radius + width;
            for (int x = _radius, dot = 1; x < end; x = _radius + Step(dot * _font.UnderlineStep, mode), dot++)
            {
                Strike(x);
                if (IsStruckBold(mode)) { Strike(x + Step(_font.BoldStep, mode)); }
            }

            return Sorted(dots);

            void Strike(int x)
            {
                dots.Add((x, y));
                if (mode.IsDoubleStrike) { dots.Add((x, y - PassStep(_font))); }
            }
        }

        private static Shape Struck(List<(int X, int Y)> dots, int width) =>
            new(dots, [.. dots.Select(dot => (DotGlyph, dot.X, dot.Y))], width, dots.Count == 0 ? 0 : 1);
    }
}
