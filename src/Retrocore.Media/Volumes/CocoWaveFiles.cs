// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files on a recording of a Color Computer's tape, a WAV file, which can be changed.
/// </summary>
/// <remarks>
///  <para>
///   The files are those of the bytes in the sound (<see cref="CocoSound"/>), and each keeps its own part of it, from its
///   leader on, so that a change leaves the others as they were recorded. A new one is made as the machine records it,
///   in the format of the recording and as loud.
///  </para>
/// </remarks>
internal sealed class CocoWaveFiles : CocoTapeFiles
{
    // How loud a file is on a tape that has none.
    private const int BlankVolume = 16_000;

    private readonly byte[] _wave;
    private readonly int _rate;
    private readonly int _frame;
    private readonly int _volume;
    private readonly bool _isInverted;
    private readonly byte[][] _headers;

    private CocoWaveFiles(byte[] wave, WaveFile file, List<(TapeRecording Recording, byte[] Header)> found, int volume, bool isInverted)
        : base(file.FrameBytes(), [.. found.Select(each => each.Recording)])
    {
        _wave = wave;
        _rate = file.SampleRate;
        _frame = file.FrameLength;
        _volume = found.Count == 0 ? BlankVolume : volume;
        _isInverted = isInverted;
        _headers = [.. found.Select(each => each.Header)];
        if (file.Truncation is { } truncation) { Report(truncation); }
    }

    /// <summary>
    ///  Opens a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <returns>
    ///  The volume, or null when no file of a Color Computer's reads from it and it does not say that it is for one.
    /// </returns>
    /// <exception cref="InvalidDataException">The WAV file is of a kind that is not read.</exception>
    internal static CocoWaveFiles? OpenWave(byte[] wave)
    {
        (List<(TapeRecording Recording, byte[] Header)> found, int volume, bool isInverted) = Find(wave);
        return found.Count == 0 && !TapeMark.Is(wave, Tape) ? null : new(wave, WaveFile.Read(wave), found, volume, isInverted);
    }

    private static (List<(TapeRecording Recording, byte[] Header)> Files, int Volume, bool IsInverted) Find(byte[] wave)
    {
        WaveFile file = WaveFile.Read(wave);
        (byte[] bytes, int[] frames, int volume, bool isInverted) = CocoSound.Read(new(wave));

        // The reader takes only a tape that starts with a leader, and a recording can start with noise.
        int first = bytes.AsSpan().IndexOf(CocoTape.Leader);
        if (first < 0) { return ([], volume, isInverted); }
        IReadOnlyList<TapeRecording> read = CocoTapeReader.Read(bytes[first..]);
        List<(TapeRecording Recording, byte[] Header)> files = [];
        for (int index = 0; index < read.Count; index++)
        {
            TapeRecording recording = read[index];
            int name = first + (recording.NameAt ?? recording.Start);
            int leader = name - 4;
            while (leader > first + recording.Start && bytes[leader - 1] == CocoTape.Leader)
            {
                leader--;
            }

            int end = index + 1 == read.Count ? file.Frames : frames[first + recording.End];
            TapeRecording sound = recording with
            {
                Start = index == 0 ? 0 : frames[first + recording.Start] * file.FrameLength,
                End = end * file.FrameLength,

                // The block's leader, and its checksum's end.
                NameAt = frames[leader] * file.FrameLength,
                HeaderEnd = frames[name + CocoTapeReader.HeaderLength + 1] * file.FrameLength
            };

            files.Add((sound, bytes[name..(name + CocoTapeReader.HeaderLength)]));
        }

        return (files, volume, isInverted);
    }

    /// <inheritdoc/>
    protected override double BytesPerSecond => (double)_rate * _frame;

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape) => TapeMark.Image(_wave, tape, Tape);

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) =>
        [.. Find(WaveFile.Replace(_wave, tape)).Files.Select(file => file.Recording)];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Silence between two parts is in the one before it wherever it was, so the files say that they are the same, not
    ///   where they are.
    ///  </para>
    /// </remarks>
    protected override bool AreApart(byte[] tape, List<byte[]> parts)
    {
        IReadOnlyList<TapeRecording> found = Reads(tape);
        return found.Count == parts.Count
            && parts.Index().All(part => Reads(part.Item) is [{ } alone] && IsSame(alone, found[part.Index]));
    }

    /// <inheritdoc/>
    protected override byte[] NameOf(TapeRecording recording) =>
        _headers[Recordings.TakeWhile(each => each != recording).Count()][..CocoTape.NameLength];

    /// <inheritdoc/>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        // A program is at most the machine's memory, 64K. Text can be longer, and this much takes over 20 minutes to play.
        const int Most = 0x40000;
        if (contents.Length > Most)
        {
            throw new ArgumentException("The file is larger than a recording takes here, 256K.", nameof(contents));
        }

        byte[] bytes = base.Record(name, contents, options, there);
        byte[] sound = Sound(bytes, hasSilence: true);

        // A recording of few samples a second can be too coarse for the machine's tones.
        return Reads(sound) is [{ } read]
            && CocoTapeReader.Read(bytes) is [{ } made]
            && IsSame(read, made)
                ? [.. there is { NameAt: { } at } ? Image[there.Start..at] : [], .. sound]
                : throw TooCoarse();
    }

    private IOException TooCoarse() =>
        new($"The recording has {_rate:N0} samples a second, which is too few for the machine's sound.");

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording)
    {
        int index = Recordings.TakeWhile(each => each != recording).Count();
        byte[] named = Named(name);

        // Its own data follows a new leader and name block.
        byte[] block = [.. _headers[index]];
        named.CopyTo(block, 0);
        byte[] sound = Sound(CocoTape.WriteHeader(block), hasSilence: false);
        byte[] tape = [.. Image[..at], .. sound, .. Image[recording.HeaderEnd..]];
        IReadOnlyList<TapeRecording> found = Reads(tape);
        return found.Count == Recordings.Count
            && found[index].File.Name == name.ToUpperInvariant()
            && found.Index().All(each => each.Index == index
                ? each.Item.Contents.AsSpan().SequenceEqual(recording.Contents)
                : IsSame(each.Item, Recordings[each.Index]))
                    ? tape
                    : throw TooCoarse();
    }

    // Bytes as sound in the recording's format, as loud as it is.
    private byte[] Sound(ReadOnlySpan<byte> bytes, bool hasSilence)
    {
        WaveFile file = WaveFile.Read(_wave);
        List<sbyte> samples = CocoSound.Write(bytes, _rate, _isInverted, hasSilence);
        if ((long)samples.Count * _frame > Array.MaxLength)
        {
            throw new InvalidDataException("The file's sound would be larger than a recording can be here.");
        }

        byte[] sound = new byte[samples.Count * _frame];
        for (int frame = 0; frame < samples.Count; frame++)
        {
            file.PutFrame(sound.AsSpan(frame * _frame, _frame), (short)(samples[frame] * _volume));
        }

        return sound;
    }
}
