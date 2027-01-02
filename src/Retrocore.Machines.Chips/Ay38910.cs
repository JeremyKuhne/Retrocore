// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Cycle-clocked AY-3-8910 digital tone, noise, envelope and parallel ports.
/// </summary>
/// <remarks>
///  <para>
///   Original implementation following the General Instrument February 1979 data manual.
///   Tone half-periods are 8 clocks; noise shifts every 16 clocks; a 16-step envelope ramp
///   takes 256 times its period. Zero tone/noise periods mean one; zero envelope means half
///   the period-one ramp. The DAC uses an ideal 3 dB ladder, not a measured analog model.
///   The MIT license of true-grue/ayumi was verified; no implementation is copied here.
///   <see href="https://archive.org/details/AY-3-8910-8912_Feb-1979">GI data manual</see>.
///  </para>
///  <para>
///   The YM2149 follows Yamaha's catalog LSI-2121492 (September 1992): the same registers and periods, with an envelope
///   of 32 steps, each 1.5 dB, in the ramp's same time. Its fixed levels 1 to 15 are the envelope's odd steps 3 to 31
///   (figure 1), and level 0 is silent. An envelope period of zero acts as one: the model's reading, as the catalog
///   says nothing of it. Its clock is taken with SEL high, undivided.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Ay38910
{
    // The noise register's turn: a 17-bit shift register whose feedback taps bits 0 and 3 runs through all 2^17 - 1
    // states but 0, which it never holds, before it repeats.
    private const int NoiseTurn = (1 << 17) - 1;

    private static readonly byte[] s_masks = [255, 15, 255, 15, 255, 15, 31, 255, 31, 31, 31, 255, 255, 15, 255, 255];
    private static readonly float[] s_levels = CreateLevels(steps: 16, exponent: 0.15f);
    private static readonly float[] s_ym2149Levels = CreateLevels(steps: 32, exponent: 0.075f);
    private static readonly float[] s_ym2149FixedLevels = CreateYm2149FixedLevels();
    private readonly byte[] _registers = new byte[16];
    private readonly int[] _toneCounters = new int[3];
    private readonly bool[] _tones = new bool[3];

    // The amplitudes of the fixed levels and of the envelope's steps, and the envelope's highest step.
    [NotState("The chip's")]
    private readonly float[] _fixedLevels;
    [NotState("The chip's")]
    private readonly float[] _envelopeLevels;
    private readonly int _envelopeTop;

    // The generator clocks an envelope step takes for each unit of its period.
    private readonly int _envelopeScale;
    private int _divider;
    private int _noiseCounter;
    private uint _noise;
    private int _envelopeCounter;
    private int _envelopeStep;
    private bool _envelopeRising;
    private bool _envelopeHolding;
    private int _address;
    private bool _outputDirty;
    private float _output;
    private int _toneOutputMask;
    private int _noiseOutputMask;
    private bool _envelopeAffectsOutput;

    /// <summary>
    ///  Creates a reset PSG.
    /// </summary>
    /// <param name="model">Which chip it is.</param>
    public Ay38910(Ay38910Model model = Ay38910Model.Ay38910)
    {
        bool ym2149 = model == Ay38910Model.Ym2149;
        _fixedLevels = ym2149 ? s_ym2149FixedLevels : s_levels;
        _envelopeLevels = ym2149 ? s_ym2149Levels : s_levels;
        _envelopeTop = _envelopeLevels.Length - 1;
        _envelopeScale = ym2149 ? 1 : 2;
        Reset();
    }

    /// <summary>
    ///  Gets the mono sum of three channels, normalized from zero to one.
    /// </summary>
    public float Output
    {
        get
        {
            if (!_outputDirty) { return _output; }
            float output = 0;
            for (int channel = 0; channel < 3; channel++) { output += ChannelLevel(channel); }
            _output = output / 3;
            _outputDirty = false;
            return _output;
        }
    }

    /// <summary>
    ///  Gets one channel's output, normalized from zero to one, for a machine that doesn't mix all three alike.
    /// </summary>
    /// <param name="channel">The channel, 0 for A to 2 for C.</param>
    /// <returns>The level.</returns>
    public float ChannelLevel(int channel)
    {
        int mixer = _registers[7];
        bool tone = _tones[channel] || (mixer & (1 << channel)) != 0;
        bool noise = (_noise & 1) != 0 || (mixer & (8 << channel)) != 0;
        if (!tone || !noise) { return 0; }
        int volume = _registers[8 + channel];
        return (volume & 16) == 0 ? _fixedLevels[volume & 15] : _envelopeLevels[_envelopeStep];
    }

    /// <summary>
    ///  Gets whether the channels' levels stay as they are until a register is written: each is off, or fixed with
    ///  neither its tone nor the noise let through.
    /// </summary>
    internal bool IsSteady => _toneOutputMask == 0 && _noiseOutputMask == 0 && !_envelopeAffectsOutput;

    /// <summary>
    ///  Gets the envelope's step, 0 to 15, or to 31 for a YM2149.
    /// </summary>
    internal int EnvelopeLevel => _envelopeStep;

    /// <summary>
    ///  Gets the 17-bit noise state for digital conformance checks.
    /// </summary>
    internal uint NoiseState => _noise;

    /// <summary>
    ///  Gets or sets the external port A pins.
    /// </summary>
    public byte PortAInput { get; set; } = 255;

    /// <summary>
    ///  Gets or sets the external port B pins.
    /// </summary>
    public byte PortBInput { get; set; } = 255;

    /// <summary>
    ///  Gets whether port A is an output: mixer bit 6.
    /// </summary>
    public bool PortAIsOutput => (_registers[7] & 64) != 0;

    /// <summary>
    ///  Gets port A pins, with mixer bit 6 selecting output when set.
    /// </summary>
    public byte PortA => PortAIsOutput ? _registers[14] : PortAInput;

    /// <summary>
    ///  Gets port B pins, with mixer bit 7 selecting output when set.
    /// </summary>
    public byte PortB => (_registers[7] & 128) != 0 ? _registers[15] : PortBInput;

    /// <summary>
    ///  Latches an address; a nonzero high nibble deselects the PSG.
    /// </summary>
    /// <param name="address">The bus address byte.</param>
    public void LatchAddress(byte address) => _address = address < 16 ? address : -1;

    /// <summary>
    ///  Reads the selected register or pulled-up bus when deselected, without side effects.
    /// </summary>
    /// <returns>The selected data or 255 when deselected.</returns>
    public byte Read() => _address switch
    {
        < 0 => 255,
        14 => PortA,
        15 => PortB,
        _ => _registers[_address]
    };

    /// <summary>
    ///  Writes the selected register, masking unused bits. Shape writes always restart the ramp.
    /// </summary>
    /// <param name="value">The bus data byte.</param>
    public void Write(byte value)
    {
        if (_address < 0)
        {
            return;
        }

        _registers[_address] = (byte)(value & s_masks[_address]);
        _outputDirty = true;
        if (_address is >= 7 and <= 10) { UpdateOutputMask(); }
        if (_address == 13)
        {
            _envelopeCounter = 0;
            _envelopeRising = (value & 4) != 0;
            _envelopeStep = _envelopeRising ? 0 : _envelopeTop;
            _envelopeHolding = false;
        }
    }

    /// <summary>
    ///  Advances one PSG input clock.
    /// </summary>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void Tick()
    {
        if (++_divider != 8)
        {
            return;
        }

        _divider = 0;
        TickGenerators();
    }

    /// <summary>
    ///  Passes input clocks strictly before the next tone, noise and envelope generator tick.
    /// </summary>
    /// <param name="most">The largest number of clocks to pass.</param>
    /// <returns>The number passed with the output unchanged.</returns>
    internal int PassQuiet(long most)
    {
        int clocks = (int)Math.Min(most, 7 - _divider);
        _divider += clocks;
        return clocks;
    }

    /// <summary>
    ///  Advances some PSG input clocks at once, as that many calls to <see cref="Tick"/> would: the tone counters
    ///  and their square waves in closed form, the noise register and the envelope a step at a time, skipping whole
    ///  turns of the noise register's cycle and of the envelope's repeating shapes.
    /// </summary>
    /// <param name="clocks">The clocks, zero or more.</param>
    public void Advance(long clocks)
    {
        long total = _divider + clocks;
        if (total < 8)
        {
            _divider = (int)total;
            return;
        }

        _divider = (int)(total % 8);
        long generations = total / 8;
        if (generations == 1)
        {
            TickGenerators();
            return;
        }

        for (int channel = 0; channel < 3; channel++)
        {
            int period = Math.Max(1, _registers[channel * 2] | (_registers[(channel * 2) + 1] << 8));
            long toggles = Count(ref _toneCounters[channel], period, generations);
            if ((toggles & 1) != 0) { _tones[channel] = !_tones[channel]; }
        }

        long shifts = Count(ref _noiseCounter, Math.Max(1, (int)_registers[6]) * 2, generations) % NoiseTurn;
        for (long shift = 0; shift < shifts; shift++)
        {
            uint feedback = (_noise ^ (_noise >> 3)) & 1;
            _noise = (_noise >> 1) | (feedback << 16);
        }

        int envelopePeriod = Math.Max(1, (_registers[11] | (_registers[12] << 8)) * _envelopeScale);
        long steps = Count(ref _envelopeCounter, envelopePeriod, generations);
        int ramp = _envelopeTop + 1;
        if (!_envelopeHolding && steps > 2 * ramp && (_registers[13] & 9) == 8)
        {
            // A shape that neither stops nor holds turns through its states every ramp, or two when it alternates,
            // from wherever it is.
            int turn = (_registers[13] & 2) != 0 ? 2 * ramp : ramp;
            steps = turn + (steps % turn);
        }

        for (long step = 0; step < steps && !_envelopeHolding; step++)
        {
            StepEnvelope();
        }

        _outputDirty = true;
    }

    // Counts a generator's counter through some generator clocks: it counts up each clock, and on reaching its period
    // goes back to 0 and fires; a counter already at or past its period, as a shorter period written leaves it, fires
    // on the next clock. Returns the times it fired.
    private static long Count(ref int counter, int period, long clocks)
    {
        long first = counter < period ? period - counter : 1;
        if (clocks < first)
        {
            counter += (int)clocks;
            return 0;
        }

        long after = clocks - first;
        counter = (int)(after % period);
        return 1 + (after / period);
    }

    // Keep the seven divider-only clocks small enough to inline into the card tick.
    [MethodImpl(MethodImplOptions.NoInlining)]
    private void TickGenerators()
    {
        for (int channel = 0; channel < 3; channel++)
        {
            int period = _registers[channel * 2] | (_registers[(channel * 2) + 1] << 8);
            if (++_toneCounters[channel] >= Math.Max(1, period))
            {
                _toneCounters[channel] = 0;
                _tones[channel] = !_tones[channel];
                if ((_toneOutputMask & (1 << channel)) != 0) { _outputDirty = true; }
            }
        }

        if (++_noiseCounter >= Math.Max(1, (int)_registers[6]) * 2)
        {
            _noiseCounter = 0;
            uint previous = _noise;
            uint feedback = (_noise ^ (_noise >> 3)) & 1;
            _noise = (_noise >> 1) | (feedback << 16);
            if (_noiseOutputMask != 0 && ((_noise ^ previous) & 1) != 0) { _outputDirty = true; }
        }

        int envelopePeriod = _registers[11] | (_registers[12] << 8);
        if (++_envelopeCounter >= Math.Max(1, envelopePeriod * _envelopeScale))
        {
            _envelopeCounter = 0;
            int previous = _envelopeStep;
            StepEnvelope();
            if (_envelopeAffectsOutput && previous != _envelopeStep) { _outputDirty = true; }
        }
    }

    /// <summary>
    ///  Resets registers, counters and output, and deselects the PSG. External port levels remain caller-owned.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The data manual doesn't say what RESET does to the latched address. Tom Charlesworth's mb-audit, which passes on
    ///   real Mockingboards, finds no register changed by a byte written after RESET without a new address.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        Array.Clear(_registers);
        Array.Clear(_toneCounters);
        Array.Clear(_tones);
        _divider = _noiseCounter = _envelopeCounter = 0;
        _noise = 1;
        _address = -1;
        _envelopeStep = _envelopeTop;
        _envelopeRising = _envelopeHolding = false;
        _outputDirty = true;
        _toneOutputMask = _noiseOutputMask = 0;
        _envelopeAffectsOutput = false;
    }

    private void UpdateOutputMask()
    {
        int audible = 0;
        for (int channel = 0; channel < 3; channel++)
        {
            if (_registers[8 + channel] != 0) { audible |= 1 << channel; }
        }

        _toneOutputMask = audible & ~_registers[7];
        _noiseOutputMask = audible & ~(_registers[7] >> 3);
        _envelopeAffectsOutput = ((_registers[8] | _registers[9] | _registers[10]) & 16) != 0;
    }

    private void StepEnvelope()
    {
        if (_envelopeHolding)
        {
            return;
        }

        int next = _envelopeStep + (_envelopeRising ? 1 : -1);
        if (next >= 0 && next <= _envelopeTop)
        {
            _envelopeStep = next;
            return;
        }

        int shape = _registers[13];
        if ((shape & 8) == 0)
        {
            _envelopeStep = 0;
            _envelopeHolding = true;
            return;
        }

        if ((shape & 2) != 0)
        {
            _envelopeRising = !_envelopeRising;
        }

        if ((shape & 1) != 0)
        {
            _envelopeHolding = true;
            _envelopeStep = _envelopeRising ? _envelopeTop : 0;
        }
        else
        {
            _envelopeStep = _envelopeRising ? 0 : _envelopeTop;
        }
    }

    // A ladder of steps up to 1, with step 0 silent. A step's power of ten is its decibels over 20.
    private static float[] CreateLevels(int steps, float exponent)
    {
        float[] levels = new float[steps];
        for (int i = 1; i < levels.Length; i++)
        {
            levels[i] = MathF.Pow(10, (i + 1 - steps) * exponent);
        }

        return levels;
    }

    private static float[] CreateYm2149FixedLevels()
    {
        float[] levels = new float[16];
        for (int i = 1; i < levels.Length; i++)
        {
            levels[i] = s_ym2149Levels[(2 * i) + 1];
        }

        return levels;
    }
}
