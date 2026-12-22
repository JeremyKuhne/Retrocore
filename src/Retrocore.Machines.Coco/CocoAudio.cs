// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  The Color Computer's sound: the analog multiplexer's source while PIA 1's CB2 enables it, plus the single-bit
///  output on PIA 1's PB1, as 48 kHz stereo samples.
/// </summary>
/// <remarks>
///  <para>
///   PIA 0's CA2 and CB2 select the source: 0 the 6-bit DAC, 1 the cassette, 2 the cartridge port, 3 nothing. Each
///   sample is the level averaged over its time, then a 20 Hz high-pass filter removes the DC a speaker would.
///  </para>
/// </remarks>
public sealed class CocoAudio
{
    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="timeRate">The rate the machine's time units pass at.</param>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    public CocoAudio(ClockRate timeRate, int sampleRate = 48000)
    {
        _pcm = new(sampleRate, timeRate);
    }

    /// <summary>
    ///  Gets the sample rate in hertz.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets whether a sink hears the sound, so the bus need only work out the level then.
    /// </summary>
    internal bool Listening => _pcm.Listening;

    /// <summary>
    ///  Gets or sets where samples go; null turns sound off.
    /// </summary>
    public IAudioSink? Sink
    {
        get => _pcm.Sink;
        set => _pcm.Sink = value;
    }

    /// <summary>
    ///  Adds a span of time at a level, heard only while a sink is attached; the bus passes 0 otherwise.
    /// </summary>
    /// <param name="units">Time units.</param>
    /// <param name="level">The level, -1 to 1.</param>
    internal void Tick(int units, float level)
    {
        _pcm.Advance(units, level);
    }

    /// <summary>
    ///  Sends buffered samples to the sink.
    /// </summary>
    public void Flush() => _pcm.Flush();
}
