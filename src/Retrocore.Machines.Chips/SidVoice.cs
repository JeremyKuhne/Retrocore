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
///   with RING, from the cycle after the write reaches the register, inverted while bit 23 exclusive-or the ring
///   source's bit 23 is clear), the sawtooth (bits 23-12), the pulse (high while bits 23-12 are at or above the 12-bit
///   pulse width, or while TEST is set) and the noise, a 23-bit shift register stepped the cycle after bit 19 rises,
///   with bit 22 exclusive-or bit 17 fed into bit 0, whose bits 20, 18, 14, 11, 9, 5, 2 and 0 are the noise's bits
///   11-4. TEST holds the noise register, and its end shifts it once with bit 17 inverted fed in, as a reset's end does
///   to the ones a reset fills it with. The accumulator powers up as <c>$555555</c>, and a reset leaves it alone.
///   On the 6581 OSC3 reads the triangle and the sawtooth of the cycle after, on the 8580 all of its own.
///  </para>
///  <para>
///   The envelope is an 8-bit counter stepped when a 15-bit rate counter reaches the period of its rate: up in
///   attack to 255, then down in decay to the sustain level, and down in release to 0, where it freezes until the
///   next attack. Decay and release step it only every 1, 2, 4, 8, 16 or 30 periods, as its value passes 255, 93, 54,
///   26, 14 and 6, which shapes them like an exponential. It runs as the netlist's pipeline (see
///   <see cref="ClockEnvelope"/>), so a read sees a step 3 cycles after the cycle of the rate counter's match, 4 with
///   the exponential divider in use, and a gate takes a cycle or two to change the state. The chip's rate counter
///   is a 15-bit LFSR of 32,767 states, kept here as a counter of the same length; it only resets on reaching the
///   period, so a rate lowered below the count runs on through all its states first: the ADSR delay bug. An attack
///   that starts at 255 wraps the envelope to 0, which freezes it there too, and a release that starts at 0 before
///   the freeze (a gate that came on while the delay bug kept the attack from stepping, then went off) wraps it to
///   255.
///  </para>
///  <para>
///   perfect6581, a simulation of the digital parts of the 6581's netlist, checks voice 3 cycle for cycle (the
///   <c>SidTraces</c> tests), but as it has no delays its triangle and sawtooth are the cycle's own, where a 6581 shows
///   the next one's, and its pulse is low at the width itself. It simulates no other voice, so it cannot check sync,
///   and checks RING only with a source whose bit 23 is clear, and its combined waveforms read 0 throughout. So what
///   real chips measured comes first, as VICE's test programs carry it (its <c>SID</c> folder: <c>waveforms</c>,
///   <c>oscsample</c>, <c>env_test</c>, <c>wb_testsuite</c>, <c>wf12nsr</c> and the rest, whose notes also describe the
///   noise's shift). They check the waveforms' reads, the envelope and the rules below on both models.
///  </para>
///  <para>
///   Waveforms selected together are the AND of their parts, though a chip's lines pull their neighbours too and give
///   less; the triangle isn't inverted beside the sawtooth. On the 6581 the sawtooth with the triangle or the pulse
///   never shows its top bit, and while the sawtooth's top bit is pulled low the accumulator loses bit 23. Noise with
///   the triangle or the sawtooth clears the noise register's bits the waveform has low, each cycle but in TEST, which
///   only a write that sets TEST and the waveform together does. Noise with the pulse clears them only as the register
///   shifts: all of them on the 6581, whose lines rise too slowly to be read (they reach <c>$FC</c> in TEST, which
///   isn't modelled), and the low two on the 8580, where OSC3 loses three. What the lines still hold as TEST ends goes
///   into its shift (<see cref="LatchedAsTestEnds"/>).
///  </para>
///  <para>
///   With no waveform selected the waveform holds the one shown as the control register was written, as the DAC's lines
///   float, and here fades to 0 at once after about two seconds, where a chip's bits go one by one within three. A
///   noise register TEST holds leaks to all ones: here at once after <c>$A000</c> cycles, as chips of both models still
///   have their noise after 34,800, though how long one takes varies with the chip and its warmth. These times, and
///   RING with the source's bit 23 set, stay provisional (docs/backlog/Commodore.md).
///  </para>
/// </remarks>
/// <param name="model">The chip's model.</param>
internal sealed class SidVoice(SidModel model)
{
    // The rate counter's periods for rates 0-15, in cycles: attack takes 2 ms to 8 s from 0 to 255 at 1 MHz.
    private static readonly int[] s_ratePeriods =
    [
        9, 32, 63, 95, 149, 220, 267, 313, 392, 977, 1954, 3126, 3907, 11720, 19532, 31251
    ];

    // The noise register as a reset leaves it: filled with ones, then shifted once as the reset ends, as TEST's end does.
    private const int ResetNoise = 0x7FFFFE;

    // The rate counter as a reset leaves it: the chip's LFSR in the state its next step leaves for its first.
    private const int ResetRateCounter = 0x7FFE;

    // The cycles TEST holds the noise register before it reads all ones, as its charge leaks: provisional.
    private const int TestFillCycles = 0xA000;

    // The cycles the waveform shown last holds with none selected: provisional.
    private const int HeldCycles = 0x200000;

    // The control register's waveform bits for noise and pulse.
    private const int NoiseAndPulse = 0xC0;

    private int _noiseOutput = ComputeNoiseOutput(ResetNoise);
    private bool _bit19;
    private bool _shiftPending;
    private int _countIn;
    private int _quietCycles;
    private byte _attackDecay;
    private byte _sustainRelease;
    private bool _matchedLast;
    private bool _gate;
    private bool _gatePrevious;
    private int _testHeld;
    private byte _shown;
    private int _held;
    private int _heldCycles;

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
    public byte AttackDecay
    {
        get => _attackDecay;
        set
        {
            _attackDecay = value;
            _quietCycles = 0;
        }
    }

    /// <summary>
    ///  Gets or sets the sustain level (bits 7-4) and release rate (bits 3-0).
    /// </summary>
    public byte SustainRelease
    {
        get => _sustainRelease;
        set
        {
            _sustainRelease = value;
            _quietCycles = 0;
        }
    }

    /// <summary>
    ///  Gets the 24-bit accumulator.
    /// </summary>
    public int Accumulator { get; private set; } = 0x555555;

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
    public int RateCounter { get; private set; } = ResetRateCounter;

    private int ExponentialCounter { get; set; }

    private int ExponentialPeriod { get; set; } = 1;

    private bool HoldZero { get; set; } = true;

    /// <summary>
    ///  Gets whether the accumulator's bit 23 rises next cycle.
    /// </summary>
    public bool RisesNext
    {
        get
        {
            int next = (Accumulator + Frequency) & 0x800000;
            return (Control & 8) == 0 && (Accumulator & 0x800000) == 0 && next != 0;
        }
    }

    /// <summary>
    ///  Gets whether SYNC is set.
    /// </summary>
    public bool Syncs => (Control & 2) != 0;

    /// <summary>
    ///  Writes the control register; the envelope takes GATE from it the next cycle (see
    ///  <see cref="ClockEnvelope"/>). TEST holds the accumulator at 0 and the noise register, and its end shifts the
    ///  noise register once, bringing in bit 17 inverted. Clearing every waveform holds the one shown last.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <param name="ringSource">The ring modulator's source, the voice before this one.</param>
    public void WriteControl(byte value, SidVoice ringSource)
    {
        if ((value & 0xF0) == 0 && (Control & 0xF0) != 0)
        {
            _held = Waveform(ringSource);
            _heldCycles = 0;
        }
        else if ((value & 0xF0) != 0)
        {
            _held = 0;
        }

        if ((value & 8) != 0)
        {
            Accumulator = 0;
            _shiftPending = _bit19 = false;
            if ((Control & 8) == 0)
            {
                _testHeld = 0;
                if ((value & 0x80) != 0 && (value & 0x30) != 0)
                {
                    // The triangle or the sawtooth, at 0 (RING is not looked at), reaches the register before TEST
                    // closes it.
                    SetNoise(KeepNoise(Noise, output: 0));
                }
            }
        }
        else if ((Control & 8) != 0)
        {
            int latched = LatchedAsTestEnds(Control >> 4, value >> 4);
            int noise = KeepNoise(Noise, latched);
            SetNoise(((noise << 1) | (~(noise >> 17) & 1)) & 0x7FFFFF);
        }

        if (((Control ^ value) & 1) != 0)
        {
            _quietCycles = 0;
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
            if (_testHeld < TestFillCycles && ++_testHeld == TestFillCycles)
            {
                SetNoise(0x7FFFFF);
            }

            return;
        }

        if (_shiftPending)
        {
            _shiftPending = false;
            bool withPulse = (Control & 0xF0) == NoiseAndPulse;
            int noise = withPulse ? KeepNoise(Noise, NoiseAndPulseLatched) : Noise;
            int feedback = ((noise >> 22) ^ (noise >> 17)) & 1;
            noise = ((noise << 1) | feedback) & 0x7FFFFF;
            SetNoise(withPulse ? KeepNoise(noise, NoiseAndPulseLatched) : noise);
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
    ///  Lets a waveform that pulls the 6581's sawtooth's top bit low clear the accumulator's bit 23, each cycle,
    ///  whether the waveform is read or not.
    /// </summary>
    /// <param name="ringSource">The ring modulator's source, the voice before this one.</param>
    public void WriteBackTopBit(SidVoice ringSource)
    {
        if (model == SidModel.Mos6581
            && (Control & 0x28) == 0x20
            && (Control & 0xD0) != 0
            && (Waveform(ringSource) & 0x800) == 0)
        {
            Accumulator &= 0x7FFFFF;
        }
    }

    /// <summary>
    ///  Lets the triangle or the sawtooth beside the noise clear the noise register's bits that it has low, each cycle,
    ///  whether the waveform is read or not, once every voice has its <see cref="WriteBackTopBit"/>.
    /// </summary>
    /// <param name="ringSource">The ring modulator's source, the voice before this one.</param>
    public void WriteBackNoise(SidVoice ringSource)
    {
        if ((Control & 0x88) == 0x80 && (Control & 0x30) != 0)
        {
            // Neither this voice's sync in the next cycle nor its source's is foreseen here.
            SetNoise(KeepNoise(Noise, ReadWaveform(ringSource, syncedNext: false, sourceSyncedNext: false)));
        }
    }

    /// <summary>
    ///  Gets the cycles before the one in which a waveform held fades.
    /// </summary>
    public int CyclesUntilFade => _held == 0 ? int.MaxValue : HeldCycles - _heldCycles - 1;

    /// <summary>
    ///  Lets the waveform shown last fade, while the control register selects none.
    /// </summary>
    /// <param name="cycles">The cycles passed.</param>
    /// <returns>Whether it still holds.</returns>
    public bool FadeHeld(int cycles)
    {
        if (_held != 0 && (_heldCycles += cycles) >= HeldCycles)
        {
            _held = 0;
        }

        return _held != 0;
    }

    // The bits noise with the pulse leaves the register as it shifts.
    private int NoiseAndPulseLatched => model == SidModel.Mos6581 ? 0 : 0xFC0;

    // The bits of the waveform that the shift at TEST's end keeps of the noise register, for the waveforms selected
    // (the control register's top four bits) before and after the write that ends it. The triangle and the sawtooth, at
    // 0 (RING, which would invert the triangle, is not looked at), pull the lines low; a change of waveform can let
    // them go in time. As VICE's wb_testsuite programs, one for each pair and model, carry from real chips. They leave
    // out some of the 8580's pairs, on which the two chips logged beside them differ: from noise with the pulse to the
    // same, this follows the one whose log is stable.
    private int LatchedAsTestEnds(int before, int after)
    {
        if ((before & after & 8) == 0)
        {
            return 0xFFF;
        }

        int beforeLow = before & 3;
        int afterLow = after & 3;
        if (model == SidModel.Mos6581)
        {
            if ((beforeLow & afterLow) != 0)
            {
                return 0;
            }

            return beforeLow != 0 && (before & after & 4) != 0 ? 0xF80 : 0xFFF;
        }

        if (beforeLow != 0)
        {
            return afterLow != 0 ? 0 : 0xFFF;
        }

        return before == 8 ? 0xFFF : after switch
        {
            8 or 10 or 12 => 0xFFF,
            15 => 0,
            _ => 0xFC0
        };
    }

    /// <summary>
    ///  Gets the 12-bit waveform the control register selects, or with none the one shown last. Reading it changes
    ///  nothing.
    /// </summary>
    /// <param name="ringSource">The ring modulator's source, the voice before this one.</param>
    /// <returns>The waveform.</returns>
    public int Waveform(SidVoice ringSource) => Waveform(Accumulator, ringSource.Accumulator);

    /// <summary>
    ///  Gets the waveform as OSC3 reads it: the 6581's triangle and sawtooth are the next cycle's.
    /// </summary>
    /// <param name="ringSource">The ring modulator's source, the voice before this one.</param>
    /// <param name="syncedNext">Whether sync resets this voice next cycle, which only the 6581 shows.</param>
    /// <param name="sourceSyncedNext">The same of the ring modulator's source.</param>
    /// <returns>The waveform.</returns>
    public int ReadWaveform(SidVoice ringSource, bool syncedNext, bool sourceSyncedNext)
    {
        int next = syncedNext ? 0 : NextAccumulator;
        return model == SidModel.Mos6581
            ? Waveform(next, sourceSyncedNext ? 0 : ringSource.NextAccumulator)
            : Waveform(Accumulator, ringSource.Accumulator);
    }

    private int NextAccumulator => (Control & 8) != 0 ? Accumulator : (Accumulator + Frequency) & 0xFFFFFF;

    // The pulse and the noise are always this cycle's; the triangle and the sawtooth come from the accumulators given.
    private int Waveform(int accumulator, int ringSource)
    {
        int selected = Control >> 4;
        if (selected == 0)
        {
            return _held;
        }

        int output = 0xFFF;
        if ((selected & 1) != 0)
        {
            // RING inverts the triangle while the source's bit 23 is clear. With the sawtooth nothing inverts it, as
            // VICE's ringmod readme has it from the circuit and its oscsample's values from real chips show.
            int top = accumulator >> 23;
            if ((selected & 2) != 0)
            {
                top = 0;
            }
            else if ((_shown & 4) != 0)
            {
                top ^= (ringSource >> 23) ^ 1;
            }

            output &= ((accumulator >> 11) & 0xFFF) ^ (top != 0 ? 0xFFF : 0);
        }

        if ((selected & 2) != 0)
        {
            output &= accumulator >> 12;
            if ((selected & 5) != 0 && model == SidModel.Mos6581)
            {
                output &= 0x7FF;
            }
        }

        if ((selected & 4) != 0)
        {
            output &= (Control & 8) != 0 || (Accumulator >> 12) >= PulseWidth ? 0xFFF : 0;
        }

        if ((selected & 8) != 0)
        {
            output &= _noiseOutput;
            if (selected == 12)
            {
                output &= model == SidModel.Mos6581 ? 0 : 0xF80;
            }
        }

        return output;
    }

    /// <summary>
    ///  Runs the envelope one cycle, as the netlist's pipeline. A cycle in which the rate counter meets its period,
    ///  with the rate of the state the cycle began in, enables a count at the next cycle's end, unless the envelope
    ///  is frozen. It freezes at 0, and at the sustain level while the gate is high and no attack is under way or
    ///  beginning. That next cycle still goes by the state it began in, and the count happens the cycle after, up if
    ///  the state is attack, so a read sees it 3 cycles after the match; the exponential divider, in use, adds a
    ///  cycle. The gate the cycle sees is the one written before it. Attack is a flip-flop, set the cycle after that
    ///  gate rises and kept while it stays high, which lifts the freeze; release is that gate low with attack clear; decay is neither.
    ///  So a gate going on passes a cycle in decay, and one going off from attack a cycle still in attack.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Most cycles only advance the rate counter: no match, no count in the pipeline and a steady gate leave
    ///   everything else as it was. So after such a cycle the voice notes how many follow before the counter meets
    ///   its period or wraps, and runs those by counting alone. A write to the gate or either rate register ends the
    ///   run, as they can change the state or the period.
    ///  </para>
    /// </remarks>
    public void ClockEnvelope()
    {
        if (_quietCycles > 0)
        {
            _quietCycles--;
            RateCounter++;
            return;
        }

        ClockEnvelopeEvent();
    }

    /// <summary>
    ///  Gets how many cycles <see cref="AdvanceEnvelope"/> can take at once.
    /// </summary>
    public int QuietCycles => IsAtRest ? int.MaxValue : _quietCycles;

    // Whether the envelope is frozen at 0 with the gate off, and its rate counter only goes around.
    private bool IsAtRest => HoldZero
        && State == SidEnvelopeState.Release
        && ((Control & 1) | _countIn) == 0
        && RateCounter < RatePeriod();

    /// <summary>
    ///  Advances the envelope as that many calls to <see cref="ClockEnvelope"/> would.
    /// </summary>
    /// <param name="cycles">The cycles, at most <see cref="QuietCycles"/>.</param>
    public void AdvanceEnvelope(int cycles)
    {
        if (_quietCycles >= cycles)
        {
            _quietCycles -= cycles;
            RateCounter += cycles;
            return;
        }

        // At rest: the counter goes around its period, which it meets as 0.
        int period = RatePeriod();
        RateCounter = (RateCounter + cycles) % period;
        _matchedLast = RateCounter == 0;
        _quietCycles = _matchedLast ? 0 : period - 1 - RateCounter;
    }

    /// <summary>
    ///  Advances the oscillator as that many calls to <see cref="ClockOscillator"/> would, for a voice that nothing
    ///  syncs and whose waveform doesn't write its noise.
    /// </summary>
    /// <param name="cycles">The cycles, 1 to 512.</param>
    public void AdvanceOscillator(int cycles)
    {
        if ((Control & 8) != 0)
        {
            for (int cycle = 0; cycle < cycles && _testHeld < TestFillCycles; cycle++) { ClockOscillator(); }
            _shown = Control;
            MsbRose = false;
            return;
        }

        // All but the last cycle, whose rises count for the next. The frequency is less than bit 19, so no rise
        // is passed over, and each is one step of the noise register, on the cycle after it.
        int most = cycles - 1;
        if (most > 0)
        {
            int start = Accumulator;
            int end = start + (most * Frequency);
            int shifts = ((end + 0x080000) >> 20) - ((start + 0x080000) >> 20);
            Accumulator = end & 0xFFFFFF;
            _bit19 = (end & 0x080000) != 0;
            bool rose = _bit19 && ((end - Frequency) & 0x080000) == 0;
            if (_shiftPending) { shifts++; }
            _shiftPending = rose;
            if (rose) { shifts--; }
            if (shifts > 0)
            {
                int noise = Noise;
                for (; shifts > 0; shifts--)
                {
                    noise = ((noise << 1) | (((noise >> 22) ^ (noise >> 17)) & 1)) & 0x7FFFFF;
                }

                SetNoise(noise);
            }
        }

        ClockOscillator();
    }

    private int RatePeriod() => s_ratePeriods[State switch
    {
        SidEnvelopeState.Attack => _attackDecay >> 4,
        SidEnvelopeState.Decay => _attackDecay & 15,
        _ => _sustainRelease & 15
    }];

    private void ClockEnvelopeEvent()
    {
        RateCounter = (RateCounter + 1) % 0x7FFF;
        bool matched = RateCounter == RatePeriod();
        if (matched)
        {
            RateCounter = 0;
        }

        // The count the cycle before enabled, in the direction of the state as this cycle begins.
        if (_countIn > 0 && --_countIn == 0)
        {
            if (State == SidEnvelopeState.Attack)
            {
                Envelope = (Envelope + 1) & 0xFF;
                if (Envelope == 0xFF)
                {
                    State = SidEnvelopeState.Decay;
                }
            }
            else
            {
                // A release begun at 0 before the freeze, as after a gate the delay bug kept from stepping, wraps to 255.
                Envelope = (Envelope - 1) & 0xFF;
            }

            UpdateExponentialPeriod();
        }

        // The state, as the netlist's gates make it: attack is a flip-flop set the cycle after the gate the envelope
        // sees rises, and kept while it stays high; release is the gate low with attack clear; decay is neither. So a
        // gate going on passes a cycle in decay, and one going off from attack a cycle still in attack.
        bool gate = (Control & 1) != 0;
        bool attack = (_gate && !_gatePrevious) || (State == SidEnvelopeState.Attack && _gate);
        if (attack && State != SidEnvelopeState.Attack)
        {
            HoldZero = false;
        }

        // The last cycle's match enables a count, held at sustain or frozen, and in decay and release only every
        // exponential period.
        if (_matchedLast)
        {
            if (State == SidEnvelopeState.Attack)
            {
                ExponentialCounter = 0;
                if (!HoldZero)
                {
                    _countIn = 1;
                }
            }
            else if (++ExponentialCounter >= ExponentialPeriod)
            {
                ExponentialCounter = 0;
                bool sustained = gate && !attack && Envelope == (SustainRelease >> 4) * 0x11;
                if (!HoldZero && !sustained)
                {
                    _countIn = ExponentialPeriod > 1 ? 2 : 1;
                }
            }
        }

        State = attack ? SidEnvelopeState.Attack : gate ? SidEnvelopeState.Decay : SidEnvelopeState.Release;
        _gatePrevious = _gate;
        _gate = gate;
        _matchedLast = matched;

        // The cycles until the counter meets the period of the state the next cycle begins in, or, run past it by
        // the delay bug, until the wrap to 0.
        if (!_matchedLast && _countIn == 0 && _gatePrevious == _gate)
        {
            int period = RatePeriod();
            _quietCycles = (RateCounter < period ? period - 1 : 0x7FFE) - RateCounter;
        }
    }

    /// <summary>
    ///  Puts the voice as a reset leaves it: silent, its registers clear.
    /// </summary>
    public void Reset()
    {
        Frequency = PulseWidth = 0;
        Control = AttackDecay = SustainRelease = 0;
        SetNoise(ResetNoise);
        _bit19 = (Accumulator & 0x080000) != 0;
        MsbRose = _shiftPending = false;
        _shown = 0;
        _testHeld = 0;
        _held = 0;
        Envelope = ExponentialCounter = _countIn = 0;
        RateCounter = ResetRateCounter;
        _matchedLast = _gate = _gatePrevious = false;
        ExponentialPeriod = 1;
        HoldZero = true;
        State = SidEnvelopeState.Release;
    }

    private void SetNoise(int value)
    {
        Noise = value;
        _noiseOutput = ComputeNoiseOutput(value);
    }

    // Maps noise register bits 20, 18, 14, 11, 9, 5, 2, 0 to 12-bit waveform bits 11-4.
    private static int ComputeNoiseOutput(int noise) =>
        ((noise >> 9) & 0x800)
            | ((noise >> 8) & 0x400)
            | ((noise >> 5) & 0x200)
            | ((noise >> 3) & 0x100)
            | ((noise >> 2) & 0x080)
            | ((noise << 1) & 0x040)
            | ((noise << 3) & 0x020)
            | ((noise << 4) & 0x010);

    private static int KeepNoise(int noise, int output)
    {
        if ((output & 0x800) == 0) { noise &= ~(1 << 20); }
        if ((output & 0x400) == 0) { noise &= ~(1 << 18); }
        if ((output & 0x200) == 0) { noise &= ~(1 << 14); }
        if ((output & 0x100) == 0) { noise &= ~(1 << 11); }
        if ((output & 0x080) == 0) { noise &= ~(1 << 9); }
        if ((output & 0x040) == 0) { noise &= ~(1 << 5); }
        if ((output & 0x020) == 0) { noise &= ~(1 << 2); }
        if ((output & 0x010) == 0) { noise &= ~1; }
        return noise;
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
