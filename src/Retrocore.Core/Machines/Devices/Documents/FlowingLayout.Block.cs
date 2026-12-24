// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Machines.Devices.Documents;

internal sealed partial class FlowingLayout
{
    /// <summary>
    ///  Lines with no more space between them than usual, or a picture.
    /// </summary>
    private sealed class Block
    {
        // How many fields after a line's first start in a column, and how many end in one.
        private readonly Dictionary<int, int> _starts = [];
        private readonly Dictionary<int, int> _ends = [];

        // Where lines that start in a column end, or -1 if not all of them end in one.
        private readonly Dictionary<int, int> _lines = [];

        /// <summary>
        ///  Gets the lines.
        /// </summary>
        public List<PrintedLine> Lines { get; } = [];

        /// <summary>
        ///  Gets the lines by the paragraphs that they are.
        /// </summary>
        public List<Paragraph> Paragraphs { get; } = [];

        /// <summary>
        ///  Gets the picture, if it is one.
        /// </summary>
        public PrintedPicture? Picture { get; init; }

        /// <summary>
        ///  Gets the pictures that the lines are printed on.
        /// </summary>
        public List<PrintedPicture> Behind { get; } = [];

        /// <summary>
        ///  Gets the rows above it that are blank.
        /// </summary>
        public int SpaceBefore { get; init; }

        /// <summary>
        ///  Gets whether it starts a page that the one before didn't run over to.
        /// </summary>
        public bool StartsPage { get; init; }

        /// <summary>
        ///  Gets whether the lines stay where they are, since they are on a picture.
        /// </summary>
        public bool IsPlaced { get; init; }

        /// <summary>
        ///  Gets whether it is a program's listing, whose blanks count.
        /// </summary>
        public bool IsListing { get; private set; }

        /// <summary>
        ///  Gets whether a column of the block's fields lines up at its right side and not its left.
        /// </summary>
        /// <param name="start">Where one of them starts.</param>
        /// <param name="end">Where it ends.</param>
        /// <returns>Whether it does.</returns>
        public bool IsRightColumn(int start, int end) =>
            _ends.GetValueOrDefault(end) > _starts.GetValueOrDefault(start);

        /// <summary>
        ///  Gets whether another line starts where one does and ends elsewhere.
        /// </summary>
        /// <param name="line">The line.</param>
        /// <returns>Whether there is one.</returns>
        public bool HasNeighbor(PrintedLine line) => _lines[line.Start] == -1;

        /// <summary>
        ///  Finds the paragraphs.
        /// </summary>
        public void ReadParagraphs()
        {
            if (Picture is not null)
            {
                return;
            }

            foreach (List<PrintedText> field in Lines.SelectMany(line => line.Fields.Skip(1)))
            {
                int fieldEnd = field[^1].Column + field[^1].Width;
                _starts[field[0].Column] = _starts.GetValueOrDefault(field[0].Column) + 1;
                _ends[fieldEnd] = _ends.GetValueOrDefault(fieldEnd) + 1;
            }

            foreach (PrintedLine line in Lines)
            {
                if (!_lines.TryAdd(line.Start, line.End) && _lines[line.Start] != line.End) { _lines[line.Start] = -1; }
            }

            IsListing = HasLineNumbers();
            bool keepsLines = IsPlaced || IsListing || IsCentered();
            int end = Lines.Max(line => line.End);
            bool isJustified = IsFilled(end);
            if (!isJustified)
            {
                end = Lines.Where(line => line.Fields.Count == 1).Select(line => line.End).DefaultIfEmpty(0).Max();
            }

            for (int index = 0; index < Lines.Count;)
            {
                List<PrintedLine> lines = [Lines[index++]];
                while (!keepsLines && index < Lines.Count && GoesOn(lines, Lines[index], end, isJustified))
                {
                    lines.Add(Lines[index++]);
                }

                Paragraphs.Add(new(lines, lines[^1].Start, end, isJustified));
            }
        }

        private bool GoesOn(List<PrintedLine> lines, PrintedLine next, int end, bool isJustified)
        {
            PrintedLine last = lines[^1];
            int width = last.CharacterWidth;
            int fewest = Lines.Count == 2 ? FewestCharactersOfTwo : FewestCharacters;
            if (end - next.Start < fewest * width
                || next.CharacterWidth != width
                || HasLeader(last)
                || HasLeader(next)
                || (!isJustified && (last.Fields.Count > 1 || next.Fields.Count > 1)))
            {
                return false;
            }

            // The first line can start elsewhere than the others, a tab's place away.
            int indent = Math.Abs(next.Start - last.Start);
            if (indent > (lines.Count == 1 ? 10 * width : width / 3))
            {
                return false;
            }

            int word = 0;
            while (word < next.Characters.Count
                && (word == 0 || 2 * Gap(next.Characters[word - 1], next.Characters[word]) < width))
            {
                word++;
            }

            int wordEnd = next.Characters[word - 1].Column + next.Characters[word - 1].Width;
            return last.End + width + (wordEnd - next.Start) > end + (width / 2);
        }

        // A row of dots, or a line drawn with a character.
        private static bool HasLeader(PrintedLine line)
        {
            int count = 0;
            Rune last = default;
            foreach (PrintedText text in line.Characters)
            {
                count = text.Character == last && !Rune.IsLetterOrDigit(last) ? count + 1 : 1;
                if (count == 4) { return true; }
                last = text.Character;
            }

            return false;
        }

        // Lines of several lengths, with the same middle.
        private bool IsCentered() => Lines.Count > 1
            && Lines.Any(line => line.Start != Lines[0].Start)
            && Lines.All(line => Math.Abs(line.Start + line.End - Lines[0].Start - Lines[0].End) <= line.CharacterWidth);

        // Lines that end in the same column, some of them with more blanks between words than one.
        private bool IsFilled(int end)
        {
            int filled = Lines.Count(line => line.End == end);
            return filled >= 2
                && 10 * filled >= 6 * (Lines.Count - 1)
                && Lines.Any(line => line.End == end && WideGaps(line) >= 2)
                && Lines.All(line => LargestGap(line) <= 4 * line.CharacterWidth);
        }

        private static int WideGaps(PrintedLine line) =>
            Gaps(line).Count(gap => 2 * gap > 3 * line.CharacterWidth);

        private static int LargestGap(PrintedLine line) => Gaps(line).DefaultIfEmpty(0).Max();

        private static IEnumerable<int> Gaps(PrintedLine line)
        {
            for (int index = 1; index < line.Characters.Count; index++)
            {
                yield return Gap(line.Characters[index - 1], line.Characters[index]);
            }
        }

        private static int Gap(PrintedText last, PrintedText next) => next.Column - last.Column - last.Width;

        private bool HasLineNumbers()
        {
            int count = 0;
            long number = -1;
            foreach (PrintedLine line in Lines)
            {
                long next = 0;
                int digits = 0;
                while (digits < Math.Min(6, line.Characters.Count) && line.Characters[digits].Character.Value is >= '0' and <= '9')
                {
                    next = (next * 10) + line.Characters[digits++].Character.Value - '0';
                }

                // What isn't a numbered line is the rest of a long one.
                if (digits != 0 && digits < line.Characters.Count && line.Characters[digits].Character.Value is not ('.' or ')' or ','))
                {
                    if (next <= number) { return false; }
                    number = next;
                    count++;
                }
            }

            return count >= 2 && 2 * count >= Lines.Count;
        }
    }
}
