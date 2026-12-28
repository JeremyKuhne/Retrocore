// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Zx81;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  ZX81 BASIC in the debugger: a launched program stops at its breakpoints, steps, errors, STOP and BREAK, with its
///  GOSUBs, loops and variables.
/// </summary>
/// <remarks>
///  <para>
///   They run the machine's ROM, its dump or the SDK's build of it.
///  </para>
/// </remarks>
[TestClass]
public sealed class Zx81BasicDebuggingTests
{
    private const int BasicThread = 2;

    private string _program = "";

    /// <summary>
    ///  Names a file for the program.
    /// </summary>
    [TestInitialize]
    public void Create() => _program = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.zx81.bas");

    /// <summary>
    ///  Deletes the file.
    /// </summary>
    [TestCleanup]
    public void Delete() => File.Delete(_program);

    /// <summary>
    ///  A program launches and runs to its first statement; a breakpoint, steps, a GOSUB's frame, loops, the variables, an
    ///  error and its report are BASIC's.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("zx81")]
    [DataRow("ts1000")]
    [DataRow("ts1500")]
    public void ProgramsDebugByTheLine(string model)
    {
        using DapTestClient client = Launch(
            """
            10 LET A=1
            20 LET TOTAL=2
            30 DIM Q(3)
            40 LET N$="ZX"
            50 FOR I=1 TO 2
            60 GOSUB 200
            70 NEXT I
            80 IF A>1 THEN LET A=A+1
            90 PRINT "X";1/0
            200 LET A=A+I
            210 LET Q(I)=A
            220 RETURN

            """,
            options: new() { ["model"] = model });

        JsonObject capabilities = client.Event("capabilities");
        JsonArray offered = capabilities["capabilities"]?["exceptionBreakpointFilters"] as JsonArray ?? [];
        offered.Select(filter => filter?["filter"]?.GetValue<string>()).Should().Contain(["basicErrors", "basicStop"]);
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("10: LET A=1");
        Step(client, "next");
        Frames(client).Should().Equal("20: LET TOTAL=2");

        SetBreakpoint(client, 10);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("200: LET A=A+I", "60: GOSUB 200 (GOSUB)");
        Evaluate(client, "A*10+TOTAL").Should().Be("12");
        Evaluate(client, "N$+\"-\"").Should().Be("\"ZX-\"");
        FluentActions.Invoking(() => Evaluate(client, "RND")).Should().Throw<Exception>().WithMessage("*RND*");
        List<string> scopes = Scopes(client);
        scopes.Should().Contain("A=1").And.Contain("TOTAL=2").And.Contain("N$=\"ZX\"");
        scopes.Should().Contain("I=1 TO 2 STEP 1 (FOR in line 50)");
        scopes.Should().Contain(scope => scope.StartsWith("Q=Q(3): 3 elements", StringComparison.Ordinal));
        scopes.Should().Contain("Current line=200");

        SetBreakpoint(client);
        Step(client, "next");
        Frames(client).Should().Equal("210: LET Q(I)=A", "60: GOSUB 200 (GOSUB)");
        Step(client, "stepOut");
        Frames(client).Should().Equal("70: NEXT I");
        Step(client, "next");
        Frames(client).Should().Equal("60: GOSUB 200");
        Step(client, "next");
        Frames(client).Should().Equal("70: NEXT I");
        Step(client, "next");
        Frames(client).Should().Equal("80: IF A>1 THEN LET A=A+1");
        Evaluate(client, "Q(2)").Should().Be("4");
        Step(client, "next");
        Evaluate(client, "A").Should().Be("5");

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("6 Number too big in 90.");
        Frames(client).Should().Equal("90: PRINT \"X\";1/0");
        Continue(client);
        WaitFor(client, "6/90");
    }

    /// <summary>
    ///  STOP, the program's end and BREAK stop as BASIC reports them, and CONT goes on.
    /// </summary>
    [TestMethod]
    public void StopsAndEndsStop()
    {
        using DapTestClient client = Launch("10 LET A=1\n20 IF A THEN STOP\n30 GOTO 100\n", stopOnEntry: false);
        client.Request("setExceptionBreakpoints", new()
        {
            ["filters"] = new JsonArray("basicErrors", "basicStop", "basicStart")
        });

        client.Request("configurationDone", []);
        Stop(client, "breakpoint").String("description").Should().Contain("RUN starts");
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("STOP in 20.");
        Frames(client).Should().Equal("20: IF A THEN STOP");
        Continue(client);
        WaitFor(client, "9/20");
        Frames(client).Should().Equal("BASIC: ready");

        // CONT's key, and NEWLINE.
        Type(client, "c\r");
        Stop(client, "breakpoint").String("description").Should().Contain("CONT resumes");
        Frames(client).Should().Equal("30: GOTO 100");
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("the end of the program in 30.");
        Continue(client);
        WaitFor(client, "0/30");
    }

    /// <summary>
    ///  A string of another length, a new variable and a number can be set at a statement's start, and the program goes on
    ///  with them; so does Set Next Statement, whose GOSUB comes back to the right place.
    /// </summary>
    [TestMethod]
    public void ValuesAndTheNextStatementCanBeSet()
    {
        using DapTestClient client = Launch(
            """
            10 LET A$="X"
            20 LET B=1
            30 PRINT A$;B;D
            40 STOP
            50 GOSUB 100
            60     PRINT "BACK";B
            70 STOP
            100 LET B=B*10
            110 RETURN

            """);

        client.Request("configurationDone", []);
        Stop(client, "entry");
        SetBreakpoint(client, 3);
        Continue(client);
        Stop(client, "breakpoint");
        Set(client, "A$", "\"LONGER THAN IT WAS\"").Should().Be("\"LONGER THAN IT WAS\"");
        Set(client, "B", "2.5").Should().Be("2.5");
        Set(client, "D", "7").Should().Be("7");
        Continue(client);
        WaitFor(client, "LONGER THAN IT WAS2.57");
        WaitFor(client, "9/40");

        Type(client, "r\r");
        Stop(client, "breakpoint");
        Go(client, line: 5);
        Frames(client).Should().Equal("50: GOSUB 100");
        Step(client, "stepIn");
        Frames(client).Should().Equal("100: LET B=B*10", "50: GOSUB 100 (GOSUB)");
        SetBreakpoint(client, 6);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client)[0].Should().StartWith("60:").And.EndWith("PRINT \"BACK\";B", "a line can start with spaces");
        Continue(client);
        WaitFor(client, "BACK10");
    }

    /// <summary>
    ///  While INPUT waits, the program is where it waits, with its GOSUBs; an error in what is typed is INPUT's own, and
    ///  BREAK stops the program.
    /// </summary>
    [TestMethod]
    public void InputKeepsTheProgramsPlace()
    {
        using DapTestClient client = Launch(
            """
            10 PRINT "NUM";"BER"
            20 GOSUB 100
            30 GOTO 30
            100 INPUT A
            110 RETURN

            """,
            stopOnEntry: false);

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        client.Request("configurationDone", []);
        WaitFor(client, "NUMBER");
        client.Request("pause", new() { ["threadId"] = BasicThread });
        Stop(client, "pause");
        Frames(client).Should().Equal("100: INPUT A", "20: GOSUB 100 (GOSUB)");
        Continue(client);

        // Not a number: it is asked for again.
        Type(client, "1/\r");
        Type(client, "\b2\r");
        SetBreakpoint(client, 3);
        Stop(client, "breakpoint");
        Evaluate(client, "A").Should().Be("12");
        SetBreakpoint(client);
        Continue(client);

        // The space key.
        client.Request("retro/key", new() { ["code"] = 3 });
        Stop(client, "exception").String("description").Should().Be("BREAK in 30.");
        Continue(client);
        WaitFor(client, "D/30");
    }

    /// <summary>
    ///  A program whose last statement is an INPUT still ends after a wrong answer to it.
    /// </summary>
    [TestMethod]
    public void AWrongAnswerIsntTheEnd()
    {
        using DapTestClient client = Launch("10 PRINT \"NUM\";\"BER\"\n20 INPUT A\n", stopOnEntry: false);
        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        client.Request("configurationDone", []);
        WaitFor(client, "NUMBER");
        Type(client, "1/\r");
        Type(client, "\b\r");
        Stop(client, "exception").String("description").Should().Be("the end of the program in 20.");
    }

    /// <summary>
    ///  A program can be written while another runs or at the prompt: BASIC goes back to its prompt, shows the new one and
    ///  runs it.
    /// </summary>
    /// <param name="first">The program that is replaced.</param>
    [TestMethod]
    [DataRow("10 PRINT \"WAIT\";\"ING\"\n20 INPUT A\n")]
    [DataRow("10 PRINT \"WAIT\";\"ING\"\n20 GOTO 20\n")]
    [DataRow("10 PRINT \"WAIT\";\"ING\"\n")]
    [DataRow("10 FAST\n20 PRINT \"WAIT\";\"ING\"\n30 INPUT A\n")]
    [DataRow("10 FAST\n20 PRINT \"WAIT\";\"ING\"\n")]
    public void ProgramsAreWrittenWhileAnotherIsThere(string first)
    {
        using DapTestClient client = Launch(first, stopOnEntry: false);
        client.Request("configurationDone", []);
        WaitFor(client, "WAITING");
        const string Program = "10 LET A=6*7\n20 PRINT \"=\";A\n";
        for (int count = 0; count < 3; count++)
        {
            JsonObject written = client.Request("retro/basic/write", new() { ["text"] = Program });
            written.Bool("success").Should().BeTrue();
            client.Request("retro/basic/program", []).String("text").Should().Be(Program);
            WaitFor(client, "20 PRINT");
        }

        Type(client, "r\r");
        WaitFor(client, "=42");
    }

    /// <summary>
    ///  Writing a program at the prompt runs the machine, so a session that is stopped there shows its new state.
    /// </summary>
    [TestMethod]
    public void WritingWhileStoppedShowsTheNewState()
    {
        using DapTestClient client = Launch("10 PRINT \"WAIT\";\"ING\"\n", stopOnEntry: false);
        client.Request("configurationDone", []);
        WaitFor(client, "WAITING");
        client.Request("pause", new() { ["threadId"] = 1 });
        Stop(client, "pause");
        client.Request("retro/basic/write", new() { ["text"] = "10 LET A=42\n" }).Bool("success").Should().BeTrue();
        client.Event("invalidated").ToJsonString().Should().Contain("all");
        WaitFor(client, "10 LET A=42");

        // One that has no room leaves the program that is there.
        string remark = new('A', 60);
        string large = string.Concat(Enumerable.Range(1, 400).Select(line => $"{line} REM {remark}\n"));
        Action write = () => client.Request("retro/basic/write", new() { ["text"] = large });
        write.Should().Throw<Exception>().WithMessage("*Out of memory*");
        client.Request("retro/basic/program", []).String("text").Should().Be("10 LET A=42\n");
    }

    /// <summary>
    ///  BASIC comes to its prompt from a HALT too, where the Z80 waits at the end of each line of the picture.
    /// </summary>
    [TestMethod]
    public void ThePromptIsEnteredFromAHalt()
    {
        Zx81Machine machine = new(Zx81Model.Zx81, Zx81MameTraces.LoadRomsOrBuild(Zx81Model.Zx81), 16);
        using Zx81DebugTarget target = new(machine);
        target.Boot(5);
        BasicProgram program = BasicProgram.Parse("10 FAST\n20 INPUT A\n", BasicDialect.Zx81).Program
            ?? throw new AssertFailedException("It has an error.");

        target.WriteBasicProgram(program);
        foreach (int code in TypedText.Codes(target, "r\r", out _)) { target.Key(code).Should().BeTrue(); }
        target.Boot(4);
        target.BasicInDirectMode.Should().BeFalse("it waits at INPUT");
        for (int cycles = 0; !(machine.Processor.IsWaiting && machine.Processor.IsInstructionBoundary); cycles++)
        {
            cycles.Should().BeLessThan(Zx81Machine.ClockHertz, "the picture has HALTs");
            machine.StepCycle();
        }

        target.EnterBasicPrompt(target.BasicRom ?? throw new AssertFailedException("BASIC isn't there."));
        target.Boot(4);
        Zx81DebugTargetTests.Text(target).Should().Contain("20 INPUT A").And.EndWith("K");
    }

    /// <summary>
    ///  An error in VAL's text is the program's, though the ROM checks the text as it checks a typed line; and the ROM of a
    ///  ZX80 has no BASIC that the debugger knows.
    /// </summary>
    [TestMethod]
    public void AnErrorInValStops()
    {
        using DapTestClient client = Launch("10 LET A$=\"1+\"\n20 PRINT VAL A$\n");
        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("C Nonsense in 20.");
        using Zx81DebugTarget zx80 = new(new(Zx81Model.Zx80, new Zx81Roms(new byte[Zx81Roms.Zx80Size]), 1));
        zx80.HostsBasic.Should().BeFalse();
        zx80.Basic.Should().BeNull();
    }

    /// <summary>
    ///  The addresses the debugger watches are the SDK source's, in every version of the ROM.
    /// </summary>
    /// <param name="version">The source's version.</param>
    /// <param name="model">The model that has it.</param>
    [TestMethod]
    [DataRow(1, Zx81Model.Zx81)]
    [DataRow(2, Zx81Model.Ts1000)]
    [DataRow(3, Zx81Model.Zx81)]
    [DataRow(4, Zx81Model.Ts1500)]
    public void TheRoutinesAreTheSources(int version, Zx81Model model)
    {
        AssemblyResult assembly = Zx81SdkModules.Assemble(
            Path.Join(AppContext.BaseDirectory, "Inputs", "Zx81", Zx81SdkModules.Source),
            version);

        IReadOnlyDictionary<string, long> symbols = assembly.SymbolsWithHistoricalNames;
        using Zx81DebugTarget target = new(new(model, new Zx81Roms(assembly.Sections[0].Bytes.ToArray()), 16));
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("The ROM isn't known.");
        symbols["NewLineKey::RunLine"].Should().Be(0x066C);
        rom.StatementStart.Should().Be(rom.Gone).And.Be((ushort)(symbols["NewLineKey::StatementDone"] - 3), "it is a call");
        symbols["NewLineKey::StatementDone"].Should().Be(0x0676);
        rom.Stops.Keys.Select(address => (long)address).Should().Contain(symbols["NewLineKey::Stop"]);
        ((long)rom.Prompt).Should().Be(symbols["NewLine"]);
        ((long)rom.Error).Should().Be(symbols["ReportErrorInL"]);
        ((long)rom.Run).Should().Be(symbols["RunProgram"]);
        ((long)rom.Continue).Should().Be(symbols["ContStatement"]);
        target.BasicPlace((ushort)(symbols["StoreLine"] - 3)).Should().Be(rom.Prompt, "a report ends with a jump");
        symbols["LlistStatement"].Should().Be(0x072C, "it is what follows the editor's code");
    }

    private static string? Set(DapTestClient client, string expression, string value) => client.Request("setExpression", new()
    {
        ["expression"] = expression,
        ["value"] = value,
        ["frameId"] = Frame(client)
    }).String("value");

    private static void Type(DapTestClient client, string keys)
    {
        foreach (char key in keys) { client.Request("retro/key", new() { ["code"] = (int)key }); }
    }

    private DapTestClient Launch(string text, bool stopOnEntry = true, JsonObject? options = null)
    {
        File.WriteAllText(_program, text);
        options ??= [];
        options["machine"] = DebugMachines.Zx81;
        options["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs");
        options["basic"] = _program;
        options["speed"] = "max";
        options["stopOnEntry"] = stopOnEntry;
        DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", options);
        return client;
    }

    private void Go(DapTestClient client, int line)
    {
        JsonObject targets = client.Request("gotoTargets", new()
        {
            ["source"] = new JsonObject { ["path"] = _program },
            ["line"] = line
        });

        int? target = (targets["targets"] as JsonArray)?.OfType<JsonObject>().First().Int("id");
        client.Request("goto", new() { ["threadId"] = BasicThread, ["targetId"] = target });
        Stop(client, "goto");
    }

    private void SetBreakpoint(DapTestClient client, params int[] lines)
    {
        JsonArray breakpoints = [];
        foreach (int line in lines) { breakpoints.Add((JsonNode)new JsonObject { ["line"] = line }); }
        JsonObject set = client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = _program },
            ["breakpoints"] = breakpoints
        });

        foreach (JsonObject one in (set["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
        {
            one.Bool("verified").Should().BeTrue(set.ToJsonString());
        }
    }

    private static void WaitFor(DapTestClient client, string text)
    {
        Stopwatch elapsed = Stopwatch.StartNew();
        while (!client.Request("retro/text", []).ToJsonString().Contains(text, StringComparison.Ordinal))
        {
            elapsed.Elapsed.Should().BeLessThan(
                TimeSpan.FromSeconds(30),
                "the screen shows {0}, not {1}",
                text,
                client.Request("retro/text", []).ToJsonString());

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

    private static void Continue(DapTestClient client) =>
        client.Request("continue", new() { ["threadId"] = BasicThread });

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
