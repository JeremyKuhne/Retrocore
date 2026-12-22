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
    [DataRow("PRINT \"A\" \"B\"", "9CC70141C70142", "PRINT \"A\" \"B\"")]
    [DataRow("PRINT 1E -5", "9CC8023145C2C80135", "PRINT 1E -5")]
    [DataRow("DATA AB{$20}", "93C803414220", "{$93}{$C8}{CTRL-C}{$41}{$42}{$20}")]
    [DataRow("REM AB{$43}", "9A20414243", "REM AB{$43}")]
    [DataRow("REM {$C7}{$20}", "9A20C720", "REM {$C7}{$20}")]
    [DataRow("PRINT \"{$22}\"", "9CC70122", "PRINT \"\"\"\"")]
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
    ///  Bytes that no line gives come back escaped, and give themselves again.
    /// </summary>
    /// <param name="tokens">The bytes, in hexadecimal.</param>
    [TestMethod]
    [DataRow("C7F5")]
    [DataRow("AA")]
    [DataRow("9A")]
    [DataRow("CB80")]
    public void OddBytesComeBack(string tokens)
    {
        byte[] stored = Convert.FromHexString(tokens);
        string escaped = string.Concat(stored.Select(value => $"{{${value:X2}}}"));
        Dialect.Detokenize(stored).Should().Be(escaped);
        Dialect.Tokenize(escaped).Should().Equal(stored);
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
    ///  A label can follow each word that a line number follows, right after a number too, and a name that has such a
    ///  word in it, or REM's or DATA's, is a name.
    /// </summary>
    [TestMethod]
    public void LabelsFollowTheWords()
    {
        BasicProgram program = Parse(
            "loop:\nGOTO_X=5\nIF MY_DATA=1THEN loop ELSE loop\nIF A=1.THEN loop\nBREAK loop,loop\nRESTORE loop\n"
                + "GO  SUB loop\nON X_REM GOTO loop,10\nX1THEN=5\n");

        program.ToText().Should().Be(
            "10 GOTO_X=5\n20 IF MY_DATA=1 THEN 10 ELSE 10\n30 IF A=1. THEN 10\n40 BREAK 10,10\n50 RESTORE 10\n"
                + "60 GO SUB 10\n70 ON X_REM GOTO 10,10\n80 X1THEN=5\n");
    }

    /// <summary>
    ///  Lines made of odd parts are refused or come back as text with the same tokens, and any can be analyzed.
    /// </summary>
    [TestMethod]
    public void OddLinesComeBackAndAreAnalyzed()
    {
        string[] parts =
        [
            "REM", "DATA", "CALL", "GOTO", "THEN", "GO", "TO", "SUB", "PRINT", "A", "B$", "X_", "10", "20", "0", ".",
            "1E", "E", "-", "+", ",", ",", ";", ":", "(", ")", "\"", "\"", "\"X\"", " ", " ", " ", "!", "#", "{{",
            "{$22}", "{$20}", "{$C7}", "{$C8}", "{$C9}", "{$9A}", "{$00}", "{$FF}", "{CTRL-A}"
        ];

        Random random = new(99);
        for (int count = 0; count < 20_000; count++)
        {
            string line = string.Concat(random.GetItems(parts, random.Next(1, 9)));
            BasicSource.Analyze($"10 {line}\n20 END\n", Dialect).Should().NotBeNull();
            byte[] tokens;
            try
            {
                tokens = Dialect.Tokenize(line);
            }
            catch (BasicSyntaxException)
            {
                continue;
            }

            string source = Dialect.Detokenize(tokens);
            Dialect.Tokenize(source).Should().Equal(tokens, $"{line} comes back as {source}");
        }
    }

    /// <summary>
    ///  A list of lines ends at a space, and a number after it is no line's.
    /// </summary>
    /// <param name="line">The line.</param>
    [TestMethod]
    [DataRow("10 ON X GOTO 10 ,20")]
    [DataRow("10 GOTO 10 20")]
    public void ListOfLinesEndsAtASpace(string line) =>
        BasicSource.Analyze(line, Dialect).Sites
            .Where(site => site.Kind == BasicSiteKind.LineReference)
            .Select(site => site.Number)
            .Should().Equal(10);

    /// <summary>
    ///  In memory a line's address is its first token's, wherever its text is.
    /// </summary>
    [TestMethod]
    public void LinesAreAtTheirTokens()
    {
        byte[] bytes = new byte[0x10000];
        bytes[TiBasicDialect.MemoryTop] = 0x3F;
        bytes[TiBasicDialect.MemoryTop + 1] = 0xFF;
        DelegateBasicMemory memory = new(
            address => bytes[address],
            (address, value) => bytes[address] = value,
            bigEndian: true);

        Parse("10 A=1\n20 END\n").Write(memory);
        IReadOnlyDictionary<int, int> lines = Dialect.LineAddresses(memory) ?? new Dictionary<int, int>();
        lines.Should().HaveCount(2);
        bytes[lines[10] + Dialect.LineHeader].Should().Be((byte)'A');
        bytes[lines[20] + Dialect.LineHeader].Should().Be(0x8B);
    }

    /// <summary>
    ///  A line's number is 1 to 32767, also when the text leaves it out.
    /// </summary>
    [TestMethod]
    public void LineNumbersStartAtOne()
    {
        Parse("CALL CLEAR\n10 END\n").Lines[0].Number.Should().Be(1);
        BasicProgram.Parse("CALL CLEAR\n1 END\n", Dialect).Program.Should().BeNull();
        BasicProgram.Parse("0 END\n", Dialect).Program.Should().BeNull();
        BasicProgram.Parse("32768 END\n", Dialect).Program.Should().BeNull();
        BasicRenumber.Renumber("10 END\n", start: 0, step: 10, Dialect).Text.Should().BeNull();
    }

    /// <summary>
    ///  A program fills the memory down to the value stack's 64 bytes, and not beyond.
    /// </summary>
    [TestMethod]
    public void ProgramFitsTheMemory()
    {
        // The table and the texts of two lines take 18 bytes, and $0737 is the lowest that MakeRoom leaves.
        BasicProgram program = Parse("10 A=1\n20 END\n");
        program.ToImage(0x0737 + 17).Length.Should().Be(8 + 18);
        ((Action)(() => program.ToImage(0x0737 + 16))).Should().Throw<InvalidOperationException>();
        ((Action)(() => program.ToImage(0x4000))).Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Escaped bytes don't trouble the editor's analysis, wherever they are.
    /// </summary>
    /// <param name="line">The line.</param>
    [TestMethod]
    [DataRow("10 REM {$C7}")]
    [DataRow("10 REM {$C9}")]
    [DataRow("10 {$C7}")]
    [DataRow("10 {$C9}")]
    [DataRow("10 {$C9}{$00}{$0A}")]
    [DataRow("10 PRINT \"{$C7}")]
    [DataRow("10 DATA {$C8}")]
    [DataRow("10 A={$9A}!{$C7}")]
    [DataRow("10 PRINT 5E")]
    [DataRow("10 CALL A{$86}10")]
    [DataRow("10 PRINT \"{$22}E\"")]
    [DataRow("10 PRINT \"A{$22}E\"!")]
    public void EscapedBytesAreAnalyzed(string line) =>
        BasicSource.Analyze(line, Dialect).Sites
            .Should().NotContain(site => site.Kind == BasicSiteKind.LineReference || site.Name == "E");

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
