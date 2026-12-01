// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The 6532 RIOT and 6530 MIOT whose timers run lazily on a machine's clock, against
///  <see cref="ReferenceRiot6532"/> and <see cref="ReferenceMiot6530"/>, ticked every clock: the same random register
///  accesses, pin changes and resets, with runs of clocks between, short and long enough for the timer to run out
///  and count on through its 256 clocks many times, some ending on the clock it runs out.
/// </summary>
/// <remarks>
///  <para>
///   Each clock, the interrupt a machine would keep, looking again only once the clock is due, as the 4040 and the
///   VIAs' machines do, is compared first, before anything that would catch the chip up could hide a missed wake.
///  </para>
/// </remarks>
[TestClass]
public class RiotLazyTimerTests
{
    /// <summary>
    ///  The RIOT: the kept interrupt, the interrupt, the outputs and the timer's flag compared every clock but in
    ///  silent runs, the output count moving with the outputs, and every register now and then.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    public void RiotMatchesTickingEveryClock(int seed)
    {
        Random random = new(seed);
        CycleClock clock = new();
        Riot6532 lazy = new(clock);
        ReferenceRiot6532 reference = new();
        bool kept = false;
        (byte A, byte B) outputs = (lazy.PortAOutput, lazy.PortBOutput);
        uint version = lazy.OutputVersion;
        for (int operation = 0; operation < 4000; operation++)
        {
            int address = random.Next(32);
            byte value = Value(random, address);
            string done;
            switch (random.Next(10))
            {
                case < 4:
                    lazy.Write(address, value);
                    reference.Write(address, value);
                    done = $"write {address} = ${value:X2}";
                    break;
                case < 7:
                    lazy.Read(address).Should().Be(reference.Read(address), $"read {address} at operation {operation}");
                    done = $"read {address}";
                    break;
                case < 9:
                    lazy.SetPortA(value);
                    reference.SetPortA(value);
                    lazy.PortBInput = reference.PortBInput = (byte)~value;
                    done = $"port A ${value:X2}";
                    break;
                default:
                    lazy.Reset();
                    reference.Reset();
                    done = "reset";
                    break;
            }

            int run = Run(random);
            bool silent = random.Next(3) == 0;
            bool stopAtRunOut = random.Next(2) == 0;
            for (int tick = 0; tick <= run; tick++)
            {
                if (!silent || tick == run)
                {
                    bool keptIrq = KeptInterrupt(clock, lazy, ref kept);
                    (byte A, byte B) now = (lazy.PortAOutput, lazy.PortBOutput);
                    if (keptIrq != reference.InterruptRequested
                        || lazy.InterruptRequested != reference.InterruptRequested
                        || lazy.TimerExpired != reference.TimerExpired
                        || now != (reference.PortAOutput, reference.PortBOutput))
                    {
                        string at = $"clock {tick} of {run} after operation {operation}, {done}";
                        keptIrq.Should().Be(reference.InterruptRequested, $"the kept interrupt at {at}");
                        lazy.InterruptRequested.Should().Be(reference.InterruptRequested, at);
                        lazy.TimerExpired.Should().Be(reference.TimerExpired, at);
                        now.Should().Be((reference.PortAOutput, reference.PortBOutput), at);
                    }

                    uint nowVersion = lazy.OutputVersion;
                    if (now != outputs)
                    {
                        nowVersion.Should().NotBe(version, $"the outputs changed at clock {tick} after {done}");
                    }

                    outputs = now;
                    version = nowVersion;
                }

                if (tick == run) { break; }
                bool before = reference.TimerExpired;
                clock.Advance();
                reference.Tick();

                // Now and then the next access comes in the clock the timer ran out, whose flag it does not clear.
                if (stopAtRunOut && !before && reference.TimerExpired) { run = tick + 1; }
            }

            if (random.Next(8) == 0)
            {
                for (int register = 0; register < 32; register++)
                {
                    byte expected = reference.Peek(register);
                    lazy.Peek(register).Should().Be(expected, $"register {register}, operation {operation}");
                }
            }
        }
    }

    /// <summary>
    ///  The MIOT, whose PB7 is its interrupt while an input: the kept interrupt, the interrupt and the outputs
    ///  compared every clock but in silent runs, the output count moving with the outputs, and every register now and
    ///  then.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void MiotMatchesTickingEveryClock(int seed)
    {
        Random random = new(seed);
        CycleClock clock = new();
        Miot6530 lazy = new(clock);
        ReferenceMiot6530 reference = new();
        bool kept = false;
        (byte A, byte B) outputs = (lazy.PortAOutput, lazy.PortBOutput);
        uint version = lazy.OutputVersion;
        for (int operation = 0; operation < 4000; operation++)
        {
            int address = random.Next(16);
            byte value = Value(random, address);
            string done;
            switch (random.Next(10))
            {
                case < 4:
                    lazy.Write(address, value);
                    reference.Write(address, value);
                    done = $"write {address} = ${value:X2}";
                    break;
                case < 8:
                    lazy.Read(address).Should().Be(reference.Read(address), $"read {address} at operation {operation}");
                    done = $"read {address}";
                    break;
                case < 9:
                    lazy.PortAInput = reference.PortAInput = value;
                    lazy.PortBInput = reference.PortBInput = (byte)~value;
                    done = $"inputs ${value:X2}";
                    break;
                default:
                    lazy.Reset();
                    reference.Reset();
                    done = "reset";
                    break;
            }

            int run = Run(random);
            bool silent = random.Next(3) == 0;
            bool stopAtRunOut = random.Next(2) == 0;
            for (int tick = 0; tick <= run; tick++)
            {
                if (!silent || tick == run)
                {
                    bool keptIrq = KeptInterrupt(clock, lazy, ref kept);
                    (byte A, byte B) now = (lazy.PortAOutput, lazy.PortBOutput);
                    if (keptIrq != reference.InterruptRequested
                        || lazy.InterruptRequested != reference.InterruptRequested
                        || now != (reference.PortAOutput, reference.PortBOutput))
                    {
                        string at = $"clock {tick} of {run} after operation {operation}, {done}";
                        keptIrq.Should().Be(reference.InterruptRequested, $"the kept interrupt at {at}");
                        lazy.InterruptRequested.Should().Be(reference.InterruptRequested, at);
                        now.Should().Be((reference.PortAOutput, reference.PortBOutput), at);
                    }

                    uint nowVersion = lazy.OutputVersion;
                    if (now != outputs)
                    {
                        nowVersion.Should().NotBe(version, $"the outputs changed at clock {tick} after {done}");
                    }

                    outputs = now;
                    version = nowVersion;
                }

                if (tick == run) { break; }
                bool before = reference.TimerExpired;
                clock.Advance();
                reference.Tick();
                if (stopAtRunOut && !before && reference.TimerExpired) { run = tick + 1; }
            }

            if (random.Next(8) == 0)
            {
                for (int register = 0; register < 16; register++)
                {
                    byte expected = reference.Peek(register);
                    lazy.Peek(register).Should().Be(expected, $"register {register}, operation {operation}");
                }
            }
        }
    }

    /// <summary>
    ///  A RIOT on its own clock ticks as before; one on a machine's refuses to.
    /// </summary>
    [TestMethod]
    public void TickAdvancesOnlyTheChipsOwnClock()
    {
        // A count of 2 at one clock a count runs out on the third clock.
        Riot6532 own = new();
        own.Write(0x1C, 2);
        own.Tick();
        own.Tick();
        own.TimerExpired.Should().BeFalse("two clocks are short of the count's end");
        own.Tick();
        own.TimerExpired.Should().BeTrue("the third clock runs the count out");

        Riot6532 bound = new(new CycleClock());
        Action tick = bound.Tick;
        tick.Should().Throw<InvalidOperationException>();
    }

    // Timer loads short half the time so it runs out often, else from the whole range, its ends a quarter of that;
    // other values from the whole range, PA7 high half the time.
    private static byte Value(Random random, int address)
    {
        if ((address & 0x04) == 0) { return (byte)random.Next(256); }
        return random.Next(4) switch
        {
            0 or 1 => (byte)random.Next(8),
            2 => (byte)random.Next(256),
            _ => (byte)(random.Next(2) == 0 ? random.Next(2) : 254 + random.Next(2))
        };
    }

    // Mostly a few clocks, now and then thousands, and rarely enough for a long count at the 1024 prescaler.
    private static int Run(Random random) => random.Next(20) switch
    {
        0 => random.Next(300_000),
        < 5 => random.Next(3000),
        _ => random.Next(40)
    };

    // The interrupt as a machine keeps it: looked at again only once the clock is due, when it puts the next event
    // off, looks, and wakes the clock with the chip's.
    private static bool KeptInterrupt(CycleClock clock, RiotBase chip, ref bool kept)
    {
        if (clock.Due)
        {
            clock.Rest();
            kept = chip.InterruptRequested;
            clock.Wake(chip.NextEventCycle);
        }

        return kept;
    }
}
