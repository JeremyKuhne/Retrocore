// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Osi;
using System.Reflection;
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
        target.Processor.IsInstructionBoundary.Should().BeTrue();
        target.Processor.ProgramCounter.Should().Be((ushort)entry);
        target.TakeResetStop().Should().BeFalse("the launch is not a reset");

        DebugInfo debug = new();
        target.Program.AddSdkModules(debug, s_sources);
        debug.Modules.Should().HaveCount(modules);
        (debug.Position(target.Processor, (ushort)entry)?.Chain[0].Path).Should().EndWith(source);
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
    ///  A debugger step over a 6800 WAI stops at the wait, with the CPU idle after the WAI, as nothing on the board
    ///  interrupts it; stepping again pauses at the step's budget, still at the wait, and the breakpoint on the
    ///  instruction after it is not met.
    /// </summary>
    [TestMethod]
    public void StepOverWaiStopsAtTheWait()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-osi400-").FullName;
        try
        {
            string source = Path.Join(folder, "wait.s");
            File.WriteAllText(source, """
                .cpu M6800
                        wai
                        nop
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "osi400",
                ["model"] = "6800",
                ["sdkRoms"] = s_sources,
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0201" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            Evaluate(client, "PC").Should().Be(0x0200);
            JsonObject instruction = new() { ["threadId"] = 1, ["granularity"] = "instruction" };
            for (int step = 0; step < 2; step++)
            {
                client.Request("next", instruction.DeepClone().AsObject());
                // A step over WAI stops at the wait; one starting in it runs to its budget, as nothing ends the wait.
                client.Event("stopped").String("reason").Should().Be(step == 0 ? "step" : "pause");
                Evaluate(client, "PC").Should().Be(0x0201, "WAI stacks the address after it and waits there");
            }

            IDebugTarget target = Target(client);
            target.Processor.IsIdle.Should().BeTrue();
            target.Processor.IsWaiting.Should().BeTrue();
            target.Processor.IsInstructionBoundary.Should()
                .BeFalse("an idle CPU is not at a boundary the debugger stops at");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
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
        (target.CallStack.ReturnTarget()?.Address).Should().Be((uint)0x0201);
        (target.CallStack.ReturnTarget()?.StackPointer).Should().Be(0x01FF, "the caller's S is as it was before the WAI");

        machine.Processor.Signals &= ~M6800Signals.NonMaskableInterrupt;
        target.StepCycle();
        StepUntil(target, () => target.IsInstructionBoundary);
        target.ProgramCounter.Should().Be(0x0201);
        target.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  An interrupt taken while the 6800 runs, which fetches no opcode, is followed as a call from the instruction it
    ///  comes before.
    /// </summary>
    [TestMethod]
    public void InterruptWhileRunningIsFollowedAsACall()
    {
        Osi400M6800DebugTarget target = Launch6800();
        Osi400M6800Machine machine = (Osi400M6800Machine)target.Machine;

        // BRA to itself; the NMI's handler at $1FE0, mirroring $03E0, is an RTI.
        Start(target, [0x20, 0xFE]);
        target.Load(0x03E0, [0x3B]);
        machine.Processor.Signals |= M6800Signals.NonMaskableInterrupt;
        for (int cycle = 0; cycle < 64 && target.ProgramCounter != 0x1FE0; cycle++) { target.StepCycle(); }
        target.IsInstructionBoundary.Should().BeTrue();
        target.ProgramCounter.Should().Be(0x1FE0);
        target.CallStack.ReturnTarget().Should().Be(((uint)0x0200, 0x01FF));
    }

    /// <summary>
    ///  A 6800 held by HALT idles; an NMI taken as it is released stacks the registers itself, unlike one that ends a
    ///  WAI, so its caller's S is as it was.
    /// </summary>
    [TestMethod]
    public void InterruptAfterAHaltHoldIsFollowedAsACall()
    {
        Osi400M6800DebugTarget target = Launch6800();
        Osi400M6800Machine machine = (Osi400M6800Machine)target.Machine;

        // BRA to itself; the NMI's handler at $1FE0, mirroring $03E0, is an RTI.
        Start(target, [0x20, 0xFE]);
        target.Load(0x03E0, [0x3B]);
        machine.Processor.Signals |= M6800Signals.Halt;
        StepUntil(target, () => target.IsIdle);
        for (int cycle = 0; cycle < 100; cycle++) { target.StepCycle(); }
        target.IsIdle.Should().BeTrue("HALT holds the 6800 for as long as it is asserted");

        machine.Processor.Signals |= M6800Signals.NonMaskableInterrupt;
        target.StepCycle();
        machine.Processor.Signals &= ~M6800Signals.Halt;
        for (int cycle = 0; cycle < 64 && target.ProgramCounter != 0x1FE0; cycle++) { target.StepCycle(); }
        target.IsInstructionBoundary.Should().BeTrue();
        target.ProgramCounter.Should().Be(0x1FE0);
        target.CallStack.ReturnTarget().Should().Be(((uint)0x0200, 0x01FF));
        target.CallStack.Depth().Should().Be(1, "the HALT hold moves no stack, so the NMI is the only call");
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
        target.CallAt(0x0200).Should().Be(((uint)0x0210, 3));
        target.CallAt(0x0203).Should().BeNull();

        StepInstruction(target);
        target.ProgramCounter.Should().Be(0x0210);
        target.CallStack.Depth().Should().Be(1);
        (target.CallStack.ReturnTarget()?.Address).Should().Be((uint)0x0203);

        StepInstruction(target);
        target.ProgramCounter.Should().Be(0x0203);
        target.CallStack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A step out of the handler of an interrupt that ended a WAI, through the debug session, returns to the
    ///  instruction after the WAI with S as it was before it.
    /// </summary>
    [TestMethod]
    public void StepOutOfAnInterruptFromWaiReturnsAfterTheWait()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-osi400-").FullName;
        try
        {
            // LDS #$01FF, WAI, NOP; the 68A's NMI vector is $1FE0, which mirrors $03E0, where NOP and RTI wait.
            string source = Path.Join(folder, "wait.s");
            File.WriteAllText(source, """
                .cpu M6800
                        lds #$01FF
                        wai
                        nop
                .org $03E0
                        nop
                        rti
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "osi400",
                ["model"] = "6800",
                ["sdkRoms"] = s_sources,
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            JsonObject instruction = new() { ["threadId"] = 1, ["granularity"] = "instruction" };
            client.Request("stepIn", instruction.DeepClone().AsObject());
            client.Event("stopped");
            Evaluate(client, "PC").Should().Be(0x0203);

            // A step in over the WAI stops at the wait; once an NMI ends it, the next step goes to the handler.
            client.Request("stepIn", instruction.DeepClone().AsObject());
            client.Event("stopped").String("reason").Should().Be("step");
            Evaluate(client, "PC").Should().Be(0x0204);
            Osi400M6800Machine machine = (Osi400M6800Machine)((IOsi400DebugTarget)Target(client)).Machine;
            machine.Processor.Signals |= M6800Signals.NonMaskableInterrupt;
            client.Request("stepIn", instruction.DeepClone().AsObject());
            client.Event("stopped");
            Evaluate(client, "PC").Should().Be(0x1FE0);
            machine.Processor.Signals &= ~M6800Signals.NonMaskableInterrupt;

            client.Request("stepOut", instruction.DeepClone().AsObject());
            client.Event("stopped").String("reason").Should().Be("step");
            Evaluate(client, "PC").Should().Be(0x0204);
            Evaluate(client, "S").Should().Be(0x01FF);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program loads into the 1 KB of RAM or a mirror of it; one that starts past the mirrors, or would run past the
    ///  end of the 1 KB and wrap through a mirror over the start of RAM, is refused.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadOnlyWithinTheOneKilobyteOfRam()
    {
        IDebugTarget target = Launch(new() { ["model"] = "6502" });
        target.Program.DefaultLoadAddress.Should().Be(0x0200);
        target.Program.Load(0x0200, [0xA9, 0x5A]);
        target.Processor.Peek(0x0201).Should().Be(0x5A);
        target.Processor.Peek(0x0600).Should().Be(0xA9, "the RAM answers every 1 KB");
        target.Program.Load(0x0601, [0x3C]);
        target.Processor.Peek(0x0201).Should().Be(0x3C, "a load through a mirror writes the RAM");
        target.Program.Load(0x03FF, [0x77]);
        target.Processor.Peek(0x03FF).Should().Be(0x77, "a program may end at the last byte");

        Action past = () => target.Program.Load(0xF000, [0xEA]);
        past.Should().Throw<ArgumentException>().WithMessage("*$F000 is not RAM*");
        Action wraps = () => target.Program.Load(0x0200, new byte[0x201]);
        wraps.Should().Throw<ArgumentException>().WithMessage("*$0000-$03FF*");
    }

    /// <summary>
    ///  The break filter stops at the 6502's BRK and the 6800's SWI, each named as its CPU names it.
    /// </summary>
    [TestMethod]
    public void BreakInstructionsAreEachCpusOwn()
    {
        IDebugTarget m6502 = Launch(new() { ["model"] = "6502" });
        m6502.Program.Load(0x0200, [0x00]);
        m6502.Processor.Trap(0x0200).Should().Be("BRK at $0200.");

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

    // The session's machine, which a test reaches as AtariTimingTests does, to raise a line nothing on a 400 drives.
    private static IDebugTarget Target(DapTestClient client)
    {
        object session = typeof(DapTestClient).GetField("_session", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(client) ?? throw new AssertFailedException("No session field.");

        return typeof(DebugSession).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(session) as IDebugTarget ?? throw new AssertFailedException("No target field.");
    }

    // The value of a register, from the start of the result the debugger evaluates it to, such as $203.
    private static int Evaluate(DapTestClient client, string register)
    {
        string result = client.Request("evaluate", new JsonObject { ["expression"] = register }).String("result") ?? "";
        return Convert.ToInt32(result.TrimStart('$').Split(' ')[0], 16);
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
