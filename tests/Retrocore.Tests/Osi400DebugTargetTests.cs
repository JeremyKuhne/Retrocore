// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Debug.Project;
using Retrocore.Cpu.M6800;
using Retrocore.Machines.OhioScientific;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Model 400 launch, firmware selection and debugger interaction.
/// </summary>
[TestClass]
public sealed class Osi400DebugTargetTests
{
    private string _folder = "";

    /// <summary>
    ///  Gives each test its own files.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), $"retrocore-osi400-{Guid.NewGuid():N}");
        Directory.CreateDirectory(_folder);
    }

    /// <summary>
    ///  Removes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        if (Directory.Exists(_folder)) { Directory.Delete(_folder, recursive: true); }
    }

    /// <summary>
    ///  The replacement monitor remains available as an explicit launch choice.
    /// </summary>
    [TestMethod]
    public void MonitorRunsThroughTheDebugProtocol()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new() { ["machine"] = "osi400", ["monitor"] = "replacement", ["stopOnEntry"] = true });
        RunUntil(client, ">");
        RunUntil(client, "R0200A5", "W0200A5\rR0200\r");

        JsonObject text = client.Request("retro/text", []);
        text.Bool("supported").Should().BeTrue();
        text.String("machine").Should().Be("osi400");
        text.Int("columns").Should().Be(80);
        JsonArray rows = text["rows"] as JsonArray ?? throw new AssertFailedException("No terminal rows.");
        rows.Select(row => row?.GetValue<string>() ?? "").Should().Contain(line => line.Contains("R0200A5", StringComparison.Ordinal));
        Read(client, "0x0200", 1).Should().Equal(0xA5);
        Read(client, "0x0600", 1).Should().Equal(0xA5);

        JsonObject screen = client.Request("retro/snapshot", new() { ["surface"] = "screen" });
        screen.String("semantics").Should().Be("displayBuffer");
        screen.Object("video")?.Int("width").Should().Be(640);
        client.Event("retro/frame");
        client.Request("osi400/clearScreen", []);
        JsonArray clearedRows = client.Event("retro/frame")["rows"] as JsonArray
            ?? throw new AssertFailedException("No cleared terminal rows.");

        clearedRows.Select(row => row?.GetValue<string>() ?? "").Should().OnlyContain(line => string.IsNullOrWhiteSpace(line));
        client.Request("retro/text", [])["rows"]?.AsArray().Select(row => row?.GetValue<string>() ?? "")
            .Should().OnlyContain(line => string.IsNullOrWhiteSpace(line));
    }

    /// <summary>
    ///  The default OSI 65A monitor loads hex bytes through the serial terminal.
    /// </summary>
    [TestMethod]
    public void Default65AMonitorLoadsHexOverSerial()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new() { ["machine"] = "osi400", ["stopOnEntry"] = true });
        RunUntil(client, "L0200A5", "L0200A5");
        Read(client, "0x0200", 1).Should().Equal(0xA5);
    }

    /// <summary>
    ///  Each board name selects its CPU and identifies that variant in display events.
    /// </summary>
    /// <param name="model">The requested board name, or null for the default.</param>
    /// <param name="cpu">The expected processor.</param>
    /// <param name="displayModel">The model identified by the display.</param>
    [TestMethod]
    [DataRow(null, "Mos6502", "412A")]
    [DataRow("412A", "Mos6502", "412A")]
    [DataRow("414a", "Mos6502", "412A")]
    [DataRow("413A", "M6800", "413A")]
    [DataRow("415a", "M6800", "413A")]
    public void BoardNameSelectsCpuAndDisplayVariant(string? model, string cpu, string displayModel)
    {
        JsonObject options = [];
        if (model is not null) { options["model"] = model; }
        using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(options);
        target.Cpu.Should().Be(cpu);
        target.DisplayState(running: false).String("model").Should().Be(displayModel);
        DebugTextSurface text = target.ReadTextSurface("visibleText") ?? throw new AssertFailedException("No terminal text.");
        text.Model.Should().Be(displayModel);
    }

    /// <summary>
    ///  The 413A selects the MC6800 and the OSI 68A2 monitor, whose source map follows its assembled bytes.
    /// </summary>
    [TestMethod]
    public void M6800VariantRuns68A2AndLoadsHexOverSerial()
    {
        using (IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(new() { ["model"] = "413A" }))
        {
            target.Cpu.Should().Be("M6800");
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Modules.Should().ContainSingle("the assembled monitor bytes match the 68A2 at $FF00");
            debug.Position(target, target.ProgramCounter).Should().NotBeNull("the monitor is mirrored into the upper page");
        }

        DebugSession.ExceptionFilters("osi400", m6800: true)
            .Should().Contain(filter => filter.Filter == "brk" && filter.Label == "SWI instructions");

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new() { ["machine"] = "osi400", ["model"] = "413A", ["stopOnEntry"] = true });
        RunUntil(client, "L 0200B6", "L0200B6");
        Read(client, "0x0200", 1).Should().Equal(0xB6);
        client.Request("retro/snapshot", new() { ["surface"] = "screen" })
            .String("semantics").Should().Be("displayBuffer");
    }

    /// <summary>
    ///  Boot preparation must return when the MC6800 reaches a wait-for-interrupt instruction.
    /// </summary>
    [TestMethod]
    [Timeout(15000)]
    public void M6800BootStopsAtWaitForInterrupt()
    {
        using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(new()
        {
            ["model"] = "413A",
            ["monitorRom"] = WaitingMonitor()
        });

        target.Boot(0.001);
        target.IsIdle.Should().BeTrue();
    }

    /// <summary>
    ///  A waiting monitor can launch without a program; a direct load can retry without running the monitor first.
    /// </summary>
    [TestMethod]
    [Timeout(15000)]
    public void M6800WaitingMonitorSupportsLaunchAndDirectLoadRetry()
    {
        string monitor = WaitingMonitor();
        string program = Path.Join(_folder, "program.bin");
        File.WriteAllBytes(program, [0x01]);
        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["bootSeconds"] = 0.001,
            ["stopOnEntry"] = true
        });

        client.Fails("launch", new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["program"] = program
        }).Should().Contain("bootSeconds");

        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Read(client, "0x0200", 1).Should().Equal(0x01);
    }

    /// <summary>
    ///  Stepping WAI stops at the wait without hitting a breakpoint on the instruction it has not executed.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void M6800StepStopsAtWaitWithoutHittingTheNextInstruction()
    {
        string program = Path.Join(_folder, "wait-program.bin");
        File.WriteAllBytes(program, [0x8E, 0x03, 0xFF, 0x3E, 0x01]);
        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Step(client, "stepIn").String("reason").Should().Be("step");
        JsonObject breakpoints = client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0204" })
        });

        (breakpoints["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        ulong before = client.Request("retro/cycles", [])["cycles"]?.GetValue<ulong>()
            ?? throw new AssertFailedException("No cycle count.");

        Step(client, "stepIn").String("reason").Should().Be("step");
        Pc(client).Should().Be("0x0204");
        Step(client, "stepIn").String("reason").Should().Be("step");
        Pc(client).Should().Be("0x0204");
        ulong after = client.Request("retro/cycles", [])["cycles"]?.GetValue<ulong>()
            ?? throw new AssertFailedException("No cycle count.");

        (after - before).Should().BeLessThan(64, "waiting does not consume an instruction budget");
    }

    /// <summary>
    ///  An IRQ waking a traced WAI retains both the interrupted caller and the enclosing JSR for step out.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void M6800InterruptAfterWaitRetainsCallers()
    {
        string monitor = Path.Join(_folder, "irq-monitor.bin");
        byte[] prom = new byte[256];
        prom[0xF8] = 0x02;
        prom[0xF9] = 0x20;
        prom[0xFE] = 0x02;
        File.WriteAllBytes(monitor, prom);

        string program = Path.Join(_folder, "irq-program.bin");
        byte[] code = new byte[0x24];
        byte[] start =
        [
            0x8E, 0x03, 0xFF,             // LDS #$03FF
            0x86, 0x95, 0xB7, 0xFC, 0x00, // Enable receive IRQ
            0x0E,                         // CLI
            0xBD, 0x02, 0x10,             // JSR $0210
            0x01, 0x20, 0xFD              // NOP; BRA $020C
        ];

        start.CopyTo(code, 0);
        code[0x10] = 0x3E; // WAI
        code[0x11] = 0x39; // RTS
        code[0x20] = 0xB6; // LDAA $FC01
        code[0x21] = 0xFC;
        code[0x22] = 0x01;
        code[0x23] = 0x3B; // RTI
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        RunUntilAddress(client, 0x0210);
        JsonObject breakpoints = client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0211" })
        });

        (breakpoints["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        Step(client, "stepIn").String("reason").Should().Be("step");
        RunUntilAddress(client, 0x0220, "K");
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
        trace.Int("totalFrames").Should().Be(3);
        (trace["stackFrames"]?[1]?["instructionPointerReference"]?.GetValue<string>()).Should().Be("0x0210");
        (trace["stackFrames"]?[2]?["instructionPointerReference"]?.GetValue<string>()).Should().Be("0x0209");
        int waitingFrame = trace["stackFrames"]?[1]?["id"]?.GetValue<int>()
            ?? throw new AssertFailedException("No interrupted WAI frame.");

        client.Request("evaluate", new() { ["expression"] = "S", ["frameId"] = waitingFrame })
            .String("memoryReference").Should().Be("0x03FD");

        Step(client, "stepOut").String("reason").Should().Be("instruction breakpoint");
        Pc(client).Should().Be("0x0211");
        Step(client, "stepOut").String("reason").Should().Be("step");
        Pc(client).Should().Be("0x020C");
    }

    /// <summary>
    ///  An interrupt after an untraced boot can reconstruct the WAI frame, even when the next opcode is LDS.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void M6800InterruptAfterUntracedWaitRetainsCaller()
    {
        string monitor = Path.Join(_folder, "boot-wait.bin");
        byte[] prom = new byte[256];
        byte[] start =
        [
            0x8E, 0x03, 0xFF,             // LDS #$03FF
            0x86, 0x95, 0xB7, 0xFC, 0x00, // Enable receive IRQ
            0x0E, 0x3E,                   // CLI; WAI
            0x8E, 0x03, 0xFF              // LDS #$03FF
        ];

        start.CopyTo(prom, 0);
        prom[0x40] = 0xB6;
        prom[0x41] = 0xFC;
        prom[0x42] = 0x01;
        prom[0x43] = 0x3B; // LDAA $FC01; RTI
        prom[0xF8] = 0xFE;
        prom[0xF9] = 0x40;
        prom[0xFE] = 0xFE;
        File.WriteAllBytes(monitor, prom);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["bootSeconds"] = 0.001,
            ["stopOnEntry"] = true
        });

        RunUntilAddress(client, 0xFE40, "K");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
        Step(client, "stepOut").String("reason").Should().Be("step");
        Pc(client).Should().Be("0xFE0A");
    }

    /// <summary>
    ///  Both NMI and SWI retain the interrupted caller; an NMI does not execute or interpret the LDS it interrupts.
    /// </summary>
    /// <param name="software">Whether to enter the handler with SWI instead of NMI.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void M6800InterruptsTrackTheFrameBeforeTheNextOpcode(bool software)
    {
        byte[] prom = new byte[256];
        prom[0xFA] = 0x02;
        prom[0xFB] = 0x20;
        prom[0xFC] = 0x02;
        prom[0xFD] = 0x20;
        prom[0xFE] = 0x02;
        Osi400M6800Machine machine = new(new(), new(prom));
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Bus.Load(0x0200, [0x8E, 0x03, 0xFF, software ? (byte)0x3F : (byte)0x8E, 0x03, 0x00]);
        machine.Bus.Load(0x0220, [0x3B]);
        using Osi400M6800DebugTarget target = new(machine, "", "", 0xFF00, new Dictionary<string, long>());

        if (!software)
        {
            target.StepCycle();
            machine.Processor.Signals |= M6800Signals.NonMaskableInterrupt;
        }

        Advance();
        Advance();
        target.ProgramCounter.Should().Be(0x0220);
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x0220, (ushort)0x0203);

        ushort returnAddress = software ? (ushort)0x0204 : (ushort)0x0203;
        target.CallStack.ReturnTarget().Should().Be((returnAddress, 0x03FF));
        machine.Processor.Signals &= ~M6800Signals.NonMaskableInterrupt;
        Advance();
        target.ProgramCounter.Should().Be(returnAddress);
        target.CallStack.Depth().Should().Be(0);

        void Advance()
        {
            for (int cycle = 0; cycle < 64; cycle++)
            {
                target.StepCycle();
                if (target.IsInstructionBoundary) { return; }
            }

            throw new AssertFailedException("The instruction or interrupt did not finish.");
        }
    }

    /// <summary>
    ///  An NMI restores a stack-derived X after its handler has changed it.
    /// </summary>
    [TestMethod]
    public void M6800NmiRestoresStackDerivedIndex()
    {
        byte[] prom = new byte[256];
        prom[0xFC] = 0x02;
        prom[0xFD] = 0x20;
        prom[0xFE] = 0x02;
        Osi400M6800Machine machine = new(new(), new(prom));
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Bus.Load(0x0200, [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01]);
        machine.Bus.Load(0x0210, [0x30, 0x09, 0x09, 0x35, 0x08, 0x08, 0x35, 0x39]);
        machine.Bus.Load(0x0220, [0xCE, 0x02, 0x50, 0x3B]);
        using Osi400M6800DebugTarget target = new(machine, "", "", 0xFF00, new Dictionary<string, long>());

        for (int step = 0; step < 4; step++) { Advance(); }
        target.StepCycle();
        machine.Processor.Signals |= M6800Signals.NonMaskableInterrupt;
        Advance();
        Advance();
        target.ProgramCounter.Should().Be(0x0220);
        machine.Processor.Signals &= ~M6800Signals.NonMaskableInterrupt;
        Advance();
        Advance();
        target.ProgramCounter.Should().Be(0x0213);
        target.CallStack.Depth().Should().Be(1);
        ulong reset = target.CallStack.ResetCount;
        Advance();
        target.CallStack.ResetCount.Should().Be(reset);
        target.CallStack.Depth().Should().Be(1);
        for (int step = 0; step < 4; step++) { Advance(); }
        target.ProgramCounter.Should().Be(0x0206);
        target.CallStack.Depth().Should().Be(0);

        void Advance()
        {
            for (int cycle = 0; cycle < 64; cycle++)
            {
                target.StepCycle();
                if (target.IsInstructionBoundary) { return; }
            }

            throw new AssertFailedException("The instruction or interrupt did not finish.");
        }
    }

    /// <summary>
    ///  Indexed and extended calls both check the documented contract of the routine they actually enter.
    /// </summary>
    /// <param name="call">The call instruction.</param>
    [TestMethod]
    [DataRow("jsr 1,X")]
    [DataRow("jsr Keeper")]
    public void M6800CallChecksTheEnteredRoutinesContract(string call)
    {
        string source = Path.Join(_folder, "contract.s");
        File.WriteAllText(source, $$"""
                lds #$03FF
                ldaa #$11
                ldx #Keeper - 1
                {{call}}
            Loop:
                bra Loop
            ;; Changes A despite its promise.
            ;; Keeps: A
            .proc Keeper
                ldaa #$42
                rts
            .endproc
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["source"] = source,
            ["bootSeconds"] = 0,
            ["checkContracts"] = "stop",
            ["stopOnEntry"] = true
        });

        for (int instruction = 0; instruction < 6; instruction++)
        {
            Step(client, "stepIn").String("reason").Should().Be("step");
        }

        JsonObject stopped = Step(client, "stepIn");
        stopped.String("reason").Should().Be("exception");
        stopped.String("description").Should().Contain("Keeper returned with A changed");
    }

    /// <summary>
    ///  Indexed JSR adds its unsigned offset to X, wrapping at the end of the address space.
    /// </summary>
    [TestMethod]
    public void M6800IndexedCallTargetWraps()
    {
        using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(new() { ["model"] = "413A" });
        target.Load(0x0200, [0xCE, 0xFF, 0x80, 0xAD, 0xFF]); // LDX #$FF80; JSR $FF,X
        target.ProgramCounter = 0x0200;
        for (int cycle = 0; cycle < 64; cycle++)
        {
            target.StepCycle();
            if (target.IsInstructionBoundary) { break; }
        }

        target.IsInstructionBoundary.Should().BeTrue();
        target.CallAt(0x0203).Should().Be(((ushort)0x007F, 2));
        target.Load(0x0210, [0x9D, 0x50]);
        target.CallAt(0x0210).Should().BeNull("direct JSR is not an MC6800 instruction");
    }

    /// <summary>
    ///  Stepping the MC6800 retains callers across nested JSRs and removes them on RTS.
    /// </summary>
    [TestMethod]
    public void M6800SteppingTracksNestedCalls()
    {
        using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(new() { ["model"] = "413A" });
        target.Load(0x0200, [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01]); // LDS; JSR $0210; NOP
        target.Load(0x0210, [0xBD, 0x02, 0x20, 0x39]); // JSR $0220; RTS
        target.Load(0x0220, [0x39]); // RTS
        target.ProgramCounter = 0x0200;

        Advance();
        Advance();
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x0210, (ushort)0x0203);

        target.CallStack.ReturnTarget().Should().Be(((ushort)0x0206, 0x03FF));
        Advance();
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x0220, (ushort)0x0210, (ushort)0x0203);

        Advance();
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x0213, (ushort)0x0203);

        Advance();
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter).Should().Equal((ushort)0x0206);

        void Advance()
        {
            for (int cycle = 0; cycle < 64; cycle++)
            {
                target.StepCycle();
                if (target.IsInstructionBoundary) { return; }
            }

            throw new AssertFailedException("The instruction did not finish.");
        }
    }

    /// <summary>
    ///  Step out stops when deep recursion evicts its tracked caller.
    /// </summary>
    /// <param name="recursive">Whether the selected caller is itself a recursive call.</param>
    /// <param name="breakpoint">Whether a breakpoint also fires as the caller is evicted.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    [Timeout(30000)]
    public void M6800StepOutStopsWhenRecursionEvictsTheCaller(bool recursive, bool breakpoint)
    {
        string program = Path.Join(_folder, "recursive.bin");
        byte[] code = new byte[0x13];
        byte[] start = [0x8E, 0x03, 0xFF, 0xBD, 0x00, 0x10, 0x01];
        byte[] call = [0xBD, 0x00, 0x10];
        start.CopyTo(code, 0);
        call.CopyTo(code, 0x10);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["loadAddress"] = 0,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Step(client, "stepIn").String("reason").Should().Be("step");
        Step(client, "stepIn").String("reason").Should().Be("step");
        if (recursive) { Step(client, "stepIn").String("reason").Should().Be("step"); }
        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject
            {
                ["instructionReference"] = "0x0010",
                ["hitCondition"] = breakpoint ? "256" : "260"
            })
        });

        JsonObject stopped = Step(client, "stepOut");
        stopped.String("reason").Should().Be(breakpoint ? "instruction breakpoint" : "step");
        if (!breakpoint) { stopped.String("description").Should().Contain("call stack"); }
        int stack = 0x01FD - (recursive ? 2 : 0);
        client.Request("evaluate", new() { ["expression"] = "S" })
            .String("memoryReference").Should().Be($"0x{stack:X4}");
    }

    /// <summary>
    ///  Restoring S after temporary pushes keeps a call or interrupt frame for step out.
    /// </summary>
    /// <param name="frame">The frame and restoration instruction.</param>
    [TestMethod]
    [DataRow("jsr-transfer")]
    [DataRow("jsr-partial")]
    [DataRow("jsr-lds")]
    [DataRow("jsr-allocate")]
    [DataRow("jsr-spill")]
    [DataRow("swi-transfer")]
    [DataRow("swi-lds")]
    [Timeout(30000)]
    public void M6800StepOutKeepsRestoredFrame(string frame)
    {
        bool interrupt = frame.StartsWith("swi", StringComparison.Ordinal);
        string monitor = Path.Join(_folder, "stack-restore-monitor.bin");
        byte[] prom = new byte[256];
        prom[0xFA] = 0x02;
        prom[0xFB] = 0x10;
        prom[0xFE] = 0x02;
        File.WriteAllBytes(monitor, prom);

        string program = Path.Join(_folder, "stack-restore.bin");
        byte[] start = interrupt
            ? [0x8E, 0x03, 0xFF, 0x3F, 0x01]
            : [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01];

        byte[] routine = frame switch
        {
            "jsr-transfer" => [0x30, 0x36, 0x35, 0x39], // TSX; PSHA; TXS; RTS
            "jsr-partial" => [0x36, 0x30, 0x36, 0x35, 0x32, 0x39], // PSHA; TSX; PSHA; TXS; PULA; RTS
            "jsr-lds" => [0x36, 0x36, 0x8E, 0x03, 0xFD, 0x39],
            "jsr-allocate" => [0x30, 0x09, 0x35, 0x08, 0x35, 0x39],
            "jsr-spill" => [0x34, 0x34, 0x30, 0x09, 0x09, 0xFF, 0x03, 0xFC, 0xCE, 0, 0, 0xFE, 0x03, 0xFC,
                0x35, 0x08, 0x08, 0x35, 0x31, 0x31, 0x39],
            "swi-transfer" => [0x30, 0x36, 0x35, 0x3B],
            "swi-lds" => [0x36, 0x36, 0x8E, 0x03, 0xF8, 0x3B],
            _ => throw new AssertFailedException("Unexpected frame.")
        };

        byte[] code = new byte[0x10 + routine.Length];
        start.CopyTo(code, 0);
        routine.CopyTo(code, 0x10);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Step(client, "stepIn").String("reason").Should().Be("step");
        Step(client, "stepIn").String("reason").Should().Be("step");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
        JsonObject stopped = Step(client, "stepOut");
        stopped.String("reason").Should().Be("step");
        stopped.String("description").Should().BeNull();
        Pc(client).Should().Be(interrupt ? "0x0204" : "0x0206");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
    }

    /// <summary>
    ///  An interrupt handler may change X, but RTI restores the stack-derived X saved by SWI or WAI.
    /// </summary>
    /// <param name="wait">Whether an IRQ wakes WAI instead of entering through SWI.</param>
    /// <param name="replace">Whether the handler replaces the saved X value.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(false, true)]
    [DataRow(true, true)]
    [Timeout(30000)]
    public void M6800InterruptRestoresStackDerivedIndex(bool wait, bool replace)
    {
        string monitor = Path.Join(_folder, "index-interrupt-monitor.bin");
        byte[] prom = new byte[256];
        prom[0xF8] = 0x02;
        prom[0xF9] = 0x20;
        prom[0xFA] = 0x02;
        prom[0xFB] = 0x20;
        prom[0xFE] = 0x02;
        File.WriteAllBytes(monitor, prom);

        string program = Path.Join(_folder, "index-interrupt.bin");
        byte[] code = new byte[0x2A];
        byte[] start =
        [
            0x8E, 0x03, 0xFF,             // LDS #$03FF
            0x86, 0x95, 0xB7, 0xFC, 0x00, // Enable receive IRQ
            0x0E,                         // CLI
            0xBD, 0x02, 0x10,             // JSR $0210
            0x01                          // NOP
        ];

        byte[] routine =
        [
            0x30, 0x09, 0x09,                // TSX; DEX; DEX
            wait ? (byte)0x3E : (byte)0x3F, // WAI or SWI
            0x35, 0x08, 0x08, 0x35, 0x39   // TXS; INX; INX; TXS; RTS
        ];

        byte[] handler = replace
            ? [0xCE, 0x02, 0x50, 0xFF, 0x03, 0xFA, 0xB6, 0xFC, 0x01, 0x3B] // LDX #$0250; STX $03FA; LDAA $FC01; RTI
            : [0xCE, 0x02, 0x50, 0xB6, 0xFC, 0x01, 0x3B];                   // LDX #$0250; LDAA $FC01; RTI

        start.CopyTo(code, 0);
        routine.CopyTo(code, 0x10);
        handler.CopyTo(code, 0x20);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        RunUntilAddress(client, 0x0210);
        for (int step = 0; step < 4; step++) { Step(client, "stepIn").String("reason").Should().Be("step"); }
        if (wait) { RunUntilAddress(client, 0x0220, "K"); }
        else { Pc(client).Should().Be("0x0220"); }
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(3);

        Step(client, "stepOut").String("description").Should().BeNull();
        Pc(client).Should().Be("0x0214");
        JsonObject stopped = Step(client, "stepOut");
        if (replace)
        {
            stopped.String("description").Should().Contain("call stack");
            Pc(client).Should().Be("0x0215");
        }
        else
        {
            stopped.String("description").Should().BeNull();
            Pc(client).Should().Be("0x020C");
        }

        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
    }

    /// <summary>
    ///  Loading S inside an interrupt's frame is not a restoration, even if its return word is still intact.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void M6800StackRestoreMustNotPassInterruptFrameBase()
    {
        string monitor = Path.Join(_folder, "stack-overshoot-monitor.bin");
        byte[] prom = new byte[256];
        prom[0xFA] = 0x02;
        prom[0xFB] = 0x10;
        prom[0xFE] = 0x02;
        File.WriteAllBytes(monitor, prom);

        string program = Path.Join(_folder, "stack-overshoot.bin");
        byte[] code = new byte[0x16];
        byte[] start = [0x8E, 0x03, 0xFF, 0x3F, 0x01];
        byte[] handler = [0x36, 0x36, 0x8E, 0x03, 0xFA, 0x01];
        start.CopyTo(code, 0);
        handler.CopyTo(code, 0x10);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = monitor,
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Step(client, "stepIn");
        Step(client, "stepIn");
        JsonObject stopped = Step(client, "stepOut");
        stopped.String("reason").Should().Be("step");
        stopped.String("description").Should().Contain("call stack");
        Pc(client).Should().Be("0x0215");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
    }

    /// <summary>
    ///  Restoring an inner call's stack preserves its outer caller as each routine returns.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void M6800RestoredInnerFrameKeepsTheOuterCaller()
    {
        string program = Path.Join(_folder, "nested-stack-restore.bin");
        byte[] code = new byte[0x24];
        byte[] start = [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01];
        byte[] outer = [0xBD, 0x02, 0x20, 0x39];
        byte[] inner = [0x30, 0x36, 0x35, 0x39];
        start.CopyTo(code, 0);
        outer.CopyTo(code, 0x10);
        inner.CopyTo(code, 0x20);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        for (int step = 0; step < 3; step++) { Step(client, "stepIn"); }
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(3);
        Step(client, "stepOut").String("description").Should().BeNull();
        Pc(client).Should().Be("0x0213");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
        Step(client, "stepOut").String("description").Should().BeNull();
        Pc(client).Should().Be("0x0206");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
    }

    /// <summary>
    ///  Discarding an inner call's return retains the outer caller and does not interrupt an outer step out.
    /// </summary>
    /// <param name="fromOuter">Whether step out starts before the inner call.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void M6800DiscardedInnerFrameKeepsTheOuterCaller(bool fromOuter)
    {
        string program = Path.Join(_folder, "nested-stack-discard.bin");
        byte[] code = new byte[0x22];
        byte[] start = [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01];
        byte[] outer = [0x30, 0xBD, 0x02, 0x20, 0x39];
        byte[] inner = [0x35, 0x39];
        start.CopyTo(code, 0);
        outer.CopyTo(code, 0x10);
        inner.CopyTo(code, 0x20);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        for (int step = 0; step < (fromOuter ? 3 : 4); step++) { Step(client, "stepIn"); }
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(fromOuter ? 2 : 3);
        JsonObject stopped = Step(client, "stepOut");
        stopped.String("reason").Should().Be("step");
        if (!fromOuter)
        {
            stopped.String("description").Should().Contain("call stack");
            Pc(client).Should().Be("0x0221");
            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            stopped = Step(client, "stepOut");
        }

        stopped.String("reason").Should().Be("step");
        stopped.String("description").Should().BeNull();
        Pc(client).Should().Be("0x0206");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
    }

    /// <summary>
    ///  A rewritten return may still restore local stack space, but an actual stack replacement stops the step.
    /// </summary>
    /// <param name="nested">Whether an outer caller remains.</param>
    /// <param name="replace">Whether to switch stacks instead of restoring the saved one.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(false, true)]
    [Timeout(30000)]
    public void M6800StepOutAfterRewritingAndRestoringTheStack(bool nested, bool replace)
    {
        string program = Path.Join(_folder, "rewritten-stack.bin");
        byte[] code = new byte[0x30];
        byte[] start = [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01, 0x01];
        byte[] outer = [0xBD, 0x02, 0x20, 0x01, 0x01, 0x39];
        byte[] inner = replace
            ? [0x30, 0x36, 0x86, 0x07, 0xB7, 0x03, 0xFF, 0xCE, 0x03, 0x01, 0x35, 0x39]
            : [0x30, 0x36, 0x86, nested ? (byte)0x14 : (byte)0x07, 0xB7, 0x03, nested ? (byte)0xFD : (byte)0xFF, 0x35, 0x39];

        start.CopyTo(code, 0);
        if (nested) { outer.CopyTo(code, 0x10); }
        inner.CopyTo(code, nested ? 0x20 : 0x10);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        for (int step = 0; step < (nested ? 3 : 2); step++) { Step(client, "stepIn"); }
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(nested ? 3 : 2);
        JsonObject stopped = Step(client, "stepOut");
        stopped.String("reason").Should().Be("step");
        if (replace)
        {
            stopped.String("description").Should().Contain("call stack");
            Pc(client).Should().Be("0x021B");
            return;
        }

        stopped.String("description").Should().BeNull();
        Pc(client).Should().Be(nested ? "0x0214" : "0x0207");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(nested ? 2 : 1);
        if (nested)
        {
            Step(client, "stepOut").String("description").Should().BeNull();
            Pc(client).Should().Be("0x0206");
            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
        }
    }

    /// <summary>
    ///  A stack transfer or load abandons the tracked caller, whether stepped into or out of.
    /// </summary>
    /// <param name="transfer">Whether the stack is changed by TXS rather than LDS.</param>
    /// <param name="outOf">Whether to step out of the call rather than into the stack switch.</param>
    [TestMethod]
    [DataRow(true, true)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [Timeout(30000)]
    public void M6800StackSwitchForgetsTheCaller(bool transfer, bool outOf)
    {
        string program = Path.Join(_folder, "stack-switch.bin");
        byte[] code = new byte[0x14];
        byte[] start = [0x8E, 0x03, 0xFF, 0xCE, 0x02, 0x51, 0xBD, 0x02, 0x10, 0x01, 0x01];
        start.CopyTo(code, 0); // LDS #$03FF; LDX #$0251; JSR $0210; NOP; NOP
        byte[] routine = transfer ? [0x35, 0x39] : [0x8E, 0x02, 0x50, 0x39]; // TXS or LDS #$0250; RTS
        routine.CopyTo(code, 0x10);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        client.Request("writeMemory", new()
        {
            ["memoryReference"] = "0x0251", ["data"] = Convert.ToBase64String([0x02, 0x09])
        });

        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x020A" })
        });

        for (int step = 0; step < 3; step++) { Step(client, "stepIn").String("reason").Should().Be("step"); }
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
        JsonObject stopped = Step(client, outOf ? "stepOut" : "stepIn");
        stopped.String("reason").Should().Be("step");
        if (outOf) { stopped.String("description").Should().Contain("call stack"); }
        Pc(client).Should().Be(transfer ? "0x0211" : "0x0213");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
    }

    /// <summary>
    ///  Replacing X or its saved memory value makes a later TXS a stack switch, not a local allocation.
    /// </summary>
    /// <param name="spill">Whether the replacement is made in a spilled word.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(30000)]
    public void M6800ReplacedStackIndexStartsANewStack(bool spill)
    {
        string program = Path.Join(_folder, "replaced-stack-index.bin");
        byte[] start = [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01];
        byte[] routine = spill
            ? [0x34, 0x34, 0x30, 0x09, 0x09, 0xFF, 0x03, 0xFC, 0xCE, 0x03, 0xE0, 0xFF, 0x03, 0xFC,
                0xCE, 0, 0, 0xFE, 0x03, 0xFC, 0x35, 0x39]
            : [0x30, 0xCE, 0x03, 0xE0, 0x35, 0x39];

        byte[] code = new byte[0x10 + routine.Length];
        start.CopyTo(code, 0);
        routine.CopyTo(code, 0x10);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Step(client, "stepIn");
        Step(client, "stepIn");
        JsonObject stopped = Step(client, "stepOut");
        stopped.String("description").Should().Contain("call stack");
        Pc(client).Should().Be(spill ? "0x0225" : "0x0215");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
    }

    /// <summary>
    ///  A TSX/TXS pair that leaves S unchanged keeps the caller for a subsequent step out.
    /// </summary>
    [TestMethod]
    public void M6800TransferToTheSameStackKeepsTheCaller()
    {
        string program = Path.Join(_folder, "same-stack.bin");
        byte[] code = new byte[0x13];
        byte[] start = [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01]; // LDS #$03FF; JSR $0210; NOP
        start.CopyTo(code, 0);
        code[0x10] = 0x30; // TSX
        code[0x11] = 0x35; // TXS
        code[0x12] = 0x39; // RTS
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        for (int step = 0; step < 4; step++) { Step(client, "stepIn").String("reason").Should().Be("step"); }
        Pc(client).Should().Be("0x0212");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
        Step(client, "stepOut").String("reason").Should().Be("step");
        Pc(client).Should().Be("0x0206");
    }

    /// <summary>
    ///  Loading the current S does not discard the caller during step out.
    /// </summary>
    [TestMethod]
    public void M6800StepOutKeepsTheCallerWhenLdsLeavesTheStackUnchanged()
    {
        string program = Path.Join(_folder, "same-lds-stack.bin");
        byte[] code = new byte[0x14];
        byte[] start = [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01]; // LDS #$03FF; JSR $0210; NOP
        start.CopyTo(code, 0);
        byte[] routine = [0x8E, 0x03, 0xFD, 0x39]; // LDS #$03FD; RTS
        routine.CopyTo(code, 0x10);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Step(client, "stepIn").String("reason").Should().Be("step");
        Step(client, "stepIn").String("reason").Should().Be("step");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
        JsonObject stopped = Step(client, "stepOut");
        stopped.String("reason").Should().Be("step");
        stopped.String("description").Should().BeNull();
        Pc(client).Should().Be("0x0206");
    }

    /// <summary>
    ///  Rewriting a return address to skip inline data does not turn a step out into a stack-switch stop.
    /// </summary>
    [TestMethod]
    public void M6800StepOutFollowsARewrittenReturnAddress()
    {
        string program = Path.Join(_folder, "rewritten-return.bin");
        byte[] code = new byte[0x16];
        byte[] start = [0x8E, 0x03, 0xFF, 0xBD, 0x02, 0x10, 0x01, 0x01]; // LDS #$03FF; JSR $0210; NOPs
        start.CopyTo(code, 0);
        byte[] routine = [0xC6, 0x07, 0xF7, 0x03, 0xFF, 0x39]; // LDAB #$07; STAB $03FF; RTS
        routine.CopyTo(code, 0x10);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Step(client, "stepIn").String("reason").Should().Be("step");
        Step(client, "stepIn").String("reason").Should().Be("step");
        JsonObject stopped = Step(client, "stepOut");
        stopped.String("reason").Should().Be("step");
        stopped.String("description").Should().BeNull();
        Pc(client).Should().Be("0x0207");
    }

    /// <summary>
    ///  The shared step-out behavior also stops at a 6502 stack switch.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void M6502StepOutStopsAtAStackSwitch()
    {
        string program = Path.Join(_folder, "6502-stack-switch.bin");
        byte[] code = new byte[0x14];
        byte[] start = [0xA2, 0xFF, 0x9A, 0x20, 0x10, 0x02, 0xEA, 0xEA]; // LDX #$FF; TXS; JSR $0210; NOPs
        start.CopyTo(code, 0);
        byte[] routine = [0xA2, 0xE0, 0x9A, 0x60]; // LDX #$E0; TXS; RTS
        routine.CopyTo(code, 0x10);
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        client.Request("writeMemory", new()
        {
            ["memoryReference"] = "0x01E1", ["data"] = Convert.ToBase64String([0x05, 0x02])
        });

        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0207" })
        });

        for (int step = 0; step < 3; step++) { Step(client, "stepIn").String("reason").Should().Be("step"); }
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
        JsonObject stopped = Step(client, "stepOut");
        stopped.String("reason").Should().Be("step");
        stopped.String("description").Should().Contain("call stack");
        Pc(client).Should().Be("0x0213");
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(1);
    }

    /// <summary>
    ///  A call whose stack writes overwrite its opcode is still tracked for step-over and step-out.
    /// </summary>
    /// <param name="over">Whether to step over the call rather than into and out of it.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    [Timeout(30000)]
    public void M6800StepsThroughSelfOverwritingCall(bool over)
    {
        string program = Path.Join(_folder, "overwritten-call.bin");
        byte[] code = new byte[0x11];
        byte[] start = [0x8E, 0x02, 0x03, 0xBD, 0x02, 0x10, 0x01]; // LDS #$0203; JSR $0210; NOP
        start.CopyTo(code, 0);
        code[0x10] = 0x39; // RTS
        File.WriteAllBytes(program, code);

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["program"] = program,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Step(client, "stepIn").String("reason").Should().Be("step");
        if (over)
        {
            Step(client, "next").String("reason").Should().Be("step");
        }
        else
        {
            Step(client, "stepIn").String("reason").Should().Be("step");
            Pc(client).Should().Be("0x0210");
            client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames").Should().Be(2);
            Step(client, "stepOut").String("reason").Should().Be("step");
        }

        Pc(client).Should().Be("0x0206");
    }

    /// <summary>
    ///  Each MC6800 call form is identified from the fetched opcode, even when its stack frame overwrites that byte.
    /// </summary>
    /// <param name="code">The call instruction.</param>
    /// <param name="destination">The entry address.</param>
    [TestMethod]
    [DataRow(new byte[] { 0x8D, 0x0E }, 0x0210)]       // BSR
    [DataRow(new byte[] { 0xAD, 0x10 }, 0x0210)]       // JSR indexed
    [DataRow(new byte[] { 0xBD, 0x02, 0x10 }, 0x0210)] // JSR extended
    [DataRow(new byte[] { 0x3F }, 0x0210)]             // SWI
    public void M6800TracksSelfOverwritingCallForms(byte[] code, int destination)
    {
        byte[] prom = new byte[256];
        prom[0xFA] = 0x02;
        prom[0xFB] = 0x10;
        prom[0xFE] = 0x02;
        Osi400M6800Machine machine = new(new(), new(prom));
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        M6800Registers registers = machine.Processor.Registers;
        registers.S = 0x0200;
        registers.X = 0x0200;
        machine.Processor.Registers = registers;
        machine.Bus.Load(0x0200, code);
        using Osi400M6800DebugTarget target = new(machine, "", "", 0xFF00, new Dictionary<string, long>());

        for (int cycle = 0; cycle < 64; cycle++)
        {
            target.StepCycle();
            if (target.IsInstructionBoundary) { break; }
        }

        target.ProgramCounter.Should().Be((ushort)destination);
        target.Peek(0x0200).Should().NotBe(code[0], "the pushed return address overwrote the opcode");
        target.CallStack.ReturnTarget().Should().Be(((ushort)(0x0200 + code.Length), 0x0200));
        target.CallStack.Frames(target.Frame).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)destination, (ushort)0x0200);
    }

    /// <summary>
    ///  A binary launch runs the monitor first, so a program can send a byte through the initialized ACIA.
    /// </summary>
    [TestMethod]
    public void ProgramLaunchInitializesSerialBeforeEntry()
    {
        string program = Path.Join(_folder, "output.bin");
        File.WriteAllBytes(program, [0xA9, (byte)'Q', 0x8D, 0x01, 0xFC, 0x4C, 0x05, 0x02]);
        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new() { ["machine"] = "osi400", ["program"] = program, ["stopOnEntry"] = true });
        RunUntil(client, "Q");
        Read(client, "0x0200", 2).Should().Equal(0xA9, (byte)'Q');
    }

    /// <summary>
    ///  Supplied PROMs are loaded exactly, including the upper reset vector; mismatched firmware gets no source map.
    /// </summary>
    [TestMethod]
    public void SuppliedPromsAndSourceMapsFollowTheirBytes()
    {
        string monitorSource = Path.Join(Osi400SdkModules.RomDirectory, Osi400SdkModules.MonitorSource);
        byte[] replacement = Osi400SdkModules.AssembleMonitor(monitorSource).Sections[0].Bytes.ToArray();
        string lower = Path.Join(_folder, "lower.bin");
        string upper = Path.Join(_folder, "upper.bin");
        byte[] different = [.. replacement];
        different[0] ^= 0x01;
        byte[] upperBytes = Enumerable.Repeat((byte)0xEA, 256).ToArray();
        upperBytes[0xFC] = 0x00;
        upperBytes[0xFD] = 0xFF;
        File.WriteAllBytes(lower, different);
        File.WriteAllBytes(upper, upperBytes);

        JsonObject options = new() { ["monitor"] = "replacement", ["monitorRom"] = lower, ["upperRom"] = upper };
        using Osi400DebugTarget target = Osi400DebugTarget.Launch(options);
        target.ProgramCounter.Should().Be(0xFF00);
        target.Peek(0xFE00).Should().Be(different[0]);
        target.Peek(0xFF00).Should().Be(0xEA);
        target.ReadArea(0xFF00).Should().Be(Osi400MemoryArea.UpperProm);
        target.Hardware().Single(row => row.Id == "memory").Value.Should().Be("1 KB RAM, 512 bytes of PROM");
        target.CanPoke(0xFE00).Should().BeFalse();
        DebugInfo noSource = new();
        target.AddSdkModules(noSource, directory: null);
        noSource.Modules.Should().BeEmpty();

        File.WriteAllBytes(lower, replacement);
        using Osi400DebugTarget matching = Osi400DebugTarget.Launch(new()
        {
            ["monitor"] = "replacement",
            ["monitorRom"] = lower
        });

        DebugInfo source = new();
        matching.AddSdkModules(source, directory: null);
        source.Modules.Should().ContainSingle("the supplied bytes match the replacement source");
    }

    /// <summary>
    ///  A matching 68A2 in a separate upper PROM has active source positions and source breakpoints.
    /// </summary>
    [TestMethod]
    public void M6800SourceMapFollowsTheMatchingUpperProm()
    {
        string source = Path.Join(Osi400SdkModules.OsiRomDirectory, Osi400SdkModules.Monitor68ASource);
        byte[] image = Osi400SdkModules.AssembleMonitor(source, "M6800", 0xFF00, new Dictionary<string, long>())
            .Sections[0].Bytes.ToArray();

        string lower = Path.Join(_folder, "lower-6800.bin");
        string upper = Path.Join(_folder, "upper-6800.bin");
        File.WriteAllBytes(lower, new byte[256]);
        File.WriteAllBytes(upper, image);
        JsonObject options = new()
        {
            ["machine"] = "osi400",
            ["model"] = "413A",
            ["monitorRom"] = lower,
            ["upperRom"] = upper,
            ["stopOnEntry"] = true
        };

        using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(options);
        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        DebugPosition position = debug.Position(target, target.ProgramCounter)
            ?? throw new AssertFailedException("The upper PROM's monitor source is not active.");

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", options);
        JsonObject set = client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = position.Chain[0].Path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = position.Chain[0].Line })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped");
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
        (trace["stackFrames"]?[0]?["source"]?["path"]?.GetValue<string>()).Should().Be(position.Chain[0].Path);

        File.WriteAllBytes(lower, image);
        image[0] ^= 0x01;
        File.WriteAllBytes(upper, image);
        using IOsi400DebugTarget mismatched = Osi400DebugTargetFactory.Launch(options);
        DebugInfo noSource = new();
        mismatched.AddSdkModules(noSource, directory: null);
        noSource.Modules.Should().BeEmpty("the selected upper PROM no longer matches the source");
    }

    /// <summary>
    ///  Missing or malformed PROMs and invalid serial settings are rejected instead of selecting another firmware.
    /// </summary>
    [TestMethod]
    public void InvalidLaunchOptionsFail()
    {
        string shortProm = Path.Join(_folder, "short.bin");
        string emptyProm = Path.Join(_folder, "empty.bin");
        File.WriteAllBytes(shortProm, new byte[255]);
        File.WriteAllBytes(emptyProm, []);
        Action missing = () => Osi400DebugTarget.Launch(new() { ["monitorRom"] = Path.Join(_folder, "missing.bin") });
        Action shortMonitor = () => Osi400DebugTarget.Launch(new() { ["monitorRom"] = shortProm });
        Action shortUpper = () => Osi400DebugTarget.Launch(new() { ["upperRom"] = shortProm });
        Action emptyUpper = () => Osi400DebugTarget.Launch(new() { ["upperRom"] = emptyProm });
        Action baud = () => Osi400DebugTarget.Launch(new() { ["baudRate"] = 0 });
        Action model = () =>
        {
            using IOsi400DebugTarget target = Osi400DebugTargetFactory.Launch(new() { ["model"] = "other" });
        };

        missing.Should().Throw<FileNotFoundException>();
        shortMonitor.Should().Throw<ArgumentException>().WithMessage("*256*");
        shortUpper.Should().Throw<ArgumentException>().WithMessage("*256*");
        emptyUpper.Should().Throw<ArgumentException>().WithMessage("*256*");
        baud.Should().Throw<ArgumentException>().WithMessage("*baudRate*");
        model.Should().Throw<ArgumentException>().WithMessage("*model*");

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", new() { ["machine"] = "osi400", ["upperRom"] = emptyProm }).Should().Contain("256");
    }

    /// <summary>
    ///  A source cannot load two sections into the same physical RAM through different mirrors.
    /// </summary>
    /// <param name="model">The processor board to launch.</param>
    [TestMethod]
    [DataRow("412A")]
    [DataRow("413A")]
    public void SourceLaunchRejectsAliasedSections(string model)
    {
        string source = Path.Join(_folder, "main.s");
        string linker = Path.Join(_folder, "link.cfg");
        File.WriteAllText(source, ".section CODE\n    .byte $11\n.section DATA\n    .byte $22\n");
        File.WriteAllText(linker, """
            MEMORY { FIRST: start=$0200, size=1, file=%O; SECOND: start=$0600, size=1, file=%O; }
            SEGMENTS { CODE: load=FIRST, type=ro; DATA: load=SECOND, type=rw; }
            """);

        JsonObject launch = new()
        {
            ["machine"] = "osi400",
            ["model"] = model,
            ["source"] = source,
            ["linkerConfiguration"] = linker,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        };

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", launch).Should().Contain("physical RAM");

        File.WriteAllText(linker, """
            MEMORY { FIRST: start=$0200, size=1, file=%O; SECOND: start=$0201, size=1, file=%O; }
            SEGMENTS { CODE: load=FIRST, type=ro; DATA: load=SECOND, type=rw; }
            """);

        Launch(client, launch);
        Read(client, "0x0200", 2).Should().Equal(0x11, 0x22);
    }

    /// <summary>
    ///  An explicitly fixed output section reserves its padding, unlike a trimmed section.
    /// </summary>
    /// <param name="model">The processor board to launch.</param>
    [TestMethod]
    [DataRow("412A")]
    [DataRow("413A")]
    public void SourceLaunchChecksFixedSectionPaddingForAliases(string model)
    {
        string source = Path.Join(_folder, "main.s");
        JsonObject launch = new()
        {
            ["machine"] = "osi400",
            ["model"] = model,
            ["source"] = source,
            ["loadAddress"] = 0x8000,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        };

        using DapTestClient client = new();
        client.Request("initialize", []);
        File.WriteAllText(source, """
            .section CODE, $0300, 4, $AA
                .byte $22
            .section DATA, $0701, 1
                .byte $33
            """);

        client.Fails("launch", launch).Should().Contain("physical RAM");

        File.WriteAllText(source, """
            .section CODE, $0300, 4, $AA
            .section DATA, $0703, 1
                .byte $33
            """);

        client.Fails("launch", launch).Should().Contain("physical RAM");

        File.WriteAllText(source, """
            .section CODE, $0300, 4, $AA, 1
                .byte $22
            .section DATA, $0701, 1
                .byte $33
            """);

        Launch(client, launch);
        Read(client, "0x0300", 2).Should().Equal(0x22, 0x33);

        File.WriteAllText(source, """
            .section CODE, $0300, 4, $AA
                .byte $22
            .section DATA, $0704, 1
                .byte $33
            """);

        Launch(client, launch);
        Read(client, "0x0300", 5).Should().Equal(0x22, 0xAA, 0xAA, 0xAA, 0x33);
    }

    /// <summary>
    ///  No-output storage must also occupy distinct physical RAM, without being initialized by the loader.
    /// </summary>
    /// <param name="model">The processor board to launch.</param>
    [TestMethod]
    [DataRow("412A")]
    [DataRow("413A")]
    public void SourceLaunchRejectsAliasedOrNonRamBss(string model)
    {
        string source = Path.Join(_folder, "main.s");
        string linker = Path.Join(_folder, "link.cfg");
        File.WriteAllText(source, ".section CODE\n    .byte $11\n.section BSS\n    .res 1\n");
        JsonObject launch = new()
        {
            ["machine"] = "osi400",
            ["model"] = model,
            ["source"] = source,
            ["linkerConfiguration"] = linker,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        };

        using DapTestClient client = new();
        client.Request("initialize", []);
        foreach (string address in new[] { "$0600", "$FC00" })
        {
            File.WriteAllText(linker, $$"""
                MEMORY { FIRST: start=$0200, size=1, file=%O; SECOND: start={{address}}, size=1, file=""; }
                SEGMENTS { CODE: load=FIRST, type=ro; BSS: load=SECOND, type=bss; }
                """);

            client.Fails("launch", launch).Should().Contain(address == "$0600" ? "physical RAM" : "not RAM");
        }

        File.WriteAllText(linker, """
            MEMORY { FIRST: start=$0200, size=1, file=%O; SECOND: start=$0201, size=1, file=""; }
            SEGMENTS { CODE: load=FIRST, type=ro; BSS: load=SECOND, type=bss; }
            """);

        Launch(client, launch);
        Read(client, "0x0200", 2).Should().Equal(0x11, 0x00);

        File.WriteAllText(linker, """
            MEMORY { FIRST: start=$0200, size=1, file=%O; SECOND: start=$0208, size=1, file=""; }
            SEGMENTS { CODE: load=FIRST, type=ro; BSS: load=SECOND, type=bss; }
            """);

        foreach (string address in new[] { "$0600", "$FC00" })
        {
            File.WriteAllText(source, $".section CODE\n    .byte $11\n.section BSS\n    .logicalorg {address}\n    .res 1\n");
            client.Fails("launch", launch).Should().Contain(address == "$0600" ? "physical RAM" : "not RAM");
        }

        File.WriteAllText(source, """
            .section CODE
                .byte $11
            .section BSS
                .dum $FC00
                .res 1
                .dend
                .logicalorg $0210
                .res 1
            """);

        Launch(client, launch);
        Read(client, "0x0200", 1).Should().Equal(0x11);

        File.WriteAllText(source, ".section CODE\n    .byte $11\n.section ZP\n    .res 1\n");
        File.WriteAllText(linker, """
            MEMORY { FIRST: start=$0400, size=1, file=%O; ZERO: start=$0000, size=1, file=""; }
            SEGMENTS { CODE: load=FIRST, type=ro; ZP: load=ZERO, type=zp; }
            """);

        client.Fails("launch", launch).Should().Contain("physical RAM");
    }

    /// <summary>
    ///  A relocated BSS retains its declared section extent as well as its logical storage addresses.
    /// </summary>
    /// <param name="model">The processor board to launch.</param>
    [TestMethod]
    [DataRow("412A")]
    [DataRow("413A")]
    public void SourceLaunchChecksRelocatedBssSectionExtent(string model)
    {
        string source = Path.Join(_folder, "main.s");
        string linker = Path.Join(_folder, "link.cfg");
        File.WriteAllText(source, """
            .section CODE
                .byte $11
            .section BSS
                .res 1
                .logicalorg $0300
                .res 1
            """);

        File.WriteAllText(linker, """
            MEMORY { FIRST: start=$0601, size=1, file=%O; SECOND: start=$0200, size=2, file=""; }
            SEGMENTS { CODE: load=FIRST, type=ro; BSS: load=SECOND, type=bss; }
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", new()
        {
            ["machine"] = "osi400",
            ["model"] = model,
            ["source"] = source,
            ["linkerConfiguration"] = linker,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        }).Should().Contain("physical RAM");
    }

    /// <summary>
    ///  Reusing a logical BSS address is allowed, but a second address mirroring it is not.
    /// </summary>
    /// <param name="model">The processor board to launch.</param>
    [TestMethod]
    [DataRow("412A")]
    [DataRow("413A")]
    public void SourceLaunchDistinguishesBssOverlaysFromMirrors(string model)
    {
        string source = Path.Join(_folder, "main.s");
        string linker = Path.Join(_folder, "link.cfg");
        File.WriteAllText(linker, """
            MEMORY { FIRST: start=$0200, size=1, file=%O; SECOND: start=$0300, size=2, file=""; }
            SEGMENTS { CODE: load=FIRST, type=ro; BSS: load=SECOND, type=bss; }
            """);

        JsonObject launch = new()
        {
            ["machine"] = "osi400",
            ["model"] = model,
            ["source"] = source,
            ["linkerConfiguration"] = linker,
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        };

        using DapTestClient client = new();
        client.Request("initialize", []);
        File.WriteAllText(source, ".section CODE\n    .byte $11\n.section BSS\n    .res 1\n    .logicalorg $0300\n    .res 1\n");
        Launch(client, launch);
        Read(client, "0x0200", 1).Should().Equal(0x11);

        File.WriteAllText(source, ".section CODE\n    .byte $11\n.section BSS\n    .res 1\n    .logicalorg $0700\n    .res 1\n");
        client.Fails("launch", launch).Should().Contain("physical RAM");
    }

    /// <summary>
    ///  A project's overridden memory map cannot make mirrored addresses into additional physical RAM.
    /// </summary>
    /// <param name="machine">The project machine variant.</param>
    /// <param name="cpu">The project CPU.</param>
    [TestMethod]
    [DataRow("osi400", "6502")]
    [DataRow("osi400-413a", "6800")]
    public void ProjectLaunchRejectsAliasedSections(string machine, string cpu)
    {
        string project = Path.Join(_folder, "retrocore.json");
        File.WriteAllText(project, $$"""
            { "sdk": "1", "cpu": "{{cpu}}", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare",
                "linkerConfiguration": "link.cfg",
                "memoryMap": { "free": [{ "start": "$0200", "end": "$0600" }] } } } }
            """);

        File.WriteAllText(Path.Join(_folder, "main.s"), ".section CODE\n    .res $400\n.section DATA\n    .byte $22\n");
        File.WriteAllText(Path.Join(_folder, "link.cfg"), """
            MEMORY { FIRST: start=$0200, size=$0400, file=%O; SECOND: start=$0600, size=1, file=%O; }
            SEGMENTS { CODE: load=FIRST, type=ro; DATA: load=SECOND, type=rw; }
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", new()
        {
            ["project"] = project,
            ["target"] = "t",
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        }).Should().Contain("physical RAM");
    }

    /// <summary>
    ///  Project launches reject no-output storage that aliases another section through a RAM mirror.
    /// </summary>
    /// <param name="machine">The project machine variant.</param>
    /// <param name="cpu">The project CPU.</param>
    [TestMethod]
    [DataRow("osi400", "6502")]
    [DataRow("osi400-413a", "6800")]
    public void ProjectLaunchRejectsAliasedBss(string machine, string cpu)
    {
        string project = Path.Join(_folder, "retrocore.json");
        File.WriteAllText(project, $$"""
            { "sdk": "1", "cpu": "{{cpu}}", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare",
                "linkerConfiguration": "link.cfg",
                "memoryMap": { "free": [{ "start": "$0200", "end": "$0600" }] } } } }
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        foreach (bool relocated in new[] { false, true })
        {
            string logical = relocated ? "    .logicalorg $0600\n" : "";
            string address = relocated ? "$0208" : "$0600";
            File.WriteAllText(Path.Join(_folder, "main.s"), $".section CODE\n    .byte $11\n.section BSS\n{logical}    .res 1\n");
            File.WriteAllText(Path.Join(_folder, "link.cfg"), $$"""
                MEMORY { FIRST: start=$0200, size=1, file=%O; SECOND: start={{address}}, size=1, file=""; }
                SEGMENTS { CODE: load=FIRST, type=ro; BSS: load=SECOND, type=bss; }
                """);

            client.Fails("launch", new()
            {
                ["project"] = project,
                ["target"] = "t",
                ["bootSeconds"] = 0,
                ["stopOnEntry"] = true
            }).Should().Contain("physical RAM");
        }
    }

    /// <summary>
    ///  Relocated storage must respect the project's reserved map, while dummy definitions and overrides remain usable.
    /// </summary>
    /// <param name="machine">The project machine variant.</param>
    /// <param name="cpu">The project CPU.</param>
    /// <param name="reserved">An address the board's default map reserves.</param>
    [TestMethod]
    [DataRow("osi400", "6502", "$01FE")]
    [DataRow("osi400-413a", "6800", "$03FF")]
    public void ProjectChecksRelocatedBssAgainstItsMemoryMap(string machine, string cpu, string reserved)
    {
        string project = Path.Join(_folder, "retrocore.json");
        string source = Path.Join(_folder, "main.s");
        File.WriteAllText(project, $$"""
            { "sdk": "1", "cpu": "{{cpu}}", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare" } } }
            """);

        File.WriteAllText(source, $".section CODE\n    .byte $11\n.section BSS\n    .logicalorg {reserved}\n    .res 1\n");
        Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        build.Should().Throw<ProjectException>().WithMessage("*overlaps*");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = new()
        {
            ["project"] = project,
            ["target"] = "t",
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        };

        client.Fails("launch", launch).Should().Contain("overlaps");

        File.WriteAllText(source, $".section CODE\n    .byte $11\n.section BSS\n    .dum {reserved}\n    .res 1\n    .dend\n    .res 1\n");
        Launch(client, launch);

        File.WriteAllText(source, $".section CODE\n    .byte $11\n.section BSS\n    .logicalorg {reserved}\n    .res 1\n");
        File.WriteAllText(project, $$"""
            { "sdk": "1", "cpu": "{{cpu}}", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare",
                "memoryMap": { "free": [{ "start": "{{reserved}}", "end": "{{reserved}}" }] } } } }
            """);

        Launch(client, launch);
    }

    /// <summary>
    ///  A project binary, map and launch agree on explicitly retained section padding.
    /// </summary>
    /// <param name="machine">The project machine variant.</param>
    /// <param name="cpu">The project CPU.</param>
    /// <param name="layout">A single, adjacent, empty, or trimmed section layout.</param>
    [TestMethod]
    [DataRow("osi400", "6502", 0)]
    [DataRow("osi400", "6502", 1)]
    [DataRow("osi400", "6502", 2)]
    [DataRow("osi400", "6502", 3)]
    [DataRow("osi400-413a", "6800", 0)]
    [DataRow("osi400-413a", "6800", 1)]
    [DataRow("osi400-413a", "6800", 2)]
    [DataRow("osi400-413a", "6800", 3)]
    public void ProjectBuildAndLaunchUseTheSameSectionPadding(string machine, string cpu, int layout)
    {
        string project = Path.Join(_folder, "retrocore.json");
        File.WriteAllText(project, $$"""
            { "sdk": "1", "cpu": "{{cpu}}", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare" } } }
            """);

        string source = layout switch
        {
            0 => ".section Part1, $0200, 4, $AA\n    .byte $22\n",
            1 => ".section Part1, $0200, 4, $AA\n    .byte $22\n.section Part2, $0204, 1\n    .byte $33\n",
            2 => ".section Part1, $0200, 4, $AA\n",
            3 => ".section Part1, $0200, 4, $AA, 1\n    .byte $22\n.section Part2, $0201, 1\n    .byte $33\n",
            _ => throw new ArgumentOutOfRangeException(nameof(layout))
        };

        byte[] expected = layout switch
        {
            0 => [0x22, 0xAA, 0xAA, 0xAA],
            1 => [0x22, 0xAA, 0xAA, 0xAA, 0x33],
            2 => [0xAA, 0xAA, 0xAA, 0xAA],
            3 => [0x22, 0x33],
            _ => throw new ArgumentOutOfRangeException(nameof(layout))
        };

        File.WriteAllText(Path.Join(_folder, "main.s"), source);
        TargetBuild build = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        File.ReadAllBytes(build.Binary).Should().Equal(expected);
        string span = layout == 3 ? "$0200-$0200" : "$0200-$0203";
        File.ReadAllLines(build.MapFile).Should().Contain(
            line => line.Contains("Part1", StringComparison.Ordinal) && line.Contains(span, StringComparison.Ordinal));

        using DapTestClient client = new();
        client.Request("initialize", []);
        Launch(client, new()
        {
            ["project"] = project,
            ["target"] = "t",
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        Read(client, "0x0200", expected.Length).Should().Equal(expected);
    }

    /// <summary>
    ///  A bare project gets the 6502 header and a map that keeps the monitor's zero page and mirrored RAM out of use.
    /// </summary>
    [TestMethod]
    public void BareProjectUsesThePhysicalRamMap()
    {
        File.WriteAllText(Path.Join(_folder, "retrocore.json"), """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "osi400", "environment": "bare" } } }
            """);

        string source = Path.Join(_folder, "main.s");
        File.WriteAllText(source, ".include <machine.inc>\n    lda SerialStatus\n    rts\n");
        ProjectTarget target = RetrocoreProject.Load(_folder).Target("t");
        TargetBuild build = ProjectBuild.Build(target);
        build.Map?.Load.Should().Be(0x0200);
        target.Symbols()["RC_RAM_KB"].Should().Be(1);
        File.ReadAllBytes(build.Binary).Should().Equal(0xAD, 0x00, 0xFC, 0x60);

        File.WriteAllText(source, ".repeat 513\n    .byte $EA\n.endrepeat\n");
        Action tooLarge = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        tooLarge.Should().Throw<ProjectException>();
    }

    /// <summary>
    ///  The 413A's bare project builds for the 6800, keeps the monitor's mirrored workspace reserved and launches as
    ///  the 6800 board.
    /// </summary>
    [TestMethod]
    public void M6800BareProjectUsesItsOwnCpuAndMemoryMap()
    {
        File.WriteAllText(Path.Join(_folder, "retrocore.json"), """
            { "sdk": "1", "cpu": "6800", "sources": ["main.s"],
              "targets": { "t": { "machine": "osi400-413a", "environment": "bare" } } }
            """);

        string source = Path.Join(_folder, "main.s");
        File.WriteAllText(source, "    ldaa #$42\n    staa $0200\n");
        ProjectTarget target = RetrocoreProject.Load(_folder).Target("t");
        TargetBuild build = ProjectBuild.Build(target);
        build.Map?.Load.Should().Be(0x0200);
        build.Map?.Reserved.Should().Contain(area => area.Start == 0x0300 && area.End == 0x03FF);
        File.ReadAllBytes(build.Binary).Should().Equal(0x86, 0x42, 0xB7, 0x02, 0x00);

        JsonObject launch = ProjectLaunch.Prepare(new()
        {
            ["project"] = Path.Join(_folder, "retrocore.json"),
            ["target"] = "t"
        }).Arguments;

        launch.String("machine").Should().Be("osi400");
        launch.String("model").Should().Be("413A");
        using IOsi400DebugTarget launched = Osi400DebugTargetFactory.Launch(launch);
        launched.Cpu.Should().Be("M6800");
    }

    private string WaitingMonitor()
    {
        string path = Path.Join(_folder, "wait.bin");
        byte[] image = new byte[256];
        image[0] = 0x3E; // WAI
        image[0xFE] = 0xFF;
        File.WriteAllBytes(path, image);
        return path;
    }

    private static void Launch(DapTestClient client, JsonObject options)
    {
        client.Request("launch", options);
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
    }

    private static void RunUntil(DapTestClient client, string text, string? input = null)
    {
        JsonObject request = new()
        {
            ["stopOn"] = new JsonObject { ["kind"] = "screenContains", ["contains"] = text },
            ["maxCycles"] = 1_000_000
        };

        if (input is not null) { request["input"] = new JsonObject { ["text"] = input, ["backend"] = "physical" }; }
        client.Request("retro/runUntil", request);
        JsonObject result = client.Event("retro/run/result");
        string? outcome = result.String("outcome");
        if (outcome != "matched")
        {
            JsonArray rows = client.Request("retro/text", [])["rows"] as JsonArray ?? [];
            throw new AssertFailedException($"{outcome}; terminal:\n{string.Join("\n", rows.Select(row => row?.GetValue<string>() ?? ""))}");
        }

        client.Event("stopped").String("reason").Should().Be("pause");
    }

    private static void RunUntilAddress(DapTestClient client, int address, string? input = null)
    {
        JsonObject request = new()
        {
            ["stopOn"] = new JsonObject { ["kind"] = "instruction", ["address"] = address },
            ["maxCycles"] = 100_000
        };

        if (input is not null) { request["input"] = new JsonObject { ["text"] = input, ["backend"] = "physical" }; }
        client.Request("retro/runUntil", request);
        client.Event("retro/run/result").String("outcome").Should().Be("matched");
        client.Event("stopped").String("reason").Should().Be("pause");
    }

    private static JsonObject Step(DapTestClient client, string command)
    {
        client.Request(command, new() { ["threadId"] = 1, ["granularity"] = "instruction" });
        return client.Event("stopped");
    }

    private static string Pc(DapTestClient client) =>
        client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference")
            ?? throw new AssertFailedException("PC has no memory reference.");

    private static byte[] Read(DapTestClient client, string address, int count)
    {
        JsonObject request = new() { ["memoryReference"] = address, ["count"] = count };
        string data = client.Request("readMemory", request).String("data") ?? throw new AssertFailedException("No memory data.");
        return Convert.FromBase64String(data);
    }
}
