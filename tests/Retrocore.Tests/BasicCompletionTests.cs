// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;

namespace Retrocore.Tests;

/// <summary>
///  Tests for what can be written at a place in a BASIC program, which the extension's editor and the Desktop's share.
/// </summary>
[TestClass]
public sealed class BasicCompletionTests
{
    /// <summary>
    ///  A statement can be a reserved word, with its help, or start with one of the program's variables, listed once.
    /// </summary>
    [TestMethod]
    public void WordsAndVariablesStartAStatement()
    {
        IReadOnlyList<BasicCompletion> items = At("10 AB=1:AB=2\n20 ", 1, 3);
        items.Should().ContainSingle(item => item.Text == "PRINT").Which.Help.Should().Contain("Prints");
        items.Should().ContainSingle(item => item.Kind == BasicSiteKind.Variable);
        items.Should().NotContain(item => item.Kind == BasicSiteKind.LineNumber);
    }

    /// <summary>
    ///  After GOTO come only the program's lines, in their order as numbers.
    /// </summary>
    [TestMethod]
    public void LinesFollowGoto()
    {
        IReadOnlyList<BasicCompletion> items = At("5 HOME\n10 END\n100 GOTO ", 2, 9);
        items.OrderBy(item => item.Order, StringComparer.Ordinal).Select(item => item.Text).Should().Equal("5", "10", "100");
        items[0].Detail.Should().Be("5 HOME");
    }

    /// <summary>
    ///  Nothing is suggested in a string, in a remark, or past the program's end.
    /// </summary>
    /// <param name="text">The program, to where somebody writes.</param>
    [TestMethod]
    [DataRow("10 PRINT \"")]
    [DataRow("10 REM ")]
    public void NothingFitsInText(string text)
    {
        At(text, 0, text.Length).Should().BeEmpty();
        At(text, 9, 0).Should().BeEmpty();
    }

    /// <summary>
    ///  After THEN comes a line or a statement.
    /// </summary>
    [TestMethod]
    public void LinesAndWordsFollowThen()
    {
        IReadOnlyList<BasicCompletion> items = At("10 IF A THEN ", 0, 13);
        At("10 model1", 0, 9, "bbcbasic").Should().Contain(item => item.Text == "PRINT", "the DEL there is in a name");
        items.Should().Contain(item => item.Text == "10").And.Contain(item => item.Text == "PRINT");
    }

    /// <summary>
    ///  A word starts after the line's number or a jump's word, spaces or not, and has the characters its dialect's names
    ///  have.
    /// </summary>
    /// <param name="dialect">The dialect.</param>
    /// <param name="text">The line, to where somebody writes.</param>
    /// <param name="word">The word.</param>
    [TestMethod]
    [DataRow("applesoft", "10 PR", "PR")]
    [DataRow("applesoft", "10PR", "PR")]
    [DataRow("applesoft", "10", "")]
    [DataRow("applesoft", "10 GOTO1", "1")]
    [DataRow("applesoft", "10 GOTO 12", "12")]
    [DataRow("applesoft", "10 A1$", "A1$")]
    [DataRow("applesoft", "10 A.B", "B")]
    [DataRow("mbasic", "10 A.B", "A.B")]
    [DataRow("locomotive", "10 A.B", "A.B")]
    [DataRow("bbcbasic", "10 model1", "model1")]
    [DataRow("bbcbasic", "10GOTO1", "1")]
    [DataRow("bbcbasic", "10 my_v", "my_v")]
    public void AWordStarts(string dialect, string text, string word)
    {
        BasicDialect named = BasicDialect.FromName(dialect) ?? throw new AssertFailedException(dialect);
        text[BasicCompletion.WordStart(text, text.Length, named)..].Should().Be(word);
    }

    private static IReadOnlyList<BasicCompletion> At(string text, int line, int column, string dialect = "applesoft") =>
        BasicCompletion.At(BasicSource.Analyze(text, BasicDialect.FromName(dialect)), line, column);
}
