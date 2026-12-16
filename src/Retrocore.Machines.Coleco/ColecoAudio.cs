// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The ColecoVision's sound: the SN76489A at the Z80's 3.579545 MHz, with a Super Game Module's AY-3-8910 at half
///  that, mono, at 48 kHz.
/// </summary>
/// <remarks>
///  <para>
///   Each sample is the chips' output averaged over the sample's time. The SN76489A starts silent, every attenuation
///   15, where MAME's starts at full volume; OS7 silences it at once. With the AY-3-8910, each of the seven channels
///   (the SN76489A's four and the AY-3-8910's three) weighs the same in the mix.
///  </para>
/// </remarks>
public sealed class ColecoAudio
{
    private readonly PcmIntegrator _pcm;
    private int _divider;
    private bool _expansionTick;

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
    ///  Gets or sets the expansion port's sound chip, a Super Game Module's, or null for none.
    /// </summary>
    public Ay38910? Expansion { get; set; }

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
    ///  Runs one Z80 clock: the SN76489A steps every 16th, the AY-3-8910 takes every second as its input clock, and
    ///  the clock's output goes to the sample.
    /// </summary>
    internal void Tick()
    {
        if (++_divider == ColecoTiming.CyclesPerSoundStep)
        {
            _divider = 0;
            Chip.Tick();
        }

        if (Expansion is not { } expansion)
        {
            _pcm.Tick(_pcm.Listening ? Chip.Output : 0);
            return;
        }

        _expansionTick = !_expansionTick;
        if (_expansionTick) { expansion.Tick(); }
        _pcm.Tick(_pcm.Listening ? ((Chip.Output * 4) + (expansion.Output * 3)) / 7 : 0);
    }
}
