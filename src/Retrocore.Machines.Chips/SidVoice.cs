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
///   register's TEST bit is set. Its waveforms are 12 bits: the triangle (bits 22-11, inverted while bit 23, or bit 23
///   exclusive-or the ring source's, is set), the sawtooth (bits 23-12), the pulse (high while bits 23-12 are at or
///   above the 12-bit pulse width, or while TEST is set) and the noise, a 23-bit shift register stepped as bit 19
///   rises, with bit 22 exclusive-or bit 17 fed into bit 0, whose bits 20, 18, 14, 11, 9, 5, 2 and 0 are the noise's
///   bits 11-4.
///  </para>
///  <para>
///   The envelope is an 8-bit counter stepped when a 15-bit rate counter reaches the period of its rate: up in
///   attack to 255, then down in decay to the sustain level, and down in release to 0, where it freezes until the
///   next attack. Decay and release step it only every 1, 2, 4, 8, 16 or 30 periods, as its value passes 255, 93, 54,
///   26, 14 and 6, which shapes them like an exponential. The chip's rate counter is a 15-bit LFSR of 32,767 states, kept
///   here as a counter of the same length; it only resets on reaching the period, so a rate lowered below the count runs on through all its states first: the ADSR
///   delay bug. An attack that starts at 255 wraps the counter to 0, which freezes it there too.
///  </para>
///  <para>
///   The rate periods, the exponential thresholds and the noise's taps are the chip's as published measurements of it
///   give them; perfect6581, a netlist simulation of its digital parts, was read but not yet run to check them.
///   With no waveform selected the waveform holds the one shown as the control register was written, as the DAC's
///   lines float, so a gated voice holds a level rather than going quiet; the real lines fade, which is not modelled.
///   TEST fills the noise register with ones at once, where the chip takes a while and steps it as TEST clears. Under
///   TEST the held accumulator pulls noise down to 0 with the sawtooth, or with a triangle whose bit 23 exclusive-or
///   the ring source's is 0, where with the pulse, high under TEST, it does not. All of these are provisional (phase
///   C1e).
///  </para>
/// </remarks>
internal sealed class SidVoice
{
    // The rate counter's periods for rates 0-15, in cycles: attack takes 2 ms to 8 s from 0 to 255 at 1 MHz.
    private static readonly int[] s_ratePeriods =
    [
        9, 32, 63, 95, 149, 220, 267, 313, 392, 977, 1954, 3126, 3907, 11720, 19532, 31251
    ];

    // The noise register's bits that make the noise's bits 11-4.
    private static readonly int[] s_noiseTaps = [20, 18, 14, 11, 9, 5, 2, 0];

    private bool _bit19;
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
    public int Noise { get; private set; } = 0x7FFFFF;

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
    ///  Writes the control register: a rising GATE starts the attack and a falling one the release, and TEST fills the
    ///  noise register with ones. Clearing every waveform holds the one shown last.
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
            Noise = 0x7FFFFF;
        }

        Control = value;
    }

    /// <summary>
    ///  Runs the oscillator one cycle.
    /// </summary>
    public void ClockOscillator()
    {
        if ((Control & 8) != 0)
        {
            MsbRose = false;
            return;
        }

        int previous = Accumulator;
        Accumulator = (Accumulator + Frequency) & 0xFFFFFF;
        MsbRose = (previous & 0x800000) == 0 && (Accumulator & 0x800000) != 0;
        bool bit19 = (Accumulator & 0x080000) != 0;
        if (bit19 && !_bit19)
        {
            int feedback = ((Noise >> 22) ^ (Noise >> 17)) & 1;
            Noise = ((Noise << 1) | feedback) & 0x7FFFFF;
        }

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
    public int Waveform(SidVoice ringSource)
    {
        int selected = Control >> 4;
        if (selected == 0)
        {
            return _held;
        }

        int output = 0xFFF;
        if ((selected & 1) != 0)
        {
            int top = Accumulator >> 23;
            if ((Control & 4) != 0)
            {
                top ^= ringSource.Accumulator >> 23;
            }

            output &= ((Accumulator >> 11) & 0xFFF) ^ (top != 0 ? 0xFFF : 0);
        }

        if ((selected & 2) != 0)
        {
            output &= Accumulator >> 12;
        }

        if ((selected & 4) != 0)
        {
            output &= (Control & 8) != 0 || (Accumulator >> 12) >= PulseWidth ? 0xFFF : 0;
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

            Envelope = (Envelope + 1) & 0xFF;
            if (Envelope == 0xFF)
            {
                State = SidEnvelopeState.Decay;
            }

            UpdateExponentialPeriod();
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

        Envelope--;
        UpdateExponentialPeriod();
    }

    /// <summary>
    ///  Puts the voice as a reset leaves it: silent, its registers clear.
    /// </summary>
    public void Reset()
    {
        Frequency = PulseWidth = 0;
        Control = AttackDecay = SustainRelease = 0;
        Accumulator = 0;
        Noise = 0x7FFFFF;
        _bit19 = MsbRose = false;
        _held = 0;
        Envelope = RateCounter = ExponentialCounter = 0;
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
