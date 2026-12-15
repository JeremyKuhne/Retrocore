// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The ColecoVision's sound: the SN76489A at the Z80's 3.579545 MHz, mono, at 48 kHz.
/// </summary>
/// <remarks>
///  <para>
///   Each sample is the chip's output averaged over the sample's time. The chip starts silent, every attenuation 15,
///   where MAME's starts at full volume; OS7 silences it at once.
///  </para>
/// </remarks>
public sealed class ColecoAudio
{
    private readonly PcmIntegrator _pcm;
    private int _divider;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is above the Z80's clock.</exception>
    public ColecoAudio(int sampleRate = 48000)
    {
        _pcm = new(sampleRate, ClockRate.FromHertz(ColecoTiming.ClockHertz));
    }

    /// <summary>
    ///  Gets the sound chip.
    /// </summary>
    public Sn76489 Chip { get; } = new();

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
    ///  Runs one Z80 clock: the chip steps every 16th, and the clock's output goes to the sample.
    /// </summary>
    internal void Tick()
    {
        if (++_divider == ColecoTiming.CyclesPerSoundStep)
        {
            _divider = 0;
            Chip.Tick();
        }

        _pcm.Tick(_pcm.Listening ? Chip.Output : 0);
    }
}
