// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The SID, the 6581 or 8580 Sound Interface Device of the 64 and 128: three voices of four waveforms with envelopes,
///  ring modulation and sync, a multimode filter, a volume, and two paddle inputs.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="Tick"/> is one φ2 cycle. The three voices' oscillators run first, then each voice whose SYNC bit is
///   set resets as the voice before it (voice 1's is voice 3) reaches its accumulator's bit 23, each decided from the
///   cycle's rises, a voice so reset making none of its own (when all three would, the
///   rule has no answer and none resets); then waveforms selected together change what they come from, the envelopes
///   run, the paddles and the sound follow, and last a write of the cycle reaches its register, so the cycle it is
///   written in runs on the old values, as on the netlist. A voice's ring modulator takes the same voice before it, from the level of its bit 23. See
///   <see cref="SidVoice"/> for the waveforms and envelopes, written from the 6581's data sheet and checked, on voice 3,
///   against perfect6581's simulation of its netlist.
///  </para>
///  <para>
///   The registers, at <c>$D400</c> on the 64, every 32 bytes. Each voice has seven, voice 1 at 0, voice 2 at 7 and voice
///   3 at 14: the frequency's low and high bytes, the pulse width's low byte and high four bits, the control register,
///   attack and decay, and sustain and release. 21 and 22: the filter's cutoff, three bits then eight. 23: the
///   resonance in bits 4-7, and which voices (bits 0-2) and the external input (bit 3, not modelled: the 64 brings it to its audio
///   and video port) go through the filter. 24: bit 7
///   turns voice 3 off unless it is filtered, bits 4-6 choose the low-pass, band-pass and high-pass outputs, and bits
///   0-3 are the volume. They are written only: 25 and 26 read the paddles, 27 (OSC3) voice 3's waveform's top eight
///   bits and 28 (ENV3) its envelope, and every other register reads the last byte on the chip's data lines, written
///   or read, which fades to 0 as they discharge: after <c>$2000</c> cycles on the 6581 and <c>$A2000</c> on the 8580,
///   commonly measured figures that are provisional, as is the fade's being all at once rather than a bit at a time.
///  </para>
///  <para>
///   The paddles are read every 512 cycles: each register then takes the value its input has.
///  </para>
///  <para>
///   The sound is each voice's waveform times its envelope, those the filter takes summed through a state-variable
///   filter (two integrators, run each cycle while a sink listens, and idle otherwise, as nothing a program reads
///   depends on it), and the result scaled by the volume. Mahoney's measurements of the output's level ("Technical
///   Details of New and Improved 8-bit Samples", 2014) show both models' low-pass and high-pass outputs inverted
///   against the voices that go past the filter; an integrator inverts too, so the band-pass output between them is
///   taken not to be.
///  </para>
///  <para>
///   Each model's cutoff curve and resonance were fitted to recordings of tunes on real chips, an 8580R5 and a 6581R4
///   (the Stone Oakvalley SOASC collection), by running the same tunes here. The 8580's cutoff is a straight line from
///   90 Hz, 6.3 Hz a step, and its damping (1/Q) halves every 10 steps of the resonance, from 1.2. The 6581's starts
///   at 240 Hz and stays under 300 Hz up to step 880; its rise over 240 Hz doubles every 130 steps, levelling off at
///   10 kHz. It also rises with the signal, a full voice across an integrator counting as 400 steps more, which is how
///   that filter distorts: its resistors are transistors. Its damping falls evenly with the resonance, from 1.3 to
///   0.66. Other 6581s differ a lot: a 6581R2 in the same collection reaches the same cutoffs several hundred steps
///   earlier.
///  </para>
///  <para>
///   Each of the 6581's voices also has a DC level, which goes with it through the filter or past it and which the
///   volume scales, so writing the volume alone makes a sound, as programs that play samples on it rely on. Its size
///   is from the output voltages listed in C=Hacking 20. Waveforms selected together are mostly the AND of their
///   parts. Their real mixes, the DACs' non-linearity and the 8580's small DC level are approximations not checked
///   against the chip (docs/backlog/Commodore.md).
///  </para>
/// </remarks>
public sealed class Sid
{
    // How long the data lines hold a written byte for a read of a write-only register, in cycles.
    private const int BusValueCycles6581 = 0x2000;
    private const int BusValueCycles8580 = 0xA2000;

    // A voice's DC level at rest, in units of a full voice's amplitude. C=Hacking 20's 6581 stands at 5.43 V with no
    // voice and 0.26 V higher with one at rest, and a full pulse swings 0.525 V either way, highest when it is $000.
    private const float RestLevel6581 = -0.5f;

    // No measurement of the 8580's was found: a level small enough that its volume alone is barely heard.
    private const float RestLevel8580 = -0.007f;

    // The waveform level that the envelope doesn't move. The middle of that 6581's full pulse is 0.385 V above no
    // voice, not 0.26 V, so the envelope takes the DC level a quarter of a full voice's amplitude further.
    private const int WaveformCentre6581 = 0x800 + 0x1EC;
    private const int WaveformCentre8580 = 0x800;

    // How many steps of the cutoff register a full voice across an integrator of the 6581's filter adds.
    private const float CutoffStepsPerVoice = 400;
    private const float VoiceScale = 1f / (2048f * 255f);
    private const float VolumeScale = 1f / (15f * 3f);

    private readonly SidVoice _voice1;
    private readonly SidVoice _voice2;
    private readonly SidVoice _voice3;
    private readonly PcmIntegrator _pcm;
    private readonly double _cpuHertz;
    private readonly int _busValueCycles;
    private readonly float _restLevel;
    private readonly int _waveformCentre;

    // The 6581's integrators' gain a cycle for each step of the cutoff, with room above the register's range for what
    // the signal adds; the curve is level long before the end. The 8580's is the same for any signal, and has no table.
    private readonly float[]? _cutoffGains;
    private int _cutoff;
    private byte _resonanceRouting;
    private byte _modeVolume;
    private byte _busValue;
    private int _busValueAge;
    private int _potCycle;

    // The cycles given but not run yet, and how many can wait: the paddles are read, or a block of samples goes to the
    // sink, on the one after those.
    private int _owed;
    private int _mostOwed = 511;
    private int _untilPaddles = 511;
    private int _pendingRegister = -1;
    private byte _pendingValue;
    // The voices whose control register sets SYNC, those whose waveforms change what they come from, and those that
    // select no waveform and hold one, a bit each.
    private int _syncVoices;
    private int _writingVoices;
    private int _heldVoices;
    private byte _potX = 0xFF;
    private byte _potY = 0xFF;
    // The DC level at rest of the voices that go through the filter, and of those that go past it and are heard.
    private float _filterRest;
    private float _directRest;

    // The integrators' levels. The low-pass one leaves out _filterRest, which is added to the output, so both fade to 0
    // after a sound.
    private float _lowPass;
    private float _bandPass;

    // What each integrator takes of its input a cycle. The 6581's follow the signal, looked up every eighth cycle the
    // filter runs, about 125,000 times a second.
    private float _bandPassGain;
    private float _lowPassGain;
    private int _gainCycle;
    private float _damping;

    /// <summary>
    ///  Creates a chip at reset.
    /// </summary>
    /// <param name="model">The 6581 or the 8580.</param>
    /// <param name="cpuHertz">The φ2 clock in hertz.</param>
    /// <param name="sampleRate">The sound's sample rate in hertz.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  The clock is not positive, or the sample rate is above it.
    /// </exception>
    public Sid(SidModel model, double cpuHertz, int sampleRate = 48000)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(cpuHertz);
        Model = model;
        _voice1 = new(model);
        _voice2 = new(model);
        _voice3 = new(model);
        _cpuHertz = cpuHertz;
        _busValueCycles = model == SidModel.Mos6581 ? BusValueCycles6581 : BusValueCycles8580;
        _restLevel = model == SidModel.Mos6581 ? RestLevel6581 : RestLevel8580;
        _waveformCentre = model == SidModel.Mos6581 ? WaveformCentre6581 : WaveformCentre8580;
        if (model == SidModel.Mos6581)
        {
            _cutoffGains = new float[4096];
            for (int step = 0; step < _cutoffGains.Length; step++)
            {
                double rise = 350 * Math.Pow(2, (step - 1216) / 130.0);
                _cutoffGains[step] = IntegratorGain(240 + (rise / (1 + (rise / 10000))));
            }
        }

        _pcm = new(sampleRate, ClockRate.FromHertz((int)Math.Round(cpuHertz)));
        UpdateFilter();
        UpdateRest();
    }

    /// <summary>
    ///  Gets the chip.
    /// </summary>
    public SidModel Model { get; }

    /// <summary>
    ///  Gets a write-only register's value as the chip holds it, which a read does not show: a voice's frequency,
    ///  pulse width, control and envelope (<c>$00-$14</c>), the filter's cutoff, resonance and routing, and the mode
    ///  and volume (<c>$15-$18</c>). A write reaches its register after the next <see cref="Tick"/>, so it shows from
    ///  then. The read-only registers (<c>$19-$1C</c>) read as <see cref="Peek"/> does.
    /// </summary>
    /// <param name="register">The register; the low five bits are decoded.</param>
    /// <returns>Its value.</returns>
    public byte Written(int register)
    {
        CatchUp();
        register &= 0x1F;
        if (register < 21)
        {
            SidVoice voice = Voice(register / 7);
            return (register % 7) switch
            {
                0 => (byte)voice.Frequency,
                1 => (byte)(voice.Frequency >> 8),
                2 => (byte)voice.PulseWidth,
                3 => (byte)(voice.PulseWidth >> 8),
                4 => voice.Control,
                5 => voice.AttackDecay,
                _ => voice.SustainRelease
            };
        }

        return register switch
        {
            21 => (byte)(_cutoff & 7),
            22 => (byte)(_cutoff >> 3),
            23 => _resonanceRouting,
            24 => _modeVolume,
            _ => Peek(register)
        };
    }

    /// <summary>
    ///  Gets or sets the X paddle's position, 0-255, which POTX takes every 512 cycles; with none connected it reads
    ///  <c>$FF</c>.
    /// </summary>
    public byte PaddleX { get; set; } = 0xFF;

    /// <summary>
    ///  Gets whether the next <see cref="Tick"/> reads the paddles, so a machine can route them to the chip just
    ///  before.
    /// </summary>
    public bool ReadsPaddlesNext => _owed == _untilPaddles;

    /// <summary>
    ///  Gets or sets the Y paddle's position, which POTY takes every 512 cycles.
    /// </summary>
    public byte PaddleY { get; set; } = 0xFF;

    /// <summary>
    ///  Gets the sound's sample rate in hertz.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets or sets where the sound's samples go; null turns sound off, and the filter then idles.
    /// </summary>
    public IAudioSink? AudioSink
    {
        get => _pcm.Sink;
        set
        {
            CatchUp();
            _pcm.Sink = value;
            FindDeadlines();
        }
    }

    /// <summary>
    ///  Reads a register; a read of OSC3, ENV3 or a paddle leaves its value on the data lines, where a read of a
    ///  write-only register finds it.
    /// </summary>
    /// <param name="register">The register; the low five bits are decoded.</param>
    /// <returns>Its value.</returns>
    public byte Read(int register)
    {
        CatchUp();
        ApplyWrite();
        byte value = Peek(register);
        if ((register & 0x1F) is >= 0x19 and <= 0x1C)
        {
            _busValue = value;
            _busValueAge = 0;
        }

        return value;
    }

    /// <summary>
    ///  Reads a register without a read's side effects, after the cycles that wait. A pending write, which the 64 never
    ///  leaves for a debugger, has not yet reached its register, which <see cref="Read"/> applies first, but its byte is
    ///  already on the data lines, which the write-only registers read.
    /// </summary>
    /// <param name="register">The register; the low five bits are decoded.</param>
    /// <returns>Its value.</returns>
    public byte Peek(int register)
    {
        CatchUp();
        return (register & 0x1F) switch
        {
            0x19 => _potX,
            0x1A => _potY,
            0x1B => (byte)(ReadWaveform() >> 4),
            0x1C => (byte)_voice3.Envelope,
            _ => _busValue
        };
    }

    private int ReadWaveform() => _voice3.ReadWaveform(
        _voice2,
        SyncsVoiceThreeNext(),
        _voice2.Syncs && _voice1.RisesNext && !(_voice1.Syncs && _voice3.RisesNext));

    // Whether next cycle's sync resets voice 3, by the rule RunCycle applies: not when voice 2 is itself reset.
    private bool SyncsVoiceThreeNext()
    {
        bool second = _voice2.Syncs && _voice1.RisesNext;
        return _voice3.Syncs && _voice2.RisesNext && !second;
    }

    /// <summary>
    ///  Writes a register: the byte is on the data lines at once, and reaches the register at the end of the next
    ///  <see cref="Tick"/>, or at the next read or write if one comes first.
    /// </summary>
    /// <param name="register">The register; the low five bits are decoded.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        CatchUp();
        ApplyWrite();
        _busValue = value;
        _busValueAge = 0;
        _pendingRegister = register & 0x1F;
        _pendingValue = value;
    }

    // A write reaches the registers after the cycle's clock, so the cycle it is written in runs on the old values; a
    // read or another write before the next tick, which the 64 never makes, takes it at once.
    private void ApplyWrite()
    {
        if (_pendingRegister < 0)
        {
            return;
        }

        int register = _pendingRegister;
        byte value = _pendingValue;
        _pendingRegister = -1;
        if (register < 21)
        {
            int voiceIndex = register / 7;
            SidVoice voice = Voice(voiceIndex);
            switch (register % 7)
            {
                case 0:
                    voice.Frequency = (voice.Frequency & 0xFF00) | value;
                    break;
                case 1:
                    voice.Frequency = (voice.Frequency & 0xFF) | (value << 8);
                    break;
                case 2:
                    voice.PulseWidth = (voice.PulseWidth & 0xF00) | value;
                    break;
                case 3:
                    voice.PulseWidth = (voice.PulseWidth & 0xFF) | ((value & 0x0F) << 8);
                    break;
                case 4:
                    voice.WriteControl(value, RingSource(voiceIndex));
                    int bit = 1 << voiceIndex;
                    _syncVoices = (_syncVoices & ~bit) | ((value & 2) != 0 ? bit : 0);
                    _writingVoices = (_writingVoices & ~bit) | (WritesBack(value) ? bit : 0);
                    _heldVoices = (_heldVoices & ~bit) | (value < 0x10 ? bit : 0);
                    break;
                case 5:
                    voice.AttackDecay = value;
                    break;
                default:
                    voice.SustainRelease = value;
                    break;
            }

            return;
        }

        switch (register)
        {
            case 21:
                _cutoff = (_cutoff & 0x7F8) | (value & 7);
                UpdateFilter();
                break;
            case 22:
                _cutoff = (_cutoff & 7) | (value << 3);
                UpdateFilter();
                break;
            case 23:
                _resonanceRouting = value;
                UpdateFilter();
                UpdateRest();
                break;
            case 24:
                _modeVolume = value;
                UpdateRest();
                break;
        }
    }

    /// <summary>
    ///  Runs one cycle: the oscillators, sync, the envelopes, the paddles and the sound, then the cycle's write. It
    ///  waits, with those before it, until something looks at the chip, the paddles are read or a block of samples is full.
    /// </summary>
    public void Tick()
    {
        if (++_owed > _mostOwed) { CatchUp(); }
    }

    /// <summary>
    ///  Clocks one cycle through everything at once, for tests to compare with cycles that wait.
    /// </summary>
    internal void TickAtOnce()
    {
        CatchUp();
        try { RunCycle(); }
        finally { FindDeadlines(); }
    }

    // The paddles are read on the last of 512 cycles, and a full block goes to the sink in the cycle that fills it.
    private void FindDeadlines()
    {
        _untilPaddles = 511 - _potCycle;
        _mostOwed = (int)Math.Min(_untilPaddles, _pcm.TicksUntilFlush - 1);
    }

    // Runs the cycles owed.
    private void CatchUp()
    {
        int cycles = _owed;
        if (cycles == 0) { return; }
        _owed = 0;

        // The cycle a deadline is on comes last and is run in full, so a sink that looks at the chip, writes to it or
        // throws finds it whole.
        int last = cycles > _mostOwed ? 1 : 0;
        try
        {
            while (cycles > 0)
            {
                // Up to a cycle on which an envelope does more than count or a waveform held fades, unless SYNC or a
                // combined waveform changes an oscillator or its noise. A write reaches the registers at the end of the
                // first cycle after it.
                int quiet = (_syncVoices | _writingVoices) != 0 || _pendingRegister >= 0
                    ? 0
                    : Math.Min(
                        cycles - last,
                        Math.Min(_voice1.QuietCycles, Math.Min(_voice2.QuietCycles, _voice3.QuietCycles)));

                if (_heldVoices != 0)
                {
                    quiet = Math.Min(
                        quiet,
                        Math.Min(_voice1.CyclesUntilFade, Math.Min(_voice2.CyclesUntilFade, _voice3.CyclesUntilFade)));
                }

                if (quiet == 0)
                {
                    cycles--;
                    RunCycle();
                    continue;
                }

                RunQuiet(quiet);
                cycles -= quiet;
            }
        }
        finally
        {
            FindDeadlines();
        }
    }

    /// <summary>
    ///  Gets whether the filter holds nothing of a sound, so that with every envelope at 0 the output is a constant.
    /// </summary>
    internal bool FilterAtRest => _lowPass == 0f && _bandPass == 0f;

    private void RunQuiet(int cycles)
    {
        SidVoice one = _voice1;
        SidVoice two = _voice2;
        SidVoice three = _voice3;
        bool silent = (one.Envelope | two.Envelope | three.Envelope) == 0 && FilterAtRest;
        if (!_pcm.Listening || silent)
        {
            one.AdvanceOscillator(cycles);
            two.AdvanceOscillator(cycles);
            three.AdvanceOscillator(cycles);
            _pcm.Advance(cycles, _pcm.Listening ? Mix() : 0);
        }
        else
        {
            for (int cycle = 0; cycle < cycles; cycle++)
            {
                one.ClockOscillator();
                two.ClockOscillator();
                three.ClockOscillator();
                _pcm.Tick(Mix());
            }
        }

        one.AdvanceEnvelope(cycles);
        two.AdvanceEnvelope(cycles);
        three.AdvanceEnvelope(cycles);
        if (_heldVoices != 0)
        {
            FadeHeld(cycles);
        }

        _potCycle += cycles;
        if (_busValueAge < _busValueCycles && (_busValueAge += cycles) >= _busValueCycles)
        {
            _busValueAge = _busValueCycles;
            _busValue = 0;
        }
    }

    // Whether a voice so controlled runs a cycle at a time, as its waveform changes what it comes from: each cycle by
    // the voice's two WriteBack methods, or, for noise with the pulse, as the noise shifts.
    private bool WritesBack(byte control) =>
        control > 0x8F || (Model == SidModel.Mos6581 && (control & 0x20) != 0 && (control & 0x50) != 0);

    private void FadeHeld(int cycles)
    {
        for (int voice = 0; voice < 3; voice++)
        {
            int bit = 1 << voice;
            if ((_heldVoices & bit) != 0 && !Voice(voice).FadeHeld(cycles))
            {
                _heldVoices &= ~bit;
            }
        }
    }

    private void RunCycle()
    {
        SidVoice one = _voice1;
        SidVoice two = _voice2;
        SidVoice three = _voice3;
        one.ClockOscillator();
        two.ClockOscillator();
        three.ClockOscillator();

        // Each voice syncs from the cycle's rises; a voice reset by its own sync makes no rise for the next. Most
        // tunes set no SYNC and no two waveforms together, so both passes wait for a voice in the masks.
        if (_syncVoices != 0)
        {
            bool first = (_syncVoices & 1) != 0 && three.MsbRose;
            bool second = (_syncVoices & 2) != 0 && one.MsbRose;
            bool third = (_syncVoices & 4) != 0 && two.MsbRose;
            if (first && !third)
            {
                one.ResetBySync();
            }

            if (second && !first)
            {
                two.ResetBySync();
            }

            if (third && !second)
            {
                three.ResetBySync();
            }
        }

        if (_writingVoices != 0)
        {
            one.WriteBackTopBit(three);
            two.WriteBackTopBit(one);
            three.WriteBackTopBit(two);
            one.WriteBackNoise(three);
            two.WriteBackNoise(one);
            three.WriteBackNoise(two);
        }

        one.ClockEnvelope();
        two.ClockEnvelope();
        three.ClockEnvelope();
        if (_heldVoices != 0)
        {
            FadeHeld(1);
        }

        if (_busValueAge < _busValueCycles && ++_busValueAge == _busValueCycles)
        {
            _busValue = 0;
        }

        if (++_potCycle == 512)
        {
            _potCycle = 0;
            _potX = PaddleX;
            _potY = PaddleY;
        }

        // Without a sink the integrator only counts the cycle, so a sink attached later starts in phase.
        _pcm.Tick(_pcm.Listening ? Mix() : 0);
        ApplyWrite();
    }

    /// <summary>
    ///  Sends the sink the samples made so far that a full block has not yet carried.
    /// </summary>
    public void FlushAudio()
    {
        CatchUp();
        try { _pcm.Flush(); }
        finally { FindDeadlines(); }
    }

    /// <summary>
    ///  Puts the chip as its RES line leaves it: the registers clear, the voices silent and the filter empty.
    /// </summary>
    public void Reset()
    {
        CatchUp();
        _voice1.Reset();
        _voice2.Reset();
        _voice3.Reset();

        _cutoff = 0;
        _resonanceRouting = _modeVolume = _busValue = 0;
        _busValueAge = _busValueCycles;
        _potCycle = 0;
        FindDeadlines();
        _pendingRegister = -1;
        _pendingValue = 0;
        _syncVoices = _writingVoices = _heldVoices = 0;
        _potX = _potY = 0xFF;
        UpdateFilter();
        UpdateRest();
        _lowPass = _bandPass = 0;
        _gainCycle = 0;
    }

    // One cycle's level: each voice's waveform times its envelope, over its DC level; the filtered ones through the
    // filter and the modes chosen; the rest added straight; all times the volume.
    private float Mix()
    {
        float filterInput = 0;
        float direct = _directRest;
        byte routing = _resonanceRouting;
        byte modeVolume = _modeVolume;
        int centre = _waveformCentre;

        int env1 = _voice1.Envelope;
        if (env1 != 0)
        {
            float level1 = (_voice1.Waveform(_voice3) - centre) * env1 * VoiceScale;
            if ((routing & 1) != 0) { filterInput += level1; }
            else { direct += level1; }
        }

        int env2 = _voice2.Envelope;
        if (env2 != 0)
        {
            float level2 = (_voice2.Waveform(_voice1) - centre) * env2 * VoiceScale;
            if ((routing & 2) != 0) { filterInput += level2; }
            else { direct += level2; }
        }

        int env3 = _voice3.Envelope;
        if (env3 != 0)
        {
            if ((routing & 4) != 0)
            {
                filterInput += (_voice3.Waveform(_voice2) - centre) * env3 * VoiceScale;
            }
            else if ((modeVolume & 0x80) == 0)
            {
                direct += (_voice3.Waveform(_voice2) - centre) * env3 * VoiceScale;
            }
        }

        float filtered = 0;
        if (filterInput != 0f || _lowPass != 0f || _bandPass != 0f)
        {
            float highPass = filterInput - _lowPass - (_damping * _bandPass);
            if (_cutoffGains is { } gains && (++_gainCycle & 7) == 0)
            {
                _bandPassGain = GainAt(gains, highPass);
                _lowPassGain = GainAt(gains, _bandPass);
            }

            _bandPass += _bandPassGain * highPass;
            _lowPass += _lowPassGain * _bandPass;

            // States decaying after a sound would sink into subnormals, slow to compute with; they are silence. The
            // low-pass one goes at a higher level: one too small to move the band-pass one off 0 would take seconds to
            // fade.
            if (MathF.Abs(_bandPass) < 1e-20f)
            {
                _bandPass = 0;
            }

            if (MathF.Abs(_lowPass) < 1e-16f)
            {
                _lowPass = 0;
            }

            if ((modeVolume & 0x20) != 0)
            {
                filtered += _bandPass;
            }

            if ((modeVolume & 0x40) != 0)
            {
                filtered -= highPass;
            }
        }

        if ((modeVolume & 0x10) != 0)
        {
            filtered -= _lowPass + _filterRest;
        }

        return (direct + filtered) * (modeVolume & 15) * VolumeScale;
    }

    // The 6581's integrator's gain with the level across it.
    private float GainAt(float[] gains, float level) =>
        gains[Math.Min(_cutoff + (int)(MathF.Abs(level) * CutoffStepsPerVoice), gains.Length - 1)];

    private SidVoice Voice(int index) => index switch
    {
        0 => _voice1,
        1 => _voice2,
        _ => _voice3
    };

    private SidVoice RingSource(int index) => index switch
    {
        0 => _voice3,
        1 => _voice1,
        _ => _voice2
    };

    // Finds the DC levels after a write of the routing or of voice 3's OFF bit. The low-pass integrator keeps its level,
    // so a voice's DC level moves to and from the filter with a sound.
    private void UpdateRest()
    {
        float filterRest = BitOperations.PopCount((uint)_resonanceRouting & 7) * _restLevel;
        _lowPass += _filterRest - filterRest;
        _filterRest = filterRest;
        int muted = (_modeVolume & 0x80) != 0 ? 4 : 0;
        _directRest = BitOperations.PopCount((uint)~(_resonanceRouting | muted) & 7) * _restLevel;
    }

    private float IntegratorGain(double cutoff) => (float)(2 * Math.Sin(Math.PI * cutoff / _cpuHertz));

    private void UpdateFilter()
    {
        int resonance = _resonanceRouting >> 4;
        if (_cutoffGains is { } gains)
        {
            _damping = 1.3f - (resonance * (0.64f / 15));
            _bandPassGain = _lowPassGain = gains[_cutoff];
            return;
        }

        _bandPassGain = _lowPassGain = IntegratorGain(90 + (_cutoff * 6.3));
        _damping = (float)(1.2 * Math.Pow(2, resonance / -10.0));
    }
}
