// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Commodore.Vic20;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="MachineClockExtensions.RunFor{TMachine}(TMachine, TimeSpan)"/> runs a span of emulated time by the
///  machine's clock: the whole ticks the span holds at the clock's rate, to the last of them or a step past it.
/// </summary>
[TestClass]
public class MachineClockExtensionsTests
{
    /// <summary>
    ///  A clock that ticks once a step, the VIC-20's, ends exactly at the span's ticks, at its rate to the hertz.
    /// </summary>
    [TestMethod]
    public void AClockOfStepsEndsAtTheSpan()
    {
        Vic20Machine machine = new(new Vic20Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]));
        IMachineClock clock = machine;
        ulong start = clock.Ticks;
        machine.RunFor(TimeSpan.FromMilliseconds(250));
        ulong expected = (ulong)clock.ReferenceHertz / 4;
        (clock.Ticks - start).Should().Be(expected);
    }

    /// <summary>
    ///  The Atari's clock counts its machine cycles, DMA's included, which its <c>Run</c> counts too, so it also ends
    ///  exactly at the span's ticks.
    /// </summary>
    [TestMethod]
    public void TheAtariEndsAtTheSpanOfMachineCycles()
    {
        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size]));
        IMachineClock clock = machine;
        ulong start = clock.Ticks;
        machine.RunFor(TimeSpan.FromMilliseconds(20));
        ulong expected = clock.TicksPerSecond.Numerator / 50 / clock.TicksPerSecond.Denominator;
        (clock.Ticks - start).Should().Be(expected);
    }

    /// <summary>
    ///  The BBC's clock counts 2 MHz cycles, stretched ones included, so it ends at the span or within a step past
    ///  it, never short.
    /// </summary>
    [TestMethod]
    public void TheBbcEndsWithinAStepOfTheSpan()
    {
        BbcMachine machine = new(new BbcRoms(new byte[BbcRoms.RomSize], new byte[BbcRoms.CharacterRomSize]));
        IMachineClock clock = machine;
        ulong start = clock.Ticks;
        machine.RunFor(TimeSpan.FromMilliseconds(100));
        ulong run = clock.Ticks - start;
        run.Should().BeInRange(200_000UL, 200_002UL);
    }

    /// <summary>
    ///  No time runs nothing, and a negative span is refused.
    /// </summary>
    [TestMethod]
    public void NoTimeRunsNothing()
    {
        Vic20Machine machine = new(new Vic20Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]));
        IMachineClock clock = machine;
        ulong start = clock.Ticks;
        machine.RunFor(TimeSpan.Zero);
        clock.Ticks.Should().Be(start);
        Action negative = () => machine.RunFor(TimeSpan.FromTicks(-1));
        negative.Should().Throw<ArgumentOutOfRangeException>();
    }
}
