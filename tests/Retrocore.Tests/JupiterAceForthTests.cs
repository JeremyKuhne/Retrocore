// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The Jupiter Ace's FORTH in the debugger: the words of the lists that the ROM's interpreter runs, and their calls.
/// </summary>
[TestClass]
public class JupiterAceForthTests
{
    /// <summary>
    ///  Each word of a list that runs from power-up on is at a line of the ROM's source or in a word that was typed,
    ///  and no calls are in progress after a line, also after one that <c>QUIT</c> or an error ended before.
    ///  Each word of the ROM's lists that runs has a name in FORTH or in the source.
    /// </summary>
    /// <param name="pack">The RAM pack in KB. With 48 the return stack starts after the last address.</param>
    [TestMethod]
    [Timeout(300000)]
    [DataRow(0)]
    [DataRow(48)]
    public void EveryWordThatRunsHasAPlace(int pack)
    {
        using JupiterAceDebugTarget target = Launch(pack);
        DebugInfo debug = Modules(target);
        JupiterAceForthProcessor forth = Forth(target);
        target.Processors.Should().Equal(target, forth);
        forth.IsWaiting.Should().BeTrue("nothing has run");

        uint prompt = Prompt(debug);
        HashSet<uint> unknown = [];
        HashSet<string> frames = [];
        HashSet<string> nameless = [];
        HashSet<string> held = [];
        List<int> depths = [];
        int lines = 0;
        int deepest = 0;
        ulong seen = forth.Boundaries;

        Watch(10_000_000);
        lines.Should().Be(1);
        forth.IsWaiting.Should().BeFalse();
        Line(": SQUARE DUP * ;");
        Line(": CUBE DUP SQUARE * ;");
        Line(": SUMS 0 4 1 DO I CUBE + LOOP ;");
        frames.Clear();
        deepest = 0;
        Line("SUMS .");
        JupiterAceDebugTargetTests.Text(target).Should().Contain("36 ");
        frames.Should().Contain(["SUMS", "CUBE", "SQUARE", "Line::NextWord"]);
        deepest.Should().BeGreaterThanOrEqualTo(4);

        Line(": LEAVE-IT ABORT ;");
        Line("LEAVE-IT", ends: false);
        Line("DROP", ends: false);
        Line(": STOP 1 >R SQUARE QUIT ;");
        Line("5 STOP", ends: false);
        Line("VLIST");
        Line("100 5 BEEP ASCII A .");
        Line(": LESS 2.5 1.5 F- F. ;");
        Line("LESS");
        Line("2.5 3.25 F* F.");

        // A word that has its place off the stack while it runs others, and one that leaves its caller too.
        // PUT leaves a number under its place, and TAKE takes it.
        const string Both = "BOTH Line::NextWord MainLoop::NextLine";
        Line(": PUT R> SWAP >R >R ;");
        Line(": TAKE R> R> SWAP >R ;");
        Line(": HELD R> 5 PUT TAKE SQUARE . >R ;");
        Line(": SKIP R> DROP 7 SQUARE . ;");
        Line(": BOTH HELD SKIP 8 SQUARE . ;");
        held.Clear();
        Line("BOTH 9 .");
        held.Should().BeEquivalentTo([$"SQUARE HELD {Both}", $"SQUARE SKIP {Both}"]);
        JupiterAceDebugTargetTests.Text(target).Should().Contain("25 49 9 ");
        JupiterAceDebugTargetTests.Text(target).Should().Contain("8.125");
        depths.Should().AllBeEquivalentTo(0);
        nameless.Should().BeEmpty();
        unknown.Select(address => $"{address:X4}").Should().BeEmpty();

        target.Reset();
        forth.IsWaiting.Should().BeTrue();

        void Line(string text, bool ends = true)
        {
            int before = lines;
            foreach (int code in TypedText.Codes(target, $"{text}\n", out _)) { target.Key(code).Should().BeTrue(); }
            int done = depths.Count;
            while (lines == before) { Watch(100_000); }
            (depths.Count - done).Should().Be(ends ? 1 : 0, "of the end of {0}", text);
        }

        void Watch(int states)
        {
            for (int state = 0; state < states; state++)
            {
                target.StepCycle();
                if (forth.Boundaries == seen) { continue; }
                (forth.Boundaries - seen).Should().Be(1);
                seen = forth.Boundaries;
                uint place = forth.ProgramCounter;
                string? name = debug.Label(forth, place);
                if (name is not null) { frames.Add(name); }
                if (name == "SQUARE")
                {
                    DebugFrame[] words = forth.CallStack.Frames(forth.Frame);
                    held.Add(string.Join(' ', words.Select(frame => debug.Label(forth, frame.ProgramCounter))));
                }

                bool known = place < 0x2000 ? debug.Position(forth, place) is not null : name is not null;
                if (!known) { unknown.Add(place); }
                deepest = Math.Max(deepest, forth.CallStack.Depth());
                if (place < 0x2000)
                {
                    string text = ((IDebugDisassembly)forth).Disassemble(place, 0x100).Text;
                    if (text.StartsWith('$')) { nameless.Add($"{place:X4}: {text}"); }
                }

                // The place of `PrintOk`, which comes after the line; what ends a line early comes back to the prompt.
                if (place == prompt) { lines++; }
                if (place == prompt + 4) { depths.Add(forth.CallStack.Depth()); }
            }
        }
    }

    /// <summary>
    ///  A word's list reads as FORTH in the disassembly, with the numbers, text and jumps that its words have after
    ///  them, and the words before and after it line up.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void ListsDisassembleAsForth()
    {
        using JupiterAceDebugTarget target = Launch();
        DebugInfo debug = Modules(target);
        JupiterAceForthProcessor forth = Forth(target);
        target.Boot(2);
        Type("7 VARIABLE COUNT\n");
        Type(": TEST ( A NOTE) 0 -300 1.5 -0.025 ASCII X ." + "\" HELLO\" COUNT @ IF CLS ELSE CR THEN 3 0 DO LOOP ;\n");

        ushort start = Resolve("TEST");
        string[] lines = Read(start, 40);
        string[] expected =
        [
            "( A NOTE)", "0", "-300", "1.5", "-0.025", "ASCII X", ".\" HELLO\"", "COUNT", "@", "IF", "CLS", "ELSE",
            "CR", "THEN", "3", "0", "DO", "LOOP", ";"
        ];

        lines.Select(line => line.Split(" $")[0]).Take(expected.Length).Should().Equal(expected);
        Read((ushort)(start - 11), 1).Should().Equal(": TEST");
        ushort count = Resolve("count");
        target.Peek(count).Should().Be(7);
        Read(count, 2).Should().Equal("$07 C,", "$00 C,");
        Read((ushort)(count - 12), 1).Should().Equal("VARIABLE COUNT");

        // ELSE goes on after THEN, and IF after ELSE.
        Places(lines[9]).Should().Be(Start(12));
        Places(lines[11]).Should().Be(Start(14));

        // A typed word has its name even where the ROM's source has it for something else.
        Type(": RETURN 1 ;\n");
        Read((ushort)debug.Resolve("RETURN", forth), 2).Should().Equal("1", ";");

        // From within the text of `( A NOTE)` its bytes come first, and then the words.
        Read((ushort)(start + 9), 3).Should().Equal("$45 C,", "0", "-300");

        // A defining word's list comes after a cell with the code of the words it makes, and so do their names.
        Type("DEFINER CONST , DOES> @ ;\n5 CONST FIVE\n");
        start = Resolve("CONST");
        Read(start, 4).Select(line => line.Split(" $")[0]).Should().Equal(",", "DOES>", "@", ";");
        Read((ushort)(Resolve("FIVE") - 11), 1).Should().Equal("CONST FIVE");

        // The ROM's lists, whose words have other code before them that doesn't lead to a name.
        string jump = $"IF ${debug.Resolve("Line::NotWord"):X4}";
        string[] line = ["CheckStack", "FIND", "?DUP", jump, "RunOrCompile"];
        Read((ushort)debug.Resolve("Line::NextWord"), line.Length).Should().Equal(line);
        string[] loop = ["CheckStructure $01", "HERE", "ASCII .", "AllotCell", ";"];
        Read((ushort)(debug.Resolve("While") + 4), loop.Length).Should().Equal(loop);

        ushort Resolve(string name) => (ushort)debug.Resolve(name);

        string[] Read(ushort address, int count)
        {
            List<string> found = [];
            for (int index = 0; index < count && address < 0x4000; index++)
            {
                (int size, string text) = ((IDebugDisassembly)forth).Disassemble(address, 0x100);
                found.Add(text);
                address += (ushort)size;
            }

            return [.. found];
        }

        ushort Start(int line)
        {
            ushort address = start;
            for (int index = 0; index < line; index++)
            {
                address += (ushort)((IDebugDisassembly)forth).Disassemble(address, 0x100).Size;
            }

            return address;
        }

        static ushort Places(string line) => Convert.ToUInt16(line.Split('$')[1], 16);

        void Type(string text) => JupiterAceDebugTargetTests.Type(target, text);
    }

    /// <summary>
    ///  A breakpoint on a line of the ROM's lists and one on a typed word by its name stop on FORTH's thread, with the
    ///  words in progress below them and the data stack's numbers in its registers. Steps go from word to word, over a
    ///  word, into one and out of one.
    /// </summary>
    [TestMethod]
    [Timeout(300000)]
    public void ForthStepsFromWordToWord()
    {
        string path = Path.GetFullPath(Path.Join(JupiterAceSdkModules.RomDirectory, "Interpreter.asm"));
        string[] text = File.ReadAllLines(path);
        int prompt = Array.FindIndex(text, line => line.Contains("NextLine:", StringComparison.Ordinal)) + 2;
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "jupiterace",
            ["roms"] = "sdk",
            ["stopOnEntry"] = false,
            ["speed"] = "max",
            ["sound"] = "off"
        });

        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = prompt })
        });

        client.Request("configurationDone", []);
        Stopped("breakpoint");
        int forth = (client.Request("threads", [])["threads"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Single(thread => thread.String("name") == "FORTH")
            .Int("id") ?? 0;

        Enter(": SQUARE DUP * ;");
        Enter(": CUBE DUP SQUARE * ;");
        client.Request("setFunctionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["name"] = "forth:CUBE" })
        });

        Enter("11 3 CUBE .", "function breakpoint");
        Frames()[..2].Should().Equal("CUBE", "Line::NextWord");
        Evaluate("DEPTH").Should().StartWith("$2 ");
        Evaluate("TOP").Should().StartWith("$3 ");
        Evaluate("SECOND").Should().StartWith("$B ");
        Instructions(3).Should().Equal("DUP", "SQUARE", "*");

        Step("next", "CUBE");
        Evaluate("THIRD").Should().StartWith("$B ");
        Step("stepIn", "SQUARE");
        Frames()[..3].Should().Equal("SQUARE", "CUBE", "Line::NextWord");
        Step("stepOut", "CUBE");
        Evaluate("TOP").Should().StartWith("$9 ");
        Instructions(2).Should().Equal("*", ";");
        Step("next", "CUBE");
        Evaluate("TOP").Should().StartWith("$1B ");
        Step("next", "Line::NextWord");

        // The data stack's bytes are the Z80's to write, so they can be watched.
        client.Request("setFunctionBreakpoints", new() { ["breakpoints"] = new JsonArray() });
        uint top = Convert.ToUInt32(Evaluate("SP").Split(' ')[0][1..], 16) - 2;
        JsonObject set = client.Request("setDataBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject
            {
                ["dataId"] = $"bank:forth:{top:X4}:1",
                ["accessType"] = "write"
            })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue(set.ToJsonString());
        Enter("1 2 3", "data breakpoint");

        void Enter(string text, string stop = "breakpoint")
        {
            foreach (char character in $"{text}\r")
            {
                client.Request("retro/key", new() { ["code"] = (int)character });
            }

            client.Request("continue", new() { ["threadId"] = forth });
            Stopped(stop);
        }

        void Step(string command, string name)
        {
            client.Request(command, new()
            {
                ["threadId"] = forth,
                ["granularity"] = "instruction"
            });

            Stopped("step");
            Frames()[0].Should().Be(name);
        }

        void Stopped(string reason)
        {
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be(reason, stop.ToJsonString());
        }

        JsonObject[] Stack() =>
        [
            .. (client.Request("stackTrace", new() { ["threadId"] = forth })["stackFrames"] as JsonArray ?? [])
                .OfType<JsonObject>()
        ];

        string[] Frames() => [.. Stack().Select(frame => frame.String("name") ?? "")];

        string Evaluate(string expression) => client.Request("evaluate", new()
        {
            ["expression"] = expression,
            ["frameId"] = Stack()[0].Int("id")
        }).String("result") ?? "";

        IEnumerable<string?> Instructions(int count) => (client.Request("disassemble", new()
        {
            ["memoryReference"] = Stack()[0].String("instructionPointerReference"),
            ["instructionCount"] = count
        })["instructions"] as JsonArray ?? []).Select(instruction => instruction?["instruction"]?.GetValue<string>());
    }

    /// <summary>
    ///  With another ROM than the source's there is no FORTH thread. With it, the thread's place moves only between two
    ///  words.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void ItsPlaceMovesBetweenWords()
    {
        using JupiterAceDebugTarget other = JupiterAceDebugTargetTests.LaunchWith([]);
        Modules(other);
        other.Forth.Should().BeNull();
        other.Processors.Should().Equal(other);
        other.Banks.Should().BeEmpty();

        using JupiterAceDebugTarget target = Launch();
        DebugInfo debug = Modules(target);
        JupiterAceForthProcessor forth = Forth(target);
        target.Boot(2);

        // The ROM waits for a line until one is typed.
        target.Key('\n').Should().BeTrue();
        while (!forth.StepCycle()) { }
        forth.IsInstructionBoundary.Should().BeTrue();
        uint prompt = Prompt(debug);
        forth.ProgramCounter = prompt;
        forth.ProgramCounter.Should().Be(prompt);
        target.Machine.Processor.Registers.HL.Should().Be((ushort)prompt);
        forth.StepCycle();
        forth.InInstruction.Should().BeTrue();
        forth.Invoking(of => of.ProgramCounter = prompt).Should().Throw<InvalidOperationException>();
    }

    private static JupiterAceDebugTarget Launch(int pack = 0) =>
        new(new(JupiterAceMameTraces.LoadRomsOrBuild(), pack));

    private static DebugInfo Modules(JupiterAceDebugTarget target)
    {
        DebugInfo debug = new();
        target.AddSdkModules(debug, Path.Join(AppContext.BaseDirectory, "Inputs", "JupiterAce"));
        return debug;
    }

    private static JupiterAceForthProcessor Forth(JupiterAceDebugTarget target) =>
        target.Forth ?? throw new AssertFailedException("The ROM is the SDK's.");

    private static uint Prompt(DebugInfo debug) => (uint)debug.Resolve("MainLoop::NextLine");
}
