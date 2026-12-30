// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Atari;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  ANTIC's cycle timing against the Altirra Hardware Reference Manual and Atari's Hardware Manual: <c>WSYNC</c>, the
///  NMI's arrival, <c>VCOUNT</c> and the DMA a Graphics 0 frame takes.
/// </summary>
/// <remarks>
///  <para>
///   The tests run programs from <c>$2000</c>, using synthetic ROMs where possible. The Graphics 0 frame test counts
///   the DMA of the OS's own screen.
///  </para>
/// </remarks>
[TestClass]
public class AtariTimingTests
{
    private static AtariMachine Synthetic(AtariVideoStandard standard = AtariVideoStandard.Ntsc)
    {
        byte[] image = new byte[AtariRoms.Size];
        image[0xFFFD - AtariRoms.Base] = 0x20;
        AtariMachine machine = new(new AtariRoms(image), standard: standard);
        machine.Bus.Poke(0x2000, 0x4C);
        machine.Bus.Poke(0x2001, 0x00);
        machine.Bus.Poke(0x2002, 0x20);
        for (int i = 0; i < 7; i++) { machine.StepCycle(); }
        return machine;
    }

    private static DebugSession Session(IDebugTarget target)
    {
        DebugSession session = new();
        (typeof(DebugSession).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic) ?? throw new AssertFailedException("No target field."))
            .SetValue(session, target);

        return session;
    }

    private static object? Invoke(DebugSession session, string name, params object[] args) =>
        (typeof(DebugSession).GetMethod(name, BindingFlags.Instance | BindingFlags.NonPublic) ?? throw new AssertFailedException($"No {name} method."))
            .Invoke(session, args);

    /// <summary>
    ///  Both host paths use the target's machine clock, even when ANTIC takes cycles from the processor.
    /// </summary>
    /// <param name="standard">The video standard.</param>
    /// <param name="display">Whether a text display list adds DMA to refresh.</param>
    [TestMethod]
    [DataRow(AtariVideoStandard.Ntsc, false)]
    [DataRow(AtariVideoStandard.Ntsc, true)]
    [DataRow(AtariVideoStandard.Pal, false)]
    [DataRow(AtariVideoStandard.Pal, true)]
    public void TargetClockCountsDmaInBothRunAndStep(AtariVideoStandard standard, bool display)
    {
        AtariMachine machine = Synthetic(standard);
        if (display)
        {
            ushort address = 0x3000;
            foreach (byte value in (byte[])[0x70, 0x70, 0x70, 0x42, 0x00, 0x40]) { machine.Bus.Poke(address++, value); }
            for (int i = 1; i < 24; i++) { machine.Bus.Poke(address++, 0x02); }
            foreach (byte value in (byte[])[0x41, 0x00, 0x30]) { machine.Bus.Poke(address++, value); }
            machine.Bus.Write(0xD402, 0x00);
            machine.Bus.Write(0xD403, 0x30);
            machine.Bus.Write(0xD400, 0x22);
        }

        AtariDebugTarget target = new(machine);
        AtariDebugTarget clock = target;
        int hertz = AtariTiming.CpuHertz(standard);
        target.ClockHertz.Should().Be(hertz);
        clock.MachineHertz.Should().Be(hertz);
        target.Key(AtariDebugTarget.StartKey).Should().BeTrue();
        clock.RunWithinMachineTicks((ulong)(hertz / 10) - 64, hertz);
        machine.Keyboard.ConsoleKeys.Should().HaveFlag(AtariConsoleKeys.Start);
        clock.RunWithinMachineTicks(128, 128);
        machine.Keyboard.ConsoleKeys.Should().NotHaveFlag(AtariConsoleKeys.Start);
        ulong start = target.MachineTicks;
        ulong cpu = target.CycleCount;
        clock.RunWithinMachineTicks(10_000, 13);
        (target.CycleCount - cpu).Should().Be(13, "the host's cycle limit still applies");
        (target.MachineTicks - start).Should().BeLessThan(10_000);

        start = target.MachineTicks;
        target.RunCycles(clock.CyclesWithin(256, 256));
        (target.MachineTicks - start).Should().BeLessThanOrEqualTo(256);
        start = target.MachineTicks;
        clock.RunWithinMachineTicks(256, 256);
        (target.MachineTicks - start).Should().BeInRange(256, 319);

        start = target.MachineTicks;
        cpu = target.CycleCount;
        int phase = (machine.Antic.Line * AtariTiming.CyclesPerLine) + machine.Antic.Cycle;
        clock.RunWithinMachineTicks((ulong)hertz, hertz);
        ulong elapsed = target.MachineTicks - start;
        elapsed.Should().BeGreaterThanOrEqualTo((ulong)hertz);
        elapsed.Should().BeLessThan((ulong)hertz + 64, "only the final CPU step can overshoot");
        long cpuElapsed = (long)(target.CycleCount - cpu);
        if (display) { cpuElapsed.Should().BeLessThan((long)elapsed * 80 / 100); }
        else { cpuElapsed.Should().BeGreaterThan((long)elapsed * 85 / 100); }

        int frameCycles = AtariTiming.CyclesPerFrame(standard);
        long frames = (phase + (long)elapsed) / frameCycles;
        long minimumFrames = standard == AtariVideoStandard.Ntsc ? 59 : 49;
        frames.Should().BeInRange(minimumFrames, minimumFrames + 1);
        int expectedPhase = (int)((phase + (long)elapsed) % frameCycles);
        ((machine.Antic.Line * AtariTiming.CyclesPerLine) + machine.Antic.Cycle).Should().Be(expectedPhase);
        target.MachineTicks.Should().Be((ulong)machine.Bus.Cycles);
        clock.CycleCount.Should().Be(machine.Processor.CycleCount);
        JsonObject state = target.DisplayState(running: false);
        (state["cycles"]?.GetValue<ulong>()).Should().Be(target.CycleCount);
        (state["video"]?["cycles"]?.GetValue<ulong>()).Should().Be(target.CycleCount);

        start = target.MachineTicks;
        cpu = target.CycleCount;
        for (int i = 0; i < 200; i++) { target.StepCycle(); }
        (target.CycleCount - cpu).Should().Be(200);
        (target.MachineTicks - start).Should().BeGreaterThan(200, "a debugger step also crosses DMA cycles");

        start = target.MachineTicks;
        cpu = target.CycleCount;
        target.RunCycles(200);
        (target.CycleCount - cpu).Should().Be(200, "untracked runs still count CPU steps");
        (target.MachineTicks - start).Should().BeGreaterThan(200);

        start = target.MachineTicks;
        target.Boot(0.0201);
        ulong boot = target.MachineTicks - start;
        ulong expectedBoot = (ulong)(0.0201 * hertz);
        boot.Should().BeInRange(expectedBoot, expectedBoot + 128, "boot seconds are machine time");
    }

    /// <summary>
    ///  Reset releases a held key without restarting the machine clock used for pacing.
    /// </summary>
    [TestMethod]
    public void ResetKeepsMachineClockAndReleasesHeldKey()
    {
        AtariMachine machine = Synthetic();
        AtariDebugTarget target = new(machine);
        target.RunCycles(5000);
        target.Key(AtariDebugTarget.StartKey).Should().BeTrue();
        ulong before = target.MachineTicks;
        target.Reset();
        target.MachineTicks.Should().Be(before);
        machine.Keyboard.ConsoleKeys.Should().NotHaveFlag(AtariConsoleKeys.Start);
        target.RunCycles(20);
        target.MachineTicks.Should().BeGreaterThan(before);
    }

    /// <summary>
    ///  The shared launch boot counts DMA even when the CPU and machine clock rates match.
    /// </summary>
    [TestMethod]
    public void SharedBootUsesMachineClockWhenRatesMatch()
    {
        AtariDebugTarget target = new(Synthetic());
        DebugSession session = Session(target);
        ulong start = target.MachineTicks;
        Invoke(session, "Boot", 0.0201);
        ulong expected = (ulong)(0.0201 * target.ClockHertz);
        (target.MachineTicks - start).Should().BeInRange(expected, expected + 128);
    }

    /// <summary>
    ///  The shared image-boot step reports the DMA time preceding each CPU cycle.
    /// </summary>
    [TestMethod]
    public void SharedStepReportsEachDmaTickWhenRatesMatch()
    {
        AtariDebugTarget target = new(Synthetic());
        DebugSession session = Session(target);
        ulong start = target.MachineTicks;
        long elapsed = 0;
        for (int i = 0; i < 200; i++)
        {
            elapsed += (long)(Invoke(session, "StepMachineTime") ?? throw new AssertFailedException("No step time."));
        }

        elapsed.Should().Be((long)(target.MachineTicks - start));
        elapsed.Should().BeGreaterThan(200);
    }

    /// <summary>
    ///  WSYNC repeats the CPU's read, while PIA data, direction and control reads have different side effects.
    /// </summary>
    /// <param name="portB">Whether the access is to port B instead of A.</param>
    /// <param name="data">Whether the data register is selected instead of the direction register.</param>
    [TestMethod]
    [DataRow(false, true)]
    [DataRow(true, true)]
    [DataRow(false, false)]
    [DataRow(true, false)]
    public void WsyncRepeatsPiaReadsWithoutChangingTheirRegisterSemantics(bool portB, bool data)
    {
        AtariMachine machine = Synthetic();
        AtariBus bus = machine.Bus;
        ushort port = portB ? (ushort)0xD301 : (ushort)0xD300;
        ushort control = portB ? (ushort)0xD303 : (ushort)0xD302;
        bus.Poke(0x2000, 0xAD);
        bus.Poke(0x2001, (byte)port);
        bus.Poke(0x2002, (byte)(port >> 8));
        bus.Write(control, (byte)(0x21 | (data ? 0x04 : 0)));
        if (portB) { bus.Pia.CB1 = false; } else { bus.Pia.CA1 = false; }
        bus.InterruptRequested.Should().BeTrue();
        bus.Peek(port);
        bus.Read(control);
        bus.InterruptRequested.Should().BeTrue("peek and control reads do not clear a port's flags");

        machine.StepCycle();
        // Inject WSYNC here to exercise a held PIA data cycle, not the usual post-store instruction fetch.
        bus.Write(0xD40A, 0);
        machine.StepCycle();
        machine.StepCycle();
        machine.StepCycle();
        machine.LastCycle.Address.Should().Be(port);
        machine.LastCycle.IsStalled.Should().BeTrue();
        bus.InterruptRequested.Should().Be(!data, "only a data read clears the flag");
        bus.Pia.CA2Output.Should().Be(portB || !data, "only a port A data read strobes CA2");
        bus.Pia.CB2Output.Should().BeTrue("a port B read does not strobe CB2");

        if (portB) { bus.Pia.PortBInput = 0x5A; } else { bus.Pia.PortAInput = 0x5A; }
        machine.StepCycle();
        machine.LastCycle.Address.Should().Be(port);
        machine.LastCycle.IsStalled.Should().BeTrue();
        machine.LastCycle.Value.Should().Be(data ? (byte)0x5A : (byte)0x00);
        for (int i = 0; i < AtariTiming.CyclesPerLine && machine.LastCycle.IsStalled; i++) { machine.StepCycle(); }
        machine.LastCycle.IsStalled.Should().BeFalse("WSYNC releases within the scanline");
        machine.Processor.Registers.Accumulator.Should().Be(data ? (byte)0x5A : (byte)0x00);
    }

    /// <summary>
    ///  A port A data read that WSYNC holds, which the 6502 repeats on every held cycle, has the chip's effect of
    ///  consecutive reads: the flags clear on the first held cycle and stay clear, and CA2's handshake strobe falls
    ///  once and stays low, rather than pulsing or raising IRQ again.
    /// </summary>
    [TestMethod]
    public void WsyncHeldPiaReadClearsFlagsAndStrobesOnce()
    {
        AtariMachine machine = Synthetic();
        AtariBus bus = machine.Bus;
        bus.Poke(0x2000, 0xAD);
        bus.Poke(0x2001, 0x00);
        bus.Poke(0x2002, 0xD3);

        // Port A data, CA1's interrupt enabled on a falling edge, CA2 a read strobe that CA1 restores.
        bus.Write(0xD302, 0x25);
        bus.Pia.CA1 = false;
        bus.InterruptRequested.Should().BeTrue();
        bus.Pia.CA2Output.Should().BeTrue();
        bus.Pia.PortAInput = 0x5A;

        machine.StepCycle();
        bus.Write(0xD40A, 0);
        machine.StepCycle();
        machine.StepCycle();

        int held = 0;
        int strobes = 0;
        bool ca2 = bus.Pia.CA2Output;
        for (int i = 0; i < 2 * AtariTiming.CyclesPerLine; i++)
        {
            machine.StepCycle();
            machine.LastCycle.Address.Should().Be(0xD300);
            if (ca2 && !bus.Pia.CA2Output) { strobes++; }
            bus.Pia.CA2Output.Should().BeFalse("CA2 stays low until CA1 restores it");
            ca2 = bus.Pia.CA2Output;
            bus.InterruptRequested.Should().BeFalse("the first held read cleared the flag, and no edge set it again");
            if (!machine.LastCycle.IsStalled) { break; }
            held++;
        }

        held.Should().BeGreaterThan(1, "WSYNC holds the read for more than one cycle");
        machine.LastCycle.IsStalled.Should().BeFalse("WSYNC releases within the scan line");
        strobes.Should().Be(1);
        machine.Processor.Registers.Accumulator.Should().Be(0x5A);
    }

    /// <summary>
    ///  The adapter's source and call counts and timestamps keep their CPU-cycle semantics.
    /// </summary>
    [TestMethod]
    public void AdapterCyclesAndTimestampsUseCpuCycles()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-atari-cycles-").FullName;
        string program = Path.Join(folder, "program.bin");
        string debug = Path.Join(folder, "program.dbg");
        try
        {
            byte[] code = new byte[0x16];
            ((byte[])[0x20, 0x10, 0x20, 0xEA]).CopyTo(code, 0);
            ((byte[])[0xA2, 0x00, 0xCA, 0xD0, 0xFD, 0x60]).CopyTo(code, 0x10);
            File.WriteAllBytes(program, code);
            File.WriteAllText(debug, """
                file id=0,name="program.txt"
                seg id=0,start=0x2000
                span id=0,seg=0,start=0,size=3
                span id=1,seg=0,start=3,size=1
                line file=0,line=1,span=0
                line file=0,line=2,span=1
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "atari800",
                ["basicCartridge"] = "none",
                ["bootSeconds"] = 0,
                ["program"] = program,
                ["debugFile"] = debug,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            ulong start = client.Request("retro/input/status", [])["cycles"]?.GetValue<ulong>()
                ?? throw new AssertFailedException("No cycle count.");

            ulong cpuStart = client.Request("retro/cycles", [])["cycles"]?.GetValue<ulong>()
                ?? throw new AssertFailedException("No total CPU cycle count.");

            cpuStart.Should().Be(start);

            client.Request("next", new JsonObject { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped");
            client.Request("next", new JsonObject { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped");
            ulong end = client.Request("retro/input/status", [])["cycles"]?.GetValue<ulong>()
                ?? throw new AssertFailedException("No cycle count.");

            ulong elapsed = end - start;
            elapsed.Should().Be(1295, "timestamps count the call and following NOP, but not DMA");
            JsonObject display = client.Request("retro/display", []);
            (display["cycles"]?.GetValue<ulong>()).Should().Be(end);
            (display["video"]?["cycles"]?.GetValue<ulong>()).Should().Be(end);
            (client.Request("retro/video", [])["cycles"]?.GetValue<ulong>()).Should().Be(end);
            JsonObject screen = client.Request("retro/snapshot", new JsonObject { ["surface"] = "screen" });
            (screen["cycles"]?.GetValue<ulong>()).Should().Be(end);
            (screen["video"]?["cycles"]?.GetValue<ulong>()).Should().Be(end);
            JsonObject snapshot = client.Request("retro/cycles", []);
            ulong cpuEnd = snapshot["cycles"]?.GetValue<ulong>()
                ?? throw new AssertFailedException("No total CPU cycle count.");

            cpuEnd.Should().Be(end);
            (cpuEnd - cpuStart).Should().Be(1295, "the total includes the call and following NOP, but not DMA");
            JsonArray calls = snapshot["calls"] as JsonArray ?? throw new AssertFailedException("No call counts.");
            calls.Should().ContainSingle();
            (calls[0]?["cycles"]?.GetValue<ulong>()).Should().Be(1293);
            JsonArray lines = snapshot["lines"] as JsonArray ?? throw new AssertFailedException("No line counts.");
            (lines.Single(line => line?["line"]?.GetValue<int>() == 1)?["cycles"]?.GetValue<ulong>()).Should().Be(6);
        }
        finally
        {
            File.Delete(program);
            File.Delete(debug);
            Directory.Delete(folder);
        }
    }

    // A machine with the program at $2000 and the CPU about to run it.
    private static AtariMachine Run(params byte[] code)
    {
        AtariMachine machine = AtariMachineTests.Machine();
        for (int i = 0; i < 7; i++) { machine.StepCycle(); }
        for (int i = 0; i < code.Length; i++) { machine.Bus.Poke((ushort)(0x2000 + i), code[i]); }
        ProcessorRegisters registers = machine.Processor.Registers;
        registers.ProgramCounter = 0x2000;
        registers.Status |= StatusRegister.IRQBDisable;
        machine.Processor.Registers = registers;
        return machine;
    }

    // The cycle within the line of the CPU cycle just run.
    private static int Cycle(AtariMachine machine) => (machine.Antic.Cycle + AtariTiming.CyclesPerLine - 1) % AtariTiming.CyclesPerLine;

    /// <summary>
    ///  After <c>STA WSYNC</c> the CPU runs one more cycle, the next opcode fetch, then waits; it reads the operand on
    ///  cycle 105, so the instruction after that starts on cycle 106 (Altirra 4.9).
    /// </summary>
    [TestMethod]
    public void WsyncReleasesOnCycle105()
    {
        // STA WSYNC; LDA #0; STA $80
        AtariMachine machine = Synthetic();
        byte[] code = [0x8D, 0x0A, 0xD4, 0xA9, 0x00, 0x85, 0x80];
        for (int i = 0; i < code.Length; i++) { machine.Bus.Poke((ushort)(0x2000 + i), code[i]); }
        int held = 0;
        int operand = -1;
        int next = -1;
        for (int i = 0; i < 300 && next < 0; i++)
        {
            machine.StepCycle();
            ProcessorCycle cycle = machine.LastCycle;
            if (cycle.IsStalled) { held++; }
            if (cycle.Address == 0x2004 && !cycle.IsStalled) { operand = Cycle(machine); }
            if (cycle.Address == 0x2005 && cycle.IsOpcodeFetch) { next = Cycle(machine); }
        }

        held.Should().BeGreaterThan(0, "the CPU waited");
        operand.Should().Be(105);
        next.Should().Be(106);
    }

    /// <summary>
    ///  A write to <c>WSYNC</c> up to cycle 103 waits for this line's cycle 105; one on cycle 104 or later waits for
    ///  the next line's (Altirra 4.9).
    /// </summary>
    /// <param name="start">The cycle the program is timed from, which sets when the write falls.</param>
    [TestMethod]
    [DataRow(98)]
    [DataRow(99)]
    [DataRow(100)]
    public void LateWsyncWaitsForTheNextLine(int start)
    {
        // A sled of NOPs reaches STA WSYNC late in the line; time it from the write.
        byte[] code = new byte[64];
        Array.Fill(code, (byte)0xEA);
        AtariMachine machine = Run(code);
        while (Cycle(machine) != start) { machine.StepCycle(); }

        // Put STA WSYNC (4 cycles, the write last) at the next instruction boundary.
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        ushort pc = machine.Processor.Registers.ProgramCounter;
        machine.Bus.Poke(pc, 0x8D);
        machine.Bus.Poke((ushort)(pc + 1), 0x0A);
        machine.Bus.Poke((ushort)(pc + 2), 0xD4);
        int line = machine.Antic.Line;
        int write = -1;
        for (int i = 0; i < 300; i++)
        {
            machine.StepCycle();
            ProcessorCycle cycle = machine.LastCycle;
            if (cycle.Operation == BusOperation.Write && cycle.Address == 0xD40A) { write = Cycle(machine); }
            if (write >= 0 && cycle.Address == pc + 4 && !cycle.IsStalled) { break; }
        }

        write.Should().BeGreaterThanOrEqualTo(102);
        int waitedLines = machine.Antic.Line - line;
        Cycle(machine).Should().Be(105);
        waitedLines.Should().Be(write >= 104 ? 1 : 0, $"the write was on cycle {write}");
    }

    /// <summary>
    ///  The vertical blank NMI: NMIST changes on cycle 7 of line 248, and the 6502 starts its seven-cycle interrupt
    ///  sequence on cycle 10 at the earliest, or 11 when it is in the middle of an instruction (Altirra 4.8). The
    ///  sequence's first push is its third cycle.
    /// </summary>
    /// <param name="offset">NOPs (2 cycles) or a 3-cycle instruction first, to try both phases.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    public void VerticalBlankInterruptStartsOnCycle10(int offset)
    {
        byte[] code = new byte[0x1000];
        Array.Fill(code, (byte)0xEA);

        // LDA #$40; STA NMIEN; then, for the other phase, a 3-cycle BIT $80.
        code[0] = 0xA9;
        code[1] = 0x40;
        code[2] = 0x8D;
        code[3] = 0x0E;
        code[4] = 0xD4;
        if (offset == 1)
        {
            code[5] = 0x24;
            code[6] = 0x80;
        }

        code[0xFFD] = 0x4C;
        code[0xFFE] = 0x07;
        code[0xFFF] = 0x20;
        AtariMachine machine = Run(code);
        int push = -1;
        for (int i = 0; i < 40_000 && push < 0; i++)
        {
            machine.StepCycle();
            ProcessorCycle cycle = machine.LastCycle;
            if (cycle.Operation == BusOperation.Write && cycle.Address >> 8 == 1) { push = Cycle(machine); }
        }

        machine.Antic.Line.Should().Be(AtariTiming.VerticalBlankLine);
        push.Should().BeOneOf(12, 13);
        (machine.Antic.NmiStatus & 0x40).Should().Be(0x40);
    }

    /// <summary>
    ///  An IRQ's seven-cycle sequence starts three cycles after IRQST shows it at the earliest (Altirra 5.7), so four when
    ///  a NOP still has a cycle to run. The sequence's first push is its third cycle.
    /// </summary>
    /// <param name="offset">The cycles to run before the timer starts, to try both phases of the 2-cycle NOPs.</param>
    /// <param name="starts">The cycles from the request to the sequence's start.</param>
    [TestMethod]
    [DataRow(0, 3)]
    [DataRow(1, 4)]
    public void InterruptStartsThreeCyclesAfterItShows(int offset, int starts)
    {
        byte[] code = new byte[0x1000];
        Array.Fill(code, (byte)0xEA);
        AtariMachine machine = Run(code);
        ProcessorRegisters registers = machine.Processor.Registers;
        registers.Status &= ~StatusRegister.IRQBDisable;
        machine.Processor.Registers = registers;

        // Past the line's refresh, so that the 6502 runs on every cycle.
        while (machine.Antic.Cycle != 70) { machine.StepCycle(); }
        while (!(machine.LastCycle.IsOpcodeFetch && machine.Antic.Cycle >= 70)) { machine.StepCycle(); }
        for (int i = 0; i < offset; i++) { machine.StepCycle(); }
        machine.Bus.Write(0xD20F, 0x03);
        machine.Bus.Write(0xD208, 0x40);
        machine.Bus.Write(0xD200, 0x00);
        machine.Bus.Write(0xD20E, 0x01);
        machine.Bus.Write(0xD209, 0x00);
        long shown = -1;
        long push = -1;
        for (int i = 0; i < 30 && push < 0; i++)
        {
            long now = machine.Bus.Cycles;
            if (shown < 0 && (machine.Bus.Peek(0xD20E) & 0x01) == 0) { shown = now; }
            machine.StepCycle();
            ProcessorCycle step = machine.LastCycle;
            if (step.Operation == BusOperation.Write && step.Address >> 8 == 1) { push = now; }
        }

        shown.Should().BePositive();
        (push - 2 - shown).Should().Be(starts);
    }

    /// <summary>
    ///  <c>NMIEN</c> must be written by cycle 7 to enable the vertical blank interrupt, and one enabled on cycle 7 itself
    ///  starts a cycle late, on cycle 11 (Altirra 4.8). It must be written by cycle 6 to disable it, as Acid800's
    ///  NMIST/NMIRES test has it (5, as it counts); the manual says cycle 8. The sequence's first push is its third cycle,
    ///  so 12 or 13 on time, 13 or 14 late.
    /// </summary>
    /// <param name="before">NMIEN before the write.</param>
    /// <param name="after">The value written.</param>
    /// <param name="cycle">The cycle of line 248 the write is on.</param>
    /// <param name="fires">Whether the interrupt comes.</param>
    [TestMethod]
    [DataRow(0x00, 0x40, 6, true)]
    [DataRow(0x00, 0x40, 7, true)]
    [DataRow(0x00, 0x40, 8, false)]
    [DataRow(0x40, 0x00, 6, false)]
    [DataRow(0x40, 0x00, 7, true)]
    [DataRow(0x40, 0x00, 8, true)]
    public void NmiEnableWindow(int before, int after, int cycle, bool fires)
    {
        byte[] code = new byte[0x1000];
        Array.Fill(code, (byte)0xEA);
        code[0xFFD] = 0x4C;
        code[0xFFE] = 0x00;
        code[0xFFF] = 0x20;
        AtariMachine machine = Run(code);
        machine.Bus.Write(0xD40E, (byte)before);
        while (!(machine.Antic.Line == AtariTiming.VerticalBlankLine && machine.Antic.Cycle == cycle + 1))
        {
            machine.Run(1);
        }

        machine.Bus.Write(0xD40E, (byte)after);
        int push = -1;
        for (int i = 0; i < 30 && push < 0; i++)
        {
            machine.StepCycle();
            ProcessorCycle step = machine.LastCycle;
            if (step.Operation == BusOperation.Write && step.Address >> 8 == 1) { push = Cycle(machine); }
        }

        (push >= 0).Should().Be(fires, $"NMIEN went from ${before:X2} to ${after:X2} on cycle {cycle}");
        if (fires)
        {
            int[] expected = before == 0 && cycle == 7 ? [13, 14] : [12, 13];
            push.Should().BeOneOf(expected, "the interrupt sequence starts on cycle 10, or 11 after a cycle-7 enable");
        }
    }

    /// <summary>
    ///  Power-on drops an NMI that ANTIC has raised but the 6502 hasn't seen.
    /// </summary>
    /// <param name="cycle">The last cycle of line 248 before it.</param>
    [TestMethod]
    [DataRow(7)]
    [DataRow(8)]
    public void PowerOnDropsAPendingNmi(int cycle)
    {
        AtariMachine machine = Run(0x4C, 0x00, 0x20);
        machine.Bus.Write(0xD40E, 0x40);
        RunTo(machine, AtariTiming.VerticalBlankLine, cycle + 1);
        machine.Antic.PowerOn();
        for (int i = 0; i < 40; i++)
        {
            machine.StepCycle();
            machine.LastCycle.Address.Should().NotBe(0xFFFA, "NMIEN is clear");
        }
    }

    /// <summary>
    ///  <c>NMIST</c>'s vertical blank bit sets on cycle 7, and a write to <c>NMIRES</c> on that cycle doesn't clear it, as
    ///  Acid800's NMIST/NMIRES test has it.
    /// </summary>
    /// <param name="cycle">The cycle of line 248 that writes <c>NMIRES</c>.</param>
    /// <param name="status">The bit afterwards.</param>
    [TestMethod]
    [DataRow(6, 0x40)]
    [DataRow(7, 0x40)]
    [DataRow(8, 0x00)]
    public void NmiResetLosesToTheBitThatSets(int cycle, int status)
    {
        AtariMachine machine = Run(0x4C, 0x00, 0x20);
        RunTo(machine, AtariTiming.VerticalBlankLine, cycle);
        machine.RunDmaCycle().Should().BeFalse("the cycle is the CPU's, which writes on it");
        machine.Bus.Write(0xD40F, 0);
        RunTo(machine, AtariTiming.VerticalBlankLine, 20);
        (machine.Antic.NmiStatus & 0xC0).Should().Be(status);
    }

    /// <summary>
    ///  An NMI that comes as the 6502 fetches BRK's vector is lost: with the sequence on cycles 4-10, the vertical blank
    ///  interrupt never runs. A cycle later it takes BRK's vector, and a cycle earlier it follows BRK's handler's first
    ///  instruction (Altirra 4.8, "Missed NMIs").
    /// </summary>
    /// <param name="start">The cycle of line 248 that BRK starts on.</param>
    /// <param name="takesVector">Whether the NMI takes BRK's vector.</param>
    /// <param name="follows">Whether the NMI comes after BRK's own vector.</param>
    [TestMethod]
    [DataRow(3, false, true)]
    [DataRow(4, false, false)]
    [DataRow(5, true, false)]
    public void NmiAtBrksVectorIsLost(int start, bool takesVector, bool follows)
    {
        AtariMachine machine = Run(0x4C, 0x00, 0x20);
        machine.Bus.Write(0xD40E, 0x40);
        RunTo(machine, AtariTiming.VerticalBlankLine - 1, 70);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }

        // Two-cycle NOPs up to a BRK, with a three-cycle BIT $80 first for an odd count.
        int cycles = start + AtariTiming.CyclesPerLine - machine.Antic.Cycle;
        ushort at = 0x2010;
        if ((cycles & 1) != 0)
        {
            machine.Bus.Poke(at++, 0x24);
            machine.Bus.Poke(at++, 0x80);
        }

        for (int i = 0; i < (cycles / 2) - (cycles & 1); i++) { machine.Bus.Poke(at++, 0xEA); }
        machine.Bus.Poke(at, 0x00);
        ProcessorRegisters registers = machine.Processor.Registers;
        registers.ProgramCounter = 0x2010;
        machine.Processor.Registers = registers;
        List<ushort> vectors = [];
        for (int i = 0; i < cycles + 40; i++)
        {
            machine.StepCycle();
            if (machine.LastCycle.Address is 0xFFFA or 0xFFFE) { vectors.Add((ushort)machine.LastCycle.Address); }
        }

        ushort[] expected = takesVector ? [0xFFFA] : follows ? [0xFFFE, 0xFFFA] : [0xFFFE];
        vectors.Should().Equal(expected);
    }

    /// <summary>
    ///  <c>VCOUNT</c> is half the scan line, and shows the next line's from cycle 111.
    /// </summary>
    [TestMethod]
    public void VerticalCountChangesOnCycle111()
    {
        AtariMachine machine = Run(0xEA, 0xEA, 0xEA, 0xEA, 0x4C, 0x00, 0x20);
        while (!(machine.Antic.Line == 101 && machine.Antic.Cycle == 110)) { machine.Run(1); }
        machine.Antic.VerticalCount.Should().Be(50);
        machine.Run(1);
        machine.Antic.VerticalCount.Should().Be(51, "line 102 shows from cycle 111 of line 101");
    }

    /// <summary>
    ///  Atari's Hardware Manual counts the DMA of the OS's 40 × 24 text screen at 10,838 cycles a frame: 32 for the
    ///  display list, 960 for the characters, 7,680 for their data and 2,166 for refresh, leaving 19,030 of 29,868
    ///  for the CPU.
    /// </summary>
    [TestMethod]
    public void GraphicsZeroFrameTakesTheManualsDma()
    {
        AtariMachine machine = AtariMachineTests.Machine();
        AtariMachineTests.RunUntil(machine, line => line.Contains("MEMO PAD", StringComparison.Ordinal), seconds: 20);
        machine.RunFrame();
        long start = machine.Bus.Cycles;
        ulong cpu = machine.Processor.CycleCount;
        machine.RunFrame();
        (machine.Bus.Cycles - start).Should().Be(29_868);
        ((long)(machine.Processor.CycleCount - cpu)).Should().Be(19_030);
    }

    /// <summary>
    ///  A display list whose last line, 247, is a plain jump runs the jump on that line and fetches nothing in
    ///  vertical blank, so each frame starts from the same display list.
    /// </summary>
    [TestMethod]
    public void JumpIsNotFetchedInVerticalBlank()
    {
        AtariMachine machine = Display(0x22, 0x42);

        // 239 blank lines (29 of 8 and one of 7) from line 8, then a plain jump to $3000 on line 247.
        ushort at = 0x3000;
        for (int i = 0; i < 29; i++) { machine.Bus.Poke(at++, 0x70); }
        machine.Bus.Poke(at++, 0x60);
        machine.Bus.Poke(at++, 0x01);
        machine.Bus.Poke(at++, 0x00);
        machine.Bus.Poke(at, 0x30);
        machine.RunFrame();
        machine.RunFrame();
        while (machine.Antic.Line != AtariTiming.VerticalBlankLine) { machine.Run(1); }
        machine.Antic.DisplayList.Should().Be(0x3000, "the jump on line 247 went to $3000");
        while (machine.Antic.Line != AtariTiming.FirstDisplayLine) { machine.Run(1); }
        machine.Antic.DisplayList.Should().Be(0x3000, "vertical blank fetches no display list");
    }

    // A machine idling in a loop, with a display list at $3000: 24 blank lines, then the given mode lines from $4000,
    // then a jump and wait for vertical blank. ANTIC runs it with a normal playfield and the OS's character set.
    private static AtariMachine Display(byte dmaControl, params byte[] modeLines)
    {
        AtariMachine machine = Run(0x4C, 0x00, 0x20);
        AtariBus bus = machine.Bus;

        // RAM powers on all ones; clear the screen and player/missile memory.
        for (int address = 0x4000; address < 0x4800; address++) { bus.Poke((ushort)address, 0); }
        ushort at = 0x3000;
        foreach (byte value in (byte[])[0x70, 0x70, 0x70]) { bus.Poke(at++, value); }
        for (int i = 0; i < modeLines.Length; i++)
        {
            bus.Poke(at++, modeLines[i]);
            if (i == 0)
            {
                bus.Poke(at++, 0x00);
                bus.Poke(at++, 0x40);
            }
        }

        bus.Poke(at++, 0x41);
        bus.Poke(at++, 0x00);
        bus.Poke(at, 0x30);
        bus.Write(0xD402, 0x00);
        bus.Write(0xD403, 0x30);
        bus.Write(0xD409, 0xE0);
        bus.Write(0xD016, 0x28);
        bus.Write(0xD017, 0x0E);
        bus.Write(0xD018, 0x94);
        bus.Write(0xD01A, 0x00);
        bus.Write(0xD400, dmaControl);
        return machine;
    }

    // The RGBA at a colour clock of a scan line, its left half pixel.
    private static uint Pixel(AtariMachine machine, int line, int clock)
    {
        byte[] frame = machine.RenderBitmap();
        int offset = (((line - AtariTiming.FirstDisplayLine) * Gtia.FrameWidth) + ((clock - AtariTiming.FirstVisibleClock) * 2)) * 4;
        return BitConverter.ToUInt32(frame, offset);
    }

    /// <summary>
    ///  Horizontal scrolling fetches a wide playfield's bytes into a normal one, the first four off the left edge at
    ///  <c>HSCROL</c> 0; each colour clock of <c>HSCROL</c> moves the picture right by one (Altirra 4.7).
    /// </summary>
    /// <param name="scroll">The <c>HSCROL</c> value.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(5)]
    [DataRow(8)]
    public void HorizontalScrollShiftsThePlayfield(int scroll)
    {
        // Mode 2 with LMS and horizontal scrolling; byte 4, at the left edge with HSCROL 0, holds an inverse space,
        // a solid block four colour clocks wide.
        AtariMachine machine = Display(0x22, 0x52);
        machine.Bus.Poke(0x4004, 0x80);
        machine.Bus.Write(0xD401, 0x02);
        machine.Bus.Write(0xD404, (byte)scroll);
        machine.RunFrame();
        machine.RunFrame();

        // The mode line is lines 32-39; every row of the block is PF1 luminance on PF2's hue.
        uint block = machine.Gtia.Rgba(0x9E);
        uint playfield = machine.Gtia.Rgba(0x94);
        int start = 0x30 + scroll;
        Pixel(machine, 33, start).Should().Be(block, $"HSCROL {scroll} moves the block right by {scroll}");
        Pixel(machine, 33, start + 3).Should().Be(block, "the block is four clocks wide");
        Pixel(machine, 33, start + 4).Should().Be(playfield, "the character after it is a space");
        if (scroll > 0) { Pixel(machine, 33, start - 1).Should().Be(playfield, "the character before it is a space"); }
    }

    /// <summary>
    ///  A display list interrupt sets NMIST bit 7 on cycle 7 of its mode line's last scan line (Altirra 4.8).
    /// </summary>
    [TestMethod]
    public void DisplayListInterruptOnLastLine()
    {
        // Mode 2 (8 lines) from line 32 with the DLI bit.
        AtariMachine machine = Display(0x22, 0xC2);
        machine.RunFrame();
        machine.Bus.Write(0xD40F, 0);
        int line = -1;
        int cycle = -1;
        while (line < 0)
        {
            machine.Run(1);
            if ((machine.Antic.NmiStatus & 0x80) != 0)
            {
                line = machine.Antic.Line;
                cycle = Cycle(machine);
            }
        }

        line.Should().Be(39);
        cycle.Should().Be(7);
    }

    /// <summary>
    ///  Player DMA loads GTIA's graphics register each line from <c>PMBASE</c>, two-line resolution putting player 0
    ///  at <c>PMBASE + $200 + line / 2</c>.
    /// </summary>
    [TestMethod]
    public void PlayerDmaDrawsThePlayer()
    {
        AtariMachine machine = Display(0x2E, 0x42);
        machine.Bus.Poke(0x4200 + 50, 0xFF);
        machine.Bus.Write(0xD407, 0x40);
        machine.Bus.Write(0xD01D, 0x03);
        machine.Bus.Write(0xD000, 0x80);
        machine.Bus.Write(0xD012, 0x46);
        machine.RunFrame();
        machine.RunFrame();
        uint player = machine.Gtia.Rgba(0x46);
        Pixel(machine, 100, 0x80).Should().Be(player);
        Pixel(machine, 101, 0x87).Should().Be(player);
        Pixel(machine, 102, 0x80).Should().NotBe(player);
        Pixel(machine, 100, 0x88).Should().NotBe(player);
    }

    /// <summary>
    ///  With player and missile DMA on in <c>GRACTL</c> but off in <c>DMACTL</c>, GTIA takes the display list's fetch on
    ///  cycle 1 for the missiles', and what is on the bus two to five cycles later for the players' (Altirra 6.5). Player
    ///  3's is the first byte of the mode line's address, on cycle 6.
    /// </summary>
    [TestMethod]
    public void GtiaTakesTheDisplayListForItsObjects()
    {
        AtariMachine machine = Display(0x22, 0x42);
        machine.Bus.Poke(0x3004, 0xA5);
        machine.Bus.Write(0xD01B, 0x01);
        machine.Bus.Write(0xD01D, 0x03);
        machine.Bus.Write(0xD003, 0x60);
        machine.Bus.Write(0xD004, 0x80);
        machine.Bus.Write(0xD012, 0x46);
        machine.Bus.Write(0xD015, 0xC8);
        machine.RunFrame();
        machine.RunFrame();

        // The instruction is $42, so missile 0's two bits are 10.
        (Pixel(machine, 35, 0x80) == machine.Gtia.Rgba(0x46)).Should().BeTrue();
        (Pixel(machine, 35, 0x81) == machine.Gtia.Rgba(0x46)).Should().BeFalse();
        for (int bit = 0; bit < 8; bit++)
        {
            (Pixel(machine, 35, 0x60 + bit) == machine.Gtia.Rgba(0xC8)).Should().Be((0xA5 & (0x80 >> bit)) != 0, $"bit {bit}");
        }
    }

    /// <summary>
    ///  A read-modify-write instruction writes <c>WSYNC</c> twice: the first write starts the wait, so the instruction
    ///  after it starts on cycle 105, where one after a single write has already fetched its opcode. With the writes on
    ///  cycles 103 and 104, the instruction starts on 105 too, but its second cycle waits for the next line's (Altirra
    ///  4.9).
    /// </summary>
    /// <param name="secondWrite">The cycle to put the second write on.</param>
    /// <param name="operandLine">How many lines later the next instruction's operand is read.</param>
    [TestMethod]
    [DataRow(90, 0)]
    [DataRow(103, 0)]
    [DataRow(104, 1)]
    public void ReadModifyWriteOfWsync(int secondWrite, int operandLine)
    {
        // INC WSYNC is six cycles, its last two the writes.
        byte[] code = new byte[128];
        Array.Fill(code, (byte)0xEA);
        AtariMachine machine = Run(code);
        for (int i = 0; i < 400 && !(machine.Processor.IsInstructionBoundary && machine.Antic.Cycle == secondWrite - 5); i++)
        {
            if (machine.Processor.IsInstructionBoundary && machine.Processor.Registers.ProgramCounter > 0x2060)
            {
                var registers = machine.Processor.Registers;
                registers.ProgramCounter = 0x2000;
                machine.Processor.Registers = registers;
            }

            machine.StepCycle();
        }

        machine.Antic.Cycle.Should().Be(secondWrite - 5);
        ushort pc = machine.Processor.Registers.ProgramCounter;
        foreach (byte value in (byte[])[0xEE, 0x0A, 0xD4, 0xA9, 0x00])
        {
            machine.Bus.Poke(pc++, value);
        }

        int line = machine.Antic.Line;
        int start = -1;
        int operand = -1;
        int operandAt = -1;
        List<int> writes = [];
        for (int i = 0; i < 400 && operand < 0; i++)
        {
            machine.StepCycle();
            ProcessorCycle cycle = machine.LastCycle;
            if (cycle.Operation == BusOperation.Write && cycle.Address == 0xD40A) { writes.Add(Cycle(machine)); }
            if (cycle.IsStalled) { continue; }
            if (cycle.Address == pc - 2 && cycle.IsOpcodeFetch) { start = Cycle(machine); }
            if (cycle.Address == pc - 1)
            {
                operand = Cycle(machine);
                operandAt = machine.Antic.Line;
            }
        }

        writes.Should().Equal(secondWrite - 1, secondWrite);
        start.Should().Be(105);
        operand.Should().Be(operandLine == 0 ? 106 : 105);
        operandAt.Should().Be(line + operandLine);
    }

    // Runs to a cycle of a scan line, before ANTIC begins it: a register written then is as if on the cycle before.
    private static void RunTo(AtariMachine machine, int line, int cycle)
    {
        while (!(machine.Antic.Line == line && machine.Antic.Cycle == cycle)) { machine.Run(1); }
    }

    // The playfield bytes ANTIC counts over the scan line that starts at line 32, with a register written in it.
    private static int BytesFetched(byte dmaControl, byte instruction, byte scroll, int cycle, ushort register, byte value)
    {
        AtariMachine machine = Display(dmaControl, instruction, (byte)(instruction & 0xBF));
        machine.Bus.Write(0xD404, scroll);
        machine.RunFrame();
        RunTo(machine, 32, cycle + 1);
        machine.Bus.Write(register, value);
        RunTo(machine, 33, 0);
        return machine.Antic.MemoryScan - 0x4000;
    }

    /// <summary>
    ///  A write to <c>HSCROL</c> or <c>DMACTL</c> in the middle of a scan line moves the playfield's stop, and with it
    ///  how many bytes the memory scan counter counts. If the DMA clock has no bit on the new stop's cycle, the clock
    ///  isn't stopped and counts on to the end of the line (Altirra 4.7, 4.11 and 4.12).
    /// </summary>
    /// <param name="dmaControl"><c>DMACTL</c> before.</param>
    /// <param name="instruction">The display list instruction.</param>
    /// <param name="cycle">The cycle of the write.</param>
    /// <param name="register">The register.</param>
    /// <param name="value">The value.</param>
    /// <param name="expected">The bytes counted.</param>
    [TestMethod]

    // The manual's examples: a scrolled, narrow mode 7 line from HSCROL 0 to 8, and mode E from narrow to normal.
    [DataRow(0x21, 0x57, 60, 0xD404, 0x08, 21)]
    [DataRow(0x21, 0x4E, 60, 0xD400, 0x22, 36)]

    // Mode E, scrolled and normal, takes 48 bytes, from cycle 12 to 106. HSCROL 4 moves the stop two cycles, one byte
    // more; HSCROL 2 moves it one, where the clock has no bit, and the fetches run on to cycle 112.
    [DataRow(0x22, 0x5E, 60, 0xD404, 0x00, 48)]
    [DataRow(0x22, 0x5E, 60, 0xD404, 0x04, 49)]
    [DataRow(0x22, 0x5E, 60, 0xD404, 0x02, 51)]

    // DMACTL moves a stop until cycle 87 for the narrow playfield's, and 88 is the first safe cycle.
    [DataRow(0x21, 0x4E, 87, 0xD400, 0x22, 36)]
    [DataRow(0x21, 0x4E, 88, 0xD400, 0x22, 32)]

    // A stop moved behind the beam leaves the wide playfield's, and with the playfield off there's none.
    [DataRow(0x22, 0x4E, 92, 0xD400, 0x21, 44)]
    [DataRow(0x22, 0x4E, 60, 0xD400, 0x20, 47)]

    // The start: a write on cycle 16 still sets the normal playfield's, and later it is behind the beam and none starts.
    [DataRow(0x21, 0x4E, 16, 0xD400, 0x22, 40)]
    [DataRow(0x21, 0x4E, 17, 0xD400, 0x22, 0)]

    // Narrowed by then, the normal playfield starts as a narrow one; later, it only stops as one.
    [DataRow(0x22, 0x4E, 16, 0xD400, 0x21, 32)]
    [DataRow(0x22, 0x4E, 17, 0xD400, 0x21, 36)]
    public void MidLineWritesMoveThePlayfieldsEnds(
        int dmaControl, int instruction, int cycle, int register, int value, int expected)
    {
        int bytes = BytesFetched((byte)dmaControl, (byte)instruction, scroll: 0, cycle, (ushort)register, (byte)value);
        bytes.Should().Be(expected);
    }

    /// <summary>
    ///  A mode 8 line after a scrolled mode E line whose last fetches ran to the end of the line finds their bits still
    ///  in the DMA clock, from <c>HSCROL</c> 10 on, and counts too many bytes (Altirra 4.7, "Mode 8/9 horizontal
    ///  scrolling bug").
    /// </summary>
    /// <param name="scroll">The <c>HSCROL</c> value.</param>
    /// <param name="corrupted">Whether the mode 8 line is corrupted.</param>
    [TestMethod]
    [DataRow(8, false)]
    [DataRow(9, false)]
    [DataRow(10, true)]
    [DataRow(15, true)]
    public void SlowModeAfterAScrolledLineKeepsItsLastFetches(int scroll, bool corrupted)
    {
        AtariMachine machine = Display(0x22, 0x5E, 0x08);
        machine.Bus.Write(0xD404, (byte)scroll);
        machine.RunFrame();
        RunTo(machine, 34, 0);
        int bytes = machine.Antic.MemoryScan - 0x4000 - 48;
        if (corrupted)
        {
            bytes.Should().BeGreaterThan(10);
        }
        else
        {
            bytes.Should().Be(10);
        }
    }

    /// <summary>
    ///  An abnormal pattern goes on into later scan lines, two cycles earlier in the clock's eight on each, until the
    ///  playfield's stop meets it: the manual's example, of mode 8 with the stop moved four cycles (Altirra 4.12). On
    ///  the first of the mode line's scan lines the clock runs on to cycle 113; on later ones nothing is counted, but
    ///  the next mode line starts clean.
    /// </summary>
    [TestMethod]
    public void AbnormalDmaClearsItself()
    {
        AtariMachine machine = Display(0x22, 0x58, 0x18);
        machine.RunFrame();
        RunTo(machine, 32, 60);
        machine.Bus.Write(0xD404, 0x08);
        RunTo(machine, 33, 0);

        // Fetches every eight cycles from 12 to 108, where the stop on cycle 106 would have ended them at 100.
        (machine.Antic.MemoryScan - 0x4000).Should().Be(13);
        RunTo(machine, 41, 0);
        (machine.Antic.MemoryScan - 0x4000 - 13).Should().Be(12);
    }

    /// <summary>
    ///  A fetch from cycle 106 on doesn't take the bus: ANTIC loads the byte the CPU has on it (Altirra 4.14, "Virtual
    ///  DMA cycles"). A wide mode E line's last byte is fetched on cycle 106 and shows from colour clock 220.
    /// </summary>
    [TestMethod]
    public void LateFetchesLoadTheProcessorsByte()
    {
        AtariMachine machine = Display(0x23, 0x4E, 0x0E);

        // Only NOPs, $EA, on the bus: 11 is PF2 and 10 PF1. Memory holds zeros.
        for (int address = 0x2000; address < 0x3000; address++) { machine.Bus.Poke((ushort)address, 0xEA); }
        machine.Bus.Poke(0x2FFD, 0x4C);
        machine.Bus.Poke(0x2FFE, 0x00);
        machine.Bus.Poke(0x2FFF, 0x20);
        machine.RunFrame();
        machine.RunFrame();
        Pixel(machine, 32, 219).Should().Be(machine.Gtia.Rgba(0x00), "cycle 104's byte came from memory");
        Pixel(machine, 32, 220).Should().Be(machine.Gtia.Rgba(0x94));
        Pixel(machine, 32, 221).Should().Be(machine.Gtia.Rgba(0x0E));
    }

    /// <summary>
    ///  With the playfield turned off in the middle of a line, the background shows until it's turned on again, and the
    ///  bytes the line buffer missed don't move what follows (Altirra 4.11).
    /// </summary>
    [TestMethod]
    public void PlayfieldTurnedOffMidLineLeavesABackgroundGap()
    {
        AtariMachine machine = Display(0x22, 0x4E);
        for (int i = 0; i < 40; i++) { machine.Bus.Poke((ushort)(0x4000 + i), 0xFF); }
        machine.RunFrame();
        machine.RunFrame();
        RunTo(machine, 32, 50);
        machine.Bus.Write(0xD400, 0x20);
        RunTo(machine, 32, 70);
        machine.Bus.Write(0xD400, 0x22);
        RunTo(machine, 34, 0);
        uint playfield = machine.Gtia.Rgba(0x94);
        uint background = machine.Gtia.Rgba(0x00);
        Pixel(machine, 32, 98).Should().Be(playfield);
        Pixel(machine, 32, 101).Should().Be(background);
        Pixel(machine, 32, 138).Should().Be(background);
        Pixel(machine, 32, 160).Should().Be(playfield);
        Pixel(machine, 32, 0xCF).Should().Be(playfield);
        Pixel(machine, 32, 0xD0).Should().Be(background);
    }

    /// <summary>
    ///  A playfield turned on in the middle of a line, before its start, shows, in high resolution too; and one that's
    ///  off while the beam passes its left edge shows once it's on again (Altirra 4.11).
    /// </summary>
    /// <param name="instruction">The mode line, whose bytes are $FF.</param>
    /// <param name="off">The cycle the playfield is turned off.</param>
    /// <param name="on">The cycle it's turned on.</param>
    [TestMethod]
    [DataRow(0x4E, 2, 10)]
    [DataRow(0x4F, 2, 10)]
    [DataRow(0x4E, 20, 26)]
    [DataRow(0x4F, 20, 26)]
    public void PlayfieldTurnedOnMidLineShows(int instruction, int off, int on)
    {
        AtariMachine machine = Display(0x22, (byte)instruction);
        for (int i = 0; i < 40; i++) { machine.Bus.Poke((ushort)(0x4000 + i), 0xFF); }
        machine.RunFrame();
        machine.RunFrame();
        RunTo(machine, 32, off);
        machine.Bus.Write(0xD400, 0x20);
        RunTo(machine, 32, on);
        machine.Bus.Write(0xD400, 0x22);
        RunTo(machine, 34, 0);
        uint lit = machine.Gtia.Rgba(instruction == 0x4F ? (byte)0x9E : (byte)0x94);
        Pixel(machine, 32, 0x60).Should().Be(lit);
        Pixel(machine, 32, 0xCF).Should().Be(lit);
        Pixel(machine, 32, 0xD0).Should().Be(machine.Gtia.Rgba(0x00));
    }

    /// <summary>
    ///  A playfield widened as it starts shows from the wider playfield's edge, though its first byte comes after the
    ///  beam has passed that edge (Altirra 4.11).
    /// </summary>
    [TestMethod]
    public void PlayfieldWidenedAsItStartsShows()
    {
        // Narrow and scrolled by 14, mode E starts on cycle 23; the normal playfield's left edge is on cycle 24.
        AtariMachine machine = Display(0x21, 0x5E);
        for (int i = 0; i < 48; i++) { machine.Bus.Poke((ushort)(0x4000 + i), 0xFF); }
        machine.Bus.Write(0xD404, 0x0E);
        machine.RunFrame();
        machine.RunFrame();
        RunTo(machine, 32, 24);
        machine.RunDmaCycle().Should().BeFalse("cycle 24 is the CPU's, which writes on it");
        machine.Bus.Write(0xD400, 0x22);
        RunTo(machine, 34, 0);
        Pixel(machine, 32, 0x60).Should().Be(machine.Gtia.Rgba(0x94));
    }

    /// <summary>
    ///  A power-on in the middle of a playfield fetch leaves nothing of its address on the bus for later fetches.
    /// </summary>
    [TestMethod]
    public void PowerOnDropsThePlayfieldsAddress()
    {
        AtariMachine machine = Display(0x22, 0x42);
        machine.RunFrame();
        RunTo(machine, 32, 61);
        machine.Antic.PowerOn();
        RunTo(machine, 248, 0);
        machine.Bus.Write(0xD402, 0x00);
        machine.Bus.Write(0xD403, 0x30);
        machine.Bus.Write(0xD400, 0x22);
        RunTo(machine, 8, 2);
        machine.Antic.Instruction.Should().Be(0x70);
        RunTo(machine, 32, 8);
        machine.Antic.MemoryScan.Should().Be(0x4000);
    }

    /// <summary>
    ///  Abnormal DMA that runs into the next line overlaps the display list's fetch on cycle 1: ANTIC reads from the
    ///  AND of the two addresses, and the memory scan counter counts on (Altirra 4.12).
    /// </summary>
    [TestMethod]
    public void AbnormalDmaOverlapsTheDisplayList()
    {
        // Mode E with HSCROL 2 fetches from cycle 13; back at 0, the stop on cycle 106 misses the odd cycles.
        AtariMachine machine = Display(0x22, 0x5E, 0x0E);
        machine.Bus.Write(0xD404, 0x02);
        machine.RunFrame();
        machine.Bus.Poke(0x0002, 0x70);
        RunTo(machine, 32, 60);
        machine.Bus.Write(0xD404, 0x00);
        RunTo(machine, 33, 1);
        machine.Antic.MemoryScan.Should().Be(0x4033);
        machine.Antic.DisplayList.Should().Be(0x3006);
        machine.Run(1);
        machine.Antic.Instruction.Should().Be(0x70, "$3006 AND $4033 is $0002");
        machine.Antic.MemoryScan.Should().Be(0x4034);
    }

    /// <summary>
    ///  A character's data that falls on the next line still goes by the name fetched three cycles before (Altirra
    ///  4.11 and 4.12).
    /// </summary>
    [TestMethod]
    public void AbnormalCharacterDataKeepsItsNameAcrossLines()
    {
        // A wide mode 2 line loads all 48 names. On its last scan line, narrow but scrolled, ANTIC goes through them
        // from cycle 18, and with the stop missed takes the 48th on cycle 112.
        AtariMachine machine = Display(0x23, 0x52, 0x02);
        machine.Bus.Poke(0x4000 + 46, 0x02);
        machine.Bus.Poke(0x4000 + 47, 0x01);
        machine.RunFrame();
        RunTo(machine, 39, 0);
        machine.Bus.Write(0xD400, 0x21);
        RunTo(machine, 39, 60);
        machine.Bus.Write(0xD404, 0x02);
        machine.Bus.Write(0xD402, 0xF8);
        machine.Bus.Poke(0x2008, 0x70);
        machine.Bus.Poke(0x2010, 0x60);
        machine.Bus.Poke(0x30F8, 0x0E);
        RunTo(machine, 40, 2);
        machine.Antic.Instruction.Should().Be(0x70, "the data of name $01 is at $E00F, and $30F8 AND $E00F is $2008");
    }

    /// <summary>
    ///  Display list DMA must be enabled by cycle 113 for the next line's instruction, fetched on cycle 1; enabled on
    ///  cycle 0, it starts a line later (Altirra 4.7).
    /// </summary>
    /// <param name="line">The line of the write.</param>
    /// <param name="cycle">The cycle of the write.</param>
    /// <param name="fetched">Whether line 8 fetches an instruction.</param>
    [TestMethod]
    [DataRow(7, 113, true)]
    [DataRow(8, 0, false)]
    public void DisplayListDmaTakesTwoCyclesToStart(int line, int cycle, bool fetched)
    {
        AtariMachine machine = Display(0x00, 0x42);
        machine.RunFrame();
        RunTo(machine, line, cycle);
        machine.Run(1);
        machine.Bus.Write(0xD400, 0x22);
        RunTo(machine, 8, 2);
        machine.Antic.DisplayList.Should().Be(fetched ? (ushort)0x3001 : (ushort)0x3000);
    }

    /// <summary>
    ///  <c>VSCROL</c>, written by cycle 108, ends the mode line that follows a vertically scrolled region (Altirra 4.7).
    /// </summary>
    /// <param name="cycle">The cycle of the write.</param>
    /// <param name="ended">Whether the mode line ends on that scan line.</param>
    [TestMethod]
    [DataRow(108, true)]
    [DataRow(109, false)]
    public void VerticalScrollEndsALineAsItStandsOnCycle108(int cycle, bool ended)
    {
        // A scrolled mode 2 line, lines 32-39 with VSCROL 0, then one that ends the region at VSCROL's row.
        AtariMachine machine = Display(0x22, 0x62, 0x02, 0x02);
        machine.RunFrame();
        RunTo(machine, 39, 0);
        machine.Bus.Write(0xD405, 0x07);
        RunTo(machine, 42, cycle);
        machine.Run(1);
        machine.Bus.Write(0xD405, 0x02);
        RunTo(machine, 43, 2);
        machine.Antic.InstructionAddress.Should().Be(ended ? (ushort)0x3007 : (ushort)0x3006);
    }

    /// <summary>
    ///  A high-resolution instruction left in ANTIC's register at line 248 keeps the blanking open while the playfield
    ///  is on, so players go on colliding in vertical blank; a blank line doesn't (Altirra 4.7 and 6.8).
    /// </summary>
    /// <param name="instruction">The instruction of line 247.</param>
    /// <param name="collides">Whether two players there collide in vertical blank.</param>
    [TestMethod]
    [DataRow(0x0F, true)]
    [DataRow(0x0E, false)]
    [DataRow(0x00, false)]
    public void HighResolutionOnTheLastLineOpensTheBlanking(int instruction, bool collides)
    {
        AtariMachine machine = Display(0x22, 0x42);
        ushort at = 0x3000;
        for (int i = 0; i < 29; i++) { machine.Bus.Poke(at++, 0x70); }
        machine.Bus.Poke(at++, 0x60);
        machine.Bus.Poke(at, (byte)instruction);
        machine.Bus.Write(0xD000, 0x80);
        machine.Bus.Write(0xD001, 0x80);
        machine.Bus.Write(0xD00D, 0xFF);
        machine.Bus.Write(0xD00E, 0xFF);
        machine.RunFrame();

        // This list has no jump back.
        machine.Bus.Write(0xD402, 0x00);
        machine.Bus.Write(0xD403, 0x30);
        machine.RunFrame();
        RunTo(machine, 249, 0);
        machine.Bus.Write(0xD01E, 0);
        RunTo(machine, 251, 0);
        machine.Bus.Read(0xD00C).Should().Be(collides ? (byte)0x02 : (byte)0x00);
        machine.Bus.Read(0xD004).Should().Be(collides ? (byte)0x04 : (byte)0x00, "the blanking code reads as lit PF2 pixels");
    }
}
