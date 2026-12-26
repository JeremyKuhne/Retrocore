// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The PCjr's sound: the beeper inside, and the audio output, for which port <c>61h</c> chooses the timer, the
///  cassette, the I/O channel or the SN76496.
/// </summary>
/// <remarks>
///  <para>
///   From "Beeper", "Sound Subsystem" and "8255 Bit Assignments" in the <i>IBM PCjr Technical Reference</i> (November
///   1983). Bit 1 lets the wave of the timer's counter 2 out, bits 5 and 6 are the choice, and bit 4 turns the beeper
///   off, which only ever has the timer's wave. The manual has the four sources equally loud: here a wave is as loud as
///   one of the generator's channels at full volume. Nothing is on the channel's audio line.
///  </para>
///  <para>
///   <see cref="Level"/> is what somebody at the machine hears: the audio output, on the television or the display, and
///   the beeper as well, unless both have the timer's wave. The output's low-pass filter, 3 dB down at 4.8 kHz, isn't
///   here.
///  </para>
/// </remarks>
public sealed class PcjrSound
{
    /// <summary>
    ///  The generator's clocks, at 3.58 MHz, that it holds the processor for on each write.
    /// </summary>
    public const int WriteClocks = 32;

    /// <summary>
    ///  The dots of the 14.31818 MHz clock in one of the generator's.
    /// </summary>
    internal const int DotsPerGeneratorClock = 4;

    // The generator's own divider by 16.
    private const int DotsPerStep = 16 * DotsPerGeneratorClock;
    private const float WaveLevel = 0.25f;

    private readonly PcmIntegrator _pcm;
    private int _dots;

    /// <summary>
    ///  Creates the sound circuit.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    public PcjrSound(int sampleRate = 48000) => _pcm = new(sampleRate, PcTiming.Dots);

    /// <summary>
    ///  Gets the sound generator, at port <c>C0h</c>.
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
    ///  Gets or sets the timer's wave: the 8253's output 2 when port <c>61h</c> bit 1 lets it through.
    /// </summary>
    internal bool Timer { get; set; }

    /// <summary>
    ///  Gets or sets the level that the cassette recorder gives.
    /// </summary>
    internal bool Cassette { get; set; }

    /// <summary>
    ///  Gets or sets port <c>61h</c>.
    /// </summary>
    internal byte Control { get; set; }

    /// <summary>
    ///  Gets the beeper's level, from 0 up.
    /// </summary>
    public float Beeper => Timer && (Control & 0x10) == 0 ? WaveLevel : 0;

    /// <summary>
    ///  Gets the audio output's level, from 0 up.
    /// </summary>
    public float Output => Source switch
    {
        0 => Timer ? WaveLevel : 0,
        1 => Cassette ? WaveLevel : 0,
        3 => Chip.Output,
        _ => 0
    };

    /// <summary>
    ///  Gets the level heard.
    /// </summary>
    public float Level => Source == 0 ? Output : Output + Beeper;

    private int Source => (Control >> 5) & 3;

    /// <summary>
    ///  Sends buffered samples to the sink.
    /// </summary>
    public void Flush() => _pcm.Flush();

    /// <summary>
    ///  Runs some dots of the 14.31818 MHz clock.
    /// </summary>
    /// <param name="dots">The dots.</param>
    internal void Advance(int dots)
    {
        while (_dots + dots >= DotsPerStep)
        {
            int left = DotsPerStep - _dots;
            Send(left);
            dots -= left;
            _dots = 0;
            Chip.Tick();
        }

        _dots += dots;
        Send(dots);
    }

    private void Send(int dots)
    {
        if (dots > 0) { _pcm.Advance(dots, _pcm.Listening ? Level : 0); }
    }
}
