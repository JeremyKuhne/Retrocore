// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files on a recording of a Commodore's tape, a WAV file, which can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A pulse is from one fall of the sound to the next, as the Datasette gives it to the machine, or from one rise to the
///   next in a recording that is upside down. A new file is made as the machine records it, in the format of the
///   recording and about as loud, though never very quiet.
///  </para>
/// </remarks>
internal sealed class CommodoreWaveFiles : CommodoreTapeFiles
{
    private readonly byte[] _wave;
    private readonly int _rate;
    private readonly int _frame;
    private readonly bool _isInverted;
    private readonly short _volume;

    private CommodoreWaveFiles(byte[] wave, WaveFile file, CommodoreTapeContents found, bool isInverted)
        : base(file.FrameBytes(), found)
    {
        _wave = wave;
        _rate = file.SampleRate;
        _frame = file.FrameLength;
        _isInverted = isInverted;
        _volume = Volume(file);
        if (file.Truncation is { } truncation) { Report(truncation); }
    }

    /// <summary>
    ///  Opens a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <returns>The volume, or null when no file of a Commodore's reads from it.</returns>
    /// <exception cref="InvalidDataException">The WAV file is of a kind that is not read.</exception>
    internal static CommodoreWaveFiles? Open(byte[] wave)
    {
        WaveTape tape = new(wave);
        ulong[] levels = tape.Levels();
        int frame = WaveFile.Read(wave).FrameLength;
        CommodoreTapeContents upright = Find(tape, levels, frame, isInverted: false);
        CommodoreTapeContents inverted = Find(tape, levels, frame, isInverted: true);
        bool isInverted = (Good(inverted), inverted.Recordings.Count).CompareTo((Good(upright), upright.Recordings.Count)) > 0;
        CommodoreTapeContents found = isInverted ? inverted : upright;
        return found.Recordings.Count == 0 ? null : new(wave, WaveFile.Read(wave), found, isInverted);

        static int Good(CommodoreTapeContents found) => found.Recordings.Count(recording => recording.File.Problem is null);
    }

    private static CommodoreTapeContents Find(WaveTape tape, ulong[] levels, int frame, bool isInverted)
    {
        List<int> pulses = [];
        List<int> places = [];
        int last = -1;
        bool was = false;
        for (int at = 0; at < tape.Frames; at++)
        {
            bool isHigh = ((levels[at >> 6] >> (at & 63)) & 1) != 0;
            bool isEdge = isHigh != was && isHigh == isInverted;
            was = isHigh;
            if (!isEdge) { continue; }
            if (last >= 0)
            {
                pulses.Add((int)Math.Clamp((at - last) * 1_000_000L / tape.SampleRate, 1, int.MaxValue));
                places.Add(last * frame);
            }

            last = at;
        }

        places.Add(Math.Max(last, 0) * frame);
        return Find([.. pulses], places, tape.Frames * frame);
    }

    // How far the sound goes to each side of its middle.
    private static short Volume(WaveFile file)
    {
        const int Quietest = 4000;
        const int Loudest = 32000;
        int channel = file.LoudestChannel();
        int lowest = 0;
        int highest = 0;
        for (int frame = 0; frame < file.Frames; frame++)
        {
            int sample = file.Sample(frame, channel);
            lowest = Math.Min(lowest, sample);
            highest = Math.Max(highest, sample);
        }

        return (short)Math.Clamp((highest - lowest) / 2, Quietest, Loudest);
    }

    /// <inheritdoc/>
    protected override CommodoreTapeContents Find(byte[] tape)
    {
        WaveTape sound = new(WaveFile.Replace(_wave, tape));
        return Find(sound, sound.Levels(), _frame, _isInverted);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A recording does not say its machine. Only a VIC-20 or a C64 makes such a program, and a PET does not find one.
    ///  </para>
    /// </remarks>
    protected override bool HasFixedPrograms => false;

    /// <inheritdoc/>
    protected override double BytesPerSecond => (double)_rate * _frame;

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape) => WaveFile.Replace(_wave, tape);

    /// <inheritdoc/>
    protected override IOException Unreadable() =>
        new($"The machine could not read the changed recording, which has {_rate:N0} samples a second.");

    /// <inheritdoc/>
    protected override byte[] Encode(List<int> pulses)
    {
        long frames = Frame(pulses.Sum(pulse => (long)pulse));
        const int Tail = 2;
        if ((frames + Tail) * _frame > Array.MaxLength)
        {
            throw new InvalidDataException("The file's sound would be larger than a recording can be here.");
        }

        // A sample low and one high, as the recording has them.
        WaveFile file = WaveFile.Read(_wave);
        byte[] low = new byte[_frame];
        byte[] high = new byte[_frame];
        file.PutFrame(low, _isInverted ? _volume : (short)-_volume);
        file.PutFrame(high, _isInverted ? (short)-_volume : _volume);

        byte[] sound = new byte[(frames + Tail) * _frame];
        long at = 0;
        long time = 0;
        foreach (int pulse in pulses)
        {
            // It falls, and rises halfway. Each edge is on the sample that its time falls in, so lengths do not drift.
            Fill(Frame(time + (pulse / 2)), low);
            time += pulse;
            Fill(Frame(time), high);
        }

        // The fall that ends the last one.
        Fill(frames + Tail, low);
        return sound;

        long Frame(long microseconds) => microseconds * _rate / 1_000_000;

        void Fill(long end, byte[] level)
        {
            for (; at < end; at++) { level.CopyTo(sound.AsSpan((int)(at * _frame))); }
        }
    }
}
