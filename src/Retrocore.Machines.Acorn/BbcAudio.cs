// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Acorn;

/// <summary>
///  The BBC Micro's sound: the SN76489, clocked at 4 MHz, through the internal speaker, as 48 kHz stereo.
/// </summary>
/// <remarks>
///  <para>
///   The chip is written over the slow data bus: while the addressable latch's bit 0 (sound write enable) is low, it
///   takes the system VIA's port A. Each sample is the chip's output averaged over the sample's time, then a 20 Hz
///   high-pass filter removes the DC a speaker would.
///  </para>
/// </remarks>
public sealed class BbcAudio
{
    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not 1 to the CPU's 2 MHz.</exception>
    public BbcAudio(int sampleRate = 48000)
    {
        _pcm = new(sampleRate, ClockRate.FromHertz(BbcTiming.CpuHertz));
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
    ///  Adds one CPU cycle of the chip's output.
    /// </summary>
    internal void Tick()
    {
        if (!_pcm.Listening)
        {
            _pcm.Tick(0, 0);
            return;
        }

        float level = Chip.Output;
        _pcm.Tick(level, level);
    }
}
