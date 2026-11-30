// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Mixes the speaker and the Mockingboard's two AYs into stereo PCM at an exact input clock, by default the IIe's
///  1,020,500 CPU clocks/second.
/// </summary>
/// <remarks>
///  The levels go to a <see cref="PcmIntegrator"/>: each is held for one clock and integrated over exact fractional
///  sample boundaries, and a 20 Hz high-pass removes DC. Each AY side has half the output headroom, as does the
///  speaker. This is a box-filter resampler, not a model of the analog speaker or reconstruction circuit.
///  No audio is buffered while no sink is attached. Members are used on the emulation thread.
/// </remarks>
public sealed class Apple2Audio
{
    /// <summary>
    ///  Nominal IIe CPU clocks per second.
    /// </summary>
    internal const int ClockRate = 1_020_500;

    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates an allocation-free per-cycle mixer clocked at the IIe's 1,020,500 Hz.
    /// </summary>
    /// <param name="sampleRate">PCM frames/second, from 1 through 1,020,500.</param>
    public Apple2Audio(int sampleRate = 48000)
        : this(sampleRate, ClockRate, seconds: 1)
    {
    }

    /// <summary>
    ///  Creates an allocation-free per-tick mixer whose input clock is <paramref name="clocks"/> ticks every
    ///  <paramref name="seconds"/> seconds, which need not be a whole number of hertz.
    /// </summary>
    /// <param name="sampleRate">PCM frames/second, at most one per input tick.</param>
    /// <param name="clocks">Input ticks every <paramref name="seconds"/> seconds.</param>
    /// <param name="seconds">The seconds that <paramref name="clocks"/> ticks take.</param>
    public Apple2Audio(int sampleRate, int clocks, int seconds) => _pcm = new(sampleRate, clocks, seconds);

    /// <summary>
    ///  Gets the PCM frame rate.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets or sets whether the Mockingboard's two AY chips are mixed in. Without them only the speaker sounds,
    ///  and the AYs' output, three channels each worked out every cycle, is never read.
    /// </summary>
    public bool MixMockingboard { get; set; } = true;

    /// <summary>
    ///  Gets or sets the caller-owned synchronous sink. Changing it discards queued PCM
    ///  and filter history without changing the fractional clock.
    /// </summary>
    public IAudioSink? Sink
    {
        get => _pcm.Sink;
        set => _pcm.Sink = value;
    }

    /// <summary>
    ///  Integrates one CPU clock, reading the Mockingboard's levels only when a sink will hear them and they are
    ///  mixed in.
    /// </summary>
    /// <param name="speaker">The current speaker latch.</param>
    /// <param name="mockingboard">The Mockingboard whose AY levels to mix.</param>
    public void Tick(bool speaker, Mockingboard mockingboard)
    {
        if (!_pcm.Listening)
        {
            _pcm.Tick(0, 0);
            return;
        }

        if (!MixMockingboard)
        {
            Tick(speaker, 0, 0);
            return;
        }

        Tick(speaker, mockingboard.Left, mockingboard.Right);
    }

    /// <summary>
    ///  Integrates one CPU clock. AY inputs are normalized unipolar levels from zero to one.
    /// </summary>
    /// <param name="speaker">The current speaker latch.</param>
    /// <param name="left">Left AY level.</param>
    /// <param name="right">Right AY level.</param>
    public void Tick(bool speaker, float left, float right)
    {
        float speakerLevel = speaker ? 0.5f : -0.5f;
        _pcm.Tick(speakerLevel + (left * 0.5f), speakerLevel + (right * 0.5f));
    }

    /// <summary>
    ///  Delivers the partial block without rounding up an incomplete sample or resetting phase.
    /// </summary>
    public void Flush() => _pcm.Flush();

    /// <summary>
    ///  Discards pending PCM and resets sample phase and filters, preserving the sink.
    /// </summary>
    public void Reset() => _pcm.Reset();
}
