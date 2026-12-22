// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The classic Macintosh's sound: the pulse each line makes of a byte of the sound buffer, filtered, at the volume on
///  the VIA's PA0-PA2, as PCM.
/// </summary>
/// <remarks>
///  <para>
///   Two counters load the byte at the start of a line, count the 68000's clocks to 255 and stop there, and the output
///   is high once they have: 97 clocks of the line's 352 for a 0 and all of them for 255. The VIA's PB7 holds the
///   counters clear, so the output low [1]. The output switches the first filter's input between 5.1 V and ground.
///  </para>
///  <para>
///   The first filter is a second-order low-pass at about 4.9 kHz (R18 and R14, 47K; C18, 1 nF; C19, 470 pF). An
///   inverting amplifier follows, whose 200K feedback (R15) with 220 pF (C10) is another low-pass, at 3.6 kHz, and
///   whose input resistor sets the volume: R13, 470K, always, in parallel with R12, 470K, for PA0, R17, 150K, for PA1, and
///   R16, 68K, for PA2 [1]. So volume 0 isn't silent, and 7 is 12 times as loud. The inversion is left out.
///  </para>
///  <para>
///   A line's pulse is taken as its average over the line: the filters leave little of the 22.25 kHz pulses. The
///   filters run once a cycle of the 68000's E clock. The 0.2 µF into the amplifier, a high-pass at 20 Hz at the loudest and
///   lower below, is approximated by <see cref="PcmIntegrator"/>'s 20 Hz one at every volume.
///  </para>
///  <para>
///   Reference: [1] schematic 050-0073-C (Apple), U15E, U15F, U13B and U7B.
///  </para>
/// </remarks>
public sealed class MacAudio
{
    // The clocks of a line the output is high for when its byte is 0: all but the count to 255.
    private const int ClocksHighAtZero = MacVideo.ClocksPerLine - byte.MaxValue;

    // The loudest wave from all low to all high spans this much of the PCM's range of 2.
    private const double Span = 1.0;

    private const double TicksPerSecond = (double)MacintoshMachine.ClocksPerSecond / ClassicMacBus.ClocksPerViaCycle;

    // The first filter's coefficients of s and s squared, and the second's of s: products of the parts' values.
    private const double FirstLinear = 470e-12 * 2 * 47e3;
    private const double FirstSquare = 47e3 * 47e3 * 1e-9 * 470e-12;
    private const double SecondLinear = 200e3 * 220e-12;

    private static readonly double[] s_gains = Gains();

    // The steps the two filters are integrated in, a few hundredths of the filters' times long.
    private const double Step = 1 / TicksPerSecond;

    private readonly PcmIntegrator _pcm;
    private double _slope;
    private double _first;
    private double _second;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz, at most a sample a cycle of the E clock.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not 1 to the E clock's.</exception>
    public MacAudio(int sampleRate = 48000)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(sampleRate);
        _pcm = new(sampleRate, ClockRate.FromHertz((int)TicksPerSecond));
    }

    /// <summary>
    ///  Gets the sample rate in hertz.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets or sets where samples go; null turns sound off.
    /// </summary>
    public IAudioSink? Sink
    {
        get => _pcm.Sink;
        set => _pcm.Sink = value;
    }

    /// <summary>
    ///  Sends buffered samples to the sink.
    /// </summary>
    public void Flush() => _pcm.Flush();

    /// <summary>
    ///  Gets the fraction of a line the output is high for.
    /// </summary>
    /// <param name="value">The sound buffer's byte.</param>
    /// <param name="enabled">Whether PB7 lets the counters run.</param>
    /// <returns>The fraction, 0 to 1.</returns>
    internal static double HighFraction(byte value, bool enabled) =>
        enabled ? (double)(ClocksHighAtZero + value) / MacVideo.ClocksPerLine : 0;

    /// <summary>
    ///  Adds a cycle of the E clock.
    /// </summary>
    /// <param name="value">The byte of the sound buffer the line read.</param>
    /// <param name="enabled">Whether PB7 lets the counters run.</param>
    /// <param name="volume">PA0-PA2.</param>
    internal void Tick(byte value, bool enabled, int volume)
    {
        if (!_pcm.Listening)
        {
            _pcm.Tick(0);
            return;
        }

        double input = HighFraction(value, enabled);
        _slope += Step * (input - _first - (FirstLinear * _slope)) / FirstSquare;
        _first += Step * _slope;
        _second += Step * ((_first * s_gains[volume]) - _second) / SecondLinear;
        _pcm.Tick((float)_second);
    }

    // The amplifier's gain at each volume over that at 7, scaled to the PCM's span.
    private static double[] Gains()
    {
        double[] gains = new double[8];
        for (int volume = 0; volume < gains.Length; volume++)
        {
            gains[volume] = (1 / 470.0)
                + ((volume & 1) != 0 ? 1 / 470.0 : 0)
                + ((volume & 2) != 0 ? 1 / 150.0 : 0)
                + ((volume & 4) != 0 ? 1 / 68.0 : 0);
        }

        double loudest = gains[^1];
        for (int volume = 0; volume < gains.Length; volume++) { gains[volume] *= Span / loudest; }
        return gains;
    }
}
