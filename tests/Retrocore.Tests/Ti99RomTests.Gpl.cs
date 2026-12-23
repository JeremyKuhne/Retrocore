// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Tests;

// GPL's thread: the instructions the console ROM's interpreter fetches from the GROMs, and their calls.
public partial class Ti99RomTests
{
    /// <summary>
    ///  The GPL thread's memory has the whole 8 KB of an emulated GROM, and 6 KB of a TMC0430.
    /// </summary>
    [TestMethod]
    public void GplsMemoryHasAnEmulatedGromsWholeSpace()
    {
        string package = Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.rpk");
        byte[] grom = new byte[0x2000];
        grom[^1] = 0x5A;
        File.WriteAllBytes(package, Ti99CartridgePackageTests.Package(
            Ti99CartridgePackageTests.Layout("gromemu", ("g", "g.bin", "grom_socket")),
            ("g.bin", grom)));

        try
        {
            using Ti99DebugTarget target = Launch(new() { ["cartridge"] = package });
            target.AddSdkModules(new DebugInfo(), Path.Join(AppContext.BaseDirectory, "Inputs", "Ti99"));
            GplDebugProcessor gpl = target.Gpl ?? throw new AssertFailedException("The console's ROM is the SDK's.");
            gpl.Peek(0x7FFF).Should().Be(0x5A);
            gpl.KindAt(0x7FFF).Should().Be("rom");
            gpl.KindAt(0x5FFF).Should().Be("none", "a TMC0430 holds 6 KB");
            gpl.Bank.Regions.Select(region => region.Length).Should().Equal(0x1800, 0x1800, 0x1800, 0x2000);
        }
        finally
        {
            File.Delete(package);
        }
    }

    /// <summary>
    ///  Each instruction the interpreter fetches, from power-up through TI BASIC running a line, is one of the GROMs'
    ///  sources', and TI BASIC comes back to its prompt with the calls it had there before.
    /// </summary>
    [TestMethod]
    [Timeout(300000)]
    public void GplRunsTheGromsSources()
    {
        Ti99DebugTarget target = Launch([]);
        DebugInfo debug = new();
        target.AddSdkModules(debug, Path.Join(AppContext.BaseDirectory, "Inputs", "Ti99"));
        GplDebugProcessor gpl = target.Gpl ?? throw new AssertFailedException("The console's ROM is the SDK's.");
        target.Processors.Should().Equal(target, gpl);

        HashSet<uint> unknown = [];
        HashSet<string> sources = [];
        int deepest = 0;
        HashSet<byte> callers = [];
        ulong seen = gpl.Boundaries;
        bool Runs(Func<bool> until)
        {
            if (gpl.Boundaries == seen) { return false; }
            (gpl.Boundaries - seen).Should().Be(1);
            seen = gpl.Boundaries;
            gpl.IsInstructionBoundary.Should().BeTrue();
            DebugPosition? position = debug.Position(gpl, gpl.ProgramCounter);
            if (position is null) { unknown.Add(gpl.ProgramCounter); }
            else { sources.Add(Path.GetFileName(position.Chain[^1].Path)); }
            deepest = Math.Max(deepest, gpl.CallStack.Depth());
            callers.UnionWith(gpl.CallStack.Frames(gpl.Frame)[1..].Select(frame => gpl.Peek(frame.ProgramCounter)));
            return until();
        }

        ulong typed = target.Machine.Console.Processor.Clocks + (4 * Second);
        Until(target, () => Runs(() => target.Machine.Console.Processor.Clocks > typed));
        target.Machine.Console.Typing.Type(' ');
        typed += 2 * Second;
        Until(target, () => Runs(() => target.Machine.Console.Processor.Clocks > typed));
        target.Machine.Console.Typing.Type('1');
        Until(target, () => Runs(() => target.BasicRom is { } rom && gpl.ProgramCounter == rom.Prompt));
        int depth = gpl.CallStack.Depth();

        Press(target.Machine, "PRINT SIN(1)+LEN(STR$(2))\r");
        deepest = 0;
        Until(target, () => Runs(() => target.BasicRom is { } rom && gpl.ProgramCounter == rom.Prompt));
        gpl.CallStack.Depth().Should().Be(depth);
        deepest.Should().BeGreaterThan(depth + 1);
        Screen(target.Machine).Should().Contain("1.841470985");
        callers.Should().BeEquivalentTo([(byte)0x06, (byte)0x0E], "CALL and PARSE make calls");
        unknown.Select(address => $"{address:X4}").Should().BeEmpty();
        sources.Should().BeEquivalentTo(Ti99SdkModules.MonitorSource, Ti99SdkModules.BasicSource);

        // Its PC is the interpreter's place, so it moves between two instructions only.
        uint prompt = gpl.ProgramCounter;
        gpl.ProgramCounter = 0x0020;
        gpl.StepCycle();
        gpl.IsInstructionBoundary.Should().BeFalse();
        gpl.ProgramCounter.Should().Be(0x0020);
        gpl.Invoking(of => of.ProgramCounter = prompt).Should().Throw<InvalidOperationException>();
        while (!gpl.StepCycle()) { }
        debug.Position(gpl, gpl.ProgramCounter)?.Chain[^1].Path.Should().EndWith(Ti99SdkModules.MonitorSource);
        target.Reset();
        gpl.CallStack.Depth().Should().Be(0);
        gpl.IsInstructionBoundary.Should().BeFalse();
    }

    /// <summary>
    ///  A breakpoint in a GROM's source stops on the GPL thread at its line, with the caller below it; steps go by
    ///  GPL's lines, over a call and out of one; and the GROMs' memory and disassembly are the thread's.
    /// </summary>
    [TestMethod]
    [Timeout(300000)]
    public void GplStepsThroughItsSource()
    {
        string path = Path.GetFullPath(Path.Join(Ti99SdkModules.RomDirectory, Ti99SdkModules.MonitorSource));
        string[] text = File.ReadAllLines(path);
        int tone = Line("DST AcceptTone,@ToneAddress");
        int call = Line("CALL PlayAcceptTone");
        int cartridge = Line("CALL RunCartridge");

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "ti99-4a",
            ["roms"] = "sdk",
            ["stopOnEntry"] = false,
            ["speed"] = "max",
            ["sound"] = "off"
        });

        Break(tone, cartridge);
        client.Request("configurationDone", []);
        JsonObject stop = client.Event("stopped");
        stop.String("reason").Should().Be("breakpoint", stop.ToJsonString());
        int gpl = (client.Request("threads", [])["threads"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Single(thread => thread.String("name") == "GPL")
            .Int("id") ?? 0;

        stop.Int("threadId").Should().Be(gpl);
        Lines().Should().Equal(tone, call);

        string reference = Frames()[0].String("instructionPointerReference") ?? "";
        reference.Should().StartWith("grom:");
        JsonArray instructions = client.Request("disassemble", new()
        {
            ["memoryReference"] = reference,
            ["instructionCount"] = 3
        })["instructions"] as JsonArray ?? [];

        instructions.Select(instruction => instruction?["instruction"]?.GetValue<string>().Split(' ')[0])
            .Should().Equal("DST", "IO", "RTN");

        Step("next").Should().StartWith([Line("IO @ToneAddress,SOUND_FROM_GROM"), call]);
        Step("stepOut").Should().Equal(call + 3);
        Break(cartridge);
        client.Request("continue", new() { ["threadId"] = gpl });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        Lines().Should().Equal(cartridge);
        Step("next").Should().Equal(cartridge + 3);

        int Line(string statement) =>
            Array.FindIndex(text, line => line.Trim().StartsWith(statement, StringComparison.Ordinal)) + 1;

        void Break(params int[] lines)
        {
            JsonObject set = client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = path },
                ["breakpoints"] = new JsonArray([.. lines.Select(line => new JsonObject { ["line"] = line })])
            });

            (set["breakpoints"] as JsonArray ?? [])
                .Select(breakpoint => breakpoint?["verified"]?.GetValue<bool>())
                .Should().AllBeEquivalentTo(expectation: true);
        }

        JsonObject[] Frames() =>
        [
            .. (client.Request("stackTrace", new() { ["threadId"] = gpl })["stackFrames"] as JsonArray ?? [])
                .OfType<JsonObject>()
        ];

        IEnumerable<int?> Lines() => Frames().Select(frame => frame.Int("line"));

        IEnumerable<int?> Step(string command)
        {
            client.Request(command, new() { ["threadId"] = gpl });
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("step", stopped.ToJsonString());
            stopped.Int("threadId").Should().Be(gpl);
            return Lines();
        }
    }
}
