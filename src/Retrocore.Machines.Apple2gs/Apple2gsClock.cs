// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Apple IIgs's time, in periods of its 14.31818 MHz clock, and the Mega II's cycle and video counters it gives.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/AppleIIgsHardware.md</c>, by their numbers there. The Mega II runs the
///   IIe's cycle: 14 periods (1.02 MHz), with every 65th 140 ns, two periods, longer to keep the color subcarrier in
///   phase [1 ch. 2, Figure 2-2]. 65 cycles are a scan line and 262 lines an NTSC frame [4 IIgs #39]. A fast cycle is
///   5 periods, 2.86 MHz, the documents' "2.8 MHz" [1 ch. 2].
///  </para>
///  <para>
///   The counters start at the first displayed line's first cycle. This model puts the long cycle last in the line,
///   where the horizontal counter reads <c>$7F</c>, and changes the vertical counter as the horizontal one returns to
///   <c>$00</c>; the documents do not say where in the line either happens.
///  </para>
/// </remarks>
public sealed class Apple2gsClock
{
    /// <summary>
    ///  The clock's nominal rate: four times the NTSC color subcarrier, 14.31818 MHz.
    /// </summary>
    public static ClockRate Rate { get; } = new(157_500_000, 11);

    /// <summary>
    ///  The periods in a fast cycle.
    /// </summary>
    public const int FastCyclePeriods = 5;

    /// <summary>
    ///  The periods in a Mega II cycle other than a line's long one.
    /// </summary>
    public const int SlowCyclePeriods = 14;

    /// <summary>
    ///  The periods in a line's long cycle.
    /// </summary>
    public const int LongCyclePeriods = 16;

    /// <summary>
    ///  The Mega II cycles in a scan line.
    /// </summary>
    public const int CyclesPerLine = 65;

    /// <summary>
    ///  The scan lines in an NTSC frame.
    /// </summary>
    public const int LinesPerFrame = 262;

    /// <summary>
    ///  The first scan line of vertical blanking, in every display mode [4 IIgs #39, #40].
    /// </summary>
    public const int BlankingLine = 192;

    /// <summary>
    ///  The periods of a frame.
    /// </summary>
    public const int PeriodsPerFrame =
        LinesPerFrame * (((CyclesPerLine - 1) * SlowCyclePeriods) + LongCyclePeriods);

    /// <summary>
    ///  Gets the periods since power-up.
    /// </summary>
    public ulong Now { get; private set; }

    /// <summary>
    ///  Gets the start of the Mega II cycle <see cref="Now"/> is in.
    /// </summary>
    public ulong CycleStart { get; private set; }

    /// <summary>
    ///  Gets the end of the Mega II cycle <see cref="Now"/> is in, which is the start of the next.
    /// </summary>
    public ulong CycleEnd { get; private set; } = SlowCyclePeriods;

    /// <summary>
    ///  Gets the Mega II cycle's place in its scan line, from 0.
    /// </summary>
    public int LineCycle { get; private set; }

    /// <summary>
    ///  Gets the scan line, 0 for the first displayed.
    /// </summary>
    public int Line { get; private set; }

    /// <summary>
    ///  Gets the seven-bit horizontal counter: <c>$00</c>, then <c>$40</c> to <c>$7F</c> [4 IIgs #39].
    /// </summary>
    public int HorizontalCounter => LineCycle == 0 ? 0 : 0x3F + LineCycle;

    /// <summary>
    ///  Gets the nine-bit vertical counter: <c>$100</c> at line 0 to <c>$1FF</c>, then <c>$FA</c> to <c>$FF</c>
    ///  [4 IIgs #39].
    /// </summary>
    public int VerticalCounter => Line < 0x100 ? 0x100 + Line : Line - LinesPerFrame + 0x100;

    /// <summary>
    ///  Gets when vertical blanking next starts or ends.
    /// </summary>
    internal ulong NextBlankingChange
    {
        get
        {
            const ulong LinePeriods = PeriodsPerFrame / LinesPerFrame;
            ulong line = CycleStart - (ulong)(LineCycle * SlowCyclePeriods);
            return line + ((ulong)((IsVerticalBlanking ? LinesPerFrame : BlankingLine) - Line) * LinePeriods);
        }
    }

    /// <summary>
    ///  Gets whether the scan is in vertical blanking.
    /// </summary>
    public bool IsVerticalBlanking => Line >= BlankingLine;

    /// <summary>
    ///  Gets the Mega II cycles finished since power-up.
    /// </summary>
    public ulong Cycles { get; private set; }

    /// <summary>
    ///  Gets or sets the Mega II, which is told of each of its cycles as it starts.
    /// </summary>
    internal MegaII? MegaII { get; set; }

    /// <summary>
    ///  Gets how many times vertical blanking has started.
    /// </summary>
    public ulong Blankings { get; private set; }

    /// <summary>
    ///  Moves on by some periods.
    /// </summary>
    /// <param name="periods">The periods.</param>
    internal void Advance(int periods)
    {
        Now += (uint)periods;
        while (Now >= CycleEnd) { NextCycle(); }
    }

    /// <summary>
    ///  Waits for the start of a Mega II cycle: none when one starts now, else to the end of the one in progress.
    /// </summary>
    internal void Synchronize()
    {
        if (Now != CycleStart) { FinishCycle(); }
    }

    /// <summary>
    ///  Moves on to the end of the Mega II cycle in progress.
    /// </summary>
    internal void FinishCycle()
    {
        Now = CycleEnd;
        NextCycle();
    }

    private void NextCycle()
    {
        CycleStart = CycleEnd;
        Cycles++;
        if (++LineCycle == CyclesPerLine)
        {
            LineCycle = 0;
            if (++Line == LinesPerFrame) { Line = 0; }
            else if (Line == BlankingLine) { Blankings++; }
        }

        CycleEnd += LineCycle == CyclesPerLine - 1 ? LongCyclePeriods : (uint)SlowCyclePeriods;
        MegaII?.StartCycle();
    }
}