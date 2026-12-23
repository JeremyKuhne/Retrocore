// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using System.Diagnostics;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  AppleSoft on the Apple IIgs under the debugger, with the SDK's source of the ROM's: a launched program's breakpoints,
///  steps, GOSUB frames, variables and errors, and double low resolution. Each but the Apple II
///  Plus's needs the Apple IIgs's ROMs.
/// </summary>
[TestClass]
public sealed class Apple2gsBasicTests
{
    private const int BasicThread = 2;
    private const string CallProgram = "10 POKE 768,96\n20 CALL -936\n30 CALL 768\n40 END\n";

    private string _program = "";

    /// <summary>
    ///  Gets a file for the program.
    /// </summary>
    [TestInitialize]
    public void Create() => _program = Path.Join(Path.GetTempPath(), $"retrocore-iigs-{Guid.NewGuid():N}.bas");

    /// <summary>
    ///  Deletes the program's file.
    /// </summary>
    [TestCleanup]
    public void Delete() => File.Delete(_program);

    /// <summary>
    ///  A launch goes from the firmware's request for a startup disk to AppleSoft, loads the program and runs it to its
    ///  first statement; steps, a breakpoint, a GOSUB's frame, the FOR loop, the variables and an error are AppleSoft's.
    /// </summary>
    /// <param name="model">The ROM.</param>
    [TestMethod]
    [DataRow("rom00")]
    [DataRow("rom01")]
    [DataRow("rom03")]
    public void ProgramsDebugByTheLine(string model)
    {
        using DapTestClient client = Launch(
            model,
            """
            10 A=1:B=2
            20 FOR I=1 TO 3:GOSUB 100:NEXT I
            30 PRINT A;B
            40 GOTO 999
            100 A=A+I
            110 RETURN

            """);

        JsonObject capabilities = client.Event("capabilities");
        JsonArray offered = capabilities["capabilities"]?["exceptionBreakpointFilters"] as JsonArray ?? [];
        offered.Select(filter => filter?["filter"]?.GetValue<string>()).Should().Contain(["basicErrors", "basicStop"]);

        client.Request("configurationDone", []);
        Stop(client, "entry");
        (client.Request("threads", [])["threads"]?[1]?["name"]?.GetValue<string>() ?? "").Should().Be("BASIC");
        Frames(client).Should().Equal("10: A=1");
        Step(client, "next");
        Frames(client).Should().Equal("10: B=2");

        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = _program },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 5 })
        });

        client.Request("continue", new() { ["threadId"] = BasicThread });
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("100: A=A+I", "20: GOSUB 100 (GOSUB)");
        Evaluate(client, "A*10+B").Should().Be("12");
        Evaluate(client, "I").Should().Be("1");

        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = _program }, ["breakpoints"] = new JsonArray()
        });

        Step(client, "stepOut");
        Frames(client).Should().Equal("20: NEXT I");

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("continue", new() { ["threadId"] = BasicThread });
        Stop(client, "exception").String("description").Should().StartWith("?UNDEF'D STATEMENT ERROR in 40");
        Evaluate(client, "A").Should().Be("7");
    }

    /// <summary>
    ///  A program written while another waits at INPUT, in the firmware's native-mode keyboard code, leaves AppleSoft at
    ///  its prompt, where the new one runs.
    /// </summary>
    [TestMethod]
    public void AProgramAtInputIsReplaced()
    {
        using DapTestClient client = Launch("rom01", "10 INPUT \"WAITING\";A$\n", stopOnEntry: false);
        client.Request("configurationDone", []);
        Stopwatch elapsed = Stopwatch.StartNew();
        while (!client.Request("retro/text", []).ToJsonString().Contains("WAITING", StringComparison.Ordinal))
        {
            elapsed.Elapsed.Should().BeLessThan(TimeSpan.FromSeconds(60), "the program reaches INPUT");
            Thread.Sleep(50);
        }

        JsonObject written = client.Request("retro/basic/write", new() { ["text"] = "10 GOTO 999\n" });
        written.Bool("success").Should().BeTrue();
        written.Bool("returnedToPrompt").Should().BeTrue();
        client.Request("retro/basic/program", []).String("text").Should().Be("10 GOTO 999\n");
        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        foreach (char key in "RUN\r")
        {
            client.Request("retro/key", new() { ["code"] = (int)key });
        }

        Stop(client, "exception").String("description").Should().StartWith("?UNDEF'D STATEMENT ERROR in 10");
    }

    /// <summary>
    ///  Double low resolution, as the source describes it: with annunciator 3 off, and 80 columns and 80STORE on as PR#3
    ///  leaves them, GR clears and PLOT takes 80 columns, whose even ones are in auxiliary memory with their colors
    ///  rotated, and SCRN( loses the lowest bit of a color there.
    /// </summary>
    [TestMethod]
    public void DoubleLowResolutionHasEightyColumns()
    {
        using DapTestClient client = Launch(
            "rom01",
            """
            10 PR#3:PRINT
            20 POKE 49246,0:GR
            30 COLOR=9:PLOT 78,0:PLOT 79,0
            40 A=SCRN(78,0):B=SCRN(79,0)
            50 COLOR=6:HLIN 0,79 AT 2:VLIN 0,47 AT 79
            60 C=SCRN(41,2):D=SCRN(42,2):E=SCRN(79,47)
            70 PLOT 80,0

            """,
            stopOnEntry: false);

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("configurationDone", []);
        Stop(client, "exception").String("description").Should().StartWith("?ILLEGAL QUANTITY ERROR in 70");
        string[] names = ["A", "B", "C", "D", "E"];
        names.Select(name => Evaluate(client, name)).Should().Equal("8", "9", "6", "6", "6");
        JsonObject even = client.Request("readMemory", new() { ["memoryReference"] = "0xE10427", ["count"] = 1 });
        even.String("data").Should().Be(Convert.ToBase64String([0x0C]), "color 9 in the even column 78 is rotated right");
    }

    /// <summary>
    ///  With a ProDOS 8 disk, a program runs under BASIC.SYSTEM, which starts statements its own way: its commands reach
    ///  the disk, and each step is still one statement.
    /// </summary>
    [TestMethod]
    public void ProgramsRunUnderBasicSystem()
    {
        string disk = Path.ChangeExtension(_program, ".po");
        File.WriteAllBytes(disk, Apple2gsSystemDiskTests.BuildProDos8OrSkip(280));
        try
        {
            using DapTestClient client = Launch(
                "rom01",
                "10 D$=CHR$(4):PRINT D$;\"PREFIX\"\n20 INPUT P$\n30 END\n",
                stopOnEntry: true,
                options => options["diskImage"] = disk);

            client.Request("configurationDone", []);
            Stop(client, "entry");
            Frames(client).Should().Equal("10: D$=CHR$(4)");
            Step(client, "next");
            Frames(client).Should().Equal("10: PRINT D$;\"PREFIX\"");
            Step(client, "next");
            Frames(client).Should().Equal("20: INPUT P$");
            Step(client, "next");
            Frames(client).Should().Equal("30: END");
            Evaluate(client, "P$").Should().Be("\"/WORK/\"");
        }
        finally
        {
            File.Delete(disk);
        }
    }

    /// <summary>
    ///  Step Into on CALL stops in the program it calls, past the firmware the statement runs in the ROM's other banks,
    ///  and on a CALL of the Monitor's goes on to the next statement.
    /// </summary>
    [TestMethod]
    public void StepIntoCallStopsInMachineCode()
    {
        using DapTestClient client = Launch("rom01", CallProgram);
        StepsIntoCall(client);
    }

    /// <summary>
    ///  Step Into on CALL does the same on an Apple II Plus, whose AppleSoft shares the interpreter's tracking.
    /// </summary>
    [TestMethod]
    public void AppleIIPlusStepsIntoCall()
    {
        using DapTestClient client = Launch(
            new JsonObject
            {
                ["machine"] = DebugMachines.Apple2,
                ["model"] = "iiplus",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs")
            },
            CallProgram);

        StepsIntoCall(client);
    }

    /// <summary>
    ///  Retrocore Memory names the firmware's memory in banks <c>$E0</c> and <c>$E1</c>: the byte by the name in the
    ///  ROM's source, and the part of the bank it is in.
    /// </summary>
    /// <param name="rom">The ROM.</param>
    [TestMethod]
    [DataRow("rom01")]
    [DataRow("rom03")]
    public void MemoryNamesTheFirmwaresBytes(string rom)
    {
        using DapTestClient client = Launch(rom, "10 HOME\n");
        (string?, string?, string?) Inspect(int bank, int address)
        {
            JsonObject at = client.Request("retro/memory/inspect", new JsonObject
            {
                ["memoryReference"] = $"0x{bank:X2}0000",
                ["address"] = address
            });

            return (at.String("region"), at.String("detail"), at.String("label"));
        }

        // The 80-column firmware uses BlinkCount. ROM 01's other firmware reaches SettingBorder through the data bank
        // and BellVector by a JSL; that code has no source yet for ROM 03.
        Inspect(0xE1, 0x0145).Should().Be(("Monitor's and tools' variables", null, "BlinkCount"));
        bool complete = rom == "rom01";
        Inspect(0xE1, 0x02DC).Should().Be(("Battery RAM's copy", null, complete ? "SettingBorder" : null));
        Inspect(0xE1, 0x006C).Should().Be(("Firmware vectors", null, complete ? "BellVector" : null));
        Inspect(0xE1, 0x0FD8).Item1.Should().Be("Desktop Bus variables");
        Inspect(0xE0, 0x0480).Should().Be(("Text page 1", "row 1, column 0", null));
        Inspect(0xE1, 0x20A1).Item2.Should().Be("line 1, byte 1");
        Inspect(0xE1, 0x9E22).Item2.Should().Be("palette 1, color 1");
        Inspect(0xE1, 0x1B00).Item1.Should().BeNull();
        client.Request("evaluate", new() { ["expression"] = "BlinkCount", ["context"] = "hover" }).String("result")
            .Should().Contain("E10145");
    }

    private static void StepsIntoCall(DapTestClient client)
    {
        client.Request("configurationDone", []);
        Stop(client, "entry");
        Step(client, "next");
        Step(client, "stepIn");
        Frames(client).Should().Equal("30: CALL 768");
        client.Request("stepIn", new() { ["threadId"] = BasicThread });
        Stop(client, "step").String("description").Should().Be("Machine code at $0300");
    }

    private static string[] Frames(DapTestClient client) =>
    [
        .. (client.Request("stackTrace", new() { ["threadId"] = BasicThread })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Select(frame => frame.String("name") ?? "")
    ];

    private static string? Evaluate(DapTestClient client, string expression)
    {
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = BasicThread });
        int? frame = (trace["stackFrames"] as JsonArray)?.OfType<JsonObject>().First().Int("id");
        JsonObject arguments = new()
        {
            ["expression"] = expression,
            ["frameId"] = frame,
            ["context"] = "watch"
        };

        return client.Request("evaluate", arguments).String("result");
    }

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

    private DapTestClient Launch(
        string model,
        string text,
        bool stopOnEntry = true,
        Action<JsonObject>? change = null)
    {
        _ = Apple2gsRoms.LoadOrSkip(model switch
        {
            "rom00" => Apple2gsRomVersion.Rom00,
            "rom01" => Apple2gsRomVersion.Rom01,
            _ => Apple2gsRomVersion.Rom03
        });

        JsonObject options = new()
        {
            ["machine"] = DebugMachines.Apple2gs,
            ["model"] = model,
            ["romDirectory"] = Apple2gsRoms.Directory,
            ["sdkRoms"] = BasicNames.Inputs
        };

        change?.Invoke(options);
        return Launch(options, text, stopOnEntry);
    }

    private DapTestClient Launch(JsonObject options, string text, bool stopOnEntry = true)
    {
        File.WriteAllText(_program, text);
        options["basic"] = _program;
        options["stopOnEntry"] = stopOnEntry;
        options["speed"] = "max";
        options["sound"] = "off";
        options["controllers"] = false;

        DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", options);
        return client;
    }
}
