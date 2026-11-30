// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  The Model 100's sound: its piezo buzzer, as 48 kHz stereo.
/// </summary>
/// <remarks>
///  <para>
///   Each sample is the buzzer's level averaged over its time, then a 20 Hz high-pass filter removes the DC the
///   buzzer would not make.
///  </para>
/// </remarks>
public sealed class Trs80Model100Audio
{
    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz, at most a sample a CPU cycle.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not positive, or is past the CPU's clock.</exception>
    public Trs80Model100Audio(int sampleRate = 48000)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(sampleRate);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(sampleRate, Trs80Model100Timing.ClockHertz);
        _pcm = new(sampleRate, ClockRate.FromHertz(Trs80Model100Timing.ClockHertz));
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
    ///  Adds one CPU cycle at a level.
    /// </summary>
    /// <param name="high">Whether the buzzer's input is high.</param>
    internal void Tick(bool high)
    {
        float level = high ? 0.5f : -0.5f;
        _pcm.Tick(level, level);
    }
}
