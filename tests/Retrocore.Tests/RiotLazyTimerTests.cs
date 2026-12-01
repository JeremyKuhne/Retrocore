// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The 6532 RIOT and 6530 MIOT whose timers run lazily on a machine's clock, against
///  <see cref="ReferenceRiot6532"/> and <see cref="ReferenceMiot6530"/>, ticked every clock: the same random register
///  accesses, pin changes and resets, with runs of clocks between, short and long enough for the timer to run out
///  and count on through its 256 clocks many times.
/// </summary>
[TestClass]
public class RiotLazyTimerTests
{
    /// <summary>
    ///  The RIOT: the interrupt, the outputs and the timer's flag compared every clock, the output count moving with the
    ///  outputs, and every register now and then.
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
            for (int tick = 0; tick <= run; tick++)
            {
                string at = $"clock {tick} of {run} after operation {operation}, {done}";
                lazy.InterruptRequested.Should().Be(reference.InterruptRequested, at);
                lazy.TimerExpired.Should().Be(reference.TimerExpired, at);
                (byte A, byte B) now = (lazy.PortAOutput, lazy.PortBOutput);
                now.Should().Be((reference.PortAOutput, reference.PortBOutput), at);
                uint nowVersion = lazy.OutputVersion;
                if (now != outputs) { nowVersion.Should().NotBe(version, $"the outputs changed at {at}"); }
                outputs = now;
                version = nowVersion;
                if (tick == run) { break; }
                clock.Advance();
                reference.Tick();
            }

            if (random.Next(8) == 0)
            {
                for (int register = 0; register < 32; register++)
                {
                    lazy.Peek(register).Should().Be(reference.Peek(register), $"register {register}, operation {operation}");
                }
            }
        }
    }

    /// <summary>
    ///  The MIOT, whose PB7 is its interrupt while an input: the interrupt and the outputs compared every clock, and
    ///  every register now and then.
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
            for (int tick = 0; tick <= run; tick++)
            {
                string at = $"clock {tick} of {run} after operation {operation}, {done}";
                lazy.InterruptRequested.Should().Be(reference.InterruptRequested, at);
                lazy.PortBOutput.Should().Be(reference.PortBOutput, at);
                if (tick == run) { break; }
                clock.Advance();
                reference.Tick();
            }

            if (random.Next(8) == 0)
            {
                for (int register = 0; register < 16; register++)
                {
                    lazy.Peek(register).Should().Be(reference.Peek(register), $"register {register}, operation {operation}");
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
        Riot6532 own = new();
        own.Write(0x1C, 2);
        for (int i = 0; i < 4; i++) { own.Tick(); }
        own.TimerExpired.Should().BeTrue("a count of 2 at one clock a count runs out within four clocks");

        Riot6532 bound = new(new CycleClock());
        Action tick = bound.Tick;
        tick.Should().Throw<InvalidOperationException>();
    }

    // Timer loads mostly short, so it runs out often, now and then long.
    private static byte Value(Random random, int address) =>
        (address & 0x04) != 0 && random.Next(4) != 0 ? (byte)random.Next(8) : (byte)random.Next(256);

    // Mostly a few clocks, now and then thousands, past the 1024 prescaler's counts and the 256 after running out.
    private static int Run(Random random) => random.Next(10) switch
    {
        0 => random.Next(300_000),
        1 or 2 => random.Next(3000),
        _ => random.Next(40)
    };
}
