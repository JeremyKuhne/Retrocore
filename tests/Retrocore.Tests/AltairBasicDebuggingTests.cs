// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Altair 4K and 8K BASIC, 3.2 and 4.0, in the debugger: the dialects store a program as each BASIC does and work out
///  what it prints, and a program launched in one stops at its breakpoints, steps, errors and STOP, with its GOSUBs,
///  loops and variables.
/// </summary>
/// <remarks>
///  <para>
///   The tests that run a BASIC need its image, as <see cref="AltairBasicTests"/> says; 8K BASIC 3.2's is read from
///   MITS's tape.
///  </para>
/// </remarks>
[TestClass]
public sealed partial class AltairBasicDebuggingTests
{
    private const int BasicThread = 2;
    private const string FourK32 = "4kbas32.bin";
    private const string FourK40 = "4kbas40.bin";
    private const string EightK32 = "tapes/8KBAS32.TAP";
    private const string EightK40 = "8kbas.bin";

    private string _program = "";
    private string _image = "";

    /// <summary>
    ///  Names a file for the program and one for BASIC's image.
    /// </summary>
    [TestInitialize]
    public void Create()
    {
        _program = Path.Join(Path.GetTempPath(), $"retrocore-altair-{Guid.NewGuid():N}.bas");
        _image = Path.ChangeExtension(_program, ".bin");
    }

    /// <summary>
    ///  Deletes the files.
    /// </summary>
    [TestCleanup]
    public void Delete()
    {
        File.Delete(_program);
        File.Delete(_image);
    }

    /// <summary>
    ///  Lines each BASIC is typed are stored byte for byte as the dialect stores them, where the dialect says a program
    ///  starts: words with spaces inside, lowercase letters, remarks, quotes and data are each version's own.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    [TestMethod]
    [DataRow(FourK32)]
    [DataRow(FourK40)]
    [DataRow(EightK32)]
    [DataRow(EightK40)]
    public void TypedLinesAreStoredAsTheDialectStoresThem(string image)
    {
        (AltairBasicSession session, AltairBasicDialect dialect) = Boot(image);
        session.Machine.Terminal.UpperCase = false;
        string[] lines =
        [
            "10 FOR I=1 TO 10 STEP 2:PRINT I;:NEXT I",
            "20 IF A=1 THEN 20",
            "30 G O T O 10",
            "40 GO TO 10:GO SUB 10",
            "50 P R I N T \"A PRINT  B",
            "60 REM PRINT A:PRINT",
            "70 DATA 1,PRINT,3:PRINT",
            "80 ?A;B?",
            "90   LETA=SGN(1)+INT(2)*ABS(3)/SQR(4)-RND(1)",
            "100 print a:goto 10",
            "110 A=TOTAL:FORT=1TOS",
            "120 PRINT TAB(3);\"X\":INPUT \"Y\";Y",
            "130 A$=LEFT$(\"ABC\",2)+CHR$(65):ON A GOTO 10,20",
            "140 A=NOT B AND C OR D^2:DEF FNA(X)=X",
            "150 IF A<=B THEN IF A>=C THEN IF A<>D THEN END",
            "65529 STOP"
        ];

        foreach (string line in lines) { session.Type(line); }
        BasicProgram typed = BasicProgram.Read(dialect, Memory(session));
        typed.Lines.Should().HaveCount(lines.Length);
        BasicProgram.Word(Memory(session), dialect.Pointers.ProgramStart).Should().Be(dialect.DefaultLoadAddress);
        for (int index = 0; index < lines.Length; index++)
        {
            int number = lines[index].IndexOf(' ', StringComparison.Ordinal);
            byte[] stored = dialect.Tokenize(dialect.AfterLineNumber(lines[index], number));
            Convert.ToHexString(typed.Lines[index].Tokens.Span).Should().Be(Convert.ToHexString(stored), lines[index]);
        }

        // The longest line BASIC takes is the dialect's limit: it stores nothing typed past it.
        string longest = "200 REM".PadRight(dialect.InputLimit, 'X');
        session.Type(longest + "YZ", 1);
        BasicProgram.Read(dialect, Memory(session)).ToText().Should().Contain(longest + "\n");
        session.Type("200");

        // LIST prints what the dialect lists.
        session.Clear();
        session.Type("LIST", 12);
        string[] listed = [.. session.Output.Split('\n').Select(line => line.Trim()).Where(line => line.Length > 0 && char.IsAsciiDigit(line[0]))];
        listed.Should().Equal(typed.ToText().Split('\n', StringSplitOptions.RemoveEmptyEntries).Select(line => line.Trim()));
    }

    /// <summary>
    ///  The debugger works out an expression as BASIC prints it.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    /// <param name="expressions">The expressions, with a bar between each.</param>
    [TestMethod]
    [DataRow(FourK32, "1/3|2/3*10|A*2+B1|SGN(-3)*INT(-2.5)|ABS(-7)|1000000|999999|.01|.001|Q(3)|-2.5")]
    [DataRow(FourK40, "1/3|2/3*10|A*2+B1|SGN(-3)*INT(-2.5)|ABS(-7)|1000000|999999|.01|.001|Q(3)|-2.5")]
    [DataRow(EightK32, "1/3|A*2+B1|A=3|A<3|NOT 5|-1.5 AND 3|2.6 OR 0|NOT -1.5|2^10|-2^2|LEN(\"ABC\")|ASC(\"A\")|VAL(\"12\")|Q(3)|R(1,2)|.01|.001|-.025")]
    [DataRow(EightK40, "1/3|A*2+B1|A=3|A<3|NOT 5|-1.5 AND 3|2.6 OR 0|NOT -1.5|2^10|-2^2|LEN(\"ABC\")|ASC(\"A\")|VAL(\"12\")|Q(3)|R(1,2)|.01|.001|-.025")]
    public void ExpressionsAreWorkedOutAsBasicDoes(string image, string expressions)
    {
        (AltairBasicSession session, AltairBasicDialect dialect) = Boot(image);
        TypeAll(session, "A=3", "B1=1.25", "DIM Q(5)", "Q(3)=42");
        if (dialect.EightK)
        {
            session.Type("DIM R(2,3)");
            session.Type("R(1,2)=12");
        }

        BasicEvaluator evaluator = new(dialect, Memory(session));
        foreach (string expression in expressions.Split('|'))
        {
            session.Clear();
            session.Type("PRINT " + expression, 1);
            string printed = session.Output.Split('\n')[1].Trim();
            evaluator.Format(evaluator.Evaluate(expression)).Should().Be(printed, expression);
        }
    }

    /// <summary>
    ///  Variables and arrays are read where BASIC keeps them, and one the debugger sets, or makes, BASIC prints.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    [TestMethod]
    [DataRow(FourK32)]
    [DataRow(FourK40)]
    [DataRow(EightK32)]
    [DataRow(EightK40)]
    public void VariablesAreSharedWithBasic(string image)
    {
        (AltairBasicSession session, AltairBasicDialect dialect) = Boot(image);
        TypeAll(session, "A=-3.5", "B2=100000", "DIM Q(4)", "Q(0)=1", "Q(4)=5");
        if (dialect.EightK)
        {
            TypeAll(session, "DIM R$(1,2)", "R$(1,2)=\"END\"", "AB$=\"HELLO\"", "S$=\"X\"+AB$");
        }

        BasicVariables variables = new(dialect, Memory(session));
        BasicVariable[] simple = [.. variables.Simple()];
        simple.Select(variable => variable.Name).Should().Equal(dialect.EightK ? ["A", "B2", "AB$", "S$"] : ["A", "B2"]);
        variables.Read(simple[0].Kind, simple[0].ValueAddress).Number.Should().Be(-3.5);
        variables.Read(simple[1].Kind, simple[1].ValueAddress).Number.Should().Be(100000);

        BasicArray[] arrays = [.. variables.Arrays()];
        arrays[0].Name.Should().Be("Q");
        arrays[0].Dimensions.Should().Equal(5);
        variables.Read(arrays[0].Kind, arrays[0].ElementsAddress + (4 * arrays[0].ElementSize)).Number.Should().Be(5);
        if (dialect.EightK)
        {
            arrays[1].Name.Should().Be("R$");
            arrays[1].Dimensions.Should().Equal(2, 3);
            new BasicEvaluator(dialect, Memory(session)).Evaluate("R$(1,2)+S$").Value.Text.Should()
                .Equal("ENDXHELLO"u8.ToArray());
        }

        variables.Write(simple[0].Kind, simple[0].ValueAddress, new(12.25));
        BasicVariable made = variables.Create("Z9");
        variables.Write(made.Kind, made.ValueAddress, new(77));
        session.Clear();
        session.Type("PRINT A;Z9;Q(4)");
        session.Output.Split('\n')[1].Trim().Replace("  ", " ", StringComparison.Ordinal).Should().Be("12.25 77 5");
        if (dialect.EightK)
        {
            BasicVariable text = variables.Create("T$");
            variables.Write(text.Kind, text.ValueAddress, BasicValue.Of("MADE"u8.ToArray()));
            session.Clear();
            session.Type("PRINT T$+S$;R$(1,2)");
            session.Output.Split('\n')[1].Trim().Should().Be("MADEXHELLOEND");
        }
        else
        {
            Action text = () => variables.Create("T$");
            text.Should().Throw<ArgumentException>();
        }
    }

    /// <summary>
    ///  A program launches in its BASIC and runs to its first statement; a breakpoint, steps, a GOSUB's frame, the FOR
    ///  loop, the variables, a moved statement, an error and STOP are BASIC's.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    [TestMethod]
    [DataRow(FourK32)]
    [DataRow(FourK40)]
    [DataRow(EightK32)]
    [DataRow(EightK40)]
    public void ProgramsDebugByTheLine(string image)
    {
        using DapTestClient client = Launch(
            image,
            """
            10 A=1:B=2
            20 FOR I=1 TO 3:GOSUB 100:NEXT I
            30 PRINT A;B
            40 STOP
            50 GOTO 999
            100 A=A+I
            110 RETURN

            """);

        JsonObject capabilities = client.Event("capabilities");
        JsonArray offered = capabilities["capabilities"]?["exceptionBreakpointFilters"] as JsonArray ?? [];
        offered.Select(filter => filter?["filter"]?.GetValue<string>()).Should().Contain(["basicErrors", "basicStop"]);
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("10: A=1");
        Step(client, "next");
        Frames(client).Should().Equal("10: B=2");

        SetBreakpoint(client, 6);
        client.Request("continue", new() { ["threadId"] = BasicThread });
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("100: A=A+I", "20: GOSUB 100 (GOSUB)");
        Evaluate(client, "A*10+B").Should().Be("12");
        Evaluate(client, "I").Should().Be("1");
        Scopes(client).Should().Contain(scope => scope.StartsWith("I=1", StringComparison.Ordinal));

        SetBreakpoint(client);
        Step(client, "stepOut");
        Frames(client).Should().Equal("20: NEXT I");
        Step(client, "next");
        Frames(client).Should().Equal("20: GOSUB 100");
        Step(client, "next");
        Frames(client).Should().Equal("20: NEXT I");
        Evaluate(client, "A").Should().Be("4");

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        client.Request("continue", new() { ["threadId"] = BasicThread });
        string stopped = Stop(client, "exception").String("description") ?? "";
        stopped.Should().StartWith("STOP");
        Frames(client)[0].Should().Be("40: STOP");
        Evaluate(client, "A").Should().Be("7");
    }

    /// <summary>
    ///  An error stops at its statement, with the message the manual gives its code, and Jump to Cursor sends a program
    ///  on from another line.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    /// <param name="statement">A statement that fails.</param>
    /// <param name="message">The error's message.</param>
    [TestMethod]
    [DataRow(FourK32, "GOTO 999", "US: Undefined statement")]
    [DataRow(FourK40, "PRINT 1/0", "/0: Division by zero")]
    [DataRow(EightK32, "PRINT \"A\"+1", "TM: Type mismatch")]
    [DataRow(EightK40, "PRINT FNA(1)", "UF: Undefined function")]
    public void ErrorsStopAtTheirStatement(string image, string statement, string message)
    {
        using DapTestClient client = Launch(image, $"10 A=1\n20 {statement}\n30 A=5\n40 A=A+1\n50 END\n");
        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("configurationDone", []);
        Stop(client, "entry");

        // To line 30, past the one that fails.
        JsonObject targets = client.Request("gotoTargets", new()
        {
            ["source"] = new JsonObject { ["path"] = _program },
            ["line"] = 3
        });

        int? target = (targets["targets"] as JsonArray)?.OfType<JsonObject>().First().Int("id");
        client.Request("goto", new() { ["threadId"] = BasicThread, ["targetId"] = target });
        Stop(client, "goto");
        Step(client, "next");
        Frames(client).Should().Equal("40: A=A+1");
        Evaluate(client, "A").Should().Be("5");

        targets = client.Request("gotoTargets", new()
        {
            ["source"] = new JsonObject { ["path"] = _program },
            ["line"] = 2
        });

        target = (targets["targets"] as JsonArray)?.OfType<JsonObject>().First().Int("id");
        client.Request("goto", new() { ["threadId"] = BasicThread, ["targetId"] = target });
        Stop(client, "goto");
        client.Request("continue", new() { ["threadId"] = BasicThread });
        Stop(client, "exception").String("description").Should().Contain(message);
        Frames(client).Should().Equal($"20: {statement}");
    }

    /// <summary>
    ///  A program written while another waits at INPUT leaves BASIC at its prompt, with the new one, which runs.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    [TestMethod]
    [DataRow(FourK32)]
    [DataRow(FourK40)]
    [DataRow(EightK32)]
    [DataRow(EightK40)]
    public void AProgramAtInputIsReplaced(string image)
    {
        using DapTestClient client = Launch(image, "10 PRINT \"WAITING\":INPUT A\n", stopOnEntry: false);
        client.Request("configurationDone", []);
        WaitFor(client, "WAITING");
        JsonObject written = client.Request("retro/basic/write", new() { ["text"] = "10 A=6*7\n20 PRINT \"=\";A\n" });
        written.Bool("success").Should().BeTrue();
        written.Bool("returnedToPrompt").Should().BeTrue();
        client.Request("retro/basic/program", []).String("text").Should().Be("10 A=6*7\n20 PRINT \"=\";A\n");
        foreach (char key in "RUN\r") { client.Request("retro/key", new() { ["code"] = (int)key }); }
        WaitFor(client, "= 42");
    }

    /// <summary>
    ///  A program for the other BASIC, or with no image of BASIC to run it, is refused.
    /// </summary>
    [TestMethod]
    public void TheWrongBasicIsRefused()
    {
        File.WriteAllText(_program, "10 REM retrocore altair8k\n20 END\n");
        JsonObject options = Options(FourK40);
        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
            client.Fails("launch", options).Should().Contain("Altair 8K BASIC").And.Contain("Altair 4K BASIC");
        }

        options.Remove("program");
        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
            client.Fails("launch", options).Should().Contain("program");
        }
    }

    /// <summary>
    ///  Names are BASIC's own: a letter and a digit in 4K BASIC, and only <c>$</c> after a name in 8K BASIC.
    /// </summary>
    [TestMethod]
    public void NamesAreEachBasicsOwn()
    {
        DelegateBasicMemory memory = DelegateBasicMemory.Of(new byte[0x10000]);
        BasicVariables fourK = new(BasicDialect.Altair4K, memory);
        BasicVariables eightK = new(BasicDialect.Altair8K, memory);
        foreach ((BasicVariables variables, string name) in ((BasicVariables, string)[])
            [(fourK, "AB"), (fourK, "A$"), (fourK, "A12"), (eightK, "A%"), (eightK, "A!"), (eightK, "A#")])
        {
            Action find = () => variables.Create(name);
            find.Should().Throw<ArgumentException>(name);
        }
    }

    /// <summary>
    ///  Every reserved word has help of its own BASIC's.
    /// </summary>
    [TestMethod]
    public void EveryWordHasHelp()
    {
        foreach (BasicDialect dialect in (BasicDialect[])[BasicDialect.Altair4K, BasicDialect.Altair8K, BasicDialect.AltairExtended, BasicDialect.AltairDisk])
        {
            dialect.Keywords.Concat(dialect.Functions).Where(word => word.Length > 0).Where(word => BasicKeywordHelp.Describe(dialect, word) is null).Should().BeEmpty(dialect.Name);
        }

        BasicKeywordHelp.Describe(BasicDialect.Altair4K, "INPUT")?.Syntax.Should().Be("INPUT v [, v ...]");
        BasicKeywordHelp.Describe(BasicDialect.Altair8K, "OUT")?.Summary.Should().Contain("8080");
    }

    private static DelegateBasicMemory Memory(AltairBasicSession session) =>
        new(address => session.Machine.Bus.Peek((ushort)address), (address, value) => session.Machine.Bus.Write((ushort)address, value));

    private static void TypeAll(AltairBasicSession session, params string[] lines)
    {
        foreach (string line in lines) { session.Type(line); }
    }

    // A BASIC at its prompt, with every function kept, and its dialect.
    private static (AltairBasicSession Session, AltairBasicDialect Dialect) Boot(string image)
    {
        AltairBasicSession session = new(Bytes(image), AltairConsole.Serial2Sio, Switches(image));
        session.Start("", "", "Y");
        session.Output.Should().Contain("OK");
        return (session, image switch
        {
            FourK32 => AltairBasicDialect.FourK32,
            FourK40 => AltairBasicDialect.FourK40,
            EightK32 => AltairBasicDialect.EightK32,
            _ => AltairBasicDialect.EightK40
        });
    }

    // 3.2 takes its terminal's 88-2SIO from A11.
    private static ushort Switches(string image) => (ushort)(image is FourK32 or EightK32 ? 0x0800 : 0);

    private static byte[] Bytes(string image)
    {
        byte[] file = AltairBasicTests.Image(image);
        return image.EndsWith(".TAP", StringComparison.Ordinal) ? Unpack(file) : file;
    }

    // The memory a MITS tape loads: past the leader and the checksum loader, records of $3C, a length, an address, the
    // bytes and their checksum with the address's, up to $78 and the start address.
    private static byte[] Unpack(byte[] tape)
    {
        byte[] memory = new byte[0x4000];
        int end = 0;
        int at = 0;
        while (tape[at] != 0x3C || !Record(tape, at)) { at++; }
        while (tape[at] != 0x78)
        {
            if (tape[at] != 0x3C)
            {
                at++;
                continue;
            }

            Record(tape, at).Should().BeTrue("a record's checksum is right");
            int address = tape[at + 2] | (tape[at + 3] << 8);
            tape.AsSpan(at + 4, tape[at + 1]).CopyTo(memory.AsSpan(address));
            end = Math.Max(end, address + tape[at + 1]);
            at += tape[at + 1] + 5;
        }

        return memory[..end];
    }

    private static bool Record(byte[] tape, int at)
    {
        int length = tape[at + 1];
        if (length == 0 || at + 4 + length >= tape.Length) { return false; }
        int sum = 0;
        for (int index = at + 2; index < at + 4 + length; index++) { sum += tape[index]; }
        return (byte)sum == tape[at + 4 + length];
    }

    private JsonObject Options(string image)
    {
        bool disk = image.EndsWith(".dsk", StringComparison.Ordinal);
        File.WriteAllBytes(_image, disk ? DiskImage(image) : Bytes(image));
        JsonObject options = new()
        {
            ["machine"] = DebugMachines.Altair,
            ["basic"] = _program,
            ["ramKilobytes"] = disk ? 64 : 32,
            ["switches"] = (int)Switches(image),
            ["speed"] = "max"
        };

        // Disk BASIC boots from its disk; the others are the image in memory.
        options[disk ? "disks" : "program"] = disk ? new JsonArray(_image) : _image;
        return options;
    }

    private DapTestClient Launch(string image, string text, bool stopOnEntry = true)
    {
        File.WriteAllText(_program, text);
        JsonObject options = Options(image);
        options["stopOnEntry"] = stopOnEntry;
        DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", options);
        return client;
    }

    private void SetBreakpoint(DapTestClient client, params int[] lines)
    {
        JsonArray breakpoints = [];
        foreach (int line in lines) { breakpoints.Add((JsonNode)new JsonObject { ["line"] = line }); }
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = _program },
            ["breakpoints"] = breakpoints
        });
    }

    private static void WaitFor(DapTestClient client, string text)
    {
        Stopwatch elapsed = Stopwatch.StartNew();
        while (!client.Request("retro/text", []).ToJsonString().Contains(text, StringComparison.Ordinal))
        {
            elapsed.Elapsed.Should().BeLessThan(TimeSpan.FromSeconds(30), "the screen shows {0}", text);
            Thread.Sleep(20);
        }
    }

    private static string[] Frames(DapTestClient client) =>
    [
        .. (client.Request("stackTrace", new() { ["threadId"] = BasicThread })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Select(frame => frame.String("name") ?? "")
    ];

    private static int? Frame(DapTestClient client) =>
        (client.Request("stackTrace", new() { ["threadId"] = BasicThread })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .First()
            .Int("id");

    // Every scope's variables of the top frame, as name=value.
    private static List<string> Scopes(DapTestClient client)
    {
        List<string> found = [];
        JsonArray scopes = client.Request("scopes", new() { ["frameId"] = Frame(client) })["scopes"] as JsonArray ?? [];
        foreach (JsonObject scope in scopes.OfType<JsonObject>())
        {
            JsonObject arguments = new() { ["variablesReference"] = scope.Int("variablesReference") };
            JsonArray variables = client.Request("variables", arguments)["variables"] as JsonArray ?? [];
            found.AddRange(variables.OfType<JsonObject>().Select(variable => string.Create(
                CultureInfo.InvariantCulture,
                $"{variable.String("name")}={variable.String("value")}")));
        }

        return found;
    }

    private static string? Evaluate(DapTestClient client, string expression) => client.Request("evaluate", new()
    {
        ["expression"] = expression,
        ["frameId"] = Frame(client),
        ["context"] = "watch"
    }).String("result");

    private static void Step(DapTestClient client, string command)
    {
        client.Request(command, new() { ["threadId"] = BasicThread });
        Stop(client, "step");
    }

    private static JsonObject Stop(DapTestClient client, string reason)
    {
        JsonObject stop = client.Event("stopped");
        stop.String("reason").Should().Be(reason, stop.ToJsonString());
        return stop;
    }
}
