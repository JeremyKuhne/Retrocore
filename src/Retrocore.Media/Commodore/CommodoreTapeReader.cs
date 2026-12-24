// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Commodore;

/// <summary>
///  Finds the files that the kernal recorded in a tape's pulses.
/// </summary>
/// <remarks>
///  <para>
///   The format is the one that <see cref="CommodoreTapeBuilder"/> writes, from the kernals' own routines
///   (<c>Roms/C64/Kernal.Tape.asm</c>, which says how each part is written and read). A pulse is told by how its length
///   compares with those of the leader before its block, as the kernal follows a tape's speed, so a tape can run fast
///   or slow. A byte that does not read from a block's first copy is taken from its second, as the kernal does.
///  </para>
///  <para>
///   What other programs recorded in their own ways, as fast loaders do, is passed over.
///  </para>
/// </remarks>
internal static class CommodoreTapeReader
{
    /// <summary>
    ///  The type of a program's header, which BASIC can load at another address.
    /// </summary>
    internal const byte ProgramHeader = 1;

    /// <summary>
    ///  The type of a data file's block.
    /// </summary>
    internal const byte DataBlock = 2;

    /// <summary>
    ///  The type of the header of a program that always loads at its own address, on a VIC-20 or a C64.
    /// </summary>
    internal const byte FixedHeader = 3;

    /// <summary>
    ///  The type of a data file's header.
    /// </summary>
    internal const byte DataHeader = 4;

    /// <summary>
    ///  The type of a header that marks the end of the tape, where the kernal stops looking.
    /// </summary>
    internal const byte EndHeader = 5;

    /// <summary>
    ///  Where a header has the file's name.
    /// </summary>
    internal const int NameAt = 5;

    private const int Countdown = 9;
    private const int Trailer = 80;
    private const int BytePulses = 20;

    // The shortest run of like pulses taken for a leader. The kernal needs 16, and the one between two copies has 79.
    private const int LeaderRun = 24;

    // How far a leader's pulses can be from one another's length.
    private const double Alike = 0.25;

    // The longest short and medium pulse and marker, in the leader's short pulses. The kernal's limits on the C64 are
    // 432, 584 and 760 cycles, and its short pulses are of about 360.
    private const double ShortLimit = 1.2;
    private const double MediumLimit = 1.62;
    private const double MarkerLimit = 2.5;

    /// <summary>
    ///  Finds the files on a tape.
    /// </summary>
    /// <param name="pulses">The pulses, in microseconds.</param>
    /// <returns>
    ///  The files in order, and the pulse where a mark of the tape's end starts that no file follows, or null.
    /// </returns>
    internal static (List<CommodoreTapeEntry> Files, int? EndMark) Files(int[] pulses)
    {
        List<CommodoreTapeBlock> blocks = Blocks(pulses);
        List<CommodoreTapeEntry> files = [];
        int? mark = null;
        for (int index = 0; index < blocks.Count; index++)
        {
            CommodoreTapeBlock header = blocks[index];
            if (!IsHeader(header)) { continue; }
            if (header.Data[0] == EndHeader)
            {
                mark ??= header.Start;
                continue;
            }

            mark = null;
            string? problem = header.IsWhole ? null : "Its header has a bad checksum, so its name and addresses can be wrong.";
            if (header.Data[0] == DataHeader)
            {
                files.Add(Data(blocks, ref index, header, problem));
                continue;
            }

            int start = BinaryPrimitives.ReadUInt16LittleEndian(header.Data.AsSpan(1));
            int end = BinaryPrimitives.ReadUInt16LittleEndian(header.Data.AsSpan(3));
            if (end == 0) { end = 0x10000; }
            CommodoreTapeBlock? body = index + 1 < blocks.Count ? blocks[index + 1] : null;

            // A program can be as long as a header, and start as one does.
            if (body is not null && body.Data.Length != end - start && IsHeader(body)) { body = null; }
            if (body is null)
            {
                files.Add(new(header.Data, header.Start, header.End, header.End, Contents: null, problem ?? "No program follows its header."));
                continue;
            }

            index++;
            problem ??= Damage(body) ?? (body.Data.Length == end - start
                ? null
                : $"It has {body.Data.Length:N0} bytes, and its header says {Math.Max(end - start, 0):N0}.");

            files.Add(new(header.Data, header.Start, header.End, body.End, [header.Data[1], header.Data[2], .. body.Data], problem));
        }

        return (files, mark);
    }

    /// <summary>
    ///  Tells whether a stretch of tape has pulses that something else than the kernal recorded there.
    /// </summary>
    /// <param name="pulses">The pulses of the stretch, in which no file reads.</param>
    /// <returns>Whether it has more of them than noise would leave, of more than one length.</returns>
    internal static bool HasOthers(ReadOnlySpan<int> pulses)
    {
        const int Longest = 3000;
        const int Fewest = 256;
        List<int> lengths = [];
        foreach (int pulse in pulses)
        {
            if (pulse < Longest) { lengths.Add(pulse); }
        }

        if (lengths.Count < Fewest) { return false; }
        lengths.Sort();
        double usual = lengths[lengths.Count / 2];
        int others = lengths.Count(length => Math.Abs(length - usual) > usual * Alike);
        return others > lengths.Count / 10;
    }

    private static bool IsHeader(CommodoreTapeBlock block) =>
        block.Data.Length == CommodoreTapeBuilder.HeaderLength
            && block.Data[0] is ProgramHeader or FixedHeader or DataHeader or EndHeader;

    // A data file's blocks, each the type and 191 bytes. A zero after its last byte ends it.
    private static CommodoreTapeEntry Data(List<CommodoreTapeBlock> blocks, ref int index, CommodoreTapeBlock header, string? problem)
    {
        List<byte> contents = [];
        bool isClosed = false;
        int end = header.End;
        while (!isClosed
            && index + 1 < blocks.Count
            && blocks[index + 1] is { } block
            && block.Data.Length == CommodoreTapeBuilder.HeaderLength
            && block.Data[0] == DataBlock)
        {
            index++;
            end = block.End;
            problem ??= Damage(block);
            ReadOnlySpan<byte> bytes = block.Data.AsSpan(1);
            bool isLast = index + 1 == blocks.Count
                || blocks[index + 1].Data.Length != CommodoreTapeBuilder.HeaderLength
                || blocks[index + 1].Data[0] != DataBlock;

            // The buffer keeps what it had after the zero.
            int zero = isLast ? bytes.IndexOf((byte)0) : -1;
            isClosed = zero >= 0;
            contents.AddRange(isClosed ? bytes[..zero] : bytes);
        }

        return new(
            header.Data,
            header.Start,
            header.End,
            end,
            [.. contents],
            problem ?? (isClosed ? null : "It was never closed, so its end may be missing."));
    }

    private static string? Damage(CommodoreTapeBlock block) => block switch
    {
        { IsWhole: true } => null,
        { Lost: 0 } => "It has a bad checksum.",
        { Lost: 1 } => "A byte of it did not read, and is zero here.",
        _ => $"{block.Lost:N0} bytes of it did not read, and are zeros here."
    };

    /// <summary>
    ///  Finds the kernal's blocks.
    /// </summary>
    /// <param name="pulses">The pulses, in microseconds.</param>
    /// <returns>The blocks, in order.</returns>
    internal static List<CommodoreTapeBlock> Blocks(int[] pulses)
    {
        List<CommodoreTapeBlock> blocks = [];
        (int Start, int End, int[] Bytes)? first = null;
        int floor = 0;
        int at = 0;
        while (Leader(pulses, at) is { } leader)
        {
            at = leader.End;
            if (Copy(pulses, at, leader.Short) is not { } copy) { continue; }

            // Before a second copy, which follows at once, is the trailer of the first.
            (int Start, int End, int[] Bytes)? pair = !copy.IsFirst && at - first?.End <= 2 * Trailer ? first : null;
            if (first is { } alone && pair is null) { Add(alone.Start, alone.End, alone.Bytes, second: null); }
            first = null;
            int end = copy.End;
            while (end < pulses.Length && end - copy.End < Trailer && pulses[end] < leader.Short * ShortLimit)
            {
                end++;
            }

            // The second copy is after the first one's trailer, which is its leader.
            at = copy.IsFirst ? copy.End : end;
            if (pair is { } before)
            {
                Add(before.Start, end, before.Bytes, copy.Bytes);
                continue;
            }

            int start = Back(pulses, leader.Start, floor, leader.Short);
            if (copy.IsFirst) { first = (start, end, copy.Bytes); }
            else { Add(start, end, copy.Bytes, second: null); }
        }

        if (first is { } last) { Add(last.Start, last.End, last.Bytes, second: null); }
        return blocks;

        void Add(int start, int end, int[] one, int[]? second)
        {
            (byte[] data, int lost, bool isWhole) = Merge(one, second);
            blocks.Add(new(start, end, data, lost, isWhole));
            floor = end;
        }
    }

    // The next run of like pulses, with the length of its last ones, that a longer one ends.
    private static (int Start, int End, double Short)? Leader(int[] pulses, int at)
    {
        const int Shortest = 150;
        const int Longest = 900;
        const int Window = 64;
        while (at < pulses.Length)
        {
            double mean = pulses[at];
            int end = at;
            if (mean is >= Shortest and <= Longest)
            {
                while (end < pulses.Length && Math.Abs(pulses[end] - mean) <= mean * Alike)
                {
                    end++;
                    mean += (pulses[end - 1] - mean) / Math.Min(end - at, Window);
                }
            }

            if (end - at < LeaderRun)
            {
                at++;
                continue;
            }

            if (end < pulses.Length && pulses[end] >= mean * MediumLimit && pulses[end] < mean * MarkerLimit)
            {
                return (at, end, mean);
            }

            at = end;
        }

        return null;
    }

    // Where a leader starts, past a pulse of noise here and there, but not before a pulse that is not to be passed.
    private static int Back(int[] pulses, int at, int floor, double unit)
    {
        while (at > floor)
        {
            if (IsLike(pulses[at - 1])) { at--; }
            else if (at - 2 > floor
                && pulses[at - 1] < unit * MarkerLimit
                && IsLike(pulses[at - 2])
                && IsLike(pulses[at - 3]))
            {
                at -= 2;
            }
            else { break; }
        }

        return at;

        bool IsLike(int pulse) => Math.Abs(pulse - unit) <= unit * Alike;
    }

    // One copy of a block from its first marker on: its bytes, the last its checksum, or -1 for one that did not read.
    // Null when no countdown starts it.
    private static (bool IsFirst, int[] Bytes, int End)? Copy(int[] pulses, int at, double unit)
    {
        List<int> bytes = [];
        while (at + 1 < pulses.Length)
        {
            if (!IsMarker(at))
            {
                // A byte has at most two short pulses in a row, so many end the block, as silence does.
                if (pulses[at] >= unit * MarkerLimit || IsTrailer(at)) { break; }

                // The marker did not read, so its byte is lost.
                int next = at + 1;
                while (next < pulses.Length && next - at <= 2 * BytePulses && !IsMarker(next) && !IsTrailer(next))
                {
                    next++;
                }

                if (next - at >= BytePulses / 2) { bytes.Add(-1); }
                at = next;
                if (next < pulses.Length && IsMarker(next)) { continue; }
                break;
            }

            // A marker and a short pulse end the first copy, before more short ones.
            if (IsTrailer(at + 1))
            {
                at += 2;
                break;
            }

            if (at + BytePulses > pulses.Length)
            {
                at = pulses.Length;
                break;
            }

            int value = 0;
            int ones = 0;
            bool isGood = pulses[at + 1] >= unit * ShortLimit && pulses[at + 1] < unit * MediumLimit;
            int pulse = at + 2;
            for (int bit = 0; bit < 9; bit++, pulse += 2)
            {
                if (IsMarker(pulse) || IsMarker(pulse + 1))
                {
                    // The next byte's, after pulses that were lost.
                    isGood = false;
                    pulse += IsMarker(pulse) ? 0 : 1;
                    break;
                }

                bool isLong = pulses[pulse] >= unit * ShortLimit;
                isGood &= isLong != pulses[pulse + 1] >= unit * ShortLimit;
                isGood &= pulses[pulse] < unit * MarkerLimit && pulses[pulse + 1] < unit * MarkerLimit;
                if (!isLong) { continue; }
                ones++;
                if (bit < 8) { value |= 1 << bit; }
            }

            bytes.Add(isGood && (ones & 1) == 1 ? value : -1);
            at = pulse;
        }

        // Two bytes of the countdown in a row say which copy it is, and where the data starts.
        for (int index = 0; index + 1 < Math.Min(bytes.Count, Countdown); index++)
        {
            int count = bytes[index] & 0x7F;
            if (bytes[index] < 0 || count is < 2 or > Countdown || bytes[index + 1] != bytes[index] - 1) { continue; }
            int[] data = [.. bytes.Skip(index + count)];
            return data.Length < 2 ? null : ((bytes[index] & 0x80) != 0, data, at);
        }

        return null;

        bool IsMarker(int index) => pulses[index] >= unit * MediumLimit && pulses[index] < unit * MarkerLimit;

        bool IsTrailer(int index)
        {
            const int Run = 12;
            if (index + Run > pulses.Length) { return true; }
            for (int each = index; each < index + Run; each++)
            {
                if (pulses[each] >= unit * ShortLimit) { return false; }
            }

            return true;
        }
    }

    // The bytes of a block's two copies, without the checksum.
    private static (byte[] Data, int Lost, bool IsWhole) Merge(int[] first, int[]? second)
    {
        if (IsWhole(first)) { return Bytes(first); }
        if (second is null) { return Bytes(first); }
        if (IsWhole(second)) { return Bytes(second); }
        if (first.Length == second.Length)
        {
            int[] both = [.. first.Zip(second, (one, other) => one < 0 ? other : one)];
            return Bytes(both);
        }

        return Bytes(second.Count(value => value < 0) < first.Count(value => value < 0) ? second : first);

        static (byte[] Data, int Lost, bool IsWhole) Bytes(int[] bytes) =>
            ([.. bytes[..^1].Select(value => (byte)Math.Max(value, 0))], bytes[..^1].Count(value => value < 0), IsWhole(bytes));

        static bool IsWhole(int[] bytes)
        {
            int sum = 0;
            foreach (int value in bytes)
            {
                if (value < 0) { return false; }
                sum ^= value;
            }

            return sum == 0;
        }
    }
}
