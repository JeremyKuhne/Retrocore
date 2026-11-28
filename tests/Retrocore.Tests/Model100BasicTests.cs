// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Tests;

/// <summary>
///  The Model 100's BASIC: its tokens, its tokenizer and listings, as the ROM stores typed lines.
/// </summary>
[TestClass]
public sealed class Model100BasicTests
{
    private static BasicDialect Dialect => BasicDialect.Model100;

    // Lines typed into the Model 100's ROM, each quirk its tokenizer has; Model100TokenizesAsTheRom pins what it
    // stored for each.
    private static readonly string[] s_typed =
    [
        "10 CLS",
        "20 PRINT \"HELLO, WORLD!\" : REM greet",
        "30 IF SCORE > 5 THEN 100 ELSE 20",
        "40 FOR I = A TO B STEP 2 : NEXT I",
        "50 A=1 'note: here",
        "60 GO TO 10",
        "70 DATA 1, 2 ,\"A:B\", hello : PRINT",
        "80 ? \"Q\";TAB(5)",
        "90 print a$; left$(b$,2)",
        "100 IF X AND Y OR NOT Z THEN PRINT ELSE PRINT",
        "110 A# = 1D10 : B% = -3 : C! = 2",
        "120  PRINT \"two spaces\"",
        "130 PRINT\"a\";\"b\"",
        "140 ON ERROR GOTO 200 : RESUME NEXT",
        "150 X=PEEK(16396)+INP(1)",
        "160 A=5 MOD 23 XOR 1 EQV 2 IMP 3",
        "170 GOT O 5",
        "180 TOTAL=1",
        "190 SCREEN 0,0:LINE(1,2)-(3,4),1",
        "200 PRINT@40,\"X\"",
        "210 X=1:Y=2:Z$=\"a\":DATA x : y",
        "220 IFA=1GOTO10",
        "230 forI=1to3:next"
    ];

    /// <summary>
    ///  The tokenizer stores each line as the Model 100's ROM stored it when it was typed (read from the ROM's RAM
    ///  after typing it, 2026-11-26).
    /// </summary>
    /// <param name="line">The typed line.</param>
    /// <param name="stored">The bytes the ROM stored after the line number.</param>
    [TestMethod]
    [DataRow("10 CLS", "B0")]
    [DataRow("20 PRINT \"HELLO, WORLD!\" : REM greet", "A3202248454C4C4F2C20574F524C442122203A208E206772656574")]
    [DataRow("30 IF SCORE > 5 THEN 100 ELSE 20", "8A205343D64520DC203520CD20313030203A91203230")]
    [DataRow("40 FOR I = A TO B STEP 2 : NEXT I", "81204920DD204120C1204220CF2032203A20822049")]
    [DataRow("50 A=1 'note: here", "41DD31203A8EFF6E6F74653A2068657265")]
    [DataRow("60 GO TO 10", "88203130")]
    [DataRow("70 DATA 1, 2 ,\"A:B\", hello : PRINT", "8320312C2032202C22413A42222C2068656C6C6F203A20A3")]
    [DataRow("80 ? \"Q\";TAB(5)", "A3202251223BC03529")]
    [DataRow("90 print a$; left$(b$,2)", "A32041243B20FC2842242C3229")]
    [DataRow("100 IF X AND Y OR NOT Z THEN PRINT ELSE PRINT", "8A205820D5205920D620CE205A20CD20A3203A9120A3")]
    [DataRow("110 A# = 1D10 : B% = -3 : C! = 2", "412320DD2031443130203A20422520DD20D133203A20432120DD2032")]
    [DataRow("120  PRINT \"two spaces\"", "20A3202274776F2073706163657322")]
    [DataRow("130 PRINT\"a\";\"b\"", "A32261223B226222")]
    [DataRow("140 ON ERROR GOTO 200 : RESUME NEXT", "972094208820323030203A20952082")]
    [DataRow("150 X=PEEK(16396)+INP(1)", "58DDEE28313633393629D0E3283129")]
    [DataRow("160 A=5 MOD 23 XOR 1 EQV 2 IMP 3", "41DD3520DA20323320D7203120D8203220D92033")]
    [DataRow("170 GOT O 5", "882035")]
    [DataRow("180 TOTAL=1", "C154414CDD31")]
    [DataRow("190 SCREEN 0,0:LINE(1,2)-(3,4),1", "BE20302C303A9228312C3229D128332C34292C31")]
    [DataRow("200 PRINT@40,\"X\"", "A34034302C225822")]
    [DataRow("210 X=1:Y=2:Z$=\"a\":DATA x : y", "58DD313A59DD323A5A24DD2261223A832078203A2059")]
    [DataRow("220 IFA=1GOTO10", "8A41DD31883130")]
    [DataRow("230 forI=1to3:next", "8149DD31C1333A82")]
    public void Model100TokenizesAsTheRom(string line, string stored)
    {
        string text = Dialect.SplitLineNumber(line, out _);
        Convert.ToHexString(Dialect.Tokenize(text)).Should().Be(stored, line);
        Dialect.Tokenize(Dialect.Detokenize(Dialect.Tokenize(text))).Should().Equal(Dialect.Tokenize(text), "{0} lists as it was typed", line);
    }

    /// <summary>
    ///  A listing gives each token's word, <c>ELSE</c> and the apostrophe without the colon CRUNCH stored, and the
    ///  pragma's dialect name reads back.
    /// </summary>
    [TestMethod]
    public void ListingsReadAsTyped()
    {
        Dialect.Detokenize(Convert.FromHexString("8A205343D64520DC203520CD20313030203A91203230")).Should().Be("IF SCORE > 5 THEN 100 ELSE 20");
        Dialect.Detokenize(Convert.FromHexString("41DD31203A8EFF6E6F7465")).Should().Be("A=1 'note");
        BasicDialect.FromName("model100").Should().BeSameAs(Dialect);
        BasicProgram program = Model100FilesTests.Parse("10 PRINT \"HI\"\n20 GOTO 10\n");
        program.ToText(pragma: true).Should().StartWith("' retrocore model100\n");
    }

    /// <summary>
    ///  Renumbering changes the lines each jump names, RESTORE's too, which takes a line on the Model 100.
    /// </summary>
    [TestMethod]
    public void RenumberingFollowsTheJumps()
    {
        const string Program = "' retrocore model100\n5 GOSUB 30:ON A GOTO 5,30\n30 IF A THEN 5 ELSE 30\n40 RESTORE 30:RUN 5\n";
        (string? text, _) = BasicRenumber.Renumber(Program, start: 100, step: 100);
        text.Should().Be("' retrocore model100\n100 GOSUB 200:ON A GOTO 100,200\n200 IF A THEN 100 ELSE 200\n300 RESTORE 200:RUN 100\n");
    }

    /// <summary>
    ///  The dialect's keywords are the Model 100's ROM's table at $0080, one token each from $80 to $FF; inconclusive
    ///  without the user's ROM.
    /// </summary>
    /// <param name="rom">The ROM's file.</param>
    [TestMethod]
    [DataRow("m100.bin")]
    [DataRow("t102.bin")]
    public void KeywordsMatchTheRom(string rom)
    {
        byte[] bytes = Trs80Model100RomTests.Rom(rom);
        List<string> table = [];
        int at = 0x80;
        while (bytes[at] != 0x80)
        {
            string word = ((char)(bytes[at++] & 0x7F)).ToString();
            while ((bytes[at] & 0x80) == 0) { word += (char)bytes[at++]; }
            table.Add(word);
        }

        table.Should().Equal(Dialect.Keywords);
    }

    /// <summary>
    ///  The Model 100's ROM stores typed lines as the library tokenizes them, and the library reads the program back
    ///  from its RAM; inconclusive without the user's ROM.
    /// </summary>
    [TestMethod]
    public void TheRomStoresWhatTheLibraryTokenizes()
    {
        Trs80Model100Machine machine = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(machine, "BASIC\r");
        machine.RunSeconds(1);
        foreach (string line in s_typed)
        {
            Trs80Model100RomTests.Type(machine, line + "\r");
            machine.RunSeconds(0.3);
        }

        machine.RunSeconds(1);
        BasicProgram stored = BasicProgram.Read(Dialect, Model100FilesTests.Memory(machine));
        stored.Lines.Should().HaveCount(s_typed.Length);
        for (int index = 0; index < s_typed.Length; index++)
        {
            string text = Dialect.SplitLineNumber(s_typed[index], out int number);
            stored.Lines[index].Number.Should().Be(number);
            Convert.ToHexString(stored.Lines[index].Tokens.Span).Should().Be(Convert.ToHexString(Dialect.Tokenize(text)), s_typed[index]);
        }
    }

    /// <summary>
    ///  A program written through the library over the one BASIC has open runs, and the files after it move with it;
    ///  inconclusive without the user's ROM.
    /// </summary>
    [TestMethod]
    public void WrittenProgramsRun()
    {
        Trs80Model100Machine machine = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(machine, "BASIC\r");
        machine.RunSeconds(1);
        Trs80Model100RomTests.Type(machine, "OPEN \"NOTE\" FOR OUTPUT AS 1:PRINT #1,\"KEPT\":CLOSE\r");
        machine.RunSeconds(1);

        IBasicMemory memory = Model100FilesTests.Memory(machine);
        Model100FilesTests.Parse("10 FOR I=1 TO 3:PRINT I*7;:NEXT\n20 PRINT \"DONE\"\n30 OPEN \"NOTE\" FOR INPUT AS 1:INPUT #1,A$:CLOSE:PRINT A$\n").Write(memory);
        Trs80Model100RomTests.Type(machine, "RUN\r");
        machine.RunSeconds(2);

        string screen = string.Join("\n", machine.ScreenText());
        screen.Should().Contain(" 7  14  21").And.Contain("DONE").And.Contain("KEPT");
        BasicProgram.Read(Dialect, memory).Lines.Select(line => line.Number).Should().Equal(10, 20, 30);
    }

    /// <summary>
    ///  BASIC is at its prompt after RETURN on the menu's first entry, and not at the menu, in TEXT or while a program
    ///  runs; inconclusive without the user's ROM.
    /// </summary>
    [TestMethod]
    public void BasicsPromptIsSeenOnlyInBasic()
    {
        Trs80Model100Machine machine = Trs80Model100RomTests.Boot("m100.bin");
        IBasicMemory memory = Model100FilesTests.Memory(machine);
        Dialect.InDirectMode(memory).Should().BeFalse("the menu is running");
        Trs80Model100RomTests.Type(machine, "\r");
        machine.RunSeconds(1);
        Dialect.InDirectMode(memory).Should().BeTrue("RETURN on the menu's first entry starts BASIC");
        Trs80Model100RomTests.Type(machine, "10 GOTO 10\rRUN\r");
        machine.RunSeconds(1);
        Dialect.InDirectMode(memory).Should().BeFalse("line 10 runs");
        machine.Keyboard.Type(140).Should().BeTrue();
        machine.RunSeconds(1);
        Dialect.InDirectMode(memory).Should().BeTrue("BREAK stops the program");
        Trs80Model100RomTests.Type(machine, "MENU\r");
        machine.RunSeconds(1);
        Dialect.InDirectMode(memory).Should().BeFalse("the menu is running again");
        Trs80Model100RomTests.Type(machine, "TEXT\r");
        machine.RunSeconds(1);
        BasicProgram.Word(memory, 0xF652).Should().Be(0x5DFB, "TEXT set its error hook");
        Dialect.InDirectMode(memory).Should().BeFalse("TEXT is running");
    }

    /// <summary>
    ///  The debugger reads the variables and the FOR loop as the ROM leaves them, its numbers BCD and double precision
    ///  unless DEF'd or suffixed, and a value it writes reads back through BASIC's own PRINT; inconclusive without the
    ///  user's ROM.
    /// </summary>
    [TestMethod]
    public void VariablesAreTheRoms()
    {
        Trs80Model100Machine machine = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(machine, "BASIC\r");
        machine.RunSeconds(1);
        IBasicMemory memory = Model100FilesTests.Memory(machine);
        const string Program = """
            10 DEFSNG S:A%=-5:B=1.5:C=-0.001:D#=1/3:E$="HI":S=2.5:T!=123456:DIM F(3):F(1)=7
            20 FOR I%=1 TO 9:FOR S=2 TO 8.76543 STEP 0.123456:FOR L=5 TO 1 STEP -1:STOP

            """;

        Model100FilesTests.Parse(Program).Write(memory);
        Trs80Model100RomTests.Type(machine, "RUN\r");
        machine.RunSeconds(2);

        BasicVariables variables = new(Dialect, memory);
        Dictionary<string, BasicValue> values = variables.Simple().ToDictionary(variable => variable.Name, variable => variables.Read(variable.Kind, variable.ValueAddress));
        values.Keys.Should().Equal("A%", "B", "C", "D", "E$", "S", "T!", "I%", "L");
        values["A%"].Number.Should().Be(-5);
        values["B"].Number.Should().Be(1.5);
        values["C"].Number.Should().BeApproximately(-0.001, 1e-15);
        values["D"].Number.Should().BeApproximately(1.0 / 3, 1e-14);
        System.Text.Encoding.ASCII.GetString(values["E$"].Text ?? []).Should().Be("HI");
        values["S"].Number.Should().Be(2);
        values["T!"].Number.Should().Be(123456);
        BasicArray array = variables.Arrays().Should().ContainSingle().Which;
        array.Name.Should().Be("F");
        variables.Read(array.Kind, array.ElementsAddress + array.ElementSize).Number.Should().Be(7);

        int stack = BasicProgram.Word(memory, 0xFB9D);
        IReadOnlyList<BasicLoop> loops = variables.Loops(stack, 25, 7);
        loops.Select(loop => (loop.Step, loop.Limit)).Should().Equal((-1.0, 1.0), (0.123456, 8.76543), (1.0, 9.0));

        BasicVariable b = variables.Find("B").Should().NotBeNull().And.Subject.As<BasicVariable>();
        variables.Write(b.Kind, b.ValueAddress, new BasicValue(12.5));
        Trs80Model100RomTests.Type(machine, "PRINT B\r");
        machine.RunSeconds(1);
        machine.ScreenText().Should().Contain(" 12.5");

        // A string written goes where the ROM's own GETSPA would put it, so BASIC's next string does not overwrite it.
        BasicVariable e = variables.Find("E$").Should().NotBeNull().And.Subject.As<BasicVariable>();
        variables.Write(e.Kind, e.ValueAddress, BasicValue.Of("WORLD"u8.ToArray()));
        Trs80Model100RomTests.Type(machine, "F$=\"AB\"+\"C\":PRINT E$;F$\r");
        machine.RunSeconds(1);
        machine.ScreenText().Should().Contain("WORLDABC");
    }

    /// <summary>
    ///  The debugger's evaluator gives what BASIC's own PRINT does: a single's arithmetic and the functions in double
    ///  precision, 14 digits; integers kept by + - and *; CINT truncating; the logical operators' precedences. Only
    ///  the ROM's own square root and the like may differ, in the last digit. Inconclusive without the user's ROM.
    /// </summary>
    [TestMethod]
    public void ExpressionsAreTheRoms()
    {
        string[] expressions =
        [
            "1/3", "SQR(4)", "1.5*.1", "1234567", "123456", "2+3", "7/2", "CINT(2.7)", "CINT(-2.5)", "7 MOD 3",
            "5 EQV 3", "1 OR 2 XOR 3", "0 IMP 0", "2^10", "INT(-2.5)", "1.5+1", "30000+30000", "-1.5E3", "2.5#*2",
            "100*100", "ABS(-1/3)", "0.123456/7", "00.123456/7", "0.0123456/7", "1234567/7"
        ];

        Trs80Model100Machine machine = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(machine, "BASIC\r");
        machine.RunSeconds(1);
        BasicEvaluator evaluator = new(Dialect, Model100FilesTests.Memory(machine));
        List<string> differ = [];
        foreach (string expression in expressions)
        {
            Trs80Model100RomTests.Type(machine, $"CLS:PRINT {expression}\r");
            machine.RunSeconds(1);
            string printed = machine.ScreenText()[0].Trim();
            string ours = evaluator.Format(evaluator.Evaluate(expression));
            if (ours != printed) { differ.Add($"{expression}: BASIC {printed}, the evaluator {ours}"); }
        }

        differ.Should().BeEmpty();

        // The ROM's own square root is a digit off in the last place; the evaluator's is the double's.
        Trs80Model100RomTests.Type(machine, "CLS:PRINT SQR(2)\r");
        machine.RunSeconds(1);
        string root = evaluator.Format(evaluator.Evaluate("SQR(2)"));
        root.Should().HaveLength(15, "it has 14 digits");
        double basics = double.Parse(machine.ScreenText()[0].Trim(), System.Globalization.CultureInfo.InvariantCulture);
        double.Parse(root, System.Globalization.CultureInfo.InvariantCulture).Should().BeApproximately(basics, 1e-13);

        // A single BASIC stores rounds from the digits typed, as the debugger's writes do.
        Trs80Model100RomTests.Type(machine, "CLS:B!=.1234565:PRINT B!\r");
        machine.RunSeconds(1);
        machine.ScreenText()[0].Trim().Should().Be(".123457");
        Model100Numbers.Read(Model100Numbers.Write(0.1234565, 4)).Should().Be(0.123457);
    }

    /// <summary>
    ///  The Model 100's BCD numbers read and write as the ROM stored them (pinned, so no ROM is needed): an exponent
    ///  byte with the sign in bit 7 and the power of ten plus $40, then two digits a byte.
    /// </summary>
    /// <param name="hex">The bytes the ROM stored.</param>
    /// <param name="value">Their value.</param>
    [TestMethod]
    [DataRow("41150000", 1.5)]
    [DataRow("BE100000", -0.001)]
    [DataRow("46123456", 123456.0)]
    [DataRow("41200000", 2.0)]
    [DataRow("00000000", 0.0)]
    [DataRow("4115000000000000", 1.5)]
    [DataRow("C110000000000000", -1.0)]
    [DataRow("41230000", 2.3)]
    [DataRow("41570000", 5.7)]
    [DataRow("01100000", 1e-64)]
    [DataRow("7F999999", 9.99999e62)]
    [DataRow("4033333333333333", 0.33333333333333)]
    public void BcdNumbersAreTheRoms(string hex, double value)
    {
        byte[] bytes = Convert.FromHexString(hex);
        Model100Numbers.Read(bytes).Should().Be(value, "the nearest double to the digits");
        Convert.ToHexString(Model100Numbers.Write(value, bytes.Length)).Should().Be(hex);
    }

    /// <summary>
    ///  A third, the ROM's 1/3 as a double, rounds to its 14 digits, and a single to its 6; past the exponent's range is
    ///  an overflow, and below it zero.
    /// </summary>
    [TestMethod]
    public void BcdNumbersRound()
    {
        Convert.ToHexString(Model100Numbers.Write(1.0 / 3, 8)).Should().Be("4033333333333333");
        Convert.ToHexString(Model100Numbers.Write(2.0 / 3, 4)).Should().Be("40666667");

        // Rounded from the digits typed, as BASIC stores B!=.1234565, not from the binary value just below them.
        Convert.ToHexString(Model100Numbers.Write(0.1234565, 4)).Should().Be("40123457");
        Convert.ToHexString(Model100Numbers.Write(-0.1234565, 4)).Should().Be("C0123457");
        Convert.ToHexString(Model100Numbers.Write(9.999995, 4)).Should().Be("42100000", "the carry adds a digit");
        Convert.ToHexString(Model100Numbers.Write(1.5e10, 4)).Should().Be("4B150000");
        Convert.ToHexString(Model100Numbers.Write(0.001234, 4)).Should().Be("3E123400");
        Convert.ToHexString(Model100Numbers.Write(1.234565e-7, 4)).Should().Be("3A123457", "an exponent in the shortest form");
        Convert.ToHexString(Model100Numbers.Write(0.5, 4)).Should().Be("40500000", "fewer digits than the format");
        Convert.ToHexString(Model100Numbers.Write(1.000025, 4)).Should().Be("41100003", "its double is just below the half");
        Convert.ToHexString(Model100Numbers.Write(1.5e20, 8)).Should().Be("5515000000000000");
        Convert.ToHexString(Model100Numbers.Write(0.999999999999995, 8)).Should().Be("4110000000000000", "a double's carry");
        ((Action)(() => Model100Numbers.Write(1e70, 8))).Should().Throw<OverflowException>();
        double.IsNaN(Model100Numbers.Read(Convert.FromHexString("411A0000"))).Should().BeTrue("$1A is not two digits");
        Model100Numbers.Write(1e-70, 8).Should().OnlyContain(value => value == 0);
    }

    /// <summary>
    ///  The FOR loops on BASIC's stack read as the ROM pushed them (pinned): a double's, a single's and an integer's,
    ///  each 25 bytes, with a GOSUB's 7 above them.
    /// </summary>
    [TestMethod]
    public void LoopsAreTheRoms()
    {
        byte[] ram = new byte[0x10000];
        const int Stack = 0xF27D;
        string[] entries =
        [
            "8C000064004180",
            "816480FF05C11000000000000041100000000000000A003480",
            "815D800101412041204120412041200000000041800A002480",
            "81588001FFD700D700D700D700D7001680010009000A001680"
        ];

        Convert.FromHexString(string.Concat(entries)).CopyTo(ram, Stack);
        BasicVariables variables = new(Dialect, DelegateBasicMemory.Of(ram));
        IReadOnlyList<BasicLoop> loops = variables.Loops(Stack, 25, 7);
        loops.Should().Equal(
            new BasicLoop(0x8064, -1, 1, 10),
            new BasicLoop(0x805D, 2, 8, 10),
            new BasicLoop(0x8058, 1, 9, 10));
    }
}
