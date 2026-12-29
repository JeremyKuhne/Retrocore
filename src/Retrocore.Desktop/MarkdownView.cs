// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Touki.Text;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Documents;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  Draws a cheat sheet's or a manual's Markdown: headings, paragraphs, lists, tables, quotes, rules and code, with
///  bold, italic and code in them.
/// </summary>
/// <remarks>
///  <para>
///   The file can come from anyone, so nothing in it is followed or fetched: a link shows as its words and a picture as
///   what it is of, and HTML shows as it is written.
///  </para>
/// </remarks>
internal static class MarkdownView
{
    /// <summary>
    ///  The most that is drawn, in characters. It is many times any cheat sheet.
    /// </summary>
    internal const int LongestShown = 200_000;

    // Each block and each table cell is a control or more, which a long list of would hold up the window.
    private const int MostBlocks = 2_000;

    // The most changes of style in a paragraph, as laying it out takes far longer for each.
    private const int MostPieces = 400;

    // More columns than this are not a table that can be read here.
    private const int MostColumns = 12;

    private static readonly FontFamily s_mono = new("Cascadia Mono, Consolas, Menlo, DejaVu Sans Mono, monospace");

    /// <summary>
    ///  Draws Markdown.
    /// </summary>
    /// <param name="markdown">The text.</param>
    /// <returns>The control, as high as the text is long.</returns>
    internal static StackPanel Render(string markdown)
    {
        StackPanel panel = new() { Spacing = 8 };
        bool cut = markdown.Length > LongestShown;
        string[] lines = (cut ? markdown[..LongestShown] : markdown).ReplaceLineEndings("\n").Split('\n');
        int blocks = 0;
        int at = 0;
        while (at < lines.Length && blocks < MostBlocks)
        {
            if (string.IsNullOrWhiteSpace(lines[at]))
            {
                at++;
                continue;
            }

            blocks++;
            panel.Children.Add(Block(lines, ref at, ref blocks));
        }

        if (cut || at < lines.Length)
        {
            panel.Children.Add(Text("The rest is too long to show here.", Palette.Dim));
        }

        return panel;
    }

    /// <summary>
    ///  Escapes text so that it shows as it is.
    /// </summary>
    /// <param name="text">The text, on one line.</param>
    /// <returns>The text with a \ before each mark.</returns>
    internal static string Escape(string text) =>
        string.Concat(text.Select(character => char.IsAsciiLetterOrDigit(character) || character > 126 || character <= ' ' ? $"{character}" : $"\\{character}"));

    private static Control Block(string[] lines, ref int at, ref int blocks)
    {
        string line = lines[at].Trim();
        if (IsFence(line))
        {
            string fence = line[..3];
            using ValueStringBuilder code = new(stackalloc char[256]);
            for (at++; at < lines.Length && !lines[at].TrimStart().StartsWith(fence, StringComparison.Ordinal); at++)
            {
                if (code.Length > 0) { code.Append('\n'); }
                code.Append(lines[at]);
            }

            at++;
            return Code(code.ToString());
        }

        if (HeadingOf(line) is { } level)
        {
            at++;
            string words = line[level..].Trim();

            // The marks can be at its end too, after a space.
            string bare = words.TrimEnd('#');
            if (bare.EndsWith(' ')) { words = bare.TrimEnd(); }
            TextBlock heading = Text(words, Palette.Text);
            heading.FontWeight = FontWeight.SemiBold;
            heading.FontSize = level switch
            {
                1 => 18,
                2 => 15,
                _ => 13,
            };

            // The text's own line is too low for larger letters, whose tops it cuts off.
            heading.LineHeight = Math.Ceiling(heading.FontSize * 1.5);
            heading.Margin = new Thickness(0, level < 3 ? 6 : 2, 0, 0);
            return heading;
        }

        if (IsRule(line))
        {
            at++;
            return new Border
            {
                Height = 1, Margin = new Thickness(0, 4)
            }.Themed(Border.BackgroundProperty, Palette.Border);
        }

        if (IsTable(lines, at))
        {
            return Table(lines, ref at, ref blocks);
        }

        if (line[0] == '>')
        {
            string quote = Joined(lines, ref at, more: next => next.StartsWith('>'), text: next => next.TrimStart('>').Trim());
            return new Border
            {
                BorderThickness = new Thickness(3, 0, 0, 0),
                Padding = new Thickness(10, 0, 0, 0),
                Child = Text(quote, Palette.Dim),
            }.Themed(Border.BorderBrushProperty, Palette.Border);
        }

        if (MarkerOf(line) is { } marker)
        {
            int indent = lines[at].Length - lines[at].TrimStart().Length;
            bool first = true;
            string item = Joined(
                lines,
                ref at,
                more: next => !StartsBlock(next),
                text: next =>
                {
                    string words = first ? next[marker.Length..].Trim() : next;
                    first = false;
                    return words;
                });

            TextBlock bullet = Text("", Palette.Text);
            bullet.Text = marker is "-" or "*" or "+" ? "•" : marker;
            bullet.MinWidth = 16;
            bullet.Margin = new Thickness(0, 0, 4, 0);
            DockPanel.SetDock(bullet, Dock.Left);
            return new DockPanel
            {
                Margin = new Thickness(4 + (Math.Min(indent, 12) * 6), -2, 0, -2),
                Children = { bullet, Text(item, Palette.Text) }
            };
        }

        return Text(Joined(lines, ref at, more: next => !StartsBlock(next), text: next => next), Palette.Text);
    }

    // The line at the start and those after it that belong to the same block, as one line. Two spaces or a \ at the
    // end of one that another follows keep its end.
    private static string Joined(string[] lines, ref int at, Func<string, bool> more, Func<string, string> text)
    {
        using ValueStringBuilder joined = new(stackalloc char[256]);
        bool start = true;
        string between = "";
        for (; at < lines.Length && !string.IsNullOrWhiteSpace(lines[at]) && (start || (more(lines[at].Trim()) && !IsTable(lines, at))); at++)
        {
            string line = text(lines[at].Trim());
            if (!start) { joined.Append(between == "\\" ? "\n" : between); }
            between = lines[at].EndsWith("  ", StringComparison.Ordinal) ? "\n" : " ";
            if (line.EndsWith('\\') && !line.EndsWith(@"\\", StringComparison.Ordinal))
            {
                between = "\\";
                line = line[..^1];
            }

            joined.Append(line);
            start = false;
        }

        if (between == "\\") { joined.Append('\\'); }
        return joined.ToString();
    }

    private static bool StartsBlock(string line) =>
        HeadingOf(line) is not null
            || MarkerOf(line) is not null
            || IsRule(line)
            || line[0] == '>'
            || IsFence(line);

    // What starts code that goes on until the next one. Code between two ``` on a line is only that.
    private static bool IsFence(string line) =>
        line.StartsWith("~~~", StringComparison.Ordinal)
            || (line.StartsWith("```", StringComparison.Ordinal) && !line.TrimStart('`').Contains('`'));

    private static int? HeadingOf(string line)
    {
        int level = line.Length - line.TrimStart('#').Length;
        return level is >= 1 and <= 6 && (level == line.Length || line[level] == ' ') ? level : null;
    }

    private static bool IsRule(string line)
    {
        string marks = line.Replace(" ", "", StringComparison.Ordinal);
        return marks.Length >= 3 && marks[0] is '-' or '*' or '_' && marks.TrimStart(marks[0]).Length == 0;
    }

    // A list item's bullet or number, or null for another line.
    private static string? MarkerOf(string line)
    {
        if (line.Length > 1 && line[0] is '-' or '*' or '+') { return line[1] == ' ' ? line[..1] : null; }
        int digits = 0;
        while (digits < line.Length && digits < 9 && char.IsAsciiDigit(line[digits])) { digits++; }
        return digits > 0 && digits + 1 < line.Length && line[digits] is '.' or ')' && line[digits + 1] == ' ' ? line[..(digits + 1)] : null;
    }

    private static bool IsTable(string[] lines, int at) => at + 1 < lines.Length && lines[at].Contains('|') && IsUnderHeadings(lines[at + 1]);

    private static bool IsUnderHeadings(string line)
    {
        List<string> cells = Cells(line);
        return line.Contains('-') && line.Contains('|') && cells.All(cell => cell.Trim(':') is
            {
            Length: > 0
        } dashes && dashes.TrimStart('-').Length == 0);
    }

    // Splits a row at each | that is not escaped.
    private static List<string> Cells(string line)
    {
        string row = line.Trim();
        if (row.StartsWith('|')) { row = row[1..]; }
        List<string> cells = [];
        int start = 0;
        for (int index = 0; index < row.Length; index++)
        {
            if (row[index] == '\\' && index + 1 < row.Length && row[index + 1] == '|') { index++; }
            else if (row[index] == '|')
            {
                Add(start, index);
                start = index + 1;
            }
        }

        if (!string.IsNullOrWhiteSpace(row[start..])) { Add(start, row.Length); }
        return cells;

        void Add(int from, int to) => cells.Add(row[from..to].Replace("\\|", "|", StringComparison.Ordinal).Trim());
    }

    private static Grid Table(string[] lines, ref int at, ref int blocks)
    {
        List<string> headings = Cells(lines[at]);
        int columns = Math.Clamp(headings.Count, 1, MostColumns);
        Grid grid = new();
        for (int column = 0; column < columns; column++)
        {
            // Of two columns, the first is keys or commands, as wide as they are.
            grid.ColumnDefinitions.Add(new ColumnDefinition(columns == 2 && column == 0 ? GridLength.Auto : GridLength.Star));
        }

        // A table can leave its headings empty, as one of keys needs none.
        if (headings.Exists(heading => heading.Length > 0)) { AddRow(headings, isHeading: true); }
        for (at += 2; at < lines.Length && lines[at].Contains('|') && blocks < MostBlocks; at++)
        {
            blocks += columns;
            AddRow(Cells(lines[at]), isHeading: false);
        }

        return grid;

        void AddRow(List<string> cells, bool isHeading)
        {
            int row = grid.RowDefinitions.Count;
            grid.RowDefinitions.Add(new RowDefinition(GridLength.Auto));
            Border line = new Border
            {
                BorderThickness = new Thickness(0, 0, 0, 1)
            }.Themed(Border.BorderBrushProperty, Palette.Border);

            Grid.SetRow(line, row);
            Grid.SetColumnSpan(line, columns);
            grid.Children.Add(line);
            for (int column = 0; column < Math.Min(columns, cells.Count); column++)
            {
                TextBlock text = Text(cells[column], isHeading ? Palette.Dim : Palette.Text);
                text.Margin = new Thickness(0, 5, column == columns - 1 ? 0 : 16, 5);
                text.VerticalAlignment = VerticalAlignment.Top;
                if (columns == 2 && column == 0) { text.MaxWidth = 180; }
                Grid.SetRow(text, row);
                Grid.SetColumn(text, column);
                grid.Children.Add(text);
            }
        }
    }

    private static Border Code(string code) => new Border
    {
        Padding = new Thickness(10, 8),
        CornerRadius = new CornerRadius(3),
        Child = new ScrollViewer
        {
            HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto,
            VerticalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Disabled,
            Content = new TextBlock
            {
                Text = code, FontFamily = s_mono, FontSize = 12, LineHeight = 17
            }.Themed(TextBlock.ForegroundProperty, Palette.Text)
        },
    }.Themed(Border.BackgroundProperty, Palette.Input);

    private static TextBlock Text(string markdown, string colour)
    {
        TextBlock block = new TextBlock
        {
            TextWrapping = TextWrapping.Wrap, FontSize = 13, LineHeight = 19
        }.Themed(TextBlock.ForegroundProperty, colour);

        IReadOnlyList<(string Text, bool Bold, bool Italic, bool Code)> pieces = Pieces(markdown);
        if (pieces.Count > MostPieces)
        {
            block.Text = string.Concat(pieces.Select(piece => piece.Text));
            return block;
        }

        foreach ((string text, bool bold, bool italic, bool code) in pieces)
        {
            Run run = new(text);
            if (bold) { run.FontWeight = FontWeight.SemiBold; }
            if (italic) { run.FontStyle = FontStyle.Italic; }
            if (code)
            {
                run.FontFamily = s_mono;
                run.FontSize = 12;
            }

            (block.Inlines ??= []).Add(run);
        }

        return block;
    }

    /// <summary>
    ///  Splits a line into what is bold, italic or code. A mark that nothing closes is itself, as the key <c>*</c> in a
    ///  cheat sheet is.
    /// </summary>
    /// <param name="markdown">The line.</param>
    /// <returns>The pieces, in order.</returns>
    internal static IReadOnlyList<(string Text, bool Bold, bool Italic, bool Code)> Pieces(string markdown)
    {
        List<(string Text, bool Bold, bool Italic, bool Code)> pieces = [];
        StringBuilder run = new();

        // Where each open mark's close is, and the marks found to have none from here on, so that none is looked for twice.
        Dictionary<string, int> closes = [];
        HashSet<string> none = [];

        // Where the next ]( is, and the ) after it, looked for once: -1 for none.
        int middle = 0;
        int end = 0;
        for (int index = 0; index < markdown.Length; index++)
        {
            char character = markdown[index];
            if (character == '\\' && index + 1 < markdown.Length && (char.IsPunctuation(markdown[index + 1]) || char.IsSymbol(markdown[index + 1])))
            {
                run.Append(markdown[++index]);
                continue;
            }

            if (character == '`')
            {
                int ticks = 1;
                while (index + ticks < markdown.Length && markdown[index + ticks] == '`') { ticks++; }
                string mark = markdown.Substring(index, ticks);
                int close = none.Contains(mark) ? -1 : CloseOfCode(markdown, index + ticks, ticks);
                if (close >= 0)
                {
                    Flush();
                    string code = markdown[(index + ticks)..close];

                    // A space at each end lets code start or end with a `.
                    if (code.Length > 2 && code[0] == ' ' && code[^1] == ' ') { code = code[1..^1]; }
                    pieces.Add((code, IsOpen("**") || IsOpen("__"), IsOpen("*") || IsOpen("_"), Code: true));
                    index = close + ticks - 1;
                    Pass(index);
                    continue;
                }

                none.Add(mark);
                run.Append(mark);
                index += ticks - 1;
                continue;
            }

            if (character is '*' or '_')
            {
                // More than two are no mark, as a line to write on is.
                int length = markdown.AsSpan(index).IndexOfAnyExcept(character) is int others and >= 0 ? others : markdown.Length - index;
                if (length > 2)
                {
                    run.Append(character, length);
                    index += length - 1;
                    continue;
                }

                string mark = index + 1 < markdown.Length && markdown[index + 1] == character ? markdown.Substring(index, 2) : markdown.Substring(index, 1);
                if (closes.TryGetValue(mark, out int closed) && closed == index)
                {
                    Flush();
                    closes.Remove(mark);
                    index += mark.Length - 1;
                    continue;
                }

                if (!closes.ContainsKey(mark) && !none.Contains(mark) && Opens(markdown, index, mark.Length))
                {
                    int close = Close(markdown, index + mark.Length, mark);
                    if (close >= 0)
                    {
                        Flush();
                        closes[mark] = close;
                        index += mark.Length - 1;
                        continue;
                    }

                    none.Add(mark);
                }

                run.Append(mark);
                index += mark.Length - 1;
                continue;
            }

            // A link is its words, and a picture what it is of.
            if (middle >= 0 && end >= 0 && (character == '[' || (character == '!' && index + 1 < markdown.Length && markdown[index + 1] == '[')))
            {
                int start = character == '[' ? index + 1 : index + 2;
                if (middle < start)
                {
                    middle = markdown.IndexOf("](", start, StringComparison.Ordinal);
                    end = middle < 0 ? -1 : markdown.IndexOf(')', middle);
                }

                if (middle >= 0 && end >= 0 && markdown.AsSpan(start, middle - start).IndexOfAny('[', ']') < 0)
                {
                    run.Append(markdown, start, middle - start);
                    index = end;
                    Pass(index);
                    continue;
                }
            }

            run.Append(character);
        }

        Flush();
        return pieces;

        bool IsOpen(string mark) => closes.ContainsKey(mark);

        // Ends the marks whose close was inside a link or code, which are taken first.
        void Pass(int to)
        {
            if (closes.Values.Any(close => close <= to))
            {
                Flush();
                foreach (string mark in closes.Where(open => open.Value <= to).Select(open => open.Key).ToList())
                {
                    closes.Remove(mark);
                }
            }
        }

        void Flush()
        {
            if (run.Length == 0) { return; }
            pieces.Add((run.ToString(), IsOpen("**") || IsOpen("__"), IsOpen("*") || IsOpen("_"), Code: false));
            run.Clear();
        }
    }

    // A mark opens before a word. A _ inside one is part of it, as in a file's name.
    private static bool Opens(string text, int index, int length) =>
        index + length < text.Length
            && !char.IsWhiteSpace(text[index + length])
            && (index == 0 || !char.IsLetterOrDigit(text[index - 1]));

    private static int Close(string text, int from, string mark)
    {
        HashSet<int> open = [];
        for (int index = from; index + mark.Length <= text.Length; index++)
        {
            // Code is taken before any mark in it.
            if (text[index] == '`' && (index == 0 || text[index - 1] != '\\'))
            {
                int ticks = 1;
                while (index + ticks < text.Length && text[index + ticks] == '`') { ticks++; }
                int after = open.Contains(ticks) ? -1 : CloseOfCode(text, index + ticks, ticks);
                if (after < 0) { open.Add(ticks); }
                index = (after < 0 ? index : after) + ticks - 1;
                continue;
            }

            if (index == from) { continue; }
            if (text[index] == mark[0] && text[index - 1] == '\\') { continue; }
            if (!text.AsSpan(index).StartsWith(mark, StringComparison.Ordinal)) { continue; }
            int length = 1;
            while (index + length < text.Length && text[index + length] == mark[0]) { length++; }
            if (length == mark.Length
                && !char.IsWhiteSpace(text[index - 1])
                && (index + length == text.Length || !char.IsLetterOrDigit(text[index + length])))
            {
                return index;
            }

            index += length - 1;
        }

        return -1;
    }

    private static int CloseOfCode(string text, int from, int ticks)
    {
        for (int index = text.IndexOf('`', from); index >= 0; index = text.IndexOf('`', index))
        {
            int length = 1;
            while (index + length < text.Length && text[index + length] == '`') { length++; }
            if (length == ticks) { return index; }
            index += length;
            if (index >= text.Length) { break; }
        }

        return -1;
    }
}
