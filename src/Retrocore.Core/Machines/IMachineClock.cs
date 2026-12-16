// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  A machine's time: the clock a host paces it by in real time, and the CPU rate its budgets are counted in.
/// </summary>
/// <remarks>
///  <para>
///   On most machines both are the CPU's cycles. Where the CPU's speed changes, as the Color Computer 3's and the Apple
///   III's do, the clock is a fixed master clock and the CPU's rate is only a reference, but for the Model 4's,
///   which still counts the CPU's cycles (see <see cref="TicksPerSecond"/>); where the CPU can be held, as the
///   Atari's is by its video's memory accesses, the clock counts the bus's cycles, DMA included.
///  </para>
/// </remarks>
public interface IMachineClock
{
    /// <summary>
    ///  Gets the clock's ticks since the machine was made: they only go up, and a reset keeps them; only restoring a
    ///  captured <see cref="IMachineState"/> takes them back, to the capture's.
    /// </summary>
    ulong Ticks { get; }

    /// <summary>
    ///  Gets the rate <see cref="Ticks"/> counts at now, as an exact ratio.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is fixed on every machine but the Model 4, whose clock is still its CPU's cycles, so it is the rate of the
    ///   speed its CPU runs at now. The Apple II's, the VIC-20's and the Commodore 64's are their CPUs' rates to the
    ///   nearest hertz, as the debugger and Desktop have always paced them; the Apple III's and the Color Computer's
    ///   are the crystals' fractions.
    ///  </para>
    /// </remarks>
    ClockRate TicksPerSecond { get; }

    /// <summary>
    ///  Gets the CPU's cycles a second that budgets, typing paces and throughput are counted in, which is not
    ///  necessarily the rate time passes at.
    /// </summary>
    int ReferenceHertz { get; }

    /// <summary>
    ///  Estimates how many CPU cycles fit in a number of <see cref="Ticks"/>: at least one, as a cycle cannot be split,
    ///  and at most <paramref name="maximum"/>.
    /// </summary>
    /// <param name="ticks">The ticks left.</param>
    /// <param name="maximum">The most cycles wanted.</param>
    /// <returns>The cycles.</returns>
    int CyclesWithin(ulong ticks, int maximum);

    /// <summary>
    ///  Estimates how many CPU cycles fit in some ticks of a clock that ticks once a cycle, as most machines' do.
    /// </summary>
    /// <param name="ticks">The ticks left.</param>
    /// <param name="maximum">The most cycles wanted.</param>
    /// <returns>The cycles: the ticks, but at least one and at most <paramref name="maximum"/>.</returns>
    static int OneCycleATick(ulong ticks, int maximum) => (int)Math.Clamp(ticks, 1UL, (ulong)Math.Max(1, maximum));

    /// <summary>
    ///  Estimates how many CPU cycles fit in some ticks of a clock, assuming no cycle takes longer than the ratio of
    ///  the clock's rate to the CPU's: the estimate a machine without contention gives.
    /// </summary>
    /// <param name="ticks">The ticks left.</param>
    /// <param name="maximum">The most cycles wanted.</param>
    /// <param name="rate">The clock's rate.</param>
    /// <param name="referenceHertz">The CPU's cycles a second.</param>
    /// <returns>The cycles: at least one, and at most <paramref name="maximum"/>.</returns>
    static int Estimate(ulong ticks, int maximum, ClockRate rate, int referenceHertz)
    {
        double hertz = rate.Hertz;
        ulong cycles = hertz == referenceHertz ? ticks : (ulong)((double)ticks * referenceHertz / hertz);
        return (int)Math.Clamp(cycles, 1UL, (ulong)Math.Max(1, maximum));
    }
}
