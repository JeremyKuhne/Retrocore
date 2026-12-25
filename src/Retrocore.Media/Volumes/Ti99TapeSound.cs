// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  The signal that the TI-99/4A's console records, which <c>Ti99Console.asm</c>'s <c>WriteTape</c> describes: 768 zero
///  bytes, a byte <c>&gt;FF</c>, the number of records twice, then each record twice, as eight zero bytes, a byte
///  <c>&gt;FF</c>, 64 bytes and their sum.
/// </summary>
/// <remarks>
///  <para>
///   The level changes where each bit starts, and once more in the middle of a 1. Bits go from the highest.
///  </para>
/// </remarks>
internal static class Ti99TapeSound
{
    /// <summary>
    ///  The bytes of a record.
    /// </summary>
    internal const int RecordLength = 64;

    /// <summary>
    ///  The most records that a file has, as their number is a byte.
    /// </summary>
    internal const int MostRecords = 255;

    private const int LeaderBytes = 768;
    private const int ZeroBytes = 8;

    // The zeros, the mark, the data and the sum.
    private const int CopyBits = (ZeroBytes + 1 + RecordLength + 1) * 8;

    // Half a bit is 17 counts of the TMS 9901's timer, each 64 cycles of 3 MHz, in microseconds.
    private const double HalfBit = 17 * 64 / 3.0;

    // The zeros that the console looks for.
    private const int LeastLeader = 96;
    private const int LeastZeros = 48;

    /// <summary>
    ///  Finds the files in a signal.
    /// </summary>
    /// <param name="signal">The signal.</param>
    /// <returns>The files.</returns>
    internal static List<TapeSound> Read(TapeSignal signal)
    {
        List<TapeSound> found = [];
        int at = 0;
        while (FindMark(signal, at, LeastLeader) is ({ } start, { } from, { } bit))
        {
            if (Bytes(signal, from, bit, 2) is not ([var records, var again], { } next) || records == 0 || records != again)
            {
                at = from;
                continue;
            }

            // Another machine's sound can have a number of records by chance, but no record.
            (TapeSound? file, at) = File(signal, start, next, bit, records);
            if (file is not null) { found.Add(file); }
        }

        return found;
    }

    // The file whose number of records ends there, or null when none of them reads, and the change after it.
    private static (TapeSound? File, int Next) File(TapeSignal signal, int start, int from, double bit, int records)
    {
        byte[]?[] read = new byte[]?[records];

        // Each copy's place follows from the last one that read, whatever is between them. The number of records ends
        // where the first copy starts.
        double last = signal.FrameAt(from);
        int place = 0;
        int end = from;
        int at = from;
        while (FindMark(signal, at, LeastZeros) is ({ } zeros, { } data, { } own))
        {
            // Another file's leader is longer than any zeros here: a record's, its sum's and those before the next, with
            // two changes for each bit of the mark.
            if (data - zeros > CopyBits + 8 + 8) { break; }
            double length = CopyBits * own * signal.Rate / 1e6;
            double mark = (ZeroBytes + 1) * 8 * own * signal.Rate / 1e6;
            int here = place + (int)Math.Round((signal.FrameAt(data) - mark - last) / length);
            if (here >= records * 2) { break; }
            if (here < place || Bytes(signal, data, own, RecordLength + 1) is not ({ } bytes, { } next) || Sum(bytes[..^1]) != bytes[^1])
            {
                at = data;
                continue;
            }

            read[here / 2] ??= bytes[..^1];
            (last, place, at, end) = (signal.FrameAt(next), here + 1, next, next);
        }

        if (place == 0) { return (null, from); }
        int[] lost = [.. read.Index().Where(each => each.Item is null).Select(each => each.Index + 1)];
        string? problem = lost.Length switch
        {
            0 => null,
            1 => $"Record {lost[0]} of its {records} did not read, and is zeros here.",
            _ => $"{lost.Length} of its {records} records, from record {lost[0]}, did not read, and are zeros here."
        };

        // What did not read of it is still its own.
        int after = end;
        double rest = last + ((records * 2) - place + 0.5) * CopyBits * bit * signal.Rate / 1e6;
        while (place < records * 2 && after < signal.Count && signal.FrameAt(after) < rest && signal[after] < bit * 1.5)
        {
            after++;
        }

        byte[] contents = [.. read.SelectMany(record => record ?? new byte[RecordLength])];
        return (new(start, after, contents, problem), after);
    }

    // The next run of zeros and the byte of ones after it: where the zeros start, the first change after the ones, and how
    // long a bit is.
    private static (int? Start, int? From, double? Bit) FindMark(TapeSignal signal, int at, int least)
    {
        while (at < signal.Count)
        {
            int start = at;
            double total = 0;
            while (at < signal.Count
                && signal[at] is > HalfBit * 2 * 0.75 and < HalfBit * 2 * 1.35
                && (at == start || Math.Abs((signal[at] * (at - start) / total) - 1) < 0.25))
            {
                total += signal[at++];
            }

            if (at == start)
            {
                at++;
                continue;
            }

            if (at - start < least) { continue; }
            double bit = total / (at - start);
            if (Bytes(signal, at, bit, 1) is ([0xFF], { } next)) { return (start, next, bit); }
        }

        return (null, null, null);
    }

    // So many bytes from there, and the change after them.
    private static (byte[]? Bytes, int? Next) Bytes(TapeSignal signal, int at, double bit, int count)
    {
        byte[] bytes = new byte[count];
        for (int index = 0; index < count * 8; index++)
        {
            if (at >= signal.Count) { return (null, null); }
            double length = signal[at] / bit;
            if (length is > 0.75 and < 1.35)
            {
                at++;
                continue;
            }

            if (length > 0.75 || at + 1 >= signal.Count || (length + (signal[at + 1] / bit)) is < 0.7 or > 1.35)
            {
                return (null, null);
            }

            bytes[index / 8] |= (byte)(0x80 >> (index % 8));
            at += 2;
        }

        return (bytes, at);
    }

    private static byte Sum(ReadOnlySpan<byte> bytes)
    {
        byte sum = 0;
        foreach (byte value in bytes) { sum += value; }
        return sum;
    }

    /// <summary>
    ///  Makes the signal of a file.
    /// </summary>
    /// <param name="contents">Its bytes, a whole number of records.</param>
    /// <returns>How long the level stays the same each time, in microseconds.</returns>
    internal static IEnumerable<double> Write(byte[] contents)
    {
        byte records = (byte)(contents.Length / RecordLength);
        List<byte> bytes = [.. new byte[LeaderBytes], 0xFF, records, records];
        foreach (byte[] record in contents.Chunk(RecordLength))
        {
            byte[] one = [.. new byte[ZeroBytes], 0xFF, .. record, Sum(record)];
            bytes.AddRange([.. one, .. one]);
        }

        foreach (byte value in bytes)
        {
            for (int bit = 7; bit >= 0; bit--)
            {
                if (((value >> bit) & 1) == 0)
                {
                    yield return HalfBit * 2;
                    continue;
                }

                yield return HalfBit;
                yield return HalfBit;
            }
        }

        // The console's routine sees the last bit's end in one more change.
        yield return HalfBit * 2;
    }
}
