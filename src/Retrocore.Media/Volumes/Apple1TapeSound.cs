// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  The signal that the Apple Cassette Interface's <c>W</c> command records, which <c>Aci.asm</c> describes: a leader of
///  long half cycles, a short one that ends it, then a cycle for each bit from the highest, long for a 1.
/// </summary>
internal static class Apple1TapeSound
{
    // The Apple-1's 6502 cycles a microsecond: 14.31818 MHz divided by 14, less the 4 of each 65 that refresh the RAM.
    private const double Clock = 14.31818 / 14 * 61 / 65;

    // What the W command's loops make, in 6502 cycles; the leader's half is 617 microseconds.
    private const double LeaderHalf = 592 / Clock;
    private const double SyncHalf = 180 / Clock;
    private const double OneHalf = 473 / Clock;
    private const double ZeroHalf = 238 / Clock;
    private const int LeaderHalves = 0x40 * 256;

    // A recorder can run a little fast or slow, but an Apple II's leader has half cycles of 650 microseconds, so
    // the longest is halfway to it.
    private const double ShortestLeader = 500;
    private const double LongestLeader = 634;
    private const int LeastLeader = 1000;

    /// <summary>
    ///  Finds the recordings in a signal.
    /// </summary>
    /// <param name="signal">The signal.</param>
    /// <returns>The recordings.</returns>
    internal static List<TapeSound> Read(TapeSignal signal)
    {
        List<TapeSound> found = [];
        for (int at = 0; at < signal.Count;)
        {
            int start = at;
            double total = 0;
            while (at < signal.Count && signal[at] is > ShortestLeader * 0.9 and < LongestLeader * 1.1)
            {
                total += signal[at++];
            }

            if (at == start)
            {
                at++;
                continue;
            }

            // The two halves of the cycle that ends the leader are both short.
            double leader = total / (at - start);
            if (at - start < LeastLeader
                || leader is < ShortestLeader or > LongestLeader
                || at + 2 > signal.Count
                || signal[at] + signal[at + 1] > leader * 1.2)
            {
                continue;
            }

            at += 2;
            List<byte> bytes = [];
            int value = 1;
            for (; at + 2 <= signal.Count; at += 2)
            {
                // A 1 has four fifths of a leader's cycle, and a 0 two fifths.
                double cycle = (signal[at] + signal[at + 1]) / (leader * 2);
                if (cycle is < 0.25 or > 0.92) { break; }
                value = (value << 1) | (cycle > 0.6 ? 1 : 0);
                if (value < 0x100) { continue; }
                bytes.Add((byte)value);
                value = 1;
            }

            if (bytes.Count == 0) { continue; }
            string? problem = value == 1 ? null : "It ends inside a byte, so its end can be missing.";
            found.Add(new(start, Math.Min(at + 1, signal.Count), [.. bytes], problem));
        }

        return found;
    }

    /// <summary>
    ///  Makes the signal of some bytes.
    /// </summary>
    /// <param name="contents">The bytes.</param>
    /// <returns>How long the level stays the same each time, in microseconds.</returns>
    internal static IEnumerable<double> Write(byte[] contents)
    {
        for (int half = 0; half < LeaderHalves; half++) { yield return LeaderHalf; }
        yield return SyncHalf;
        yield return ZeroHalf;
        foreach (byte value in contents)
        {
            for (int bit = 7; bit >= 0; bit--)
            {
                double half = ((value >> bit) & 1) != 0 ? OneHalf : ZeroHalf;
                yield return half;
                yield return half;
            }
        }

        // One more change ends the last bit.
        yield return OneHalf;
    }
}
