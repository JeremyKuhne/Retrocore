// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;

namespace Retrocore.Tests;

/// <summary>
///  The CoCo 3's BASIC thread: its hooks are the CoCo 3 build's addresses in the RAM its start-up copies the ROM to,
///  its words are Super Extended BASIC's, and ON ERR handles errors.
/// </summary>
[TestClass]
public sealed class CocoBasicThreadTests
{
    /// <summary>
    ///  The CoCo 3 debugs Super Extended Color BASIC, from its ROM's copy in RAM: the statement loop's start is the
    ///  interpreter's, and each statement is found there with its line.
    /// </summary>
    [TestMethod]
    public void Coco3StatementsStartInTheRamCopy()
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot();
        target.Basic.Should().BeSameAs(BasicDialect.SuperExtendedColorBasicWith(0));
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the CoCo 3's BASIC has its hooks");
        machine.Bus.Area(rom.Gone).Should().Be(CocoMemoryArea.Ram, "start-up switched the ROM out");
        target.InRom(rom.Gone).Should().BeTrue("BASIC's copy in RAM is its interpreter");
        target.InRom(0x3000).Should().BeFalse();

        CocoMachineTests.Type(machine, "10 WIDTH 40:A=5\r20 B=A*2\r");
        Press(machine, "RUN\r");
        List<(int Line, int Address)> starts = [];
        Until(machine, () =>
        {
            if (target.BasicStatementStart(machine.Processor.Registers.PC) is { } start) { starts.Add(start); }
            return starts.Count == 3;
        });

        starts.Select(start => start.Line).Should().Equal(10, 10, 20);
        machine.Bus.Peek((ushort)starts[0].Address).Should().Be(0xE2, "WIDTH's token starts line 10");
        machine.Bus.Peek((ushort)starts[1].Address).Should().Be((byte)'A', "the statement after the colon");
    }

    /// <summary>
    ///  An error ON ERR will take is handled: the error is seen at ERROR, before the patch sends it to ON ERR's line,
    ///  and ERNO and ERLIN then say which error and where. Without ON ERR, or in direct mode, it is not handled.
    /// </summary>
    [TestMethod]
    public void Coco3OnErrHandlesErrors()
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the CoCo 3's BASIC has its hooks");
        CocoMachineTests.Type(machine, "10 ON ERR GOTO 100\r20 A=1/0\r30 END\r100 PRINT \"CAUGHT\";ERNO;ERLIN:END\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Error);
        target.BasicError().Should().Be((20, "?/0 ERROR", true));

        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        CocoMachineTests.Screen(machine).Should().Contain("CAUGHT 10  20");

        // Typing a line clears ON ERR, as RSTSTK20 does: the same error is not handled.
        Press(machine, "ON ERR GOTO 100\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        Word(machine, 0xFE0E).Should().Be(100, "ON ERR is set in direct mode too");
        CocoMachineTests.Type(machine, "10 REM\r");
        Word(machine, 0xFE0E).Should().Be(0, "typing a line runs RSTSTK");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Error);
        target.BasicError().Should().Be((20, "?/0 ERROR", false));
    }

    /// <summary>
    ///  An error whose ON ERR line is missing raises ?UL ERROR in the line that set ON ERR, past ERROR's hook, so no
    ///  handler takes it: the first error is seen at ERROR as handled, then the ?UL ERROR at <c>ONTRAP_UL_RAISE</c>,
    ///  where the BASIC thread stops for it, as not handled.
    /// </summary>
    [TestMethod]
    public void Coco3MissingOnErrLineRaisesUnhandledError()
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the CoCo 3's BASIC has its hooks");
        CocoMachineTests.Type(machine, "10 ON ERR GOTO 100\r20 A=1/0\r30 END\r");
        Press(machine, "RUN\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Error);
        target.BasicError().Should().Be((20, "?/0 ERROR", true));

        ushort raise = UnhookedError(rom);
        Until(machine, () => machine.Processor.Registers.PC == raise);
        target.BasicError().Should().Be((14, "?UL ERROR", false));
        target.BasicCurrentLine.Should().Be(10, "the line that set ON ERR");

        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        CocoMachineTests.Screen(machine).Should().Contain("?UL ERROR IN 10");
    }

    /// <summary>
    ///  BREAK with ON BRK's line missing raises ?UL ERROR in the line that set ON BRK, past ERROR's hook, where the
    ///  BASIC thread stops for it, though ON ERR is set.
    /// </summary>
    [TestMethod]
    public void Coco3MissingOnBrkLineRaisesUnhandledError()
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the CoCo 3's BASIC has its hooks");
        CocoMachineTests.Type(machine, "10 ON ERR GOTO 40\r20 ON BRK GOTO 100\r30 GOTO 30\r40 END\r");
        Press(machine, "RUN\r");
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (30, _));
        Press(machine, "\u001B");

        ushort raise = UnhookedError(rom);
        Until(machine, () => machine.Processor.Registers.PC == raise || machine.Processor.Registers.PC == rom.Error);
        machine.Processor.Registers.PC.Should().Be(raise, "a missing ON BRK line raises ?UL ERROR past ERROR's entry");
        target.BasicError().Should().Be((14, "?UL ERROR", false));
        target.BasicCurrentLine.Should().Be(20, "the line that set ON BRK");

        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
        CocoMachineTests.Screen(machine).Should().Contain("?UL ERROR IN 20");
    }

    /// <summary>
    ///  Putting BASIC at its prompt, as the debugger does after writing a program, turns ON ERR and ON BRK off as
    ///  the CoCo 3's RSTSTK20 does, so a handler from the program before does not take the next one's errors.
    /// </summary>
    [TestMethod]
    public void Coco3PromptTurnsOnErrOff()
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot();
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the CoCo 3's BASIC has its hooks");
        CocoMachineTests.Type(machine, "10 ON ERR GOTO 30:ON BRK GOTO 30\r20 GOTO 20\r30 END\r");
        Press(machine, "RUN\r");
        Until(machine, () => target.BasicStatementStart(machine.Processor.Registers.PC) is (20, _));
        Word(machine, 0xFE0E).Should().Be(30, "ON ERR is set");
        Word(machine, 0xFE0C).Should().Be(30, "ON BRK is set");

        target.EnterBasicPrompt(rom);
        Word(machine, 0xFE0E).Should().Be(0);
        Word(machine, 0xFE0C).Should().Be(0);
        machine.Bus.Peek(0xFE10).Should().Be(0xFF, "ERNO shows no error");
    }

    /// <summary>
    ///  With Disk BASIC, the CoCo 3 crunches its words too, and its errors past Color BASIC's name themselves: ?HR
    ///  ERROR for a hi-res command without HSCREEN.
    /// </summary>
    [TestMethod]
    public void Coco3NamesSuperExtendedErrors()
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(disk: true);
        target.Basic.Should().BeSameAs(BasicDialect.SuperExtendedColorBasicWith(11));
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the CoCo 3's BASIC has its hooks");
        Press(machine, "HSET(1,1)\r");
        Until(machine, () => machine.Processor.Registers.PC == rom.Error);
        target.BasicError().Should().Be((76, "?HR ERROR", false));
    }

    // ONTRAP_UL_RAISE, where the CoCo 3 raises ?UL ERROR past ERROR's hook: the BASIC thread stops there for it.
    private static ushort UnhookedError(BasicRom rom)
    {
        Coco3Assembly assembly = CocoSdkModules.AssembleCoco3(Path.Join(AppContext.BaseDirectory, "Inputs", "Coco"));
        long raise = assembly.Coco3.Symbols["ONTRAP_UL_RAISE"];
        rom.Stops.Should().ContainKey((ushort)raise, "the BASIC thread stops for the error raised there");
        return (ushort)raise;
    }

    private static (CocoMachine Machine, CocoDebugTarget Target) Boot(bool disk = false)
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Coco");
        CocoDiskController? controller = disk
            ? new(CocoSdkModules.AssembleDiskBasic(Path.Join(roms, "DiskBasic.asm"), 11).Sections[0].Bytes.Span)
            : null;

        CocoMachine machine = new(
            new() { Model = CocoModel.Coco3, RamKilobytes = 128 },
            CocoRoms.ForCoco3(CocoSdkModules.AssembleCoco3(roms).Image),
            controller);

        CocoDebugTarget target = new(machine);
        target.AddSdkModules(new DebugInfo(), roms);
        machine.Run(4 * (ulong)CocoTiming.ClockHertz);
        return (machine, target);
    }

    // Runs instruction by instruction, up to ten emulated seconds, until the condition holds between instructions.
    private static void Until(CocoMachine machine, Func<bool> condition)
    {
        ulong limit = machine.Processor.CycleCount + (10 * (ulong)CocoTiming.ClockHertz);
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
