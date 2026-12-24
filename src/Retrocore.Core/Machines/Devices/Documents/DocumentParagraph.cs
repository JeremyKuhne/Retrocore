// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A paragraph of a document. Its places are in the paper's columns and rows, from the sheet's left edge.
/// </summary>
internal sealed class DocumentParagraph
{
    private readonly List<DocumentRun> _runs = [];
    private readonly List<DocumentTab> _tabs = [];
    private readonly StringBuilder _text = new();
    private PrintedStyles _styles;
    private int _width;
    private int _face;
    private PrinterInk _ink = PrinterInk.Black;

    /// <summary>
    ///  Gets the text, by how it looks. A tab goes to the next of <see cref="Tabs"/>.
    /// </summary>
    public IReadOnlyList<DocumentRun> Runs
    {
        get
        {
            EndRun();
            return _runs;
        }
    }

    /// <summary>
    ///  Gets the places that its tabs go to.
    /// </summary>
    public IReadOnlyList<DocumentTab> Tabs => _tabs;

    /// <summary>
    ///  Gets or sets how its lines are between the margins.
    /// </summary>
    public DocumentAlignment Alignment { get; set; }

    /// <summary>
    ///  Gets or sets the column where its lines start.
    /// </summary>
    public int Left { get; set; }

    /// <summary>
    ///  Gets or sets the column where its first line starts.
    /// </summary>
    public int First { get; set; }

    /// <summary>
    ///  Gets or sets the column that its lines go to, or null for the document's right margin.
    /// </summary>
    public int? Right { get; set; }

    /// <summary>
    ///  Gets or sets the rows between it and what is above, without the lines' own space.
    /// </summary>
    public int SpaceBefore { get; set; }

    /// <summary>
    ///  Gets or sets the rows from each line to the next.
    /// </summary>
    public int LineHeight { get; set; }

    /// <summary>
    ///  Gets or sets whether the lines are as high as <see cref="LineHeight"/> says, whatever is in them.
    /// </summary>
    public bool IsLineExact { get; set; }

    /// <summary>
    ///  Gets or sets whether it starts a page.
    /// </summary>
    public bool StartsPage { get; set; }

    /// <summary>
    ///  Gets or sets the picture that it is, instead of text.
    /// </summary>
    public PrintedPicture? Picture { get; set; }

    /// <summary>
    ///  Gets the pictures behind its text and what follows, each with how many rows it is below the paragraph's first
    ///  line, or below the sheet's top edge if <see cref="IsPlacedOnPage"/>.
    /// </summary>
    public List<(PrintedPicture Picture, int Rows)> Behind { get; } = [];

    /// <summary>
    ///  Gets or sets whether the pictures of <see cref="Behind"/> are where the sheet has them.
    /// </summary>
    public bool IsPlacedOnPage { get; set; }

    /// <summary>
    ///  Adds text.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="styles">How it looks.</param>
    /// <param name="like">A character whose pitch, face and ink it has.</param>
    internal void Add(ReadOnlySpan<char> text, PrintedStyles styles, PrintedText like) =>
        Add(text, styles, like.Pitch, like.Face, like.Ink);

    private void Add(ReadOnlySpan<char> text, PrintedStyles styles, int width, int face, PrinterInk ink)
    {
        if (styles != _styles || width != _width || face != _face || ink != _ink)
        {
            EndRun();
            _styles = styles;
            _width = width;
            _face = face;
            _ink = ink;
        }

        _text.Append(text);
    }

    /// <summary>
    ///  Adds a tab and the place that it goes to.
    /// </summary>
    /// <param name="tab">The place.</param>
    internal void Add(DocumentTab tab)
    {
        _tabs.Add(tab);
        Add("\t", PrintedStyles.None, _width, _face, _ink);
    }

    /// <summary>
    ///  Adds characters with the space between them as it was printed: blanks, or a tab where they don't come out even.
    /// </summary>
    /// <param name="characters">The characters.</param>
    /// <param name="from">The column that the text so far goes to.</param>
    internal void AddPlaced(IEnumerable<PrintedText> characters, int from)
    {
        PrintedText? last = null;
        foreach (PrintedText character in characters)
        {
            // Blanks are as wide as one of the characters beside them.
            int gap = character.Column - from;
            PrintedText like = last is { } before && IsMultiple(gap, before.Pitch) ? before : character;
            int width = like.Pitch;
            if (gap > width / 2)
            {
                if (IsMultiple(gap, width))
                {
                    PrintedStyles both = last is { } styled
                        ? styled.Styles & character.Styles & ~(PrintedStyles.Underline | PrintedStyles.Reversed)
                        : PrintedStyles.None;

                    Add(new string(' ', (gap + (width / 2)) / width), both, like);
                }
                else
                {
                    Add(new DocumentTab(character.Column, IsRight: false));
                }
            }

            Add(character.Character.ToString(), character.Styles, character);
            from = character.Column + character.Width;
            last = character;
        }

        static bool IsMultiple(int gap, int width)
        {
            int count = (gap + (width / 2)) / width;
            return Math.Abs(gap - (count * width)) <= width / 8;
        }
    }

    private void EndRun()
    {
        if (_text.Length != 0) { _runs.Add(new(_text.ToString(), _styles, _width, _face, _ink)); }
        _text.Clear();
    }
}
