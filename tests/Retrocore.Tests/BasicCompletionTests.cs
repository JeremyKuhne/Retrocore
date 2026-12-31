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
        IReadOnlyList<BasicCompletion> items = At("10 SCORE=1:SCORE=2\n20 ", 1, 3);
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

    private static IReadOnlyList<BasicCompletion> At(string text, int line, int column) =>
        BasicCompletion.At(BasicSource.Analyze(text, BasicDialect.FromName("applesoft")), line, column);
}
