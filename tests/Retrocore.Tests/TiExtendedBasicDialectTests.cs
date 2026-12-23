// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Basic;

namespace Retrocore.Tests;

/// <summary>
///  Tests for TI Extended BASIC's tokens, listing and program storage. The expected bytes are the cartridge's.
/// </summary>
[TestClass]
public sealed class TiExtendedBasicDialectTests
{
    private static BasicDialect Dialect => BasicDialect.TiExtendedBasic;

    /// <summary>
    ///  The dialect has its names, and TI BASIC keeps its own.
    /// </summary>
    [TestMethod]
    public void DialectHasItsNames()
    {
        BasicDialect.FromName("TiExtendedBasic").Should().BeSameAs(Dialect);
        BasicDialect.FromName("tixb").Should().BeSameAs(Dialect);
        BasicDialect.FromName("tibasic").Should().BeSameAs(BasicDialect.TiBasic);
        BasicProgram.Parse("REM retrocore tiextendedbasic\n10 CALL CLEAR :: END\n").Dialect.Should().BeSameAs(Dialect);
        BasicDialect.TiBasic.HasKeyword("LINPUT").Should().BeFalse();
        Dialect.HasKeyword("LINPUT").Should().BeTrue();
    }

    /// <summary>
    ///  Lines become the cartridge's tokens, list as it lists them, and come back as text that gives the tokens again.
    /// </summary>
    /// <param name="line">The line as typed, after its number.</param>
    /// <param name="tokens">The tokens the cartridge stores, in hexadecimal.</param>
    /// <param name="listed">What LIST shows after the line's number and a space.</param>
    [TestMethod]
    [DataRow("REM a :: b", "9A2061203A3A2062", "REM a :: b")]
    [DataRow("! tail  alone  ", "83207461696C2020616C6F6E65", "! tail  alone")]
    [DataRow("PRINT 1::PRINT 2 ! two", "9CC80131829CC80132832074776F", "PRINT 1 :: PRINT 2 ! two")]
    [DataRow("A!=1", "41833D31", "A !=1")]
    [DataRow("IF A THEN 10 ELSE 20!x", "8441B0C9000A81C900148378", "IF A THEN 10 ELSE 20 !x")]
    [DataRow(
        "IF A>B AND NOT C OR D XOR E THEN X=1 ELSE Y=2",
        "8441C042BBBD43BA44BC45B058BEC801318159BEC80132",
        "IF A>B AND NOT C OR D XOR E THEN X=1 ELSE Y=2")]
    [DataRow("DATA a!b :: c", "93C808612162203A3A2063", "DATA a!b :: c")]
    [DataRow("DATA \"A\" ,B", "93C70141B3C80142", "DATA \"A\",B")]
    [DataRow("IMAGE \"a, \"\"b\"\" c\"  ", "A3C708612C202262222063", "IMAGE \"a, \"\"b\"\" c\"")]
    [DataRow("IMAGE   two, words  ", "A3C80A74776F2C20776F726473", "IMAGE two, words")]
    [DataRow("call sub1 :: x=1", "9DC804535542318258BEC80131", "CALL SUB1 :: X=1")]
    [DataRow("SUB  A B", "A1C8014142", "SUB A B")]
    [DataRow("GO SUB 10", "85A1C9000A", "GO SUB 10")]
    [DataRow("GO TO 10,20", "85B1C9000AB3C90014", "GO TO 10,20")]
    [DataRow("GOTO 10 20", "86C9000AC90014", "GOTO 10 20")]
    [DataRow("GOTO 10.20", "86C9000AC8032E3230", "GOTO 10 .20")]
    [DataRow("GOTO A,20", "8641B3C8023230", "GOTO A,20")]
    [DataRow("GOTO \"A\"20", "86C70141C90014", "GOTO \"A\" 20")]
    [DataRow("FOR I=1 TO 10", "8C49BEC80131B1C8023130", "FOR I=1 TO 10")]
    [DataRow("ON ERROR 200", "9BA5C900C8", "ON ERROR 200")]
    [DataRow("PRINT USING 120:X", "9CEDC90078B558", "PRINT USING 120:X")]
    [DataRow("USING=1", "EDBEC80131", "USING =1")]
    [DataRow("RUN 100", "A9C90064", "RUN 100")]
    [DataRow("RETURN 12", "88C9000C", "RETURN 12")]
    [DataRow("RETURN NEXT", "8896", "RETURN NEXT")]
    [DataRow("RESTORE 60::RESTORE #1", "94C9003C8294FDC80131", "RESTORE 60 :: RESTORE #1")]
    [DataRow("PRINT:::1", "9C82B5C80131", "PRINT :: :1")]
    [DataRow("PRINT:: ::1", "9C8282C80131", "PRINT :: :: 1")]
    [DataRow("DIM A(3)::RANDOMIZE", "8A41B7C80133B68295", "DIM A(3):: RANDOMIZE")]
    [DataRow("PRINT A: :: B", "9C41B58242", "PRINT A: :: B")]
    [DataRow("PRINT A: :B", "9C41B5B542", "PRINT A: :B")]
    [DataRow("X12=3X", "583132BEC8013358", "X12=3 X")]
    [DataRow("PRINT 5E*3", "9CC80435452A33", "PRINT 5E*3")]
    [DataRow("X=0E+5E-3", "58BEC80730452B35452D33", "X=0E+5E-3")]
    [DataRow("GOTO00010", "474F544F3030303130", "GOTO00010")]
    [DataRow("GOTO 65537", "86C90001", "GOTO 1")]
    public void LinesBecomeTokensAndBack(string line, string tokens, string listed)
    {
        byte[] stored = Dialect.Tokenize(line);
        Convert.ToHexString(stored).Should().Be(tokens);
        List(stored).Should().Be($" {listed}");
        Dialect.Detokenize(stored).Should().Be(listed);
        Dialect.Tokenize(listed).Should().Equal(stored);
    }

    /// <summary>
    ///  Text gets the spaces that LIST leaves out where the tokens would change without them, and a remark that no
    ///  typed line gives comes back escaped.
    /// </summary>
    /// <param name="line">The line as typed, after its number.</param>
    /// <param name="source">The text its tokens give.</param>
    /// <param name="listed">What LIST shows after the line's number and a space.</param>
    [TestMethod]
    [DataRow("PRINT \"A\" \"B\"", "PRINT \"A\" \"B\"", "PRINT \"A\"\"B\"")]
    [DataRow("PRINT 1E -5", "PRINT 1E -5", "PRINT 1E-5")]
    [DataRow("PRINT 1E *5", "PRINT 1E *5", "PRINT 1E*5")]
    [DataRow("REM a{$20}", "{$9A}{$20}{$61}{$20}", "REM a ")]
    public void TextKeepsTheSpacesTokensNeed(string line, string source, string listed)
    {
        byte[] stored = Dialect.Tokenize(line);
        Dialect.Detokenize(stored).Should().Be(source);
        Dialect.Tokenize(source).Should().Equal(stored);
        List(stored).Should().Be($" {listed}");
    }

    /// <summary>
    ///  A line that starts with a brace has it as a variable, as the cartridge does, but only there.
    /// </summary>
    [TestMethod]
    public void BraceAtTheStartIsAVariable()
    {
        Convert.ToHexString(Dialect.Tokenize("}=1")).Should().Be("7DBEC80131");
        Refusal("A=}").Should().Be("UNRECOGNIZED CHARACTER");
    }

    /// <summary>
    ///  Lines the cartridge refuses are refused with its message.
    /// </summary>
    /// <param name="line">The line as typed, after its number.</param>
    /// <param name="message">What the cartridge says.</param>
    [TestMethod]
    [DataRow("A=B  C", "SYNTAX ERROR")]
    [DataRow("A 1 B", "SYNTAX ERROR")]
    [DataRow("PRINT A$B$", "SYNTAX ERROR")]
    [DataRow("PRINT 5EE", "SYNTAX ERROR")]
    [DataRow("X=1::DATA 1", "SYNTAX ERROR")]
    [DataRow("IMAGE \"A\",B", "SYNTAX ERROR")]
    [DataRow("DATA \"A\"B", "SYNTAX ERROR")]
    [DataRow("CALL", "SYNTAX ERROR")]
    [DataRow("CALL 1", "SYNTAX ERROR")]
    [DataRow("PRINT \"OPEN", "UNMATCHED QUOTES")]
    [DataRow("X=LIST", "COMMAND ILLEGAL IN PROGRAM")]
    [DataRow("MERGE", "COMMAND ILLEGAL IN PROGRAM")]
    [DataRow("ABCDEFGHIJKLMNOP=1", "NAME TOO LONG")]
    [DataRow("ABCDEFGHIJKLMNO$=\"A\"", "NAME TOO LONG")]
    [DataRow("GOTO 0", "BAD LINE NUMBER")]
    [DataRow("GOTO 32768", "BAD LINE NUMBER")]
    [DataRow("X=1%2", "UNRECOGNIZED CHARACTER")]
    [DataRow("call Key$", "UNRECOGNIZED CHARACTER")]
    public void RefusedLinesHaveTheCartridgesMessage(string line, string message) =>
        Refusal(line).Should().Be(message);

    /// <summary>
    ///  A line's tokens fill the cartridge's buffer, and not beyond.
    /// </summary>
    [TestMethod]
    public void LongLineIsRefused()
    {
        Dialect.Tokenize($"!{new string('x', 157)}").Length.Should().Be(158);
        Refusal($"!{new string('x', 158)}").Should().Be("LINE TOO LONG");
    }

    /// <summary>
    ///  Without the 32K memory expansion the program ends at VDP RAM's end, and with it at $FFE7.
    /// </summary>
    /// <param name="expansion">What the console has for the expansion's last address, or 0.</param>
    /// <param name="table">Where the line number table starts.</param>
    [TestMethod]
    [DataRow(0, 0x3FEB)]
    [DataRow(0xFFE7, 0xFFD3)]
    public void ProgramGoesWhereTheMemoryIs(int expansion, int table)
    {
        byte[] bytes = new byte[0x10000];
        DelegateBasicMemory memory = new(
            address => bytes[address],
            (address, value) => bytes[address] = value,
            bigEndian: true);

        BasicProgram.WriteWord(memory, TiBasicDialect.MemoryTop, 0x3FFF);
        BasicProgram.WriteWord(memory, TiExtendedBasicDialect.ExpansionTop, expansion);
        BasicProgram program = Parse("10 A=2\n20 PRINT A :: STOP\n");
        program.Write(memory);
        BasicProgram.Word(memory, TiBasicDialect.FirstLine).Should().Be(table);
        BasicProgram.Word(memory, TiBasicDialect.LastLine).Should().Be(table + 7);
        int free = BasicProgram.Word(memory, TiBasicDialect.FreeEnd);
        free.Should().Be(expansion == 0 ? table - 1 : 0x3FFF);
        BasicProgram.Word(memory, TiExtendedBasicDialect.ExpansionFreeEnd).Should().Be(expansion == 0 ? 0 : table - 1);

        // BREAK marks a line's number.
        bytes[table].Should().Be(0);
        bytes[table] = 0x80;
        BasicProgram.Read(Dialect, memory).ToText().Should().Be(program.ToText());
        IReadOnlyDictionary<int, int> lines = Dialect.LineAddresses(memory) ?? new Dictionary<int, int>();
        bytes[lines[20]].Should().Be(0x9C);
        BasicProgram.Parse("", Dialect).Program?.Write(memory);
        BasicProgram.Read(Dialect, memory).Lines.Should().BeEmpty();
    }

    /// <summary>
    ///  SAVE's file is TI BASIC's, and a protected one, whose first word is negated, is read too.
    /// </summary>
    [TestMethod]
    public void SavedProgramsAreRead()
    {
        // What the cartridge saved with a disk controller fitted, whose buffers are above the program
        const string Saved = "007F37C337BC37D7001437C5000A37D00A9CC701418286C9001400089A2068656C6C6F00";
        const string Text = "10 REM hello\n20 PRINT \"A\" :: GOTO 20\n";
        byte[] file = Convert.FromHexString(Saved);
        BasicProgram.FromImage(Dialect, file).ToText().Should().Be(Text);
        Parse(Text).ToImage(0x37D7).Should().Equal(file);
        file[0] = 0xFF;
        file[1] = 0x81;
        BasicProgram.FromImage(Dialect, file).ToText().Should().Be(Text);
        ((Action)(() => BasicProgram.FromImage(BasicDialect.TiBasic, file))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A line's statements, its variables, its jumps and its remarks are found.
    /// </summary>
    [TestMethod]
    public void LinesAreAnalyzed()
    {
        const string Text = "10 ON ERROR 40 :: CALL SHOW(A$) :: B=1 ! C=GOTO 90\n"
            + "20 IF B THEN PRINT USING 50:B ELSE RETURN 10\n"
            + "30 GOTO 40 10 :: SUBEXIT\n"
            + "40 END\n"
            + "50 IMAGE ### GOTO 90 :: D=1\n"
            + "60 SUB SHOW(X$)\n"
            + "70 SUBEND\n";

        BasicSource source = BasicSource.Analyze(Text, Dialect);
        source.Diagnostics.Should().BeEmpty();
        source.Sites.Where(site => site.Kind == BasicSiteKind.LineReference)
            .Select(site => site.Number)
            .Should().Equal(40, 50, 10, 40);

        source.Sites.Where(site => site.Kind == BasicSiteKind.Variable)
            .Select(site => $"{site.Line}:{site.Start} {site.Name}")
            .Should().Equal("0:28 A$", "0:35 B", "1:6 B", "1:28 B", "5:12 X$");

        IEnumerable<BasicStatement> statements = source.LineNumbered(10)?.Statements ?? [];
        statements.Select(statement => $"{statement.Offset}:{statement.Column}").Should().Equal("0:3", "6:18", "18:35");
    }

    /// <summary>
    ///  A label can stand for a line's number where Extended BASIC takes one, and SUB alone takes none.
    /// </summary>
    [TestMethod]
    public void LabelsAreLineNumbers()
    {
        const string Text = "failed:\n10 END\nform:\n20 IMAGE #\n30 ON ERROR failed :: PRINT USING form:1 ! GOTO x\n"
            + "40 SUB failed\n50 GO SUB form\n60 IF A THEN failed ! B\n70 RETURN form!\n";

        BasicProgram program = Parse(Text);
        Dialect.Detokenize(program.Lines[2].Tokens.Span).Should().Be("ON ERROR 10 :: PRINT USING 20:1 ! GOTO x");
        Dialect.Detokenize(program.Lines[3].Tokens.Span).Should().Be("SUB FAILED");
        Dialect.Detokenize(program.Lines[4].Tokens.Span).Should().Be("GO SUB 20");
        Dialect.Detokenize(program.Lines[5].Tokens.Span).Should().Be("IF A THEN 10 ! B");
        Dialect.Detokenize(program.Lines[6].Tokens.Span).Should().Be("RETURN 20 !");
    }

    /// <summary>
    ///  Expressions have the values the cartridge gives them, as <c>Ti99RomTests</c> compares, or are refused.
    /// </summary>
    /// <param name="expression">The expression.</param>
    /// <param name="value">Its value, or null when Extended BASIC refuses it.</param>
    [TestMethod]
    [DataRow("1 OR 6 AND 3", "3")]
    [DataRow("5 XOR 3 AND 1", "0")]
    [DataRow("NOT 0", "-1")]
    [DataRow("NOT 3 AND 6", "4")]
    [DataRow("MAX(3,-5)-MIN(3,-5)", "8")]
    [DataRow("PI", "3.141592654")]
    [DataRow("RPT$(\"AB\",3)", "\"ABABAB\"")]
    [DataRow("1 ! A REMARK", "1")]
    [DataRow("\"A\" AND 1", null)]
    [DataRow("40000 OR 1", null)]
    [DataRow("RPT$(\"A\",-1)", null)]
    [DataRow("REC(1)", null)]
    public void ExpressionsHaveTheCartridgesValues(string expression, string? value)
    {
        byte[] memory = new byte[0x10000];
        DelegateBasicMemory bytes = new(address => memory[address], (address, set) => memory[address] = set);
        BasicEvaluator evaluator = new(Dialect, bytes);
        if (value is null)
        {
            evaluator.Invoking(of => of.Evaluate(expression)).Should().Throw<FormatException>();
            return;
        }

        evaluator.Format(evaluator.Evaluate(expression)).Should().Be(value);
    }

    private static string Refusal(string line) =>
        ((Func<byte[]>)(() => Dialect.Tokenize(line))).Should().Throw<BasicSyntaxException>()
            .Which.Message["TI Extended BASIC says ".Length..].TrimEnd('.');

    private static string List(ReadOnlySpan<byte> line) =>
        Encoding.ASCII.GetString(TiExtendedBasicListing.List(line) ?? []);

    private static BasicProgram Parse(string text) =>
        BasicProgram.Parse(text, Dialect).Program ?? throw new AssertFailedException(text);
}
