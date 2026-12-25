// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Atari;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Where the files are in the chunks of an Atari tape's <c>.cas</c> image, which <see cref="AtariTape"/> describes.
/// </summary>
internal sealed class AtariTapeMap
{
    /// <summary>
    ///  The length of a chunk's type, length and auxiliary value.
    /// </summary>
    internal const int ChunkHeader = 8;

    // A leader is about 20 seconds, and a gap between two records about 3.
    private const int LongestGap = 10_000;

    // An hour, more than which says nothing more.
    private const int MostGap = 3_600_000;

    private readonly List<TapeRecording> _recordings = [];
    private readonly List<AtariTapeFile> _files = [];

    // How many of the bytes in no record are in the files so far.
    private int _counted;

    private AtariTapeMap(ReadOnlySpan<byte> tape)
    {
        List<AtariTapeBlock> records = [];
        int start = 0;
        int baud = AtariTape.StandardBaud;
        int gap = 0;

        // Where what comes before the next record starts.
        int next = 0;
        for (int at = 0; at + ChunkHeader <= tape.Length;)
        {
            ReadOnlySpan<byte> type = tape.Slice(at, 4);
            int length = BinaryPrimitives.ReadUInt16LittleEndian(tape[(at + 4)..]);
            int aux = BinaryPrimitives.ReadUInt16LittleEndian(tape[(at + 6)..]);
            ReadOnlySpan<byte> data = tape.Slice(at + ChunkHeader, length);
            at += ChunkHeader + length;
            if (type.SequenceEqual("baud"u8))
            {
                if (aux != 0) { baud = aux; }
                continue;
            }

            if (type.SequenceEqual("data"u8))
            {
                gap = Math.Min(gap + aux, MostGap);
                if (data.IsEmpty) { continue; }
                if (AtariTapeFile.IsRecord(data))
                {
                    if (records is [.., { } last] && (AtariTapeFile.IsEnd(last.Data) || gap >= LongestGap))
                    {
                        Add(next);
                    }

                    records.Add(new(gap, baud, data.ToArray(), Durations: null));
                    next = at;
                    gap = 0;
                    continue;
                }
            }
            else if (type.SequenceEqual("FUJI"u8) || type.SequenceEqual("pwms"u8))
            {
                continue;
            }

            // What another program recorded goes with the file before it, which loads it.
            Loose += length;
            next = at;
            gap = 0;
        }

        if (records.Count != 0) { Add(tape.Length); }

        void Add(int to)
        {
            AtariTapeFile file = AtariTapeFile.Read(records);
            _files.Add(file);
            _recordings.Add(Recording(file, start, to) with { Loose = Loose - _counted });
            _counted = Loose;
            records.Clear();
            start = to;
        }
    }

    /// <summary>
    ///  Gets the files.
    /// </summary>
    internal IReadOnlyList<TapeRecording> Recordings => _recordings;

    /// <summary>
    ///  Gets how many bytes are on the tape that are in no record.
    /// </summary>
    internal int Loose { get; private set; }

    /// <summary>
    ///  Reads a tape.
    /// </summary>
    /// <param name="tape">The image's chunks, each whole.</param>
    /// <returns>The map.</returns>
    internal static AtariTapeMap Read(ReadOnlySpan<byte> tape) => new(tape);

    /// <summary>
    ///  Gets a file.
    /// </summary>
    /// <param name="recording">Where it is.</param>
    /// <returns>The file.</returns>
    internal AtariTapeFile FileOf(TapeRecording recording) => _files[_recordings.IndexOf(recording)];

    /// <summary>
    ///  Gives the tape with the settings that each file's chunks need in its own part, so that the files can be moved.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>The tape.</returns>
    internal byte[] WithSettings(ReadOnlySpan<byte> tape)
    {
        if (tape.IndexOf("baud"u8) < 0 && tape.IndexOf("pwms"u8) < 0) { return tape.ToArray(); }
        List<byte> result = [];
        byte[] baud = Rate(AtariTape.StandardBaud);
        byte[]? turbo = null;
        foreach (TapeRecording recording in _recordings)
        {
            ReadOnlySpan<byte> part = tape[recording.Start..recording.End];
            bool hasBaud = false;
            bool hasTurbo = false;
            while (part.Length >= ChunkHeader)
            {
                ReadOnlySpan<byte> chunk = part[..(ChunkHeader + BinaryPrimitives.ReadUInt16LittleEndian(part[4..]))];
                part = part[chunk.Length..];
                if (chunk.StartsWith("baud"u8))
                {
                    if (chunk[6] != 0 || chunk[7] != 0)
                    {
                        hasBaud = true;
                        baud = chunk.ToArray();
                    }
                }
                else if (chunk.StartsWith("pwms"u8))
                {
                    hasTurbo = true;
                    turbo = chunk.ToArray();
                }
                else if (chunk.StartsWith("data"u8))
                {
                    if (!hasBaud) { result.AddRange(baud); }
                    hasBaud = true;
                }
                else if (chunk.StartsWith("pwm"u8))
                {
                    if (!hasTurbo && turbo is not null) { result.AddRange(turbo); }
                    hasTurbo = true;
                }

                result.AddRange(chunk);
            }
        }

        return _recordings.Count == 0 ? tape.ToArray() : [.. result];
    }

    /// <summary>
    ///  Makes the chunk that sets the rate.
    /// </summary>
    /// <param name="baud">The rate.</param>
    /// <returns>The chunk.</returns>
    internal static byte[] Rate(int baud) => [.. "baud"u8, 0, 0, (byte)baud, (byte)(baud >> 8)];

    // A file has no name on the tape, so its contents give it one.
    private static TapeRecording Recording(AtariTapeFile file, int start, int end)
    {
        ReadOnlySpan<byte> contents = file.Contents;
        (string name, string type, string extension) =
            AtariTapeFile.IsBasic(contents)
                ? ("PROGRAM", Basic, "BAS")
                : IsText(contents)
                    ? ("TEXT", "", "TXT")
                    : AtariTapeFile.IsBoot(contents) ? ("BOOT", Boot, "BIN") : ("DATA", "", "DAT");

        MediaFile entry = new(name, name, type, contents.Length, Locked: false, Problem: file.Problem);
        return new(start, end, NameAt: null, entry, file.Contents, $"{name}.{extension}");
    }

    /// <summary>
    ///  The type of a program that CSAVE or SAVE recorded.
    /// </summary>
    internal const string Basic = "BASIC";

    /// <summary>
    ///  The type of what the machine starts from.
    /// </summary>
    internal const string Boot = "Boot";

    // Lines of characters that print, each with the Atari's end.
    private static bool IsText(ReadOnlySpan<byte> contents)
    {
        const byte LineEnd = 0x9B;
        return contents is [.., LineEnd] && !contents.ContainsAnyExceptInRange((byte)' ', LineEnd);
    }
}
