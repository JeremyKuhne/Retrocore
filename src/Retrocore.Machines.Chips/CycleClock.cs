// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A count of the clock cycles a machine has run, which chips that keep time lazily read to catch up to.
/// </summary>
/// <remarks>
///  <para>
///   A machine advances it where it would have ticked those chips, once a cycle; the chips then do a cycle's work
///   only when something reads or changes them, or when an event of theirs is due.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class CycleClock
{
    /// <summary>
    ///  Gets the cycles run.
    /// </summary>
    public long Cycles { get; private set; }

    /// <summary>
    ///  Gets the count from which a chip on the clock may show something new: an interrupt, an output.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The chips lower it to their next event, and to the present when a register access or a pin changes them. A
    ///   machine that keeps what they show can look at them again only once <see cref="Due"/>: it sets this back
    ///   with <see cref="Rest"/>, looks, and wakes it with each chip's next event.
    ///  </para>
    /// </remarks>
    public long NextEvent { get; private set; }

    /// <summary>
    ///  Gets whether the clock has reached <see cref="NextEvent"/>.
    /// </summary>
    public bool Due => Cycles >= NextEvent;

    /// <summary>
    ///  Counts a cycle.
    /// </summary>
    public void Advance() => Cycles++;

    /// <summary>
    ///  Counts multiple cycles.
    /// </summary>
    /// <param name="cycles">The cycles to count.</param>
    public void Advance(long cycles) => Cycles += cycles;

    /// <summary>
    ///  Brings <see cref="NextEvent"/> to a count, if that is sooner.
    /// </summary>
    /// <param name="cycle">The count from which a chip may show something new.</param>
    public void Wake(long cycle)
    {
        if (cycle < NextEvent)
        {
            NextEvent = cycle;
        }
    }

    /// <summary>
    ///  Puts <see cref="NextEvent"/> off forever, before a machine looks at its chips and wakes it with their events.
    /// </summary>
    public void Rest() => NextEvent = long.MaxValue;

    /// <summary>
    ///  Sets the clock back to a count and next event a machine captured from it, before restoring the chips on it.
    /// </summary>
    /// <param name="cycles">The captured <see cref="Cycles"/>.</param>
    /// <param name="nextEvent">The captured <see cref="NextEvent"/>.</param>
    public void Restore(long cycles, long nextEvent)
    {
        Cycles = cycles;
        NextEvent = nextEvent;
    }
}
