// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Finds the files on a Color Computer tape.
/// </summary>
/// <remarks>
///  <para>
///   Each file is its name block, its data blocks and an end block (<see cref="CocoTape"/>), with a leader of <c>$55</c>
///   bytes before the name and before the data, or before every block of a file with gaps, as one of text has. The
///   contents are those of the same file on an RS-DOS disk: a program in BASIC's tokens has <c>$FF</c> and its length
///   before it, and a machine-language one is a block at an address and the address it starts at, as <c>SAVEM</c> writes.
///  </para>
/// </remarks>
internal static class CocoTapeReader
{
    /// <summary>
    ///  Where a name block has the file's type, the first of its flags and its addresses, after its name.
    /// </summary>
    internal const int TypeAt = CocoTape.NameLength;

    /// <summary>
    ///  How many bytes a name block has.
    /// </summary>
    internal const int HeaderLength = 15;

    /// <summary>
    ///  Finds the files.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <returns>The files, or an empty list for an image that is no such tape.</returns>
    internal static IReadOnlyList<TapeRecording> Read(byte[] tape)
    {
        List<TapeRecording> found = [];
        if (tape.Length == 0 || tape[0] != CocoTape.Leader) { return found; }
        int at = 0;
        while (NextName(tape, at) is { } name)
        {
            // The part starts with the leader, though the file before it can end in the same byte.
            int start = name.Start;
            while (start > at && tape[start - 1] == CocoTape.Leader) { start--; }
            if (found is [.., { } last])
            {
                // The byte that ends the last block is not the leader's.
                if (start == at && start < name.Start) { start++; }
                found[^1] = Ended(tape, last, start);
            }

            int loose = found.Count == 0 ? TapeRecording.CountLoose(tape.AsSpan(0, name.Start)) : 0;
            TapeRecording recording = File(tape, found.Count == 0 ? 0 : start, name) with { Loose = loose };
            at = recording.End;
            found.Add(recording);
        }

        if (found is [.., { } final]) { found[^1] = Ended(tape, final, tape.Length); }
        return found;
    }

    // A file whose part ends after its last block, with what is between.
    private static TapeRecording Ended(byte[] tape, TapeRecording file, int end) =>
        file with { End = end, Loose = file.Loose + TapeRecording.CountLoose(tape.AsSpan(file.End, end - file.End)) };

    // The next name block, whole or, after enough of a leader, with a byte that is wrong.
    private static CocoBlock? NextName(byte[] tape, int at)
    {
        while (Next(tape, at) is { } block)
        {
            if (block is { Type: CocoTape.NameBlock, Data.Length: HeaderLength }
                && (block.IsGood || HasLeader(tape, block.Start)))
            {
                return block;
            }

            at = block.IsGood ? block.End : block.Start + 2;
        }

        return null;
    }

    private static bool HasLeader(byte[] tape, int at)
    {
        const int Least = 16;
        return at >= Least && !tape.AsSpan(at - Least, Least).ContainsAnyExcept(CocoTape.Leader);
    }

    // The next block, from the $55 and sync byte before it on, or null when no whole one follows.
    private static CocoBlock? Next(byte[] tape, int at)
    {
        for (; at + 4 < tape.Length; at++)
        {
            byte type = tape[at + 2];
            int length = tape[at + 3];
            bool isBlock = tape[at] == CocoTape.Leader
                && tape[at + 1] == CocoTape.Sync
                && type is CocoTape.NameBlock or CocoTape.DataBlock or CocoTape.EndBlock;

            if (!isBlock || at + 5 + length > tape.Length) { continue; }
            byte[] data = tape[(at + 4)..(at + 4 + length)];
            byte sum = (byte)(type + length + data.Sum(value => value));
            return new(at, at + 5 + length, type, data, tape[at + 4 + length] == sum);
        }

        return null;
    }

    private static TapeRecording File(byte[] tape, int start, CocoBlock name)
    {
        List<byte> bytes = [];
        string? problem = name.IsGood ? null : "Its name block has a bad checksum.";
        int at = name.End;
        while (true)
        {
            if (Next(tape, at) is not { } block || block.Type == CocoTape.NameBlock)
            {
                problem ??= "It has no end block.";
                break;
            }

            // After a stop of the motor, which a leader follows, a few bytes can be wrong; more, or others, were a block.
            int loose = TapeRecording.CountLoose(tape.AsSpan(at, block.Start - at));
            if (loose > 16 || (loose > 0 && !HasLeader(tape, block.Start)))
            {
                problem ??= $"After byte {bytes.Count:N0} is something that is no block.";
            }

            at = block.End;
            if (!block.IsGood)
            {
                problem ??= $"The block at byte {bytes.Count:N0} has a bad checksum.";
            }

            if (block.Type == CocoTape.EndBlock) { break; }
            bytes.AddRange(block.Data);
        }

        byte type = name.Data[TypeAt];
        bool ascii = name.Data[TypeAt + 1] != 0;
        int entry = BinaryPrimitives.ReadUInt16BigEndian(name.Data.AsSpan(TypeAt + 3));
        int address = BinaryPrimitives.ReadUInt16BigEndian(name.Data.AsSpan(TypeAt + 5));
        bool isMachine = type == CocoTape.MachineLanguage && !ascii;
        byte[]? contents = (type, ascii) switch
        {
            (_, true) => [.. bytes],
            (CocoTape.MachineLanguage or CocoTape.Basic, _) when bytes.Count > 0xFFFF => null,
            (CocoTape.MachineLanguage, _) => Module(address, [.. bytes], entry),
            (CocoTape.Basic, _) => [0xFF, (byte)(bytes.Count >> 8), (byte)bytes.Count, .. bytes],
            _ => [.. bytes]
        };

        string shown = string.Concat(name.Data[..CocoTape.NameLength].Select(value => value is >= 0x20 and < 0x7F ? (char)value : '_')).TrimEnd();
        if (shown.Length == 0) { shown = "_"; }
        string kind = type switch
        {
            CocoTape.Basic => "BASIC",
            CocoTape.Data => "data",
            CocoTape.MachineLanguage => "machine",
            _ => $"${type:X2}"
        };

        MediaFile file = new(
            shown,
            shown,
            ascii ? $"{kind} ASCII" : kind,
            contents?.Length,
            Address: isMachine ? address : null,
            ExecutionAddress: isMachine ? entry : null,
            TypeCode: type,
            Problem: problem ?? (contents is null ? "It is larger than memory." : null));

        string extension = type switch { CocoTape.Basic => ".BAS", CocoTape.MachineLanguage => ".BIN", _ => ".DAT" };
        return new(start, at, name.Start + 4, file, contents, $"{shown}{extension}");
    }

    // The bytes as SAVEM writes them on a disk.
    private static byte[] Module(int address, byte[] bytes, int entry) =>
    [
        0, (byte)(bytes.Length >> 8), (byte)bytes.Length, (byte)(address >> 8), (byte)address,
        .. bytes,
        0xFF, 0, 0, (byte)(entry >> 8), (byte)entry
    ];
}
