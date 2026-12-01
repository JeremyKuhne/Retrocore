// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The PIA given the machine's cycle count ends a C2 pulse lazily, exactly as the frozen one ticked every cycle
///  ends it.
/// </summary>
[TestClass]
public class Pia6821LazyPulseTests
{
    /// <summary>
    ///  A pulse is low through the rest of its access's cycle, whatever looks at it, and high once the count passes
    ///  that cycle; a later look changes <see cref="Pia6821.OutputVersion"/>.
    /// </summary>
    [TestMethod]
    public void PulseEndsWhenTheCountPassesItsCycle()
    {
        ulong cycle = 10;
        Pia6821 pia = new() { CycleCount = () => cycle };
        pia.Write(1, 0x2C);
        pia.Read(0);
        uint version = pia.OutputVersion;
        pia.CA2Output.Should().BeFalse();
        pia.OutputVersion.Should().Be(version, "the pulse's cycle isn't over");

        cycle++;
        pia.OutputVersion.Should().NotBe(version);
        pia.CA2Output.Should().BeTrue();
    }

    /// <summary>
    ///  A read in a later cycle finds the earlier pulse over before it starts its own, and a port B write's pulse
    ///  ends the same way.
    /// </summary>
    [TestMethod]
    public void LaterAccessesSettleFirst()
    {
        ulong cycle = 0;
        Pia6821 pia = new() { CycleCount = () => cycle };
        pia.Write(1, 0x2C);
        pia.Write(3, 0x2C);
        pia.Read(0);
        cycle++;
        pia.Write(2, 0x55);
        pia.CA2Output.Should().BeTrue("CA2's pulse began a cycle ago");
        pia.CB2Output.Should().BeFalse();
        cycle++;
        pia.CB2Output.Should().BeTrue();
    }

    /// <summary>
    ///  A port A read in a later cycle ends port B's earlier pulse before it starts its own, so neither outlasts its
    ///  cycle.
    /// </summary>
    [TestMethod]
    public void ReadSettlesTheOtherPortsPulse()
    {
        ulong cycle = 0;
        Pia6821 pia = new() { CycleCount = () => cycle };
        pia.Write(1, 0x2C);
        pia.Write(3, 0x2C);
        pia.Write(2, 0x55);
        cycle++;
        pia.Read(0);
        pia.CB2Output.Should().BeTrue("CB2's pulse began a cycle before the read restarted the count");
        pia.CA2Output.Should().BeFalse();
        cycle++;
        pia.CA2Output.Should().BeTrue();

        // In one cycle, both pulses run together and end together.
        pia.Read(0);
        pia.Write(2, 0xAA);
        pia.CA2Output.Should().BeFalse();
        pia.CB2Output.Should().BeFalse();
        cycle++;
        pia.CB2Output.Should().BeTrue();
        pia.CA2Output.Should().BeTrue();
    }

    /// <summary>
    ///  Random accesses, pin changes and cycle ends leave the lazy PIA showing what the frozen per-cycle one shows,
    ///  after every step; and an output never changes without <see cref="Pia6821.OutputVersion"/>.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    public void MatchesThePerCycleReference(int seed)
    {
        Random random = new(seed);
        ulong cycle = 0;
        Pia6821 lazy = new() { CycleCount = () => cycle };
        ReferencePia6821 reference = new();
        (bool, bool, byte, byte) shown = (lazy.CA2Output, lazy.CB2Output, lazy.PortAOutput, lazy.PortBOutput);
        uint version = lazy.OutputVersion;

        for (int step = 0; step < 50_000; step++)
        {
            int operation = random.Next(100);
            int register = random.Next(4);

            // Strobe and pulse modes, with the data registers selected, half the time a control register is written.
            byte value = random.Next(2) == 0 ? (byte)(random.Next(256) & 0x3F) : (byte)(0x24 | (random.Next(2) << 3));
            string what;
            switch (operation)
            {
                case < 30:
                    reference.Write(register, value);
                    lazy.Write(register, value);
                    what = $"write {register} = ${value:X2}";
                    break;
                case < 55:
                    reference.Read(register).Should().Be(lazy.Read(register), $"step {step} read {register}");
                    what = $"read {register}";
                    break;
                case < 85:
                    // The cycle ends: the reference ends its pulse, then the count moves on.
                    reference.Tick();
                    cycle++;
                    what = "cycle";
                    break;
                case < 89: reference.CA1 = lazy.CA1 = !lazy.CA1; what = "CA1"; break;
                case < 93: reference.CB1 = lazy.CB1 = !lazy.CB1; what = "CB1"; break;
                case < 95: reference.CA2 = lazy.CA2 = !lazy.CA2; what = "CA2"; break;
                case < 97: reference.CB2 = lazy.CB2 = !lazy.CB2; what = "CB2"; break;
                case < 98: reference.PortAInput = lazy.PortAInput = value; what = "port A input"; break;
                case < 99: reference.PortBInput = lazy.PortBInput = value; what = "port B input"; break;
                default: reference.Reset(); lazy.Reset(); what = "reset"; break;
            }

            // Look only some of the time, so a later access, not these looks, is sometimes what settles a pulse.
            if (random.Next(3) != 0)
            {
                continue;
            }

            string context = $"seed {seed}, step {step}, after {what}";
            lazy.CA2Output.Should().Be(reference.CA2Output, context);
            lazy.CB2Output.Should().Be(reference.CB2Output, context);
            lazy.ControlA.Should().Be(reference.ControlA, context);
            lazy.ControlB.Should().Be(reference.ControlB, context);
            lazy.InterruptA.Should().Be(reference.InterruptA, context);
            lazy.InterruptB.Should().Be(reference.InterruptB, context);
            lazy.PortAOutput.Should().Be(reference.PortAOutput, context);
            lazy.PortBOutput.Should().Be(reference.PortBOutput, context);
            for (int peek = 0; peek < 4; peek++)
            {
                lazy.Peek(peek).Should().Be(reference.Peek(peek), context);
            }

            (bool, bool, byte, byte) now = (lazy.CA2Output, lazy.CB2Output, lazy.PortAOutput, lazy.PortBOutput);
            if (now != shown)
            {
                lazy.OutputVersion.Should().NotBe(version, $"{context}: an output changed unseen");
            }

            shown = now;
            version = lazy.OutputVersion;
        }
    }
}
