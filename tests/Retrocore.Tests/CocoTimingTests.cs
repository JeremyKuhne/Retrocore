// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Coco;
using System.Diagnostics;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Machine time stays independent of 6809 cycles across the SAM's speed modes.
/// </summary>
[TestClass]
public class CocoTimingTests
{
    /// <summary>
    ///  One second of machine time produces the same fields at either CPU speed.
    /// </summary>
    /// <param name="model">The board.</param>
    /// <param name="fast">Whether every CPU cycle is fast.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco1, false)]
    [DataRow(CocoModel.Coco1, true)]
    [DataRow(CocoModel.Coco2, false)]
    [DataRow(CocoModel.Coco2, true)]
    [DataRow(CocoModel.Coco3, false)]
    [DataRow(CocoModel.Coco3, true)]
    public void MachineSecondHasTheSameFieldRate(CocoModel model, bool fast)
    {
        CocoMachine machine = Create(model);
        IDebugTarget target = new CocoDebugTarget(machine);
        RecordingAudioTests audio = new();
        machine.Bus.Audio.Sink = audio;
        if (fast) { machine.Bus.Sam.Write(0xFFD9); }
        ulong ticks = (ulong)target.MachineHertz;
        ulong cycles = fast ? ticks : ticks / 2;
        target.RunCycles((int)cycles);
        target.CycleCount.Should().Be(cycles);
        target.MachineTicks.Should().Be(cycles * (fast ? 1UL : 2UL));
        double seconds = target.MachineTicks / target.MachineHertz;
        seconds.Should().BeApproximately(1, 0.000002);
        long fields = model == CocoModel.Coco3 ? machine.Bus.RequireCoco3Video().Fields : machine.Bus.RequireVideo().Fields;
        fields.Should().Be(59);

        // The GIME's field is a line longer than the VDG's.
        int lines = model == CocoModel.Coco3 ? 263 : 262;
        double rate = model == CocoModel.Coco3 ? 59.695 : 59.923;
        ((double)target.MachineTicks / (114 * lines)).Should().BeApproximately(rate, 0.001);
        target.ClockHertz.Should().Be(894_886);
        machine.Bus.Audio.Flush();
        // 1,789,772 time units fall 0.725 of a unit short of a second (143,181,818 every 80 s): 47,999.98 frames.
        audio.Frames.Should().Be(47_999);
    }

    /// <summary>
    ///  A field run partly slow and partly fast ends at the same time, including the GIME's line timer.
    /// </summary>
    /// <param name="model">The board.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco1)]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void MixedSpeedFieldEndsAtItsMachineTimeBoundary(CocoModel model)
    {
        CocoMachine machine = Create(model);
        IDebugTarget target = new CocoDebugTarget(machine);
        CocoGime? gime = machine.Bus.Gime;
        // $105 lines, plus the 1986 GIME's two, are the GIME's 263-line field. The timer is loaded first: enabling a
        // stopped timer's interrupt raises it.
        gime?.Write(0xFF95, 5);
        gime?.Write(0xFF94, 1);
        gime?.Write(0xFF92, CocoGime.TimerInterrupt);

        // A quarter of the field in slow cycles, half its units, and the rest in fast cycles.
        int field = 114 * (model == CocoModel.Coco3 ? 263 : 262);
        int slow = field / 4;
        int fast = field - (2 * slow);
        target.RunCycles(slow);
        machine.Bus.Sam.Write(0xFFD9);
        target.RunCycles(fast - 1);
        long Fields() => model == CocoModel.Coco3 ? machine.Bus.RequireCoco3Video().Fields : machine.Bus.RequireVideo().Fields;
        Fields().Should().Be(0);
        gime?.PendingIrq.Should().Be(0);
        target.StepCycle();
        Fields().Should().Be(1);
        target.MachineTicks.Should().Be((ulong)field);
        target.CycleCount.Should().Be((ulong)(slow + fast));
        gime?.PendingIrq.Should().Be(CocoGime.TimerInterrupt);
    }

    /// <summary>
    ///  Speed switches retain time already elapsed and RESET does not rewind the pacing clock.
    /// </summary>
    /// <param name="model">The board.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void MixedSpeedsAccumulateTimeWithoutChangingCycleCounts(CocoModel model)
    {
        CocoMachine machine = Create(model);
        IDebugTarget target = new CocoDebugTarget(machine);
        target.RunCycles(101);
        target.MachineTicks.Should().Be(202);
        machine.Bus.Sam.Write(0xFFD9);
        target.RunCycles(203);
        target.MachineTicks.Should().Be(405);
        machine.Bus.Sam.Write(0xFFD8);
        target.RunCycles(307);
        target.MachineTicks.Should().Be(1019);
        target.CycleCount.Should().Be(611);
        machine.Reset();
        target.MachineTicks.Should().Be(1019);
        target.StepCycle();
        target.MachineTicks.Should().Be(1021);
    }

    /// <summary>
    ///  The address-dependent rate counts RAM reads slow on the CoCo 1 and 2; the CoCo 3 runs it all fast.
    /// </summary>
    /// <param name="model">The board.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco1)]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void AddressDependentExecutionCountsEachAccessTime(CocoModel model)
    {
        CocoMachine machine = Create(model);
        machine.Bus.Sam.Write(0xFFD7);
        IDebugTarget target = new CocoDebugTarget(machine);
        ulong expected = 0;
        int slow = 0;
        for (int cycle = 0; cycle < 1000; cycle++)
        {
            target.StepCycle();
            ProcessorCycle access = target.LastCycle;
            bool ram = model != CocoModel.Coco3 && access.Operation != BusOperation.None && access.Address < 0x8000;
            if (ram) { slow++; }
            expected += ram ? 2UL : 1UL;
        }

        if (model == CocoModel.Coco3) { slow.Should().Be(0); }
        else { slow.Should().BeGreaterThan(0).And.BeLessThan(1000); }

        target.CycleCount.Should().Be(1000);
        target.MachineTicks.Should().Be(expected);
    }

    /// <summary>
    ///  Each cycle of Extended Color BASIC booting and idling takes the time its bus access gives it at the slow,
    ///  address-dependent and fast (3) rates and in both maps: in the address-dependent rate 2 units for RAM, the
    ///  all-RAM map's upper 32K and PIA 0, and 1 for ROM, the other devices and dead cycles.
    /// </summary>
    [TestMethod]
    public void EveryCycleTakesItsAccessTime()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        CocoBus bus = machine.Bus;
        int slow = 0;
        int fast = 0;
        int slowHigh = 0;
        void Run(int cycles)
        {
            for (int cycle = 0; cycle < cycles; cycle++)
            {
                ulong before = bus.TimeUnits;
                machine.StepCycle();
                ProcessorCycle access = machine.LastCycle;
                bool slowAccess = access.Operation != BusOperation.None
                    && ((access.Address & 0xFFE0) == 0xFF00
                        || access.Address < 0x8000
                        || (bus.Sam.MapType1 && bus.Sam.MemorySize >= 2 && access.Address < 0xFF00));

                ulong expected = bus.Sam.Rate switch
                {
                    0 => 2UL,
                    1 => slowAccess ? 2UL : 1UL,
                    _ => 1UL
                };

                if (bus.Sam.Rate == 1) { _ = slowAccess ? slow++ : fast++; }
                if (bus.Sam.Rate == 1 && slowAccess && access.Address is >= 0x8000 and < 0xFF00) { slowHigh++; }
                if (bus.TimeUnits - before != expected)
                {
                    Assert.Fail($"Cycle {machine.Processor.CycleCount} at ${access.Address:X4} ({access.Operation}), rate {bus.Sam.Rate}.");
                }
            }
        }

        // The slow rate boots; the address-dependent rate and then the fast rate idle at OK.
        Run((int)(2 * CocoTiming.ClockHertz));
        bus.Sam.Write(0xFFD7);
        Run(200_000);
        bus.Sam.Write(0xFFD9);
        Run(50_000);
        CocoMachineTests.Screen(machine).Should().Contain("OK");

        slow.Should().BeGreaterThan(0);
        fast.Should().BeGreaterThan(0);
        slowHigh.Should().Be(0, "the ROMs are fast in the address-dependent rate");

        // The all-RAM map with 64K (M1 set, M0 clear), back in the address-dependent rate, with the ROMs copied into
        // its upper 32K as a ROM-to-RAM copy would; the code there now runs slow, as RAM.
        bus.Sam.Write(0xFFD8);
        bus.Sam.Write(0xFFDA);
        bus.Sam.Write(0xFFDD);
        byte[] roms = new byte[0x7F00];
        for (int address = 0x8000; address < 0xFF00; address++) { roms[address - 0x8000] = bus.Peek((ushort)address); }
        bus.Sam.Write(0xFFDF);
        bus.Sam.Rate.Should().Be(1);
        bus.Sam.MemorySize.Should().Be(2);
        bus.Sam.MapType1.Should().BeTrue();
        for (int address = 0x8000; address < 0xFF00; address++) { bus.Write((ushort)address, roms[address - 0x8000]); }
        Run(200_000);

        slowHigh.Should().BeGreaterThan(0, "the upper 32K's RAM runs slow");
    }

    /// <summary>
    ///  DebugSession's boot duration uses machine time, including a CPU speed switch.
    /// </summary>
    /// <param name="fast">Whether the CPU runs fast.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DebugBootUsesMachineTime(bool fast)
    {
        CocoMachine machine = Create(CocoModel.Coco2);
        IDebugTarget target = new CocoDebugTarget(machine);
        if (fast) { machine.Bus.Sam.Write(0xFFD9); }
        DebugSession session = Session(target);

        // 35,974 ticks: not a whole number of slow batches, so a tick budget run as cycles would overshoot.
        ulong due = (ulong)(0.0201 * target.MachineHertz);
        Invoke(session, "Boot", 0.0201);
        target.MachineTicks.Should().BeInRange(due, due + 16, "only the last cycle and instruction may pass the boot's end");
        double expected = target.ClockHertz * 0.0201 * (fast ? 2 : 1);
        ((double)target.CycleCount).Should().BeApproximately(expected, 8);

        // The launch's own boot, before a program loads, counts the same machine time.
        ulong ticks = target.MachineTicks;
        ulong cycles = target.CycleCount;
        ((CocoDebugTarget)target).Boot(0.0201);
        (target.MachineTicks - ticks).Should().BeInRange(due, due + 16);
        ((double)(target.CycleCount - cycles)).Should().BeApproximately(expected, 8);
    }

    /// <summary>
    ///  A machine-tick budget becomes CPU cycles that cannot outrun it at the slow rate; other targets keep one to one.
    /// </summary>
    [TestMethod]
    public void CycleBudgetsFitTheirMachineTicks()
    {
        IDebugTarget coco = new CocoDebugTarget(Create(CocoModel.Coco2));
        coco.CyclesWithin(255, 256).Should().Be(127);
        coco.CyclesWithin(512, 256).Should().Be(255);
        coco.CyclesWithin(10_000, 256).Should().Be(256);
        coco.CyclesWithin(1, 256).Should().Be(1);
        coco.RunWithinMachineTicks(255, 256);
        coco.CycleCount.Should().Be(127);
        coco.MachineTicks.Should().Be(254);

        IDebugTarget bbc = new BbcDebugTarget(new BbcMachine(new BbcRoms(new byte[0x4000], new byte[960])));
        bbc.CyclesWithin(255, 256).Should().Be(255);
        bbc.CyclesWithin(0, 256).Should().Be(1);
    }

    /// <summary>
    ///  The debugger's due clock counts old and new speeds once, and its speed report keeps CPU hertz separate.
    /// </summary>
    [TestMethod]
    public void DebugPacingAndMeasurementUseElapsedMachineTime()
    {
        CocoMachine machine = Create(CocoModel.Coco2);
        IDebugTarget target = new CocoDebugTarget(machine);
        DebugSession session = Session(target);
        Invoke(session, "StartMeasuring");
        Set(session, "_measureTime", Stopwatch.GetTimestamp() - Stopwatch.Frequency);
        target.RunCycles(100_000);
        machine.Bus.Sam.Write(0xFFD9);
        target.RunCycles(100_000);
        Invoke(session, "Measure");
        JsonObject speed = (JsonObject)(Invoke(session, "SpeedJson", true) ?? throw new AssertFailedException("No speed report."));

        double actual = speed["actual"]?.GetValue<double>() ?? throw new AssertFailedException("No measured speed.");
        double hertz = speed["hertz"]?.GetValue<double>() ?? throw new AssertFailedException("No CPU hertz.");
        (hertz / actual).Should().BeApproximately(200_000 * target.MachineHertz / 300_000, 5_000);

        long origin = Stopwatch.GetTimestamp() - Stopwatch.Frequency / 20;
        object[] args = [origin, target.MachineTicks];
        ulong earliest = target.MachineTicks + (ulong)(Stopwatch.GetElapsedTime(origin).TotalSeconds * target.MachineHertz);
        ulong due = (ulong)(Invoke(session, "Due", args) ?? throw new AssertFailedException("No due time."));
        ulong latest = target.MachineTicks + (ulong)(Stopwatch.GetElapsedTime(origin).TotalSeconds * target.MachineHertz);
        if ((long)args[0] != origin)
        {
            due.Should().Be(target.MachineTicks + (ulong)(target.MachineHertz / 100));
        }
        else
        {
            due.Should().BeInRange(earliest, latest);
        }

        target.RunCycles(1);
        target.CycleCount.Should().Be(200_001);
        target.MachineTicks.Should().Be(300_001);
    }

    /// <summary>
    ///  A target whose machine time is its CPU clock keeps counting boot time in CPU steps, even where its bus
    ///  stretches cycles, as the BBC Micro's 1 MHz devices do.
    /// </summary>
    [TestMethod]
    public void DebugBootOnABbcStillCountsCpuSteps()
    {
        // LDA $FE40 (the system VIA, a stretched access) / JMP back.
        byte[] mos = new byte[0x4000];
        mos[0] = 0xAD;
        mos[1] = 0x40;
        mos[2] = 0xFE;
        mos[3] = 0x4C;
        mos[4] = 0x00;
        mos[5] = 0xC0;
        mos[0x3FFC] = 0x00;
        mos[0x3FFD] = 0xC0;
        BbcMachine machine = new(new BbcRoms(mos, new byte[960]));
        BbcDebugTarget target = new(machine);
        DebugSession session = Session(target);
        ulong start = machine.Processor.CycleCount;
        Invoke(session, "Boot", 0.01);
        ulong steps = machine.Processor.CycleCount - start;
        ulong expected = (ulong)(0.01 * target.ClockHertz);
        steps.Should().BeInRange(expected, expected + 8);
        target.CycleCount.Should().BeGreaterThan(steps + 1000);
    }

    private static DebugSession Session(IDebugTarget target)
    {
        DebugSession session = new();
        Set(session, "_target", target);
        MediaSpeedPolicy policy = new(target);
        policy.Set(tape: true, MediaSpeed.Normal);
        Set(session, "_mediaSpeed", policy);
        return session;
    }

    private static void Set(DebugSession session, string name, object value) =>
        (typeof(DebugSession).GetField(name, BindingFlags.Instance | BindingFlags.NonPublic) ?? throw new AssertFailedException($"No field {name}."))
            .SetValue(session, value);

    private static object? Invoke(DebugSession session, string name, params object[] args) =>
        (typeof(DebugSession).GetMethod(name, BindingFlags.Instance | BindingFlags.NonPublic) ?? throw new AssertFailedException($"No method {name}."))
            .Invoke(session, args);

    private static CocoMachine Create(CocoModel model)
    {
        // LDA $00 / BRA back to LDA: independently supplied bus accesses, including a RAM read.
        byte[] rom = new byte[model == CocoModel.Coco3 ? 0x8000 : 0x2000];
        int code = model == CocoModel.Coco3 ? 0x2000 : 0;
        rom[code] = 0x96;
        rom[code + 1] = 0x00;
        rom[code + 2] = 0x20;
        rom[code + 3] = 0xFC;
        rom[^2] = 0xA0;
        CocoRoms roms = model == CocoModel.Coco3 ? CocoRoms.ForCoco3(rom) : CocoRoms.ForCoco12(rom, []);
        return new(new() { Model = model, RamKilobytes = model == CocoModel.Coco3 ? 128 : 64 }, roms);
    }
}
