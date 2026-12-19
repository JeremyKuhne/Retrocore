// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A TI-99/4A cassette tape: the levels the console's comparator reads from it, or that its tape output records
///  onto it, a bit a sample.
/// </summary>
/// <remarks>
///  <para>
///   A tape read from a <c>.wav</c> recording holds the levels a cassette input's coupling and comparator give its
///   samples (<see cref="WaveTape.Levels"/>, the shared model, documented against the Color Computer's tones and not
///   checked against the TI's circuit), so the console's own routine times the signal, as it would a real tape's. A
///   blank tape records at <see cref="RecordingRate"/> samples a second and writes back
///   (<see cref="ToWave"/>, <see cref="Ti99TapeCodec"/>) as a square wave at half scale either way, whose levels read
///   back the same.
///  </para>
/// </remarks>
public sealed class Ti99Tape : IMedium
{
    /// <summary>
    ///  The <see cref="MediumSnapshot.Kind"/> of a tape's snapshot: its samples a second (4 bytes) and samples (8),
    ///  little-endian, then its levels, 8 bytes for each 64 samples.
    /// </summary>
    public const string SnapshotKind = "ti99-levels";

    /// <summary>
    ///  The samples a second of a blank tape, which the deck records at.
    /// </summary>
    public const int RecordingRate = 44_100;

    // The swing of a written level, either side of silence.
    private const short Swing = 16_000;

    // The snapshot's header: the rate and the samples.
    private const int HeaderSize = 12;

    private readonly List<ulong> _levels;
    private bool _writeProtected;

    /// <summary>
    ///  Creates a blank tape to record onto.
    /// </summary>
    public Ti99Tape()
    {
        _levels = [];
        SampleRate = RecordingRate;
    }

    private Ti99Tape(ulong[] levels, long frames, int rate)
    {
        _levels = [.. levels];
        Frames = frames;
        SampleRate = rate;
    }

    /// <summary>
    ///  Gets the samples a second.
    /// </summary>
    public int SampleRate { get; }

    /// <summary>
    ///  Gets the samples on the tape.
    /// </summary>
    public long Frames { get; private set; }

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    public bool IsWriteProtected
    {
        get => _writeProtected;
        set
        {
            if (value == _writeProtected) { return; }
            _writeProtected = value;
            Version++;
        }
    }

    /// <summary>
    ///  Reads a tape from a <c>.wav</c> recording.
    /// </summary>
    /// <param name="wave">The file's bytes.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">The file is not a WAV recording <see cref="WaveTape"/> reads.</exception>
    public static Ti99Tape FromWave(ReadOnlySpan<byte> wave) => FromRecording(new WaveTape(wave));

    /// <summary>
    ///  Makes a tape of a recording's levels.
    /// </summary>
    /// <param name="recording">The recording.</param>
    /// <returns>The tape.</returns>
    public static Ti99Tape FromRecording(WaveTape recording)
    {
        ArgumentNullException.ThrowIfNull(recording);
        return new(recording.Levels(), recording.Frames, recording.SampleRate);
    }

    /// <summary>
    ///  Gets the level of a sample: set where it is high, and high past the end, as with no tape.
    /// </summary>
    /// <param name="frame">The sample.</param>
    /// <returns>Whether it is high.</returns>
    public bool Level(long frame) =>
        frame < 0 || frame >= Frames || (_levels[(int)(frame >> 6)] & (1UL << (int)(frame & 63))) != 0;

    /// <summary>
    ///  Writes the tape as a <c>.wav</c> file: 16-bit mono at its rate, a high level at plus half scale and a low one
    ///  at minus.
    /// </summary>
    /// <returns>The file.</returns>
    public byte[] ToWave()
    {
        byte[] wave = WaveFile.Create(Frames, SampleRate);
        for (long frame = 0; frame < Frames; frame++)
        {
            WaveFile.Put(wave, frame, Level(frame) ? Swing : (short)-Swing);
        }

        return wave;
    }

    /// <inheritdoc/>
    public MediumSnapshot Snapshot()
    {
        int words = (int)((Frames + 63) / 64);
        byte[] image = new byte[HeaderSize + (words * 8)];
        BinaryPrimitives.WriteInt32LittleEndian(image, SampleRate);
        BinaryPrimitives.WriteInt64LittleEndian(image.AsSpan(4), Frames);
        for (int word = 0; word < words; word++)
        {
            BinaryPrimitives.WriteUInt64LittleEndian(image.AsSpan(HeaderSize + (word * 8)), _levels[word]);
        }

        return new(SnapshotKind, Version, _writeProtected, image);
    }

    /// <summary>
    ///  Reads a tape back from its snapshot's image.
    /// </summary>
    /// <param name="image">The image (<see cref="SnapshotKind"/>).</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">The image is not a tape's snapshot.</exception>
    public static Ti99Tape FromSnapshot(ReadOnlySpan<byte> image)
    {
        if (image.Length < HeaderSize) { throw new InvalidDataException("A tape's snapshot starts with 12 bytes."); }
        int rate = BinaryPrimitives.ReadInt32LittleEndian(image);
        long frames = BinaryPrimitives.ReadInt64LittleEndian(image[4..]);
        int bytes = image.Length - HeaderSize;
        bool fits = bytes % 8 == 0 && frames >= 0 && (frames + 63) / 64 == bytes / 8;
        if (rate <= 0 || !fits)
        {
            throw new InvalidDataException("A tape's snapshot does not hold its samples' levels.");
        }

        ulong[] levels = new ulong[(int)((frames + 63) / 64)];
        for (int word = 0; word < levels.Length; word++)
        {
            levels[word] = BinaryPrimitives.ReadUInt64LittleEndian(image[(HeaderSize + (word * 8))..]);
        }

        return new(levels, frames, rate);
    }

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    /// <summary>
    ///  Records samples at the end of the tape, all at one level.
    /// </summary>
    /// <param name="frames">The samples.</param>
    /// <param name="high">Whether they are high.</param>
    internal void Append(long frames, bool high)
    {
        if (frames <= 0) { return; }
        for (long frame = Frames; frame < Frames + frames; frame++)
        {
            int word = (int)(frame >> 6);
            if (word == _levels.Count) { _levels.Add(0); }
            if (high) { _levels[word] |= 1UL << (int)(frame & 63); }
        }

        Frames += frames;
        Version++;
        IsDirty = true;
    }
}
