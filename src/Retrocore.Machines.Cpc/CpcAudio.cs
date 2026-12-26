// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  The CPC's sound: the AY-3-8912's three channels, as the stereo socket has them, and the tape; at 48 kHz.
/// </summary>
/// <remarks>
///  <para>
///   Channel A goes to the left through 10K, channel C to the right through 10K, and channel B to both through 22K each
///   (the circuit diagram in the <i>CPC464 Service Manual</i>). The loudspeaker in the case has all three alike.
///  </para>
/// </remarks>
public sealed class CpcAudio
{
    private const int ClockHertz = 1_000_000;

    // The most a side can be is one channel and 10/22 of another.
    private const float SideLevel = 0.6f;
    private const float MiddleLevel = SideLevel * 10 / 22;
    private const float TapeLevel = 0.05f;

    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    internal CpcAudio(int sampleRate = 48000)
    {
        _pcm = new(sampleRate, ClockRate.FromHertz(ClockHertz));
    }

    /// <summary>
    ///  Gets the sound chip, an AY-3-8912, whose port reads the keyboard.
    /// </summary>
    public Ay38910 Chip { get; } = new();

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
    ///  Runs one microsecond, a clock of the sound chip's.
    /// </summary>
    /// <param name="tape">What the tape makes heard.</param>
    internal void Tick(bool tape)
    {
        Chip.Tick();
        if (!_pcm.Listening)
        {
            _pcm.Tick(0, 0);
            return;
        }

        float middle = (Chip.ChannelLevel(1) * MiddleLevel) + (tape ? TapeLevel : 0);
        _pcm.Tick((Chip.ChannelLevel(0) * SideLevel) + middle, (Chip.ChannelLevel(2) * SideLevel) + middle);
    }
}
