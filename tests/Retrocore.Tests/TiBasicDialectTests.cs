// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The TI BASIC dialect against the SDK's build of TI BASIC, whose tables it follows, and its program files.
///  <see cref="Ti99RomTests"/> has it against TI BASIC on the console.
/// </summary>
[TestClass]
public sealed class TiBasicDialectTests
{
    private static BasicDialect Dialect => BasicDialect.TiBasic;

    /// <summary>
    ///  The dialect goes by its name, which a source can give.
    /// </summary>
    [TestMethod]
    public void IsNamed()
    {
        BasicDialect.FromName("TiBasic").Should().BeSameAs(Dialect);
        Dialect.Name.Should().Be("tibasic");
        BasicProgram.Parse("REM retrocore tibasic\n10 CALL CLEAR\n").Dialect.Should().BeSameAs(Dialect);
    }

    /// <summary>
    ///  The words and their tokens are those of the lists in TI BASIC's source.
    /// </summary>
    [TestMethod]
    public void WordsAreTheSourcesLists()
    {
        AssemblyResult source = Ti99SdkModules.AssembleBasic(
            Path.Join(AppContext.BaseDirectory, "Inputs", "Ti99", Ti99SdkModules.BasicSource));

        ReadOnlySpan<byte> grom = source.Sections[0].Bytes.Span;
        const int Origin = 0x2000;
        List<(string, byte)> words = [];
        for (int length = 1; length <= 10; length++)
        {
            for (int at = (int)source.Symbols[$"Words{length}"] - Origin; grom[at] != 0xFF; at += length + 1)
            {
                words.Add((Encoding.ASCII.GetString(grom.Slice(at, length)), grom[at + length]));
            }
        }

        TiBasicDialect.Words.ToArray().Should().Equal(words);
        foreach ((string word, byte token) in words)
        {
            if (token >= 0x80) { Dialect.Keyword(token).Should().Be(word); }
        }
    }

    /// <summary>
    ///  Lines become TI BASIC's tokens and come back as text that gives the same tokens.
    /// </summary>
    /// <param name="line">The line as typed, after its number.</param>
    /// <param name="tokens">Its tokens, in hexadecimal.</param>
    /// <param name="listed">The line the tokens give.</param>
    [TestMethod]
    [DataRow("REM X", "9A205820", "REM X")]
    [DataRow("goto 100", "86C90064", "GOTO 100")]
    [DataRow("PRINT \"a\"\"b\"", "9CC703612262", "PRINT \"a\"\"b\"")]
    [DataRow("CALL screen(12)", "9DC80653435245454EB7C8023132B6", "CALL SCREEN(12)")]
    [DataRow("ON X GOTO 10 , 20", "9B5886C9000AB3C8023230", "ON X GOTO 10 ,20")]
    [DataRow("DATA a b , c", "93C803612062B3C80163", "DATA a b,c")]
    [DataRow("IF A=1 THEN 20 ELSE 300", "8441BEC80131B0C9001481C9012C", "IF A=1 THEN 20 ELSE 300")]
    public void LinesBecomeTokensAndBack(string line, string tokens, string listed)
    {
        byte[] stored = Dialect.Tokenize(line);
        Convert.ToHexString(stored).Should().Be(tokens);
        Dialect.Detokenize(stored).Should().Be(listed);
        Dialect.Tokenize(listed).Should().Equal(stored);
    }

    /// <summary>
    ///  Bytes that no line gives come back escaped.
    /// </summary>
    /// <param name="tokens">The bytes, in hexadecimal.</param>
    [TestMethod]
    [DataRow("C7F5")]
    [DataRow("AA")]
    [DataRow("9AF8")]
    [DataRow("CB80")]
    public void OddBytesComeBack(string tokens)
    {
        byte[] stored = Convert.FromHexString(tokens);
        Dialect.Detokenize(stored).Should().Be(string.Concat(stored.Select(value => $"{{${value:X2}}}")));
    }

    /// <summary>
    ///  A line that is longer than the console's buffer is refused.
    /// </summary>
    [TestMethod]
    public void LongLineIsRefused()
    {
        string line = string.Concat(Enumerable.Repeat("A=1+", 30));
        ((Action)(() => Dialect.Tokenize(line))).Should().Throw<BasicSyntaxException>().WithMessage("*LINE TOO LONG*");
    }

    /// <summary>
    ///  A program file has SAVE's header, the table with its last line first, and the texts, and a sector's rest after
    ///  it isn't read.
    /// </summary>
    [TestMethod]
    public void ProgramFileIsSaves()
    {
        BasicProgram program = Parse("10 A=1\n20 END\n");
        byte[] image = program.ToImage();

        // The table to $3FF5 in the table, then END's text at $3FF7 and A=1's at $3FFA, each after its length
        Convert.ToHexString(image).Should().Be(
            "001B3FF53FEE3FFF" + "00143FF7000A3FFA" + "028B00" + "0641BEC8013100");

        BasicProgram.FromImage(Dialect, [.. image, .. new byte[100]]).ToText().Should().Be(program.ToText());
    }

    /// <summary>
    ///  A file whose header is not TI BASIC's, or that is cut off, is refused, and an empty program is a header.
    /// </summary>
    [TestMethod]
    public void BadFilesAreRefused()
    {
        byte[] image = Parse("10 A=1\n20 END\n").ToImage();
        Refuses(image[..6]);
        Refuses(image[..^1]);
        image[0] ^= 1;
        Refuses(image);

        byte[] empty = Parse("").ToImage();
        Convert.ToHexString(empty).Should().Be("00003FFF3FFF3FFF");
        BasicProgram.FromImage(Dialect, empty).Lines.Should().BeEmpty();

        static void Refuses(byte[] bytes) =>
            ((Action)(() => BasicProgram.FromImage(Dialect, bytes))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Labels stand for line numbers, and a colon does not start a statement.
    /// </summary>
    [TestMethod]
    public void LabelsStandForLines()
    {
        BasicProgram program = Parse("10 A=0\nagain:\nA=A+1\nPRINT A::A\nIF A<5 THEN again\nDATA goto again:REM\n");
        program.ToText().Should().Be("10 A=0\n20 A=A+1\n30 PRINT A::A\n40 IF A<5 THEN 20\n50 DATA goto again:REM\n");
    }

    /// <summary>
    ///  A name is whole, with TI BASIC's own letters, and the name after CALL is a subprogram's.
    /// </summary>
    [TestMethod]
    public void VariablesHaveWholeNames()
    {
        const string Text = "10 LONGER_NAME1=LONGER_NAME2+X@(1)\n20 CALL HCHAR(ROW,3,A$)\n30 RESTORE 10\n";
        BasicSource source = BasicSource.Analyze(Text, Dialect);
        source.Diagnostics.Should().BeEmpty();
        source.Sites.Where(site => site.Kind == BasicSiteKind.Variable)
            .Select(site => site.Name)
            .Should().Equal("LONGER_NAME1", "LONGER_NAME2", "X@", "ROW", "A$");
    }

    private static BasicProgram Parse(string text) =>
        BasicProgram.Parse(text, Dialect).Program ?? throw new AssertFailedException(text);
}
