// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The lazy <see cref="Via6522"/> against <see cref="ReferenceVia6522"/>, the VIA as it was ticked every cycle: the
///  same random schedule of register accesses, pin changes and resets, with the interrupt and every output compared
///  every cycle and every register at random moments.
/// </summary>
/// <remarks>
///  <para>
///   Comparing the registers forces the lazy VIA to catch up, so they are compared only now and then, leaving runs of
///   cycles for its timers to cross in one step; the interrupt and the outputs, which it brings up to date only at
///   events, are compared every cycle.
///  </para>
/// </remarks>
[TestClass]
public class Via6522LazyTimerTests
{
    private const int Cycles = 400_000;

    /// <summary>
    ///  A random schedule, with timers short enough to run out often.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    /// <param name="busy">One cycle in this many has an access or a pin change.</param>
    [TestMethod]
    [DataRow(1, 8)]
    [DataRow(2, 30)]
    [DataRow(3, 200)]
    [DataRow(4, 1000)]
    [DataRow(5, 50)]
    [DataRow(6, 5)]
    public void LazyTimersMatchTickingEveryCycle(int seed, int busy)
    {
        Random random = new(seed);
        CycleClock clock = new();
        Via6522 lazy = new(clock);
        ReferenceVia6522 reference = new();
        Outputs seen = new(lazy, reference.Peek(2));
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            if (random.Next(busy) == 0)
            {
                Operate(random, lazy, reference, out string done, wideTimers: false);
                Compare(lazy, reference, cycle, done);
                seen = seen.Check(lazy, reference.Peek(2), $"cycle {cycle}'s {done}");
            }

            clock.Advance();
            reference.Tick();
            Compare(lazy, reference, cycle, "tick");
            seen = seen.Check(lazy, reference.Peek(2), $"cycle {cycle}'s tick");
            if (random.Next(64) == 0)
            {
                CompareRegisters(lazy, reference, cycle);
            }
        }
    }

    /// <summary>
    ///  Long silences between accesses, with timers loaded from their whole range, so the lazy VIA crosses thousands of
    ///  cycles at a time: a one-shot timer wrapping through $FFFF again and again, timer 2 likewise, and free-running
    ///  timer 1 toggling PB7 many times between looks.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void LazyTimersMatchAcrossLongSilences(int seed)
    {
        Random random = new(seed);
        CycleClock clock = new();
        Via6522 lazy = new(clock);
        ReferenceVia6522 reference = new();
        for (int access = 0; access < 300; access++)
        {
            Operate(random, lazy, reference, out string done, wideTimers: true);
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
    ///  A VIA without a machine's clock keeps its own, which <see cref="Via6522.Tick"/> advances; one on a machine's
    ///  clock refuses it, as the machine advances the clock instead.
    /// </summary>
    [TestMethod]
    public void TickAdvancesOnlyTheVIAsOwnClock()
    {
        Via6522 own = new();
        own.Write(4, 3);
        own.Write(5, 0);
        own.Write(14, 0xC0);
        for (int i = 0; i < 5; i++) { own.Tick(); }
        own.InterruptRequested.Should().BeTrue("timer 1 loaded with 3 runs out after 5 cycles");

        Via6522 bound = new(new CycleClock());
        Action tick = bound.Tick;
        tick.Should().Throw<InvalidOperationException>();
    }

    private static void Operate(
        Random random,
        Via6522 lazy,
        ReferenceVia6522 reference,
        out string done,
        bool wideTimers)
    {
        byte register = (byte)random.Next(16);
        byte value = wideTimers ? (byte)random.Next(256) : register switch
        {
            // Short counts, so the timers run out and the generated shift clock runs within a few cycles, now and
            // then a long one.
            4 or 6 or 8 => random.Next(8) == 0 ? (byte)random.Next(256) : (byte)random.Next(12),
            5 or 7 or 9 => random.Next(8) == 0 ? (byte)random.Next(256) : (byte)0,
            _ => (byte)random.Next(256)
        };

        switch (random.Next(100))
        {
            case < 40:
                lazy.Write(register, value);
                reference.Write(register, value);
                done = $"write {register} = ${value:X2}";
                return;
            case < 55:
                lazy.Read(register).Should().Be(reference.Read(register), $"reading {register}");
                done = $"read {register}";
                return;
            case < 62:
                bool ca1 = !reference.CA1;
                lazy.CA1 = ca1;
                reference.CA1 = ca1;
                done = "CA1";
                return;
            case < 67:
                bool ca2 = !reference.CA2;
                lazy.CA2 = ca2;
                reference.CA2 = ca2;
                done = "CA2";
                return;
            case < 77:
                bool cb1 = !reference.CB1;
                lazy.CB1 = cb1;
                reference.CB1 = cb1;
                done = "CB1";
                return;
            case < 82:
                bool cb2 = !reference.CB2;
                lazy.CB2 = cb2;
                reference.CB2 = cb2;
                done = "CB2";
                return;
            case < 86:
                lazy.PortAInput = value;
                reference.PortAInput = value;
                done = $"port A input ${value:X2}";
                return;
            case < 98:
                // Mostly PB6 toggling, which timer 2 counts in its pulse mode.
                byte portB = random.Next(4) == 0 ? value : (byte)(reference.PortBInput ^ 0x40);
                lazy.PortBInput = portB;
                reference.PortBInput = portB;
                done = $"port B input ${portB:X2}";
                return;
            default:
                lazy.Reset();
                reference.Reset();
                done = "reset";
                return;
        }
    }

    private static void Compare(Via6522 lazy, ReferenceVia6522 reference, int cycle, string done)
    {
        string because = $"after cycle {cycle}'s {done}";
        lazy.InterruptRequested.Should().Be(reference.InterruptRequested, because);
        lazy.PortA.Should().Be(reference.PortA, because);
        lazy.PortB.Should().Be(reference.PortB, because);
        lazy.PortAOutput.Should().Be(reference.PortAOutput, because);
        lazy.PortBOutput.Should().Be(reference.PortBOutput, because);
        lazy.CA2Output.Should().Be(reference.CA2Output, because);
        lazy.CB2Output.Should().Be(reference.CB2Output, because);
        lazy.CB1Output.Should().Be(reference.CB1Output, because);
    }

    // What the VIA drives, and the count it keeps of their changes, which must move whenever they do. Port B's
    // direction comes from the reference, as reading the lazy VIA's register would catch it up.
    private readonly record struct Outputs(
        byte PortAOutput,
        byte PortBOutput,
        byte DrivenB,
        bool CA2,
        bool CB2,
        bool CB1,
        uint Version)
    {
        public Outputs(Via6522 via, byte directionB)
            : this(
                via.PortAOutput,
                via.PortBOutput,
                (byte)(via.PortB & directionB),
                via.CA2Output,
                via.CB2Output,
                via.CB1Output,
                via.OutputVersion)
        {
        }

        public Outputs Check(Via6522 via, byte directionB, string after)
        {
            Outputs now = new(via, directionB);
            if (now with { Version = Version } != this)
            {
                now.Version.Should().NotBe(Version, $"the outputs changed from {this} to {now} after {after}");
            }

            return now;
        }
    }

    private static void CompareRegisters(Via6522 lazy, ReferenceVia6522 reference, int cycle)
    {
        for (byte register = 0; register < 16; register++)
        {
            lazy.Peek(register).Should().Be(reference.Peek(register), $"register {register} after cycle {cycle}");
        }
    }
}
