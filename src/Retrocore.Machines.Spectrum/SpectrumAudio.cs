// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum's sound: the loudspeaker and tape bits of the ULA's port, and from the 128 on a sound chip;
///  mono, at 48 kHz.
/// </summary>
/// <remarks>
///  <para>
///   Bit 4 of the ULA's port drives the loudspeaker, and bit 3, the tape's, moves the same pin by much less, "barely
///   sufficient to drive the loudspeaker" (<i>Servicing Manual for ZX Spectrum</i>, 5.4.3). The manual gives no level
///   for it: a tenth is the model's choice.
///  </para>
///  <para>
///   A 128 has an AY-3-8912, an AY-3-8910 with one port. The ULA's pin reaches its television sound through 68K and
///   the chip through 39K (<i>Servicing Manual for Spectrum 128</i>, 5.3.4 and table 5.2), taken here as if both
///   swung as far. The ULA gives the chip its clock (5.6); half the Z80's is what makes the notes of BASIC's PLAY
///   right. The +2A and +3 have a pin for each of the tape and the loudspeaker, but are taken to mix all three as a
///   128 does.
///  </para>
/// </remarks>
public sealed class SpectrumAudio
{
    private const float SpeakerLevel = 0.5f;
    private const float TapeLevel = 0.05f;

    // The 128's, which add up to less than 1.
    private const float ChipLevel = 0.6f;
    private const float PinLevel = ChipLevel * 39 / 68 / SpeakerLevel;

    private readonly PcmIntegrator _pcm;
    private bool _half;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="timing">The machine's timing.</param>
    /// <param name="hasChip">Whether the machine has the sound chip.</param>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    internal SpectrumAudio(SpectrumTiming timing, bool hasChip, int sampleRate = 48000)
    {
        _pcm = new(sampleRate, ClockRate.FromHertz(timing.ClockHertz));
        Chip = hasChip ? new() : null;
    }

    /// <summary>
    ///  Gets a 128's sound chip, or null.
    /// </summary>
    public Ay38910? Chip { get; }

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
    internal void Tick(byte output)
    {
        float pin = ((output & 0x10) != 0 ? SpeakerLevel : 0) + ((output & 0x08) != 0 ? TapeLevel : 0);
        if (Chip is null)
        {
            _pcm.Tick(pin);
            return;
        }

        _half = !_half;
        if (_half) { Chip.Tick(); }
        _pcm.Tick(_pcm.Listening ? (pin * PinLevel) + (Chip.Output * ChipLevel) : 0);
    }
}
