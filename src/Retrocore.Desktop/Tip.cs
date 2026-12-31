// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Documents;
using Avalonia.Media;
using System.Text;
using Touki.Text;

namespace Retrocore.Desktop;

/// <summary>
///  Tooltips as VS Code's hovers draw them: Markdown, with bold, italic and code, paragraphs and bullet lists, so the
///  views' tooltips read as the extension's do.
/// </summary>
internal static partial class Tip
{
    /// <summary>
    ///  Escapes text shown in a tooltip's Markdown, as the extension's <c>escape</c> does.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The text with <c>\</c>, <c>`</c>, <c>*</c> and <c>_</c> escaped.</returns>
    internal static string Escape(string text)
    {
        using ValueStringBuilder builder = new(stackalloc char[256]);
        foreach (char character in text)
        {
            if (character is '\\' or '`' or '*' or '_') { builder.Append('\\'); }
            builder.Append(character);
        }

        return builder.ToString();
    }

    /// <summary>
    ///  Gets a button's tooltip, with capitals as in a sentence, from its title, with those of a menu item.
    /// </summary>
    /// <param name="title">The title, such as <c>Hide Lines That Are the Same</c>.</param>
    /// <returns>The tooltip, such as <c>Hide lines that are the same</c>.</returns>
    internal static string OfTitle(string title) =>
        Words().Replace(title, match => match.Groups["word"].Success ? match.Value.ToLowerInvariant() : match.Value);

    /// <summary>
    ///  Sets a control's tooltip from Markdown.
    /// </summary>
    /// <param name="control">The control.</param>
    /// <param name="markdown">The tooltip, or null or empty for none.</param>
    internal static void Set(Control control, string? markdown)
    {
        if (string.IsNullOrEmpty(markdown))
        {
            ToolTip.SetTip(control, value: null);
            return;
        }

        ToolTip.SetTip(control, Render(markdown));
        ToolTip.SetShowDelay(control, 500);
    }

    /// <summary>
    ///  Draws Markdown as text.
    /// </summary>
    /// <param name="markdown">The Markdown.</param>
    /// <returns>Its lines, one under another.</returns>
    internal static Control Render(string markdown)
    {
        StackPanel lines = new() { MaxWidth = 500 };
        string[] paragraphs = markdown.Replace("\r\n", "\n", StringComparison.Ordinal)
            .Split("\n\n", StringSplitOptions.RemoveEmptyEntries);

        foreach (string paragraph in paragraphs)
        {
            double above = lines.Children.Count == 0 ? 0 : 8;
            foreach (string text in paragraph.Split('\n', StringSplitOptions.RemoveEmptyEntries))
            {
                Control line;
                if (text.StartsWith("- ", StringComparison.Ordinal))
                {
                    // Beside its bullet, so that a long one wraps under its own first word.
                    TextBlock bullet = Line("•");
                    bullet.Margin = new Thickness(8, 0, 8, 0);
                    line = new DockPanel { Children = { bullet, Line(text[2..]) } };
                }
                else
                {
                    line = Line(text);
                }

                line.Margin = new Thickness(0, above, 0, 0);
                above = 0;
                lines.Children.Add(line);
            }
        }

        return lines;
    }

    private static TextBlock Line(string text)
    {
        TextBlock line = new() { TextWrapping = TextWrapping.Wrap, FontSize = 13, LineHeight = 19 };
        AddInline(line.Inlines ??= [], text);
        return line;
    }

    // Bold (**), italic (*) and code (`), with \ escaping the next character.
    private static void AddInline(InlineCollection inlines, string text)
    {
        StringBuilder run = new();
        bool bold = false;
        bool italic = false;
        bool code = false;

        void Flush()
        {
            if (run.Length == 0) { return; }
            Run piece = new(run.ToString());
            if (bold) { piece.FontWeight = FontWeight.SemiBold; }
            if (italic) { piece.FontStyle = FontStyle.Italic; }
            if (code)
            {
                piece.FontFamily = new FontFamily("Cascadia Mono, Consolas, Courier New, monospace");
                piece.FontSize = 12;
            }

            inlines.Add(piece);
            run.Clear();
        }

        for (int index = 0; index < text.Length; index++)
        {
            char character = text[index];
            if (character == '\\' && index + 1 < text.Length)
            {
                run.Append(text[++index]);
            }
            else if (character == '`')
            {
                Flush();
                code = !code;
            }
            else if (!code && character == '*' && index + 1 < text.Length && text[index + 1] == '*')
            {
                Flush();
                bold = !bold;
                index++;
            }
            else if (!code && character == '*')
            {
                Flush();
                italic = !italic;
            }
            else
            {
                run.Append(character);
            }
        }

        Flush();
    }

    // The words after the first, but for names and what is in parentheses, such as keys, which keep their capitals.
    [GeneratedRegex(@"\([^)]*\)|\b(?:Apple|File Explorer|Finder|Retrocore)\b|(?<=[^.:] )(?<word>[A-Z][a-z]+)\b")]
    private static partial Regex Words();
}
