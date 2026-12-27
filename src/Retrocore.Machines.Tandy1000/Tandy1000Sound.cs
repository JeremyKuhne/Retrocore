// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  The Tandy 1000's sound: the complex sound generator, the 8253's square wave that also enters its audio input, and
///  the switch that chooses what the speaker and the audio jack get. An Ad Lib card's sound joins them here.
/// </summary>
/// <remarks>
///  <para>
///   From sheet 7 of the schematics in the <i>Tandy 1000 SX Technical Reference Manual</i>. Port <c>61h</c>'s bits 5
///   and 6 address both halves of a 14529 analog switch. The audio jack gets the timer's wave, nothing, the expansion
///   bus's audio line, or the sound generator. The internal speaker gets the sound generator for all but the third,
///   when it too gets the bus's line; bit 4 turns it off. The timer's wave enters the generator too, while port
///   <c>61h</c> bit 1 lets it out, so the speaker has PC beeps wherever it has the generator. On the first Tandy 1000
///   the speaker is wired straight to the generator (its <i>Service Manual</i>, "Sound Function"), so neither the
///   switch nor bit 4 reaches it.
///  </para>
///  <para>
///   <see cref="Level"/> is what a listener has of the computer itself: the speaker, or the jack's amplifier once a
///   program has turned the speaker off. The manual doesn't give the audio input's gain; here the timer's wave is
///   as loud as one of the generator's four channels at full volume.
///  </para>
/// </remarks>
public sealed class Tandy1000Sound
{
    /// <summary>
    ///  The generator's clocks, at 3.58 MHz, that it holds the CPU for on each write: about 42 of the CPU's at
    ///  4.77 MHz, as the manual has it.
    /// </summary>
    public const int WriteClocks = 32;

    // The dots of the generator's clock divided by 16: four to its 3.58 MHz clock.
    private const int DotsPerStep = 64;
    private const float TimerLevel = 0.25f;

    private readonly PcmIntegrator _pcm;
    private readonly bool _speakerSwitch;
    private readonly AdLibCard? _card;
    private int _untilSample = AdLibCard.DotsPerSample;
    private bool _timer;
    private byte _control;
    private int _dots;
    private int _sent;
    private int _next = DotsPerStep;
    private long _untilFlush = long.MaxValue;

    /// <summary>
    ///  Creates the sound circuit.
    /// </summary>
    /// <param name="speakerSwitch">Whether the speaker goes through the switch, as on all but the first 1000.</param>
    /// <param name="card">An Ad Lib card in a slot, whose sound joins the computer's, or null.</param>
    public Tandy1000Sound(bool speakerSwitch, AdLibCard? card = null)
    {
        _speakerSwitch = speakerSwitch;
        _card = card;
        card?.CatchUp = Send;

        // At 48 kHz phase weights are multiples of 12000. Levels, the card's too, are multiples of 2^-30 and the
        // integral is under 2^28, so weighted sums (multiples of 2^-25) stay exact in a double.
        // Only the computer and the card both loud can take the integral past that, and round a last bit.
        _pcm = new(48000, Tandy1000Timing.Dots);
    }

    /// <summary>
    ///  Gets the sound generator for inspection. Writes go through port <c>C0h</c> to settle the old level first.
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
    ///  Gets or sets port <c>61h</c>, whose bits 4 to 6 are the sound control.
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
    ///  Gets the internal speaker's level, from 0 up.
    /// </summary>
    public float Speaker => !_speakerSwitch ? Generator
        : (Control & 0x10) != 0 || Source == 2 ? 0 : Generator;

    /// <summary>
    ///  Gets the audio jack's level, from 0 up.
    /// </summary>
    public float Jack => Source switch
    {
        0 => Timer ? TimerLevel : 0,
        3 => Generator,
        _ => 0
    };

    /// <summary>
    ///  Gets the computer's own level, without a card's: the speaker's, or the jack's while the speaker is turned off.
    /// </summary>
    public float Level => _speakerSwitch && (Control & 0x10) != 0 ? Jack : Speaker;

    private int Source => (Control >> 5) & 3;

    // The generator's audio output: its channels and its audio input.
    private float Generator => Chip.Output + (Timer ? TimerLevel : 0);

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
    ///  Writes the byte on the sound generator's data bus, after integrating the old level.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void Write(byte value)
    {
        Send();
        Chip.Write(value);
    }

    /// <summary>
    ///  Runs some dots of the 14.31818 MHz clock.
    /// </summary>
    /// <param name="dots">The dots.</param>
    internal void Advance(int dots)
    {
        while (_dots + dots >= _next)
        {
            dots -= _next - _dots;
            _dots = _next;
            Send();
            if (_dots == DotsPerStep)
            {
                _dots = _sent = 0;
                Chip.Tick();
            }

            UpdateNext();
        }

        _dots += dots;
    }

    // End the run before changing the chip output or delaying a synchronous write to the sink.
    private void UpdateNext() => _next = _sent + (int)Math.Min(DotsPerStep - _sent, _untilFlush);

    private void Send()
    {
        int dots = _dots - _sent;
        if (dots == 0) { return; }
        _sent = _dots;
        _untilFlush -= dots;
        float level = _pcm.Listening ? Level : 0;
        if (_card is { } card)
        {
            // The card's timers run whether or not anyone listens.
            while (dots >= _untilSample)
            {
                _pcm.Advance(_untilSample, level + card.Level);
                dots -= _untilSample;
                _untilSample = AdLibCard.DotsPerSample;
                card.Sample();
            }

            _untilSample -= dots;
            level += card.Level;
        }

        _pcm.Advance(dots, level);
        if (_untilFlush == 0) { _untilFlush = _pcm.TicksUntilFlush; }
    }
}
