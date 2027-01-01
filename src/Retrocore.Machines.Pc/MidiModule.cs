// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Roland;

namespace Retrocore.Machines.Pc;

/// <summary>
///  A Roland sound module that plays what a MIDI card sends: an MT-32 at the end of MIDI OUT's cable, or the CM-32L that
///  an LAPC-I has on its board. Its sound joins the computer's.
/// </summary>
/// <remarks>
///  <para>
///   The module has a clock of its own, so it runs only when its sound is wanted or a byte arrives, up to the computer's
///   time. Nobody hears it while no sink is attached, so it doesn't make up for a long silence then.
///  </para>
///  <para>
///   The module makes two samples for three of the computer's. The filter between them passes what the module's range
///   has, up to about 14 kHz.
///  </para>
/// </remarks>
public sealed class MidiModule : IAudioSink
{
    /// <summary>
    ///  The sample rate that the computer's sound must have.
    /// </summary>
    public const int OutputRate = RolandModule.SampleRate / Down * Up;

    private const int Up = 3;
    private const int Down = 2;

    // The module's samples that one of the computer's is made from, a power of two.
    private const int Taps = 32;

    // The most that waits to be heard, a power of two: half a second.
    private const int QueueLength = 1 << 14;

    // The longest that the module runs at once for a byte, in its samples: what is older is silence, or nobody heard it.
    private const int LongestRun = 4 * RolandModule.SampleRate;

    private static readonly float[] s_filter = CreateFilter();

    private readonly IMachineClock _clock;
    private readonly float[] _left = new float[QueueLength];
    private readonly float[] _right = new float[QueueLength];
    private float[] _mix = [];
    private IAudioSink? _sink;

    // The module's samples since the computer was made, and those already heard.
    private long _made;
    private long _heard;
    private int _phase;

    /// <summary>
    ///  Connects a module to a computer.
    /// </summary>
    /// <param name="module">The module.</param>
    /// <param name="clock">The computer's clock.</param>
    /// <param name="isOnCard">Whether it is a part of the MIDI card, which the computer's reset then reaches.</param>
    public MidiModule(RolandModule module, IMachineClock clock, bool isOnCard)
    {
        Module = module;
        _clock = clock;
        IsOnCard = isOnCard;
        _heard = _made = Now;
    }

    /// <summary>
    ///  Gets the module.
    /// </summary>
    public RolandModule Module { get; }

    /// <summary>
    ///  Gets whether the module is a part of the MIDI card, as on an LAPC-I.
    /// </summary>
    public bool IsOnCard { get; }

    // The computer's time in the module's samples. A Tandy's clock has a rate that isn't a whole number.
    private long Now
    {
        get
        {
            ClockRate rate = _clock.TicksPerSecond;
            return (long)((UInt128)_clock.Ticks * RolandModule.SampleRate * rate.Denominator / rate.Numerator);
        }
    }

    /// <summary>
    ///  Puts the module's sound into what a sink gets.
    /// </summary>
    /// <param name="sink">The sink, or null for none.</param>
    /// <returns>The sink for the computer's sound, or null for none.</returns>
    public IAudioSink? Join(IAudioSink? sink)
    {
        CatchUp();
        _sink = sink;
        _heard = _made;
        _phase = 0;
        return sink is null ? null : this;
    }

    /// <summary>
    ///  Takes a byte from MIDI OUT.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void Receive(byte value)
    {
        CatchUp();
        Module.Receive(value);
    }

    /// <summary>
    ///  Resets a module that is a part of the card.
    /// </summary>
    public void Reset()
    {
        if (!IsOnCard) { return; }
        CatchUp();
        Module.Reset();
    }

    /// <inheritdoc/>
    void IAudioSink.WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
        if (_sink is not { } sink) { return; }
        CatchUp();
        if (_mix.Length < interleavedStereo.Length) { _mix = new float[interleavedStereo.Length]; }
        Span<float> mix = _mix.AsSpan(0, interleavedStereo.Length);
        for (int index = 0; index + 1 < mix.Length; index += 2)
        {
            // The computer may send its last samples before its clock is at their end.
            while (_heard > _made) { MakeSample(); }

            ReadOnlySpan<float> filter = s_filter.AsSpan(_phase * Taps, Taps);
            float left = 0;
            float right = 0;
            for (int tap = 0; tap < Taps; tap++)
            {
                int place = (int)(_heard - tap) & (QueueLength - 1);
                left += filter[tap] * _left[place];
                right += filter[tap] * _right[place];
            }

            mix[index] = Math.Clamp(interleavedStereo[index] + left, -1, 1);
            mix[index + 1] = Math.Clamp(interleavedStereo[index + 1] + right, -1, 1);
            _phase += Down;
            if (_phase >= Up)
            {
                _phase -= Up;
                _heard++;
            }
        }

        sink.WriteSamples(mix);
    }

    private void CatchUp()
    {
        long now = Now;

        // Only a restored state takes the computer's time back.
        if (now < _made - RolandModule.SampleRate) { _heard = _made = now; }
        else if (now - _made > LongestRun) { _heard = _made = now - LongestRun; }

        while (_made < now) { MakeSample(); }
    }

    private void MakeSample()
    {
        Module.Sample();
        _made++;
        int place = (int)_made & (QueueLength - 1);
        _left[place] = Module.Left;
        _right[place] = Module.Right;
        if (_made - _heard >= QueueLength - Taps) { _heard = _made; }
    }

    // A low-pass filter of a windowed sinc at the module's half rate, in one set of taps for each of the three places
    // that a sample of the computer's has between two of the module's.
    private static float[] CreateFilter()
    {
        const double Cutoff = 0.9;
        float[] filter = new float[Up * Taps];
        for (int phase = 0; phase < Up; phase++)
        {
            double sum = 0;
            double[] taps = new double[Taps];
            for (int tap = 0; tap < Taps; tap++)
            {
                double distance = tap - (Taps / 2) + ((double)phase / Up);
                double angle = Math.Tau * distance / Taps;
                double window = 0.42 + (0.5 * Math.Cos(angle)) + (0.08 * Math.Cos(2 * angle));
                double wave = distance == 0 ? 1 : Math.Sin(Math.PI * Cutoff * distance) / (Math.PI * Cutoff * distance);
                taps[tap] = window * wave;
                sum += taps[tap];
            }

            for (int tap = 0; tap < Taps; tap++) { filter[(phase * Taps) + tap] = (float)(taps[tap] / sum); }
        }

        return filter;
    }
}
