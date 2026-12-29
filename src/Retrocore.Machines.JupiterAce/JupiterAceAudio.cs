// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  The Jupiter Ace's loudspeaker, whose diaphragm a write of the port pushes out and a read lets back in; mono, at 48
///  kHz.
/// </summary>
/// <remarks>
///  <para>
///   Two gates remember which came last and drive the loudspeaker through a transistor (B. Wenzel's circuit diagram,
///   Z24 and Q3). What goes to the tape moves it hardly at all, through 47 pF, and is left out.
///  </para>
/// </remarks>
public sealed class JupiterAceAudio
{
    private const float SpeakerLevel = 0.5f;

    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    internal JupiterAceAudio(int sampleRate = 48000) =>
        _pcm = new(sampleRate, ClockRate.FromHertz(JupiterAceMachine.ClockHertz));

    /// <summary>
    ///  Gets whether the diaphragm is pushed out.
    /// </summary>
    public bool Speaker { get; internal set; }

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
    ///  Runs one T-state.
    /// </summary>
    internal void Tick() => _pcm.Tick(Speaker ? SpeakerLevel : 0);
}
