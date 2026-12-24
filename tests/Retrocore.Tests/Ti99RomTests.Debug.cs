// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

// The BASIC thread on TI BASIC: where it finds statements, errors and stops, and what it reads and writes of the
// program's variables.
public partial class Ti99RomTests
{
    // Expressions, evaluated by TI BASIC and by the debugger with ExpressionSetup's variables. STR$ of a number's
    // is what is compared.
    private static readonly string[] s_numberExpressions =
    [
        "1+2*3", "2*3+1", "(1+2)*3", "10-4-3", "100/10/5", "2^3^2", "-2^2", "2^-1", "2*-3", "-A*B", "- -A", "+A", "+-A",
        "-A+B", "-A=-A", "A=1.5", "A<>B", "A<B", "A>B", "A<=1.5", "A>=2", "1=1=-1", "1<2=2<3", "1+1=2", "A+B>B-A*2",
        "D(2)", "D(1+1)*2", "D(1.5)", "FNX(3)", "FNX(A)+FNC", "FNN(C$)", "1/3", "2/3", "1/0", "-1/0", "0/0",
        "1E100*1E100", "EXP(400)", "0^-1", "1E-100*1E-100", "VAL(\"1E99\")*1E99",
        ".1+.2=.3", "INT((.1+.7)*10)", "1E100*1E100/1E100",
        "1E10", "123456789012", "1.5E-7", "-.05", "0.1", "1E-5/3", "A^3", "2^.5", "B/7", "ABS(B)", "ATN(1)*4",
        "COS(1)", "EXP(1)", "INT(-1.5)", "INT(2.9)", "LOG(10)", "SGN(B)", "SGN(0)", "SIN(1)", "SQR(2)", "TAN(1)",
        "LEN(C$)", "LEN(\"\")", "ASC(C$)", "VAL(\" 12.5 \")", "VAL(\"-1E3\")", "VAL(STR$(A))", "VAL(\"+\")",
        "VAL(\"-\")", "VAL(\"E5\")",
        "X=.123456789012345", "(-Z)^-1",
        "POS(\"HELLO\",\"L\",1)", "POS(\"HELLO\",\"L\",4)", "POS(\"HELLO\",\"L\",5)", "POS(\"HELLO\",\"\",2)",
        "POS(\"HELLO\",\"O\",9)", "POS(\"HI\",\"\",9)", "C$=\"HI\"", "C$<\"HJ\"", "C$>\"H\"", "\"\"<C$",
        "CHR$(200)<\"A\"", "(\"A\"&\"B\")=\"AB\"", "(C$&\"X\")>C$"
    ];

    private static readonly string[] s_textExpressions =
    [
        "C$", "\"SAY \"\"HI\"\"\"", "C$&\"-\"&C$", "\"N\"&STR$(A*2)", "STR$(-.5)", "STR$(1E20)", "SEG$(\"HELLO\",2,3)",
        "SEG$(\"HELLO\",4,9)", "SEG$(\"HELLO\",9,1)", "SEG$(\"HELLO\",1,0)", "SEG$(C$&C$,1.5,2)", "CHR$(65)", "E$(1,2)",
        "NOTHING$", "FNT$(\"Q\")", "FND$"
    ];

    private const string ExpressionSetup = """
        10 A=1.5
        20 B=-7
        30 C$="HI"
        40 DIM D(3),E$(2,2)
        45 X=.123456789012345
        50 D(2)=9
        60 E$(1,2)="X"
        70 DEF FNX(X)=X*X+A
        80 DEF FNC=B*2
        90 DEF FNN(S$)=LEN(S$)*10
        100 DEF FNT$(T$)=T$&C$
        110 DEF FND$=C$&"!"
        """;

    // TI BASIC's program with its console, as the debugger sees them.
    private static (Ti99Machine Machine, Ti99DebugTarget Target, BasicRom Rom) Debugged(string model = "99-4a")
    {
        Ti99DebugTarget target = Launch(new() { ["model"] = model }, model == "99-4" ? s_original : null);
        target.AddSdkModules(new(), Path.Join(AppContext.BaseDirectory, "Inputs", "Ti99"));
        target.HasBasicSource.Should().BeTrue("the SDK's sources assemble to the console's ROMs");
        Go(target, 4 * Second);
        target.Basic.Should().BeNull("the title screen is up");
        Type(target.Machine, " ");
        Go(target, Second);
        target.Machine.Console.Typing.Type('1').Should().BeTrue();
        Until(target, () => target.BasicRom is { } rom && Place(target) == rom.Prompt);
        target.Basic.Should().BeSameAs(TiBasicDialect.Instance);
        target.BasicInDirectMode.Should().BeTrue();

        // The menu's 1 comes up: the 99/4 takes a 1 typed before that for the same one.
        Go(target, Second / 4);
        return (target.Machine, target, target.BasicRom ?? throw new AssertFailedException("hooks"));
    }

    /// <summary>
    ///  Each statement of a running program starts with its line and the address of its first token, which are where
    ///  the program's text has them; a typed statement is direct, and so is the prompt after the program.
    /// </summary>
    /// <param name="model">The console.</param>
    [TestMethod]
    [DataRow("99-4a")]
    [DataRow("99-4")]
    public void StatementsStartWithTheirLines(string model)
    {
        (Ti99Machine machine, Ti99DebugTarget target, BasicRom rom) = Debugged(model);
        Type(machine, "10 A=1\r20 PRINT A\r30 A=A+1\r");
        Press(machine, "B=5\r");
        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is not null);
        target.BasicInDirectMode.Should().BeTrue("B=5 is typed");
        Until(target, () => Place(target) == rom.Prompt);
        Go(target, Second);

        Press(machine, "RUN\r");
        Until(target, () => Place(target) == rom.Run);
        List<(int Line, int Address)> starts = [];
        Until(target, () =>
        {
            if (target.BasicStatementStart((ushort)target.ProgramCounter) is { } start)
            {
                starts.Add(start);
                target.BasicInDirectMode.Should().BeFalse();
                target.BasicCurrentLine.Should().Be(start.Line);
            }

            return rom.Stops.ContainsKey(Place(target));
        });

        IReadOnlyDictionary<int, int> lines = LineAddresses(machine);
        starts.Should().Equal((10, lines[10]), (20, lines[20]), (30, lines[30]));
        rom.Stops[Place(target)].Should().Be("PRGEND");
        target.BasicCurrentLine.Should().Be(30, "it is the last line that ran");
        Until(target, () => Place(target) == rom.Prompt);
        target.BasicInDirectMode.Should().BeTrue();
        target.BasicCurrentLine.Should().BeInRange(10, 30);
    }

    /// <summary>
    ///  An error is seen before it is shown, with the message the screen then has and its line; so is a FOR without
    ///  NEXT, which TI BASIC finds before the program runs.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="message">The error's message.</param>
    /// <param name="line">Its line, or 0 for none.</param>
    [TestMethod]
    [DataRow("10 A=1\r20 B=SQR(-1)\r", "BAD ARGUMENT", 20)]
    [DataRow("10 GOTO 50\r", "BAD LINE NUMBER", 10)]
    [DataRow("10 GOSUB 20\r20 A=\"X\"\r", "STRING-NUMBER MISMATCH", 20)]
    [DataRow("10 DIM A(3)\r20 A(4)=1\r", "BAD SUBSCRIPT", 20)]
    [DataRow("10 OPEN #1:\"DSK9.X\"\r", "I/O ERROR 00", 10)]
    [DataRow("10 PRINT #3:1\r", "FILE ERROR", 10)]
    [DataRow("10 A=VAL(\".\")\r", "BAD ARGUMENT", 10)]
    [DataRow("10 A=VAL(\"1E\")\r", "BAD ARGUMENT", 10)]
    [DataRow("10 A=SIN(2E10)\r", "BAD ARGUMENT", 10)]
    [DataRow("10 FOR I=1 TO SQR(-1)\r20 NEXT I\r", "BAD ARGUMENT", 10)]
    [DataRow("10 FOR I=1 TO 2 STEP SQR(-1)\r20 NEXT I\r", "BAD ARGUMENT", 10)]
    [DataRow("10 RETURN\r", "CAN'T DO THAT", 10)]
    [DataRow("10 NEXT I\r", "FOR-NEXT ERROR", 10)]
    [DataRow("10 X=5\r20 DEF F(X)=SQR(X)\r30 A=F(-1)\r", "BAD ARGUMENT", 30)]
    [DataRow("10 FOR I=1 TO 3\r20 A=1\r", "FOR-NEXT ERROR", 0)]
    public void ErrorsAreSeenBeforeTheyAreShown(string program, string message, int line)
    {
        (Ti99Machine machine, Ti99DebugTarget target, BasicRom rom) = Debugged();
        Type(machine, program);
        Go(target, Second);
        Press(machine, "RUN\r");
        Until(target, () => Place(target) == rom.Error
            || rom.Stops.GetValueOrDefault(Place(target)) == BasicRom.UnhookedError);

        target.BasicError().Should().Be((line == 0 ? BasicRom.NoLine : -1, message, false));
        BasicVariables variables = new(TiBasicDialect.Instance, Memory(machine));
        variables.Loops(target.BasicStack, 0, 0).Should().BeEmpty("no loop has started");
        if (program.Contains("F(X)", StringComparison.Ordinal))
        {
            BasicVariable parameter = variables.Find("X") ?? throw new AssertFailedException("X");
            variables.Read(parameter.Kind, parameter.ValueAddress).Number.Should().Be(-1, "the function's X");
        }

        if (line != 0)
        {
            target.BasicCurrentLine.Should().Be(line);
            target.BasicInDirectMode.Should().BeFalse();
        }

        Until(target, () => Place(target) == rom.Prompt);
        Message(machine).Should().StartWith(message);
    }

    /// <summary>
    ///  STOP and END stop at their own statement, a BREAK's line and CLEAR where TI BASIC shows * BREAKPOINT, and
    ///  CONTINUE goes on from there.
    /// </summary>
    /// <param name="model">The console.</param>
    [TestMethod]
    [DataRow("99-4a")]
    [DataRow("99-4")]
    public void StopsAreSeenOnTheirLines(string model)
    {
        (Ti99Machine machine, Ti99DebugTarget target, BasicRom rom) = Debugged(model);
        Type(machine, "10 A=1\r20 BREAK\r30 STOP\r");
        Press(machine, "RUN\r");
        Stop().Should().Be((BasicRom.Breakpoint, 20));
        Until(target, () => Place(target) == rom.Prompt);
        Message(machine).Should().Be("BREAKPOINT AT 20");
        Press(machine, "CONTINUE\r");
        Until(target, () => Place(target) == rom.Continue);
        Stop().Should().Be(("STOP", 30));
        Until(target, () => Place(target) == rom.Prompt);

        Type(machine, "20 GOTO 20\r");
        Press(machine, "RUN\r");
        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (20, _));
        target.EnterBasicPrompt(rom);
        Until(target, () => Place(target) == rom.Prompt);
        target.BasicInDirectMode.Should().BeTrue();
        Type(machine, "PRINT 6*7;A\r");
        Go(target, Second);
        Screen(machine).Should().Contain(" 42  1").And.NotContain("BREAKPOINT AT 30");

        (string Kind, int Line) Stop()
        {
            Until(target, () => rom.Stops.ContainsKey(Place(target)));
            return (rom.Stops[Place(target)], target.BasicCurrentLine);
        }
    }

    /// <summary>
    ///  GOSUBs are on the value stack between the FOR loops, most recent first, each with its line's place; the loops
    ///  have their limits, steps and lines.
    /// </summary>
    /// <param name="model">The console.</param>
    [TestMethod]
    [DataRow("99-4a")]
    [DataRow("99-4")]
    public void GosubsAndLoopsAreFoundOnTheValueStack(string model)
    {
        (Ti99Machine machine, Ti99DebugTarget target, _) = Debugged(model);
        Type(machine, "10 FOR I=1 TO 5 STEP 2\r20 GOSUB 100\r30 NEXT I\r40 END\r");
        Type(machine, "100 FOR J=10 TO 1 STEP -1\r110 GOSUB 200\r120 NEXT J\r130 RETURN\r200 K=J\r210 RETURN\r");
        Press(machine, "RUN\r");
        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (200, _));
        IReadOnlyDictionary<int, int> lines = LineAddresses(machine);
        target.BasicGosubs.Should().Equal((110, lines[110] - 1), (20, lines[20] - 1));

        BasicVariables variables = new(TiBasicDialect.Instance, Memory(machine));
        IReadOnlyList<BasicLoop> loops = variables.Loops(target.BasicStack, 0, 0);
        loops.Select(loop => (loop.Step, loop.Limit, loop.Line)).Should().Equal((-1.0, 1.0, 100), (2.0, 5.0, 10));
        loops[0].VariableAddress.Should().Be(variables.Find("j")?.ValueAddress);
        loops[1].VariableAddress.Should().Be(variables.Find("I")?.ValueAddress);
        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (120, _));
        target.BasicGosubs.Should().Equal((20, lines[20] - 1));
    }

    /// <summary>
    ///  Moving to another statement goes on from there, as a GOTO would.
    /// </summary>
    /// <param name="model">The console.</param>
    [TestMethod]
    [DataRow("99-4a")]
    [DataRow("99-4")]
    public void StatementsMove(string model)
    {
        (Ti99Machine machine, Ti99DebugTarget target, BasicRom rom) = Debugged(model);
        Type(machine, "10 PRINT \"TEN\"\r20 PRINT \"TWENTY\"\r30 PRINT \"THIRTY\"\r40 PRINT \"FORTY\"\r");
        Type(machine, "CALL CLEAR\r");
        Go(target, Second);
        Press(machine, "RUN\r");
        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (20, _));
        int forty = LineAddresses(machine)[40];
        target.SetBasicStatement(40, forty - 1);
        target.BasicStatementStart((ushort)target.ProgramCounter).Should().Be((40, forty));
        Until(target, () => Place(target) == rom.Prompt);
        Screen(machine).Should().Contain("TEN").And.Contain("FORTY").And.NotContain("TWENTY").And.NotContain("THIRTY");
        target.Invoking(at => at.SetBasicStatement(35, 0)).Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  The variables, arrays and functions are the symbols RUN made, and what is written there is what the program
    ///  then has: numbers, strings in new places, and so many strings that the space for them is collected.
    /// </summary>
    /// <param name="model">The console.</param>
    [TestMethod]
    [DataRow("99-4a")]
    [DataRow("99-4")]
    public void VariablesAreTheSymbols(string model)
    {
        (Ti99Machine machine, Ti99DebugTarget target, _) = Debugged(model);
        Type(machine, "10 OPTION BASE 1\r20 DEF F(X)=X+A\r30 DIM D(3),E$(2,3)\r40 A=-1.5\r50 C$=\"HI\"\r60 D(2)=9\r");
        Type(machine, "70 E$(1,3)=\"X\"\r80 E$(2,1)=\"Y\"\r90 PRINT C$;A;E$(2,1);D(3)\r100 C$=C$&E$(1,3)\r110 END\r");
        Press(machine, "RUN\r");
        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (90, _));
        BasicVariables variables = new(TiBasicDialect.Instance, Memory(machine));
        variables.Simple().Select(variable => (variable.Name, variable.Kind)).Should().BeEquivalentTo(
        [
            ("F", BasicVariableKind.Function), ("A", BasicVariableKind.Real), ("C$", BasicVariableKind.String)
        ]);

        BasicVariable a = variables.Find("a") ?? throw new AssertFailedException("A");
        variables.Read(a.Kind, a.ValueAddress).Number.Should().Be(-1.5);
        BasicVariable text = variables.Find("C$") ?? throw new AssertFailedException("C$");
        variables.Read(text.Kind, text.ValueAddress).Text.Should().Equal("HI"u8.ToArray());
        BasicArray numbers = variables.FindArray("D") ?? throw new AssertFailedException("D");
        (numbers.Dimensions, numbers.LowerBound).Should().BeEquivalentTo((new[] { 3 }, 1));
        variables.Read(numbers.Kind, numbers.ElementAddress([2])).Number.Should().Be(9);
        BasicArray texts = variables.FindArray("e$") ?? throw new AssertFailedException("E$");
        texts.Dimensions.Should().Equal(2, 3);
        Element(1, 3).Should().Be("X");
        Element(2, 1).Should().Be("Y");
        Element(2, 2).Should().BeEmpty();
        variables.Invoking(of => of.Create("NEW")).Should().Throw<InvalidOperationException>();

        // Each string of 250 characters leaves the last one's space free: 60 are more than all of VDP RAM.
        for (int index = 0; index < 60; index++)
        {
            variables.Write(text.Kind, text.ValueAddress, BasicValue.Of(new byte[250]));
        }

        variables.Write(text.Kind, text.ValueAddress, BasicValue.Of("WORLD"u8.ToArray()));
        variables.Write(a.Kind, a.ValueAddress, new(1234.5));
        variables.Write(numbers.Kind, numbers.ElementAddress([3]), new(-2));
        variables.Write(texts.Kind, texts.ElementAddress([2, 1]), BasicValue.Of([]));
        Element(1, 3).Should().Be("X", "it moved with the others");
        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (110, _));
        Screen(machine).Should().Contain("WORLD 1234.5 -2");
        variables.Read(text.Kind, text.ValueAddress).Text.Should().Equal("WORLDX"u8.ToArray());

        string Element(int first, int second) => Encoding.ASCII.GetString(
            variables.Read(texts.Kind, texts.ElementAddress([first, second])).Text ?? []);
    }

    /// <summary>
    ///  The debugger's numbers are TI BASIC's: STR$ writes what it writes, and VAL makes the bytes it makes of that.
    /// </summary>
    /// <param name="model">The console.</param>
    [TestMethod]
    [DataRow("99-4a")]
    [DataRow("99-4")]
    public void NumbersConvertAsTiBasicDoes(string model)
    {
        (Ti99Machine machine, Ti99DebugTarget target, _) = Debugged(model);
        List<double> values =
        [
            0, 1, -1, 10, 99, 100, 1234567890, 9999999999, 12345678901, 1E10, 1E127, -9.9999999999999E127, 1E-128,
            .1, .01, .001, .5, -.25, 1.5, 99.5, 100.25, 123456.789, 1234567890.5, 9999999999.5, 999999999.95, 1E-5,
            1E-6, 1E-9, 1E-10, 1E-11, 1.2345E-5, 1.23456789E-5, .00012345678912, .0012345678912, .012345678912,
            .12345678912, .99999999999, .099999999999, .0099999999999, .000099999999999, 9.9999999E-6, 1.5E-10,
            1.25E-9, 1.2345678E9, 1.2345678E12, 9.999996E99, 9.99999E99, 1E100, 1.23456789012345E-100
        ];

        Random random = new(1979);
        while (values.Count < 200)
        {
            double digits = random.NextInt64((long)Math.Pow(10, random.Next(1, 15)));
            double value = Math.Round(digits * Math.Pow(10, random.Next(-24, 12)), 14);
            values.Add(random.Next(2) == 0 ? value : -value);
        }

        Load(
            machine,
            """
            10 DIM N(200),R$(200),V(200)
            20 FOR I=1 TO 200
            30 R$(I)=STR$(N(I))
            40 V(I)=0
            50 IF SEG$(R$(I),LEN(R$(I)),1)="*" THEN 70
            60 V(I)=VAL(R$(I))
            70 NEXT I
            80 END
            """);

        Press(machine, "RUN\r");
        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (20, _));
        DelegateBasicMemory memory = Memory(machine);
        BasicVariables variables = new(TiBasicDialect.Instance, memory);
        BasicArray numbers = variables.FindArray("N") ?? throw new AssertFailedException("N");
        BasicArray texts = variables.FindArray("R$") ?? throw new AssertFailedException("R$");
        BasicArray read = variables.FindArray("V") ?? throw new AssertFailedException("V");
        for (int index = 0; index < values.Count; index++)
        {
            int address = numbers.ElementAddress([index + 1]);
            variables.Write(numbers.Kind, address, new(values[index]));
            variables.Read(numbers.Kind, address).Number.Should().BeApproximately(
                values[index],
                Math.Abs(values[index]) * 1E-12);
        }

        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (80, _), seconds: 200);
        BasicEvaluator evaluator = new(TiBasicDialect.Instance, memory);
        List<string> differences = [];
        for (int index = 0; index < values.Count; index++)
        {
            double value = variables.Read(numbers.Kind, numbers.ElementAddress([index + 1])).Number;
            string written = Encoding.ASCII.GetString(
                variables.Read(texts.Kind, texts.ElementAddress([index + 1])).Text ?? []);

            string made = evaluator.Format(new(new(value)));
            if (made != written) { differences.Add($"{value:R}: TI BASIC {written}, the debugger {made}"); }
            if (written.EndsWith('*')) { continue; }
            int address = read.ElementAddress([index + 1]);
            string bytes = Hex(address);
            variables.Write(read.Kind, address, evaluator.Evaluate($"VAL(\"{written}\")").Value);
            if (Hex(address) != bytes) { differences.Add($"{written}: TI BASIC {bytes}, the debugger {Hex(address)}"); }
        }

        string.Join('\n', differences).Should().BeEmpty();

        // Of 0 only the first two bytes count.
        string Hex(int address) => (memory.Read(address) | memory.Read(address + 1)) == 0
            ? "0"
            : Convert.ToHexString([.. Enumerable.Range(address, 8).Select(memory.Read)]);
    }

    /// <summary>
    ///  Expressions have the values TI BASIC gives them.
    /// </summary>
    /// <param name="model">The console.</param>
    [TestMethod]
    [DataRow("99-4a")]
    [DataRow("99-4")]
    public void ExpressionsHaveTiBasicsValues(string model)
    {
        (Ti99Machine machine, Ti99DebugTarget target, _) = Debugged(model);
        string[] expressions = [.. s_numberExpressions.Select(number => $"STR$({number})"), .. s_textExpressions];
        IEnumerable<string> assignments = expressions.Select((text, index) => $"{1000 + index} R$={text}");
        Load(machine, string.Join('\n', [ExpressionSetup, .. assignments, "9999 END\n"]));
        Press(machine, "RUN\r");
        Dictionary<string, (string, string)> functions = new(StringComparer.Ordinal)
        {
            ["FNX"] = ("X", "X*X+A"),
            ["FNC"] = ("", "B*2"),
            ["FNN"] = ("S$", "LEN(S$)*10"),
            ["FNT$"] = ("T$", "T$&C$"),
            ["FND$"] = ("", "C$&\"!\"")
        };

        BasicVariables variables = new(TiBasicDialect.Instance, Memory(machine));
        BasicEvaluator evaluator = new(
            TiBasicDialect.Instance,
            Memory(machine),
            name => functions.TryGetValue(name, out (string, string) function) ? function : null);

        Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (1000, _));
        List<string> differences = [];
        for (int index = 0; index < expressions.Length; index++)
        {
            int line = 1000 + index;
            string made = Encoding.Latin1.GetString(evaluator.Evaluate(expressions[index]).Value.Text ?? []);
            Until(target, () => target.BasicStatementStart((ushort)target.ProgramCounter) is (int at, _) && at > line);
            BasicVariable result = variables.Find("R$") ?? throw new AssertFailedException("R$");
            string given = Encoding.Latin1.GetString(variables.Read(result.Kind, result.ValueAddress).Text ?? []);
            if (made != given) { differences.Add($"{expressions[index]}: TI BASIC {given}, the debugger {made}"); }
        }

        string.Join('\n', differences).Should().BeEmpty();

        // Names the program doesn't have, and what is refused.
        Math.Abs(evaluator.Evaluate("SIN(1.5E10)").Value.Number).Should().BeLessThan(1, "it still has a quadrant");
        evaluator.Evaluate("NEWNAME").Value.Number.Should().Be(0);
        evaluator.Evaluate("NEWARRAY(3)").Value.Number.Should().Be(0);
        evaluator.Format(evaluator.Evaluate("\"A\"\"\"&C$")).Should().Be("\"A\"\"HI\"");
        evaluator.Invoking(of => BasicEvaluator.IsTrue(of.Evaluate("C$"), TiBasicDialect.Instance))
            .Should().Throw<FormatException>("IF takes no string");

        foreach (string wrong in (string[])["", "1+", "A$+1", "RND", "EOF(1)", "D(4)", "D", "A(1)", "{$C7}",
            "{$C7}{$FF}", "(-8)^.5", "SIN(2E10)", "TAN(-2E10)", "VAL(\".\")", "VAL(\"1E\")",
            "VAL(CHR$(10))", "VAL(\"5\"&CHR$(10))", "(1", "1 2",
            "SQR(-1)", "FNX", "C$*2", "\"A", "PRINT", "ASC(\"\")", "CHR$(-1)", "NEWARRAY(11)", "C$&\"X\">C$"])
        {
            evaluator.Invoking(of => of.Evaluate(wrong)).Should().Throw<FormatException>(wrong);
        }
    }

    /// <summary>
    ///  A TI BASIC file launched on the TI-99/4A or the 99/4 stops at a breakpoint on its line, with the BASIC
    ///  thread's frame and variables there, steps to the next line, and stops at an error with TI BASIC's message.
    /// </summary>
    /// <param name="model">The console.</param>
    [TestMethod]
    [DataRow("99-4a")]
    [DataRow("99-4")]
    [Timeout(300000)]
    public void LaunchedFileStopsAtItsBreakpointsAndErrors(string model)
    {
        string program = Path.Join(
            Path.GetTempPath(),
            $"retrocore-ti99-{Environment.ProcessId}-{Guid.NewGuid():N}.tibasic.bas");

        File.WriteAllText(
            program,
            "10 DEF F(X)=X*A\n20 DIM D(3)\n25 A=1\n30 GOSUB 60\n40 C=SQR(-B)\n50 END\n60 B=A+1\n70 RETURN\n");

        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "ti99-4a",
                ["model"] = model,
                ["roms"] = "sdk",
                ["basic"] = program,
                ["stopOnEntry"] = false,
                ["speed"] = "max",
                ["sound"] = "off"
            });

            JsonObject capabilities = client.Event("capabilities");
            JsonArray offered = capabilities["capabilities"]?["exceptionBreakpointFilters"] as JsonArray ?? [];
            offered.Select(filter => filter?["filter"]?.GetValue<string>())
                .Should().Contain(["basicErrors", "basicStop"]);

            JsonArray lines = [new JsonObject { ["line"] = 7 }];
            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = program },
                ["breakpoints"] = lines
            });

            JsonArray filters = ["basicErrors"];
            client.Request("setExceptionBreakpoints", new() { ["filters"] = filters });
            client.Request("configurationDone", []);

            JsonObject stop = client.Event("stopped", TimeSpan.FromMinutes(4));
            stop.String("reason").Should().Be("breakpoint", stop.ToJsonString());
            JsonArray frames = Frames();
            frames.OfType<JsonObject>().Select(frame => frame.Int("line")).Should().StartWith([7, 4]);
            int frame = (int?)frames[0]?["id"] ?? throw new AssertFailedException("No frame.");
            Scope(frame, "Variables").Should().Contain(["A=1", "B=0"]);
            Scope(frame, "Functions").Should().Equal("F=F(X) = X*A");
            IEnumerable<string> rows = Scope(frame, "Program");
            rows.Should().Contain(["Current line=60", "Next DATA=none"]);
            rows.Should().Contain(row => row.StartsWith("Program=$", StringComparison.Ordinal));
            client.Request("evaluate", new() { ["expression"] = "F(4)+B", ["frameId"] = frame })
                .String("result").Should().Be("4");

            client.Request("setExpression", new() { ["expression"] = "a", ["value"] = "2.5", ["frameId"] = frame });
            client.Request("setExpression", new()
            {
                ["expression"] = "D(1.5)",
                ["value"] = "7",
                ["frameId"] = frame
            });

            client.Request("evaluate", new() { ["expression"] = "D(2)", ["frameId"] = frame })
                .String("result").Should().Be("7");

            client.Request("next", new() { ["threadId"] = 2 });
            client.Event("stopped").String("reason").Should().Be("step");
            Frames()[0]?["line"]?.GetValue<int>().Should().Be(8);
            Scope(frame, "Variables").Should().Contain(["A=2.5", "B=3.5"]);

            client.Request("continue", new() { ["threadId"] = 2 });
            stop = client.Event("stopped");
            stop.String("reason").Should().Be("exception");
            stop.String("description").Should().Be("BAD ARGUMENT in 40.");
            client.Request("retro/basic/program", []).String("text").Should().Be(File.ReadAllText(program));

            JsonArray Frames() =>
                client.Request("stackTrace", new() { ["threadId"] = 2 })["stackFrames"] as JsonArray ?? [];

            IEnumerable<string> Scope(int of, string name)
            {
                JsonArray scopes = client.Request("scopes", new() { ["frameId"] = of })["scopes"] as JsonArray ?? [];
                JsonObject scope = scopes.OfType<JsonObject>().Single(found => found.String("name") == name);
                JsonArray variables = client.Request("variables", new()
                {
                    ["variablesReference"] = scope.Int("variablesReference")
                })["variables"] as JsonArray ?? [];

                return [.. variables.OfType<JsonObject>().Select(
                    variable => $"{variable.String("name")}={variable.String("value")}")];
            }
        }
        finally
        {
            File.Delete(program);
        }
    }

    // Writes a program into the machine's memory, as at the prompt.
    private static void Load(Ti99Machine machine, string source)
    {
        BasicParseResult parsed = BasicProgram.Parse(source, BasicDialect.TiBasic);
        BasicProgram program = parsed.Program ?? throw new AssertFailedException(string.Join('\n', parsed.Diagnostics));
        program.Write(Memory(machine));
    }

    private static IReadOnlyDictionary<int, int> LineAddresses(Ti99Machine machine) =>
        TiBasicDialect.Instance.LineAddresses(Memory(machine)) ?? throw new AssertFailedException("the lines' table");

    // Starts typing, without waiting for TI BASIC to take the keys.
    private static void Press(Ti99Machine machine, string text)
    {
        foreach (char character in text) { machine.Console.Typing.Type(character).Should().BeTrue(); }
    }

    private static ushort Place(Ti99DebugTarget target) => target.BasicPlace((ushort)target.ProgramCounter);

    private static void Go(Ti99DebugTarget target, uint cycles) => target.RunCycles((int)cycles);

    // Steps until the condition holds.
    private static void Until(Ti99DebugTarget target, Func<bool> condition, int seconds = 30)
    {
        ulong limit = target.Machine.Console.Processor.Clocks + ((ulong)seconds * Second);
        while (target.Machine.Console.Processor.Clocks < limit)
        {
            target.StepCycle();
            if (condition()) { return; }
        }

        throw new AssertFailedException("The condition never held:\n" + Screen(target.Machine));
    }
}
