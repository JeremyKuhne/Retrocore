// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Adam's BASIC thread on SmartBASIC, loaded from its Data Pack: statements start at EXECUTE_STATEMENT with their
///  line from HL', errors are seen where ONERR could take them, and STOP, END, GOSUB and the prompt are SmartBASIC's.
///  Each needs the SmartBASIC pack (<c>RETROCORE_COLECO_MEDIA</c>) and the Adam's ROMs.
/// </summary>
[TestClass]
public sealed class AdamBasicThreadTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco");

    /// <summary>
    ///  Each statement of a running program starts with its line and the address of its length byte, which the line
    ///  index and the statements' offsets give; a typed statement is direct.
    /// </summary>
    [TestMethod]
    public void StatementsStartWithTheirLines()
    {
        (AdamMachine machine, AdamDebugTarget target) = Boot();
        target.Basic.Should().BeSameAs(SmartBasicDialect.Instance);
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("SmartBASIC has its hooks");
        target.InRom(rom.Gone).Should().BeTrue();

        Type(machine, "10 A=1:B=2\r20 PRINT A+B\r");
        Press(machine, "RUN\r");
        List<(int Line, int Address, bool Direct)> starts = [];
        Until(machine, () =>
        {
            if (target.BasicStatementStart(machine.Processor.Registers.PC) is { } start)
            {
                starts.Add((start.Line, start.Address, target.BasicInDirectMode));
            }

            return starts.Count == 4;
        });

        // RUN itself, typed, then the program's three.
        starts[0].Direct.Should().BeTrue("RUN is typed");
        starts.Skip(1).Select(start => start.Line).Should().Equal(10, 10, 20);
        starts.Skip(1).Should().OnlyContain(start => !start.Direct);
        DelegateBasicMemory memory = Memory(machine);
        IReadOnlyDictionary<int, int> lines = SmartBasicDialect.Instance.LineAddresses(memory)
            ?? throw new AssertFailedException("SmartBASIC's lines are placed by its index");

        starts[1].Address.Should().Be(lines[10]);
        BasicProgram program = BasicProgram.Read(SmartBasicDialect.Instance, memory);
        List<int> offsets = SmartBasicDialect.StatementOffsets(program.Lines[0].Tokens.Span);
        starts[2].Address.Should().Be(lines[10] + offsets[1], "B=2 is the line's second statement");
        starts[3].Address.Should().Be(lines[20]);

        // After the program ends, SmartBASIC's running bit stays set, but it is at its prompt.
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        target.BasicInDirectMode.Should().BeTrue();
    }

    /// <summary>
    ///  An error is seen where ONERR could take it, with the code a program sees, SmartBASIC's message and its line;
    ///  ONERR takes it once set. STOP is not an error there: it stops at its own statement.
    /// </summary>
    [TestMethod]
    public void ErrorsAreSeenWhereOnErrCouldTakeThem()
    {
        (AdamMachine machine, AdamDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("SmartBASIC has its hooks");
        Type(machine, "10 A=1/0\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Error);
        target.BasicError().Should().Be((133, "?Divide by Zero Error", false));
        target.BasicCurrentLine.Should().Be(10);
        target.BasicInDirectMode.Should().BeFalse();

        Type(machine, "5 ONERR GOTO 100\r100 STOP\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Error);
        target.BasicError().Should().Be((133, "?Divide by Zero Error", true));

        (ushort stop, string kind) = rom.Stops.Single(pair => pair.Value == "STOP");
        kind.Should().Be("STOP");
        Until(machine, () => machine.Processor.Registers.PC == stop || machine.Processor.Registers.PC == rom.Error);
        machine.Processor.Registers.PC.Should().Be(stop, "STOP reports Break past where ONERR is looked at");
        target.BasicCurrentLine.Should().Be(100);
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        Window(machine).Should().Contain("?Break In 100");
    }

    /// <summary>
    ///  A program's CONT reports Can't Continue past where ONERR is looked at; the stop there sees it, on its line.
    /// </summary>
    [TestMethod]
    public void ContinueInAProgramCantContinue()
    {
        (AdamMachine machine, AdamDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("SmartBASIC has its hooks");
        // CANT_CONTINUE_ALTERNATE is the first of the two errors' stops, REPORT_DOS_ERROR the last.
        ushort cantContinue = rom.Stops.Where(pair => pair.Value == BasicRom.UnhookedError).Min(pair => pair.Key);
        Type(machine, "10 ONERR GOTO 30\r20 CONT\r30 END\r");
        Press(machine, "RUN\r");
        Until(
            machine,
            () => machine.Processor.Registers.PC == cantContinue || machine.Processor.Registers.PC == rom.Error);

        machine.Processor.Registers.PC.Should().Be(cantContinue);
        target.BasicError().Should().Be((210, "?Can't Continue", false));
        target.BasicCurrentLine.Should().Be(20);
        target.BasicInDirectMode.Should().BeFalse();
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        Window(machine).Should().Contain("?Can't Continue");
    }

    /// <summary>
    ///  A file error is seen where SmartBASIC reports the DOS errors, which never reach REPORT_ERROR, with its code,
    ///  its message as printed and its line; ONERR takes it once set.
    /// </summary>
    [TestMethod]
    public void FileErrorsAreSeenWhereOnErrCouldTakeThem()
    {
        (AdamMachine machine, AdamDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("SmartBASIC has its hooks");
        ushort dosError = rom.Stops.Where(pair => pair.Value == BasicRom.UnhookedError).Max(pair => pair.Key);
        Type(machine, "10 D$=CHR$(4)\r20 PRINT D$;\"LOAD ZZZZ\"\r30 END\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == dosError, seconds: 60);
        target.BasicError().Should().Be((7, "File Not Found", false));
        target.BasicCurrentLine.Should().Be(20);
        target.BasicInDirectMode.Should().BeFalse();
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt, seconds: 60);
        Window(machine).Should().Contain("File Not Found");

        Type(machine, "5 ONERR GOTO 30\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == dosError, seconds: 60);
        target.BasicError().Should().Be((7, "File Not Found", true));
    }

    /// <summary>
    ///  A GOSUB typed at the prompt runs its subroutine as a program's, and returns to the typed line, which is still
    ///  direct though SmartBASIC's running bit is set; its frame returns to line $FFFF.
    /// </summary>
    [TestMethod]
    public void TypedGosubReturnsToTheTypedLine()
    {
        (AdamMachine machine, AdamDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("SmartBASIC has its hooks");
        // A RUN first sets the index's end, which a typed line's GOSUB looks for its line below.
        Type(machine, "10 END\r100 A=1:RETURN\rRUN\r");
        Press(machine, "GOSUB 100:PRINT 6*7\r");
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (100, _));
        target.BasicInDirectMode.Should().BeFalse();
        (target.BasicGosubs ?? []).Select(gosub => gosub.Line).Should().Equal(0xFFFF);

        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (0xFFFF, _));
        target.BasicInDirectMode.Should().BeTrue("PRINT is the typed line's");
        target.BasicGosubs.Should().BeEmpty();
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        Window(machine).Should().Contain("42");
    }

    /// <summary>
    ///  END stops at its statement; running off the last line reaches END_OF_PROGRAM with the sets swapped, where the
    ///  line is still the last one run.
    /// </summary>
    [TestMethod]
    public void TheProgramEndsAtItsLastLine()
    {
        (AdamMachine machine, AdamDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("SmartBASIC has its hooks");
        ushort end = rom.Stops.Single(pair => pair.Value == "PRGEND").Key;
        Type(machine, "10 A=1\r20 B=2\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == end);
        target.BasicCurrentLine.Should().Be(20);
        target.BasicInDirectMode.Should().BeFalse();

        ushort endStatement = rom.Stops.Single(pair => pair.Value == "END").Key;
        Type(machine, "15 END\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == endStatement);
        target.BasicCurrentLine.Should().Be(15);
    }

    /// <summary>
    ///  GOSUB's frames are found from IX, most recent first, with the line each was made in.
    /// </summary>
    [TestMethod]
    public void GosubsAreFoundFromIx()
    {
        (AdamMachine machine, AdamDebugTarget target) = Boot();
        Type(machine, "10 GOSUB 100\r20 END\r100 GOSUB 200:RETURN\r200 A=1:RETURN\r");
        Press(machine, "RUN\r");
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (200, _));
        IReadOnlyList<(int Line, int TextPointer)> gosubs =
            target.BasicGosubs ?? throw new AssertFailedException("frames");

        gosubs.Select(gosub => gosub.Line).Should().Equal(100, 10);

        // Each frame's place is before the statement it returns to (the old value was that statement's start).
        (int Line, int Address)? returned = null;
        Until(machine, () => (returned = target.BasicStatementStart(machine.Processor.Registers.PC)) is (100, _));
        (gosubs[0].TextPointer + 1).Should().BeLessThan(returned?.Address ?? 0);
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (20, _));
        target.BasicGosubs.Should().BeEmpty();
    }

    /// <summary>
    ///  Moving to another statement goes on from there, as a GOTO would; putting BASIC at its prompt mid-run leaves
    ///  it reading typed lines, in direct mode.
    /// </summary>
    [TestMethod]
    public void StatementsMoveAndThePromptReturns()
    {
        (AdamMachine machine, AdamDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("SmartBASIC has its hooks");
        Type(machine, "10 PRINT \"TEN\"\r20 PRINT \"TWENTY\"\r30 PRINT \"THIRTY\"\r40 GOTO 40\r");
        Press(machine, "RUN\r");
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (20, _));
        int thirty = SmartBasicDialect.Instance.LineAddresses(Memory(machine))?[30]
            ?? throw new AssertFailedException("line 30");

        target.SetBasicStatement(30, thirty - 1);
        target.BasicStatementStart(machine.Processor.Registers.PC).Should().Be((30, thirty));
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (40, _));
        string shown = Window(machine);
        shown = shown[shown.LastIndexOf("]RUN", StringComparison.Ordinal)..];
        shown.Should().Contain("TEN").And.Contain("THIRTY").And.NotContain("TWENTY");

        target.EnterBasicPrompt(rom);
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        target.BasicInDirectMode.Should().BeTrue();
        Type(machine, "PRINT 6*7\r");
        Window(machine).Should().Contain("42");
    }

    /// <summary>
    ///  The variables, arrays and FOR loops read from SmartBASIC's symbol table and stack are the program's, and values
    ///  written there are the ones the program then prints: a real not yet used gets its five bytes, a string goes
    ///  into string space.
    /// </summary>
    [TestMethod]
    public void VariablesAreTheSymbolTables()
    {
        (AdamMachine machine, AdamDebugTarget target) = Boot();
        Type(machine, "10 A=1.5:B%=-7:C$=\"HI\":DIM D(3),E$(2,1):D(2)=9:E$(1,1)=\"X\"\r");
        Type(machine, "20 FOR I=1 TO 5 STEP 2\r30 FOR J=10 TO 1 STEP -1\r40 PRINT X;C$;B%\r50 END\r");
        Press(machine, "RUN\r");
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (40, _));

        BasicVariables variables = new(SmartBasicDialect.Instance, Memory(machine));
        IReadOnlyList<BasicVariable> simple = variables.Simple();
        // JF and JL, which only a NEW removes, are reals: their words point at the 12 bytes after FUNCTION_TABLE until
        // RUN's CLEAR zeroes them.
        simple.Select(variable => variable.Name).Should().Equal("jf", "jl", "a", "b%", "c$", "i", "j", "x");
        BasicVariable Named(string name) => variables.Find(name) ?? throw new AssertFailedException(name);
        double Number(string name) => variables.Read(Named(name).Kind, Named(name).ValueAddress).Number;
        Number("A").Should().Be(1.5);
        Number("B%").Should().Be(-7);
        Number("X").Should().Be(0, "X has no value yet");
        BasicVariable text = Named("C$");
        variables.Read(text.Kind, text.ValueAddress).Text.Should().Equal("HI"u8.ToArray());

        BasicArray numbers = variables.FindArray("D(") ?? throw new AssertFailedException("D");
        numbers.Dimensions.Should().Equal(4);
        variables.Read(numbers.Kind, numbers.ElementAddress([2])).Number.Should().Be(9);
        BasicArray texts = variables.FindArray("E$(") ?? throw new AssertFailedException("E$");
        texts.Dimensions.Should().Equal(3, 2);
        variables.Read(texts.Kind, texts.ElementAddress([1, 1])).Text.Should().Equal("X"u8.ToArray());
        variables.Read(texts.Kind, texts.ElementAddress([2, 0])).Text.Should().BeEmpty();

        IReadOnlyList<BasicLoop> loops = variables.Loops(target.BasicStack, 0, 0);
        loops.Select(loop => (loop.Step, loop.Limit, loop.Line)).Should().Equal((-1.0, 1.0, 30), (2.0, 5.0, 20));
        loops[0].VariableAddress.Should().Be(Named("J").ValueAddress);
        loops[1].VariableAddress.Should().Be(Named("I").ValueAddress);

        BasicVariable x = Named("X");
        variables.Write(x.Kind, x.ValueAddress, new(2.5));
        variables.Write(text.Kind, text.ValueAddress, BasicValue.Of("WORLD"u8.ToArray()));
        BasicVariable integer = Named("B%");
        variables.Write(integer.Kind, integer.ValueAddress, new(123));
        Number("X").Should().Be(2.5);
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (50, _));
        string shown = Window(machine);
        shown[shown.LastIndexOf("]RUN", StringComparison.Ordinal)..].Should().Contain("2.5WORLD123");
    }

    /// <summary>
    ///  A SmartBASIC file launched on the Adam, with SmartBASIC's pack in the first drive, stops at a breakpoint on
    ///  its line, with the BASIC thread's frame there, and at an error with SmartBASIC's message and line.
    /// </summary>
    [TestMethod]
    [Timeout(300000)]
    public void LaunchedFileStopsAtItsBreakpointsAndErrors()
    {
        string pack = AdamMameTraces.ExtractDataPackOrSkip("smartbas", "smartbasic v1.0 (1983) (coleco).ddp");
        string program = Path.Join(
            Path.GetTempPath(),
            $"retrocore-adam-{Environment.ProcessId}-{Guid.NewGuid():N}.smartbasic.bas");

        File.WriteAllText(program, "10 A=1\n20 B=A+1:C=2\n30 D=B/0\n");
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "adam",
                ["roms"] = "sdk",
                ["sdkRoms"] = Inputs,
                ["dataPack1"] = pack,
                ["basic"] = program,
                ["stopOnEntry"] = false,
                ["speed"] = "max",
                ["sound"] = "off"
            });

            // The Breakpoints view offers BASIC's errors and program end for the Adam.
            JsonObject capabilities = client.Event("capabilities");
            JsonArray offered = capabilities["capabilities"]?["exceptionBreakpointFilters"] as JsonArray ?? [];
            offered.Select(filter => filter?["filter"]?.GetValue<string>())
                .Should().Contain(["basicErrors", "basicStop"]);

            JsonArray lines = [new JsonObject { ["line"] = 2 }];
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
            JsonNode? frames = client.Request("stackTrace", new() { ["threadId"] = 2 })["stackFrames"];
            ((int?)frames?[0]?["line"]).Should().Be(2);

            // The BASIC frame's variables are SmartBASIC's: A is set, B not yet.
            int frame = (int?)frames?[0]?["id"] ?? throw new AssertFailedException("No frame.");
            JsonArray scopes = client.Request("scopes", new() { ["frameId"] = frame })["scopes"] as JsonArray ?? [];
            JsonObject scope = scopes.OfType<JsonObject>().Single(found => found.String("name") == "Variables");
            JsonArray variables = client.Request("variables", new()
            {
                ["variablesReference"] = scope.Int("variablesReference")
            })["variables"] as JsonArray ?? [];

            variables.OfType<JsonObject>().Select(variable => $"{variable.String("name")}={variable.String("value")}")
                .Should().Contain(["a=1", "b=0"]);

            client.Request("continue", new() { ["threadId"] = 2 });
            stop = client.Event("stopped");
            stop.String("reason").Should().Be("exception");
            stop.String("description").Should().Be("?Divide by Zero Error in 30 (code 133).");
            client.Request("retro/basic/program", []).String("text")
                .Should().Be("10 a = 1\n20 b = a+1: c = 2\n30 d = b/0\n");
        }
        finally
        {
            File.Delete(program);
            File.Delete(pack);
        }
    }

    private static (AdamMachine Machine, AdamDebugTarget Target) Boot()
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRoms(dataPack: true);
        string file = AdamMameTraces.ExtractDataPackOrSkip("smartbas", "smartbasic v1.0 (1983) (coleco).ddp");
        byte[] image;
        try
        {
            image = File.ReadAllBytes(file);
        }
        finally
        {
            File.Delete(file);
        }

        AdamMachine machine = new(roms);
        AdamDataPackController drive = machine.Bus.DataPack ?? throw new InvalidOperationException("No drive.");
        drive.Drives[0].Insert(new AdamDataPack(image));
        AdamDebugTarget target = new(machine);
        target.AddSdkModules(new DebugInfo(), Inputs);
        target.HasBasicSource.Should().BeTrue("the SDK's SmartBASIC source is beside the tests");
        target.Basic.Should().BeNull("SmartBASIC is not in memory before EOS loads it");
        Until(
            machine,
            () => target.BasicRom is { } loaded && machine.Processor.Registers.PC == loaded.Prompt,
            seconds: 200);

        Run(machine, 1);
        return (machine, target);
    }

    private static DelegateBasicMemory Memory(AdamMachine machine) =>
        new(
            address => machine.Bus.Peek((ushort)address),
            (address, value) => machine.Bus.Write((ushort)address, value));

    // Types lines and lets SmartBASIC take each.
    private static void Type(AdamMachine machine, string text)
    {
        Press(machine, text);
        while (machine.Bus.Typing.IsActive) { Run(machine, 0.1); }
        Run(machine, 1);
    }

    // Starts typing, without waiting for SmartBASIC to take the keys.
    private static void Press(AdamMachine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
    }

    private static void Run(AdamMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * ColecoTiming.ClockHertz));

    // Runs cycle by cycle until the condition holds between instructions.
    private static void Until(AdamMachine machine, Func<bool> condition, double seconds = 20)
    {
        ulong limit = machine.Processor.CycleCount + (ulong)(seconds * ColecoTiming.ClockHertz);
        while (machine.Processor.CycleCount < limit)
        {
            machine.StepCycle();
            if (machine.Processor.IsInstructionBoundary && condition()) { return; }
        }

        throw new AssertFailedException("The condition never held:\n" + Window(machine));
    }

    // The screen's text, a row per line.
    private static string Window(AdamMachine machine)
    {
        Tms9918 video = machine.Bus.Video;
        int names = (video.Registers[2] & 0x0F) * 0x400;
        List<string> rows = [];
        for (int row = 0; row < 24; row++)
        {
            char[] text = new char[32];
            for (int column = 0; column < 32; column++)
            {
                byte code = video.Memory[names + (row * 32) + column];
                text[column] = code is >= 0x20 and < 0x7F ? (char)code : '.';
            }

            rows.Add(new string(text).TrimEnd());
        }

        return string.Join('\n', rows);
    }
}
