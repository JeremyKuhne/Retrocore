// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using System.Buffers.Binary;

namespace Retrocore.Machines.Apple1;

/// <summary>
///  A cassette recording as the Apple Cassette Interface sees it: the time between each change of the tape's
///  level, in the board's clocks: the 6502's cycles, and those the RAM's refresh takes from it.
/// </summary>
/// <remarks>
///  <para>
///   The interface turns the tape's signal into a square wave and times its half cycles, so a recording is just
///   their lengths. Recordings come from and go to WAV files; <see cref="FromData"/> makes one that the ACI's
///   R command reads.
///  </para>
///  <para>
///   A tape is a medium: what the W command records onto it is a change, saved like a disk's. Its snapshot holds the
///   half cycles themselves, as no image format keeps them exactly; a WAV file moves each change of level to its sample.
///  </para>
/// </remarks>
public sealed class Apple1Tape : IMedium
{
    /// <summary>
    ///  The <see cref="MediumSnapshot.Kind"/> of a tape's snapshot, whose image is each half cycle's length in clocks,
    ///  four bytes, low first.
    /// </summary>
    public const string SnapshotKind = "apple1-half-cycles";

    private bool _writeProtected;

    // The half cycles the ACI's W command writes, in clocks: the leader's (about 810 Hz), the short one that ends it, and
    // the halves of a 1 bit (about 1015 Hz) and a 0 bit (about 2013 Hz). The command's loops take 592, 180, 473 and 238 of
    // the 6502's cycles, which gets 61 of each 65 clocks; the RAM's refresh has the others.
    private const int LeaderHalf = 631;
    private const int SyncHalf = 192;
    private const int OneHalf = 504;
    private const int ZeroHalf = 254;

    // Seconds of leader before the data: the R command lets about three and a half pass (22 times 256 of its
    // half cycles) before it looks for the end.
    private const int LeaderSeconds = 4;

    private readonly List<int> _halves;

    /// <summary>
    ///  Creates an empty tape, to record onto.
    /// </summary>
    public Apple1Tape() => _halves = [];

    /// <summary>
    ///  Creates a tape from its half cycles.
    /// </summary>
    /// <param name="halfCycles">The length of each half cycle, in clocks.</param>
    public Apple1Tape(IEnumerable<int> halfCycles)
    {
        ArgumentNullException.ThrowIfNull(halfCycles);
        _halves = [.. halfCycles];
        if (_halves.Exists(length => length <= 0))
        {
            throw new ArgumentException("Every half cycle has a positive length.", nameof(halfCycles));
        }
    }

    /// <summary>
    ///  Gets the length of each half cycle, in clocks.
    /// </summary>
    public IReadOnlyList<int> HalfCycles => _halves;

    /// <summary>
    ///  Gets the recording's length in clocks.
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
    ///  Adds a half cycle to the end, as recording does.
    /// </summary>
    /// <param name="cycles">Its length.</param>
    internal void Add(int cycles)
    {
        _halves.Add(Math.Max(1, cycles));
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
    public MediumSnapshot Snapshot()
    {
        byte[] image = new byte[_halves.Count * 4];
        for (int i = 0; i < _halves.Count; i++)
        {
            BinaryPrimitives.WriteInt32LittleEndian(image.AsSpan(i * 4), _halves[i]);
        }

        return new(SnapshotKind, Version, _writeProtected, image);
    }

    /// <summary>
    ///  Reads a tape back from its snapshot's image.
    /// </summary>
    /// <param name="image">The image of a <see cref="SnapshotKind"/> snapshot.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not a whole number of half cycles, or has one that is not positive.
    /// </exception>
    public static Apple1Tape FromSnapshot(ReadOnlySpan<byte> image)
    {
        if (image.Length % 4 != 0) { throw new InvalidDataException("A tape's snapshot is four bytes a half cycle."); }
        int[] halves = new int[image.Length / 4];
        for (int i = 0; i < halves.Length; i++)
        {
            halves[i] = BinaryPrimitives.ReadInt32LittleEndian(image[(i * 4)..]);
            if (halves[i] <= 0) { throw new InvalidDataException("A half cycle in the snapshot is not positive."); }
        }

        return new(halves);
    }

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    /// <summary>
    ///  Makes the recording the ACI's W command would of some bytes: a leader, the short half cycle that ends it,
    ///  then each byte's bits, most significant first.
    /// </summary>
    /// <param name="data">The bytes.</param>
    /// <returns>The tape.</returns>
    public static Apple1Tape FromData(ReadOnlySpan<byte> data)
    {
        List<int> halves = [];
        int leader = LeaderSeconds * Apple1Timing.ClockHertz / LeaderHalf;
        for (int index = 0; index < leader; index++) { halves.Add(LeaderHalf); }
        halves.Add(SyncHalf);
        halves.Add(ZeroHalf);
        foreach (byte value in data)
        {
            for (int bit = 7; bit >= 0; bit--)
            {
                int half = ((value >> bit) & 1) != 0 ? OneHalf : ZeroHalf;
                halves.Add(half);
                halves.Add(half);
            }
        }

        // A last change so the final bit's cycle ends.
        halves.Add(OneHalf);
        return new(halves);
    }

    /// <summary>
    ///  Reads a recording from a WAV file: PCM of 8, 16, 24 or 32 bits or 32-bit float (<see cref="WaveFile"/>), the
    ///  first channel of any number.
    /// </summary>
    /// <param name="wave">The file's bytes.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">The file is not a PCM or float WAV file.</exception>
    public static Apple1Tape FromWave(ReadOnlySpan<byte> wave)
    {
        WaveFile file = WaveFile.Read(wave);
        int count = file.Frames;

        // A recording with no samples is an empty tape.
        if (count == 0) { return new(); }

        // The level changes where the signal crosses its middle, with some hysteresis against noise.
        const int Hysteresis = 1024;
        List<int> halves = [];
        bool high = file.Sample(0) >= 0;
        long last = 0;
        for (int index = 1; index < count; index++)
        {
            int value = file.Sample(index);
            if (high ? value > -Hysteresis : value < Hysteresis) { continue; }
            high = !high;
            long cycle = (long)index * Apple1Timing.ClockHertz / file.SampleRate;
            halves.Add((int)Math.Max(1, cycle - last));
            last = cycle;
        }

        return new(halves);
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
        long samples = (Cycles * rate / Apple1Timing.ClockHertz) + 1;
        byte[] wave = WaveFile.Create(samples, rate);

        // Each change lands on the sample its cycle falls in, so lengths do not drift.
        long sample = 0;
        long cycle = 0;
        bool high = true;
        foreach (int half in _halves)
        {
            cycle += half;
            long end = cycle * rate / Apple1Timing.ClockHertz;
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
