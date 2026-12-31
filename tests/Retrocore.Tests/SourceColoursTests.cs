// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Tests the colours of a BASIC program's listing.
/// </summary>
[TestClass]
public sealed class SourceColoursTests
{
    /// <summary>
    ///  Numbers, words, strings and remarks have their own colours, and a name's digits are no number.
    /// </summary>
    [TestMethod]
    public void EachPartHasItsColour()
    {
        string[] lines = ["10 PRINT \"REM 5\": A1 = 25", "20 REM PRINT 5", ""];
        SourceColour[][] colours = SourceColours.Of(string.Join('\n', lines), "applesoft");
        colours.Select(line => line.Length).Should().Equal(lines.Select(line => line.Length));
        Of(0, SourceColour.LineNumber).Should().Be("10");
        Of(0, SourceColour.Keyword).Should().Be("PRINT");
        Of(0, SourceColour.String).Should().Be("\"REM 5\"");
        Of(0, SourceColour.Number).Should().Be("25");
        Of(1, SourceColour.LineNumber).Should().Be("20");
        Of(1, SourceColour.Remark).Should().Be("REM PRINT 5");

        string Of(int line, SourceColour colour) => string.Concat(lines[line].Where((_, index) => colours[line][index] == colour)).Trim();
    }

    /// <summary>
    ///  A BASIC that isn't known has no colours.
    /// </summary>
    [TestMethod]
    public void AnUnknownBasicHasNone()
    {
        SourceColours.Of("10 PRINT", dialect: null).Should().BeEmpty();
        SourceColours.Of("10 PRINT", "none such").Should().BeEmpty();
    }
}
