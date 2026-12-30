// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  The loop that an MC6801's firmware waits in, for <see cref="M6801Microcomputer{TBus, TPins}.AllowSleep"/>: the state
///  it started a turn with, and while it sleeps, how far it has slept.
/// </summary>
internal sealed class M6801IdleLoop
{
    /// <summary>
    ///  The most E cycles a turn can take to be found. The Adam's disk drives' and Data Pack drives' take about 80.
    /// </summary>
    internal const int LongestTurn = 128;

    /// <summary>
    ///  The least cycles that <see cref="Limit"/> starts with.
    /// </summary>
    internal const int ShortestLimit = 8;

    /// <summary>
    ///  The internal RAM as it was at <see cref="MarkedCycle"/>.
    /// </summary>
    internal readonly byte[] MarkedRam = new byte[128];

    /// <summary>
    ///  What the ports' pins were when the loop last read them, by port from 1.
    /// </summary>
    internal readonly byte[] Pins = new byte[5];

    /// <summary>
    ///  The registers as they were at <see cref="MarkedCycle"/>.
    /// </summary>
    internal M6800Registers MarkedRegisters;

    /// <summary>
    ///  The cycle whose state is compared with, if <see cref="IsMarked"/>.
    /// </summary>
    internal ulong MarkedCycle;

    /// <summary>
    ///  The E cycles after which a later state is kept, as the kept one can be from before the loop. It doubles each
    ///  time, up to <see cref="LongestTurn"/>.
    /// </summary>
    internal int Limit = ShortestLimit;

    /// <summary>
    ///  Whether there is a state to compare with, since which nothing was done that a turn need not repeat.
    /// </summary>
    internal bool IsMarked;

    /// <summary>
    ///  The ports whose pins were read since the state was kept, a bit each: port 1's is bit 1.
    /// </summary>
    internal int PortsRead;

    /// <summary>
    ///  Whether the processor sleeps.
    /// </summary>
    internal bool IsAsleep;

    /// <summary>
    ///  Whether the last part of a turn is being run, with the pins as they were.
    /// </summary>
    internal bool IsReplaying;

    /// <summary>
    ///  Whether a turn takes 1 from the index register, rather than leaving everything as it was.
    /// </summary>
    internal bool CountsDown;

    /// <summary>
    ///  The E cycles of a turn.
    /// </summary>
    internal int Period;

    /// <summary>
    ///  The E cycles slept.
    /// </summary>
    internal int Slept;

    /// <summary>
    ///  The E cycles it can still sleep.
    /// </summary>
    internal int Remaining;

    /// <summary>
    ///  <see cref="M6801EventState.Quiet"/> as the sleep began.
    /// </summary>
    internal int Quiet;
}
