// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Yamaha's YM2151, the OPM: eight channels of four-slot FM sound in stereo, with noise, a low frequency oscillator
///  and two timers, and the YM3012 converter it feeds. It is the sound chip of the FM unit of Yamaha's CX5M.
/// </summary>
/// <remarks>
///  <para>
///   Made from Yamaha's <i>YM2151 User Manual</i>. The chip makes a sample every 64 clocks, 55,930 a second at 3.58
///   MHz. A channel's slots are M1, C1, M2 and C2 in the order they are worked out, and one of eight connections says
///   which bend another's wave and which are heard. The registers have them in the order M1, M2, C1 and C2.
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$01</c> bit 1 holds the low frequency oscillator at its start.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$08</c> is a channel (bits 0 to 2) and which of its slots' keys are down (bits 3 to 6: M1, C1, M2, C2).
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$0F</c> makes the last slot noise (bit 7), and has the noise's frequency.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$10</c>-<c>$12</c> are the timers' values, and <c>$14</c> runs them.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$18</c>, <c>$19</c> and <c>$1B</c> are the low frequency oscillator's speed, depths and wave. <c>$1B</c> also
///     has the two output pins (bits 6 and 7).
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$20</c>-<c>$3F</c> are the channels': outputs, feedback and connection; key code; key fraction; and how much
///     the oscillator moves them.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$40</c>-<c>$FF</c> are the slots': detune and multiple; level; key scale and attack; first decay; second
///     detune and decay; and first decay level and release.
///    </description>
///   </item>
///  </list>
///  <para>
///   The envelopes' times are the manual's figure 2.11's, except that the two fastest attacks take none. What the
///   manual leaves out is from Aaron Giles's ymfm (BSD-3-Clause), which THIRD-PARTY-NOTICES lists. Some things differ
///   from the manual, and are the chip's as ymfm has them: the strongest vibrato is 800 cents rather than 700; the
///   first detune stops growing in octave 7's last notes, where figure 2.6 goes on; a higher noise frequency register
///   is a higher frequency, where the manual divides by it; and the noise itself runs at one speed and is only looked
///   at as often as that register says.
///  </para>
///  <para>
///   The other test bits aren't modeled, and a write takes at once, though the busy flag shows for the 68 clocks the
///   chip needs.
///  </para>
/// </remarks>
public sealed partial class Ym2151
{
    /// <summary>
    ///  The channels.
    /// </summary>
    public const int Channels = 8;

    /// <summary>
    ///  The clocks a sample takes.
    /// </summary>
    public const int ClocksPerSample = 64;

    private const int Slots = 4 * Channels;
    private const int Silent = 0x3FF;
    private const int BusyClocks = 68;

    // The parts of an octave: 12 notes of 64.
    private const int NoteParts = 64;
    private const int OctaveParts = 12 * NoteParts;

    private const int TestRegister = 0x01;
    private const int KeyRegister = 0x08;
    private const int NoiseRegister = 0x0F;
    private const int TimerARegister = 0x10;
    private const int TimerBRegister = 0x12;
    private const int TimerRegister = 0x14;
    private const int SpeedRegister = 0x18;
    private const int DepthRegister = 0x19;
    private const int WaveRegister = 0x1B;
    private const int ConnectionRegister = 0x20;
    private const int KeyCodeRegister = 0x28;
    private const int KeyFractionRegister = 0x30;
    private const int SensitivityRegister = 0x38;
    private const int MultipleRegister = 0x40;
    private const int LevelRegister = 0x60;
    private const int AttackRegister = 0x80;
    private const int FirstDecayRegister = 0xA0;
    private const int SecondDecayRegister = 0xC0;
    private const int ReleaseRegister = 0xE0;

    // The slots' places in the registers, in eights.
    private const int M1 = 0;
    private const int M2 = 8;
    private const int C1 = 16;
    private const int C2 = 24;

    // How far a phase moves in a sample for each note of octave 2, from C sharp. Key code $2A, A, is 110 Hz.
    private static readonly int[] s_notes = [1299, 1376, 1458, 1545, 1637, 1734, 1837, 1946, 2062, 2185, 2315, 2452];

    // How much each part of an octave adds to the next one's step, a note to a line. The chip works out the parts
    // between two notes roughly, up to 3 cents from the tuning.
    private static readonly string[] s_rises =
    [
        "1111111211121112111111121112111211111112111211121112111211121112",
        "1112111211121112111211121112111211121112121112121112111211121113",
        "1112111212111212111211121211121311121212111212121112121211121212",
        "1112121211121212111212121112121311121212121211131112121212121114",
        "1112121212121113121212121212121312121212121212121212121212121213",
        "1212121221212122121212122121212312122122121221221212212212122122",
        "1212212212122123121221222122121312122122212212131222122212221222",
        "1222122212221223122212221222122212221222221222131222221312222213",
        "1222221312222213122222131222221312222213221312231222221322131224",
        "1222221322131223222131322221313322213132222131322221313222213134",
        "2221313222213133222131322221313422213132222331332221313222233133",
        "2221313222233134222131322223313422213132222331352221313222233135"
    ];

    // How far a phase moves in a sample for each part of octave 7.
    private static readonly int[] s_steps = MakeSteps();

    private readonly byte[] _registers = new byte[0x100];
    private readonly Slot[] _slots = new Slot[Slots];

    // Each channel's M1's last two outputs, which it feeds back into itself.
    private readonly int[] _last = new int[Channels];
    private readonly int[] _beforeLast = new int[Channels];
    private int _address;
    private int _clocks;
    private int _busy;
    private int _envelopeSamples;
    private int _envelopeSteps;
    private int _oscillator;
    private int _oscillatorNoise;
    private int _noise;
    private int _noiseSteps;
    private bool _noiseIsHigh;
    private int _phaseDepth;
    private int _samples;
    private int _timerA;
    private int _timerB;
    private int _flags;
    private bool _keysByTimer;

    // Whether every slot has faded out with its key up, so that nothing is heard until a key goes down, which starts the
    // slot's wave again.
    private bool _isSilent;

    /// <summary>
    ///  Creates the chip.
    /// </summary>
    public Ym2151() => Reset();

    // DT1 1 to 3 by the key code's top 5 bits, in the phase's steps of 0.0533 Hz: figure 2.6, but for 1's last two
    // and 2's last three.
    private static ReadOnlySpan<byte> Detune1 =>
    [
        0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 6, 6, 7, 8, 8, 8, 8,
        1, 1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 6, 6, 7, 8, 8, 9, 10, 11, 12, 13, 14, 16, 16, 16, 16,
        2, 2, 2, 2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 6, 6, 7, 8, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 20, 22, 22, 22, 22
    ];

    // Figure 2.7's 0, 600, 781 and 950 cents, in parts of an octave.
    private static ReadOnlySpan<ushort> Detune2 => [0, 384, 500, 608];

    // Which of eight turns take an envelope's step, for a rate's low 2 bits: 4 to 7 of them.
    private static ReadOnlySpan<byte> Turns => [0xAA, 0xBA, 0xEE, 0xFE];

    // Which of eight turns take a double step at the rates that step at every turn: 0, 2, 4 or 6 of them.
    private static ReadOnlySpan<byte> DoubleTurns => [0x00, 0x88, 0xAA, 0xEE];

    /// <summary>
    ///  Gets the left output, -1 to 1. A slot at its loudest swings a quarter of that.
    /// </summary>
    public float Left { get; private set; }

    /// <summary>
    ///  Gets the right output, -1 to 1.
    /// </summary>
    public float Right { get; private set; }

    /// <summary>
    ///  Gets whether the chip asks for an interrupt: a timer whose interrupt is on has run out.
    /// </summary>
    public bool Interrupt => _flags != 0;

    /// <summary>
    ///  Gets the output pins: CT1 in bit 0 and CT2 in bit 1.
    /// </summary>
    public int ControlOutputs => _registers[WaveRegister] >> 6;

    /// <summary>
    ///  Reads the status: bit 7 while a write is going on, and bits 0 and 1 for timers A and B, which have run out.
    /// </summary>
    /// <returns>The status.</returns>
    public byte ReadStatus() => (byte)(_flags | (_busy > 0 ? 0x80 : 0));

    /// <summary>
    ///  Writes to the chip.
    /// </summary>
    /// <param name="offset">Bit 0 is the chip's A0: 0 sets the register's address, and 1 writes the register.</param>
    /// <param name="value">The value.</param>
    public void Write(int offset, byte value)
    {
        if ((offset & 1) == 0)
        {
            _address = value;
            return;
        }

        _busy = BusyClocks;
        switch (_address)
        {
            case KeyRegister:
                int channel = value & 7;
                _slots[M1 + channel].Key = (value & 0x08) != 0;
                _slots[C1 + channel].Key = (value & 0x10) != 0;
                _slots[M2 + channel].Key = (value & 0x20) != 0;
                _slots[C2 + channel].Key = (value & 0x40) != 0;
                if ((value & 0x78) != 0) { _isSilent = false; }
                break;
            case TimerRegister:
                SetTimers(value);
                break;
            case DepthRegister when (value & 0x80) != 0:
                // One address has both depths.
                _phaseDepth = value & 0x7F;
                return;
        }

        _registers[_address] = value;
    }

    /// <summary>
    ///  Runs one clock.
    /// </summary>
    public void Tick()
    {
        if (_busy > 0) { _busy--; }
        if (++_clocks < ClocksPerSample) { return; }
        _clocks = 0;
        Sample();
    }

    /// <summary>
    ///  Resets the chip: every register becomes 0, and it is silent.
    /// </summary>
    public void Reset()
    {
        Array.Clear(_registers);
        Array.Clear(_slots);
        Array.Clear(_last);
        Array.Clear(_beforeLast);
        for (int slot = 0; slot < _slots.Length; slot++) { _slots[slot].Envelope = Silent; }
        _address = 0;
        _clocks = 0;
        _busy = 0;
        _envelopeSamples = 0;
        _envelopeSteps = 0;
        _oscillator = 0;
        _oscillatorNoise = 0;
        _noise = 0;
        _noiseSteps = 0;
        _noiseIsHigh = false;
        _phaseDepth = 0;
        _samples = 0;
        _timerA = 0;
        _timerB = 0;
        _flags = 0;
        _keysByTimer = false;
        _isSilent = true;
        Left = 0;
        Right = 0;
    }

    // The table has octave 2's steps, so octave 7's are 32 times those.
    private static int[] MakeSteps()
    {
        int[] steps = new int[OctaveParts];
        for (int note = 0; note < 12; note++)
        {
            int step = s_notes[note];
            for (int part = 0; part < NoteParts; part++)
            {
                steps[(note * NoteParts) + part] = 32 * step;
                step += s_rises[note][part] - '0';
            }
        }

        return steps;
    }

    /// <summary>
    ///  Gets the clocks before the next that can change the sound or the interrupt: the next sample's, or
    ///  <see cref="int.MaxValue"/> while the chip is silent with its timers off, until a write.
    /// </summary>
    internal int QuietClocks =>
        _isSilent && (_registers[TimerRegister] & 3) == 0 ? int.MaxValue : ClocksPerSample - 1 - _clocks;

    /// <summary>
    ///  Runs some clocks, as that many calls to <see cref="Tick"/> would.
    /// </summary>
    /// <param name="clocks">The clocks, zero or more.</param>
    internal void Advance(int clocks)
    {
        _busy = Math.Max(_busy - clocks, 0);
        for (_clocks += clocks; _clocks >= ClocksPerSample; _clocks -= ClocksPerSample) { Sample(); }
    }

    // Timer A counts samples, and B every sixteenth sample, whenever it starts. A timer starts from its value when its
    // bit becomes 1.
    private void SetTimers(byte value)
    {
        int old = _registers[TimerRegister];
        _flags &= ~(value >> 4);
        if ((value & ~old & 1) != 0) { _timerA = TimerASamples(); }
        if ((value & ~old & 2) != 0) { _timerB = TimerBTurns(); }
    }

    private int TimerASamples() =>
        1024 - ((_registers[TimerARegister] << 2) | (_registers[TimerARegister + 1] & 3));

    private int TimerBTurns() => 256 - _registers[TimerBRegister];

    private void RunTimers()
    {
        int control = _registers[TimerRegister];
        _keysByTimer = false;
        _samples = (_samples + 1) & 15;
        if ((control & 1) != 0 && --_timerA <= 0)
        {
            _timerA = TimerASamples();
            _flags |= (control >> 2) & 1;
            _keysByTimer = (control & 0x80) != 0;
        }

        if ((control & 2) != 0 && _samples == 0 && --_timerB <= 0)
        {
            _timerB = TimerBTurns();
            _flags |= (control >> 2) & 2;
        }
    }

    // The noise is a 17-bit shift register, which moves twice a sample.
    private void RunNoise()
    {
        int divider = 32 - (_registers[NoiseRegister] & 0x1F);
        for (int i = 0; i < 2; i++)
        {
            _noise = ((_noise << 1) | (~((_noise >> 16) ^ (_noise >> 13)) & 1)) & 0x1FFFF;
            if (++_noiseSteps >= divider)
            {
                _noiseSteps = 0;
                _noiseIsHigh = (_noise & 0x10000) != 0;
            }
        }
    }

    // The low frequency oscillator's wave has 256 steps. A sample moves it by (16 + the speed's low 4 bits) x 2^its high
    // 4 bits, and 2^22 make a step. Returns how far it lowers a level, 0 to 253, and how far it moves a phase, -127 to
    // 126.
    private (int Amplitude, int Phase) RunOscillator()
    {
        int speed = _registers[SpeedRegister];
        int before = _oscillator >> 22;
        _oscillator = (_oscillator + ((16 + (speed & 0x0F)) << (speed >> 4))) & 0x3FFFFFFF;
        if ((_registers[TestRegister] & 2) != 0) { _oscillator = 0; }

        int place = _oscillator >> 22;
        if (place != before) { _oscillatorNoise = _noise & 0xFF; }

        bool isSecondHalf = place >= 128;
        (int amplitude, int phase) = (_registers[WaveRegister] & 3) switch
        {
            0 => (255 - place, (sbyte)place),
            1 => isSecondHalf ? (0, -128) : (255, 127),
            2 => (
                2 * (isSecondHalf ? place - 128 : 127 - place),
                TrianglePhase(place)),
            _ => (_oscillatorNoise, (sbyte)_oscillatorNoise)
        };

        return ((amplitude * (_registers[DepthRegister] & 0x7F)) >> 7, (phase * _phaseDepth) >> 7);
    }

    // The triangle that bends the pitch starts from the middle.
    private static int TrianglePhase(int place) => (place >> 6) switch
    {
        0 => (2 * place) + 1,
        1 => 254 - (2 * place),
        2 => 255 - (2 * place),
        _ => (2 * place) - 512
    };

    private void Sample()
    {
        RunTimers();
        RunNoise();
        (int amplitude, int phase) = RunOscillator();

        bool stepEnvelopes = ++_envelopeSamples == 3;
        if (stepEnvelopes)
        {
            _envelopeSamples = 0;
            _envelopeSteps++;
        }

        if (_isSilent && !_keysByTimer) { return; }
        int left = 0;
        int right = 0;
        for (int channel = 0; channel < Channels; channel++)
        {
            int keyCode = _registers[KeyCodeRegister + channel] & 0x7F;
            int sensitivity = _registers[SensitivityRegister + channel];
            int pitch = PitchOf(keyCode, _registers[KeyFractionRegister + channel] >> 2, phase, (sensitivity >> 4) & 7);
            for (int slot = channel; slot < Slots; slot += Channels)
            {
                Advance(slot, keyCode >> 2, pitch, stepEnvelopes);
            }

            int amplitudeShift = sensitivity & 3;
            int output = ChannelOutput(channel, amplitudeShift == 0 ? 0 : amplitude << (amplitudeShift - 1));
            int control = _registers[ConnectionRegister + channel];
            if ((control & 0x40) != 0) { left += output; }
            if ((control & 0x80) != 0) { right += output; }
        }

        Left = FmConverter.Convert(left) / 32768f;
        Right = FmConverter.Convert(right) / 32768f;
        _isSilent = left == 0 && right == 0 && AreSlotsSilent();
    }

    // The outputs that bend M1's wave are 0 by then too: envelopes from $340 on give nothing, and take many samples.
    private bool AreSlotsSilent()
    {
        foreach (ref readonly Slot slot in _slots.AsSpan())
        {
            if (slot.Envelope != Silent || slot.Key || slot.Keyed) { return false; }
        }

        return true;
    }

    // The channel's pitch in parts of an octave. The key codes skip every fourth value.
    private static int PitchOf(int keyCode, int fraction, int phase, int sensitivity)
    {
        int note = keyCode & 0x0F;
        int pitch = ((keyCode >> 4) * OctaveParts) + ((note - (note >> 2)) * NoteParts) + fraction;
        return sensitivity switch
        {
            0 => pitch,
            < 6 => pitch + (phase >> (6 - sensitivity)),
            _ => pitch + (phase << (sensitivity - 5))
        };
    }

    private int StepOf(int slot, int keyScale, int pitch)
    {
        pitch = Math.Clamp(pitch + Detune2[_registers[SecondDecayRegister + slot] >> 6], 0, (8 * OctaveParts) - 1);
        int step = s_steps[pitch % OctaveParts] >> (7 - (pitch / OctaveParts));

        int control = _registers[MultipleRegister + slot];
        int detune = (control >> 4) & 3;
        if (detune != 0)
        {
            int difference = Detune1[(32 * (detune - 1)) + keyScale];
            step += (control & 0x40) != 0 ? -difference : difference;
        }

        // The multiple is in halves, and 0 is one of them.
        return (step * Math.Max(2 * (control & 0x0F), 1)) >> 1;
    }

    private void Advance(int slotNumber, int keyScale, int pitch, bool stepEnvelope)
    {
        ref Slot slot = ref _slots[slotNumber];
        bool down = slot.Key || _keysByTimer;
        if (down != slot.Keyed)
        {
            slot.Keyed = down;
            slot.State = down ? EnvelopePhase.Attack : EnvelopePhase.Release;
            if (down)
            {
                slot.Phase = 0;
                if (RateOf(slotNumber, EnvelopePhase.Attack, keyScale) >= 62) { slot.Envelope = 0; }
            }
        }

        if (stepEnvelope) { StepEnvelope(ref slot, slotNumber, keyScale); }
        slot.Phase = (slot.Phase + StepOf(slotNumber, keyScale, pitch)) & 0xFFFFF;
    }

    // Figure 2.12: twice the register's rate and what the key scale adds. A release has a bit less, and is never 0.
    private int RateOf(int slot, EnvelopePhase state, int keyScale)
    {
        int rate = state switch
        {
            EnvelopePhase.Attack => _registers[AttackRegister + slot] & 0x1F,
            EnvelopePhase.FirstDecay => _registers[FirstDecayRegister + slot] & 0x1F,
            EnvelopePhase.SecondDecay => _registers[SecondDecayRegister + slot] & 0x1F,
            _ => (2 * (_registers[ReleaseRegister + slot] & 0x0F)) + 1
        };

        return rate == 0 ? 0 : Math.Min((2 * rate) + (keyScale >> (3 - (_registers[AttackRegister + slot] >> 6))), 63);
    }

    // The envelopes step every third sample.
    private void StepEnvelope(ref Slot slot, int slotNumber, int keyScale)
    {
        if (slot.State == EnvelopePhase.Attack && slot.Envelope == 0) { slot.State = EnvelopePhase.FirstDecay; }

        // The first decay level is in steps of 3 dB, and the last is 93 dB.
        int level = _registers[ReleaseRegister + slotNumber] >> 4;
        if (slot.State == EnvelopePhase.FirstDecay && slot.Envelope >= (level == 15 ? 31 : level) * 32)
        {
            slot.State = EnvelopePhase.SecondDecay;
        }

        int rate = RateOf(slotNumber, slot.State, keyScale);
        int step = EnvelopeStep(rate);
        if (step == 0) { return; }
        if (slot.State != EnvelopePhase.Attack)
        {
            slot.Envelope = Math.Min(slot.Envelope + step, Silent);
        }
        else if (rate < 62)
        {
            // Each step takes some sixteenths of what is left. The two fastest rates only work as the key goes down.
            slot.Envelope += (~slot.Envelope * step) >> 4;
        }
    }

    private int EnvelopeStep(int rate)
    {
        int high = rate >> 2;
        int low = rate & 3;
        switch (high)
        {
            case 0:
                return 0;
            case 15:
                return 8;
            case >= 12:
                return (1 << (high - 12)) << ((DoubleTurns[low] >> (_envelopeSteps & 7)) & 1);
            default:
                int shift = 11 - high;
                return (_envelopeSteps & ((1 << shift) - 1)) == 0
                    ? (Turns[low] >> ((_envelopeSteps >> shift) & 7)) & 1
                    : 0;
        }
    }

    // Figure 2.9's eight connections. A full output bends a wave by 4 circles, and M1's feedback averages two outputs.
    private int ChannelOutput(int channel, int amplitude)
    {
        int control = _registers[ConnectionRegister + channel];
        int feedback = (control >> 3) & 7;
        int bend = feedback == 0 ? 0 : (_last[channel] + _beforeLast[channel]) >> (10 - feedback);
        int m1 = SlotOutput(M1 + channel, bend, amplitude);
        _beforeLast[channel] = _last[channel];
        _last[channel] = m1;

        int connection = control & 7;
        int c1 = SlotOutput(C1 + channel, connection is 1 or 2 or 7 ? 0 : m1 >> 1, amplitude);
        bend = connection switch
        {
            0 or 2 => c1,
            1 => m1 + c1,
            5 => m1,
            _ => 0
        };

        int m2 = SlotOutput(M2 + channel, bend >> 1, amplitude);
        bend = connection switch
        {
            0 or 1 or 4 => m2,
            2 => m1 + m2,
            3 => c1 + m2,
            5 => m1,
            _ => 0
        };

        int c2 = channel == Channels - 1 && (_registers[NoiseRegister] & 0x80) != 0
            ? NoiseOutput(amplitude)
            : SlotOutput(C2 + channel, bend >> 1, amplitude);

        return connection switch
        {
            < 4 => c2,
            4 => c1 + c2,
            7 => m1 + c1 + m2 + c2,
            _ => c1 + m2 + c2
        };
    }

    private int Attenuation(int slot, int amplitude)
    {
        int attenuation = _slots[slot].Envelope + ((_registers[LevelRegister + slot] & 0x7F) << 3);
        if ((_registers[FirstDecayRegister + slot] & 0x80) != 0) { attenuation += amplitude; }
        return Math.Min(attenuation, Silent);
    }

    // The output, -8168 to 8168.
    private int SlotOutput(int slot, int bend, int amplitude)
    {
        int angle = (_slots[slot].Phase >> 10) + bend;
        int level = FmWave.Level(angle, Attenuation(slot, amplitude) << 2);
        return (angle & 0x200) != 0 ? -level : level;
    }

    // The noise takes the envelope as it is, not as decibels.
    private int NoiseOutput(int amplitude)
    {
        int level = 2 * (Silent - Attenuation(C2 + Channels - 1, amplitude));
        return _noiseIsHigh ? -level : level;
    }
}
