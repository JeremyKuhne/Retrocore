// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Trs80;

/// <summary>
///  A cassette recording as the Model 100 sees it: the level the tape starts at, and the time between each change of
///  level after it, in the 80C85's cycles while the motor runs.
/// </summary>
/// <remarks>
///  <para>
///   The ROM writes a tape through SOD, a cycle of 2400 Hz for a 1 bit and of 1200 Hz for a 0, and reads it through
///   SID by timing the level's changes, so a recording is the length of each half cycle. Recordings come from and go
///   to WAV files.
///  </para>
///  <para>
///   A tape is a medium: what the ROM records onto it is a change, saved like a disk's. Its snapshot holds the level
///   and the half cycles themselves, as a WAV file moves each change of level to its sample.
///  </para>
/// </remarks>
public sealed class Trs80Model100Tape : IMedium
{
    /// <summary>
    ///  The <see cref="MediumSnapshot.Kind"/> of a tape's snapshot: its starting level, then its half cycles.
    /// </summary>
    public const string SnapshotKind = "model100-half-cycles";

    /// <summary>
    ///  The 80C85's cycles a second, which a half cycle's length is counted in.
    /// </summary>
    public const int ClockHertz = 2_457_600;

    private readonly List<int> _halves;
    private bool _writeProtected;

    /// <summary>
    ///  Creates an empty tape, to record onto.
    /// </summary>
    public Trs80Model100Tape() => _halves = [];

    /// <summary>
    ///  Creates a tape from its half cycles.
    /// </summary>
    /// <param name="startsHigh">Whether the level before the first change is high.</param>
    /// <param name="halfCycles">The length of each half cycle, in the 80C85's cycles.</param>
    /// <exception cref="ArgumentException">A half cycle is not a positive length.</exception>
    public Trs80Model100Tape(bool startsHigh, IEnumerable<int> halfCycles)
    {
        ArgumentNullException.ThrowIfNull(halfCycles);
        StartsHigh = startsHigh;
        _halves = [.. halfCycles];
        if (_halves.Exists(length => length <= 0))
        {
            throw new ArgumentException("Every half cycle has a positive length.", nameof(halfCycles));
        }
    }

    /// <summary>
    ///  Gets whether the level before the first change is high.
    /// </summary>
    public bool StartsHigh { get; private set; }

    /// <summary>
    ///  Gets the length of each half cycle, in the 80C85's cycles.
    /// </summary>
    public IReadOnlyList<int> HalfCycles => _halves;

    /// <summary>
    ///  Gets the recording's length in the 80C85's cycles.
    /// </summary>
    public long Cycles
    {
        get
        {
            long total = 0;
            foreach (int half in _halves) { total += half; }
            return total;
        }
    }

    /// <summary>
    ///  Sets the level a recording starts at, before its first change.
    /// </summary>
    /// <param name="high">The level.</param>
    public void Start(bool high)
    {
        if (_halves.Count != 0 || StartsHigh == high) { return; }
        StartsHigh = high;
        Version++;
    }

    /// <summary>
    ///  Adds a half cycle to a recording.
    /// </summary>
    /// <param name="cycles">Its length.</param>
    public void Add(long cycles)
    {
        _halves.Add((int)Math.Clamp(cycles, 1, int.MaxValue));
        Version++;
        IsDirty = true;
    }

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A WAV file keeps no record tab, so the lock lasts only as long as the session.
    ///  </para>
    /// </remarks>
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

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The image is a byte, 1 when the tape starts high, then each half cycle's length in cycles, four bytes, low
    ///   first.
    ///  </para>
    /// </remarks>
    public MediumSnapshot Snapshot()
    {
        byte[] image = new byte[1 + (_halves.Count * 4)];
        image[0] = StartsHigh ? (byte)1 : (byte)0;
        for (int i = 0; i < _halves.Count; i++)
        {
            BinaryPrimitives.WriteInt32LittleEndian(image.AsSpan(1 + (i * 4)), _halves[i]);
        }

        return new(SnapshotKind, Version, _writeProtected, image);
    }

    /// <summary>
    ///  Reads a tape back from its snapshot's image.
    /// </summary>
    /// <param name="image">The image of a <see cref="SnapshotKind"/> snapshot.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not the level and a whole number of half cycles, or has one that is not positive.
    /// </exception>
    public static Trs80Model100Tape FromSnapshot(ReadOnlySpan<byte> image)
    {
        if (image.Length % 4 != 1 || image[0] > 1)
        {
            throw new InvalidDataException("A tape's snapshot is its starting level and four bytes a half cycle.");
        }

        int[] halves = new int[image.Length / 4];
        for (int i = 0; i < halves.Length; i++)
        {
            halves[i] = BinaryPrimitives.ReadInt32LittleEndian(image[(1 + (i * 4))..]);
            if (halves[i] <= 0) { throw new InvalidDataException("A half cycle in the snapshot is not positive."); }
        }

        return new(image[0] == 1, halves);
    }

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    /// <summary>
    ///  Reads a recording from a WAV file: PCM of 8, 16, 24 or 32 bits or 32-bit float, plain or
    ///  WAVE_FORMAT_EXTENSIBLE (<see cref="WaveFile"/>), the first channel of any number.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The level changes where the signal crosses its middle, with some hysteresis against noise, as the Model
    ///   100's input comparator does; a file that starts silent starts low.
    ///  </para>
    /// </remarks>
    /// <param name="wave">The file's bytes.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">The file is not a PCM or float WAV file.</exception>
    public static Trs80Model100Tape FromWave(ReadOnlySpan<byte> wave)
    {
        WaveFile file = WaveFile.Read(wave);
        int count = file.Frames;
        if (count == 0) { return new(); }

        const int Hysteresis = 1024;
        List<int> halves = [];
        bool high = file.Sample(0) > Hysteresis;
        bool startsHigh = high;
        long last = 0;
        for (int index = 1; index < count; index++)
        {
            int value = file.Sample(index);
            if (high ? value > -Hysteresis : value < Hysteresis) { continue; }
            high = !high;
            long cycle = (long)index * ClockHertz / file.SampleRate;
            long length = Math.Max(1, cycle - last);

            // A quiet of more than 14 minutes is more cycles than one half cycle holds, so it is several, an odd number, which leave the level as one does.
            for (; length > int.MaxValue; length -= 1L << 31)
            {
                halves.Add(1 << 30);
                halves.Add(1 << 30);
            }

            halves.Add((int)Math.Max(1, length));
            last = cycle;
        }

        return new(startsHigh, halves);
    }

    /// <summary>
    ///  Writes the recording as a 16-bit mono WAV file of a square wave.
    /// </summary>
    /// <param name="rate">The sample rate.</param>
    /// <returns>The file's bytes.</returns>
    public byte[] ToWave(int rate = 44100)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(rate);
        const short Amplitude = 16000;
        long samples = (Cycles * rate / ClockHertz) + 1;
        byte[] wave = WaveFile.Create(samples, rate);

        // Each change lands on the sample its cycle falls in, so lengths do not drift.
        long sample = 0;
        long cycle = 0;
        bool high = StartsHigh;
        foreach (int half in _halves)
        {
            cycle += half;
            long end = cycle * rate / ClockHertz;
            for (; sample < end; sample++)
            {
                WaveFile.Put(wave, sample, high ? Amplitude : (short)-Amplitude);
            }

            high = !high;
        }

        for (; sample < samples; sample++)
        {
            WaveFile.Put(wave, sample, high ? Amplitude : (short)-Amplitude);
        }

        return wave;
    }
}
