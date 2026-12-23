// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Finds the files on a TRS-80 tape.
/// </summary>
/// <remarks>
///  <para>
///   A 500 or 250 baud recording opens with a leader of zero bytes and <c>$A5</c>, and a 1500 baud one of the Model III
///   and 4 with a leader of <c>$55</c> bytes and <c>$7F</c>. What follows is a Level II BASIC program, a <c>SYSTEM</c>
///   program or a Level I block, as <see cref="CassetteFormat"/> tells them, or else data, up to the next leader. The
///   contents of a BASIC or <c>SYSTEM</c> program are those of the same file on an LDOS disk: <c>$FF</c> and the program
///   from its first line's link, or a load module (<see cref="LoadModule"/>).
///  </para>
/// </remarks>
internal static class Trs80TapeReader
{
    /// <summary>
    ///  The type of a BASIC program.
    /// </summary>
    internal const string Basic = "BASIC";

    /// <summary>
    ///  The type of a machine-language program.
    /// </summary>
    internal const string System = "SYSTEM";

    /// <summary>
    ///  The type of Level I memory that is no BASIC program.
    /// </summary>
    internal const string Memory = "memory";

    /// <summary>
    ///  The type of a recording that is none of the others.
    /// </summary>
    internal const string Data = "data";

    /// <summary>
    ///  The sync byte of a 1500 baud recording.
    /// </summary>
    internal const byte FastSync = 0x7F;

    /// <summary>
    ///  The byte of a 1500 baud recording's leader.
    /// </summary>
    internal const byte FastLeader = 0x55;

    /// <summary>
    ///  The sync byte of a 500 or 250 baud recording.
    /// </summary>
    internal const byte Sync = 0xA5;

    private const byte BasicHeader = 0xD3;
    private const byte SystemHeader = 0x55;
    private const int Level1Program = 0x4200;

    // The least leader that starts a recording after the first, rather than bytes of the one before it.
    private const int LaterLeader = 32;

    /// <summary>
    ///  Finds the files.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <returns>The files, or an empty list for an image that is no such tape.</returns>
    internal static IReadOnlyList<TapeRecording> Read(byte[] tape)
    {
        List<TapeRecording> found = [];
        if (Leader(tape, 0, least: 1) is not { Start: 0 } leader) { return found; }
        while (true)
        {
            TapeRecording recording = Recording(tape, leader.Start, leader.Sync + 1, isFast: tape[leader.Sync] == FastSync);
            (int Start, int Sync)? next = Leader(tape, recording.End, LaterLeader);
            Add(tape, found, recording, next?.Start ?? tape.Length);
            if (next is null) { break; }
            leader = next.Value;
        }

        return Programs(tape, found);
    }

    /// <summary>
    ///  Finds the files when it is known where each recording starts, so that one that is cut short takes nothing of the
    ///  next one for its own.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <param name="starts">Where each recording's leader starts, the first at 0.</param>
    /// <returns>The files, or an empty list for an image that is no such tape.</returns>
    internal static IReadOnlyList<TapeRecording> Read(byte[] tape, int[] starts)
    {
        List<TapeRecording> found = [];
        for (int index = 0; index < starts.Length; index++)
        {
            int start = starts[index];
            int end = index + 1 < starts.Length ? starts[index + 1] : tape.Length;
            byte[] part = tape[start..end];
            if (Leader(part, 0, least: 1) is not { } leader) { continue; }

            TapeRecording recording = Recording(part, 0, leader.Sync + 1, isFast: part[leader.Sync] == FastSync);
            recording = recording with
            {
                Start = start,
                End = start + recording.End,
                NameAt = start + recording.NameAt
            };

            Add(tape, found, recording, end);
        }

        return Programs(tape, found);
    }

    // Adds a recording, whose part of the tape goes on to an end.
    private static void Add(byte[] tape, List<TapeRecording> found, TapeRecording recording, int end)
    {
        int loose = recording.File.Type == Data ? 0 : TapeRecording.CountLoose(tape.AsSpan(recording.End, end - recording.End));
        recording = recording with { End = end, Loose = loose };

        // Data is recorded a line at a time, each with a leader, which is one file.
        if (recording.File.Type == Data && found.Count != 0 && found[^1].File.Type == Data)
        {
            found[^1] = found[^1] with { End = recording.End };
        }
        else
        {
            found.Add(recording);
        }
    }

    // Zeros and an $A5 can be anything, unless a program follows them somewhere.
    private static List<TapeRecording> Programs(byte[] tape, List<TapeRecording> found) =>
        found.TrueForAll(recording => recording.File.Type == Data)
            ? []
            : [.. found.Select(recording => recording.File.Type == Data ? Whole(tape, recording) : recording)];

    /// <summary>
    ///  Finds the recordings, each with its own leader, of which a file of data can have many.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <returns>
    ///  Where each starts, has its sync byte and ends, and whether it is at Level I's speed, as every one is on a tape
    ///  with a block of Level I's and no program of Level II's.
    /// </returns>
    internal static List<(int Start, int Sync, int End, bool IsLevel1)> Leaders(byte[] tape)
    {
        List<(int Start, int Sync, int End, bool IsLevel1)> found = [];
        bool isLevel1Tape = false;
        bool isLevel2Tape = false;
        (int Start, int Sync)? next = Leader(tape, 0, least: 1);
        while (next is { } leader)
        {
            TapeRecording recording = Recording(tape, leader.Start, leader.Sync + 1, isFast: tape[leader.Sync] == FastSync);
            next = Leader(tape, recording.End, LaterLeader);
            bool isLevel1 = recording is { File.Name: "LEVEL1", NameAt: null };
            isLevel1Tape |= isLevel1;
            isLevel2Tape |= recording.NameAt is not null;
            found.Add((leader.Start, leader.Sync, next?.Start ?? tape.Length, isLevel1));
        }

        // A damaged block does not say that it is Level I's.
        return isLevel1Tape && !isLevel2Tape
            ? [.. found.Select(part => (part.Start, part.Sync, part.End, true))]
            : found;
    }

    private static TapeRecording Whole(byte[] tape, TapeRecording data)
    {
        byte[] contents = tape[data.Start..data.End];
        return data with { Contents = contents, File = data.File with { Length = contents.Length } };
    }

    // The next leader and its sync byte, from a place on.
    private static (int Start, int Sync)? Leader(byte[] tape, int from, int least)
    {
        for (int at = from; at < tape.Length;)
        {
            byte value = tape[at];
            int end = at + 1;
            while (end < tape.Length && tape[end] == value) { end++; }
            bool isLeader = end < tape.Length && (value, tape[end]) is (0, Sync) or (FastLeader, FastSync);
            if (isLeader && end - at >= least)
            {
                return (at, end);
            }

            at = end;
        }

        return null;
    }

    // The recording whose bytes start at a place. Its end is where its own bytes do.
    private static TapeRecording Recording(byte[] tape, int start, int at, bool isFast)
    {
        ReadOnlySpan<byte> rest = tape.AsSpan(at);
        if (rest.StartsWith([BasicHeader, BasicHeader, BasicHeader]) && rest.Length > 3)
        {
            return BasicProgram(tape, start, at + 3);
        }

        if (IsSystem(rest)) { return SystemProgram(tape, start, at + 1); }
        if (!isFast && Level1(rest) is { } block)
        {
            byte[] contents = tape[(at + 4)..(at + 4 + block.Length)];

            // The copy's name keeps the address, as an Apple's binary file's does.
            string copy = $"LEVEL1#06{block.Address:X4}";
            bool isBasic = block.Address == Level1Program;
            MediaFile file = new("LEVEL1", "LEVEL1", isBasic ? Basic : Memory, contents.Length, Address: block.Address);
            return new(start, at + 4 + block.Length + 1, NameAt: null, file, contents, copy);
        }

        return new(start, at, NameAt: null, new("DATA", "DATA", Data), Contents: null, "DATA");
    }

    // A program from its one-character name on, up to the zero link after its last line.
    private static TapeRecording BasicProgram(byte[] tape, int start, int nameAt)
    {
        string name = Shown(tape.AsSpan(nameAt, 1));
        int from = nameAt + 1;
        int? end = ProgramEnd(tape, from);
        string? problem = end is null ? "The tape ends before the program does." : null;
        byte[] contents = [0xFF, .. tape[from..(end ?? tape.Length)]];
        MediaFile file = new(name, name, Basic, contents.Length, Problem: problem);
        return new(start, end ?? tape.Length, nameAt, file, contents, $"{name}.BAS");
    }

    /// <summary>
    ///  Finds the end of a program: past the zero link after its last line.
    /// </summary>
    /// <param name="bytes">Bytes that have the program.</param>
    /// <param name="at">Where its first line's link is.</param>
    /// <returns>The end, or null when the bytes end before the program does.</returns>
    internal static int? ProgramEnd(ReadOnlySpan<byte> bytes, int at)
    {
        while (at + 2 <= bytes.Length)
        {
            if (bytes[at] == 0 && bytes[at + 1] == 0) { return at + 2; }

            // The line's link and number, then its text up to a zero.
            at += 4;
            int length = at < bytes.Length ? bytes[at..].IndexOf((byte)0) : -1;
            if (length < 0) { return null; }
            at += length + 1;
        }

        return null;
    }

    // The header of a SYSTEM program: $55, a name, then a block or the entry address.
    private static bool IsSystem(ReadOnlySpan<byte> bytes)
    {
        const int First = 1 + SystemTape.NameLength;
        if (bytes.Length <= First || bytes[0] != SystemHeader || bytes[First] is not (SystemTape.Data or SystemTape.End))
        {
            return false;
        }

        return bytes[1] is > (byte)' ' and <= (byte)'~'
            && bytes[2..First].IndexOfAnyExceptInRange((byte)' ', (byte)'~') is var other
            && (other < 0 || bytes[(2 + other)..First].IndexOfAnyExcept((byte)0) < 0);
    }

    // A program from its name on, up to its entry address. A byte between blocks is passed over, as the ROM does.
    private static TapeRecording SystemProgram(byte[] tape, int start, int nameAt)
    {
        string name = Shown(tape.AsSpan(nameAt, SystemTape.NameLength));
        int at = nameAt + SystemTape.NameLength;
        List<(int Address, byte[] Bytes)> blocks = [];
        string? problem = null;
        int? entry = null;
        bool isCut = false;
        while (entry is null && !isCut)
        {
            if (at + 3 > tape.Length)
            {
                isCut = true;
                problem = "The tape ends before the program does.";
                break;
            }

            byte kind = tape[at++];
            if (kind == SystemTape.End)
            {
                entry = tape[at] | (tape[at + 1] << 8);
                at += 2;
            }
            else if (kind == SystemTape.Data)
            {
                int count = tape[at] == 0 ? SystemTape.BlockSize : tape[at];
                if (at + 3 + count + 1 > tape.Length)
                {
                    isCut = true;
                    problem = "The tape ends before the program does.";
                    break;
                }

                int address = tape[at + 1] | (tape[at + 2] << 8);
                byte[] bytes = tape[(at + 3)..(at + 3 + count)];
                byte sum = (byte)(tape[at + 1] + tape[at + 2] + bytes.Sum(value => value));
                at += 3 + count;
                if (tape[at++] != sum)
                {
                    problem ??= $"The block at ${address:X4} has a bad checksum.";
                }

                blocks.Add((address, bytes));
            }
            else if (kind is not (0 or FastLeader))
            {
                problem ??= "Among its blocks is something that is no block.";
            }
            else
            {
                // The rest of a run, unless it is the next file's leader.
                int run = at - 1;
                while (at < tape.Length && tape[at] == kind) { at++; }
                if (at < tape.Length && at - run >= LaterLeader && (kind, tape[at]) is (0, Sync) or (FastLeader, FastSync))
                {
                    at = run;
                    problem ??= "The next file starts before the program ends.";
                    break;
                }
            }
        }

        byte[]? contents = entry is { } begins && blocks.Count != 0 ? LoadModule.Write(blocks, begins) : null;
        MediaFile file = new(
            name,
            name,
            System,
            contents?.Length,
            Address: blocks.Count == 0 ? null : blocks[0].Address,
            ExecutionAddress: entry,
            Problem: problem ?? (contents is null ? "It loads nothing." : null));

        return new(start, isCut ? tape.Length : at, nameAt, file, contents, $"{name}.CMD");
    }

    // A Level I block in RAM, whose bytes and the one after them sum to zero, or null.
    private static (int Address, int Length)? Level1(ReadOnlySpan<byte> bytes)
    {
        const int Ram = 0x4000;
        if (bytes.Length < 5) { return null; }
        int address = (bytes[0] << 8) | bytes[1];
        int length = ((bytes[2] << 8) | bytes[3]) - address;
        if (address < Ram || length <= 0 || 4 + length >= bytes.Length) { return null; }
        int sum = 0;
        foreach (byte value in bytes.Slice(4, length + 1)) { sum += value; }
        return (byte)sum == 0 ? (address, length) : null;
    }

    // A name without its padding, and with a mark for what does not show.
    private static string Shown(ReadOnlySpan<byte> name)
    {
        string shown = string.Concat(name.TrimEnd([(byte)' ', (byte)0]).ToArray().Select(value => value is > 0x20 and < 0x7F ? (char)value : '_'));
        return shown.Length == 0 ? "_" : shown;
    }
}
