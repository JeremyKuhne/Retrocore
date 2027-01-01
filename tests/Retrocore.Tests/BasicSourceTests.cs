// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;

namespace Retrocore.Tests;

/// <summary>
///  Verifies what the language server reads from BASIC text: line references, variables as BASIC names them,
///  warnings, keyword help and renumbering.
/// </summary>
[TestClass]
public sealed class BasicSourceTests
{
    private const string AppleSoft = """
        REM retrocore applesoft
        10 REM SETUP
        20 SCORE = 0: GOSUB 100
        30 IF SCORE > 5 THEN 10
        40 ON X GOTO 10,20,99
        50 LIST 10-20: X = 1E+5
        60 PRINT A$(1); A$; FN F(2): ELSE = 1
        100 DEF FN F(X) = X * 2: RETURN
        """;

    private const string Level2 = """
        ' retrocore level2
        10 IF A THEN 20 ELSE 30
        20 ON ERROR GOTO 0 : RESUME 0
        30 A#=1 'GOTO 99
        40 G O T O 10
        """;

    private const string Business = """
        REM retrocore business
        10 COUNT.TOTAL& = 0: PRINTER = 1
        20 FOR I% = 1 TO 10: GOSUB 100: NEXT I%
        30 IF COUNT.TOTAL& > 5 THEN 10 ELSE 20
        40 ON X GOTO 10,20,99
        50 X = FNA(2) + EXFN.SUM(1): ! A NOTE
        100 A$ = TIME$: RETURN
        """;

    private const string IntegerJumps = """
        10 GOTO 1000+K*10
        20 GOSUB 30: IF K THEN 10
        30 LIST 10,20
        """;

    /// <summary>
    ///  Line references follow GOTO, GOSUB, THEN, ON and LIST, with their columns; a missing line is a warning.
    /// </summary>
    [TestMethod]
    public void LineReferencesAreFound()
    {
        BasicSource source = BasicSource.Analyze(AppleSoft);
        source.Dialect.Should().Be(BasicDialect.AppleSoft);
        Lines(source).Should().Equal("2:100", "3:10", "4:10", "4:20", "4:99", "5:10", "5:20");
        BasicSite gosub = source.Sites.Single(site => site.Kind == BasicSiteKind.LineReference && site.Number == 100);
        source.Lines[2][gosub.Start..gosub.End].Should().Be("100");
        source.Diagnostics.Should().Contain(diagnostic => diagnostic.Message == "There is no line 99." && diagnostic.Line == 4);

        source.References(gosub).Select(site => $"{site.Kind}:{site.Line}").Should().Equal("LineReference:2", "LineNumber:7");
        source.SiteAt(2, gosub.Start + 1).Should().Be(gosub);

        BasicSource level2 = BasicSource.Analyze(Level2);
        Lines(level2).Should().Equal("1:20", "1:30", "4:10");
        level2.Sites.Should().Contain(site => site.Kind == BasicSiteKind.Keyword && site.Text == "'" && site.Line == 3);
        level2.Sites.Should().Contain(site => site.Kind == BasicSiteKind.Keyword && site.Text == "G O T O");
    }

    /// <summary>
    ///  Line 0 after an error trap's GOTO turns the trap off, where GOTO is one token and where it is GO and TO, so it
    ///  is no reference to a line, and renumbering leaves it.
    /// </summary>
    /// <param name="dialect">The dialect.</param>
    /// <param name="trap">The words that turn the trap off.</param>
    [TestMethod]
    [DataRow("applesoft", "ONERR GOTO 0")]
    [DataRow("mbasic", "ON ERROR GOTO 0")]
    [DataRow("colorbasic", "ON ERR GOTO 0")]
    [DataRow("colorbasic", "ON BRK GOTO 0")]
    [DataRow("dragonbasic", "ERROR GOTO 0")]
    public void AnErrorTrapsLineZeroIsNoLine(string dialect, string trap)
    {
        string text = $"0 REM retrocore {dialect}\n10 {trap}\n20 GOTO 0\n";
        BasicSource source = BasicSource.Analyze(text);
        source.Sites.Where(site => site.Kind == BasicSiteKind.LineReference).Select(site => site.Line).Should().Equal(2);
        BasicRenumber.Renumber(text, start: 100, step: 10).Text?.ReplaceLineEndings("\n")
            .Should().Be($"100 REM retrocore {dialect}\n110 {trap}\n120 GOTO 100\n");
    }

    /// <summary>
    ///  Only the trap's own GOTO takes 0 for off: one in the statement after it, or after ERR as a function, goes to
    ///  the line.
    /// </summary>
    /// <param name="dialect">The dialect.</param>
    /// <param name="statement">The statement with a reference to line 0.</param>
    [TestMethod]
    [DataRow("dragonbasic", "PRINT ERR:GOTO 0")]
    [DataRow("dragonbasic", "IF ERR GOTO 0")]
    [DataRow("dragonbasic", "ERROR GOTO 0:GOSUB 0")]
    [DataRow("mbasic", "IF ERR GOTO 0")]
    [DataRow("mbasic", "ERROR 5:GOTO 0")]
    public void OtherLineZerosAreReferences(string dialect, string statement)
    {
        BasicSource source = BasicSource.Analyze($"0 REM retrocore {dialect}\n10 {statement}\n");
        source.Sites.Count(site => site.Kind == BasicSiteKind.LineReference).Should().Be(1);
    }

    /// <summary>
    ///  Names are what BASIC makes of them: SCORE is SC, an array is not the variable of the same name, and the
    ///  type and two letters decide which names are one variable.
    /// </summary>
    [TestMethod]
    public void VariablesAreNamedAsBasicReadsThem()
    {
        BasicSource source = BasicSource.Analyze(AppleSoft);
        string[] keys = [.. source.Sites.Where(site => site.Kind == BasicSiteKind.Variable).Select(site => site.Key).Distinct()];
        keys.Should().Equal("SC", "E", "X", "A$(", "A$", "EL");
        source.Sites.Single(site => site.Kind == BasicSiteKind.Function && site.Line == 7).Key.Should().Be("F");
        source.Sites.Where(site => site.Kind == BasicSiteKind.Variable && site.Key == "SC").Should().HaveCount(2);
        BasicSource.Describe(source.Sites.First(site => site.Key == "A$(")).Should().Be("string array");

        string[] messages = [.. source.Diagnostics.Select(diagnostic => diagnostic.Message)];
        messages.Should().Contain(message => message.StartsWith("BASIC reads SCORE as SC OR E", StringComparison.Ordinal));
        messages.Should().Contain("Applesoft has no ELSE; it reads it as the variable EL.");
        source.Diagnostics.Where(diagnostic => diagnostic.Line == 5).Should().BeEmpty("1E+5 is a number");

        BasicSource.Analyze(Level2).Sites.Single(site => site.Kind == BasicSiteKind.Variable && site.Line == 3).Key.Should().Be("A#");
    }

    /// <summary>
    ///  Integer BASIC keeps a whole name, so LOC and LO are two variables, and a word another BASIC reserves is an
    ///  ordinary name without a warning.
    /// </summary>
    [TestMethod]
    public void IntegerBasicKeepsWholeNames()
    {
        BasicSource source = BasicSource.Analyze("10 LOC = 1: LO = 2: PRINT LOC + LO\n", BasicDialect.Integer);
        string[] keys = [.. source.Sites.Where(site => site.Kind == BasicSiteKind.Variable).Select(site => site.Key).Distinct()];
        keys.Should().Equal("LOC", "LO");
        source.Diagnostics.Should().BeEmpty();
    }

    /// <summary>
    ///  Color BASIC's functions are $FF and a token, so ABS's $82 is not REM, and its apostrophe remark runs to the
    ///  line's end: the remark's words are no variables and its colons start no statements.
    /// </summary>
    [TestMethod]
    public void ColorBasicStatementsSkipFunctionsAndRemarks()
    {
        BasicSource source = BasicSource.Analyze("10 A=ABS(1):STOP\n20 B=1 ' C:D\n", BasicDialect.ColorBasic);
        source.Diagnostics.Should().BeEmpty();
        source.NumberedLines[0].Statements.Should().HaveCount(2);
        source.NumberedLines[1].Statements.Should().HaveCount(2);
        string[] keys = [.. source.Sites.Where(site => site.Kind == BasicSiteKind.Variable).Select(site => site.Key).Distinct()];
        keys.Should().Equal("A", "B");
    }

    /// <summary>
    ///  The name after MSX BASIC's CALL or _, its &amp;B number and the ER in INTERVAL are no variables, and a number in a CALL's parentheses is
    ///  no line, also after THEN.
    /// </summary>
    [TestMethod]
    public void MsxBasicCallsAndBinaryNumbersAreNoVariables()
    {
        BasicSource source = BasicSource.Analyze("10 CALL SYSTEM:_SYSTEM:A=&B1010\n20 IF A THEN _FOO(99,Z)\n30 ON INTERVAL=60 GOSUB 10:INTERVAL ON\n", BasicDialect.Msx);
        source.Diagnostics.Should().BeEmpty();
        string[] keys = [.. source.Sites.Where(site => site.Kind == BasicSiteKind.Variable).Select(site => site.Key).Distinct()];
        keys.Should().Equal("A", "Z");
    }

    /// <summary>
    ///  HEX$ makes its number whole as each BASIC does, and gives BASIC 7.0's four digits.
    /// </summary>
    [TestMethod]
    public void HexadecimalStringsAreEachDialects()
    {
        DelegateBasicMemory memory = new(_ => 0, (_, _) => { });
        string Hex(BasicDialect dialect, string number)
        {
            BasicEvaluator evaluator = new(dialect, memory);
            return evaluator.Format(evaluator.Evaluate($"HEX$({number})"));
        }

        Hex(BasicDialect.Mbasic, "1.5").Should().Be("\"2\"");
        Hex(BasicDialect.Mbasic, "-1").Should().Be("\"FFFF\"");
        Hex(BasicDialect.ColorBasic, "10.9").Should().Be("\"A\"");
        Hex(BasicDialect.Basic7, "10").Should().Be("\"000A\"");
        FluentActions.Invoking(() => Hex(BasicDialect.ColorBasic, "-1")).Should().Throw<FormatException>();
    }

    /// <summary>
    ///  Business BASIC keeps whole names, with dots in them and &amp; for a long integer; its words need separators,
    ///  so PRINTER is a name; and the words after $FF, such as THEN, ELSE's line and FN, are read as BASIC reads them.
    /// </summary>
    [TestMethod]
    public void BusinessBasicNamesAndWords()
    {
        BasicSource source = BasicSource.Analyze(Business);
        source.Dialect.Should().Be(BasicDialect.BusinessBasic);
        Lines(source).Should().Equal("2:100", "3:10", "3:20", "4:10", "4:20", "4:99");
        source.Diagnostics.Select(diagnostic => diagnostic.Message).Should().Equal("There is no line 99.");

        string[] keys = [.. source.Sites.Where(site => site.Kind == BasicSiteKind.Variable).Select(site => site.Key).Distinct()];
        keys.Should().Equal("COUNT.TOTAL&", "PRINTER", "I%", "X", "A$");
        BasicSite total = source.Sites.First(site => site.Key == "COUNT.TOTAL&");
        BasicSource.Describe(total, BasicDialect.BusinessBasic).Should().Be("long integer variable");
        source.Sites.Should().Contain(site => site.Kind == BasicSiteKind.Keyword && site.Word == "THEN" && site.Line == 3);
        source.Sites.Should().Contain(site => site.Kind == BasicSiteKind.Function && site.Key == "A");
        source.Sites.Should().Contain(site => site.Kind == BasicSiteKind.Keyword && site.Word == "TIME$");
    }

    /// <summary>
    ///  Renumbering Business BASIC follows THEN and ELSE, which it stores in different lists.
    /// </summary>
    [TestMethod]
    public void BusinessBasicRenumbers()
    {
        string text = BasicRenumber.Renumber(Business, start: 1000, step: 10).Text ?? throw new AssertFailedException("No text.");
        string[] lines = text.ReplaceLineEndings("\n").Split('\n');
        lines[2].Should().Be("1010 FOR I% = 1 TO 10: GOSUB 1050: NEXT I%");
        lines[3].Should().Be("1020 IF COUNT.TOTAL& > 5 THEN 1000 ELSE 1010");
        lines[4].Should().Be("1030 ON X GOTO 1000,1010,99");
    }

    /// <summary>
    ///  Business BASIC takes a word only with a separator before it, so a number that runs into one makes the word
    ///  part of a name, which is warned about; a word straight after the line's number is still a word, and a name that
    ///  would not be the word anyway, such as TAB9 without TAB('s bracket or THENX, is not warned about.
    /// </summary>
    [TestMethod]
    public void BusinessBasicWarnsOfAWordANumberRunsInto()
    {
        const string Program = """
            10 IF A=1THEN 20
            20 FOR I=1TO 9: X=2.5TIME$
            30TOTAL=1: Y=3*TOTAL: Z=4 THEN.X
            40 X=1TAB9: Y=1ABS (2): Z=1THENX
            """;

        BasicSource source = BasicSource.Analyze(Program, BasicDialect.BusinessBasic);
        source.Diagnostics.Select(diagnostic => $"{diagnostic.Line}: {diagnostic.Message}").Should().Equal(
            "0: BASIC reads THEN 20 as the variable THEN20: THEN needs a separator, such as a space, before it.",
            "1: BASIC reads TO 9 as the variable TO9: TO needs a separator, such as a space, before it.",
            "1: BASIC reads TIME$ as the variable TIME$: TIME$ needs a separator, such as a space, before it.",
            "3: BASIC reads ABS as the variable ABS: ABS needs a separator, such as a space, before it.");

        // AppleSoft finds THEN wherever it is spelled, so the same line is a jump there.
        BasicSource appleSoft = BasicSource.Analyze("10 IF A=1THEN 20\n20 END\n", BasicDialect.AppleSoft);
        appleSoft.Diagnostics.Should().BeEmpty();
        Lines(appleSoft).Should().Equal("0:20");
    }

    /// <summary>
    ///  Integer BASIC has one variable for a name: A and A(3) are one array, and A$ and A$(2,5) one string.
    /// </summary>
    [TestMethod]
    public void IntegerBasicArraysAndSubstringsAreTheirVariable()
    {
        const string Program = "10 DIM A(5), A$(10): A(1) = A: PRINT A$(2,5); A$\n";
        BasicSource source = BasicSource.Analyze(Program, BasicDialect.Integer);
        BasicSite[] variables = [.. source.Sites.Where(site => site.Kind == BasicSiteKind.Variable)];
        variables.Select(site => site.Key).Distinct().Should().Equal("A", "A$");
        source.References(variables[0]).Should().HaveCount(3);
        source.References(variables[1]).Should().HaveCount(3);
        BasicSource.Describe(variables[0], BasicDialect.Integer).Should().Be("integer array");
        BasicSource.Describe(variables[1], BasicDialect.Integer).Should().Be("string variable");
    }

    /// <summary>
    ///  Integer BASIC's GOTO takes an expression, so a number that starts one is not a line; its LIST range takes a
    ///  comma.
    /// </summary>
    [TestMethod]
    public void IntegerBasicLineReferences()
    {
        BasicSource source = BasicSource.Analyze(IntegerJumps, BasicDialect.Integer);
        Lines(source).Should().Equal("1:30", "1:10", "2:10", "2:20");
        source.Diagnostics.Select(diagnostic => $"{diagnostic.Line}: {diagnostic.Message}").Should().BeEmpty();
    }

    /// <summary>
    ///  Every reserved word of each dialect has help, and help has no words the dialects lack.
    /// </summary>
    /// <param name="name">The dialect.</param>
    [TestMethod]
    [DataRow("applesoft")]
    [DataRow("level2")]
    [DataRow("level1")]
    [DataRow("integer")]
    [DataRow("business")]
    [DataRow("colorbasic")]
    [DataRow("dragonbasic")]
    [DataRow("bbcbasic")]
    [DataRow("mbasic")]
    [DataRow("basic7")]
    [DataRow("atari")]
    [DataRow("msx")]
    [DataRow("spectrum")]
    [DataRow("zx81")]
    [DataRow("locomotive")]
    public void EveryKeywordHasHelp(string name)
    {
        // Business BASIC keeps its lists' placeholders empty.
        BasicDialect dialect = BasicDialect.FromName(name) ?? throw new AssertFailedException(name);
        IEnumerable<string> words = dialect.AllKeywords.Where(keyword => keyword.Length > 0);
        words.Where(keyword => BasicKeywordHelp.Describe(dialect, keyword) is null).Should().BeEmpty();
        BasicKeywordHelp.Markdown(dialect, "PRINT").Should().Contain("PRINT");
    }

    /// <summary>
    ///  Renumbering changes each line and each reference to it, and leaves a reference to a missing line.
    /// </summary>
    [TestMethod]
    public void RenumberingFollowsReferences()
    {
        (string? text, IReadOnlyList<BasicDiagnostic> diagnostics) = BasicRenumber.Renumber(AppleSoft, start: 1000, step: 5);
        // Renumbering keeps the source's line endings, which depend on how this file was checked out.
        string[] lines = text?.ReplaceLineEndings("\n").Split('\n') ?? throw new AssertFailedException("The text did not renumber.");
        lines[2].Should().Be("1005 SCORE = 0: GOSUB 1030");
        lines[4].Should().Be("1015 ON X GOTO 1000,1005,99");
        lines[5].Should().Be("1020 LIST 1000-1005: X = 1E+5");
        lines[7].Should().StartWith("1030 DEF FN");
        diagnostics.Should().ContainSingle().Which.Message.Should().Contain("no line 99");

        string? level2 = BasicRenumber.Renumber(Level2, start: 10, step: 10).Text?.ReplaceLineEndings("\n");
        level2?.Split('\n')[1].Should().Be("10 IF A THEN 20 ELSE 30");
        BasicRenumber.Renumber(AppleSoft, start: 63990, step: 10).Text.Should().BeNull();
    }

    // Each line reference as text line:number.
    private static IEnumerable<string> Lines(BasicSource source) =>
        source.Sites.Where(site => site.Kind == BasicSiteKind.LineReference).Select(site => $"{site.Line}:{site.Number}");
}
