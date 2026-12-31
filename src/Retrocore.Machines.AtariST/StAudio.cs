// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST's sound output: the YM2149's three channels, mixed to one, and on the STE its sampled sound, as PCM.
/// </summary>
/// <remarks>
///  <para>
///   The YM2149 is clocked at about 2 MHz: the ST divides the board clock (schematic C070112, 1985), and the STE
///   and Mega STE divide their sound oscillator (C300780-001 sheets 2–3 and Mega STE rev. 2 sheets 3–4).
///   The board joins the chip's three outputs to one line; the levels of the mix are the chip's ideal ones here.
///  </para>
///  <para>
///   The STE's output is in stereo, and has the <see cref="Lmc1992"/>'s volumes. The sampled sound's whole swing is
///   taken to be as large as the YM2149's with all of its channels at their loudest: schematic C300780-001 (Atari, 3
///   October 1989), sheet 5, has the parts of the mix, and no document its levels.
///  </para>
/// </remarks>
public sealed class StAudio
{
    /// <summary>
    ///  The oscillator's clocks in one of the sound chip's.
    /// </summary>
    internal const int ClocksPerTick = 4;

    /// <summary>
    ///  The STE's 8.010613 MHz audio clock (U303), also supplied by the Mega STE's 16.021226 MHz oscillator
    ///  (U408) divided by two.
    /// </summary>
    internal const ulong EnhancedOscillatorHertz = 8_010_613;

    // The YM2149's levels are from 0 to 1, and the samples from -128 to 127.
    private const float SampleScale = 1 / 256f;

    private readonly Ay38910 _chip;
    private readonly StSampledSound? _sampled;
    private readonly Lmc1992? _volume;
    private readonly PcmIntegrator _pcm;

    /// <summary>
    ///  Creates the sound output of a sound chip.
    /// </summary>
    /// <param name="chip">The sound chip.</param>
    /// <param name="sampled">The STE's sampled sound, or null.</param>
    /// <param name="volume">Its volume control, or null.</param>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    internal StAudio(
        Ay38910 chip,
        StSampledSound? sampled = null,
        Lmc1992? volume = null,
        int sampleRate = 48000)
    {
        _chip = chip;
        _sampled = sampled;
        _volume = volume;
        ulong clock = sampled is null ? StMachine.ClocksPerSecond : EnhancedOscillatorHertz;
        _pcm = new(sampleRate, new ClockRate(clock, ClocksPerTick));
    }

    /// <summary>
    ///  Gets the sample rate in hertz.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets the channels: two on the STE.
    /// </summary>
    public int Channels => _sampled is null ? 1 : 2;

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
    ///  Runs the sound chip and the sampled sound.
    /// </summary>
    /// <param name="ticks">Its clocks.</param>
    internal void Advance(long ticks)
    {
        if (_sampled is { } sampled && _volume is { } volume)
        {
            AdvanceStereo(ticks, sampled, volume);
            return;
        }

        if (!_pcm.Listening)
        {
            _chip.Advance(ticks);
            _pcm.Advance((int)ticks, level: 0);
            return;
        }

        while (ticks > 0)
        {
            if (_chip.PassQuiet(ticks) is > 0 and int quiet)
            {
                _pcm.Advance(quiet, _chip.Output);
                ticks -= quiet;
                if (ticks == 0) { break; }
            }

            _chip.Tick();
            _pcm.Tick(_chip.Output);
            ticks--;
        }
    }

    private void AdvanceStereo(long ticks, StSampledSound sampled, Lmc1992 volume)
    {
        if (!_pcm.Listening) { _chip.Advance(ticks); }
        for (; ticks > 0; ticks--)
        {
            sampled.Advance(ClocksPerTick);
            if (!_pcm.Listening)
            {
                _pcm.Tick(0, 0);
                continue;
            }

            _chip.Tick();
            float chip = _chip.Output * volume.MixGain;
            _pcm.Tick(
                (chip + (sampled.Left * SampleScale)) * volume.LeftGain,
                (chip + (sampled.Right * SampleScale)) * volume.RightGain);
        }
    }
}
