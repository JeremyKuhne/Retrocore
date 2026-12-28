// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;
using Retrocore.Basic;
using Retrocore.Media.Sinclair;

namespace Retrocore.Tests;

/// <summary>
///  Tests ZX81 BASIC's numbers, lines, variables and expressions, against what the machine's own ROM makes of them.
/// </summary>
[TestClass]
public class Zx81BasicTests
{
    // The calculator's operations.
    private const byte Subtract = 0x03;
    private const byte Multiply = 0x04;
    private const byte Divide = 0x05;
    private const byte Add = 0x0F;
    private const byte Int = 0x24;

    private const byte FirstWord = 0xC0;
    private const byte Print = 0xF5;

    private static readonly string[] s_lines =
    [
        "PRINT \"HELLO\"",
        "print a$;b,c",
        "goto 10",
        "GOSUB X*10+100",
        "FOR i=1 TO 10 STEP 2",
        "NEXT I",
        "IF a=1 THEN PRINT \"yes\"",
        "IF A<=1 AND B>=2 OR C<>3 THEN STOP",
        "IF A THEN IF B THEN GOTO 100",
        "LET TOTAL=SCORE+FORT",
        "LET a1b2=3",
        "LET MY NAME=4",
        "LET A 1=4",
        "LET a = 1 ",
        "LET A=.5",
        "LET A=1.5",
        "LET A=100000",
        "LET A=65536",
        "LET A=0.1",
        "LET A=0",
        "LET A=1e5",
        "LET A=1E-5",
        "LET A=1.5E+10",
        "LET A=1E38",
        "LET A=1E-39",
        "LET A=1. 2 3 ",
        "LET A=1 2 3+4 5",
        "LET A=1.5 E - 3 ",
        "LET A=1 E 1 0",
        "LET A=. 5",
        "DIM A(10,2)",
        "DIM B$(5)",
        "LET A(1,2)=3",
        "LET B$(2 TO 3)=\"XY\"",
        "PRINT AT 1,2;\"A\";TAB 5;\"B\"",
        "PRINT A$(TO 3);A$(2 TO);A$(TO);A$(1)",
        "PRINT CHR$ 38;STR$ 1;LEN A$;CODE \"A\";VAL \"1+2\"",
        "PRINT SIN 1+COS 1*TAN 1/ASN 1-ACS 1;ATN 1;LN 1;EXP 1;INT 1;SQR 1;SGN 1;ABS 1;NOT 1;PI;RND",
        "PRINT PEEK 1;USR 3;INKEY$",
        "IF INKEY$=\"\" THEN GOTO 10",
        "LET A=INT (RND*6)+1",
        "PLOT 1,2",
        "UNPLOT 3,4",
        "PAUSE 100",
        "POKE 16437,255",
        "LPRINT 1",
        "LLIST 10",
        "LIST 10",
        "COPY",
        "SAVE \"A\"",
        "LOAD \"\"",
        "RAND",
        "RAND USR 16514",
        "CLEAR",
        "CLS",
        "NEW",
        "RUN 10",
        "CONT",
        "RETURN",
        "FAST",
        "SLOW",
        "SCROLL",
        "INPUT A$",
        "REM GOTO 10 PRINT 1.5 \"X",
        "REM",
        "PRINT \"A\"\"B\"",
        "PRINT \"\"\"\"",
        "PRINT \"10 GOTO\"",
        "PRINT -1;2--3;2**-1;2**3",
        "LET A$=\"\"",
        "PRINT 99999999999;123456789;4294967296;0.00001;.000001234;12345.678",
        "LET X=Y",
        "IF A>1E5THEN STOP",
        "PRINT \"A:B?\";(1)"
    ];

    // Expressions whose values and errors have to be the ROM's.
    private static readonly string[] s_expressions =
    [
        "1+2*3", "7/2", "1/3", ".1+.2", ".1+.2=.3", "2+2=4", "-2+3", "-3*2", "10-20", "65535+1", "65535+65535", "-65535-1",
        "200*200", "300*300", "100000*100000", "1E38*10", "1/0", "0/5", "1E-39*1E-3", "1.5*2", "(1+2)*3", "((4))",
        "A", "a", "ALPHA", "AL PHA", "A*ALPHA", "Z1", "B$", "B$+\"X\"", "LEN B$", "B$(1)", "B$(2 TO 3)", "B$(TO 2)", "B$(4 TO)",
        "B$(TO)", "B$(3 TO 2)", "B$(0)", "B$(6)", "B$(1 TO 6)", "B$(9 TO 8)", "B$(2 TO 4)(2)", "\"HELLO\"(2)", "\"ABC\"(2 TO)",
        "C(1,1)", "C(2,3)", "C(3,1)", "C(1)", "C(0,1)", "D$(1)", "D$(2)", "D$(2,1)", "D$(2,1 TO 2)", "D$(2)(1)", "D$(3)", "D$",
        "E$", "E$(1)", "E$(2 TO)", "NOTHING", "N$", "X(1)",
        "NOT 5", "NOT 0", "NOT A=1", "5 AND 3", "5 AND 0", "0 OR 0", "5 OR 0", "0 OR 3", "\"A\" AND 1", "\"A\" AND 0", "1=1", "1=2",
        "1<2", "2<=2", "1>=2", "1<>2", "3>2>1", "\"A\"<\"B\"", "\"AB\"=\"A\"", "\"AB\">\"A\"", "\"\"<\"A\"", "\"A\"<>\"A\"",
        "\"B\">=\"A\"", "\"A\"<=\"A\"", "\"9\"<\"A\"", "\"$\"<\"(\"", "\"{$A6}\">\"Z\"", "\"{$0C}\"<\"$\"",
        "INT 2.5", "INT -2.5", "INT -0.1", "INT 70000.5", "INT -3", "ABS -3", "ABS -3.5", "SGN -3", "SGN 0",
        "SGN 2.5", "SQR 9", "SQR 2", "SQR -1", "SIN 1", "COS 1", "TAN 1", "ATN 1*4", "ASN 1", "ACS 0", "ASN 2", "EXP 1", "EXP 80", "LN 10",
        "LN 0", "PI", "2**10", "2**.5", "2**-1", "-2**2", "0**0", "0**2", "0**-1", "(-2)**2",
        "VAL \"12\"", "VAL \"1.5E3\"", "VAL \"A+1\"", "VAL \"\"", "VAL \"X Y Z\"", "VAL B$", "VAL \"B$\"",
        "STR$ 5", "STR$ -5", "STR$ 1.5", "STR$ 1E13", "STR$ .05", "STR$ .5", "CHR$ 38", "CHR$ 256", "CHR$ -1", "CHR$ 38.5", "CHR$ 38.4",
        "CODE \"A\"", "CODE \"\"", "CODE \" \"", "CODE \"{$80}\"", "CODE \"\"\"\"", "CODE CHR$ 200",
        "LEN \"\"", "PEEK 0", "PEEK -.2", "CHR$ -.2", "B$(-.2)", "C(-.2,1)", "2{$5F}3", "5{$01}6", "VAL \"5{$01}\"", "PEEK 1", "PEEK 65536", "PEEK 16509", "\"A\"\"B\"", "\"\"", "LEN \"A\"\"B\"", "1+\"A\"", "\"A\"+1", "\"A\"-\"B\"",
        "2+", "(2", ")", "-\"A\"", "+5", "--5", "2*-3", "NOT NOT 1", "INT 2.7+1", "SIN 0", "-1+2", "-INT 2.5", "LEN B$+1", "STR$ 1+\"X\"",
        "CHR$ 38(1)", "STR$ 12(1)", "(\"ABC\")(2)", "VAL \"1+\"", "VAL \"1E99\"", "VAL \".E5\"", "VAL \"1.E2\"", "VAL \"{$42}\"", "VAL \"{$C7} 1\"",
        "1E2OR 0", "1.5E1AND 1", "1E", ".", "1E-", "1 2 3", "1E1 0", "?", "A?", "A:B", "\"A\";"
    ];

    // What the ROM works out from a series, whose last digits can be off.
    private static readonly string[] s_series = ["SIN", "COS", "TAN", "ASN", "ACS", "ATN", "LN", "EXP", "SQR", "**", "{$C7}"];

    private static BasicDialect Dialect => BasicDialect.Zx81;

    /// <summary>
    ///  Arithmetic gives the ROM's numbers, bit for bit, and its errors.
    /// </summary>
    [TestMethod]
    public void ArithmeticIsTheRoms()
    {
        Zx81RomBasic rom = new();
        List<string> wrong = [];
        Random random = new(81);
        for (int count = 0; count < 2000 && wrong.Count < 20; count++)
        {
            SpectrumNumber left = SpectrumNumber.Read(Number(random));
            SpectrumNumber right = SpectrumNumber.Read(Number(random));

            // Numbers close to each other, whose difference loses its first bits.
            if (count % 5 == 0 && left.Value != 0)
            {
                byte[] near = left.ToBytes();
                near[random.Next(1, 5)] ^= (byte)(1 << random.Next(8));
                right = SpectrumNumber.Read(near);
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
                    here = Hex(work().Full().ToBytes());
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
    ///  Numbers are written as PRINT writes them, and read from text as the ROM reads them.
    /// </summary>
    [TestMethod]
    public void NumbersAreWrittenAndReadAsTheRoms()
    {
        Zx81RomBasic rom = new();
        List<string> wrong = [];
        Random random = new(80);
        for (int count = 0; count < 1500 && wrong.Count < 20; count++)
        {
            byte[] number = Number(random);
            string printed = rom.Print(number);
            string here = Zx81Number.Format(SpectrumNumber.Read(number));
            if (here != printed) { wrong.Add($"{Hex(number)}: PRINT {printed}, here {here}"); }

            string text = Text(random);
            byte[]? line = rom.Check([Print, .. Encoding.ASCII.GetBytes(text)]);
            string read = line is null ? "error" : Hex(line[^5..]);
            string made;
            try
            {
                made = Hex(Zx81Number.Parse(text).ToBytes());
            }
            catch (OverflowException)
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
        Zx81RomBasic rom = new();
        List<string> wrong = [];
        foreach (string line in s_lines)
        {
            byte[] made = Dialect.Tokenize(line);
            byte[]? stored = rom.Check(WithoutValues(made));
            if (stored is null)
            {
                wrong.Add($"{line}: the ROM refuses it");
            }
            else if (Hex(stored) != Hex(made))
            {
                wrong.Add($"{line}\n  ROM  {Hex(stored)}\n  here {Hex(made)}");
            }

            // None of them needs an escape, which a listing that didn't read back would have.
            string listed = Dialect.Detokenize(made);
            if (listed.Contains('{', StringComparison.Ordinal)) { wrong.Add($"{line}: escaped, {listed}"); }
            CompareListing(rom, made, wrong);
        }

        string.Join('\n', wrong).Should().BeEmpty();
    }

    /// <summary>
    ///  Each of the machine's codes has a place in a text of its own, and comes back from it, in a string, in a REM and
    ///  outside both; but a character that the machine doesn't have is refused.
    /// </summary>
    [TestMethod]
    public void EveryCodeComesBackFromItsText()
    {
        Enumerable.Range(0, 256)
            .Select(code => Zx81BasicDialect.Instance.ToMachine(Zx81BasicDialect.Instance.FromMachine((byte)code)))
            .Should().Equal(Enumerable.Range(0, 256).Select(code => (byte)code));

        foreach (int code in Enumerable.Range(0, 256))
        {
            // NEWLINE ends a line, and a number's mark has five bytes after it.
            byte value = (byte)code;
            byte[][] lines = [[0xF5, 0x0B, value, 0x0B], [0xEA, value, 1, 2, 3, 4, 5], [value, 1, 2, 3, 4, 5]];
            foreach (byte[] line in lines)
            {
                byte[] text = Zx81BasicDialect.Instance.FromMachine(line.AsSpan());
                string listed = Dialect.Detokenize(text);
                Hex(Dialect.Tokenize(listed)).Should().Be(Hex(text), $"{Hex(line)} lists as {listed}");
            }
        }

        byte[] codes = [0xEA, 0x0C, 0xA6, 0x26, 0x76, 0x3E, 0x7E, 1, 2, 3, 4, 0x26, 0x26];
        Dialect.Detokenize(Zx81BasicDialect.Instance.FromMachine(codes.AsSpan()))
            .Should().Be("REM {$0C}{$A6}A{$76}Y{$7E}{$01}{$02}{$03}{$04}{$26}A");

        ((Action)(() => Dialect.Tokenize("PRINT \"A%\""))).Should().Throw<FormatException>().WithMessage("*ZX81*%*");
    }

    /// <summary>
    ///  Real programs list as the ROM lists them, and come back from their text byte for byte. The programs are not in the
    ///  repository, so the test is skipped without them.
    /// </summary>
    [TestMethod]
    public void ProgramsComeBackFromTheirText()
    {
        string folder = TestMedia.PathIn("RETROCORE_ZX81_TAPES", "zx81-tapes");
        string[] files = Directory.Exists(folder)
            ? Directory.GetFiles(folder, "*.p", new EnumerationOptions
            {
                RecurseSubdirectories = true,
                MatchCasing = MatchCasing.CaseInsensitive
            })
            : [];

        if (files.Length == 0) { Assert.Inconclusive($"There are no ZX81 programs in {folder}."); }
        Zx81RomBasic rom = new();
        List<string> wrong = [];
        int whole = 0;
        foreach (string file in files)
        {
            BasicProgram program;
            try
            {
                program = ProgramOf(File.ReadAllBytes(file));
            }
            catch (InvalidDataException)
            {
                // A program that hides machine code in lines of its own making.
                continue;
            }

            // Some have lines out of order, two with one number or one that can't be typed. Their text reads as another
            // program.
            int[] numbers = [.. program.Lines.Select(line => line.Number)];
            if (numbers.Zip(numbers.Skip(1)).Any(pair => pair.First >= pair.Second) || numbers.Any(number => number > Dialect.MaximumLineNumber))
            {
                continue;
            }

            whole++;
            string text = program.ToText();
            BasicParseResult again = BasicProgram.Parse(text, Dialect);
            if (again.Program is not { } parsed || !parsed.ToImage().AsSpan().SequenceEqual(program.ToImage()))
            {
                wrong.Add($"{file}: {string.Join("; ", again.Diagnostics.Select(diagnostic => diagnostic.Message).Take(3))}\n{text[..Math.Min(text.Length, 300)]}");
            }

            foreach (BasicLine line in program.Lines) { CompareListing(rom, line.Tokens.ToArray(), wrong); }
        }

        string.Join('\n', wrong.Take(20)).Should().BeEmpty();
        whole.Should().BeGreaterThan(files.Length / 2);
    }

    /// <summary>
    ///  Expressions have the values the ROM gives them, and its errors, with the machine's variables.
    /// </summary>
    [TestMethod]
    public void ExpressionsAreTheRoms()
    {
        Zx81RomBasic rom = new();
        BasicVariables variables = new(Dialect, rom.Memory);
        Set("A", new(1.25));
        Set("ALPHA", new(-2.5));
        Set("B$", BasicValue.Of("HELLO"u8.ToArray()));
        MakeArrays(rom);

        BasicEvaluator evaluator = new(Dialect, rom.Memory);
        List<string> wrong = [];
        foreach (string expression in s_expressions)
        {
            string here;
            string expected;
            byte[]? tokens = null;
            try
            {
                tokens = Dialect.Tokenize(expression);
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
            if (rom.Check([Print, .. WithoutValues(tokens)]) is null)
            {
                expected = "error C";
            }
            else
            {
                expected = rom.Evaluate(tokens) is { } value
                    ? evaluator.Format(new BasicResult(value))
                    : $"error {rom.Error}";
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
    ///  A program that is written over another moves the screen and what is after it, and the machine lists and runs it.
    /// </summary>
    [TestMethod]
    public void AProgramIsWrittenIntoMemory()
    {
        Zx81RomBasic rom = new();
        int screen = BasicProgram.Word(rom.Memory, Zx81BasicDialect.Screen);
        BasicProgram first = Parse("10 LET A=1\n20 PRINT A");
        first.Write(rom.Memory);
        BasicProgram.Word(rom.Memory, Zx81BasicDialect.Screen).Should().Be(screen + first.ToImage().Length);
        BasicProgram.Read(Dialect, rom.Memory).ToText().Should().Be("10 LET A=1\n20 PRINT A\n");
        BasicVariables variables = new(Dialect, rom.Memory);
        variables.Create("LONG");
        variables.Create("S$");
        variables.Simple().Select(variable => variable.Name).Should().Equal("LONG", "S$");

        Parse("10 STOP").Write(rom.Memory);
        BasicProgram.Read(Dialect, rom.Memory).ToText().Should().Be("10 STOP\n");
        rom.Memory.Read(BasicProgram.Word(rom.Memory, Zx81BasicDialect.Screen)).Should().Be(0x76);
        variables.Simple().Should().BeEmpty();

        ((Action)(() => Parse($"10 REM {new string('A', 15600)}").Write(rom.Memory)))
            .Should().Throw<InvalidOperationException>().WithMessage("4 Out of memory*");
    }

    /// <summary>
    ///  A number whose exponent is 0 is 0, where the Spectrum's is a whole number.
    /// </summary>
    [TestMethod]
    public void AnExponentOfZeroIsZero()
    {
        byte[] bytes = [0, 0, 38, 0, 0];
        ((SinclairBasicDialect)Dialect).ReadNumber(bytes).Value.Should().Be(0);
        ((SinclairBasicDialect)BasicDialect.Spectrum).ReadNumber(bytes).Value.Should().Be(38);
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
            LET X=20
            IF X=1 THEN GOTO start
            GOTO X
            gosub start
            RUN @start
            GOTO start+1
            PRINT "GOTO START"
            PRINT LINE START
            LET X=RESTORE START+GO SUB START
            REM GOTO START
            """,
            Dialect);

        result.Diagnostics.Should().BeEmpty();
        (result.Program?.ToText()).Should().Be(
            """
            10 LET X=20
            20 IF X=1 THEN GOTO 10
            30 GOTO X
            40 GOSUB 10
            50 RUN 10
            60 GOTO START+1
            70 PRINT "GOTO START"
            80 PRINT LINE START
            90 LET X=RESTORE START+GO SUB START
            100 REM GOTO START

            """.ReplaceLineEndings("\n"));
    }

    /// <summary>
    ///  The editor finds the variables and the lines that a program goes to, and no name in a number's exponent. A line
    ///  has one statement.
    /// </summary>
    [TestMethod]
    public void TheEditorFindsNamesAndLines()
    {
        BasicSource source = BasicSource.Analyze(
            """
            10 GOTO 20
            20 LET B=1E5+C$(1)
            30 GOTO 1E1
            40  IF D THEN PRINT "A:B";LONG NAME
            """,
            Dialect);

        source.Diagnostics.Should().BeEmpty();
        source.Sites.Where(site => site.Kind == BasicSiteKind.LineReference).Select(site => site.Number).Should().Equal(20);
        source.Sites.Where(site => site.Kind == BasicSiteKind.Variable).Select(site => site.Name)
            .Should().Equal("B", "C$", "D", "LONGNAME");

        source.NumberedLines.Select(line => line.Statements.Count).Should().Equal(1, 1, 1, 1);
        source.NumberedLines[^1].Statements[0].Column.Should().Be(4);
    }

    // The program in a .p file, which has the memory from $4009 on.
    private static BasicProgram ProgramOf(byte[] file)
    {
        const int Start = 0x4009;
        ReadOnlySpan<byte> memory = Zx81Tape.Memory(file, SpectrumTapeCodec.P);
        int screen = BitConverter.ToUInt16(memory[(Zx81BasicDialect.Screen - Start)..]);
        return screen < Zx81BasicDialect.Program || screen > Start + memory.Length
            ? throw new InvalidDataException("The screen isn't after the program.")
            : BasicProgram.FromImage(Dialect, memory[(Zx81BasicDialect.Program - Start)..(screen - Start)].ToArray());
    }

    private static BasicProgram Parse(string text) =>
        BasicProgram.Parse(text, Dialect).Program ?? throw new AssertFailedException(text);

    // C(2,3) with 23 at (2,3), D$(2,3) with "XYZ" in D$(2), and E$(4) with "WXYZ", in the variables' area as DIM leaves
    // them, after what is there.
    private static void MakeArrays(Zx81RomBasic rom)
    {
        List<byte> bytes = [];
        bytes.AddRange([0x80 | 0x08, 5 + 30, 0, 2, 2, 0, 3, 0]);
        bytes.AddRange(new byte[25]);
        bytes.AddRange(new SpectrumNumber(23).Full().ToBytes());
        bytes.AddRange([0xC0 | 0x09, 5 + 6, 0, 2, 2, 0, 3, 0, 0, 0, 0, 0x3D, 0x3E, 0x3F]);
        bytes.AddRange([0xC0 | 0x0A, 3 + 4, 0, 1, 4, 0, 0x3C, 0x3D, 0x3E, 0x3F]);
        int at = BasicProgram.Word(rom.Memory, Zx81BasicDialect.EditLine) - 1;
        byte[] whole = [.. bytes, SinclairBasicDialect.VariablesEnd];
        for (int index = 0; index < whole.Length; index++) { rom.Memory.Write(at + index, whole[index]); }
        BasicProgram.WriteWord(rom.Memory, Zx81BasicDialect.EditLine, at + whole.Length);
    }

    private static bool Near(string here, string rom) =>
        double.TryParse(here, CultureInfo.InvariantCulture, out double value)
            && double.TryParse(rom, CultureInfo.InvariantCulture, out double expected)
            && Math.Abs(value - expected) <= Math.Max(Math.Abs(expected), 1) * 2E-7;

    // Compares the listing with LIST's, but leaves out lines with escapes, which LIST has none of.
    private static void CompareListing(Zx81RomBasic rom, byte[] line, List<string> wrong)
    {
        string here = Dialect.Detokenize(line);
        if (here.Contains('{', StringComparison.Ordinal)) { return; }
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

    // A number's five bytes, with an exponent that is often near the others'.
    private static byte[] Number(Random random)
    {
        switch (random.Next(5))
        {
            case 0:
                return new SpectrumNumber(random.Next(-65535, 65536)).Full().ToBytes();
            case 1:
                return new SpectrumNumber(random.Next(-20, 21)).Full().ToBytes();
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
        string sign = random.Next(3) switch { 0 => "", 1 => "-", _ => "+" };
        return random.Next(3) == 0 ? $"{number}E{sign}{random.Next(42)}" : number;
    }

    private static string Hex(byte[]? bytes) => bytes is null ? "error" : Convert.ToHexString(bytes);
}
