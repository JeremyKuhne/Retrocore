// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;
using Retrocore.Basic;
using Retrocore.Media.Sinclair;

namespace Retrocore.Tests;

/// <summary>
///  Tests Spectrum BASIC's numbers, lines, variables and expressions, against what the 48K's own ROM makes of them.
/// </summary>
[TestClass]
public class SpectrumBasicTests
{
    // The calculator's operations.
    private const byte Subtract = 0x03;
    private const byte Multiply = 0x04;
    private const byte Divide = 0x05;
    private const byte Add = 0x0F;
    private const byte Int = 0x27;

    // RND, the 48K's first token.
    private const byte FirstWord = 0xA5;

    private static readonly string[] s_lines =
    [
        "PRINT \"HELLO\": GO TO 10",
        "print a$;b,c'd",
        "goto 10: go sub 20: gosub 30: Go  To 40",
        "FOR i=1 TO 10 STEP 2: NEXT i",
        "IF a=1 THEN PRINT \"yes\": GO TO 100",
        "IF a<=1 AND b>=2 OR c<>3 THEN STOP",
        "LET total=score+fort: LET a1b2=3: LET my name=4",
        "LET a = 1 : LET b = 2",
        "LET a=.5: LET b=1.5: LET c=100000: LET d=65535: LET e=65536: LET f=0.1",
        "LET a=1e5: LET b=1E-5: LET c=1.5e+10: LET d=1e38: LET e=1e-39",
        "LET a=BIN 1010: LET b=BIN 1111111111111111: LET c=BIN",
        "LET a=1. 2 3 : LET b=1.5 e - 3 : LET c=. 5",
        "DEF FN a(x)=x*x: DEF FN b$(a$,b)=a$(b TO): DEF FN c()=1",
        "DEF FN a( x , y$ )=x: PRINT FN a(1,\"b\")",
        "DATA 1,\"two\",3+4,a$: READ a,b$,c(1): RESTORE 10",
        "DIM a(10,2): DIM b$(5): LET a(1,2)=3: LET b$(2 TO 3)=\"xy\"",
        "PRINT AT 1,2;INK 3;PAPER 4;FLASH 1;\"a\";TAB 5;\"b\"",
        "PRINT a$(TO 3);a$(2 TO);a$(TO);a$(1)",
        "PRINT CHR$ 65;STR$ 1;LEN a$;CODE \"a\";VAL \"1+2\";VAL$ \"a$\"",
        "PRINT SIN 1+COS 1*TAN 1/ASN 1-ACS 1;ATN 1;LN 1;EXP 1;INT 1;SQR 1;SGN 1;ABS 1;NOT 1;PI;RND",
        "PRINT PEEK 1;IN 2;USR 3;USR \"a\";POINT (1,2);SCREEN$ (1,2);ATTR (1,2);INKEY$",
        "PLOT 1,2: DRAW 3,4: DRAW 5,6,7: CIRCLE 1,2,3: BEEP 1,2: BORDER 1: PAUSE 0: POKE 1,2: OUT 3,4",
        "OPEN #4,\"k\": CLOSE #4: PRINT #1;\"a\": INPUT \"x\";a;LINE b$: LIST 10: LLIST : COPY : LPRINT 1",
        "SAVE \"a\" LINE 10: SAVE \"b\" CODE 1,2: SAVE \"c\" DATA a(): LOAD \"d\"SCREEN$ : VERIFY \"\": MERGE \"\"",
        "RANDOMIZE : RANDOMIZE USR 32768: CLEAR 30000: CLS : NEW : RUN 10: CONTINUE : RETURN",
        "INK 1: PAPER 2: FLASH 0: BRIGHT 1: INVERSE 0: OVER 1",
        "REM GO TO 10 print 1.5 \"x",
        "PRINT \"a\"\"b\": PRINT \"10 GO TO\"",
        "PRINT -1;+2;- - 3;2^-1;2^3",
        "LET a$=\"\": LET a$(1)=\"x\"",
        ":::",
        "",
        "PRINT 1:REM",
        "FORMAT \"m\": CAT : MOVE \"a\",\"b\": ERASE \"c\"",
        "PRINT 99999999999;123456789;4294967296;0.00001;.000001234;12345.678",
        "LET x=y",
        "IF a>1e5THEN STOP",
        "DATA 34,58: GO TO 20"
    ];

    // Expressions whose values and errors have to be the ROM's.
    private static readonly string[] s_expressions =
    [
        "1+2*3", "7/2", "1/3", ".1+.2", ".1+.2=.3", "2+2=4", "-2+3", "-3*2", "10-20", "65535+1", "65535+65535", "-65535-1",
        "200*200", "300*300", "100000*100000", "1e38*10", "1/0", "0/5", "1e-39*1e-3", "1.5*2", "(1+2)*3", "((4))",
        "a", "A", "alpha", "AL pha", "a*alpha", "z1", "b$", "b$+\"X\"", "LEN b$", "b$(1)", "b$(2 TO 3)", "b$(TO 2)", "b$(4 TO)",
        "b$(TO)", "b$(3 TO 2)", "b$(0)", "b$(6)", "b$(1 TO 6)", "b$(9 TO 8)", "b$(2 TO 4)(2)", "\"HELLO\"(2)", "\"abc\"(2 TO)",
        "c(1,1)", "c(2,3)", "c(3,1)", "c(1)", "c(0,1)", "d$(1)", "d$(2)", "d$(2,1)", "d$(2,1 TO 2)", "d$(2)(1)", "d$(3)", "d$",
        "e$", "e$(1)", "e$(2 TO)", "nothing", "n$", "x(1)",
        "NOT 5", "NOT 0", "NOT a=1", "5 AND 3", "5 AND 0", "0 OR 0", "5 OR 0", "0 OR 3", "\"a\" AND 1", "\"a\" AND 0", "1=1", "1=2",
        "1<2", "2<=2", "1>=2", "1<>2", "3>2>1", "\"A\"<\"B\"", "\"AB\"=\"A\"", "\"AB\">\"A\"", "\"\"<\"A\"", "\"a\"<>\"a\"",
        "\"b\">=\"a\"", "\"a\"<=\"a\"", "INT 2.5", "INT -2.5", "INT -0.1", "INT 70000.5", "INT -3", "ABS -3", "ABS -3.5", "SGN -3", "SGN 0",
        "SGN 2.5", "SQR 9", "SQR 2", "SQR -1", "SIN 1", "COS 1", "TAN 1", "ATN 1*4", "ASN 1", "ACS 0", "ASN 2", "EXP 1", "EXP 100", "LN 10",
        "LN 0", "PI", "2^10", "2^.5", "2^-1", "-2^2", "0^0", "0^2", "0^-1", "(-2)^2",
        "VAL \"12\"", "VAL \"1.5E3\"", "VAL \"a+1\"", "VAL \"\"", "VAL \"x y z\"", "VAL b$", "VAL$ \"b$\"", "VAL$ \"1\"", "VAL \"b$\"",
        "STR$ 5", "STR$ -5", "STR$ 1.5", "STR$ 1e10", "CHR$ 65", "CHR$ 256", "CHR$ -1", "CHR$ 65.5", "CHR$ 65.4", "CODE \"A\"", "CODE \"\"",
        "LEN \"\"", "PEEK 0", "PEEK 1", "PEEK 65536", "PEEK 23755", "BIN 101", "BIN 10+1", "\"a\"\"b\"", "\"\"", "1+\"A\"", "\"A\"+1", "\"A\"-\"B\"",
        "2+", "(2", ")", "-\"a\"", "+5", "--5", "2*-3", "NOT NOT 1", "INT 2.7+1", "SIN 0", "-1+2", "-INT 2.5", "LEN b$+1", "STR$ 1+\"x\"",
        "FN s(3)", "FN t$(\"ab\",2)", "FN u()", "FN s(1,2)", "FN s(\"a\")", "FN v(1)", "FN w(2)", "FN s(FN s(2))", "FN t$(b$,LEN b$)",
        "FN x(1,FN x(2,3))", "FN y(2)", "FN z(1,2)", "FN t$(\"abc\",1)(2)", "FN u(1)", "FN s()", "FN s(1", "FN x(1)", "FN x(1,\"a\")", "CHR$ 65(1)", "STR$ 12(1)",
        "(\"abc\")(2)", "VAL$ \"b$\"(1 TO 2)", "VAL$ \"\"\"abc\"\"\"(2)", "VAL \"PI\"", "VAL \"SIN 1\"", "VAL \"{$C4} 101\"", "VAL \"{$A7}*2\"", "+++5", "LEN +\"ab\"", "-+3",
        "1e2OR 0", "1.5e1AND 1", "VAL \"1+\"", "VAL \"1e99\"", "VAL \".E5\"", "VAL \"1.E2\"", "VAL$ (\"\"\"a\"+CHR$ 13+\"b\"\"\")",
        "FN q()", "FN r()", "VAL (\"1\"+CHR$ 13+\".\")"
    ];

    // What the ROM works out from a series, whose last digits can be off.
    private static readonly string[] s_series = ["SIN", "COS", "TAN", "ASN", "ACS", "ATN", "LN", "EXP", "SQR", "^"];

    private static readonly string[] s_program =
    [
        "10 DEF FN s(x)=x*x+a: DEF FN t$(a$,b)=a$(b TO)",
        "20 DEF FN u()=a: DEF FN w(x)=FN s(x)+x",
        "30 DEF FN x(x,y)=x*10+y: DEF FN y(c)=c(c,c+1)+c: DEF FN z(a,a)=a",
        "40 REM {$3A}{$CE}q()={$A7}",
        "50 DEF FN q()=1",
        "60 {$10}{$02}DEF FN r()=2"
    ];

    /// <summary>
    ///  Arithmetic gives the ROM's numbers, bit for bit, and its errors.
    /// </summary>
    [TestMethod]
    public void ArithmeticIsTheRoms()
    {
        SpectrumRomBasic rom = new();
        List<string> wrong = [];
        Random random = new(48);
        for (int count = 0; count < 3000 && wrong.Count < 20; count++)
        {
            SpectrumNumber left = SpectrumNumber.Read(Number(random));
            SpectrumNumber right = SpectrumNumber.Read(Number(random));

            // Numbers close to each other, whose difference loses its first bits.
            if (count % 5 == 0)
            {
                byte[] near = left.ToBytes();
                near[random.Next(1, 5)] ^= (byte)(1 << random.Next(8));
                right = near[0] == 0 ? SpectrumNumber.FromDouble(left.Value + 1) : SpectrumNumber.Read(near);
            }

            Compare(Add, "+", () => left + right);
            Compare(Subtract, "-", () => left - right);
            Compare(Multiply, "*", () => left * right);
            Compare(Divide, "/", () => left / right);
            Compare(Int, "INT", () => right.Floor());

            void Compare(byte operation, string name, Func<SpectrumNumber> work)
            {
                string expected = Hex(rom.Calculate(operation, left.ToBytes(), right.ToBytes()));
                string here;
                try
                {
                    here = Hex(work().ToBytes());
                }
                catch (OverflowException)
                {
                    here = "error";
                }

                if (here != expected)
                {
                    wrong.Add($"{Hex(left.ToBytes())} {name} {Hex(right.ToBytes())}: ROM {expected}, here {here}");
                }
            }
        }

        string.Join('\n', wrong).Should().BeEmpty();
    }

    /// <summary>
    ///  A number mark in a string or a remark is a character like any other, as in machine code after a REM.
    /// </summary>
    [TestMethod]
    public void ANumberMarkInTextHidesNothing()
    {
        const string Text = "10 REM {CTRL-N}ABCDEF\n20 PRINT \"{CTRL-N}\": PRINT a\n";
        BasicProgram program = BasicProgram.Parse(Text, BasicDialect.Spectrum).Program
            ?? throw new AssertFailedException("It has an error.");

        program.ToText().Should().Be(Text);
    }

    /// <summary>
    ///  Numbers are written as PRINT writes them, and read from text as the ROM reads them.
    /// </summary>
    [TestMethod]
    public void NumbersAreWrittenAndReadAsTheRoms()
    {
        SpectrumRomBasic rom = new();
        List<string> wrong = [];
        Random random = new(16);
        for (int count = 0; count < 2000 && wrong.Count < 20; count++)
        {
            byte[] number = Number(random);
            string printed = rom.Print(number);
            string here = SpectrumNumber.Read(number).ToString();
            if (here != printed) { wrong.Add($"{Hex(number)}: PRINT {printed}, here {here}"); }

            string text = Text(random);
            byte[]? line = rom.Check([.. BasicDialect.Spectrum.Tokenize("PRINT"), .. Encoding.ASCII.GetBytes(text)]);
            string read = line is null ? "error" : Hex(line[^5..]);
            string made;
            try
            {
                made = Hex(SpectrumNumber.Parse(text).ToBytes());
            }
            catch (Exception exception) when (exception is FormatException or OverflowException)
            {
                made = "error";
            }

            if (made != read) { wrong.Add($"{text}: ROM {read}, here {made}"); }
        }

        string.Join('\n', wrong).Should().BeEmpty();
    }

    /// <summary>
    ///  Lines get the values the ROM puts in them when they are typed, are listed as LIST does, and read back as they were.
    /// </summary>
    [TestMethod]
    public void LinesAreTheRoms()
    {
        SpectrumRomBasic rom = new();
        List<string> wrong = [];
        foreach (string line in s_lines)
        {
            byte[] made = BasicDialect.Spectrum.Tokenize(line);
            byte[]? stored = rom.Check(WithoutValues(made));
            if (stored is not null && Hex(stored) != Hex(WithRomArguments(made, stored)))
            {
                wrong.Add($"{line}\n  ROM  {Hex(stored)}\n  here {Hex(made)}");
            }
            else if (stored is null)
            {
                wrong.Add($"{line}: the ROM refuses it");
            }

            // None of them needs an escape, which a listing that didn't read back would have.
            if (BasicDialect.Spectrum.Detokenize(made).Contains('{', StringComparison.Ordinal))
            {
                wrong.Add($"{line}: escaped");
            }

            CompareListing(rom, made, wrong);
        }

        string.Join('\n', wrong).Should().BeEmpty();
    }

    /// <summary>
    ///  The programs on real tapes list as the ROM lists them, and come back from their text byte for byte.
    /// </summary>
    [TestMethod]
    public void TapeProgramsComeBackFromTheirText()
    {
        SpectrumRomBasic rom = new();
        List<string> wrong = [];
        int programs = 0;
        int whole = 0;
        foreach ((string name, byte[] image) in SpectrumTapeTests.TapesOrSkip())
        {
            foreach (BasicProgram program in Programs(image))
            {
                // Some programs repeat a line's number, or have them out of order, to be hard to change. Their text
                // reads as another program, as it would for any BASIC.
                programs++;
                int[] numbers = [.. program.Lines.Select(line => line.Number)];
                if (numbers.Zip(numbers.Skip(1)).Any(pair => pair.First >= pair.Second)) { continue; }
                whole++;
                string text = program.ToText();
                BasicParseResult again = BasicProgram.Parse(text, BasicDialect.Spectrum);
                if (again.Program is not { } parsed || !parsed.ToImage().AsSpan().SequenceEqual(program.ToImage()))
                {
                    wrong.Add($"{name}: {string.Join("; ", again.Diagnostics.Select(diagnostic => diagnostic.Message).Take(3))}\n{text[..Math.Min(text.Length, 300)]}");
                }

                foreach (BasicLine line in program.Lines) { CompareListing(rom, line.Tokens.ToArray(), wrong); }
            }
        }

        string.Join('\n', wrong.Take(20)).Should().BeEmpty();
        whole.Should().BeGreaterThan(programs / 2).And.BeGreaterThan(15);
    }

    /// <summary>
    ///  Expressions have the values the ROM gives them, and its errors, with the machine's variables and functions.
    /// </summary>
    [TestMethod]
    public void ExpressionsAreTheRoms()
    {
        SpectrumRomBasic rom = new();
        SpectrumBasicDialect.Instance.Write(
            BasicProgram.Parse(string.Join('\n', s_program), BasicDialect.Spectrum).Program ?? throw new AssertFailedException(),
            rom.Memory);

        BasicVariables variables = new(BasicDialect.Spectrum, rom.Memory);
        Set("a", new(1.25));
        Set("alpha", new(-2.5));
        Set("b$", BasicValue.Of("HELLO"u8.ToArray()));
        MakeArrays(rom);

        BasicEvaluator evaluator = new(BasicDialect.Spectrum, rom.Memory);
        List<string> wrong = [];
        foreach (string expression in s_expressions)
        {
            string here;
            string expected;
            byte[]? tokens = null;
            try
            {
                tokens = BasicDialect.Spectrum.Tokenize(expression);
                BasicResult result = evaluator.Evaluate(expression);
                here = evaluator.Format(result);
            }
            catch (FormatException exception)
            {
                here = $"error {exception.Message[0]}";
            }

            if (tokens is null)
            {
                wrong.Add($"{expression}: {here}");
                continue;
            }

            // The syntax is checked first, as it is when a line is typed.
            if (rom.Check([0xF5, .. WithoutValues(tokens)]) is null)
            {
                expected = "error C";
            }
            else
            {
                expected = rom.Evaluate(tokens) is { } value
                    ? evaluator.Format(new BasicResult(value))
                    : $"error {"0123456789ABCDEFGHIJKLMNOPQR"[(rom.Error + 1) & 0xFF]}";
            }

            bool series = s_series.Any(word => expression.Contains(word, StringComparison.Ordinal));
            if (here != expected && !(series && Near(here, expected)))
            {
                wrong.Add($"{expression}: ROM {expected}, here {here}");
            }
        }

        string.Join('\n', wrong).Should().BeEmpty();

        void Set(string name, BasicValue value)
        {
            BasicVariable variable = variables.Create(name);
            variables.Write(variable.Kind, variable.ValueAddress, value);
        }
    }

    /// <summary>
    ///  A label stands for its line's number after each word that takes one, and a name that is no label is a variable.
    /// </summary>
    [TestMethod]
    public void LabelsStandForLineNumbers()
    {
        BasicParseResult result = BasicProgram.Parse(
            """
            start:
            LET x=20: LET there=1
            IF x=1 THEN GO TO start: GOTO x
            go sub start: RESTORE @start: RUN start
            GO TO start+1: GO TO CODE "A": INPUT LINE start$: PRINT "GO TO start"
            SAVE "a" LINE start: REM GO TO start
            """,
            BasicDialect.Spectrum);

        result.Diagnostics.Should().BeEmpty();
        (result.Program?.ToText()).Should().Be(
            """
            10 LET x=20: LET there=1
            20 IF x=1 THEN GO TO 10: GO TO x
            30 GO SUB 10: RESTORE 10: RUN 10
            40 GO TO start+1: GO TO CODE "A": INPUT LINE start$: PRINT "GO TO start"
            50 SAVE "a" LINE 10: REM GO TO start

            """.ReplaceLineEndings("\n"));
    }

    /// <summary>
    ///  The editor finds the variables in DATA, the lines after it, and no name in a number's exponent.
    /// </summary>
    [TestMethod]
    public void TheEditorFindsNamesAndLines()
    {
        BasicSource source = BasicSource.Analyze(
            """
            10 DATA 34,58,a+1: GO TO 20
            20 LET b=1e5: LET c=1.5 E3
            30 GO TO 1e1: SAVE "x" DATA d()
            40 :: PRINT 1: : STOP
            """,
            BasicDialect.Spectrum);

        source.Diagnostics.Should().BeEmpty();
        source.Sites.Where(site => site.Kind == BasicSiteKind.LineReference).Select(site => site.Number).Should().Equal(20);
        source.Sites.Where(site => site.Kind == BasicSiteKind.Variable)
            .Select(site => site.Text.TrimEnd('(', ')'))
            .Should().Equal("a", "b", "c", "d");

        source.NumberedLines[^1].Statements.Select(statement => statement.Column).Should().Equal(6, 17);
    }

    // c(2,3) with 23 at (2,3), d$(2,3) with "xyz" in d$(2), and e$(4) with "wxyz", in the variables' area as DIM leaves
    // them, after what is there.
    private static void MakeArrays(SpectrumRomBasic rom)
    {
        List<byte> bytes = [];
        bytes.AddRange([0x83, 5 + 30, 0, 2, 2, 0, 3, 0]);
        bytes.AddRange(new byte[25]);
        bytes.AddRange(new SpectrumNumber(23).ToBytes());
        bytes.AddRange([0xC4, 5 + 6, 0, 2, 2, 0, 3, 0]);
        bytes.AddRange("   xyz"u8);
        bytes.AddRange([0xC5, 3 + 4, 0, 1, 4, 0]);
        bytes.AddRange("wxyz"u8);
        int at = BasicProgram.Word(rom.Memory, SpectrumBasicDialect.EditLine) - 1;
        byte[] whole = [.. bytes, SinclairBasicDialect.VariablesEnd, SinclairBasicDialect.Enter, SinclairBasicDialect.VariablesEnd];
        for (int index = 0; index < whole.Length; index++) { rom.Memory.Write(at + index, whole[index]); }
        BasicProgram.WriteWord(rom.Memory, SpectrumBasicDialect.EditLine, at + bytes.Count + 1);
    }

    private static bool Near(string here, string rom) =>
        double.TryParse(here, CultureInfo.InvariantCulture, out double value)
            && double.TryParse(rom, CultureInfo.InvariantCulture, out double expected)
            && Math.Abs(value - expected) <= Math.Max(Math.Abs(expected), 1) * 2E-7;

    // Compares the listing with LIST's, whose keywords have their spaces around them, but leaves out escapes, which
    // LIST has none of.
    private static void CompareListing(SpectrumRomBasic rom, byte[] line, List<string> wrong)
    {
        string here = BasicDialect.Spectrum.Detokenize(line);
        if (here.Contains('{', StringComparison.Ordinal) || line.Any(value => value is < 0x20 and not 0x0E or >= 0x80 and < FirstWord))
        {
            return;
        }

        string listed = rom.List(line);

        // Where the line has a space of its own beside a word, there is one more here.
        bool spaces = Enumerable.Range(1, Math.Max(line.Length - 1, 0)).Any(at =>
            (line[at] == ' ' && line[at - 1] >= FirstWord) || (line[at - 1] == ' ' && line[at] >= FirstWord));

        if (spaces)
        {
            here = here.Replace(" ", "", StringComparison.Ordinal);
            listed = listed.Replace(" ", "", StringComparison.Ordinal);
        }

        if (here.TrimEnd(' ') != listed.TrimEnd(' ')) { wrong.Add($"  LIST {listed}\n  here {here}"); }
    }

    // The line without the numbers' values.
    private static byte[] WithoutValues(byte[] line)
    {
        List<byte> bytes = [];
        for (int at = 0; at < line.Length; at += SinclairBasicDialect.LengthAt(line[at]))
        {
            if (line[at] != SinclairBasicDialect.NumberMark) { bytes.Add(line[at]); }
        }

        return [.. bytes];
    }

    // The room for a DEF FN's arguments has no value yet: the ROM leaves there what was in memory.
    private static byte[] WithRomArguments(byte[] line, byte[] stored)
    {
        byte[] result = [.. line];
        for (int at = 0; at < result.Length && at < stored.Length; at += SinclairBasicDialect.LengthAt(result[at]))
        {
            if (result[at] == SinclairBasicDialect.NumberMark
                && at > 0
                && !char.IsAsciiDigit((char)result[at - 1])
                && result[at - 1] is not ((byte)' ' or (byte)'.' or SpectrumBasicDialect.Binary)
                && at + 6 <= stored.Length)
            {
                stored.AsSpan(at + 1, 5).CopyTo(result.AsSpan(at + 1));
            }
        }

        return result;
    }

    // The BASIC programs on a tape: a header block of kind 0, and the block after it.
    private static IEnumerable<BasicProgram> Programs(byte[] image)
    {
        byte[][] blocks = [.. SpectrumTapeCodec.Load(image).Tape.Blocks.Select(block => SpectrumTape.StandardData(block.Span).ToArray())];
        for (int index = 0; index + 1 < blocks.Length; index++)
        {
            byte[] header = blocks[index];
            if (header.Length != 19 || header[0] != 0 || header[1] != 0) { continue; }
            int length = header[16] | (header[17] << 8);
            byte[] data = blocks[index + 1];
            if (data.Length < length + 2) { continue; }
            BasicProgram? program = null;
            try
            {
                program = BasicProgram.FromImage(BasicDialect.Spectrum, data[1..(1 + length)]);
            }
            catch (InvalidDataException)
            {
                // A program that hides machine code in lines of its own making.
            }

            if (program is not null) { yield return program; }
        }
    }

    // A number's five bytes: whole, or with an exponent that is often near the others'.
    private static byte[] Number(Random random)
    {
        int whole = random.Next(-65535, 65536);
        switch (random.Next(5))
        {
            case 0:
                return new SpectrumNumber(whole).ToBytes();
            case 1:
                return new SpectrumNumber(random.Next(-20, 21)).ToBytes();
            default:
                byte[] bytes = new byte[5];
                random.NextBytes(bytes);
                bytes[0] = random.Next(4) == 0 ? (byte)random.Next(1, 256) : (byte)random.Next(110, 150);
                if (random.Next(4) == 0) { bytes[3] = bytes[4] = 0; }
                return bytes;
        }
    }

    private static string Text(Random random)
    {
        int digits = random.Next(1, random.Next(2, 13));
        string number = string.Concat(Enumerable.Range(0, digits).Select(_ => (char)('0' + random.Next(10))));
        if (random.Next(2) == 0) { number = number.Insert(random.Next(number.Length + 1), "."); }
        if (number == ".") { number = ".5"; }
        return random.Next(3) == 0 ? $"{number}{"eE"[random.Next(2)]}{(random.Next(2) == 0 ? "" : random.Next(2) == 0 ? "-" : "+")}{random.Next(42)}" : number;
    }

    private static string Hex(byte[]? bytes) => bytes is null ? "error" : Convert.ToHexString(bytes);
}
