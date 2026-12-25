// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Acorn;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Where the files are in the chunks of an Acorn tape's UEF image.
/// </summary>
internal sealed class AcornTapeMap
{
    private const int BlockSize = 256;

    // A few bytes are what a leader has, or what a motor's start or stop left.
    private const int LongestStray = 16;

    // 90 minutes of 2400 Hz, which is both sides of a long tape.
    private const int MostHalfCycles = 90 * 60 * AcornTape.UnitsPerSecond;

    private readonly List<UefChunk> _chunks = [];

    // When each chunk plays, in the tape's units.
    private readonly long[] _times;
    private readonly List<AcornTapeBlock[]> _files;
    private readonly List<TapeRecording> _recordings = [];

    // The half-cycles that a chunk has to start at, in order: where each file's part and blocks start and its blocks end.
    private readonly List<int> _cuts = [];
    private readonly List<int> _halfCycles;

    private AcornTapeMap(byte[] tape)
    {
        List<int> halfCycles = UefFormat.Chunks(tape, _chunks.Add, MostHalfCycles);
        _halfCycles = halfCycles;
        _chunks.Add(new(tape.Length, 0, halfCycles.Count, _chunks.Count == 0 ? 1200 : Last(tape, _chunks[^1])));
        _times = new long[_chunks.Count];
        long time = 0;
        int played = 0;
        for (int index = 0; index < _chunks.Count; index++)
        {
            for (; played < _chunks[index].HalfCycle; played++) { time += halfCycles[played]; }
            _times[index] = time;
        }

        // Where each byte that is in no block ends, in order.
        List<int> others = [];
        _files = Files(AcornTapeReader.Blocks(halfCycles, others));
        Loose = others.Count;
        int part = 0;
        int counted = 0;
        for (int index = 0; index < _files.Count; index++)
        {
            AcornTapeBlock[] blocks = _files[index];
            int after = index + 1 == _files.Count
                ? halfCycles.Count
                : Boundary(halfCycles, others, blocks[^1].End, _files[index + 1][0].Start);

            int first = counted;
            int before = CountTo(blocks[0].Start);
            int within = CountTo(blocks[^1].End) - before;
            counted = CountTo(after);
            _cuts.AddRange([part, blocks[0].Start, blocks[^1].End]);

            // What is before a file in its own part is its leader, but for the first file's.
            int loose = counted - (index == 0 ? first : before);
            int end = index + 1 == _files.Count ? tape.Length : _chunks[ChunkFrom(after)].At;
            int start = index == 0 ? 0 : _recordings[^1].End;
            _recordings.Add(Recording(blocks, start, end, loose) with { HasOthers = within != 0 });
            part = after;
        }

        // How many of them end by a half-cycle.
        int CountTo(int halfCycle)
        {
            int found = others.BinarySearch(halfCycle);
            return found >= 0 ? found + 1 : ~found;
        }
    }

    // Where the next file's part starts, between the end of a file's blocks and the start of the next one's: after the last
    // silence, or after what a program's own loader reads there. A loader's data goes with the file before it.
    private static int Boundary(List<int> halfCycles, List<int> others, int from, int to)
    {
        int boundary = to;
        while (boundary > from && halfCycles[boundary - 1] < AcornTones.Silence) { boundary--; }
        int first = others.BinarySearch(boundary);
        first = first >= 0 ? first + 1 : ~first;
        int last = others.BinarySearch(to);
        last = last >= 0 ? last : ~last - 1;
        if (last - first + 1 <= LongestStray) { return boundary; }

        // The dummy byte in the next file's leader has a carrier on both sides.
        const int LongestByte = 40;
        return others[others[last] - others[last - 1] > LongestByte ? last - 1 : last];
    }

    // The first chunk that starts at a half-cycle or after it.
    private int ChunkFrom(int halfCycle)
    {
        int low = 0;
        int high = _chunks.Count - 1;
        while (low < high)
        {
            int middle = (low + high) / 2;
            if (_chunks[middle].HalfCycle >= halfCycle) { high = middle; }
            else { low = middle + 1; }
        }

        return low;
    }

    /// <summary>
    ///  Gets the files.
    /// </summary>
    internal IReadOnlyList<TapeRecording> Recordings => _recordings;

    /// <summary>
    ///  Gets how many bytes are on the tape that are in no block.
    /// </summary>
    internal int Loose { get; }

    /// <summary>
    ///  Gets whether a chunk starts at each file's part and blocks, and at the end of its blocks.
    /// </summary>
    internal bool IsApart => _cuts.TrueForAll(cut => _chunks[ChunkFrom(cut)].HalfCycle == cut);

    /// <summary>
    ///  Gets whether the tape has a chunk that sets the rate.
    /// </summary>
    internal bool HasRates => _chunks.Exists(chunk => chunk.Id == UefFormat.BaudChunk);

    /// <summary>
    ///  Gets the first file's rate, or the usual one.
    /// </summary>
    internal int FirstRate => _files.Count == 0 ? 1200 : _files[0][0].Baud;

    /// <summary>
    ///  Reads a tape.
    /// </summary>
    /// <param name="tape">The image's chunks.</param>
    /// <returns>The map.</returns>
    /// <exception cref="InvalidDataException">A chunk is damaged.</exception>
    internal static AcornTapeMap Read(byte[] tape) => new(tape);

    /// <summary>
    ///  Gives the tape with each chunk that has more than one file's part, or a file's blocks and what is beside them,
    ///  written as several.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>The tape, whose half-cycles are the same.</returns>
    internal byte[] Cut(ReadOnlySpan<byte> tape)
    {
        List<byte> result = [];
        int cut = 0;
        for (int index = 0; index < _chunks.Count - 1; index++)
        {
            UefChunk chunk = _chunks[index];
            UefChunk next = _chunks[index + 1];
            while (cut < _cuts.Count && _cuts[cut] <= chunk.HalfCycle) { cut++; }
            if (cut == _cuts.Count || _cuts[cut] >= next.HalfCycle)
            {
                result.AddRange(tape[chunk.At..next.At]);
                continue;
            }

            int from = chunk.HalfCycle;
            while (from < next.HalfCycle)
            {
                while (cut < _cuts.Count && _cuts[cut] <= from) { cut++; }
                int to = cut < _cuts.Count ? Math.Min(_cuts[cut], next.HalfCycle) : next.HalfCycle;

                // Written tones start at the usual rate.
                result.AddRange(Rate(1200));
                result.AddRange(UefFormat.Write(_halfCycles.GetRange(from, to - from)).AsSpan(UefFormat.HeaderLength));
                from = to;
            }

            result.AddRange(Rate(next.Baud));
        }

        return [.. result];
    }

    /// <summary>
    ///  Gives when a chunk plays.
    /// </summary>
    /// <param name="at">Its place, or the end.</param>
    /// <returns>The seconds from the tape's start.</returns>
    internal double SecondsAt(int at) =>
        (double)_times[_chunks.FindIndex(chunk => chunk.At >= at)] / AcornTape.UnitsPerSecond;

    /// <summary>
    ///  Gets a file's rate.
    /// </summary>
    /// <param name="recording">The file.</param>
    /// <returns>The rate.</returns>
    internal int RateOf(TapeRecording recording) => BlocksIn(recording)[0].Baud;

    /// <summary>
    ///  Gets a file's name as the tape has it.
    /// </summary>
    /// <param name="recording">The file.</param>
    /// <returns>The name.</returns>
    internal byte[] NameOf(TapeRecording recording) => BlocksIn(recording)[0].Name;

    /// <summary>
    ///  Gets where the chunks with a file's blocks start and end, and the rate that is set there.
    /// </summary>
    /// <param name="recording">The file.</param>
    /// <returns>The places, and the rate after them.</returns>
    internal (int Start, int End, int Rate) BlocksOf(TapeRecording recording)
    {
        AcornTapeBlock[] blocks = BlocksIn(recording);
        UefChunk start = _chunks[ChunkFrom(blocks[0].Start + 1) - 1];
        UefChunk end = _chunks[ChunkFrom(blocks[^1].End)];
        return (start.At, end.At, end.Baud);
    }

    /// <summary>
    ///  Tells whether a chunk that is not read here is among a file's blocks.
    /// </summary>
    /// <param name="start">Where the blocks' chunks start.</param>
    /// <param name="end">Where they end.</param>
    /// <returns>Whether one is.</returns>
    internal bool HasNotes(int start, int end) => _chunks.Exists(
        chunk => chunk.At >= start
            && chunk.At < end
            && chunk.Id is not (0x0100 or 0x0102 or 0x0104 or 0x0110 or 0x0111 or 0x0112 or 0x0114 or 0x0116 or UefFormat.BaudChunk));

    /// <summary>
    ///  Gives the tape with the rate set where each file starts, so that they can be moved.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>The tape.</returns>
    internal byte[] WithRates(byte[] tape)
    {
        List<byte> result = [];
        foreach (TapeRecording recording in _recordings)
        {
            // Unless a rate is set in the part before anything that has one.
            int first = _chunks.FindIndex(chunk => chunk.At >= recording.Start);
            int set = _chunks.FindIndex(first, chunk => chunk.Id is 0x0100 or 0x0102 or 0x0104 or 0x0111 || IsRate(tape, chunk));
            if (set >= 0 && _chunks[set].Id != UefFormat.BaudChunk) { result.AddRange(Rate(_chunks[first].Baud)); }
            result.AddRange(tape.AsSpan(recording.Start, recording.End - recording.Start));
        }

        return _recordings.Count == 0 ? tape : [.. result];
    }

    /// <summary>
    ///  Makes the chunk that sets the rate.
    /// </summary>
    /// <param name="baud">The rate.</param>
    /// <returns>The chunk.</returns>
    internal static byte[] Rate(int baud) => [0x17, 0x01, 2, 0, 0, 0, (byte)baud, (byte)(baud >> 8)];

    private AcornTapeBlock[] BlocksIn(TapeRecording recording) => _files[_recordings.IndexOf(recording)];

    // Whether a chunk sets the rate, which one too short does not.
    private static bool IsRate(byte[] tape, UefChunk chunk) =>
        chunk.Id == UefFormat.BaudChunk && BinaryPrimitives.ReadInt32LittleEndian(tape.AsSpan(chunk.At + 2)) >= 2;

    // The rate after the last chunk.
    private static int Last(byte[] tape, UefChunk last) => IsRate(tape, last)
        ? BinaryPrimitives.ReadUInt16LittleEndian(tape.AsSpan(last.At + 6)) == 300 ? 300 : 1200
        : last.Baud;

    // The blocks of each file: those in a row that have its name and count up.
    private static List<AcornTapeBlock[]> Files(List<AcornTapeBlock> blocks)
    {
        List<AcornTapeBlock[]> files = [];
        List<AcornTapeBlock> file = [];
        foreach (AcornTapeBlock block in blocks)
        {
            if (file is [.., { } last] && (last.IsLast || block.Number <= last.Number || !block.Name.AsSpan().SequenceEqual(last.Name)))
            {
                files.Add([.. file]);
                file.Clear();
            }

            file.Add(block);
        }

        if (file.Count != 0) { files.Add([.. file]); }
        return files;
    }

    private static TapeRecording Recording(AcornTapeBlock[] blocks, int start, int end, int loose)
    {
        AcornTapeBlock first = blocks[0];
        List<byte> contents = [];
        string? problem = null;
        int next = 0;
        foreach (AcornTapeBlock block in blocks)
        {
            if (block.Number > next)
            {
                // No program is longer than the memory, which has 256 blocks.
                bool isFilled = block.Number < 0x100;
                if (isFilled) { contents.AddRange(new byte[(block.Number - next) * BlockSize]); }
                problem ??= block.Number - next == 1
                    ? $"Block {next:X2} of it did not read{(isFilled ? ", and is zeros here" : "")}."
                    : $"Blocks {next:X2} to {block.Number - 1:X2} of it did not read{(isFilled ? ", and are zeros here" : "")}.";
            }

            if (!block.IsWhole) { problem ??= $"Block {block.Number:X2} of it did not read whole."; }
            contents.AddRange(block.Data);
            next = block.Number + 1;
        }

        if (!blocks[^1].IsLast) { problem ??= "Its last block did not read, so its end is missing."; }
        string name = string.Concat(first.Name.Select(value => value is >= (byte)' ' and <= (byte)'~' and not ((byte)'/' or (byte)'"') ? (char)value : '_'));
        MediaFile file = new(
            name,
            name,
            "",
            contents.Count,
            Locked: first.IsLocked,
            Address: first.LoadAddress,
            ExecutionAddress: first.ExecutionAddress,
            Problem: problem);

        return new(start, end, NameAt: start, file, [.. contents], name)
        {
            Loose = loose,
            Inf = $"{(name.Contains(' ', StringComparison.Ordinal) ? $"\"{name}\"" : name)} {first.LoadAddress:X8} {first.ExecutionAddress:X8} {contents.Count:X8}{(first.IsLocked ? " L" : "")}\n"
        };
    }
}
