// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Spectrum;
using System.Buffers.Binary;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Spectrum BASIC in the debugger: a launched program stops at its breakpoints, steps, errors, STOP and BREAK, with its GO
///  SUBs, loops and variables.
/// </summary>
/// <remarks>
///  <para>
///   They run the 48K's ROM, its dump or the SDK's build of it.
///  </para>
/// </remarks>
[TestClass]
public sealed class SpectrumBasicDebuggingTests
{
    private const int BasicThread = 2;

    private string _program = "";

    /// <summary>
    ///  Names a file for the program.
    /// </summary>
    [TestInitialize]
    public void Create() => _program = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.spectrum.bas");

    /// <summary>
    ///  Deletes the file.
    /// </summary>
    [TestCleanup]
    public void Delete() => File.Delete(_program);

    /// <summary>
    ///  A program launches and runs to its first statement; a breakpoint, steps, the statement after THEN, a GO SUB's frame,
    ///  loops, the variables, an error and STOP are BASIC's.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="interface1">
    ///  Whether it has the ZX Interface 1, whose ROM takes every error first, and has its own code at BASIC's addresses.
    /// </param>
    [TestMethod]
    [DataRow("48k", false)]
    [DataRow("16k", false)]
    [DataRow("48k", true)]
    public void ProgramsDebugByTheLine(string model, bool interface1)
    {
        if (interface1) { SpectrumInterface1Tests.LoadRom(2); }
        using DapTestClient client = Launch(
            """
            5 DEF FN a(x)=x*x: LET p=FN a(3)
            10 LET a=1: LET total=2: DIM q(3): LET n$="ZX": DIM m$(2,3): LET m$(2)="abc"
            20 FOR i=1 TO 3: FOR j=1.5 TO 2 STEP .5: GO SUB 100: NEXT j: NEXT i
            30 IF a>1 THEN LET a=a+1: LET b=1
            40 PRINT "a: b";: LET x=1/0
            60 STOP
            100 LET a=a+i:  LET q(i)=a
            110 RETURN

            """,
            options: new() { ["model"] = model, ["interface1"] = interface1 });

        JsonObject capabilities = client.Event("capabilities");
        JsonArray offered = capabilities["capabilities"]?["exceptionBreakpointFilters"] as JsonArray ?? [];
        offered.Select(filter => filter?["filter"]?.GetValue<string>()).Should().Contain(["basicErrors", "basicStop"]);
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("5: DEF FN a(x)=x*x");
        Step(client, "next");
        Frames(client).Should().Equal("5: LET p=FN a(3)");
        Step(client, "next");
        Frames(client).Should().Equal("10: LET a=1");
        Evaluate(client, "FN a(3)").Should().Be(Evaluate(client, "p")).And.Be("9");
        FluentActions.Invoking(() => Evaluate(client, "RND")).Should().Throw<Exception>().WithMessage("*RND*");
        Step(client, "next");
        Frames(client).Should().Equal("10: LET total=2");

        SetBreakpoint(client, 7);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("100: LET a=a+i", "20: GO SUB 100 (GOSUB)");
        Evaluate(client, "a*10+total").Should().Be("12");
        Evaluate(client, "n$+\"!\"").Should().Be("\"ZX!\"");
        Evaluate(client, "m$(2)( TO 2)").Should().Be("\"ab\"");
        List<string> scopes = Scopes(client);
        scopes.Should().Contain("a=1").And.Contain("total=2").And.Contain("n$=\"ZX\"").And.Contain("p=9");
        scopes.Should().Contain("i=1 TO 3 STEP 1 (FOR in line 20)").And.Contain("j=1.5 TO 2 STEP 0.5 (FOR in line 20)");
        scopes.Should().Contain(scope => scope.StartsWith("q=q(3): 3 elements", StringComparison.Ordinal));
        scopes.Should().Contain("Current line=100");

        SetBreakpoint(client);
        Step(client, "next");
        Frames(client).Should().Equal("100: LET q(i)=a", "20: GO SUB 100 (GOSUB)");
        Step(client, "stepOut");
        Frames(client).Should().Equal("20: NEXT j");
        Step(client, "next");
        Frames(client).Should().Equal("20: GO SUB 100");
        Step(client, "next");
        Frames(client).Should().Equal("20: NEXT j");
        Evaluate(client, "a").Should().Be("3");

        SetBreakpoint(client, 4);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("30: IF a>1 THEN");
        Step(client, "next");
        Frames(client).Should().Equal("30: LET a=a+1");
        Evaluate(client, "q(3)").Should().Be("13");

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("6 Number too big in 40.");
        Frames(client).Should().Equal("40: LET x=1/0");
        Continue(client);
        WaitFor(client, "6 Number too big, 40:2");
    }

    /// <summary>
    ///  STOP and the program's end stop as BASIC reports them, and GO TO past the last line is an end.
    /// </summary>
    /// <param name="interface1">Whether it has the ZX Interface 1, which says that the program finished.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void StopsAndEndsStop(bool interface1)
    {
        if (interface1) { SpectrumInterface1Tests.LoadRom(2); }
        using DapTestClient client = Launch(
            "10 LET a=1\n20 STOP\n30 GO TO 100\n",
            stopOnEntry: false,
            new() { ["interface1"] = interface1 });

        client.Request("setExceptionBreakpoints", new()
        {
            ["filters"] = new JsonArray("basicErrors", "basicStop", "basicStart")
        });

        client.Request("configurationDone", []);
        Stop(client, "breakpoint").String("description").Should().Contain("RUN starts");
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("STOP in 20.");
        Frames(client).Should().Equal("20: STOP");
        Continue(client);
        WaitFor(client, "9 STOP statement, 20:1");
        Frames(client).Should().Equal("BASIC: ready");

        // CONTINUE's key, and ENTER.
        Type(client, "c\r");
        Stop(client, "breakpoint").String("description").Should().Contain("CONT resumes");
        Frames(client).Should().Equal("30: GO TO 100");
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("the end of the program in 30.");
        Continue(client);
        WaitFor(client, interface1 ? "Program finished" : "0 OK, 30:1");
    }

    /// <summary>
    ///  The ZX Interface 1's own errors stop as BASIC's do.
    /// </summary>
    /// <param name="version">The version of the interface's ROM.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void TheInterfacesErrorsStop(int version)
    {
        SpectrumInterface1Tests.LoadRom(version);
        using DapTestClient client = Launch(
            "10 LET a=5\n20 LOAD *\"m\";1;\"none\"\n30 STOP\n",
            stopOnEntry: false,
            new() { ["interface1"] = true, ["interface1Rom"] = version });

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        client.Request("configurationDone", []);
        Stop(client, "exception").String("description").Should().Be("Microdrive not present in 20.");
        Frames(client).Should().Equal("20: LOAD *\"m\";1;\"none\"");
        Continue(client);
        WaitFor(client, "Microdrive not present");
        Frames(client).Should().Equal("BASIC: ready");
    }

    /// <summary>
    ///  Breakpoints go with the program when the ZX Interface 1 makes room below it as the program runs, for its variables
    ///  and for a channel.
    /// </summary>
    [TestMethod]
    public void BreakpointsGoWithTheProgram()
    {
        SpectrumInterface1Tests.LoadRom(2);
        using DapTestClient client = Launch(
            "10 CLS #\n20 LET a=1: LET a=2\n30 OPEN #4;\"t\"\n40 LET a=3\n50 STOP\n",
            options: new() { ["interface1"] = true });

        client.Request("configurationDone", []);
        Stop(client, "entry");
        int before = Program(client);
        SetBreakpoint(client, 2, 4);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("20: LET a=1");
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("40: LET a=3");
        Program(client).Should().BeGreaterThan(before + 58);
    }

    /// <summary>
    ///  A string of another length, a new variable and a number can be set at a statement's start, and the program goes on
    ///  with them; so does Set Next Statement, whose GO SUB comes back to the right place.
    /// </summary>
    [TestMethod]
    public void ValuesAndTheNextStatementCanBeSet()
    {
        using DapTestClient client = Launch(
            """
            10 LET a$="x": LET b=1: DIM c(2,2): DIM f$(4): DIM g$(2,3)
            20 LET c$=a$
            30 PRINT c$;b;d;c(2,1): STOP
            40 LET b=b+1:  GO SUB 100: PRINT "back";b: STOP
            100 LET b=b*10: RETURN

            """);

        client.Request("configurationDone", []);
        Stop(client, "entry");
        SetBreakpoint(client, 2);
        Continue(client);
        Stop(client, "breakpoint");
        Set(client, "a$", "\"LONGER THAN IT WAS\"").Should().Be("\"LONGER THAN IT WAS\"");
        Set(client, "b", "2.5").Should().Be("2.5");
        Set(client, "d", "7").Should().Be("7");
        Set(client, "c(2,1)", "b*2").Should().Be("5");
        FluentActions.Invoking(() => Set(client, "e(1)", "1")).Should().Throw<Exception>().WithMessage("*DIM it first*");
        FluentActions.Invoking(() => Set(client, "g$", "\"X\"")).Should().Throw<Exception>().WithMessage("*array of strings*");
        Set(client, "f$", "\"AB\"").Should().Be("\"AB  \"", "DIM gave it four characters");
        FluentActions.Invoking(() => Set(client, "f$(1)", "\"X\"")).Should().Throw<Exception>().WithMessage("*part of a string*");
        Continue(client);
        WaitFor(client, "LONGER THAN IT WAS2.575");

        Type(client, "r\r");
        Stop(client, "breakpoint");
        Go(client, line: 4);
        Frames(client).Should().Equal("40: LET b=b+1");
        Step(client, "next");
        Step(client, "stepIn");
        Frames(client).Should().Equal("100: LET b=b*10", "40: GO SUB 100 (GOSUB)");
        Step(client, "stepOut");
        Frames(client).Should().Equal("40: PRINT \"back\";b");
        Continue(client);
        WaitFor(client, "back20");
    }

    /// <summary>
    ///  While INPUT waits, the program is where it waits, with its GO SUBs; an error in what is typed is INPUT's own, and
    ///  BREAK stops the program.
    /// </summary>
    [TestMethod]
    public void InputKeepsTheProgramsPlace()
    {
        using DapTestClient client = Launch(
            """
            10 GO SUB 100
            20 GO TO 20
            100 INPUT "NUMBER ";a
            110 RETURN

            """,
            stopOnEntry: false);

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        client.Request("configurationDone", []);
        WaitFor(client, "NUMBER");
        client.Request("pause", new() { ["threadId"] = BasicThread });
        Stop(client, "pause");
        Frames(client)[0].Should().StartWith("100: INPUT \"NUMBER \";a");
        Frames(client)[1].Should().Be("10: GO SUB 100 (GOSUB)");
        Continue(client);

        // Not a number: it is asked for again.
        Type(client, "1/\r");
        Type(client, "\b2\r");
        SetBreakpoint(client, 2);
        Stop(client, "breakpoint");
        Evaluate(client, "a").Should().Be("12");
        SetBreakpoint(client);
        Continue(client);

        // CAPS SHIFT and the space key.
        client.Request("retro/key", new() { ["code"] = 3 });
        Stop(client, "exception").String("description").Should().Be("BREAK in 20.");
    }

    /// <summary>
    ///  The cursor key down is STOP at INPUT LINE, where the word can't be typed.
    /// </summary>
    [TestMethod]
    public void StopAtInputStops()
    {
        using DapTestClient client = Launch("10 INPUT \"NAME \";LINE a$\n", stopOnEntry: false);
        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        client.Request("configurationDone", []);
        WaitFor(client, "NAME");
        client.Request("retro/key", new() { ["code"] = 31 });
        Stop(client, "exception").String("description").Should().Be("STOP in INPUT in 10.");
        Continue(client);
        WaitFor(client, "H STOP in INPUT, 10:1");
    }

    /// <summary>
    ///  A program can be written while another runs: BASIC goes back to its prompt, and runs the new one.
    /// </summary>
    [TestMethod]
    public void ProgramsAreWrittenWhileOneRuns()
    {
        using DapTestClient client = Launch("10 PRINT \"WAITING\": GO SUB 20\n20 INPUT A\n", stopOnEntry: false);
        client.Request("configurationDone", []);
        WaitFor(client, "WAITING");
        const string Program = "10 LET a=6*7\n20 PRINT \"=\";a\n";
        JsonObject written = client.Request("retro/basic/write", new() { ["text"] = Program });
        written.Bool("success").Should().BeTrue();
        written.Bool("returnedToPrompt").Should().BeTrue();
        client.Request("retro/basic/program", []).String("text").Should().Be(Program);
        Type(client, "r\r");
        WaitFor(client, "=42");
    }

    /// <summary>
    ///  A pause while the ZX Interface 1 works shows the statement that runs, though the interface has moved the program
    ///  since the statement began.
    /// </summary>
    [TestMethod]
    public void APauseInAMovedStatementShowsIt()
    {
        SpectrumInterface1Tests.LoadRom(2);
        string cartridge = Path.ChangeExtension(_program, ".mdr");
        byte[] image = SpectrumInterface1Tests.Image(254, 0, 254);
        image[^1] = 0;
        File.WriteAllBytes(cartridge, image);
        try
        {
            using DapTestClient client = Launch(
                "10 LET a=1: FORMAT \"m\";1;\"new\"\n20 GO TO 10\n",
                options: new() { ["microdrives"] = new JsonArray(cartridge) });

            client.Request("configurationDone", []);
            Stop(client, "entry");
            int before = Program(client);
            Step(client, "next");
            Continue(client);
            WaitForActivity(client, "writing");
            client.Request("pause", new() { ["threadId"] = 1 });
            Stop(client, "pause");
            Program(client).Should().BeGreaterThan(before);
            Frames(client).Should().Equal("10: FORMAT \"m\";1;\"new\"");
        }
        finally
        {
            File.Delete(cartridge);
        }
    }

    private static void WaitForActivity(DapTestClient client, string activity)
    {
        Stopwatch elapsed = Stopwatch.StartNew();
        while (Activity(client) != activity)
        {
            elapsed.Elapsed.Should().BeLessThan(TimeSpan.FromSeconds(30), "the drive must get to {0}", activity);
            Thread.Sleep(5);
        }
    }

    private static string? Activity(DapTestClient client) =>
        (client.Request("retro/devices", [])["devices"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Single(device => device.String("id") == "microdrive1")
            .String("activity");

    /// <summary>
    ///  A program can be written while the ZX Interface 1 formats a cartridge, whose drive then stops: it would erase the
    ///  whole of it if it went on.
    /// </summary>
    [TestMethod]
    public void WritingAProgramStopsAMicrodrive()
    {
        SpectrumInterface1Tests.LoadRom(2);
        string cartridge = Path.ChangeExtension(_program, ".mdr");
        byte[] image = SpectrumInterface1Tests.Image(254, 0, 254);
        image[^1] = 0;
        File.WriteAllBytes(cartridge, image);
        try
        {
            using DapTestClient client = Launch(
                "10 FORMAT \"m\";1;\"new\"\n20 GO TO 10\n",
                stopOnEntry: false,
                new() { ["microdrives"] = new JsonArray(cartridge) });

            client.Request("configurationDone", []);
            WaitForActivity(client, "writing");
            client.Request("retro/basic/write", new() { ["text"] = "10 PRINT \"=\";6*7;USR \"a\"\n" });
            Activity(client).Should().Be("idle");
            Type(client, "r\r");
            WaitFor(client, "=4265368");
        }
        finally
        {
            File.Delete(cartridge);
        }
    }

    /// <summary>
    ///  An error in VAL's text is the program's, though the ROM checks the text as it checks a typed line; and a line that
    ///  starts with a colon stops at its first statement.
    /// </summary>
    [TestMethod]
    public void AnErrorInValAndAnEmptyStatementStop()
    {
        using DapTestClient client = Launch("5 CLS\n10 :LET a$=\"1+\"\n20 PRINT VAL a$\n");
        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("configurationDone", []);
        Stop(client, "entry");
        SetBreakpoint(client, 2);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("10: LET a$=\"1+\"");
        Continue(client);
        Stop(client, "exception").String("description").Should().Be("C Nonsense in BASIC in 20.");
    }

    /// <summary>
    ///  A program that moves ERR_SP, so that BREAK doesn't stop it, is still followed.
    /// </summary>
    /// <param name="place">Where it moves it, in the page it is in.</param>
    [TestMethod]
    [DataRow("0")]
    [DataRow("PEEK 23730-5")]
    public void AProgramThatRefusesBreakStops(string place)
    {
        using DapTestClient client = Launch($"10 POKE 23613,{place}\n20 LET a=1\n30 GO TO 20\n");
        client.Request("configurationDone", []);
        Stop(client, "entry");
        SetBreakpoint(client, 3);
        Continue(client);
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("30: GO TO 20");
    }

    /// <summary>
    ///  The addresses the debugger watches are the SDK source's.
    /// </summary>
    [TestMethod]
    public void TheRoutinesAreTheSources()
    {
        IReadOnlyDictionary<string, long> symbols = SpectrumSdkModules.Assemble(
            Path.Join(AppContext.BaseDirectory, "Inputs", "Spectrum", SpectrumSdkModules.Source)).SymbolsWithHistoricalNames;

        using SpectrumDebugTarget target = new(new(SpectrumModel.Spectrum48K, SpectrumMameTraces.LoadRoms()));
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("The ROM isn't known.");
        ((long)rom.StatementStart).Should().Be(symbols["STMT_L_1"]);
        rom.Gone.Should().Be((ushort)(rom.StatementStart + 0x14), "it is in the same routine, without a name");
        symbols["MAIN_EXEC"].Should().Be(0x12A2);
        symbols["ED_ERROR"].Should().Be(0x107F);
        symbols["ED_FULL"].Should().Be(0x1167);
        symbols["InitialChannels"].Should().Be(0x15AF, "it is what follows the main loop's code");
        ((long)rom.Prompt).Should().Be(symbols["MAIN_2"]);
        ((long)rom.Error).Should().Be(symbols["ERROR_3"]);
        ((long)rom.Run).Should().Be(symbols["RUN"]);
        ((long)rom.Continue).Should().Be(symbols["CONTINUE"]);
        rom.Stops.Keys.Select(address => (long)address).Should().Contain(symbols["MAIN_4"]);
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
        options["machine"] = DebugMachines.Spectrum;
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

    // Where the program is, by the ROM's PROG.
    private static int Program(DapTestClient client)
    {
        JsonObject arguments = new() { ["memoryReference"] = "0x5C53", ["count"] = 2 };
        byte[] bytes = Convert.FromBase64String(client.Request("readMemory", arguments).String("data") ?? "");
        return BinaryPrimitives.ReadUInt16LittleEndian(bytes);
    }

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
