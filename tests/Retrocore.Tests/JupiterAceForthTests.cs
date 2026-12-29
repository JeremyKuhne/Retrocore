// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.JupiterAce;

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
    ///  A launch's <c>forth</c> file stops at its lines on FORTH's thread, and steps go from line to line and into the
    ///  words that they run.
    /// </summary>
    [TestMethod]
    [Timeout(300000)]
    public void AFilesLinesBreakAndStep()
    {
        string path = Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.fth");
        File.WriteAllLines(path,
        [
            ": SQUARE",
            "  DUP * ;",
            ": SUMS",
            "  0 4 1 DO",
            "    I SQUARE",
            "    +",
            "  LOOP ;",
            "SUMS ."
        ]);

        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "jupiterace",
                ["roms"] = "sdk",
                ["forth"] = path,
                ["stopOnEntry"] = false,
                ["speed"] = "max",
                ["sound"] = "off"
            });

            JsonObject set = client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = path },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 5 }, new JsonObject { ["line"] = 3 })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue(set.ToJsonString());
            client.Request("configurationDone", []);
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("breakpoint", stop.ToJsonString());
            int forth = stop.Int("threadId") ?? 0;
            Frames()[0].Should().Be(("SUMS", 4), "SUMS starts on the line after its name");
            client.Request("continue", new() { ["threadId"] = forth });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            Frames()[..1].Should().Equal(("SUMS", 5));

            Step("next").Should().Be(("SUMS", 6));
            Step("next").Should().Be(("SUMS", 7));
            Step("next").Should().Be(("SUMS", 5), "the loop goes round");
            Step("stepIn").Should().Be(("SQUARE", 2));
            Frames()[..2].Should().Equal(("SQUARE", 2), ("SUMS", 5));
            Step("stepOut").Should().Be(("SUMS", 6));

            (string?, int?) Step(string command)
            {
                client.Request(command, new() { ["threadId"] = forth });
                JsonObject stopped = client.Event("stopped");
                stopped.String("reason").Should().BeOneOf("step", "breakpoint");
                return Frames()[0];
            }

            (string?, int?)[] Frames() =>
            [
                .. (client.Request("stackTrace", new() { ["threadId"] = forth })["stackFrames"] as JsonArray ?? [])
                    .OfType<JsonObject>()
                    .Select(frame => (frame.String("name"), frame.Int("line")))
            ];
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  A launch's <c>forth</c> is for the Jupiter Ace, and its only program.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="other">Another option, or null.</param>
    /// <param name="message">What the launch says.</param>
    [TestMethod]
    [DataRow("zx81", null, "forth is a source file for the jupiterace.")]
    [DataRow("jupiterace", "program", "forth is the launch's program, so it can't give program too.")]
    public void ALaunchTakesOneProgram(string machine, string? other, string message)
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject args = new() { ["machine"] = machine, ["roms"] = "sdk", ["forth"] = "a.fth" };
        if (other is not null) { args[other] = "b"; }
        client.Invoking(of => of.Request("launch", args)).Should().Throw<Exception>().Which.Message.Should().Contain(message);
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

    /// <summary>
    ///  A source file's lines are compiled by the ROM, each with its part of the words' lists, and what comes after the
    ///  last definition is typed. Lines that aren't part of a list have no place.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void AFileCompilesLineByLine()
    {
        string[] lines =
        [
            "\\ Squares, and a table.",
            "10 CONSTANT TEN   \\ how many",
            "0 VARIABLE SUM",
            "",
            ": SQUARE ( n -- n*n )",
            "\tDUP * ;",
            ": ADD SUM @ + SUM ! ; : SHOW",
            "  TEN 0 DO",
            "    I SQUARE DUP .",
            "    DUP IF ADD ELSE DROP THEN",
            "  LOOP ;",
            "0 SUM !",
            "SHOW"
        ];

        using JupiterAceDebugTarget target = Launch();
        JupiterAceForthModule module = Compile(target, lines);
        DebugInfo debug = new();
        debug.Add(module);
        target.AddSdkModules(debug, Inputs);
        JupiterAceForthProcessor forth = Forth(target);

        module.Ranges.Select(range => range.Line).Should().Equal(5, 6, 7, 8, 9, 10, 11);
        string path = module.Position(forth, module.Ranges[0].Start)?.Chain[0].Path ?? "";
        At(5).Should().Equal((uint)debug.Resolve("SQUARE"));
        At(7).Should().Equal((uint)debug.Resolve("ADD"), (uint)debug.Resolve("SHOW"));
        At(8).Should().Equal((uint)debug.Resolve("SHOW"));
        ((IDebugDisassembly)forth).Disassemble(At(8)[0], 0x100).Text.Should().Be("TEN");
        ((IDebugDisassembly)forth).Disassemble(At(10)[0], 0x100).Text.Should().Be("DUP");
        At(3).Should().BeEmpty("a variable has no list");
        (debug.Position(forth, At(9)[0] + 2)?.Chain[^1].Line).Should().Be(9);

        // The rest runs once the machine does.
        target.Boot(8);
        JupiterAceDebugTargetTests.Text(target).Should().Contain("0 1 4 9 16 25 36 49 64 81");
        JupiterAceDebugTargetTests.Type(target, "SUM @ .\n");
        JupiterAceDebugTargetTests.Text(target).Should().Contain("285");

        // A word that goes takes its lines along.
        JupiterAceDebugTargetTests.Type(target, "FORGET ADD\n");
        debug.Position(forth, At(7)[0]).Should().BeNull("it is after the dictionary");
        JupiterAceDebugTargetTests.Type(target, ": OTHER 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 ;\n");
        debug.Position(forth, At(7)[0]).Should().BeNull("another word is there");
        debug.Position(forth, At(6)[0]).Should().NotBeNull();

        uint[] At(int line) => [.. module.Entries(path, line)];
    }

    /// <summary>
    ///  The guide's source file compiles and runs.
    /// </summary>
    [TestMethod]
    public void TheGuidesFileRuns()
    {
        DirectoryInfo? root = new(AppContext.BaseDirectory);
        while (root is not null && !File.Exists(Path.Join(root.FullName, "Retrocore.slnx"))) { root = root.Parent; }
        string guide = File.ReadAllText(Path.Join(root?.FullName, "docs", "JupiterAce.md"));
        string source = guide.Split("```forth")[1].Split("```")[0].Trim();

        using JupiterAceDebugTarget target = Launch();
        Compile(target, source.Split('\n'));
        target.Boot(8);
        JupiterAceDebugTargetTests.Type(target, "SHOWN @ .\n");
        JupiterAceDebugTargetTests.Text(target).Should().Contain("1 4 9 16 25 36 49 64\n81 100  OK").And.Contain("10  OK");
    }

    /// <summary>
    ///  A file with an error says which line has it and what is wrong.
    /// </summary>
    /// <param name="text">The file.</param>
    /// <param name="message">The end of the message.</param>
    [TestMethod]
    [DataRow(": A 1 ;\n: B 1 FROB ;", "(2): error: FORTH doesn't know FROB.")]
    [DataRow("IF : A 1 ;", "(1): error: ERROR 4, a word that only compiles, outside a definition.")]
    [DataRow(": A 1 IF ;", "(1): error: ERROR 5, words that belong together, such as IF and THEN, don't match.")]
    [DataRow(": A 1\n2 3", "(1): error: the last definition has no ;.")]
    [DataRow(": A \u00E9 ;", "(1): error: the Jupiter Ace has no \u00E9.")]
    [DataRow(": A 1 ;\nA \u00E9", "(2): error: the Jupiter Ace has no \u00E9.")]
    [DataRow(": A .\" HELLO ;", "(1): error: there is no \" on the line.")]
    [DataRow(": A ( ) DUP ;", "(1): error: there is no ) on the line.")]
    [DataRow(": A QUERY ;\nA\n: B 1 ;", "(2): error: the line asks for input. What starts the program goes after the last definition.")]
    [DataRow(": A 1 ; (", "(1): error: there is no ) on the line.")]
    [DataRow(": A \u00A31 ;", "(1): error: FORTH doesn't know \u00A31.")]
    [DataRow(": A BEGIN 0 UNTIL ;\nA\n: B 1 ;", "(2): error: the line doesn't end. What starts the program goes after the last definition.")]
    [Timeout(120000)]
    public void AFilesErrorsHaveTheirLine(string text, string message)
    {
        using JupiterAceDebugTarget target = Launch();
        target.Invoking(of => Compile(of, text.Split('\n'))).Should().Throw<InvalidDataException>()
            .Which.Message.Should().EndWith(message);
    }

    /// <summary>
    ///  A word that goes or moves while the file compiles takes its lines along, and what comes in its place has only
    ///  its own.
    /// </summary>
    /// <param name="text">The file.</param>
    /// <param name="lines">The lines that have parts of words, by address.</param>
    [TestMethod]
    [DataRow(": A 1 2 3 ;\nFORGET A\n: B 4 5 6 7 8 ;", new[] { 3 })]
    [DataRow(": A 1 ;\n: B 1 2 3 4 5 ;\n: A 1 2 3 ; REDEFINE A", new int[0])]
    [DataRow(": R REDEFINE ;\n: A 1 ;\n: B 1 2 3 ;\n: A 1 2 3 ;\nR A\n: C 1 ;", new[] { 6 })]
    [Timeout(120000)]
    public void WordsThatGoTakeTheirLines(string text, int[] lines)
    {
        using JupiterAceDebugTarget target = Launch();
        JupiterAceForthModule module = Compile(target, text.Split('\n'));
        module.Ranges.Select(range => range.Line).Should().Equal(lines);
        DebugInfo debug = Modules(target);
        if (lines is [3]) { ((uint)module.Ranges[0].Start).Should().Be((uint)debug.Resolve("B")); }
    }

    /// <summary>
    ///  Text and comments end at their delimiter, and what FORTH reads as a character or text starts nothing.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void AFilesTextEndsAtItsDelimiter()
    {
        string[] lines =
        [
            ": HI",
            "  .\" HELLO\";",
            ": P ( a comment )ASCII ( EMIT",
            "  ASCII ; EMIT .\" A \\ B\"; \\ : X",
            "HI ASCII , EMIT P"
        ];

        using JupiterAceDebugTarget target = Launch();
        JupiterAceForthModule module = Compile(target, lines);
        module.Ranges.Select(range => range.Line).Should().Equal(2, 3, 4);
        target.Boot(4);
        JupiterAceDebugTargetTests.Text(target).Should().Contain("HI HELLO").And.Contain("EMIT ,P (;A \\ B");
    }

    /// <summary>
    ///  A line with <c>DOES&gt;</c> has an entry where the made words start, beside the one that ends the making.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void WhatMadeWordsDoHasAnEntry()
    {
        using JupiterAceDebugTarget target = Launch();
        JupiterAceForthModule module = Compile(target, ["DEFINER TWICE ,", "  DOES> @ 2 * ;", "21 TWICE X"]);
        Modules(target);
        string path = module.Position(Forth(target), module.Ranges[0].Start)?.Chain[0].Path ?? "";
        uint[] entries = [.. module.Entries(path, 2)];
        entries.Should().HaveCount(2);
        ((IDebugDisassembly)Forth(target)).Disassemble(entries[1], 0x100).Text.Should().Be("@");

        // The code field of the word that it made leads to a CALL just before that list.
        uint made = (uint)(entries[1] - 3);
        target.Peek(made).Should().Be(0xCD);
        JupiterAceDebugTargetTests.Type(target, "FIND X @ U.\n");
        JupiterAceDebugTargetTests.Text(target).Should().Contain($"FIND X @ U. {made}  OK");
    }

    /// <summary>
    ///  The lines that start the program wait for each other, however long one takes.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void StartLinesWaitForEachOther()
    {
        using JupiterAceDebugTarget target = Launch();
        Compile(target, [": SLOW 150 0 DO 1000 0 DO LOOP LOOP ;", "SLOW", "3 4 + ."]);
        target.Boot(6);
        JupiterAceDebugTargetTests.Text(target).Should().NotContain("+", "the first line still runs").And.NotContain("OK");
        target.Boot(30);
        JupiterAceDebugTargetTests.Text(target).Should().Contain("3 4 + . 7  OK");
    }

    /// <summary>
    ///  A start line isn't typed into a word's <c>QUERY</c>, a line that FORTH doesn't understand, or one that is being
    ///  typed.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void StartLinesAreTypedOnEmptyLines()
    {
        using JupiterAceDebugTarget target = Launch();
        Compile(target, [": ASK QUERY 32 WORD DROP ;", "ASK", "FROB", "3 4 + ."]);
        target.Boot(4);
        JupiterAceDebugTargetTests.Text(target).Should().NotContain("FROB", "ASK waits for the user");
        JupiterAceDebugTargetTests.Type(target, "me\n");
        target.Boot(4);
        JupiterAceDebugTargetTests.Text(target).Should().Contain("FROB").And.NotContain("+", "FROB has to be corrected");
        target.Machine.Bus.Typing.Type(JupiterAceTyping.DeleteLine);
        JupiterAceDebugTargetTests.Type(target, "5 .\n");
        target.Boot(4);
        JupiterAceDebugTargetTests.Text(target).Should().Contain("5 . 5  OK\n3 4 + . 7  OK");
    }

    /// <summary>
    ///  A start line waits for what is typed on FORTH's line, of one row or two, until the line is empty.
    /// </summary>
    /// <param name="typed">What is typed.</param>
    [TestMethod]
    [DataRow("5 .")]
    [DataRow("1 DROP 2 DROP 3 DROP 4 DROP 5 DROP 5 .")]
    [Timeout(120000)]
    public void StartLinesWaitForWhatIsTyped(string typed)
    {
        using JupiterAceDebugTarget target = Launch();
        Compile(target, [": A 1 ;", "3 4 + ."]);
        JupiterAceDebugTargetTests.Type(target, typed);
        target.Boot(2);
        JupiterAceDebugTargetTests.Text(target).Should().Contain("5 .").And.NotContain("+");
        target.Machine.Bus.Typing.Type(JupiterAceTyping.DeleteLine);
        target.Boot(4);
        JupiterAceDebugTargetTests.Text(target).Should().Contain("3 4 + . 7  OK").And.NotContain("5");
    }

    /// <summary>
    ///  Data that goes in the dictionary after a word isn't part of its list.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void DataAfterAWordHasNoLine()
    {
        using JupiterAceDebugTarget target = Launch();
        JupiterAceForthModule module = Compile(target, [": A 1 ; HERE 10 ALLOT", "2 , 3 ,", ": B 4 ;"]);
        module.Ranges.Select(range => (range.Line, range.Bytes.Length)).Should().Equal((1, 6), (3, 6));
    }

    /// <summary>
    ///  A line may take as many rows as the ROM takes, and no more.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void ALineCanBeAsLongAsTheScreenTakes()
    {
        using JupiterAceDebugTarget target = Launch();
        string most = $": A {string.Concat(Enumerable.Repeat("1 DROP ", 94))};";
        most = most.Replace("A 1", $"A {new string('0', (22 * 32) - 2 - most.Length)}1", StringComparison.Ordinal);
        Compile(target, [most]).Ranges.Single().Bytes.Length.Should().Be((94 * 6) + 2);
        target.Invoking(of => Compile(of, [most.Replace("A ", "AB ", StringComparison.Ordinal)])).Should()
            .Throw<InvalidDataException>().Which.Message.Should().Contain("more than the 702");
    }

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "JupiterAce");

    private static JupiterAceForthModule Compile(JupiterAceDebugTarget target, string[] lines)
    {
        string path = Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.fth");
        File.WriteAllLines(path, lines);
        try
        {
            return target.Compile(path, Inputs, () => { });
        }
        finally
        {
            File.Delete(path);
        }
    }

    private static JupiterAceDebugTarget Launch(int pack = 0) =>
        new(new(JupiterAceMameTraces.LoadRomsOrBuild(), pack));

    private static DebugInfo Modules(JupiterAceDebugTarget target)
    {
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        return debug;
    }

    private static JupiterAceForthProcessor Forth(JupiterAceDebugTarget target) =>
        target.Forth ?? throw new AssertFailedException("The ROM is the SDK's.");

    private static uint Prompt(DebugInfo debug) => (uint)debug.Resolve("MainLoop::NextLine");
}
