// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa's speaker: the keyboard VIA's CB2, which the boot ROM and the system drive from the VIA's shift register
///  for tones, at the volume on the VIA's PB1-PB3, as 48 kHz samples.
/// </summary>
/// <remarks>
///  <para>
///   The Lisa Hardware Reference Manual (section 6.7.1) has PB1-PB3 drive a D-to-A ladder whose voltage sets the
///   speaker's level, and the VIA's tone the frequency. Here the level is in proportion to the 3-bit value, 0 silent
///   and 7 the loudest. Each sample is the level averaged over its time, sampled once a VIA cycle, then a 20 Hz
///   high-pass filter removes the DC a speaker would.
///  </para>
/// </remarks>
public sealed class LisaAudio
{
    /// <summary>
    ///  The volume value on PB1-PB3 that gives the loudest sound.
    /// </summary>
    public const int LoudestVolume = 7;

    // The level of the loudest square wave's high half.
    private const float Loudest = 0.5f;

    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz, at most a sample a VIA cycle.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not 1 to the VIA's clock.</exception>
    public LisaAudio(int sampleRate = 48000)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(sampleRate);
        _pcm = new(sampleRate, ClockRate.FromHertz((int)(LisaMachine.ClocksPerSecond / LisaBus.ClocksPerViaCycle)));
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
    ///  Adds one VIA cycle of the speaker.
    /// </summary>
    /// <param name="high">Whether CB2 is high.</param>
    /// <param name="volume">The volume on PB1-PB3, 0-7.</param>
    internal void Tick(bool high, int volume)
    {
        float level = Loudest * volume / LoudestVolume;
        _pcm.Tick(high ? level : -level);
    }
}
