// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

// TI Extended BASIC in the debugger, against the cartridge on the console, with the 32K memory expansion and without.
public partial class Ti99RomTests
{
    private const string SubprogramText = """
        10 DIM N(3),M$(2)
        20 A$="HI" :: B=1.5 :: N(2)=7 :: M$(1)="Q" :: DEF F(X)=X+1 ! A FUNCTION
        30 FOR I=1 TO 5 STEP 2 :: GOSUB 60 :: NEXT I
        40 END
        60 PRINT 1 :: CALL S(B,A$,N(),M$(),(B),3,"T",N(2)) :: PRINT A$;B;N(3);M$(2)
        70 RETURN
        80 SUB S(P,Q$,R(),T$(),U,V,W$,Z)
        90 DEF F(X)=X*100 :: L=F(9) :: CALL T(P,Q$,R()) :: FOR J=2 TO 4 :: K=J
        100 NEXT J
        110 SUBEND
        120 SUB T(P1,P2$,P3())
        130 P1=P1+1 :: P1=P1-1
        140 SUBEND
        """;

    // Extended BASIC at its prompt with its console, as the debugger sees them.
    private static (Ti99Machine Machine, Ti99DebugTarget Target, BasicRom Rom) DebuggedExtended(bool expansion)
    {
        RequireDumps(s_extendedCartridge);
        Ti99DebugTarget target = Launch(new JsonObject { ["memoryExpansion"] = expansion });
        byte[][] chips = [.. s_extendedCartridge.Select(dump => File.ReadAllBytes(Path.Join(RomRoot, dump)))];
        target.Machine.Insert(new Ti99Cartridge(chips[0], chips[1], chips[2]));
        target.Machine.PowerOn();
        target.AddSdkModules(new(), Path.Join(AppContext.BaseDirectory, "Inputs", "Ti99"));
        target.HasBasicSource.Should().BeTrue();
        Go(target, 4 * Second);
        target.Basic.Should().BeNull("the title screen is up");
        Type(target.Machine, " ");
        Go(target, Second);
        target.Machine.Console.Typing.Type(target.BasicPromptKey(dialect: null)).Should().BeTrue();
        Until(target, () => target.BasicRom is { } rom && Place(target) == rom.Prompt);
        target.Basic.Should().BeSameAs(BasicDialect.TiExtendedBasic);
        target.BasicInDirectMode.Should().BeTrue();
        return (target.Machine, target, target.BasicRom ?? throw new AssertFailedException("hooks"));
    }

    private static void LoadExtended(Ti99Machine machine, string source)
    {
        BasicParseResult parsed = BasicProgram.Parse(source, BasicDialect.TiExtendedBasic);
        BasicProgram program = parsed.Program ?? throw new AssertFailedException(string.Join('\n', parsed.Diagnostics));
        program.Write(Memory(machine));
    }

    private static bool At(Ti99DebugTarget target, int line) =>
        !target.BasicInDirectMode
            && target.BasicStatementStart((ushort)target.ProgramCounter) is (int at, _)
            && at == line;

    /// <summary>
    ///  The console's TI BASIC is still there with the cartridge in, and is what the debugger sees when it is chosen.
    /// </summary>
    [TestMethod]
    public void TiBasicIsFoundWithTheCartridgeIn()
    {
        (Ti99Machine machine, Ti99DebugTarget target, _) = DebuggedExtended(expansion: false);
        target.BasicPromptKey(dialect: null).Should().Be('2');
        target.BasicPromptKey(BasicDialect.TiExtendedBasic).Should().Be('2');
        target.BasicPromptKey(BasicDialect.TiBasic).Should().Be('1');
        Press(machine, "BYE\r");
        Go(target, 4 * Second);
        target.Basic.Should().BeNull("the title screen is up");
        Type(machine, " ");
        Go(target, Second);
        machine.Console.Typing.Type('1').Should().BeTrue();
        Until(target, () => target.BasicRom is { } rom && Place(target) == rom.Prompt);
        target.Basic.Should().BeSameAs(BasicDialect.TiBasic);
    }

    /// <summary>
    ///  Each statement of a line starts with the line's number and its own first token's address, and the one
    ///  right after THEN or ELSE is its IF's.
    /// </summary>
    /// <param name="expansion">Whether the 32K memory expansion is fitted.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ExtendedStatementsStartWithTheirLines(bool expansion)
    {
        (Ti99Machine machine, Ti99DebugTarget target, BasicRom rom) = DebuggedExtended(expansion);
        LoadExtended(
            machine,
            "10 A=1 :: PRINT A ! ONE\n20 IF A=1 THEN B=2 :: C=3 ELSE D=4\n30 IF A=2 THEN 10 ELSE STOP\n");

        Type(machine, "BREAK 20\rUNBREAK\r");
        Press(machine, "RUN\r");
        Until(target, () => Place(target) == rom.Run);
        List<(int Line, int Address)> starts = [];
        Until(target, () =>
        {
            if (target.BasicStatementStart((ushort)target.ProgramCounter) is { } start)
            {
                starts.Add(start);
                target.BasicInDirectMode.Should().BeFalse();
            }

            return rom.Stops.ContainsKey(Place(target));
        });

        IReadOnlyDictionary<int, int> lines = BasicDialect.TiExtendedBasic.LineAddresses(Memory(machine))
            ?? throw new AssertFailedException("the lines' table");

        starts.Should().Equal(
            (10, lines[10]),
            (10, lines[10] + 6),
            (20, lines[20]),
            (20, lines[20] + 13),
            (30, lines[30]));

        rom.Stops[Place(target)].Should().Be("STOP");
        target.BasicCurrentLine.Should().Be(30);
        Until(target, () => Place(target) == rom.Prompt);
        target.BasicInDirectMode.Should().BeTrue();
    }

    /// <summary>
    ///  An error is seen before it is shown, with the message the screen then has, the code that CALL ERR gives and its
    ///  line, and whether ON ERROR takes it.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="code">The error's code.</param>
    /// <param name="message">The error's message.</param>
    /// <param name="line">Its line.</param>
    [TestMethod]
    [DataRow("10 A=1 :: B=SQR(-1)\n", 74, "BAD ARGUMENT", 10)]
    [DataRow("10 GOTO 50\n", 60, "LINE NOT FOUND", 10)]
    [DataRow("10 A=1\n20 CALL S(A)\n30 SUB S(B)\n40 B=\"X\"\n50 SUBEND\n", 24, "STRING-NUMBER MISMATCH", 40)]
    [DataRow("10 OPEN #1:\"DSK9.X\"\n", 130, "I/O ERROR 00", 10)]
    [DataRow("10 FOR I=1 TO SQR(-1) :: NEXT I\n", 74, "BAD ARGUMENT", 10)]
    [DataRow("10 FOR I=1 TO 2 STEP SQR(-1) :: NEXT I\n", 74, "BAD ARGUMENT", 10)]
    [DataRow("10 FOR I=1 TO 3\n20 A=1\n", 44, "FOR-NEXT NESTING", 20)]
    public void ExtendedErrorsAreSeenBeforeTheyAreShown(string program, int code, string message, int line)
    {
        (Ti99Machine machine, Ti99DebugTarget target, BasicRom rom) = DebuggedExtended(expansion: true);
        LoadExtended(machine, program);
        Press(machine, "RUN\r");
        Until(target, () => Place(target) == rom.Error);
        target.BasicError().Should().Be((code, message, false));
        target.BasicCurrentLine.Should().Be(line);
        target.BasicInDirectMode.Should().BeFalse();
        new BasicVariables(BasicDialect.TiExtendedBasic, Memory(machine)).Loops(target.BasicStack, 0, 0)
            .Should().BeEmpty("no loop has started");

        Until(target, () => Place(target) == rom.Prompt);
        Screen(machine).Should().Contain(message);

        // ON ERROR can't take a FOR without NEXT, found before the program starts, nor line 3 run in a subprogram,
        // which has no C and T.
        if (code is 44 or 24) { return; }
        LoadExtended(machine, "1 ON ERROR 3\n2 GOTO 10\n3 CALL ERR(C,T) :: STOP\n" + program);
        Press(machine, "RUN\r");
        Until(target, () => Place(target) == rom.Error);
        target.BasicError().Should().Be((code, message, true));
        Until(target, () => rom.Stops.ContainsKey(Place(target)));
        new BasicEvaluator(BasicDialect.TiExtendedBasic, Memory(machine)).Evaluate("C").Value.Number.Should().Be(code);
    }

    /// <summary>
    ///  In a subprogram the variables are its own, with its parameters where the caller's variables are, the calls are
    ///  its CALL and the GOSUB that is in, and the loops are its own; after it they are the caller's again.
    /// </summary>
    /// <param name="expansion">Whether the 32K memory expansion is fitted.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SubprogramsHaveTheirVariablesAndCalls(bool expansion)
    {
        (Ti99Machine machine, Ti99DebugTarget target, _) = DebuggedExtended(expansion);
        LoadExtended(machine, SubprogramText);
        Press(machine, "RUN\r");
        DelegateBasicMemory memory = Memory(machine);
        BasicVariables variables = new(BasicDialect.TiExtendedBasic, memory);
        BasicEvaluator evaluator = new(BasicDialect.TiExtendedBasic, memory);
        Until(target, () => At(target, 130));
        evaluator.Format(evaluator.Evaluate("P2$&STR$(P1)&STR$(P3(2))")).Should().Be("\"HI1.57\"");
        Until(target, () => At(target, 100));
        IReadOnlyDictionary<int, int> lines = BasicDialect.TiExtendedBasic.LineAddresses(memory)
            ?? throw new AssertFailedException("the lines' table");

        IReadOnlyList<(int Line, int TextPointer, string Kind)> calls = target.BasicCalls
            ?? throw new AssertFailedException("calls");

        calls.Select(call => (call.Line, call.Kind)).Should().Equal((60, "CALL"), (30, "GOSUB"));
        calls[0].TextPointer.Should().BeInRange(lines[60] + 7, lines[60] + 50);
        calls[1].TextPointer.Should().BeInRange(lines[30], lines[30] + 25);

        variables.Simple().Select(variable => variable.Name)
            .Should().BeEquivalentTo("P", "Q$", "U", "V", "W$", "Z", "F", "L", "J", "K");

        variables.Arrays().Select(array => array.Name).Should().BeEquivalentTo("R", "T$");
        (string Expression, string Value)[] values =
        [
            ("P", "1.5"), ("Q$", "\"HI\""), ("R(2)", "7"), ("T$(1)", "\"Q\""), ("U", "1.5"), ("V", "3"),
            ("W$", "\"T\""), ("Z", "7"), ("L", "900"), ("J", "2")
        ];

        foreach ((string expression, string value) in values)
        {
            evaluator.Format(evaluator.Evaluate(expression)).Should().Be(value, expression);
        }

        BasicLoop loop = variables.Loops(target.BasicStack, 0, 0).Should().ContainSingle().Subject;
        (loop.Limit, loop.Step, loop.Line).Should().Be((4, 1, 90));
        loop.VariableAddress.Should().Be(variables.Find("J")?.ValueAddress);

        // What the subprogram shares is the caller's.
        Write("P", new(2.5));
        Write("Q$", BasicValue.Of("LONGER"u8.ToArray()));
        BasicArray numbers = variables.FindArray("R") ?? throw new AssertFailedException("R");
        variables.Write(numbers.Kind, numbers.ElementAddress([3]), new(-2));
        BasicArray texts = variables.FindArray("T$") ?? throw new AssertFailedException("T$");
        variables.Write(texts.Kind, texts.ElementAddress([2]), BasicValue.Of("END"u8.ToArray()));
        Until(target, () => At(target, 70));
        Screen(machine).Should().Contain("LONGER 2.5 -2 END");
        target.BasicCalls.Should().ContainSingle().Which.Line.Should().Be(30);
        evaluator.Format(evaluator.Evaluate("A$&STR$(B)&M$(2)")).Should().Be("\"LONGER2.5END\"");
        loop = variables.Loops(target.BasicStack, 0, 0).Should().ContainSingle().Subject;
        (loop.Limit, loop.Step, loop.Line).Should().Be((5, 2, 30));
        loop.VariableAddress.Should().Be(variables.Find("I")?.ValueAddress);

        // Strings enough to fill VDP RAM: the space is collected.
        for (int index = 0; index < 60; index++) { Write("A$", BasicValue.Of(new byte[250])); }
        Write("A$", BasicValue.Of("AGAIN"u8.ToArray()));
        evaluator.Format(evaluator.Evaluate("A$&M$(1)&M$(2)")).Should().Be("\"AGAINQEND\"");
        Until(target, () => At(target, 100));
        evaluator.Format(evaluator.Evaluate("Q$")).Should().Be("\"AGAIN\"");

        void Write(string name, BasicValue value)
        {
            BasicVariable variable = variables.Find(name) ?? throw new AssertFailedException(name);
            variables.Write(variable.Kind, variable.ValueAddress, value);
        }
    }

    /// <summary>
    ///  STOP, CLEAR's and BREAK's breakpoints and the end are seen, CON goes on, a program goes on from another
    ///  statement, and one left in a subprogram's middle for the prompt leaves the subprogram's
    ///  variables there.
    /// </summary>
    [TestMethod]
    public void ExtendedProgramsStopAndMove()
    {
        (Ti99Machine machine, Ti99DebugTarget target, BasicRom rom) = DebuggedExtended(expansion: true);
        LoadExtended(
            machine,
            "10 A=1 :: BREAK\n20 STOP\n30 CALL S :: PRINT \"BACK\"\n40 SUB S :: C=5\n50 GOTO 50\n60 SUBEND\n");

        Press(machine, "RUN\r");
        Stop().Should().Be((BasicRom.Breakpoint, 10));
        Until(target, () => Place(target) == rom.Prompt);
        Message(machine).Should().StartWith("BREAKPOINT IN 10");
        Press(machine, "CON\r");
        Until(target, () => Place(target) == rom.Continue);
        Stop().Should().Be(("STOP", 20));
        Until(target, () => Place(target) == rom.Prompt);
        Press(machine, "RUN 20\r");
        Until(target, () => At(target, 20));
        int thirty = BasicDialect.TiExtendedBasic.LineAddresses(Memory(machine))?[30] ?? 0;
        target.SetBasicStatement(30, thirty - 1);
        target.BasicStatementStart((ushort)target.ProgramCounter).Should().Be((30, thirty));
        Until(target, () => At(target, 50));
        target.EnterBasicPrompt(rom);
        Until(target, () => Place(target) == rom.Prompt);
        target.BasicInDirectMode.Should().BeTrue();
        Type(machine, "PRINT 6*7;A;C\r");
        Go(target, Second);
        Screen(machine).Should().Contain(" 42  0  5").And.NotContain("BACK");

        // As after an error there.
        LoadExtended(machine, "10 A=1\n20 CALL S\n30 SUB S :: C=5\n40 X=SQR(-1)\n50 SUBEND\n");
        Type(machine, "RUN\rPRINT 7*7;A;C\r");
        Go(target, Second);
        Screen(machine).Should().Contain(" 49  0  5");

        // A warning is no stop, but for after ON WARNING STOP, and ON ERROR takes none.
        LoadExtended(machine, "10 ON ERROR 30 :: X=1/0\n20 ON WARNING STOP :: X=1/0\n30 END\n");
        Press(machine, "RUN\r");
        Stop().Should().Be((BasicRom.UnhookedError, 20));
        target.BasicError().Should().Be((10, "NUMERIC OVERFLOW", false));
        Until(target, () => Place(target) == rom.Prompt);

        // The main program ends at the first SUB.
        LoadExtended(machine, "10 A=1\n20 SUB S\n30 SUBEND\n");
        Press(machine, "RUN\r");
        Stop().Should().Be(("STOP", 20));

        (string Kind, int Line) Stop()
        {
            Until(target, () => rom.Stops.ContainsKey(Place(target)));
            return (rom.Stops[Place(target)], target.BasicCurrentLine);
        }
    }

    private static readonly string[] s_extendedExpressions =
    [
        "STR$(1 OR 6 AND 3)", "STR$(5 XOR 3 AND 1)", "STR$(NOT 0)", "STR$(NOT 5=5)", "STR$(NOT 3 AND 6)",
        "STR$(NOT NOT 7)", "STR$(1.5 AND 3)", "STR$(-1.5 OR 0)", "STR$(-2.5 XOR 1)", "STR$(A=1.5 AND B<0)",
        "STR$(1 OR 2 XOR 3)", "STR$(-NOT 4)", "STR$(2+NOT 4)", "STR$(1=1 OR 2)", "STR$(32767 AND -32768)",
        "STR$(MAX(3,-5))", "STR$(MIN(3,-5))", "STR$(MAX(A,B)*2)", "STR$(PI)", "STR$(PI*2)", "STR$(PI-3.1415926535)",
        "RPT$(C$,3)", "RPT$(C$,0)", "RPT$(\"\",9)", "STR$(LEN(RPT$(\"ABC\",85)))", "RPT$(C$,1.5)", "C$&\"-\"&C$",
        "STR$(C$&\"X\"=\"HIX\")", "SEG$(\"HELLO\",2,3)", "SEG$(\"HELLO\",9,1)", "SEG$(\"HELLO\",1,0)", "CHR$(321)",
        "STR$(POS(\"HELLO\",\"L\",1))", "STR$(POS(\"HELLO\",\"L\",5))", "STR$(POS(\"HELLO\",\"\",2))",
        "STR$(POS(\"HI\",\"\",9))", "STR$(VAL(\" 12 \"))", "STR$(VAL(\"-1.5E3\"))", "STR$(ASC(\"\"\"\"))",
        "STR$(-2^2)", "STR$(2^3^2)", "STR$(2^-1)", "STR$(-A^2)", "STR$(1/3)", "STR$(1E20)", "STR$(-.5)", "STR$(1/0)",
        "STR$(SIN(1))", "STR$(COS(1))", "STR$(TAN(1))", "STR$(ATN(1)*4)", "STR$(EXP(1))", "STR$(LOG(10))",
        "STR$(SQR(2))", "STR$(INT(-1.5))", "STR$(SGN(B))", "STR$(ABS(B))", "STR$(C$<\"HJ\")", "STR$(\"\"<C$)",
        "STR$(CHR$(200)<\"A\")", "STR$(1<2=-1)", "STR$(3-2-1)", "STR$(.1+.2)", "STR$(D(2))", "E$(1,2)",
        "STR$(FNX(3))", "FNT$(\"Q\")", "STR$(NEWNAME)", "STR$(VAL(\"+\"))"
    ];

    private static readonly string[] s_extendedRefused =
        ["STRING-NUMBER MISMATCH", "BAD VALUE", "BAD ARGUMENT", "SYNTAX ERROR", "NUMERIC OVERFLOW"];

    /// <summary>
    ///  Expressions have the values Extended BASIC gives them, and those it refuses are refused.
    /// </summary>
    [TestMethod]
    public void ExpressionsHaveExtendedBasicsValues()
    {
        (Ti99Machine machine, Ti99DebugTarget target, _) = DebuggedExtended(expansion: true);
        IEnumerable<string> assignments = s_extendedExpressions.Select((text, index) => $"{1000 + index} R$={text}");
        LoadExtended(machine, string.Join(
            '\n',
            [
                "10 A=1.5 :: B=-7 :: C$=\"HI\" :: DIM D(3),E$(2,2) :: D(2)=9 :: E$(1,2)=\"X\"",
                "20 DEF FNX(X)=X*X+A :: DEF FNT$(T$)=T$&C$ ! WITH A REMARK",
                "30 ON WARNING NEXT :: ON ERROR 9000",
                .. assignments,
                "8999 GOTO 9999",
                "9000 ON ERROR 9000 :: RETURN NEXT",
                "9999 END\n"
            ]));

        Press(machine, "RUN\r");
        DelegateBasicMemory memory = Memory(machine);
        BasicVariables variables = new(BasicDialect.TiExtendedBasic, memory);
        BasicEvaluator evaluator = new(BasicDialect.TiExtendedBasic, memory, name => name switch
        {
            "FNX" => ("X", "X*X+A"),
            "FNT$" => ("T$", "T$&C$ ! WITH A REMARK"),
            _ => null
        });

        Until(target, () => At(target, 1000));
        List<string> differences = [];
        for (int index = 0; index < s_extendedExpressions.Length; index++)
        {
            string made;
            bool refused = false;
            try
            {
                made = Encoding.Latin1.GetString(evaluator.Evaluate(s_extendedExpressions[index]).Value.Text ?? []);
            }
            catch (FormatException exception)
            {
                made = exception.Message;
                refused = true;
            }

            Until(
                target,
                () => At(target, 1001 + index) || At(target, 8999) || Place(target) == target.BasicRom?.Error);

            BasicVariable result = variables.Find("R$") ?? throw new AssertFailedException("R$");
            string given = Place(target) == target.BasicRom?.Error
                ? target.BasicError().Message
                : Encoding.Latin1.GetString(variables.Read(result.Kind, result.ValueAddress).Text ?? []);

            if (Place(target) == target.BasicRom?.Error)
            {
                Until(target, () => At(target, 1001 + index) || At(target, 8999));
            }

            if (refused ? !s_extendedRefused.Contains(given) : made != given)
            {
                differences.Add($"{s_extendedExpressions[index]}: Extended BASIC {given}, the debugger {made}");
            }
        }

        string.Join('\n', differences).Should().BeEmpty();
        string[] refusals =
        [
            "", "1 AND", "NOT", "C$ AND 1", "NOT C$", "40000 OR 1", "MAX(1)", "MIN(C$,1)", "RPT$(C$,-1)", "RPT$(1,1)",
            "PI(1)", "REC(1)", "EOF(1)", "RND", "A :: B", "MAX", "1 NOT 2", "ASC(\"\")"
        ];

        foreach (string wrong in refusals)
        {
            evaluator.Invoking(of => of.Evaluate(wrong)).Should().Throw<FormatException>(wrong);
        }
    }

    /// <summary>
    ///  An Extended BASIC file launched with the cartridge stops at a breakpoint in a subprogram, with a frame for each
    ///  call, and its own function, steps out and over, and stops at an error with its code.
    /// </summary>
    /// <param name="model">The console.</param>
    [TestMethod]
    [DataRow("99-4a")]
    [DataRow("99-4")]
    [Timeout(300000)]
    public void LaunchedExtendedFileStopsInItsSubprogram(string model)
    {
        RequireDumps(s_extendedCartridge);
        string folder = Directory.CreateTempSubdirectory("retrocore-tixb-").FullName;
        try
        {
            string program = Path.Join(folder, "program.bas");
            File.WriteAllText(program, SubprogramText + "\n");
            using DapTestClient client = new();
            LaunchExtended(client, folder, program, stopOnEntry: false, model);

            int column = SubprogramText.Split('\n')[7].IndexOf("K=J", StringComparison.Ordinal) + 1;
            JsonArray lines = [new JsonObject { ["line"] = 8, ["column"] = column }];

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
            frames.OfType<JsonObject>().Select(at => at.Int("line")).Should().StartWith([8, 5, 3]);
            int frame = (int?)frames[0]?["id"] ?? throw new AssertFailedException("No frame.");
            client.Request("evaluate", new() { ["expression"] = "F(2)+Z", ["frameId"] = frame })
                .String("result").Should().Be("207", "it is the subprogram's F");

            // The frame of the CALL has the main program's variables.
            int caller = (int?)frames[1]?["id"] ?? throw new AssertFailedException("No frame.");
            client.Request("evaluate", new() { ["expression"] = "B", ["frameId"] = caller })
                .String("result").Should().Be("1.5");

            Listed(caller, "Variables").Should().BeEquivalentTo("A$=\"HI\"", "B=1.5", "I=1");
            Listed(caller, "Loops").Should().ContainSingle().Which.Should().Be("I=1 TO 5 STEP 2 (FOR in line 30)");
            Listed(frame, "Loops").Should().ContainSingle().Which.Should().Be("J=2 TO 4 STEP 1 (FOR in line 90)");
            Listed(frame, "Variables").Should().Contain("P=1.5").And.NotContain(item => item.StartsWith('B'));
            client.Request("setExpression", new()
            {
                ["expression"] = "B",
                ["value"] = "B+2.5",
                ["frameId"] = caller
            }).String("value").Should().Be("4");

            client.Request("evaluate", new() { ["expression"] = "P", ["frameId"] = frame })
                .String("result").Should().Be("4", "the subprogram shares it");

            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = program },
                ["breakpoints"] = new JsonArray()
            });

            client.Request("stepOut", new() { ["threadId"] = 2 });
            client.Event("stopped").String("reason").Should().Be("step");
            Where().Should().Be((5, SubprogramText.Split('\n')[4].IndexOf("PRINT A$", StringComparison.Ordinal) + 1));
            frame = (int?)Frames()[0]?["id"] ?? throw new AssertFailedException("No frame.");
            client.Request("evaluate", new() { ["expression"] = "F(2)", ["frameId"] = frame })
                .String("result").Should().Be("3", "it is the main program's F");

            client.Request("next", new() { ["threadId"] = 2 });
            client.Event("stopped").String("reason").Should().Be("step");
            Where().Should().Be((6, 4));

            // LIST puts no space between ) and ::.
            client.Request("retro/basic/program", []).String("text")
                .Should().Be(File.ReadAllText(program).Replace(") ::", "):: ", StringComparison.Ordinal)
                    .Replace("::  ", ":: ", StringComparison.Ordinal));

            // The main program's variable is watched through the CALLs, and changes where a subprogram shares it.
            JsonObject watch = client.Request("dataBreakpointInfo", new() { ["name"] = "B", ["frameId"] = frame });
            watch.String("dataId").Should().Be("basic:MAIN|B");
            client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["dataId"] = "basic:MAIN|B" })
            });

            client.Request("continue", new() { ["threadId"] = 2 });
            JsonObject changed = client.Event("stopped");
            changed.String("reason").Should().Be("data breakpoint");
            changed.String("description").Should().Be("B changed from 4 to 5.");
            Frames().OfType<JsonObject>().Select(at => at.Int("line")).Should().StartWith([12, 8, 5, 3]);

            string[] Listed(int of, string scope)
            {
                JsonArray scopes = client.Request("scopes", new() { ["frameId"] = of })["scopes"] as JsonArray ?? [];
                int reference = scopes.OfType<JsonObject>().Single(found => found.String("name") == scope)
                    .Int("variablesReference") ?? 0;

                JsonObject variables = client.Request("variables", new() { ["variablesReference"] = reference });
                JsonArray listed = variables["variables"] as JsonArray ?? [];

                return [.. listed.OfType<JsonObject>().Select(item => $"{item.String("name")}={item.String("value")}")];
            }

            JsonArray Frames() =>
                client.Request("stackTrace", new() { ["threadId"] = 2 })["stackFrames"] as JsonArray ?? [];

            (int?, int?) Where() => Frames()[0] is JsonObject top ? (top.Int("line"), top.Int("column")) : default;
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // Launches a file with the cartridge, packed for it in the folder.
    private static void LaunchExtended(
        DapTestClient client,
        string folder,
        string program,
        bool stopOnEntry,
        string model = "99-4a")
    {
        string cartridge = Path.Join(folder, "xb.rpk");
        using (ZipArchive archive = new(File.Create(cartridge), ZipArchiveMode.Create))
        {
            foreach (string dump in s_extendedCartridge)
            {
                archive.CreateEntryFromFile(Path.Join(RomRoot, dump), Path.GetFileName(dump));
            }

            using StreamWriter layout = new(archive.CreateEntry("layout.xml").Open());
            layout.Write("""
                <romset version="1.0"><resources>
                <rom id="c" file="TIEXTC.BIN"/><rom id="d" file="TIEXTD.BIN"/><rom id="g" file="TIEXTG.BIN"/>
                </resources><configuration><pcb type="paged"><socket id="rom_socket" uses="c"/>
                <socket id="rom2_socket" uses="d"/><socket id="grom_socket" uses="g"/></pcb></configuration></romset>
                """);
        }

        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "ti99-4a",
            ["model"] = model,
            ["roms"] = "sdk",
            ["cartridge"] = cartridge,
            ["memoryExpansion"] = true,
            ["basic"] = program,
            ["stopOnEntry"] = stopOnEntry,
            ["speed"] = "max",
            ["sound"] = "off"
        });
    }

    /// <summary>
    ///  A program saved over one that runs stops it, even in a function, which is in the cartridge's other bank, and
    ///  BASIC is at its prompt.
    /// </summary>
    [TestMethod]
    [Timeout(300000)]
    public void SavingStopsTheRunningExtendedProgram()
    {
        RequireDumps(s_extendedCartridge);
        string folder = Directory.CreateTempSubdirectory("retrocore-tixb-").FullName;
        try
        {
            // The first starts statements all the time, and the second none, as it waits for an answer.
            foreach (string running in (string[])["10 X=SIN(1) :: GOTO 10\n", "10 INPUT A\n"])
            {
                string program = Path.Join(folder, "program.bas");
                File.WriteAllText(program, running);
                using DapTestClient client = new();
                LaunchExtended(client, folder, program, stopOnEntry: true);
                client.Request("configurationDone", []);
                client.Event("stopped", TimeSpan.FromMinutes(4)).String("reason").Should().Be("entry");
                client.Request("continue", new() { ["threadId"] = 2 });
                Thread.Sleep(500);
                const string Saved = "10 X=SQR(16)\n20 STOP\n";
                JsonObject written = client.Request("retro/basic/write", new() { ["text"] = Saved });
                written.Bool("success").Should().BeTrue();
                written.Bool("returnedToPrompt").Should().BeTrue();
                client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicStop") });

                // BASIC takes keys once it is at the prompt.
                Thread.Sleep(500);
                client.Request("retro/type", new() { ["text"] = "RUN\n" });
                client.Event("stopped").String("reason").Should().Be("exception");
                client.Request("evaluate", new() { ["expression"] = "X", ["frameId"] = 50000 })
                    .String("result").Should().Be("4");
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A TI BASIC file launched with the cartridge runs in the console's TI BASIC.
    /// </summary>
    [TestMethod]
    [Timeout(300000)]
    public void TiBasicFilesRunInTiBasicWithTheCartridgeIn()
    {
        RequireDumps(s_extendedCartridge);
        string folder = Directory.CreateTempSubdirectory("retrocore-tixb-").FullName;
        try
        {
            string program = Path.Join(folder, "program.tibasic.bas");
            File.WriteAllText(program, "10 A=1\n");
            using DapTestClient client = new();
            LaunchExtended(client, folder, program, stopOnEntry: true);
            client.Request("configurationDone", []);
            client.Event("stopped", TimeSpan.FromMinutes(4)).String("reason").Should().Be("entry");
            client.Request("retro/basic/program", []).String("dialect").Should().Be("tibasic");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
