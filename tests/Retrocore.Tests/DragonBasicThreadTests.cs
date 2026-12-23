// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Media.Floppy;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Dragons' BASIC, against its ROMs: its words are the ROM's tables, a typed program is stored as the
///  dialect stores it, and the BASIC thread stops at its statements, errors, STOP and END, in the ROM and in the 64K
///  mode's copy in RAM, with DragonDOS and without.
/// </summary>
[TestClass]
[TestCategory("Conformance")]
public sealed class DragonBasicThreadTests
{
    /// <summary>
    ///  The reserved words are the ROM's tables in token order, and DragonDOS's and SuperDOS's follow them.
    /// </summary>
    /// <param name="superDos">Whether the DOS is SuperDOS.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void WordsMatchTheRoms(bool superDos)
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(CocoModel.Dragon64, disk: true, superDos);
        target.Basic.Should().BeSameAs(BasicDialect.DragonBasic);

        // Each set of words has an entry from $0120: how many, and where they are.
        BasicDialect.DragonBasic.Keywords.Should().Equal([.. Table(machine, 0x0120), .. Table(machine, 0x012A)]);
        BasicDialect.DragonBasic.Functions.Should().Equal([.. Table(machine, 0x0125), .. Table(machine, 0x012F)]);
        BasicDialect rom = BasicDialect.DragonBasicWith(dragonDos: false);
        rom.Keywords.Should().Equal(BasicDialect.DragonBasic.Keywords.Take(78));
        rom.Functions.Should().Equal(BasicDialect.DragonBasic.Functions.Take(34));
    }

    /// <summary>
    ///  A line typed to the Dragon is stored as the dialect stores it, and is listed the same.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="disk">Whether DragonDOS's words are there.</param>
    [TestMethod]
    [DataRow("10 FOR I=1 TO 10 STEP 2:PRINT I;:NEXT", false)]
    [DataRow("10 IF A=1 THEN 20 ELSE PRINT \"NO:ELSE\":GOSUB 30", false)]
    [DataRow("10 PMODE 4,1:PCLS:SCREEN 1,1:LINE(0,0)-(255,191),PSET", false)]
    [DataRow("10 DATA ONE,PRINT,THREE:READ A$'PRINT", false)]
    [DataRow("10 A=PEEK(&HFF00)+INSTR(1,A$,\"X\")+TIMER:REM PRINT", false)]
    [DataRow("10 DEF USR0=&H3000:A=USR0(1):?MEM", false)]
    [DataRow("10 LOF=FREE:SWAP=1", false)]
    [DataRow("10 FREAD \"A\",FROM 1,FOR 2;A$:FWRITE \"A\";A$", true)]
    [DataRow("10 ERROR GOTO 100:PRINT ERR;ERL;HIMEM;FRE$;LOC\"A\";LOF\"A\";FREE 1", true)]
    [DataRow("10 DSKINIT 1:PROTECT ON \"A\":SWAP A,B:WAIT 10:BEEP 2:CHAIN \"A\",10", true)]
    public void TypedLinesAreStoredAsTheDialectStoresThem(string line, bool disk)
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(CocoModel.Dragon32, disk);
        BasicDialect dialect = target.Basic ?? throw new AssertFailedException("the Dragon has a dialect");
        dialect.Should().BeSameAs(BasicDialect.DragonBasicWith(disk));
        CocoMachineTests.Type(machine, line + "\r");
        BasicProgram typed = BasicProgram.Read(
            dialect,
            new DelegateBasicMemory(address => machine.Bus.Peek((ushort)address), (_, _) => { }, bigEndian: true));

        BasicProgram parsed = BasicProgram.Parse(line, dialect).Program ?? throw new AssertFailedException(line);
        typed.Lines.Should().HaveCount(1);
        Convert.ToHexString(typed.Lines[0].Tokens.Span).Should().Be(Convert.ToHexString(parsed.Lines[0].Tokens.Span));

        // LIST shows the words where the text has none of the dialect's own spaces.
        CocoMachineTests.Type(machine, "CLS:LIST\r");
        machine.Run((ulong)CocoTiming.ClockHertz);
        string screen = CocoMachineTests.Screen(machine).ReplaceLineEndings("").Replace(" ", "", StringComparison.Ordinal);
        screen.Should().Contain(typed.ToText().Trim().Replace(" ", "", StringComparison.Ordinal));
    }

    /// <summary>
    ///  The 64K mode has BASIC's RAM where the DOS was, so BASIC no longer knows the DOS's words, and neither does the
    ///  dialect: a line that uses one as a name is stored as typed.
    /// </summary>
    [TestMethod]
    public void The64KModeHasNoDosWords()
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(CocoModel.Dragon64, disk: true);
        target.Basic.Should().BeSameAs(BasicDialect.DragonBasic);
        CocoMachineTests.Type(machine, "EXEC 48000\r");
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        BasicDialect rom = BasicDialect.DragonBasicWith(dragonDos: false);
        target.Basic.Should().BeSameAs(rom);
        CocoMachineTests.Type(machine, "10 WAIT=5:PRINT WAIT*3\rRUN\r");
        machine.Run((ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain(" 15");
        BasicProgram.Read(rom, target.BasicMemory).ToText().Trim().Should().Be("10 WAIT=5:PRINT WAIT*3");
    }

    /// <summary>
    ///  Each statement is found at its start with its line, GOSUB's frame is BASIC's stack's, and STOP and END stop at
    ///  their routines, in the ROM and in the 64K mode's copy.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="ram">Whether it runs the 64K mode's BASIC.</param>
    [TestMethod]
    [DataRow(CocoModel.Dragon32, false)]
    [DataRow(CocoModel.Dragon64, false)]
    [DataRow(CocoModel.Dragon64, true)]
    [DataRow(CocoModel.Tano64, true)]
    [DataRow(CocoModel.Dragon200, true)]
    [DataRow(CocoModel.Dragon200E, true)]
    public void StatementsStartWithTheirLines(CocoModel model, bool ram)
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(model);
        if (ram)
        {
            CocoMachineTests.Type(machine, "EXEC 48000\r");
            machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        }

        target.Basic.Should().BeSameAs(BasicDialect.DragonBasicWith(dragonDos: false));
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the Dragon's BASIC has its hooks");
        (rom.Gone >= 0xC000).Should().Be(ram);
        target.InRom(rom.Gone).Should().BeTrue();
        target.InRom(0x3000).Should().BeFalse();

        CocoMachineTests.Type(machine, "10 GOSUB 40:A=5\r20 STOP\r30 END\r40 RETURN\r");
        Press(machine, "RUN\r");
        List<(int Line, int Address)> starts = [];
        Until(machine, () =>
        {
            if (target.BasicStatementStart(machine.Processor.Registers.PC) is { } start) { starts.Add(start); }
            return starts.Count == 2;
        });

        starts[1].Line.Should().Be(40);
        machine.Bus.Peek((ushort)target.BasicStack).Should().Be((byte)BasicDialect.DragonBasic.StackGosubToken, "GOSUB's frame is on top");
        Until(machine, () =>
        {
            if (target.BasicStatementStart(machine.Processor.Registers.PC) is { } start) { starts.Add(start); }
            return starts.Count == 4;
        });

        starts.Select(start => start.Line).Should().Equal(10, 40, 10, 20);
        machine.Bus.Peek((ushort)starts[2].Address).Should().Be((byte)'A', "the statement after the colon");

        Until(machine, () => rom.Stops.ContainsKey(machine.Processor.Registers.PC));
        rom.Stops[machine.Processor.Registers.PC].Should().Be(BasicRom.StopOrBreak);
        target.BasicCurrentLine.Should().Be(20);
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        CocoMachineTests.Screen(machine).Should().Contain("BREAK IN 20");

        Press(machine, "CONT\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Continue);
        Until(machine, () => rom.Stops.ContainsKey(machine.Processor.Registers.PC));
        rom.Stops[machine.Processor.Registers.PC].Should().Be("END");
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);

        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Run);
    }

    /// <summary>
    ///  An error is seen with its code and the message BASIC prints, with a DOS and without.
    /// </summary>
    /// <param name="disk">Whether a DOS is fitted.</param>
    /// <param name="superDos">Whether the DOS is SuperDOS.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    public void ErrorsAreSeenWithTheirMessages(bool disk, bool superDos)
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(CocoModel.Dragon64, disk, superDos);
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the Dragon's BASIC has its hooks");
        CocoMachineTests.Type(machine, "10 A=1/0\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Error);
        target.BasicError().Should().Be((20, "?/0 ERROR", false));
        target.BasicCurrentLine.Should().Be(10);
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        CocoMachineTests.Screen(machine).Should().Contain("?/0 ERROR IN 10");
        if (!disk) { return; }

        // The disk is not formatted, so DIR's error is the DOS's own.
        CocoDiskPak pak = machine.Bus.DiskController ?? throw new AssertFailedException("the controller is fitted");
        pak.Drives[0].Insert(new FloppyDisk(), "blank", "DMK");
        CocoMachineTests.Type(machine, "10 DIR\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Error);
        (int code, string message, bool handled) = target.BasicError();
        code.Should().BeGreaterThanOrEqualTo(128);
        handled.Should().BeFalse();
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        CocoMachineTests.Screen(machine).Should().Contain(message + " IN 10");
    }

    /// <summary>
    ///  DragonDOS's ERROR GOTO handles a program's errors, and the debugger's prompt turns it off.
    /// </summary>
    /// <param name="superDos">Whether the DOS is SuperDOS.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ErrorGotoHandlesErrors(bool superDos)
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(CocoModel.Dragon32, disk: true, superDos);
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the Dragon's BASIC has its hooks");
        CocoMachineTests.Type(machine, "10 ERROR GOTO 100\r20 A=1/0\r30 END\r100 PRINT \"CAUGHT\";ERR;ERL\r110 GOTO 110\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Error);
        target.BasicError().Should().Be((20, "?/0 ERROR", true));
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (110, _));
        CocoMachineTests.Screen(machine).Should().Contain("CAUGHT 20  20");

        machine.Bus.Write(0x0614, 0xFF);
        target.EnterBasicPrompt(rom);
        machine.Bus.Peek(0x0614).Should().Be(0);
        Press(machine, "PRINT 6*7\r");
        Until(machine, () => CocoMachineTests.Screen(machine).Contains(" 42", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Moving to another statement goes on from there.
    /// </summary>
    [TestMethod]
    public void SettingTheStatementGoesOnThere()
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(CocoModel.Dragon32);
        CocoMachineTests.Type(machine, "10 A=1\r20 PRINT \"SKIPPED\"\r30 PRINT \"MOVED\"\r");
        List<(int Line, int Address)> starts = [];
        Press(machine, "RUN\r");
        Until(machine, () =>
        {
            if (target.BasicStatementStart(machine.Processor.Registers.PC) is { } start) { starts.Add(start); }
            return starts.Count == 3;
        });

        Press(machine, "CLS:RUN\r");
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (10, _));
        target.SetBasicStatement(30, starts[2].Address - 1);
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the Dragon's BASIC has its hooks");
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        CocoMachineTests.Screen(machine).Should().Contain("MOVED").And.NotContain("SKIPPED");
    }

    /// <summary>
    ///  A <c>basic</c> launch runs a program file on a Dragon: a breakpoint stops in a GOSUB with its frames and
    ///  variables, an error stops, and a program written from the editor replaces it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="disk">Whether the disk controller is fitted.</param>
    [TestMethod]
    [DataRow("dragon32", false)]
    [DataRow("dragon64", true)]
    [DataRow("tano64", true)]
    public void LaunchesABasicProgram(string model, bool disk)
    {
        if (disk && model == "tano64") { _ = CocoTestRoms.DragonDos(superDos: true); }
        string program = Path.Join(Path.GetTempPath(), $"retrocore-{Environment.ProcessId}-{Guid.NewGuid():N}.dragonbasic.bas");
        File.WriteAllText(program, "10 A=1:B$=\"HI\"\n20 FOR I=1 TO 3:GOSUB 100:NEXT\n30 A=A/0\n100 A=A+I\n110 RETURN\n");
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "dragon",
                ["model"] = model,
                ["diskController"] = disk,
                ["basic"] = program,
                ["stopOnEntry"] = false,
                ["speed"] = "max",
                ["sound"] = "off"
            });

            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = program },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 5 })
            });

            client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 2 })["stackFrames"]?.AsArray()
                ?? throw new AssertFailedException("the BASIC thread has frames");

            frames.Select(frame => frame?["name"]?.ToString()).Should().Equal("110: RETURN", "20: GOSUB 100 (GOSUB)");
            client.Request("evaluate", new()
            {
                ["expression"] = "A*10+I", ["frameId"] = frames[0]?["id"]?.GetValue<int>(), ["context"] = "watch"
            }).String("result").Should().Be("21");

            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = program }, ["breakpoints"] = new JsonArray()
            });

            client.Request("continue", new() { ["threadId"] = 2 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("exception");
            stop.String("description").Should().Contain("?/0 ERROR");

            JsonObject written = client.Request("retro/basic/write", new() { ["text"] = "10 PRINT HEX$(255)\n" });
            written.Bool("success").Should().BeTrue();
            written.Bool("returnedToPrompt").Should().BeTrue();
            JsonObject listed = client.Request("retro/basic/program", []);
            listed.String("dialect").Should().Be("dragonbasic");
            listed.String("text").Should().Be("10 PRINT HEX$(255)\n");
        }
        finally
        {
            File.Delete(program);
        }
    }

    private static List<string> Table(CocoMachine machine, ushort entry)
    {
        List<string> words = [];
        string word = "";
        for (int address = Word(machine, (ushort)(entry + 1)); words.Count < machine.Bus.Peek(entry); address++)
        {
            byte value = machine.Bus.Peek((ushort)address);
            word += (char)(value & 0x7F);
            if (value < 0x80) { continue; }
            words.Add(word);
            word = "";
        }

        return words;
    }

    private static (CocoMachine Machine, CocoDebugTarget Target) Boot(
        CocoModel model,
        bool disk = false,
        bool superDos = false)
    {
        CocoRoms roms = CocoTestRoms.Dragon(model);
        CocoMachine machine = new(
            new() { Model = model, RamKilobytes = model == CocoModel.Dragon32 ? 32 : 64 },
            roms,
            disk ? Controller(model, superDos) : null);

        CocoDebugTarget target = new(machine);
        machine.Run(3 * (ulong)CocoTiming.ClockHertz);
        return (machine, target);
    }

    private static CocoDiskPak Controller(CocoModel model, bool superDos) => superDos
        ? new CocoDiskController(CocoTestRoms.DragonDos(superDos: true), model)
        : new DragonDiskController(CocoTestRoms.DragonDos(), model);

    // Runs instruction by instruction, up to a minute of emulated time, until the condition holds between instructions.
    private static void Until(CocoMachine machine, Func<bool> condition)
    {
        ulong limit = machine.Processor.CycleCount + (60 * (ulong)CocoTiming.ClockHertz);
        while (machine.Processor.CycleCount < limit)
        {
            machine.StepCycle();
            if (machine.Processor.IsInstructionBoundary && condition()) { return; }
        }

        throw new AssertFailedException("The condition never held.");
    }

    // Starts typing, without waiting for BASIC to take the keys.
    private static void Press(CocoMachine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character); }
    }

    private static int Word(CocoMachine machine, ushort address) =>
        (machine.Bus.Peek(address) << 8) | machine.Bus.Peek((ushort)(address + 1));
}
