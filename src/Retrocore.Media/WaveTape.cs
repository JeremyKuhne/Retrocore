// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A tape that is a recording of its sound, a WAV file, played as it is: the machine's cassette input hears the
///  samples, as it would a recorder's audio.
/// </summary>
/// <remarks>
///  <para>
///   The tape only plays, so it never changes: it is the file it was read from, which is its snapshot
///   (<see cref="SnapshotKind"/>) and which <see cref="WaveTapeCodec"/> writes back. A machine that reads a recording
///   turns the samples into the levels its input sees (<see cref="Read"/>, <see cref="Channel"/>).
///  </para>
/// </remarks>
public sealed class WaveTape : IMedium
{
    /// <summary>
    ///  The <see cref="MediumSnapshot.Kind"/> of a tape's snapshot, whose image is the WAV file.
    /// </summary>
    public const string SnapshotKind = "wav";

    private readonly byte[] _image;
    private bool _writeProtected = true;

    /// <summary>
    ///  Reads a recording.
    /// </summary>
    /// <param name="wave">The WAV file's bytes, copied.</param>
    /// <exception cref="InvalidDataException">
    ///  The file is not a WAV file, or its samples are not PCM of 8, 16, 24 or 32 bits or 32-bit float.
    /// </exception>
    public WaveTape(ReadOnlySpan<byte> wave)
    {
        WaveFile file = WaveFile.Read(wave);
        SampleRate = file.SampleRate;
        Frames = file.Frames;
        Channel = file.LoudestChannel();
        Truncation = file.Truncation;
        _image = wave.ToArray();
    }

    /// <summary>
    ///  Gets the samples a second.
    /// </summary>
    public int SampleRate { get; }

    /// <summary>
    ///  Gets the samples of the channel that plays.
    /// </summary>
    public int Frames { get; }

    /// <summary>
    ///  Gets the channel that plays: the one that carries the most signal, so a stereo recording with the tape on one
    ///  side plays that side.
    /// </summary>
    public int Channel { get; }

    /// <summary>
    ///  Gets why the file is cut short, or null; the tape plays the samples that are there.
    /// </summary>
    public string? Truncation { get; }

    /// <summary>
    ///  Gets the length of the recording in seconds.
    /// </summary>
    public double Seconds => (double)Frames / SampleRate;

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape only plays, so it starts locked; the machine never writes it, whatever the lock says, and the lock
    ///   lasts only as long as the session.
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
    public bool IsDirty { get; private set; }

    /// <summary>
    ///  Gets the levels a cassette input's comparator gives the recording, a bit a sample, set where it is high.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The input's coupling capacitor is a high-pass filter, here at about 40 Hz, which passes a tape's tones (the
    ///   Color Computer's are 1200 and 2400 Hz) and takes away a DC offset or a slow wander. The comparator switches
    ///   where what passes crosses zero, with hysteresis of an eighth of the signal's recent peak, which follows a
    ///   recording's volume as it changes, and never less than about 1% of full scale, so noise in a silence does not
    ///   chatter. A recording plays from its loudest channel
    ///   (<see cref="Channel"/>).
    ///  </para>
    /// </remarks>
    /// <returns>The levels: bit <c>n % 64</c> of word <c>n / 64</c> for sample <c>n</c>.</returns>
    public ulong[] Levels()
    {
        WaveFile file = Read();
        int channel = Channel;
        int frames = file.Frames;
        ulong[] levels = new ulong[(frames + 63) / 64];
        if (frames == 0) { return levels; }

        const double CutoffHertz = 40;
        const double MinimumHysteresis = 300;
        double rate = file.SampleRate;
        double keep = Math.Exp(-2 * Math.PI * CutoffHertz / rate);

        // The peak decays to a third in about 10 ms, so it follows the volume but holds across a cycle of a tape's
        // tone.
        double decay = Math.Exp(-1 / (0.01 * rate));
        double last = file.Sample(0, channel);
        double passed = 0;
        double peak = 0;
        bool high = false;
        for (int frame = 0; frame < frames; frame++)
        {
            double sample = file.Sample(frame, channel);
            passed = keep * (passed + sample - last);
            last = sample;
            double size = Math.Abs(passed);
            peak = size > peak ? size : peak * decay;
            double hysteresis = Math.Max(MinimumHysteresis, peak / 8);
            if (high ? passed < -hysteresis : passed > hysteresis) { high = !high; }
            if (high) { levels[frame >> 6] |= 1UL << (frame & 63); }
        }

        return levels;
    }

    /// <summary>
    ///  Reads the file's samples, which <see cref="WaveFile.Sample"/> gives from <see cref="Channel"/>.
    /// </summary>
    /// <returns>The file.</returns>
    public WaveFile Read() => WaveFile.Read(_image);

    /// <inheritdoc/>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, IsWriteProtected, _image);

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;
}
