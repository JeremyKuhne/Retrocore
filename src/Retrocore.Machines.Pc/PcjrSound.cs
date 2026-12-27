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
    private readonly Sn76489 _chip = new();
    private bool _batch;
    private bool _timer;
    private bool _cassette;
    private byte _control;
    private int _dots;
    private int _sent;
    private int _next = DotsPerStep;
    private long _untilFlush = long.MaxValue;

    /// <summary>
    ///  Creates the sound circuit.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    public PcjrSound(int sampleRate = 48000)
    {
        _pcm = new(sampleRate, PcTiming.Dots);

        // At 48 kHz phase weights are multiples of 12000. Even with the beeper the levels are multiples
        // of 2^-30 and the integral stays below 2^28, so their weighted sums are exact in a double.
        _batch = sampleRate == 48000;
    }

    /// <summary>
    ///  Gets the sound generator, at port <c>C0h</c>.
    /// </summary>
    public Sn76489 Chip
    {
        get
        {
            // A caller can retain the chip and change its output directly.
            Send();
            _batch = false;
            _next = DotsPerStep;
            return _chip;
        }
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
        set
        {
            Send();
            _pcm.Sink = value;
            _untilFlush = _pcm.TicksUntilFlush;
            UpdateNext();
        }
    }

    /// <summary>
    ///  Gets or sets the timer's wave: the 8253's output 2 when port <c>61h</c> bit 1 lets it through.
    /// </summary>
    internal bool Timer
    {
        get => _timer;
        set
        {
            if (_timer == value) { return; }
            Send();
            _timer = value;
        }
    }

    /// <summary>
    ///  Gets or sets the level that the cassette recorder gives.
    /// </summary>
    internal bool Cassette
    {
        get => _cassette;
        set
        {
            if (_cassette == value) { return; }
            Send();
            _cassette = value;
        }
    }

    /// <summary>
    ///  Gets or sets port <c>61h</c>.
    /// </summary>
    internal byte Control
    {
        get => _control;
        set
        {
            if (_control == value) { return; }
            Send();
            _control = value;
        }
    }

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
        3 => _chip.Output,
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
    public void Flush()
    {
        Send();
        _pcm.Flush();
        _untilFlush = _pcm.TicksUntilFlush;
        UpdateNext();
    }

    /// <summary>
    ///  Writes the generator after integrating the old sound level.
    /// </summary>
    /// <param name="value">The byte on its data bus.</param>
    internal void Write(byte value)
    {
        Send();
        _chip.Write(value);
    }

    /// <summary>
    ///  Runs some dots of the 14.31818 MHz clock.
    /// </summary>
    /// <param name="dots">The dots.</param>
    internal void Advance(int dots)
    {
        while (_dots + dots >= _next)
        {
            int end = Math.Min(DotsPerStep, _dots + dots);
            dots -= end - _dots;
            _dots = end;
            Send();
            if (_dots == DotsPerStep)
            {
                _dots = _sent = 0;
                _chip.Tick();
            }

            UpdateNext();
        }

        _dots += dots;
        if (!_batch) { Send(); }
    }

    // Send at a generator edge or in the same Advance call that would give the synchronous sink its block.
    private void UpdateNext() => _next = _batch ? _sent + (int)Math.Min(DotsPerStep - _sent, _untilFlush) : DotsPerStep;

    private void Send()
    {
        int dots = _dots - _sent;
        if (dots == 0) { return; }
        _sent = _dots;
        bool flush = dots >= _untilFlush;
        _untilFlush -= dots;
        _pcm.Advance(dots, _pcm.Listening ? Level : 0);
        if (flush) { _untilFlush = _pcm.TicksUntilFlush; }
    }
}
