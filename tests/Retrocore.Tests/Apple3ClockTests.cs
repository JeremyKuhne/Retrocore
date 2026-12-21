// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple3;

namespace Retrocore.Tests;

/// <summary>
///  The Apple III's clocks: a host paces it on the 14.318 MHz master clock, in the slots' 1.02 MHz ticks, whatever
///  speed its 6502 runs at; the debugger's cycles stay the 6502's; and its sound is mixed at the VIAs' 14.318 MHz / 14.
///  These run on a made-up ROM; no fixture is used.
/// </summary>
[TestClass]
public class Apple3ClockTests
{
    // The master clock (157.5 MHz / 11) in thousandths of a dot: eleven seconds of it, and a slot clock tick.
    private const long ElevenSeconds = 157_500_000_000;
    private const int Tick = 14_000;

    /// <summary>
    ///  Verifies a debug target's machine ticks over its machine rate are the master clock's elapsed time at 1 MHz, at
    ///  2 MHz, and at both as the beam draws with video on, while RunCycles and CycleCount stay in the 6502's cycles.
    /// </summary>
    /// <param name="environment">The environment register: speed and video.</param>
    /// <param name="slow">Whether the 6502 runs at 1 MHz throughout.</param>
    /// <param name="mixed">Whether it changes speed with the beam.</param>
    [TestMethod]
    [DataRow((byte)0xFF, true, false, DisplayName = "1 MHz")]
    [DataRow((byte)0x5F, false, false, DisplayName = "2 MHz, video off")]
    [DataRow((byte)0x7F, false, true, DisplayName = "2 MHz, video on")]
    public void MachineTicksCountTheMasterClockAtAnySpeed(byte environment, bool slow, bool mixed)
    {
        (Apple3Machine machine, Apple3DebugTarget target) = Machine(environment);
        machine.Bus.IsSlow.Should().Be(slow);
        Apple3DebugTarget debug = target;
        debug.MachineHertz.Should().Be(11_250_000 / 11.0);

        ulong cycles = debug.CycleCount;
        ulong ticks = debug.MachineTicks;
        long time = machine.Time;
        const int Run = 100_000;
        debug.RunCycles(Run);

        (debug.CycleCount - cycles).Should().Be(Run);
        debug.CycleCount.Should().Be(machine.Cycles);
        debug.MachineTicks.Should().Be((ulong)(machine.Time / Tick));

        // Ticks over the rate are the master clock's seconds, to within a tick.
        long elapsed = machine.Time - time;
        double seconds = elapsed * 11 / (double)ElevenSeconds;
        ((debug.MachineTicks - ticks) / debug.MachineHertz).Should().BeApproximately(seconds, 1 / debug.MachineHertz);

        double slowTime = Run * 14_031d;
        double fastTime = Run * 7_516d;
        if (slow) { ((double)elapsed).Should().Be(slowTime); }
        else if (!mixed) { ((double)elapsed).Should().Be(fastTime); }
        else { ((double)elapsed).Should().BeInRange(fastTime + 100_000_000, slowTime - 100_000_000); }
    }

    /// <summary>
    ///  Verifies the cycles a debug target fits in a number of machine ticks never run past them, even at 1 MHz, the
    ///  slowest, and that its machine ticks go on across RESET.
    /// </summary>
    [TestMethod]
    public void CyclesWithinTicksNeverRunPastThem()
    {
        (Apple3Machine machine, Apple3DebugTarget target) = Machine(0xFF);
        Apple3DebugTarget debug = target;
        // From two ticks, as one gets a whole cycle: a cycle cannot be split.
        foreach (ulong ticks in (ulong[])[2, 450, 451, 100_000, 1_022_727])
        {
            long time = machine.Time;
            debug.RunCycles(debug.CyclesWithin(ticks, int.MaxValue));
            (machine.Time - time).Should().BeLessThanOrEqualTo((long)ticks * Tick);
        }

        ulong before = debug.MachineTicks;
        machine.Reset();
        debug.MachineTicks.Should().Be(before);
    }

    /// <summary>
    ///  Verifies the cycles a debug target fits in a number of machine ticks never run past the tick a deadline falls
    ///  on, however much of the current tick has gone, at 1 MHz and at 2 MHz, where a cycle is shorter than a tick:
    ///  unless one cycle is all it gives, as a cycle cannot be split.
    /// </summary>
    /// <param name="environment">The environment register: speed and video.</param>
    /// <param name="cycle">The cycle's length in thousandths of a dot.</param>
    [TestMethod]
    [DataRow((byte)0xFF, 14_031, DisplayName = "1 MHz")]
    [DataRow((byte)0x5F, 7_516, DisplayName = "2 MHz, video off")]
    public void CyclesWithinTicksCountTheTickAlreadyGone(byte environment, int cycle)
    {
        (Apple3Machine machine, Apple3DebugTarget target) = Machine(environment);
        Apple3DebugTarget debug = target;

        // A 1 MHz cycle moves the phase within a tick by 31, so 452 of them pass through every 31st.
        for (int step = 0; step < 2_000; step++)
        {
            foreach (ulong ticks in (ulong[])[1, 2, 3, 4, 10, 1_000])
            {
                long deadline = (long)(debug.MachineTicks + ticks) * Tick;
                int cycles = debug.CyclesWithin(ticks, int.MaxValue);
                if (cycles > 1) { (machine.Time + (long)cycles * cycle).Should().BeLessThanOrEqualTo(deadline); }
            }

            long time = machine.Time;
            debug.StepCycle();
            (machine.Time - time).Should().Be(cycle);
        }

        // Unthrottled, a host asks for the batch whatever the ticks; with none left, one cycle still runs.
        debug.CyclesWithin(ulong.MaxValue - debug.MachineTicks, 4_096).Should().Be(4_096);
        (machine.Time % Tick).Should().NotBe(0);
        debug.CyclesWithin(0, 4_096).Should().Be(1);
    }

    /// <summary>
    ///  Verifies the III's sound makes 48,000 frames for each second of the master clock, at any speed, where the
    ///  IIe's 1,020,500 Hz clock would make about 0.2% more.
    /// </summary>
    /// <param name="environment">The environment register: speed and video.</param>
    [TestMethod]
    [DataRow((byte)0xFF, DisplayName = "1 MHz")]
    [DataRow((byte)0x7F, DisplayName = "2 MHz, video on")]
    public void SoundIsMixedAtTheViaClock(byte environment)
    {
        (Apple3Machine machine, _) = Machine(environment);
        RecordingAudioTests sink = new();
        machine.Bus.Audio.Sink = sink;

        // 2.2 seconds is a whole 2,250,000 VIA ticks, and 105,600 frames.
        while (machine.Time < ElevenSeconds / 5) { machine.StepCycle(); }
        machine.Bus.Audio.Flush();
        long ticks = machine.Time / Tick;
        sink.Frames.Should().Be(ticks * 48_000 * 11 / 11_250_000);
        sink.Frames.Should().Be(105_600);
    }

    /// <summary>
    ///  Verifies beam breaks come at the first cycle that starts once the beam has reached a position's column, each position
    ///  once a frame, in order.
    /// </summary>
    /// <param name="environment">The environment register: speed and video.</param>
    [TestMethod]
    [DataRow((byte)0xFF, DisplayName = "1 MHz")]
    [DataRow((byte)0x5F, DisplayName = "2 MHz, video off")]
    [DataRow((byte)0x7F, DisplayName = "2 MHz, video on")]
    public void BeamBreaksComeAtEachPositionOnceAFrame(byte environment)
    {
        (Apple3Machine machine, Apple3DebugTarget target) = Machine(environment);
        target.HasBeam.Should().BeTrue();
        target.CycleBreak().Should().BeNull("no position is set");
        int[] positions = [0, 1, (100 * 65) + 39, (100 * 65) + 40, (191 * 65) + 64, 192 * 65, (261 * 65) + 64];
        target.SetBeamBreaks([.. positions.Reverse()]);

        // From where the beam is, the first positions reached are the ones left in this frame.
        int here = (machine.Line * 65) + machine.Column;
        int[] expected = [.. positions.Where(position => position > here), .. positions.Where(position => position <= here)];
        long start = machine.Time;
        long frame = start - (Apple3Machine.FrameLength - machine.TimeToBeam(0, 0));
        List<int> reached = [];
        while (reached.Count < positions.Length * 3)
        {
            while (target.CycleBreak() is { } position)
            {
                reached.Add(position);
                long due = (position / 65 * 912_000L) + (position % 65 * Tick);
                ((machine.Time - frame - due) % Apple3Machine.FrameLength).Should().BeInRange(0, 14_030, "a cycle is late at most");
            }

            target.StepCycle();
        }

        reached.Should().Equal([.. expected, .. expected, .. expected]);
        target.SetBeamBreaks([]);
        for (int cycle = 0; cycle < 40_000; cycle++)
        {
            target.StepCycle();
            target.CycleBreak().Should().BeNull();
        }

        // Cycles run or stepped without asking leave no stale break behind.
        target.SetBeamBreaks([0]);
        target.RunCycles(100_000);
        target.CycleBreak().Should().BeNull();
        long skipped = machine.Time + machine.TimeToBeam(0, 0) + Apple3Machine.FrameLength + 1_000_000;
        while (machine.Time < skipped) { target.StepCycle(); }
        target.CycleBreak().Should().BeNull();
        while (target.CycleBreak() is null) { target.StepCycle(); }
        machine.Line.Should().Be(0);
        machine.Column.Should().Be(0);
    }

    /// <summary>
    ///  Verifies a 1 MHz cycle that spans the start of two columns, which a cycle a little longer than a column does now
    ///  and then, breaks at both: the second at the next call, before the machine steps or, when the first did not stop,
    ///  after.
    /// </summary>
    /// <param name="step">Whether the machine steps between the two calls.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ACycleThatReachesTwoPositionsBreaksAtBoth(bool step)
    {
        const int Positions = 262 * 65;
        (Apple3Machine machine, Apple3DebugTarget target) = Machine(0xFF);
        target.SetBeamBreaks([.. Enumerable.Range(0, Positions)]);
        int last = (machine.Line * 65) + machine.Column;
        for (int cycle = 0; cycle < 100_000; cycle++)
        {
            target.StepCycle();
            int? position = target.CycleBreak();
            if (position is null) { continue; }
            position.Should().Be((last + 1) % Positions);
            last = position.Value;
            int next = (last + 1) % Positions;
            long until = machine.TimeToBeam(next / 65, next % 65);
            if (until <= Apple3Machine.FrameLength - Apple3Machine.SlowCycle) { continue; }

            // The beam has already reached the next column too.
            if (step) { target.StepCycle(); }
            target.CycleBreak().Should().Be(next);
            return;
        }

        Assert.Fail("No cycle spanned the start of two columns.");
    }

    // A machine on a made-up ROM that loops at $F000, with the environment register set through VIA 0.
    private static (Apple3Machine Machine, Apple3DebugTarget Target) Machine(byte environment)
    {
        byte[] rom = new byte[0x1000];
        rom[0] = 0x4C;                           // JMP $F000
        rom[2] = 0xF0;
        rom[0xFFC] = 0x00;
        rom[0xFFD] = 0xF0;
        Apple3Machine machine = new(new Apple3Roms(rom, new byte[256]));
        machine.Bus.Write(0xFFD3, 0xFF);         // VIA 0's port A drives the environment register
        machine.Bus.Write(0xFFDF, environment);
        machine.Bus.Environment.Should().Be(environment);
        return (machine, new Apple3DebugTarget(machine));
    }
}