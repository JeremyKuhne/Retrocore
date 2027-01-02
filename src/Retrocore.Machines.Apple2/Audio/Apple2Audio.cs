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

    // The clocks held back since the speaker last moved, at its level, and how many can wait until a block is full.
    private int _held;
    private int _heldLimit;
    private bool _heldSpeaker;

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
    public bool MixMockingboard
    {
        get;
        set
        {
            Settle();
            field = value;
        }
    } = true;

    /// <summary>
    ///  Gets or sets the caller-owned synchronous sink. Changing it discards queued PCM
    ///  and filter history without changing the fractional clock.
    /// </summary>
    public IAudioSink? Sink
    {
        get => _pcm.Sink;
        set
        {
            Settle();
            _pcm.Sink = value;
        }
    }

    /// <summary>
    ///  Integrates one CPU clock, reading the Mockingboard's levels only when a sink will hear them and they are
    ///  mixed in. The speaker's clocks alone are held back until it moves or a block is full.
    /// </summary>
    /// <param name="speaker">The current speaker latch.</param>
    /// <param name="mockingboard">The Mockingboard whose AY levels to mix, or null for none.</param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void Tick(bool speaker, Mockingboard? mockingboard)
    {
        if (speaker == _heldSpeaker && _held + 1 < _heldLimit)
        {
            _held++;
            return;
        }

        TickSettled(speaker, mockingboard);
    }

    // A clock that can't only be counted.
    [MethodImpl(MethodImplOptions.NoInlining)]
    private void TickSettled(bool speaker, Mockingboard? mockingboard)
    {
        Settle();
        if (_pcm.Listening && MixMockingboard && mockingboard is not null)
        {
            Tick(speaker, mockingboard.Left, mockingboard.Right);
            return;
        }

        _heldSpeaker = speaker;
        _held = 1;
        _heldLimit = (int)Math.Min(_pcm.TicksUntilFlush, 1 << 20);
        if (_heldLimit <= 1) { Settle(); }
    }

    /// <summary>
    ///  Integrates the clocks held back, before the Mockingboard goes in or comes out, or another change to what sounds.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A sum of clocks at one level is exact: it is half a whole number, far below 2^53.
    ///  </para>
    /// </remarks>
    internal void Settle()
    {
        int held = _held;
        _held = 0;
        _heldLimit = 0;
        if (held == 0) { return; }
        float level = _heldSpeaker ? 0.5f : -0.5f;
        _pcm.Advance(held, level, level);
    }

    /// <summary>
    ///  Integrates one CPU clock. AY inputs are normalized unipolar levels from zero to one.
    /// </summary>
    /// <param name="speaker">The current speaker latch.</param>
    /// <param name="left">Left AY level.</param>
    /// <param name="right">Right AY level.</param>
    public void Tick(bool speaker, float left, float right)
    {
        if (_held != 0) { Settle(); }
        float speakerLevel = speaker ? 0.5f : -0.5f;
        _pcm.Tick(speakerLevel + (left * 0.5f), speakerLevel + (right * 0.5f));
    }

    /// <summary>
    ///  Delivers the partial block without rounding up an incomplete sample or resetting phase.
    /// </summary>
    public void Flush()
    {
        Settle();
        _pcm.Flush();
    }

    /// <summary>
    ///  Discards pending PCM and goes on from the speaker and Mockingboard as they are, without the step from silence
    ///  that is heard as a pop.
    /// </summary>
    /// <param name="speaker">The speaker's level.</param>
    /// <param name="mockingboard">The Mockingboard, or null when it is not there.</param>
    internal void GoOn(bool speaker, Mockingboard? mockingboard)
    {
        Reset();
        float level = speaker ? 0.5f : -0.5f;
        (float left, float right) = MixMockingboard && mockingboard is not null
            ? (mockingboard.Left, mockingboard.Right)
            : (0, 0);

        _pcm.Reset(level + (left * 0.5f), level + (right * 0.5f));
    }

    /// <summary>
    ///  Discards pending PCM and resets sample phase and filters, preserving the sink.
    /// </summary>
    public void Reset()
    {
        _held = 0;
        _heldLimit = 0;
        _pcm.Reset();
    }
}
