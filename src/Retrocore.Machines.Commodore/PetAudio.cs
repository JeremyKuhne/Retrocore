// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore;

/// <summary>
///  The PET's sound: the VIA's CB2, which programs drive from its shift register for tones, as 48 kHz stereo.
/// </summary>
/// <remarks>
///  <para>
///   The 2001 has no speaker; owners wired one to CB2 on the user port (pin M), as PET music programs expect, and
///   the later PETs have one there. Each sample is the level averaged over its time, then a 20 Hz high-pass filter
///   removes the DC a speaker would.
///  </para>
/// </remarks>
public sealed class PetAudio
{
    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz, at most a sample a CPU cycle.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not 1 to the CPU's 1 MHz.</exception>
    public PetAudio(int sampleRate = 48000)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(sampleRate);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(sampleRate, PetTiming.CpuHertz);
        _pcm = new(sampleRate, ClockRate.FromHertz(PetTiming.CpuHertz));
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
    /// <param name="high">Whether CB2 is high.</param>
    internal void Tick(bool high)
    {
        float level = high ? 0.5f : -0.5f;
        _pcm.Tick(level, level);
    }
}
