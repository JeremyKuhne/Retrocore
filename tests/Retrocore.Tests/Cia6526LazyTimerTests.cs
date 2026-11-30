// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The lazy <see cref="Cia6526"/> against <see cref="ReferenceCia6526"/>, the CIA as it was ticked every cycle: the
///  same random schedule of register accesses, pin changes, time-of-day ticks and resets, with the interrupt and every
///  output compared every cycle and every register at random moments, for both revisions.
/// </summary>
/// <remarks>
///  <para>
///   Comparing the registers forces the lazy CIA to catch up, so they are compared only now and then, leaving runs of
///   cycles for its timers to cross in one step; the interrupt and the outputs, which it brings up to date only at
///   events, are compared every cycle.
///  </para>
/// </remarks>
[TestClass]
public class Cia6526LazyTimerTests
{
    private const int Cycles = 400_000;

    /// <summary>
    ///  A random schedule, with timers short enough to run out often.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    /// <param name="busy">One cycle in this many has an access or a pin change.</param>
    /// <param name="revision">The chip.</param>
    [TestMethod]
    [DataRow(1, 8, Cia6526Revision.Mos6526)]
    [DataRow(2, 30, Cia6526Revision.Mos6526)]
    [DataRow(3, 200, Cia6526Revision.Mos6526)]
    [DataRow(4, 1000, Cia6526Revision.Mos6526)]
    [DataRow(5, 5, Cia6526Revision.Mos6526)]
    [DataRow(6, 8, Cia6526Revision.Mos8521)]
    [DataRow(7, 50, Cia6526Revision.Mos8521)]
    [DataRow(8, 400, Cia6526Revision.Mos8521)]
    public void LazyTimersMatchTickingEveryCycle(int seed, int busy, Cia6526Revision revision)
    {
        Random random = new(seed);
        CycleClock clock = new();
        Cia6526 lazy = new(clock, revision);
        ReferenceCia6526 reference = new(revision);
        var driven = Driven(lazy);
        uint version = lazy.OutputVersion;
        int tickedAlarms = 0;
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            if (random.Next(busy) == 0)
            {
                // A register access, or a change of CNT or FLAG, has the clock's machine look again at once.
                clock.Rest();
                bool wakes = Operate(random, lazy, reference, out string done, wideTimers: false);
                if (wakes)
                {
                    clock.Due.Should().BeTrue($"cycle {cycle}'s {done} changes the CIA");
                }

                Compare(lazy, reference, cycle, done);
                CheckOutputVersion(lazy, ref driven, ref version, $"cycle {cycle}'s {done}");
            }

            clock.Advance();
            reference.Tick();
            if (random.Next(300) == 0)
            {
                bool before = (reference.Peek(13) & 4) != 0;
                lazy.TodTick();
                reference.TodTick();
                if (!before && (reference.Peek(13) & 4) != 0) { tickedAlarms++; }
            }

            Compare(lazy, reference, cycle, "tick");
            CheckOutputVersion(lazy, ref driven, ref version, $"cycle {cycle}'s tick");
            if (random.Next(64) == 0)
            {
                CompareRegisters(lazy, reference, cycle);
            }
        }

        tickedAlarms.Should().BeGreaterThan(0, "the alarm is set a tenth ahead now and then, and the clock reaches it");
    }

    /// <summary>
    ///  Long silences between accesses, with timers loaded from their whole range, so the lazy CIA crosses thousands of
    ///  cycles at a time: continuous timers reloading again and again, timer B counting timer A's underflows, and PB6
    ///  and PB7 toggling between looks.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    /// <param name="revision">The chip.</param>
    [TestMethod]
    [DataRow(1, Cia6526Revision.Mos6526)]
    [DataRow(2, Cia6526Revision.Mos6526)]
    [DataRow(3, Cia6526Revision.Mos8521)]
    public void LazyTimersMatchAcrossLongSilences(int seed, Cia6526Revision revision)
    {
        Random random = new(seed);
        CycleClock clock = new();
        Cia6526 lazy = new(clock, revision);
        ReferenceCia6526 reference = new(revision);
        for (int access = 0; access < 300; access++)
        {
            _ = Operate(random, lazy, reference, out string done, wideTimers: true);
            CompareRegisters(lazy, reference, access);

            // Up to 200,000 cycles with nothing looking, then everything compared.
            int silence = random.Next(4) == 0 ? random.Next(200_000) : random.Next(3_000);
            for (int cycle = 0; cycle < silence; cycle++)
            {
                clock.Advance();
                reference.Tick();
            }

            Compare(lazy, reference, access, $"{silence} silent cycles after {done}");
            CompareRegisters(lazy, reference, access);
        }
    }

    /// <summary>
    ///  A started timer's underflow is the CIA's next event, and the clock is not due again until it comes, though the
    ///  timer counts meanwhile; a register access brings it due at once.
    /// </summary>
    [TestMethod]
    public void TheClockComesDueOnlyAtTheNextUnderflow()
    {
        CycleClock clock = new();
        Cia6526 cia = new(clock);
        cia.Write(4, 0x60);
        cia.Write(5, 0xEA);
        cia.Write(14, 0x11);
        for (int i = 0; i < 4; i++) { clock.Advance(); }
        cia.Peek(4).Should().Be(0x5E, "timer A started two cycles after its write and has counted twice");

        // The look a machine makes: put the next event off, look, wake it with the CIA's.
        clock.Rest();
        cia.InterruptRequested.Should().BeFalse();
        clock.Wake(cia.NextEventCycle);
        cia.NextEventCycle.Should().Be(clock.Cycles + 0xEA5E + 1, "the counter underflows on its count after 0");
        while (clock.Cycles < cia.NextEventCycle)
        {
            clock.Due.Should().BeFalse($"nothing changes at {clock.Cycles}");
            clock.Advance();
        }

        clock.Due.Should().BeTrue("the underflow has come");
        clock.Rest();
        cia.Read(0);
        clock.Due.Should().BeTrue("a register access may change what the CIA shows");
    }

    /// <summary>
    ///  A CIA without a machine's clock keeps its own, which <see cref="Cia6526.Tick"/> advances; one on a machine's
    ///  clock refuses it, as the machine advances the clock instead.
    /// </summary>
    [TestMethod]
    public void TickAdvancesOnlyTheCIAsOwnClock()
    {
        Cia6526 own = new(Cia6526Revision.Mos8521);
        own.Write(13, 0x81);
        own.Write(4, 2);
        own.Write(5, 0);
        own.Write(14, 0x11);
        for (int i = 0; i < 6; i++) { own.Tick(); }
        own.InterruptRequested.Should().BeTrue("timer A loaded with 2 runs out within six cycles of its start");

        Cia6526 bound = new(new CycleClock());
        Action tick = bound.Tick;
        tick.Should().Throw<InvalidOperationException>();
    }

    // Returns whether the operation is a register access or a change of CNT or FLAG, which wakes the clock.
    private static bool Operate(
        Random random,
        Cia6526 lazy,
        ReferenceCia6526 reference,
        out string done,
        bool wideTimers)
    {
        byte register = (byte)random.Next(16);
        byte value = wideTimers ? (byte)random.Next(256) : register switch
        {
            // Short counts, so the timers run out within a few cycles, now and then a long one.
            4 or 6 => random.Next(8) == 0 ? (byte)random.Next(256) : (byte)random.Next(12),
            5 or 7 => random.Next(8) == 0 ? (byte)random.Next(256) : (byte)0,
            _ => (byte)random.Next(256)
        };

        switch (random.Next(100))
        {
            case < 45:
                lazy.Write(register, value);
                reference.Write(register, value);
                done = $"write {register} = ${value:X2}";
                return true;
            case < 65:
                // The interrupt control register most of all, for its read in the cycle of an underflow.
                if (random.Next(3) == 0) { register = 13; }
                lazy.Read(register).Should().Be(reference.Read(register), $"reading {register}");
                done = $"read {register}";
                return true;
            case < 77:
                bool cnt = !reference.Cnt;
                lazy.Cnt = cnt;
                reference.Cnt = cnt;
                done = "CNT";
                return true;
            case < 84:
                bool flag = !reference.Flag;
                lazy.Flag = flag;
                reference.Flag = flag;
                done = "FLAG";
                return true;
            case < 88:
                bool sp = random.Next(2) == 0;
                lazy.SerialDataInput = sp;
                reference.SerialDataInput = sp;
                done = "SP";
                return false;
            case < 93:
                lazy.PortAInput = value;
                reference.PortAInput = value;
                lazy.PortBInput = (byte)~value;
                reference.PortBInput = (byte)~value;
                done = $"inputs ${value:X2}";
                return false;
            case < 97:
                lazy.TodTick();
                reference.TodTick();
                done = "TOD";
                return false;
            case < 99:
                // The alarm a tenth of a second ahead, which the time of day ticks into before long.
                byte tenths = reference.Peek(8);
                if (tenths >= 9)
                {
                    done = "no alarm";
                    return false;
                }

                byte control = reference.Peek(15);
                byte[] time = [reference.Peek(11), reference.Peek(10), reference.Peek(9), (byte)(tenths + 1)];
                Action<byte, byte>[] writes = [lazy.Write, reference.Write];
                foreach (Action<byte, byte> cia in writes)
                {
                    cia(15, (byte)(control | 0x80));
                    cia(11, time[0]);
                    cia(10, time[1]);
                    cia(9, time[2]);
                    cia(8, time[3]);
                    cia(15, control);
                }

                done = "alarm";
                return true;
            default:
                lazy.Reset();
                reference.Reset();
                done = "reset";
                return true;
        }
    }

    private static void Compare(Cia6526 lazy, ReferenceCia6526 reference, int cycle, string done)
    {
        string because = $"after cycle {cycle}'s {done}";
        lazy.InterruptRequested.Should().Be(reference.InterruptRequested, because);
        lazy.PortA.Should().Be(reference.PortA, because);
        lazy.PortB.Should().Be(reference.PortB, because);
        lazy.PortAOutput.Should().Be(reference.PortAOutput, because);
        lazy.PortBOutput.Should().Be(reference.PortBOutput, because);
        lazy.CntOutput.Should().Be(reference.CntOutput, because);
        lazy.SerialDataOutput.Should().Be(reference.SerialDataOutput, because);
    }

    // What the CIA drives.
    private static (byte A, byte B, bool Cnt, bool Sp) Driven(Cia6526 cia) =>
        (cia.PortAOutput, cia.PortBOutput, cia.CntOutput, cia.SerialDataOutput);

    // The count the CIA keeps of its outputs' changes must move whenever they do.
    private static void CheckOutputVersion(
        Cia6526 cia,
        ref (byte A, byte B, bool Cnt, bool Sp) driven,
        ref uint version,
        string after)
    {
        var now = Driven(cia);
        uint nowVersion = cia.OutputVersion;
        if (now != driven)
        {
            nowVersion.Should().NotBe(version, $"the outputs changed from {driven} to {now} after {after}");
        }

        driven = now;
        version = nowVersion;
    }

    private static void CompareRegisters(Cia6526 lazy, ReferenceCia6526 reference, int cycle)
    {
        for (byte register = 0; register < 16; register++)
        {
            lazy.Peek(register).Should().Be(reference.Peek(register), $"register {register} after cycle {cycle}");
        }
    }
}
