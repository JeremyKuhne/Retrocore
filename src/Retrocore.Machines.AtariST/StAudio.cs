// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST's sound output: the YM2149's three channels, mixed to one, as PCM.
/// </summary>
/// <remarks>
///  <para>
///   The YM2149 is clocked at 2 MHz, a quarter of the 68000's clock (schematic C070112, Atari, 1985). The board joins
///   its three outputs to the monitor's one speaker line; the levels of the mix are the chip's ideal ones here.
///  </para>
/// </remarks>
public sealed class StAudio
{
    /// <summary>
    ///  The 68000's clocks in one of the sound chip's.
    /// </summary>
    internal const int ClocksPerTick = 4;

    private readonly Ay38910 _chip;
    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output of a sound chip.
    /// </summary>
    /// <param name="chip">The sound chip.</param>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    internal StAudio(Ay38910 chip, int sampleRate = 48000)
    {
        _chip = chip;
        _pcm = new(sampleRate, ClockRate.FromHertz((int)StMachine.ClocksPerSecond / ClocksPerTick));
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
    ///  Runs the sound chip.
    /// </summary>
    /// <param name="ticks">Its clocks.</param>
    internal void Advance(long ticks)
    {
        if (!_pcm.Listening)
        {
            _chip.Advance(ticks);
            _pcm.Advance((int)ticks, level: 0);
            return;
        }

        for (; ticks > 0; ticks--)
        {
            _chip.Tick();
            _pcm.Tick(_chip.Output);
        }
    }
}
