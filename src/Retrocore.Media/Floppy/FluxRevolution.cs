// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using System.Buffers.Binary;
using System.Numerics;

namespace Retrocore.Media.Floppy;

/// <summary>
///  Cuts one revolution out of a capture of several, as the cells that an image of a disk's bits has.
/// </summary>
/// <remarks>
///  <para>
///   A revolution ends where the cells are again those that it started with. It is cut where most of them repeat exactly, and nowhere else
///   near, so that nothing is lost or doubled there, as at the index it would be: the drive's speed is never quite the same
///   twice. That is never within what differs each time, as the splice at the end of a written track does. The cells are then
///   turned around to start at the index, so that tracks keep their places to each other.
///  </para>
/// </remarks>
internal static class FluxRevolution
{
    // The cells that are compared: more than an Apple II's or a Commodore's sync between sectors has, which repeats in itself.
    private const int Window = 512;
    private const int Words = Window / 64;

    // Places in each revolution where it is tried.
    private const int Places = 24;

    // How far a revolution can be from the time that is given for it, or from the drive's nominal time, as a part of it.
    private const double GivenError = 0.005;
    private const double NominalError = 0.03;

    // No more cells that differ than this are the same place. Noise differs in half of those with a transition.
    private const int MostDifferent = Window / 16;

    // A window with fewer transitions than this is in a gap without them, where any place is like the next, so it is not compared.
    private const int FewestTransitions = Window / 8;

    // Devices take 5 or so revolutions. What a damaged or hostile image has after these is left out.
    private const int MostRevolutions = 10;

    // A turn's cells, as a part of those at the nominal length: a turn given is less than twice the nominal one, and the
    // cells that repeat can be a little further on than it says. The separator makes a cell of each transition, of which a
    // damaged or hostile image can have any number.
    private const double MostOfTurn = 2.1;

    // Programs take a few captures of a track. A hostile image could have any number.
    private const int MostCaptures = 16;

    // The turns of a drive at 600 and at 300 rpm, and a little.
    private const double ShortestTurn = 95e6;
    private const double LongestTurn = 210e6;

    /// <summary>
    ///  Finds the turn of a track's captures that the most sectors read from.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   When a capture doesn't say how long a turn is, the shortest usual one that has as many sectors is right: too long a one has
    ///   some twice, and repeats where two are alike.
    ///  </para>
    /// </remarks>
    /// <param name="captures">The captures of the track, of which so many are looked at.</param>
    /// <param name="cell">
    ///  The length of a cell as a part of a turn: a track has as many however long the drive took to turn.
    /// </param>
    /// <param name="usualTurns">The turns that a drive could have, in nanoseconds, the shortest first.</param>
    /// <param name="full">The sectors of a whole track, with which no more is looked at.</param>
    /// <param name="count">Counts the sectors that read from a turn.</param>
    /// <returns>
    ///  The turn, its sectors and whether it repeats, or null when none has sectors or repeats, as those of a track that was never
    ///  written don't.
    /// </returns>
    internal static (DiskTrack Bits, int Sectors, bool Repeats)? Best(
        IEnumerable<FluxCapture> captures,
        double cell,
        double[] usualTurns,
        int full,
        Func<DiskTrack, int> count)
    {
        (DiskTrack Bits, int Sectors, bool Repeats)? best = null;
        foreach (FluxCapture capture in captures.Take(MostCaptures))
        {
            foreach (double turn in TurnOf(capture) is { } given ? [given] : usualTurns)
            {
                bool isFirst = true;
                foreach ((byte[] cells, bool repeats) in Read(capture, cell * turn, turn))
                {
                    DiskTrack bits = ToTrack(cells);
                    int sectors = count(bits);
                    if (!repeats && sectors == 0) { continue; }
                    int better = best is { } other ? (sectors, repeats).CompareTo((other.Sectors, other.Repeats)) : 1;

                    // Without sectors to tell, it is the last of the usual turns, a 300 rpm drive's.
                    if (better > 0 || (better == 0 && sectors == 0 && isFirst && turn == usualTurns[^1]))
                    {
                        best = (bits, sectors, repeats);
                    }

                    isFirst = false;
                    if (repeats && sectors == full) { return best; }
                }
            }
        }

        return best;
    }

    /// <summary>
    ///  Gets how long the drive took for a turn, as a capture gives it.
    /// </summary>
    /// <param name="capture">The capture.</param>
    /// <returns>The time in nanoseconds, or null when the capture has none that a drive could take.</returns>
    internal static double? TurnOf(FluxCapture capture)
    {
        double turn = capture.IndexTicks.Count > 1 ? capture.IndexTicks[1] - capture.IndexTicks[0] : capture.RevolutionTicks ?? 0;
        turn *= capture.TickNanoseconds;
        return turn is >= ShortestTurn and <= LongestTurn ? turn : null;
    }

    /// <summary>
    ///  Gets the revolutions of a capture, the ones that repeat best first.
    /// </summary>
    /// <param name="capture">The capture.</param>
    /// <param name="cellNanoseconds">The nominal length of a cell.</param>
    /// <param name="nominalRevolution">
    ///  The time of a revolution in nanoseconds, for a capture that nothing else gives it for.
    /// </param>
    /// <returns>
    ///  The cells of each from the index on, 1 for one with a transition, and whether they repeat, as those of a track that was never
    ///  written don't; none when the capture is shorter than one.
    /// </returns>
    internal static IReadOnlyList<(byte[] Cells, bool Repeats)> Read(FluxCapture capture, double cellNanoseconds, double nominalRevolution)
    {
        double tick = capture.TickNanoseconds;
        int[] intervals = capture.Intervals();
        if (capture.IsLoop) { intervals = FluxDisk.Loop(intervals, capture.RevolutionTicks); }
        (byte[] cells, double[] times, int length) = FluxDecoder.Separate(
            intervals,
            tick,
            cellNanoseconds,
            longestGap: (int)(2 * nominalRevolution / cellNanoseconds),
            mostCells: (int)(MostRevolutions * nominalRevolution / cellNanoseconds));

        try
        {
            return Read(cells.AsSpan(0, length), times.AsSpan(0, length), capture, nominalRevolution, (int)(MostOfTurn * nominalRevolution / cellNanoseconds));
        }
        finally
        {
            ArrayPool<byte>.Shared.Return(cells);
            ArrayPool<double>.Shared.Return(times);
        }
    }

    private static List<(byte[] Cells, bool Repeats)> Read(
        ReadOnlySpan<byte> cells,
        ReadOnlySpan<double> times,
        FluxCapture capture,
        double nominalRevolution,
        int mostCells)
    {
        double tick = capture.TickNanoseconds;
        double? given = capture.IndexTicks.Count > 1 ? capture.IndexTicks[1] - capture.IndexTicks[0] : capture.RevolutionTicks;
        double revolution = given * tick ?? 0;
        bool isGiven = revolution > nominalRevolution / 2 && revolution < nominalRevolution * 2;
        if (!isGiven) { revolution = nominalRevolution; }
        double error = isGiven ? GivenError : NominalError;
        double end = times.IsEmpty ? 0 : times[^1];

        byte[] packed = Pack(cells);
        List<(byte[] Cells, int Different)> found = [];
        for (double start = 0; start + revolution <= end; start += revolution)
        {
            // Where a window and the one a revolution after it are both in the capture.
            int first = At(times, start);
            int last = Math.Min(At(times, start + revolution), At(times, end - (revolution * (1 + error))) - Window);
            (int From, int To, int Different)? best = null;
            for (int place = 0; place < Places && last > first && best is not { Different: 0 }; place++)
            {
                int from = first + (int)((long)(last - first) * place / Places);
                if (Transitions(packed, from) < FewestTransitions) { continue; }
                (int to, int different, bool isAlone) = Repeat(packed, times, from, revolution, error);
                if (!isAlone) { different = Math.Max(different, 1); }
                if (best is null || different < best.Value.Different) { best = (from, to, different); }
            }

            if (best is not { } cut) { continue; }

            // Nothing repeats on a track that was never written, whose turn is then only as long as the drive's.
            if (cut.Different > MostDifferent) { cut.To = At(times, times[cut.From] + revolution); }
            if (cut.To <= cut.From || cut.To - cut.From > mostCells) { continue; }
            int index = Index(times, capture, tick, revolution, cut.From);
            found.Add((Turn(cells[cut.From..cut.To], index), cut.Different));
        }

        return [.. found.OrderBy(each => each.Different).Select(each => (each.Cells, each.Different <= MostDifferent))];
    }

    private static int Transitions(byte[] packed, int from)
    {
        int transitions = 0;
        for (int word = 0; word < Words; word++)
        {
            transitions += BitOperations.PopCount(Word(packed, from + (word * 64)));
        }

        return transitions;
    }

    // Where the window at a cell comes again about a revolution on, how many of its cells differ there, and whether that
    // is the only place as good.
    private static (int At, int Different, bool IsAlone) Repeat(byte[] packed, ReadOnlySpan<double> times, int from, double revolution, double error)
    {
        Span<ulong> window = stackalloc ulong[Words];
        for (int word = 0; word < Words; word++) { window[word] = Word(packed, from + (word * 64)); }
        int middle = At(times, times[from] + revolution);
        int first = At(times, times[from] + (revolution * (1 - error)));
        int last = Math.Min(At(times, times[from] + (revolution * (1 + error))), times.Length - Window);
        (int At, int Different) best = (middle, Window);
        int same = 0;
        for (int at = first; at <= last; at++)
        {
            int different = 0;
            for (int word = 0; word < Words && different <= best.Different; word++)
            {
                different += BitOperations.PopCount(window[word] ^ Word(packed, at + (word * 64)));
            }

            if (different > best.Different) { continue; }
            same = different == best.Different ? same + 1 : 1;
            bool isNearer = Math.Abs(at - middle) < Math.Abs(best.At - middle);
            if (different < best.Different || isNearer) { best = (at, different); }
        }

        return (best.At, best.Different, same == 1);
    }

    // The cells after the first from the index on.
    private static int Index(ReadOnlySpan<double> times, FluxCapture capture, double tick, double revolution, int from)
    {
        double index = capture.IndexTicks.Count != 0 ? capture.IndexTicks[0] * tick : 0;
        double start = times[from];
        double after = index + (Math.Ceiling((start - index) / revolution) * revolution);
        foreach (double pulse in capture.IndexTicks)
        {
            if (pulse * tick >= start && pulse * tick < start + revolution)
            {
                after = pulse * tick;
                break;
            }
        }

        // Transitions with no time between them, which a damaged image can have, leave the order of their cells open.
        return Math.Max(0, At(times, after) - from);
    }

    private static byte[] Turn(ReadOnlySpan<byte> revolution, int index)
    {
        index %= revolution.Length;
        return [.. revolution[index..], .. revolution[..index]];
    }

    // The first cell that ends at a time or after it.
    private static int At(ReadOnlySpan<double> times, double time)
    {
        int low = 0;
        int high = times.Length;
        while (low < high)
        {
            int middle = (low + high) / 2;
            if (times[middle] < time) { low = middle + 1; }
            else { high = middle; }
        }

        return low;
    }

    // The cells as bits, with room to read a word after the last.
    private static byte[] Pack(ReadOnlySpan<byte> cells)
    {
        byte[] packed = new byte[(cells.Length / 8) + 1 + Words * 8 + 16];
        for (int at = 0; at < cells.Length; at++) { packed[at >> 3] |= (byte)(cells[at] << (7 - (at & 7))); }
        return packed;
    }

    // The 64 cells from one on.
    private static ulong Word(byte[] packed, int at)
    {
        int shift = at & 7;
        ulong word = BinaryPrimitives.ReadUInt64BigEndian(packed.AsSpan(at >> 3));
        return shift == 0 ? word : (word << shift) | ((ulong)packed[(at >> 3) + 8] >> (8 - shift));
    }

    private static DiskTrack ToTrack(byte[] cells)
    {
        byte[] bits = new byte[(cells.Length + 7) / 8];
        for (int at = 0; at < cells.Length; at++) { bits[at >> 3] |= (byte)(cells[at] << (7 - (at & 7))); }
        return new(bits, cells.Length);
    }
}
