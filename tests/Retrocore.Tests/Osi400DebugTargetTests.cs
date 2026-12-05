// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Debug;
using Retrocore.Machines.Osi;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Model 400 under the debugger, with a 6502 or a 6800: its launch from the SDK's PROM sources, the 6800's
///  stepping and call stack, its registers, and loading programs into its 1 KB.
/// </summary>
[TestClass]
public sealed class Osi400DebugTargetTests
{
    private static readonly string s_sources = Path.Join(AppContext.BaseDirectory, "Inputs", "Osi");

    /// <summary>
    ///  Each launch builds its PROMs from the SDK's sources, stops at the monitor's reset entry, and maps the PROMs to
    ///  those sources.
    /// </summary>
    /// <param name="model">The launch's model.</param>
    /// <param name="monitor">The launch's monitor.</param>
    /// <param name="boot">Whether the H/D/M boot PROM is fitted.</param>
    /// <param name="entry">Where reset goes.</param>
    /// <param name="source">The source of the PROM reset starts in.</param>
    /// <param name="modules">How many PROMs map to sources.</param>
    [TestMethod]
    [DataRow("6502", "65a", false, 0xFE35, "Monitor65A.asm", 1)]
    [DataRow("6502", "65a", true, 0xFFA0, "Boot.asm", 2)]
    [DataRow("6800", "68a", false, 0xFEE7, "Monitor68A2.asm", 1)]
    [DataRow("6800", "68a2", false, 0xFFE7, "Monitor68A2.asm", 1)]
    public void LaunchStopsAtTheMonitorsResetEntryInItsSource(
        string model,
        string monitor,
        bool boot,
        int entry,
        string source,
        int modules)
    {
        IDebugTarget target = Launch(new() { ["model"] = model, ["monitor"] = monitor, ["bootProm"] = boot });
        target.IsInstructionBoundary.Should().BeTrue();
        target.ProgramCounter.Should().Be((ushort)entry);
        target.TakeResetStop().Should().BeFalse("the launch is not a reset");

        DebugInfo debug = new();
        target.AddSdkModules(debug, s_sources);
        debug.Modules.Should().HaveCount(modules);
        (debug.Position(target, (ushort)entry)?.Chain[0].Path).Should().EndWith(source);
    }

    /// <summary>
    ///  The 6800's frame lists its registers in the instruction set's order, and PC and S are the frame's own.
    /// </summary>
    [TestMethod]
    public void M6800FrameFollowsTheInstructionSet()
    {
        Osi400M6800DebugTarget target = Launch6800();
        target.Machine.Should().BeOfType<Osi400M6800Machine>();
        Osi400M6800Machine machine = (Osi400M6800Machine)target.Machine;
        machine.Processor.Registers = new() { A = 0x12, B = 0x34, X = 0x5678, S = 0x01FF, CC = 0xC5, PC = 0x0200 };

        DebugFrame frame = target.Frame;
        string[] names = [.. M6800Isa.Description.Registers.Select(register => register.Name)];
        names.Should().Equal("A", "B", "X", "S", "CC", "PC");
        int[] values = [.. Enumerable.Range(0, names.Length).Select(index => (int)frame[index])];
        values.Should().Equal(0x12, 0x34, 0x5678, 0x01FF, 0xC5, 0x0200);
        frame.ProgramCounter.Should().Be(0x0200);
        frame.StackPointer.Should().Be(0x01FF);
    }

    /// <summary>
    ///  StepInstruction over a 6800 WAI stops at the wait, with the CPU idle after the WAI, and stays there while nothing
    ///  interrupts it; the debugger's stepper doesn't count the wait as a boundary.
    /// </summary>
    [TestMethod]
    public void StepInstructionOverWaiStopsAtTheWait()
    {
        Osi400M6800DebugTarget target = Launch6800();
        Osi400M6800Machine machine = (Osi400M6800Machine)target.Machine;
        Start(target, [0x3E, 0x01]);

        ProcessorExecutionResult waited = machine.StepInstruction();
        waited.Stop.Should().Be(StepStop.Waiting);
        machine.Processor.IsWaiting.Should().BeTrue();
        target.ProgramCounter.Should().Be(0x0201, "WAI stacks the address after it and waits there");

        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        target.ProgramCounter.Should().Be(0x0201);
        target.IsIdle.Should().BeTrue();
        target.IsInstructionBoundary.Should().BeFalse("an idle CPU is not at a boundary the debugger stops at");
    }

    /// <summary>
    ///  The interrupt that ends a WAI pushes nothing, as WAI stacked the registers, but is followed as a call from the
    ///  wait, which its RTI returns from.
    /// </summary>
    [TestMethod]
    public void InterruptOutOfWaiIsFollowedAsACall()
    {
        Osi400M6800DebugTarget target = Launch6800();
        Osi400M6800Machine machine = (Osi400M6800Machine)target.Machine;

        // WAI, then NOP; the 68A's NMI vector is $1FE0, which mirrors $03E0, where an RTI waits.
        Start(target, [0x3E, 0x01]);
        target.Load(0x03E0, [0x3B]);
        StepUntil(target, () => target.IsIdle);
        target.CallStack.Depth().Should().Be(0, "WAI waits, and nothing has interrupted it yet");

        machine.Processor.Signals |= M6800Signals.NonMaskableInterrupt;
        StepUntil(target, () => target.IsInstructionBoundary);
        target.ProgramCounter.Should().Be(0x1FE0);
        target.CallStack.Depth().Should().Be(1);
        (target.CallStack.ReturnTarget()?.Address).Should().Be((ushort)0x0201);

        machine.Processor.Signals &= ~M6800Signals.NonMaskableInterrupt;
        target.StepCycle();
        StepUntil(target, () => target.IsInstructionBoundary);
        target.ProgramCounter.Should().Be(0x0201);
        target.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A 6800 JSR is a call the debugger steps over, followed into the routine and out at its RTS.
    /// </summary>
    [TestMethod]
    public void M6800JsrIsFollowedToItsRts()
    {
        Osi400M6800DebugTarget target = Launch6800();

        // JSR $0210, NOP; at $0210, RTS.
        Start(target, [0xBD, 0x02, 0x10, 0x01]);
        target.Load(0x0210, [0x39]);
        target.CallAt(0x0200).Should().Be(((ushort)0x0210, 3));
        target.CallAt(0x0203).Should().BeNull();

        StepInstruction(target);
        target.ProgramCounter.Should().Be(0x0210);
        target.CallStack.Depth().Should().Be(1);
        (target.CallStack.ReturnTarget()?.Address).Should().Be((ushort)0x0203);

        StepInstruction(target);
        target.ProgramCounter.Should().Be(0x0203);
        target.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A program loads into the 1 KB of RAM, which its mirrors show; one that would reach past them, or is longer than
    ///  the RAM and so would write over its own start through a mirror, is refused.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadOnlyIntoTheOneKilobyteOfRam()
    {
        IDebugTarget target = Launch(new() { ["model"] = "6502" });
        target.DefaultLoadAddress.Should().Be(0x0200);
        target.Load(0x0200, [0xA9, 0x5A]);
        target.Peek(0x0600).Should().Be(0xA9, "the RAM answers every 1 KB");
        target.Peek(0x0201).Should().Be(0x5A);

        Action past = () => target.Load(0xEFFF, [0xEA, 0xEA]);
        past.Should().Throw<ArgumentException>().WithMessage("*$F000 is not RAM*");
        Action tooLong = () => target.Load(0x0000, new byte[Osi400Bus.RamSize + 1]);
        tooLong.Should().Throw<ArgumentException>().WithMessage("*1024 bytes of RAM*");
    }

    /// <summary>
    ///  The break filter stops at the 6502's BRK and the 6800's SWI, each named as its CPU names it.
    /// </summary>
    [TestMethod]
    public void BreakInstructionsAreEachCpusOwn()
    {
        IDebugTarget m6502 = Launch(new() { ["model"] = "6502" });
        m6502.Load(0x0200, [0x00]);
        m6502.Trap(0x0200).Should().Be("BRK at $0200.");

        Osi400M6800DebugTarget m6800 = Launch6800();
        m6800.Load(0x0200, [0x3F]);
        m6800.Trap(0x0200).Should().Be("SWI at $0200.");

        DebugSession.ExceptionFilters("osi400", cpu: "Mos6502").Select(filter => filter.Label)
            .Should().Contain("BRK instructions");

        DebugSession.ExceptionFilters("osi400", cpu: M6800Isa.Name).Select(filter => filter.Label)
            .Should().Contain("SWI instructions").And.NotContain("BRK instructions");
    }

    /// <summary>
    ///  A launch names a model the board takes, and a monitor its CPU runs.
    /// </summary>
    [TestMethod]
    public void LaunchChecksTheModelAndMonitor()
    {
        Action model = () => Launch(new() { ["model"] = "6809" });
        model.Should().Throw<ArgumentException>().WithMessage("model must be 6502 or 6800.");
        Action monitor = () => Launch(new() { ["model"] = "6800", ["monitor"] = "65a" });
        monitor.Should().Throw<ArgumentException>().WithMessage("The 6800's monitor is 68a or 68a2.");
        Action boot = () => Launch(new() { ["model"] = "6800", ["bootProm"] = true });
        boot.Should().Throw<ArgumentException>().WithMessage("The boot PROM is the 6502's.");
    }

    private static IDebugTarget Launch(JsonObject args)
    {
        args["sdkRoms"] = s_sources;
        return Osi400Launch.Launch(args);
    }

    private static Osi400M6800DebugTarget Launch6800() =>
        (Osi400M6800DebugTarget)Launch(new() { ["model"] = "6800" });

    // Loads a program at $0200 and starts it there, with the stack in page 1: reset leaves S at $0000, which the
    // monitor sets before it pushes anything.
    private static void Start(Osi400M6800DebugTarget target, byte[] program)
    {
        target.Load(0x0200, program);
        Osi400M6800Machine machine = (Osi400M6800Machine)target.Machine;
        machine.Processor.Registers = machine.Processor.Registers with { S = 0x01FF, PC = 0x0200 };
    }

    // Steps the debugger's cycles until a condition holds, within the longest instruction or interrupt.
    private static void StepUntil(Osi400M6800DebugTarget target, Func<bool> condition)
    {
        for (int cycle = 0; cycle < 64 && !condition(); cycle++) { target.StepCycle(); }
        condition().Should().BeTrue();
    }

    // Runs the instruction at the boundary to the next one.
    private static void StepInstruction(Osi400M6800DebugTarget target)
    {
        target.StepCycle();
        StepUntil(target, () => target.IsInstructionBoundary);
    }
}
