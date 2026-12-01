// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  One of the SID's three voices: its oscillator, its waveforms and its envelope generator.
/// </summary>
/// <remarks>
///  <para>
///   The oscillator is a 24-bit accumulator that adds the 16-bit frequency each cycle, held at 0 while the control
///   register's TEST bit is set. Its waveforms are 12 bits: the triangle (bits 22-11, inverted while bit 23 is set;
///   with RING, from the cycle after it is written, inverted while bit 23 exclusive-or the ring source's bit 23 is
///   clear), the sawtooth (bits 23-12), the pulse (high while bits 23-12 are above the 12-bit pulse width, or while
///   TEST is set) and the noise, a 23-bit shift register stepped the cycle after bit 19 rises, with bit 22
///   exclusive-or bit 17 fed into bit 0, whose bits 20, 18, 14, 11, 9, 5, 2 and 0 are the noise's bits 11-4. TEST
///   holds the noise register, and its end shifts it once with bit 17 inverted fed in, as a reset's end does to the
///   ones a reset fills it with. OSC3 reads the sawtooth's bit 23 a cycle early.
///  </para>
///  <para>
///   The envelope is an 8-bit counter stepped when a 15-bit rate counter reaches the period of its rate: up in
///   attack to 255, then down in decay to the sustain level, and down in release to 0, where it freezes until the
///   next attack. Decay and release step it only every 1, 2, 4, 8, 16 or 30 periods, as its value passes 255, 93, 54,
///   26, 14 and 6, which shapes them like an exponential. Each step lands 3 cycles after the rate counter's match, 4
///   with the exponential divider in use, and goes up or down as the state is when it lands. The chip's rate counter
///   is a 15-bit LFSR of 32,767 states, kept here as a counter of the same length; it only resets on reaching the
///   period, so a rate lowered below the count runs on through all its states first: the ADSR delay bug. An attack
///   that starts at 255 wraps the envelope to 0, which freezes it there too, and a release that starts at 0 before
///   the freeze, as when the delay bug held the attack, wraps it to 255.
///  </para>
///  <para>
///   All of this matches perfect6581, a simulation of the 6581's netlist, cycle for cycle on voice 3 (the
///   <c>SidTraces</c> tests), but sync, which the simulation has no other voices for. Its combined waveforms read 0
///   throughout, where measured 6581s do not, so they are kept here as the AND of their parts, which also pulls the
///   noise register's bits down each cycle, TEST or not. With no waveform selected the waveform holds the one shown as
///   the control register was written, as the DAC's lines float, so a gated voice holds a level rather than going
///   quiet; the real lines fade, as the noise register held by TEST slowly fills with ones, neither modelled. These
///   stay provisional (phase C1e).
///  </para>
/// </remarks>
internal sealed class SidVoice
{
    // The rate counter's periods for rates 0-15, in cycles: attack takes 2 ms to 8 s from 0 to 255 at 1 MHz.
    private static readonly int[] s_ratePeriods =
    [
        9, 32, 63, 95, 149, 220, 267, 313, 392, 977, 1954, 3126, 3907, 11720, 19532, 31251
    ];

    // The noise register as a reset leaves it: filled with ones, then shifted once as the reset ends, as TEST's end does.
    private const int ResetNoise = 0x7FFFFE;

    // The cycles from the rate counter reaching its period to the envelope's step, one more with the exponential
    // divider in use.
    private const int StepDelay = 3;

    // The noise register's bits that make the noise's bits 11-4.
    private static readonly int[] s_noiseTaps = [20, 18, 14, 11, 9, 5, 2, 0];

    private bool _bit19;
    private bool _shiftPending;
    private int _stepDelay;
    private byte _shown;
    private int _held;

    /// <summary>
    ///  Gets or sets the frequency, the step the accumulator adds each cycle.
    /// </summary>
    public int Frequency { get; set; }

    /// <summary>
    ///  Gets or sets the 12-bit pulse width.
    /// </summary>
    public int PulseWidth { get; set; }

    /// <summary>
    ///  Gets the control register: NOISE, PULSE, SAWTOOTH and TRIANGLE in bits 7-4, then TEST, RING, SYNC and GATE.
    /// </summary>
    public byte Control { get; private set; }

    /// <summary>
    ///  Gets or sets the attack (bits 7-4) and decay (bits 3-0) rates.
    /// </summary>
    public byte AttackDecay { get; set; }

    /// <summary>
    ///  Gets or sets the sustain level (bits 7-4) and release rate (bits 3-0).
    /// </summary>
    public byte SustainRelease { get; set; }

    /// <summary>
    ///  Gets the 24-bit accumulator.
    /// </summary>
    public int Accumulator { get; private set; }

    /// <summary>
    ///  Gets the noise's 23-bit shift register.
    /// </summary>
    public int Noise { get; private set; } = ResetNoise;

    /// <summary>
    ///  Gets whether the accumulator's bit 23 rose this cycle, which syncs the voice that takes this one as its source.
    /// </summary>
    public bool MsbRose { get; private set; }

    /// <summary>
    ///  Gets the envelope's 8-bit counter.
    /// </summary>
    public int Envelope { get; private set; }

    /// <summary>
    ///  Gets the envelope's state.
    /// </summary>
    public SidEnvelopeState State { get; private set; } = SidEnvelopeState.Release;

    /// <summary>
    ///  Gets the rate counter.
    /// </summary>
    public int RateCounter { get; private set; }

    private int ExponentialCounter { get; set; }

    private int ExponentialPeriod { get; set; } = 1;

    private bool HoldZero { get; set; } = true;

    /// <summary>
    ///  Gets whether SYNC is set.
    /// </summary>
    public bool Syncs => (Control & 2) != 0;

    /// <summary>
    ///  Writes the control register: a rising GATE starts the attack and a falling one the release. TEST holds the
    ///  accumulator at 0 and the noise register as it is, and its end shifts the noise register once, bringing in bit
    ///  17 inverted. Clearing every waveform holds the one shown last.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <param name="ringSource">The ring modulator's source, the voice before this one.</param>
    public void WriteControl(byte value, SidVoice ringSource)
    {
        if ((value & 0xF0) == 0 && (Control & 0xF0) != 0)
        {
            _held = Waveform(ringSource);
        }

        bool gate = (value & 1) != 0;
        if (gate && (Control & 1) == 0)
        {
            State = SidEnvelopeState.Attack;
            HoldZero = false;
        }
        else if (!gate && (Control & 1) != 0)
        {
            State = SidEnvelopeState.Release;
        }

        if ((value & 8) != 0)
        {
            Accumulator = 0;
            _shiftPending = _bit19 = false;
        }
        else if ((Control & 8) != 0)
        {
            Noise = ((Noise << 1) | (~(Noise >> 17) & 1)) & 0x7FFFFF;
        }

        Control = value;
    }

    /// <summary>
    ///  Runs the oscillator one cycle. The noise register shifts the cycle after bit 19 rises.
    /// </summary>
    public void ClockOscillator()
    {
        _shown = Control;
        if ((Control & 8) != 0)
        {
            MsbRose = false;
            return;
        }

        if (_shiftPending)
        {
            _shiftPending = false;
            int feedback = ((Noise >> 22) ^ (Noise >> 17)) & 1;
            Noise = ((Noise << 1) | feedback) & 0x7FFFFF;
        }

        int previous = Accumulator;
        Accumulator = (Accumulator + Frequency) & 0xFFFFFF;
        MsbRose = (previous & 0x800000) == 0 && (Accumulator & 0x800000) != 0;
        bool bit19 = (Accumulator & 0x080000) != 0;
        _shiftPending = bit19 && !_bit19;
        _bit19 = bit19;
    }

    /// <summary>
    ///  Resets the accumulator, as the sync source's bit 23 rises with SYNC set; a voice reset so makes no rise of its
    ///  own this cycle.
    /// </summary>
    public void ResetBySync()
    {
        Accumulator = 0;
        MsbRose = false;
    }

    /// <summary>
    ///  Lets the waveform pull the noise register: noise with another waveform clears the register's bits the AND leaves
    ///  low, as the chip's lines pull them down, each cycle, whether the waveform is read or not.
    /// </summary>
    /// <param name="ringSource">The ring modulator's source, the voice before this one.</param>
    public void Settle(SidVoice ringSource)
    {
        if ((Control & 0x80) != 0 && (Control & 0x70) != 0)
        {
            ClearNoise(Waveform(ringSource));
        }
    }

    /// <summary>
    ///  Gets the 12-bit waveform the control register selects: the AND of each selected one's bits, as the waveforms
    ///  pull the same lines, or with none the one shown last. Reading it changes nothing.
    /// </summary>
    /// <param name="ringSource">The ring modulator's source, the voice before this one.</param>
    /// <returns>The waveform.</returns>
    public int Waveform(SidVoice ringSource) => Waveform(ringSource, Accumulator);

    /// <summary>
    ///  Gets the waveform as OSC3 reads it: the sawtooth takes bit 23 as the next cycle has it, where its bits below,
    ///  the triangle and the pulse are this cycle's, so a read in the cycle before bit 23 changes sees the new bit 23
    ///  above the old bits.
    /// </summary>
    /// <param name="ringSource">The ring modulator's source, the voice before this one.</param>
    /// <returns>The waveform.</returns>
    public int ReadWaveform(SidVoice ringSource)
    {
        int next = (Control & 8) != 0 ? Accumulator : (Accumulator + Frequency) & 0xFFFFFF;
        return Waveform(ringSource, (Accumulator & 0x7FFFFF) | (next & 0x800000));
    }

    private int Waveform(SidVoice ringSource, int sawtooth)
    {
        int selected = Control >> 4;
        if (selected == 0)
        {
            return _held;
        }

        int output = 0xFFF;
        if ((selected & 1) != 0)
        {
            // RING inverts the triangle while the source's bit 23 is clear.
            int top = Accumulator >> 23;
            if ((_shown & 4) != 0)
            {
                top ^= (ringSource.Accumulator >> 23) ^ 1;
            }

            output &= ((Accumulator >> 11) & 0xFFF) ^ (top != 0 ? 0xFFF : 0);
        }

        if ((selected & 2) != 0)
        {
            output &= sawtooth >> 12;
        }

        if ((selected & 4) != 0)
        {
            output &= (Control & 8) != 0 || (Accumulator >> 12) > PulseWidth ? 0xFFF : 0;
        }

        if ((selected & 8) != 0)
        {
            output &= NoiseOutput();
        }

        return output;
    }

    /// <summary>
    ///  Runs the envelope one cycle.
    /// </summary>
    public void ClockEnvelope()
    {
        if (_stepDelay > 0 && --_stepDelay == 0)
        {
            // The step goes the way the state goes as it lands: up in attack, down otherwise.
            if (State != SidEnvelopeState.Attack)
            {
                // A release begun at 0 before the freeze, as when the delay bug held the attack, wraps to 255.
                Envelope = (Envelope - 1) & 0xFF;
            }
            else if (++Envelope == 0x100)
            {
                Envelope = 0;
            }
            else if (Envelope == 0xFF)
            {
                State = SidEnvelopeState.Decay;
            }

            UpdateExponentialPeriod();
        }

        int rate = State switch
        {
            SidEnvelopeState.Attack => AttackDecay >> 4,
            SidEnvelopeState.Decay => AttackDecay & 15,
            _ => SustainRelease & 15
        };

        RateCounter = (RateCounter + 1) % 0x7FFF;
        if (RateCounter != s_ratePeriods[rate])
        {
            return;
        }

        RateCounter = 0;
        if (State == SidEnvelopeState.Attack)
        {
            ExponentialCounter = 0;
            if (HoldZero)
            {
                return;
            }

            _stepDelay = StepDelay;
            return;
        }

        if (++ExponentialCounter < ExponentialPeriod)
        {
            return;
        }

        ExponentialCounter = 0;
        if (HoldZero || (State == SidEnvelopeState.Decay && Envelope == (SustainRelease >> 4) * 0x11))
        {
            return;
        }

        // With the exponential divider in use, the step lands a cycle later.
        _stepDelay = ExponentialPeriod > 1 ? StepDelay + 1 : StepDelay;
    }

    /// <summary>
    ///  Puts the voice as a reset leaves it: silent, its registers clear.
    /// </summary>
    public void Reset()
    {
        Frequency = PulseWidth = 0;
        Control = AttackDecay = SustainRelease = 0;
        Accumulator = 0;
        Noise = ResetNoise;
        _bit19 = MsbRose = _shiftPending = false;
        _shown = 0;
        _held = 0;
        Envelope = RateCounter = ExponentialCounter = _stepDelay = 0;
        ExponentialPeriod = 1;
        HoldZero = true;
        State = SidEnvelopeState.Release;
    }

    private int NoiseOutput()
    {
        int output = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            output |= ((Noise >> s_noiseTaps[bit]) & 1) << (11 - bit);
        }

        return output;
    }

    private void ClearNoise(int output)
    {
        for (int bit = 0; bit < 8; bit++)
        {
            if (((output >> (11 - bit)) & 1) == 0)
            {
                Noise &= ~(1 << s_noiseTaps[bit]);
            }
        }
    }

    // The exponential divider's period follows the counter's value, set as it passes each threshold, and the counter
    // freezes at 0.
    private void UpdateExponentialPeriod()
    {
        switch (Envelope)
        {
            case 0xFF:
                ExponentialPeriod = 1;
                break;
            case 0x5D:
                ExponentialPeriod = 2;
                break;
            case 0x36:
                ExponentialPeriod = 4;
                break;
            case 0x1A:
                ExponentialPeriod = 8;
                break;
            case 0x0E:
                ExponentialPeriod = 16;
                break;
            case 0x06:
                ExponentialPeriod = 30;
                break;
            case 0x00:
                ExponentialPeriod = 1;
                HoldZero = true;
                break;
        }
    }
}
