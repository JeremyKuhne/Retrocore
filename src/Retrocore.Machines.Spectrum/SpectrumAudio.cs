// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum's sound: the loudspeaker on the ULA's one tape and sound pin; mono, at 48 kHz.
/// </summary>
/// <remarks>
///  <para>
///   Bit 4 of the ULA's port drives the loudspeaker, and bit 3, the tape's, moves the same pin by much less, "barely
///   sufficient to drive the loudspeaker" (<i>Servicing Manual for ZX Spectrum</i>, 5.4.3). The manual gives no level
///   for it: a tenth is the model's choice.
///  </para>
/// </remarks>
public sealed class SpectrumAudio
{
    private const float SpeakerLevel = 0.5f;
    private const float TapeLevel = 0.05f;

    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="timing">The machine's timing.</param>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    internal SpectrumAudio(SpectrumTiming timing, int sampleRate = 48000) =>
        _pcm = new(sampleRate, ClockRate.FromHertz(timing.ClockHertz));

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
    /// <param name="output">What was last written to the ULA's port.</param>
    internal void Tick(byte output) =>
        _pcm.Tick(((output & 0x10) != 0 ? SpeakerLevel : 0) + ((output & 0x08) != 0 ? TapeLevel : 0));
}
