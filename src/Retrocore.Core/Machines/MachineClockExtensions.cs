// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  Running a machine for a span of emulated time, by its clock.
/// </summary>
public static class MachineClockExtensions
{
    /// <summary>
    ///  Runs a machine until its clock has advanced by a span of emulated time, converted to whole ticks at the rate
    ///  the clock reports.
    /// </summary>
    /// <typeparam name="TMachine">The machine.</typeparam>
    /// <param name="machine">The machine.</param>
    /// <param name="duration">The emulated time.</param>
    /// <remarks>
    ///  <para>
    ///   The span is the whole ticks it holds. The machine runs in whole steps, so it ends at the last of those
    ///   ticks or a step past it, as long as no cycle takes more than four times the ticks the machine's
    ///   <see cref="IMachineClock.CyclesWithin"/> allows for. The rate is the clock's own: the Commodore 64's and the
    ///   VIC-20's are their CPUs' rates to the nearest hertz.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="duration"/> is negative.</exception>
    public static void RunFor<TMachine>(this TMachine machine, TimeSpan duration)
        where TMachine : IMachine, IMachineClock
    {
        ArgumentNullException.ThrowIfNull(machine);
        ArgumentOutOfRangeException.ThrowIfLessThan(duration, TimeSpan.Zero);
        ClockRate rate = machine.TicksPerSecond;
        UInt128 span = (UInt128)(ulong)duration.Ticks * rate.Numerator;
        UInt128 ticks = span / ((UInt128)rate.Denominator * TimeSpan.TicksPerSecond);

        // A quarter of each estimate at a time, so a machine whose cycles can take several ticks, as the BBC's
        // stretched ones do, stays short of the end, then one cycle at a time to it.
        ulong end = machine.Ticks + (ulong)ticks;
        while (machine.Ticks < end)
        {
            int estimate = machine.CyclesWithin(end - machine.Ticks, int.MaxValue);
            machine.Run((ulong)Math.Max(1, estimate / 4));
        }
    }
}
