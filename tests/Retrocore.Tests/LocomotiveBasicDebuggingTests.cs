// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Cpc;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Locomotive BASIC in the debugger: a launched program stops at its breakpoints, steps, errors, STOP and ESC, with its
///  GOSUBs, loops and variables.
/// </summary>
/// <remarks>
///  <para>
///   They run Amstrad's ROMs, and are skipped without them.
///  </para>
/// </remarks>
[TestClass]
public sealed class LocomotiveBasicDebuggingTests
{
    private const int BasicThread = 2;

    // The code ESC types.
    private const int Escape = 27;

    private string _program = "";

    /// <summary>
    ///  Names a file for the program.
    /// </summary>
    [TestInitialize]
    public void Create() => _program = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.locomotive.bas");

    /// <summary>
    ///  Deletes the file.
    /// </summary>
    [TestCleanup]
    public void Delete() => File.Delete(_program);

    /// <summary>
    ///  A program launches and runs to its first statement; a breakpoint, steps, a GOSUB's frame, loops, the variables and
    ///  an error are BASIC's.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("464")]
    [DataRow("664")]
    [DataRow("6128")]
    public void ProgramsDebugByTheLine(string model)
    {
        using DapTestClient client = Launch(
            """
            5 DEF FNa(x)=x*x:p=FNa(3)
            10 a=1:total%=2:DIM q(3):n$="CPC":DIM m$(2,3):m$(2,1)="abc"
            20 FOR i=1 TO 3:FOR j=1.5 TO 2 STEP 0.5:GOSUB 100:NEXT j:NEXT i
            30 IF a>1 THEN a=a+1:b=1 ELSE b=2
            40 PRINT "a: b";:x=ASC("")
            60 STOP
            100 a=a+i: q(i)=a
            110 RETURN

            """,
            options: new() { ["model"] = model });

        JsonObject capabilities = client.Event("capabilities");
        JsonArray offered = capabilities["capabilities"]?["exceptionBreakpointFilters"] as JsonArray ?? [];
        offered.Select(filter => filter?["filter"]?.GetValue<string>()).Should().Contain(["basicErrors", "basicStop"]);
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("5: DEF FNa(x)=x*x");
        Step(client, "next");
        Frames(client).Should().Equal("5: p=FNa(3)");
        Step(client, "next");
        Frames(client).Should().Equal("10: a=1");
        Evaluate(client, "FNa(3)").Should().Be(Evaluate(client, "p")).And.Be("9");
        FluentActions.Invoking(() => Evaluate(client, "RND")).Should().Throw<Exception>().WithMessage("*RND*");
        Step(client, "next");
        Frames(client).Should().Equal("10: total%=2");

        SetBreakpoint(client, 7);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("100: a=a+i", "20: GOSUB 100 (GOSUB)");
        Evaluate(client, "a*10+total%").Should().Be("12");
        Evaluate(client, "n$+\"!\"").Should().Be("\"CPC!\"");
        Evaluate(client, "LEFT$(m$(2,1),2)").Should().Be("\"ab\"");
        List<string> scopes = Scopes(client);
        scopes.Should().Contain("A=1").And.Contain("TOTAL%=2").And.Contain("N$=\"CPC\"").And.Contain("P=9");
        scopes.Should().Contain("I=1 TO 3 STEP 1 (FOR in line 20)").And.Contain("J=1.5 TO 2 STEP 0.5 (FOR in line 20)");
        scopes.Should().Contain("Q=Q(3): 4 elements").And.Contain("Current line=100");

        SetBreakpoint(client);
        Step(client, "next");
        Frames(client).Should().Equal("100: q(i)=a", "20: GOSUB 100 (GOSUB)");
        Step(client, "stepOut");
        Frames(client).Should().Equal("20: NEXT j");
        Step(client, "next");
        Frames(client).Should().Equal("20: GOSUB 100");
        Step(client, "next");
        Frames(client).Should().Equal("20: NEXT j");
        Evaluate(client, "a").Should().Be("3");

        SetBreakpoint(client, 4);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("30: IF a>1 THEN a=a+1");
        Step(client, "next");
        Frames(client).Should().Equal("30: b=1 ELSE b=2");
        Evaluate(client, "q(3)").Should().Be("13");
        Step(client, "next");
        Frames(client).Should().Equal("40: PRINT \"a: b\";");

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("Improper argument in 40 (code 5).");
        Frames(client).Should().Equal("40: x=ASC(\"\")");
        Continue(client);
        WaitFor(client, "Improper argument in 40");
    }

    /// <summary>
    ///  STOP, END and the program's end stop as what they are, and CONT goes on.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("464")]
    [DataRow("6128")]
    public void StopsAndEndsStop(string model)
    {
        using DapTestClient client = Launch(
            "10 a=1\n20 IF a=1 THEN STOP\n30 END\n40 a=2\n",
            stopOnEntry: false,
            options: new() { ["model"] = model });

        client.Request("setExceptionBreakpoints", new()
        {
            ["filters"] = new JsonArray("basicErrors", "basicStop", "basicStart")
        });

        client.Request("configurationDone", []);
        Stop(client, "breakpoint").String("description").Should().Contain("RUN starts");
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("STOP in 20.");
        Frames(client).Should().Equal("20: IF a=1 THEN STOP");
        Continue(client);
        WaitFor(client, "Break in 20");
        WaitForPrompt(client);

        Type(client, "CONT\r");
        Stop(client, "breakpoint").String("description").Should().Contain("CONT resumes");
        Frames(client).Should().Equal("30: END");
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("END in 30.");
        Continue(client);
        Type(client, "GOTO 40\r");
        Stop(client, "exception").String("description").Should().Be("the end of the program in 40.");
        Continue(client);
        Type(client, "PRINT \"=\";a*3\r");
        WaitFor(client, "= 6");
    }

    /// <summary>
    ///  Values can be set, a new variable is made at a statement's start, and Set Next Statement moves the program.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("464")]
    [DataRow("6128")]
    public void ValuesAndTheNextStatementCanBeSet(string model)
    {
        using DapTestClient client = Launch(
            """
            10 a$="x":b=1:DIM c(2,2):i%=3
            20 c$=a$
            30 PRINT c$;b;d;c(2,1);i%:STOP
            40 b=b+1: GOSUB 100:PRINT "back";b:STOP
            100 b=b*10:RETURN

            """,
            options: new() { ["model"] = model });

        client.Request("configurationDone", []);
        Stop(client, "entry");
        SetBreakpoint(client, 2);
        Continue(client);
        Stop(client, "breakpoint");
        Set(client, "a$", "\"LONGER THAN IT WAS\"").Should().Be("\"LONGER THAN IT WAS\"");
        Set(client, "b", "2.5").Should().Be("2.5");
        Set(client, "d", "7").Should().Be("7");
        Set(client, "c(2,1)", "b*2").Should().Be("5");
        Set(client, "i%", "6.5").Should().Be("7", "BASIC rounds it");
        FluentActions.Invoking(() => Set(client, "e(1)", "1")).Should().Throw<Exception>().WithMessage("*DIM it first*");
        Continue(client);
        WaitFor(client, "LONGER THAN IT WAS 2.5  7  5  7");

        Type(client, "RUN\r");
        Stop(client, "breakpoint");
        Go(client, line: 4);
        Frames(client).Should().Equal("40: b=b+1");
        Step(client, "next");
        Step(client, "stepIn");
        Frames(client).Should().Equal("100: b=b*10", "40: GOSUB 100 (GOSUB)");
        Step(client, "stepOut");
        Frames(client).Should().Equal("40: PRINT \"back\";b");
        Continue(client);
        WaitFor(client, "back 20");
    }

    /// <summary>
    ///  While INPUT waits, the program is where it waits, with its GOSUBs; and ESC twice stops the program.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("464")]
    [DataRow("6128")]
    public void InputKeepsTheProgramsPlace(string model)
    {
        using DapTestClient client = Launch(
            """
            10 GOSUB 100
            20 GOTO 20
            100 INPUT "NUMBER ";a
            110 RETURN

            """,
            stopOnEntry: false,
            options: new() { ["model"] = model });

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        client.Request("configurationDone", []);
        WaitFor(client, "NUMBER");
        client.Request("pause", new() { ["threadId"] = BasicThread });
        Stop(client, "pause");
        Frames(client)[0].Should().StartWith("100: INPUT \"NUMBER \";a");
        Frames(client)[1].Should().Be("10: GOSUB 100 (GOSUB)");
        Continue(client);
        Type(client, "12\r");
        SetBreakpoint(client, 2);
        Stop(client, "breakpoint");
        Evaluate(client, "a").Should().Be("12");
        SetBreakpoint(client);
        Continue(client);

        // The first ESC waits for a key.
        client.Request("retro/key", new() { ["code"] = Escape });
        client.Request("retro/key", new() { ["code"] = Escape });
        Stop(client, "exception").String("description").Should().Be("BREAK in 20.");
        Continue(client);
        WaitFor(client, "Break in 20");
    }

    /// <summary>
    ///  ON ERROR GOTO's errors are handled ones, but not one in the lines that handle it; what a timer calls has a frame of
    ///  its own, and comes back to where it was.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("464")]
    [DataRow("6128")]
    public void HandlersAreFollowed(string model)
    {
        using DapTestClient client = Launch(
            """
            10 ON ERROR GOTO 200
            20 ERROR 40
            30 ON ERROR GOTO 0:AFTER 10 GOSUB 100
            40 a=a+1:b=b+1:c=c+1:d=d+1:e=e+1:f=f+1:g=g+1:GOTO 40
            100 t=1
            110 RETURN
            200 IF ERL=20 THEN RESUME 30
            210 ERROR 41

            """,
            options: new() { ["model"] = model });

        client.Request("setExceptionBreakpoints", new()
        {
            ["filters"] = new JsonArray("basicErrors", "basicHandledErrors")
        });

        client.Request("configurationDone", []);
        Stop(client, "entry");
        SetBreakpoint(client, 5, 7);
        Continue(client);
        Stop(client, "exception").String("description").Should().StartWith("Unknown error in 20 (code 40)").And.Contain("handler");
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("200: IF ERL=20 THEN RESUME 30");
        Evaluate(client, "ERR").Should().Be("40");
        Evaluate(client, "ERL").Should().Be("20");
        Continue(client);
        Stop(client, "breakpoint");
        string[] frames = Frames(client);
        frames.Should().HaveCount(2);
        frames[0].Should().Be("100: t=1");
        frames[1].Should().StartWith("40: ").And.EndWith("(AFTER or EVERY)");
        SetBreakpoint(client);
        Step(client, "stepOut");
        Frames(client).Should().Equal(frames[1].Replace(" (AFTER or EVERY)", "", StringComparison.Ordinal));
        Go(client, line: 8);
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("Unknown error in 210 (code 41).");
    }

    /// <summary>
    ///  What ON SQ and ON BREAK call has a frame that says so, at the statement it comes back to.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("464")]
    [DataRow("6128")]
    public void SoundAndBreakSubroutinesHaveFrames(string model)
    {
        using DapTestClient client = Launch(
            """
            10 ON BREAK GOSUB 200:ON SQ(1) GOSUB 100
            20 a=a+1:b=b+1:c=c+1:d=d+1:e=e+1:f=f+1:g=g+1:GOTO 20
            100 s=1:RETURN
            200 t=1:RETURN

            """,
            options: new() { ["model"] = model });

        client.Request("configurationDone", []);
        Stop(client, "entry");
        SetBreakpoint(client, 3, 4);
        Continue(client);
        Stop(client, "breakpoint");
        Returns(client, "100: s=1", "ON SQ");
        Continue(client);
        client.Request("retro/key", new() { ["code"] = Escape });
        client.Request("retro/key", new() { ["code"] = Escape });
        Stop(client, "breakpoint");
        Returns(client, "200: t=1", "ON BREAK");

        static void Returns(DapTestClient client, string statement, string kind)
        {
            string[] frames = Frames(client);
            frames.Should().HaveCount(2);
            frames[0].Should().Be(statement);
            frames[1].Should().EndWith($" ({kind})");
            Step(client, "stepOut");
            Frames(client).Should().Equal(frames[1].Replace($" ({kind})", "", StringComparison.Ordinal));
        }
    }

    /// <summary>
    ///  After a syntax error BASIC has the line edited, which is its prompt's work and not the program's; and error 31
    ///  is unknown on the 464 alone. An <c>EDIT</c> that fails in a program is the program's error.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="message">What error 31 is.</param>
    [TestMethod]
    [DataRow("464", "Unknown error")]
    [DataRow("664", "File not open")]
    [DataRow("6128", "File not open")]
    public void AfterASyntaxErrorBasicIsAtItsPrompt(string model, string message)
    {
        using DapTestClient client = Launch(
            "10 ON ERROR GOTO 20:ERROR 31\n20 RESUME 30\n30 IF b=0 THEN b=1:ON ERROR GOTO 50:EDIT 999\n40 ON ERROR GOTO 0:PRINT )\n50 RESUME 40\n",
            stopOnEntry: false,
            options: new() { ["model"] = model });

        client.Request("setExceptionBreakpoints", new()
        {
            ["filters"] = new JsonArray("basicErrors", "basicHandledErrors")
        });

        client.Request("configurationDone", []);
        Stop(client, "exception").String("description").Should().Contain($"{message} in 10 (code 31)");
        Continue(client);
        Stop(client, "exception").String("description").Should().Contain("Line does not exist in 30 (code 8)");
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("Syntax error in 40 (code 2).");
        Continue(client);
        WaitFor(client, "GOTO 0:PRINT )");
        WaitForPrompt(client);
    }

    /// <summary>
    ///  A step into CALL is in the machine code, and one over it is not.
    /// </summary>
    [TestMethod]
    public void AStepIntoCallIsInMachineCode()
    {
        using DapTestClient client = Launch(
            """
            10 POKE &4000,&C9:a=0
            20 CALL &4000
            30 IF a=0 THEN CALL &4000
            40 CALL &BC02
            50 a=1

            """);

        client.Request("configurationDone", []);
        Stop(client, "entry");
        SetBreakpoint(client, 2);
        Continue(client);
        Stop(client, "breakpoint");
        Step(client, "stepIn");
        Frames(client)[0].Should().StartWith("20: CALL &4000").And.Contain("machine code at $4000");
        Step(client, "next");
        Frames(client).Should().Equal("30: IF a=0 THEN CALL &4000");
        Step(client, "stepIn");
        Frames(client)[0].Should().Contain("machine code at $4000");
        Step(client, "next");
        Frames(client).Should().Equal("40: CALL &BC02");
        Step(client, "next");
        Frames(client).Should().Equal("50: a=1");
    }

    /// <summary>
    ///  A program can be written while another waits for a key: BASIC goes back to its prompt, and runs the new one.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="waits">What the program does.</param>
    [TestMethod]
    [DataRow("464", "INPUT A")]
    [DataRow("464", "GOTO 20")]
    [DataRow("6128", "INPUT A")]
    [DataRow("6128", "GOTO 20")]
    public void ProgramsAreWrittenWhileOneRuns(string model, string waits)
    {
        using DapTestClient client = Launch(
            $"10 PRINT \"WAITING\":GOSUB 20\n20 {waits}\n",
            stopOnEntry: false,
            options: new() { ["model"] = model });

        client.Request("configurationDone", []);
        WaitFor(client, "WAITING");
        const string Program = "10 a=6*7\n20 PRINT \"=\";a\n";
        JsonObject written = client.Request("retro/basic/write", new() { ["text"] = Program });
        written.Bool("success").Should().BeTrue();
        written.Bool("returnedToPrompt").Should().BeTrue();
        client.Request("retro/basic/program", []).String("text").Should().Be(Program);
        Type(client, "RUN\r");
        WaitFor(client, "= 42");
    }

    /// <summary>
    ///  A ROM with other code where BASIC's routines are has no BASIC thread.
    /// </summary>
    [TestMethod]
    public void AnotherRomIsNotFollowed()
    {
        using CpcDebugTarget target = new(new(CpcModel.Cpc6128, new(new byte[0x8000], new byte[0x4000])));
        target.BasicRom.Should().BeNull();
        target.HasBasicSource.Should().BeFalse();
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
        options ??= [];
        _ = CpcMameTraces.LoadRomsOrSkip(options.String("model") switch
        {
            "464" => CpcModel.Cpc464,
            "664" => CpcModel.Cpc664,
            _ => CpcModel.Cpc6128
        });

        File.WriteAllText(_program, text);
        options["machine"] = DebugMachines.Cpc;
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

    // BASIC prints that a program stopped just before it is at its prompt.
    private static void WaitForPrompt(DapTestClient client)
    {
        Stopwatch elapsed = Stopwatch.StartNew();
        while (Frames(client) is not ["BASIC: ready"])
        {
            elapsed.Elapsed.Should().BeLessThan(TimeSpan.FromSeconds(30), "BASIC is at its prompt");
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
