// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  Atari BASIC's dialect: its tokenizer, the ROM's syntax checker ported, against the ROM itself, and its program
///  layout, listing and variables against the machine. The machine runs the SDK's OS, floating point package and BASIC,
///  so no dumps are needed.
/// </summary>
[TestClass]
public sealed class AtariBasicDialectTests
{
    private const int DegreesFlag = 0xFB; // DEGFLG

    private static readonly Lazy<AtariRoms> s_os = new(BuildOs);
    private static readonly Lazy<ReadOnlyMemory<byte>> s_basic = new(
        () => AtariBasicSourceTests.Assemble().Sections[0].Bytes);

    private static readonly Lazy<(int TableStart, (int Address, byte[] Bytes)[] Segments)> s_evaluationState =
        new(PrepareEvaluationState);

    // Lines that use every kind of statement and token: the implied LET, abbreviations, both forms of GOTO, strings,
    // arrays and substrings, constants that read differently, functions, and IF's THEN with a line or a statement.
    private static readonly string[] s_program =
    [
        "10 REM HELLO world, \"quoted\"",
        "20 DIM A$(20),B(10),C(3,4):COM D$(5)",
        "30 A$=\"HI\":B(3)=1.5:C(1,2)=-2E-5:X=.5:Y=1E+10:Z=123456789012",
        "40 FOR I=1 TO 10 STEP 2:PRINT I;\",\";A$(1,1):NEXT I",
        "50 IF A$=\"HI\" THEN PRINT \"YES\":GOTO 70",
        "60 IF X>=2 AND NOT Y<>3 OR Z THEN 10",
        "70 GOSUB 100:POKE 752,1:? CHR$(65);STR$(B(3))",
        "80 ON X GOTO 10,20,30:ON Y GOSUB 100",
        "90 DATA 1,2,ABC",
        "100 TRAP 40000:RETURN",
        "110 GRAPHICS 3+16:COLOR 1:PLOT 1,2:DRAWTO 3,4:POSITION 1,1",
        "120 SOUND 0,121,10,8:SETCOLOR 0,1,2:GO TO 130",
        "130 OPEN #1,4,0,\"D:X\":INPUT #1,A$:CLOSE #1:GET #1,K:PUT #1,K",
        "140 X=SIN(1)+COS(2)*SQR(4)^2-LEN(A$)/PEEK(106)+ASC(A$)+VAL(\"1\")",
        "150 PR.\"A\";:L. 10,20:LET NOTE1=1:POP:END"
    ];

    // The program a text parses to, which must have no errors.
    private static BasicProgram Program(string text) =>
        BasicProgram.Parse(text, BasicDialect.AtariBasic).Program ?? throw new AssertFailedException("The program has errors.");

    private static AtariRoms BuildOs() =>
        new(
        [
            .. AtariFloatingPointSourceTests.Assemble().Sections[0].Bytes.Span,
            .. AtariOsSourceTests.Assemble().Sections[0].Bytes.Span
        ]);

    // An 800 at READY in the SDK's BASIC.
    private static AtariMachine Machine()
    {
        AtariMachine machine = new(s_os.Value, left: new AtariCartridge(s_basic.Value.Span));
        AtariMachineTests.RunToReady(machine).Should().Contain(line => line.Trim() == "READY");
        return machine;
    }

    /// <summary>
    ///  The tokenizer's tables are the SDK's build of the ROM's, $A49F-$A879.
    /// </summary>
    [TestMethod]
    public void TablesAreTheRoms()
    {
        ReadOnlySpan<byte> rom = s_basic.Value.Span;
        int start = AtariBasicSyntax.TablesStart - 0xA000;
        rom.Slice(start, AtariBasicSyntax.Tables.Length).ToArray().Should().Equal(AtariBasicSyntax.Tables);
    }

    /// <summary>
    ///  The keywords of the editor's analysis, which the grammar is generated from, are the ROM's statement and function
    ///  names.
    /// </summary>
    [TestMethod]
    public void KeywordsAreTheRomsNames()
    {
        IReadOnlyList<string> keywords = BasicDialect.AtariBasic.Keywords;
        keywords.Take(AtariBasicSyntax.ImpliedLet).Should().Equal(AtariBasicDialect.StatementNames.Take(AtariBasicSyntax.ImpliedLet));
        keywords.TakeLast(24).Should().Equal(AtariBasicDialect.OperatorNames.Skip(AtariBasicDialect.FirstFunction - 0x10));
    }

    /// <summary>
    ///  A program typed on the machine and the same program tokenized by the dialect are the same bytes, and number
    ///  their variables alike.
    /// </summary>
    [TestMethod]
    public void TokensAreTheRoms()
    {
        AtariMachine machine = Machine();
        foreach (string line in s_program) { AtariMachineTests.Type(machine, line + "\r"); }

        BasicProgram typed = BasicProgram.Read(BasicDialect.AtariBasic, new AtariBasicMemory(machine));
        BasicParseResult parsed = BasicProgram.Parse(string.Join('\n', s_program), BasicDialect.AtariBasic);
        parsed.Diagnostics.Where(diagnostic => diagnostic.Severity == BasicSeverity.Error).Should().BeEmpty();
        BasicProgram program = parsed.Program ?? throw new AssertFailedException("The program has errors.");

        ((AtariBasicDialect)program.Dialect).Names.Should().Equal(((AtariBasicDialect)typed.Dialect).Names);
        program.Lines.Should().HaveCount(typed.Lines.Count);
        for (int index = 0; index < typed.Lines.Count; index++)
        {
            program.Lines[index].Number.Should().Be(typed.Lines[index].Number);
            program.Lines[index].Tokens.ToArray().Should().Equal(typed.Lines[index].Tokens.ToArray(), $"line {typed.Lines[index].Number}");
        }
    }

    /// <summary>
    ///  A line the ROM refuses is refused, at the place the ROM marks.
    /// </summary>
    /// <param name="line">The statements.</param>
    /// <param name="column">Where the error is.</param>
    [TestMethod]
    [DataRow("PRINT (1", 8)]
    [DataRow("FOR I=1 TO", 10)]
    [DataRow("A$=1", 3)]
    [DataRow("GOTO", 4)]
    public void RefusedLinesAreErrors(string line, int column)
    {
        Action tokenize = () => BasicDialect.AtariBasic.Tokenize(line);
        tokenize.Should().Throw<BasicSyntaxException>().Which.Column.Should().Be(column);
    }

    /// <summary>
    ///  The dialect lists a program as LIST does on the machine.
    /// </summary>
    [TestMethod]
    public void ListingIsTheRoms()
    {
        string[] lines =
        [
            "10 FOR I=1 TO 10 STEP 2:PRINT I;\",\";A$(1,1):NEXT I",
            "20 IF X>=2 AND NOT Y<>3 OR Z THEN 10",
            "30 X=1.5E-05:Y=0.05:Z=1E+10:? CHR$(65)",
            "40 PRINT (1"
        ];

        AtariMachine machine = Machine();
        AtariMachineTests.Type(machine, "DIM A$(9)\r");
        foreach (string line in lines) { AtariMachineTests.Type(machine, line + "\r"); }
        AtariMachineTests.Type(machine, "LIST\r");
        // The screen's rows past their two-column margin, run together, as a logical line spans them.
        string text = string.Concat(machine.ReadTextScreen().Select(row => row[2..]));
        BasicProgram typed = BasicProgram.Read(BasicDialect.AtariBasic, new AtariBasicMemory(machine));
        foreach (string listed in typed.ToText().Split('\n', StringSplitOptions.RemoveEmptyEntries))
        {
            // The screen shows the inverse space that marks an ERROR- line's error as a space.
            text.Should().Contain(listed.Replace("{$A0}", " ", StringComparison.Ordinal), "LIST prints it");
        }
    }

    /// <summary>
    ///  A program the dialect writes into memory runs, as one LOADed would.
    /// </summary>
    [TestMethod]
    public void WrittenProgramRuns()
    {
        AtariMachine machine = Machine();
        BasicProgram program = Program("10 DIM N$(5):N$=\"AB\"\n20 FOR I=1 TO 3:PRINT N$;I*7:NEXT I");

        program.Write(new AtariBasicMemory(machine));
        AtariMachineTests.Type(machine, "RUN\r");
        string[] screen = machine.ReadTextScreen();
        screen.Should().Contain(row => row.Trim() == "AB7");
        screen.Should().Contain(row => row.Trim() == "AB21");

        BasicVariables variables = new(BasicDialect.AtariBasic, new AtariBasicMemory(machine));
        BasicVariable i = variables.Find("I") ?? throw new AssertFailedException("I is not a variable.");
        BasicVariable n = variables.Find("N$") ?? throw new AssertFailedException("N$ is not a variable.");
        variables.Read(BasicVariableKind.Real, i.ValueAddress).Number.Should().Be(4);
        variables.Read(BasicVariableKind.String, n.ValueAddress).Text.Should().Equal("AB"u8.ToArray());
    }

    /// <summary>
    ///  A saved program's image reads back as the same program.
    /// </summary>
    [TestMethod]
    public void SavedImagesRoundTrip()
    {
        BasicProgram program = Program(string.Join('\n', s_program));
        BasicProgram read = BasicProgram.FromImage(BasicDialect.AtariBasic, program.ToImage());
        read.ToText().Should().Be(program.ToText());
        ((AtariBasicDialect)read.Dialect).Names.Should().Equal(((AtariBasicDialect)program.Dialect).Names);
    }

    /// <summary>
    ///  A file rev. B saved after a LOAD, its pointers 16 bytes on, reads as the same program, as rev. C's LOAD
    ///  reads it.
    /// </summary>
    [TestMethod]
    public void RevisionBImagesRead()
    {
        BasicProgram program = Program(string.Join('\n', s_program));
        byte[] image = program.ToImage();
        for (int offset = 2; offset < 14; offset += 2)
        {
            int moved = image[offset] + (image[offset + 1] << 8) + 16;
            image[offset] = (byte)moved;
            image[offset + 1] = (byte)(moved >> 8);
        }

        BasicProgram.FromImage(BasicDialect.AtariBasic, image).ToText().Should().Be(program.ToText());
    }

    /// <summary>
    ///  A REM's and a DATA item's trailing spaces are the program's, and are kept, as LIST and READ keep them.
    /// </summary>
    [TestMethod]
    public void TextKeepsItsSpaces()
    {
        Program("10 DATA AB  \n20 REM X \n30 PRINT 1:END").ToText()
            .Should().Be("10 DATA AB  \n20 REM X \n30 PRINT 1:END\n");
    }

    /// <summary>
    ///  A string written longer than its DIM is cut to fit, as ASSIGN_STRING cuts it. Mutating this machine's RAM
    ///  and console keys leaves the next expression fixture unchanged.
    /// </summary>
    [TestMethod]
    public void LongStringsAreCut()
    {
        AtariMachine machine = EvaluationMachine();
        BasicVariables variables = new(BasicDialect.AtariBasic, new AtariBasicMemory(machine));
        BasicVariable a = variables.Find("A$") ?? throw new AssertFailedException("A$ is not a variable.");
        variables.Write(BasicVariableKind.String, a.ValueAddress, BasicValue.Of("ABCDEFGHIJKL"u8.ToArray()));
        variables.Read(BasicVariableKind.String, a.ValueAddress).Text.Should().Equal("ABCDEFGHI"u8.ToArray());
        Printed(machine, "A$").Should().Be("ABCDEFGHI", "BASIC reads the string as written");

        machine.Keyboard.ConsoleKeys = AtariConsoleKeys.Option;
        AtariMachine next = EvaluationMachine();
        next.Keyboard.ConsoleKeys.Should().Be(AtariConsoleKeys.None);
        Printed(next, "A$").Should().Be("HELLO", "each row starts with the original string");
        machine.Keyboard.ConsoleKeys.Should().Be(AtariConsoleKeys.Option);
    }

    /// <summary>
    ///  The debugger's expressions give what PRINT gives on the machine: the string comparisons above NOT and the
    ///  arithmetic, an array's missing second subscript, subscripts and arguments rounded, and DEG's degrees.
    /// </summary>
    /// <param name="expression">The expression.</param>
    [TestMethod]
    [DataRow("NOT A$=\"HI\"")]
    [DataRow("1+A$=\"HELLO\"")]
    [DataRow("-A$<\"Z\"")]
    [DataRow("A$(2,3)")]
    [DataRow("A$(5)")]
    [DataRow("B(2)")]
    [DataRow("B(0.6,1.4)")]
    [DataRow("PEEK(1.6)")]
    [DataRow("CHR$(321)")]
    [DataRow("SIN(90)")]
    [DataRow("ATN(-1)/ATN(-1)")]
    [DataRow("5/3")]
    [DataRow("--1")]
    [DataRow("- -1")]
    [DataRow("NOT -1")]
    [DataRow("1 AND .5")]
    [DataRow("B(2) ANDB(1,1)")]
    [DataRow("1 ORB(2)")]
    [DataRow("NOTE1")]
    [DataRow("NOTA$")]
    [DataRow("NOTA$=\"X\"")]
    [DataRow("NOTA$(1 AND1)")]
    [DataRow("NOTA$(1,1)")]
    [DataRow("NOTSIN+1")]
    [DataRow("NOTAND+1")]
    [DataRow("NOTAND=1")]
    [DataRow("NOTSIN")]
    [DataRow("SIN")]
    [DataRow("NOTSIN ")]
    [DataRow("SIN ")]
    [DataRow("NOTASC(1)")]
    [DataRow("NOTASC(A$)")]
    [DataRow("NOTOR+1")]
    [DataRow("NOTSIN(0)")]
    [DataRow("NOTCHR$(65)=\"A\"")]
    [DataRow("1 AND1.5")]
    [DataRow("2*-.5")]
    [DataRow("1E50*1E40")]
    [DataRow("(-2)^3")]
    public void ExpressionsAreTheRoms(string expression)
    {
        AtariMachine machine = EvaluationMachine();
        BasicValue value = new BasicEvaluator(BasicDialect.AtariBasic, new AtariBasicMemory(machine))
            .Evaluate(expression).Value;

        string printed = Printed(machine, expression);
        string expected = value.Text is { } text
            ? new string([.. text.Select(character => (char)character)])
            : AtariBasicExpression.Format(value);

        expected.Should().Be(printed, $"PRINT {expression} prints it");
    }

    /// <summary>
    ///  The debugger's expressions refuse what BASIC refuses, with BASIC's error number.
    /// </summary>
    /// <param name="expression">The expression.</param>
    /// <param name="error">BASIC's error number.</param>
    [TestMethod]
    [DataRow("A$(3,2)", 5)]
    [DataRow("A$(6)", 5)]
    [DataRow("A$(0)", 5)]
    [DataRow("PEEK(-1)", 3)]
    [DataRow("CHR$(65536)", 3)]
    [DataRow("SQR(-1)", 3)]
    [DataRow("LOG(0)", 3)]
    [DataRow("B(4)", 9)]
    [DataRow("B(40000)", 9)]
    [DataRow("LEN(C$)", 9)]
    [DataRow("C$=\"X\"", 9)]
    [DataRow("LEN(D$)", 9)]
    [DataRow("C$(1)", 5)]
    [DataRow("D$(1)", 5)]
    [DataRow("NOTD$=\"X\"", 9)]
    [DataRow("NOTCHR$=\"X\"", 9)]
    [DataRow("NOTTO$=\"X\"", 9)]
    [DataRow("0^-1", 3)]
    [DataRow("(-8)^.5", 3)]
    [DataRow("1E50*1E50", 11)]
    public void ExpressionErrorsAreTheRoms(string expression, int error)
    {
        AtariMachine machine = EvaluationMachine();
        Action evaluate = () => new BasicEvaluator(BasicDialect.AtariBasic, new AtariBasicMemory(machine)).Evaluate(expression);

        evaluate.Should().Throw<FormatException>().Which.Message.Should().StartWith($"ERROR- {error}:");
        Printed(machine, expression).Should().MatchRegex($@"^ERROR-\s+{error}\b", $"PRINT {expression} is error {error}");
    }

    /// <summary>
    ///  Expressions rev. C's grammar refuses are refused: two unary operators, a sign apart from its number, what a
    ///  number leaves over, and a string where a number goes.
    /// </summary>
    /// <param name="expression">The expression.</param>
    [TestMethod]
    [DataRow("1.2.3")]
    [DataRow("A$+1")]
    [DataRow("1=A$")]
    [DataRow("- -A")]
    [DataRow("- - 1")]
    [DataRow("NOT - 1")]
    [DataRow("NOT NOT 1")]
    [DataRow("NOT$")]
    [DataRow("OR+1")]
    [DataRow("SIN+1")]
    [DataRow("SIN +1")]
    [DataRow("TO$")]
    public void RefusedExpressionsAreTheRoms(string expression)
    {
        AtariMachine machine = EvaluationMachine();
        Action evaluate = () => new BasicEvaluator(BasicDialect.AtariBasic, new AtariBasicMemory(machine)).Evaluate(expression);
        evaluate.Should().Throw<FormatException>().Which.Message.Should().StartWith("ERROR- :", "it is a syntax error");

        // A syntax error lists the line after ERROR-, where a run-time error gives a number.
        Printed(machine, expression).Should().MatchRegex(@"^ERROR-\s+PRINT ", $"BASIC's grammar refuses PRINT {expression}");
    }

    private static AtariMachine EvaluationMachine()
    {
        (int tableStart, (int Address, byte[] Bytes)[] segments) = s_evaluationState.Value;
        AtariMachine machine = Machine();
        AtariBasicMemory memory = new(machine);
        BasicProgram.Word(memory, AtariBasicDialect.Vntp).Should().Be(tableStart, "the tables use absolute addresses");

        // Copy only BASIC's initialized data; keep this boot's CPU, screen editor and devices.
        foreach ((int address, byte[] bytes) in segments)
        {
            for (int index = 0; index < bytes.Length; index++)
            {
                machine.Bus.Poke((ushort)(address + index), bytes[index]);
            }
        }

        return machine;
    }

    // Let the ROM build the strings, arrays and DEG state once. D$ is in the variable table, with no DIM.
    private static (int TableStart, (int Address, byte[] Bytes)[] Segments) PrepareEvaluationState()
    {
        AtariMachine machine = Machine();
        AtariMachineTests.Type(machine, "DIM A$(9),B(3,2),NOTA$(5),NOTD$(5):A$=\"HELLO\":B(2,0)=7:B(1,1)=1.5:NOTA$=\"N\":NOTD$=\"N\":DEG\r");
        AtariMachineTests.Type(machine, "10 D$=\"\"\r");
        AtariMachineTests.Type(machine, "DIM NOTASC(5)\r");

        AtariBasicMemory memory = new(machine);
        int start = BasicProgram.Word(memory, AtariBasicDialect.Vntp);
        int end = BasicProgram.Word(memory, AtariBasicDialect.BasicMemtop);
        return (start,
        [
            CaptureRam(start, end - start),
            CaptureRam(AtariBasicDialect.Vntp, AtariBasicDialect.BasicMemtop + 2 - AtariBasicDialect.Vntp),
            CaptureRam(AtariBasicDialect.Appmhi, 2),
            CaptureRam(DegreesFlag, 1)
        ]);

        (int Address, byte[] Bytes) CaptureRam(int address, int length) =>
            (address, Enumerable.Range(address, length).Select(memory.Read).ToArray());
    }

    // The first row PRINT writes for an expression typed on the machine; an error has an empty row before it.
    private static string Printed(AtariMachine machine, string expression)
    {
        AtariMachineTests.Type(machine, $"PRINT {expression}\r");
        string[] screen = machine.ReadTextScreen();
        int prompt = Array.FindLastIndex(screen, row => row.Trim() == $"PRINT {expression}".Trim());
        prompt.Should().BeGreaterThanOrEqualTo(0, "the statement is on the screen");
        return screen.Skip(prompt + 1).Select(row => row.Trim()).FirstOrDefault(row => row.Length > 0) ?? "";
    }

    /// <summary>
    ///  A line whose tokens would fill the 256-byte token buffer is refused, as WRITE_TOKEN refuses it, where one a
    ///  byte shorter is taken. Statements bring the line near the end, as they don't fill the syntax stack the way a
    ///  long PRINT list does, and a string's characters, a byte each, then reach it one at a time; a constant's six
    ///  bytes would skip WRITE_TOKEN's check.
    /// </summary>
    [TestMethod]
    public void TokenBufferLimitIsTheRoms()
    {
        static string Line(int number, int characters) =>
            $"{number} " + string.Join(':', Enumerable.Repeat("A=1", 20)) + ":A$=\"" + new string('X', characters) + "\"";

        int taken = Enumerable.Range(0, 40).Last(characters => Tokenizes(Line(10, characters)));
        taken.Should().BeInRange(1, 38, "the buffer's end falls among the string's characters");
        BasicProgram.Parse(Line(10, taken + 1), BasicDialect.AtariBasic).Diagnostics.Should()
            .ContainSingle(diagnostic => diagnostic.Message.Contains("token buffer", StringComparison.Ordinal));

        AtariMachine machine = Machine();
        AtariMachineTests.Type(machine, Line(10, taken) + "\r");
        AtariMachineTests.Type(machine, Line(20, taken + 1) + "\r");
        BasicProgram typed = BasicProgram.Read(BasicDialect.AtariBasic, new AtariBasicMemory(machine));
        typed.ToText().Should().Contain(Line(10, taken), "the ROM takes the longest line the dialect takes");
        typed.ToText().Should().NotContain("20 A=1", "the ROM refuses the line the dialect refuses");
    }

    private static bool Tokenizes(string line) => BasicProgram.Parse(line, BasicDialect.AtariBasic).Program is not null;

    /// <summary>
    ///  Numbers read and print as the floating point package's AFP and FASC read and write them on the machine.
    /// </summary>
    [TestMethod]
    public void NumbersReadAndPrint()
    {
        string[] numbers = ["1", ".5", "0.05", "123456789012", "1E10", "2E-5", "-2E-5", "1000000000", "65535", "1.5E-5", "0"];
        AtariMachine machine = Machine();
        foreach (string text in numbers)
        {
            int at = 0;
            byte[] number = AtariNumbers.Parse([.. text.Select(character => (byte)character), AtariNumbers.EndOfLine], ref at)
                ?? throw new AssertFailedException($"{text} is not a number.");

            string formatted = AtariNumbers.Format(number);
            AtariNumbers.Format(AtariNumbers.FromDouble(AtariNumbers.ToDouble(number))).Should().Be(formatted);
            AtariMachineTests.Type(machine, $"PRINT {text}\r");
            string[] screen = machine.ReadTextScreen();
            int prompt = Array.FindLastIndex(screen, row => row.Trim() == $"PRINT {text}");
            screen[prompt + 1].Trim().Should().Be(formatted, $"BASIC prints {text} so");
        }
    }
}
