// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  Tests for <see cref="MarkdownView"/>, which shows cheat sheets.
/// </summary>
[TestClass]
public sealed class MarkdownViewTests
{
    /// <summary>
    ///  Bold, italic, code and links are read, and a mark that is only itself, as a key can be, stays.
    /// </summary>
    /// <param name="markdown">The text.</param>
    /// <param name="shown">
    ///  What it shows, with bold in <c>&lt;b&gt;</c>, italic in <c>&lt;i&gt;</c> and code in <c>&lt;c&gt;</c>.
    /// </param>
    [TestMethod]
    [DataRow("Take the **lamp** and the *rod*.", "Take the <b>lamp</b> and the <i>rod</i>.")]
    [DataRow("`N` or `S`", "<c>N</c> or <c>S</c>")]
    [DataRow("Press * to fire", "Press * to fire")]
    [DataRow("2 * 3 * 4", "2 * 3 * 4")]
    [DataRow("*", "*")]
    [DataRow("``a`b``", "<c>a`b</c>")]
    [DataRow("a ` alone", "a ` alone")]
    [DataRow("**bold `*` key**", "<b>bold </b><b><c>*</c></b><b> key</b>")]
    [DataRow("a_file_name and _this_", "a_file_name and <i>this</i>")]
    [DataRow("***both***", "***both***")]
    [DataRow("Name _____ and **more**", "Name _____ and <b>more</b>")]
    [DataRow(@"\*not\* C:\DOS", @"*not* C:\DOS")]
    [DataRow("See [the map](http://example.com/a) and ![a box](b.png).", "See the map and a box.")]
    [DataRow("*a [b* c](d) e*", "<i>a b* c</i> e*")]
    [DataRow("*Press `*` to fire*", "<i>Press </i><i><c>*</c></i><i> to fire</i>")]
    [DataRow("*a ` b*", "<i>a ` b</i>")]
    [DataRow("[a] [b](c) [d](e)", "[a] b d")]
    [DataRow("[ ] not done", "[ ] not done")]
    [DataRow("<b>html</b>", "<b>html</b>")]
    public void PiecesAreWhatTheyLookLike(string markdown, string shown)
    {
        string.Concat(MarkdownView.Pieces(markdown).Select(piece =>
        {
            string text = piece.Code ? $"<c>{piece.Text}</c>" : piece.Text;
            if (piece.Italic) { text = $"<i>{text}</i>"; }
            return piece.Bold ? $"<b>{text}</b>" : text;
        })).Should().Be(shown);
    }

    /// <summary>
    ///  Text that is escaped shows as it is.
    /// </summary>
    [TestMethod]
    public void EscapedTextShowsAsItIs()
    {
        const string text = @"a*b* _c_ [d](e) `f` C:\x.md | 1. - #";
        MarkdownView.Pieces(MarkdownView.Escape(text)).Should().ContainSingle().Which.Should().Be((text, false, false, false));
    }

    /// <summary>
    ///  Marks that nothing closes take no longer than others, as the text can be anyone's.
    /// </summary>
    [TestMethod]
    [Timeout(20_000)]
    public void LongTextOfMarksIsRead()
    {
        foreach (string mark in (string[])["*a ", "_a ", "`a ``b ", "[a", "![", "**a *b ", "\\", "a* ", "*`a ", "*a `` *b ` "])
        {
            string text = string.Concat(Enumerable.Repeat(mark, MarkdownView.LongestShown / mark.Length));
            MarkdownView.Pieces(text).Sum(piece => piece.Text.Length).Should().BeGreaterThan(text.Length / 3);
            MarkdownView.Pieces($"{text}](x)").Should().NotBeEmpty();
        }
    }
}
