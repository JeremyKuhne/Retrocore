// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Lays a document out to be edited: lines that a program wrapped are paragraphs again, and spaces that line columns
///  up are tabs.
/// </summary>
/// <remarks>
///  <para>
///   A printer isn't told what is a paragraph, so this is worked out from where the characters are. A line goes on in
///   the next one if the next one's first word wouldn't have fit on it, which is why a program would have wrapped it
///   there. A block of lines whose ends don't fit that, such as an address, a poem or a table, keeps its lines, and so
///   does a listing, whose lines start with numbers that go up.
///  </para>
///  <para>
///   Blank lines become space between paragraphs. A page break stays where a page ended early; the text of a page that
///   is full goes on.
///  </para>
/// </remarks>
internal sealed partial class FlowingLayout
{
    // The fewest characters that a line of a paragraph has space for, and the fewest if there are only two lines to
    // tell by.
    private const int FewestCharacters = 40;
    private const int FewestCharactersOfTwo = 50;

    private readonly PaperFormat _format;
    private readonly List<Block> _blocks = [];
    private readonly int _pitch;
    private readonly int _gap;
    private int _left;
    private int _right;
    private int _top;

    private FlowingLayout(PaperFormat format, IReadOnlyList<PrintedPage> pages)
    {
        _format = format;
        _pitch = PrintedLayout.LinePitch(pages);
        _gap = 2 * _pitch;
        ReadBlocks(pages);
    }

    /// <summary>
    ///  Lays pages out.
    /// </summary>
    /// <param name="format">The paper.</param>
    /// <param name="pages">The pages.</param>
    /// <returns>The document.</returns>
    internal static DocumentLayout Lay(PaperFormat format, IReadOnlyList<PrintedPage> pages)
    {
        FlowingLayout layout = new(format, [.. pages.Where(page => !page.IsBlank).DefaultIfEmpty(new(format, [], []))]);
        return layout.Lay();
    }

    private DocumentLayout Lay()
    {
        // The margins are those of the paragraphs, or the ends of the printer's line.
        Paragraph[] wrapped = [.. _blocks.SelectMany(block => block.Paragraphs).Where(paragraph => paragraph.Lines.Count > 1)];
        _left = wrapped.Length == 0 ? _format.LeftEdge : wrapped.Min(paragraph => paragraph.Body);
        _right = wrapped.Length == 0
            ? _format.Width - _format.LeftEdge
            : wrapped.CountBy(paragraph => paragraph.End).MaxBy(end => (end.Value, end.Key)).Key;

        List<DocumentParagraph> paragraphs = [];
        foreach (Block block in _blocks)
        {
            int first = paragraphs.Count;
            if (block.Picture is { } picture)
            {
                paragraphs.Add(new()
                {
                    Picture = picture,
                    Left = picture.Column,
                    First = picture.Column,
                    LineHeight = _pitch
                });
            }

            foreach (Paragraph paragraph in block.Paragraphs)
            {
                paragraphs.Add(paragraph.Lines.Count > 1 ? Flow(paragraph) : Keep(block, paragraph.Lines[0]));
            }

            paragraphs[first].StartsPage = block.StartsPage;
            paragraphs[first].SpaceBefore = block.SpaceBefore;
            foreach (PrintedPicture behind in block.Behind)
            {
                paragraphs[first].Behind.Add((behind, behind.Row - block.Lines[0].Row));
            }
        }

        if (paragraphs.Count == 0) { paragraphs.Add(new() { Left = _left, First = _left, LineHeight = _pitch }); }

        // Half an inch is left at the bottom, unless lines were printed there.
        int bottom = Math.Max(
            _format.Height - (_format.RowsPerInch / 2),
            _blocks.SelectMany(block => block.Lines).Select(line => line.Row + _pitch).DefaultIfEmpty(0).Max());

        return new(_format, _left, _right, _top, Math.Min(bottom, _format.Height), paragraphs);
    }

    // Divides the pages where there is more space between two lines than usual, and at pictures.
    private void ReadBlocks(IReadOnlyList<PrintedPage> pages)
    {
        bool wasFull = true;
        _top = pages.Min(page => Math.Max(
            0,
            Math.Min(
                page.Lines.Count == 0 ? int.MaxValue : page.Lines[0].Top(_format),
                page.Pictures.Count == 0 ? int.MaxValue : page.Pictures[0].Row)));

        if (_top >= _format.Height) { _top = _format.RowsPerInch / 2; }
        Block? block = null;
        foreach (PrintedPage page in pages)
        {
            int bottom = _top;
            bool isFirst = true;
            int nextPicture = 0;
            int behindBottom = 0;
            foreach (PrintedLine line in page.Lines)
            {
                // A picture that reaches less than a dot into the line is above it, as block graphics that fill their
                // line are.
                while (nextPicture < page.Pictures.Count
                    && page.Pictures[nextPicture].Bottom - _format.Dot.Count < line.Row)
                {
                    AddPicture(page.Pictures[nextPicture++]);
                }

                bool isOnNext = nextPicture < page.Pictures.Count && page.Pictures[nextPicture].Row < line.Row + _pitch;
                bool isBehind = isOnNext || line.Row < behindBottom;
                bool goesOn = block is { Picture: null }
                    && (isFirst ? wasFull && _blocks.Count != 0 : line.Row - block.Lines[^1].Row < _pitch * 5 / 4)
                    && isBehind == block.IsPlaced
                    && !(isFirst && isBehind);

                if (!goesOn || block is null)
                {
                    int space = isFirst && wasFull && _blocks.Count != 0 ? _gap - _pitch : line.Row - bottom;
                    block = new()
                    {
                        SpaceBefore = Math.Max(0, space),
                        StartsPage = isFirst && !wasFull,
                        IsPlaced = isBehind
                    };

                    _blocks.Add(block);
                }

                while (isBehind && nextPicture < page.Pictures.Count && page.Pictures[nextPicture].Row < line.Row + _pitch)
                {
                    PrintedPicture behind = page.Pictures[nextPicture++];
                    block.Behind.Add(behind);
                    behindBottom = Math.Max(behindBottom, behind.Bottom);
                }

                block.Lines.Add(line);
                bottom = line.Row + _pitch;
                isFirst = false;
            }

            while (nextPicture < page.Pictures.Count)
            {
                AddPicture(page.Pictures[nextPicture++]);
            }

            wasFull = bottom > _format.Height - (2 * _format.RowsPerInch);

            void AddPicture(PrintedPicture picture)
            {
                block = new()
                {
                    Picture = picture,
                    SpaceBefore = Math.Max(0, picture.Row - bottom),
                    StartsPage = isFirst && !wasFull
                };

                _blocks.Add(block);
                bottom = picture.Bottom;
                isFirst = false;
            }
        }

        foreach (Block each in _blocks)
        {
            each.ReadParagraphs();
        }
    }

    private DocumentParagraph Flow(Paragraph paragraph)
    {
        DocumentParagraph result = new()
        {
            Left = paragraph.Body,
            First = paragraph.Lines[0].Start,
            Alignment = paragraph.IsJustified ? DocumentAlignment.Justified : DocumentAlignment.Left,
            LineHeight = _pitch
        };

        PrintedText? last = null;
        foreach (PrintedLine line in paragraph.Lines)
        {
            foreach (PrintedText character in line.Characters)
            {
                if (last is { } before)
                {
                    int gap = character == line.Characters[0]
                        ? before.Character.Value == '-' ? 0 : 1
                        : (character.Column - before.Column - before.Width + (character.Pitch / 2)) / character.Pitch;

                    // The space that fills a line up is the program's, and the document fills its own.
                    if (paragraph.IsJustified) { gap = Math.Min(gap, 1); }
                    if (gap > 0)
                    {
                        PrintedStyles both = before.Styles & character.Styles & ~(PrintedStyles.Underline | PrintedStyles.Reversed);
                        result.Add(new string(' ', gap), both, character);
                    }
                }

                result.Add(character.Character.ToString(), character.Styles, character);
                last = character;
            }
        }

        return result;
    }

    // A line by itself: in the middle or at the right margin if it is there, and with tabs between its columns.
    private DocumentParagraph Keep(Block block, PrintedLine line)
    {
        DocumentParagraph result = new() { Left = line.Start, First = line.Start, LineHeight = _pitch };
        int near = line.CharacterWidth * 3 / 5;
        List<List<PrintedText>> fields = block.IsListing || block.IsPlaced ? [[.. line.Characters]] : line.Fields;
        if (fields.Count == 1 && !block.IsListing && !block.IsPlaced)
        {
            bool hasNeighbor = block.HasNeighbor(line);
            int before = line.Start - _left;
            int after = _right - line.End;
            if (!hasNeighbor && before >= 2 * line.CharacterWidth && Math.Abs(before - after) <= 2 * near)
            {
                result.Alignment = DocumentAlignment.Center;
                result.Left = result.First = _left;
            }
            else if (!hasNeighbor && Math.Abs(after) <= near && before >= (_right - _left) / 3)
            {
                result.Alignment = DocumentAlignment.Right;
                result.Left = result.First = _left;
            }
        }

        // The line stays one even if it is longer than the paragraphs' are.
        if (line.End + line.CharacterWidth > _right && result.Alignment == DocumentAlignment.Left)
        {
            result.Right = Math.Min(_format.Width, line.End + line.CharacterWidth);
        }

        result.AddPlaced(fields[0], line.Start);
        foreach (List<PrintedText> field in fields.Skip(1))
        {
            int start = field[0].Column;
            int end = field[^1].Column + field[^1].Width;
            result.Add(block.IsRightColumn(start, end)
                ? new DocumentTab(end, IsRight: true)
                : new DocumentTab(start, IsRight: false));

            result.AddPlaced(field, start);
        }

        return result;
    }
}
