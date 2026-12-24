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
///   (<c>Kernal.Tape.asm</c> of the C64, which says how each part is written and read). A pulse is told by how its length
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

    // How many short pulses in a row are taken for a trailer.
    private const int TrailerRun = 12;

    // The shortest run of like pulses taken for a leader. The kernal needs 16, and the one between two copies has 79.
    private const int LeaderRun = 24;

    // How far a leader's pulses can be from one another's length.
    private const double Alike = 0.25;

    // The longest short and medium pulse and marker, in the leader's short pulses. The kernal's limits on the C64 are
    // 432, 584 and 760 cycles, and its short pulses are of about 360.
    private const double ShortLimit = 1.2;
    private const double MediumLimit = 1.62;
    private const double MarkerLimit = 2.5;

    // The shortest pulse taken for silence. A shorter one that is longer than a marker is of pulses that ran together.
    private const double SilenceLimit = 10;

    /// <summary>
    ///  Finds the files on a tape.
    /// </summary>
    /// <param name="pulses">The pulses, in microseconds.</param>
    /// <returns>
    ///  The files in order, the pulse where a mark of the tape's end starts that no file follows, or null, and every such
    ///  mark.
    /// </returns>
    internal static (List<CommodoreTapeEntry> Files, int? EndMark, List<CommodoreTapeBlock> Marks) Files(int[] pulses)
    {
        List<CommodoreTapeBlock> blocks = Blocks(pulses);
        List<CommodoreTapeEntry> files = [];
        List<CommodoreTapeBlock> marks = [];
        int? mark = null;
        for (int index = 0; index < blocks.Count; index++)
        {
            CommodoreTapeBlock header = blocks[index];
            if (!IsHeader(header)) { continue; }
            if (header.Data[0] == EndHeader)
            {
                marks.Add(header);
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
                problem ??= "No program follows its header.";
                files.Add(new(header.Data, header.IsWhole, header.Start, header.End, header.End, Contents: null, problem));
                continue;
            }

            index++;
            problem ??= Damage(body) ?? (body.Data.Length == end - start
                ? null
                : $"It has {body.Data.Length:N0} bytes, and its header says {Math.Max(end - start, 0):N0}.");

            byte[] contents = [header.Data[1], header.Data[2], .. body.Data];
            files.Add(new(header.Data, header.IsWhole, header.Start, header.End, body.End, contents, problem));
        }

        return (files, mark, marks);
    }

    /// <summary>
    ///  Tells whether a stretch of tape has pulses that something else than the kernal recorded there.
    /// </summary>
    /// <param name="pulses">The pulses.</param>
    /// <param name="start">Where the stretch starts, in which no file reads.</param>
    /// <param name="end">Where it ends.</param>
    /// <param name="marks">The marks of the tape's end, which the kernal recorded.</param>
    /// <returns>Whether it has more of them than noise would leave, of more than one length.</returns>
    internal static bool HasOthers(int[] pulses, int start, int end, List<CommodoreTapeBlock> marks)
    {
        const int Longest = 3000;
        const int Fewest = 256;
        List<int> lengths = [];
        for (int at = start; at < end; at++)
        {
            if (marks.Find(mark => mark.Start <= at && at < mark.End) is { } mark)
            {
                at = mark.End - 1;
                continue;
            }

            if (pulses[at] < Longest) { lengths.Add(pulses[at]); }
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
            byte[] bytes = block.Data[1..];
            bool isLast = index + 1 == blocks.Count
                || blocks[index + 1].Data.Length != CommodoreTapeBuilder.HeaderLength
                || blocks[index + 1].Data[0] != DataBlock;

            // The buffer keeps what it had after the zero. A byte that did not read is none.
            int zero = isLast ? Array.FindIndex([.. bytes.Index()], each => each.Item == 0 && !block.Lost.Contains(each.Index + 1)) : -1;
            isClosed = zero >= 0;
            contents.AddRange(isClosed ? bytes[..zero] : bytes);
        }

        return new(
            header.Data,
            header.IsWhole,
            header.Start,
            header.End,
            end,
            [.. contents],
            problem ?? (isClosed ? null : "It was never closed, so its end may be missing."));
    }

    private static string? Damage(CommodoreTapeBlock block) => block switch
    {
        { IsWhole: true } => null,
        { IsCut: true } => "It is cut short.",
        { Lost: [] } => "It has a bad checksum.",
        { Lost: [_] } => "A byte of it did not read, and is zero here.",
        _ => $"{block.Lost.Length:N0} bytes of it did not read, and are zeros here."
    };

    /// <summary>
    ///  Finds the kernal's blocks.
    /// </summary>
    /// <param name="pulses">The pulses, in microseconds.</param>
    /// <returns>The blocks, in order.</returns>
    internal static List<CommodoreTapeBlock> Blocks(int[] pulses)
    {
        List<CommodoreTapeBlock> blocks = [];
        (int Start, int End, CommodoreTapeCopy Copy)? first = null;
        int floor = 0;
        int at = 0;
        while (Leader(pulses, at) is { } leader)
        {
            at = leader.End;
            if (Copy(pulses, at, leader.Short) is not { } copy) { continue; }

            // Before a second copy is the trailer of the first, and what did not read of that one's end, but no other
            // block's leader.
            (int Start, int End, CommodoreTapeCopy Copy)? pair =
                !copy.IsFirst && first is { } other && !HasLeader(pulses, other.End, leader.Start, leader.Short) ? first : null;

            if (first is { } alone && pair is null) { AddFirst(alone, leader.Start); }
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
                if (copy.IsCut || copy.Bytes.Length < before.Copy.Bytes.Length)
                {
                    // The rest of a copy that did not read to its end is this block's too.
                    int whole = leader.End + ((Countdown + Math.Max(copy.Bytes.Length, before.Copy.Bytes.Length)) * BytePulses) + Trailer;
                    end = Math.Max(end, Math.Min(whole, Leader(pulses, end)?.Start ?? pulses.Length));
                    at = end;
                }

                Add(before.Start, end, before.Copy, copy);
                continue;
            }

            // Before a second copy alone is a first one that did not read, and then the block's leader.
            int back = copy.IsFirst
                ? leader.Start
                : BeforeFirst(pulses, leader.Start, floor, copy.Bytes.Length, leader.Short);

            int start = Back(pulses, back, floor, leader.Short);
            if (copy.IsFirst) { first = (start, end, copy); }
            else { Add(start, end, copy, second: null); }
        }

        if (first is { } last) { AddFirst(last, pulses.Length); }
        return blocks;

        // A second copy that did not read at all is the block's too.
        void AddFirst((int Start, int End, CommodoreTapeCopy Copy) found, int limit)
        {
            int whole = found.End + ((Countdown + found.Copy.Bytes.Length) * BytePulses) + Trailer;
            Add(found.Start, Math.Max(found.End, Math.Min(whole, limit)), found.Copy, second: null);
        }

        void Add(int start, int end, CommodoreTapeCopy one, CommodoreTapeCopy? second)
        {
            CommodoreTapeCopy best = Merge(one, second);

            // The last byte of one that is cut is no checksum.
            bool isCut = best is { IsCut: true, IsWhole: false };
            int[] bytes = isCut ? best.Bytes : best.Bytes[..^1];
            int[] lost = [.. bytes.Index().Where(each => each.Item < 0).Select(each => each.Index)];
            blocks.Add(new(start, end, [.. bytes.Select(value => (byte)Math.Max(value, 0))], lost, best.IsWhole, isCut));
            floor = end;
        }
    }

    // Whether a stretch has a block's leader, which is far longer than a tone where part of a copy did not read.
    private static bool HasLeader(int[] pulses, int start, int end, double unit)
    {
        const int Shortest = CommodoreTapeBuilder.ProgramLeader / 4;
        int run = 0;
        int total = 0;
        for (int at = start; at < end; at++)
        {
            run = Math.Abs(pulses[at] - unit) <= unit * Alike ? run + 1 : 0;
            if (run >= LeaderRun) { total += run == LeaderRun ? LeaderRun : 1; }
        }

        return total >= Shortest;
    }

    // Where the leader ends before a first copy that did not read, or where that is looked from when there is none.
    private static int BeforeFirst(int[] pulses, int from, int floor, int length, double unit)
    {
        // A header's place matters most, and this copy can be cut. A pulse or two more end the first one.
        int longest = Math.Max(length, CommodoreTapeBuilder.HeaderLength + 1);
        int limit = Math.Max(floor, from - ((Countdown + longest) * BytePulses) - Trailer);
        int run = 0;
        for (int at = from; at > limit; at--)
        {
            run = Math.Abs(pulses[at - 1] - unit) <= unit * Alike ? run + 1 : 0;
            if (run == LeaderRun) { return at - 1 + LeaderRun; }
        }

        return from;
    }

    // The next run of like pulses, with the length of its last ones, that a longer one ends. A copy is also looked for
    // some pulses on, as noise can be where it starts.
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

            for (int start = end; start < Math.Min(end + (2 * BytePulses), pulses.Length - 1); start++)
            {
                if (pulses[start] >= mean * MediumLimit
                    && pulses[start] < mean * MarkerLimit
                    && pulses[start + 1] >= mean * ShortLimit
                    && pulses[start + 1] < mean * MediumLimit)
                {
                    return (at, start, mean);
                }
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

    // One copy of a block from its first marker on, or null when no countdown starts it.
    private static CommodoreTapeCopy? Copy(int[] pulses, int at, double unit)
    {
        List<int> bytes = [];
        bool isCut = true;
        while (at + 1 < pulses.Length)
        {
            // A marker and a short pulse end the first copy, before more short ones.
            if (IsMarker(at) && IsTrailer(at + 1))
            {
                at += 2;
                isCut = false;
                break;
            }

            if (IsOver(at))
            {
                isCut = at + TrailerRun > pulses.Length || !IsTrailer(at);
                break;
            }

            if (Byte(at) is { } value)
            {
                bytes.Add(value);
                at += BytePulses;
                continue;
            }

            // How far the next byte is that reads says how many did not.
            int next = at + 1;
            while (!IsOver(next) && !(IsMarker(next) && IsTrailer(next + 1)) && Byte(next) is null) { next++; }
            int lost = (next - at + (BytePulses / 2)) / BytePulses;

            // A pulse of noise between two bytes is passed.
            if (lost == 0 && next - at > 1 && IsMarker(at) && !IsOver(next)) { lost = 1; }
            bytes.AddRange(Enumerable.Repeat(-1, lost));
            at = next;
        }

        // Two bytes of the countdown in a row say which copy it is, and where the data starts.
        for (int index = 0; index + 1 < Math.Min(bytes.Count, Countdown); index++)
        {
            int count = bytes[index] & 0x7F;
            if (bytes[index] < 0 || count is < 2 or > Countdown || bytes[index + 1] != bytes[index] - 1) { continue; }
            int[] data = [.. bytes.Skip(index + count)];
            return data.Length < 2 ? null : new((bytes[index] & 0x80) != 0, data, at, isCut);
        }

        return null;

        // The byte whose marker is there, when it reads whole.
        int? Byte(int index)
        {
            if (index + BytePulses > pulses.Length || !IsMarker(index) || !IsMedium(index + 1)) { return null; }
            int value = 0;
            int ones = 0;
            for (int bit = 0; bit < 9; bit++)
            {
                int pulse = index + 2 + (bit * 2);
                bool isOne = IsMedium(pulse) && IsShort(pulse + 1);
                if (!isOne && !(IsShort(pulse) && IsMedium(pulse + 1))) { return null; }
                if (!isOne) { continue; }
                ones++;
                if (bit < 8) { value |= 1 << bit; }
            }

            return (ones & 1) == 1 ? value : null;
        }

        // A byte has at most two short pulses in a row, so many end the block, as silence does.
        bool IsOver(int index) => IsTrailer(index) || pulses[index] >= unit * SilenceLimit;

        bool IsShort(int index) => pulses[index] < unit * ShortLimit;

        bool IsMedium(int index) => pulses[index] >= unit * ShortLimit && pulses[index] < unit * MediumLimit;

        bool IsMarker(int index) => pulses[index] >= unit * MediumLimit && pulses[index] < unit * MarkerLimit;

        bool IsTrailer(int index)
        {
            if (index + TrailerRun > pulses.Length) { return true; }
            for (int each = index; each < index + TrailerRun; each++)
            {
                if (pulses[each] >= unit * ShortLimit) { return false; }
            }

            return true;
        }
    }

    // What a block's two copies give together.
    private static CommodoreTapeCopy Merge(CommodoreTapeCopy first, CommodoreTapeCopy? second)
    {
        if (first is { IsCut: false, IsWhole: true } || second is null) { return first; }
        if (second is { IsCut: false, IsWhole: true }) { return second; }

        // One that is cut short lacks the bytes from there on.
        CommodoreTapeCopy longer = second.Bytes.Length > first.Bytes.Length ? second : first;
        int[] both = [.. longer.Bytes.Select((_, index) => At(first, index) is >= 0 and int value ? value : At(second, index))];
        CommodoreTapeCopy merged = longer with { Bytes = both };
        return first.Bytes.Length == second.Bytes.Length || first.IsCut || second.IsCut || merged.IsWhole
            ? merged
            : second.Lost < first.Lost ? second : first;

        static int At(CommodoreTapeCopy copy, int index) => index < copy.Bytes.Length ? copy.Bytes[index] : -1;
    }
}
