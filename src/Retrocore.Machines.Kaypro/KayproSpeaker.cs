// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Kaypro;

/// <summary>
///  The speaker in the Kaypro II's keyboard, as 48 kHz stereo.
/// </summary>
/// <remarks>
///  <para>
///   The keyboard's 8048 turns its port 2 bit 6 over on each interrupt of its timer while it makes a sound. It takes
///   three of those interrupts a bit to send and receive at 300 baud, so there are 900 a second, and every sound is a
///   450 Hz square wave that differs only in how long it lasts. The program of an 8048 keyboard says so; run in a
///   simulator with a 3.58 MHz crystal, it gives 450 Hz and lasts as long as here.
///  </para>
/// </remarks>
public sealed class KayproSpeaker
{
    private const int HalfCyclesPerSecond = 3 * 300;
    private const float Loudness = 0.5f;

    private readonly PcmIntegrator _pcm = new(48000, ClockRate.FromHertz(KayproTiming.ClockHertz));
    private int _halfCycles;
    private int _phase;
    private float _level;

    /// <summary>
    ///  Gets whether the speaker is sounding.
    /// </summary>
    public bool IsSounding => _halfCycles != 0;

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
    ///  Starts a sound, in place of what is left of the last one.
    /// </summary>
    /// <param name="halfCycles">The half cycles it lasts, 900 a second.</param>
    internal void Sound(int halfCycles)
    {
        if (_halfCycles == 0)
        {
            _phase = 0;
            _level = -Loudness;
        }

        _halfCycles = halfCycles;
    }

    /// <summary>
    ///  Runs for a T-state of the Z80.
    /// </summary>
    internal void Tick()
    {
        _pcm.Tick(_level);
        if (_halfCycles == 0) { return; }
        _phase += HalfCyclesPerSecond;
        if (_phase < KayproTiming.ClockHertz) { return; }
        _phase -= KayproTiming.ClockHertz;
        _level = --_halfCycles == 0 ? 0 : -_level;
    }
}
