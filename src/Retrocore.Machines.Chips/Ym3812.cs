// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Yamaha's YM3812, the OPL2: nine channels of two-slot FM sound, or six and five rhythm sounds, with four waves and
///  two timers, and the YM3014 converter it feeds. It is the sound chip of the Ad Lib card.
/// </summary>
/// <remarks>
///  <para>
///   Made from Yamaha's <i>YM3812 FM Operator Type-L (OPLII) Application Manual</i>. The chip makes a sample every 72
///   clocks, 49,716 a second at 3.58 MHz. A channel's first slot, the modulator, bends the second's wave, the
///   carrier's, or both are heard side by side.
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$01</c> bit 5 lets the slots choose their waves. Without it the chip is a YM3526.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$02</c> and <c>$03</c> are the timers' values, and <c>$04</c> runs them.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$08</c> turns speech mode on (bit 7) and picks the frequency number's bit that splits the keyboard (bit 6).
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$20</c>-<c>$35</c>, <c>$40</c>-<c>$55</c>, <c>$60</c>-<c>$75</c>, <c>$80</c>-<c>$95</c> and
///     <c>$E0</c>-<c>$F5</c> are the slots': control and multiple; key scale and level; attack and decay; sustain and
///     release; and wave.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$A0</c>-<c>$A8</c> and <c>$B0</c>-<c>$B8</c> are the channels' frequency numbers, octaves (bits 2 to 4) and
///     keys (bit 5), and <c>$C0</c>-<c>$C8</c> their connections (bit 0) and feedback.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$BD</c> has the depths of the tremolo and the vibrato (bits 7 and 6), turns the rhythm sounds on (bit 5) and
///     plays the bass drum, snare drum, tom-tom, top cymbal and hi-hat (bits 4 to 0).
///    </description>
///   </item>
///  </list>
///  <para>
///   What the manual leaves out is from Aaron Giles's ymfm (BSD-3-Clause), which THIRD-PARTY-NOTICES lists: that a
///   carrier hears its modulator a sample late, that the bass drum's modulator is never heard itself, where the
///   vibrato and the tremolo start and turn, the status's fixed bits, the sine's precision, the noise, and the rhythm
///   sounds' waves. The manual has NOTE SEL's two choices the other way around, and a vibrato of 6.4 Hz where this
///   one's is 6.1; both follow ymfm. The bass drum's carrier hears its modulator late too, as every other one does,
///   although ymfm's doesn't.
///  </para>
///  <para>
///   The envelopes have the manual's steps of 0.1875 dB, where ymfm's are half of that, and the four fastest attacks
///   take no time, as its table 3-6 says.
///  </para>
///  <para>
///   The test bits aren't modeled, and a write takes at once: the chip itself needs 12 clocks after an address and 84
///   after a value.
///  </para>
/// </remarks>
public sealed partial class Ym3812
{
    /// <summary>
    ///  The channels.
    /// </summary>
    public const int Channels = 9;

    /// <summary>
    ///  The clocks a sample takes.
    /// </summary>
    public const int ClocksPerSample = 72;

    private const int Slots = 2 * Channels;
    private const int Silent = 0x1FF;

    // The envelopes' steps repeat every 32,768 samples, the vibrato every 8,192 and the tremolo every 13,440, so all of
    // them do after this many.
    private const int SampleCycle = 32768 * 105;
    private const int FastestEnvelopeSpeed = 4 << 15;

    private const int TestRegister = 0x01;
    private const int Timer1Register = 0x02;
    private const int Timer2Register = 0x03;
    private const int TimerRegister = 0x04;
    private const int ModeRegister = 0x08;
    private const int ControlRegister = 0x20;
    private const int LevelRegister = 0x40;
    private const int AttackRegister = 0x60;
    private const int SustainRegister = 0x80;
    private const int FrequencyRegister = 0xA0;
    private const int KeyRegister = 0xB0;
    private const int RhythmRegister = 0xBD;
    private const int ConnectionRegister = 0xC0;
    private const int WaveRegister = 0xE0;

    private const int BassDrumChannel = 6;
    private const int SnareChannel = 7;
    private const int CymbalChannel = 8;
    private const int HatSlot = 2 * SnareChannel;
    private const int CymbalSlot = (2 * CymbalChannel) + 1;

    // The status's bits.
    private const int Timer1Flag = 0x40;
    private const int Timer2Flag = 0x20;
    private const int FixedStatus = 0x06;

    private readonly byte[] _registers = new byte[0x100];

    // Each channel's modulator and carrier.
    private readonly Slot[] _slots = new Slot[Slots];

    // The modulators' last two outputs, which feed back into them.
    private readonly int[] _last = new int[Channels];
    private readonly int[] _beforeLast = new int[Channels];

    private int _address;
    private int _samples;
    private int _noise;
    private int _timer1;
    private int _timer2;
    private int _flags;
    private int _output;
    private int _vibrato;

    // Whether timer 1 has every key down for this sample, and whether a key may have moved since the last one.
    private bool _keysByTimer;
    private bool _keysMoved;

    // The slots that sound or are about to, a bit each. The others stand still, except the two whose phases the rhythm
    // sounds share.
    private uint _active;

    /// <summary>
    ///  Creates the chip.
    /// </summary>
    public Ym3812() => Reset();

    // The vibrato's eight steps, in halves of its depth.
    private static ReadOnlySpan<sbyte> VibratoSteps => [2, 1, 0, -1, -2, -1, 0, 1];

    /// <summary>
    ///  Gets the converter's level for the last sample, -1 to 1. A channel's slot alone at its loudest swings an eighth
    ///  of that. A channel whose two slots are both heard, or a rhythm sound, swings up to a quarter.
    /// </summary>
    public float Output => _output / 32768f;

    /// <summary>
    ///  Gets the status: a timer's interrupt (bit 7), and which timer's, 1 (bit 6) or 2 (bit 5). Bits 1 and 2 are
    ///  always 1.
    /// </summary>
    public byte Status => (byte)(_flags == 0 ? FixedStatus : 0x80 | _flags | FixedStatus);

    /// <summary>
    ///  Gets whether the chip asks for an interrupt.
    /// </summary>
    public bool Interrupt => _flags != 0;

    private bool RhythmOn => (_registers[RhythmRegister] & 0x20) != 0;

    /// <summary>
    ///  Gets a register's value as it was written. A write to <c>$04</c> that resets the timers' flags leaves it as it
    ///  was.
    /// </summary>
    /// <param name="register">The register, 0 to 255.</param>
    /// <returns>The value.</returns>
    public byte Register(int register) => _registers[register];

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

        if (_address == TimerRegister)
        {
            SetTimers(value);
            return;
        }

        _registers[_address] = value;
        _keysMoved = true;
        switch (_address)
        {
            case TestRegister or ModeRegister:
                RefreshAll();
                break;
            case (>= ControlRegister and < FrequencyRegister) or >= WaveRegister:
                // A group of eight addresses has the modulators of three channels, their carriers, and two of nothing.
                int group = (_address & 0x1F) >> 3;
                int place = _address & 0x07;
                if (group < 3 && place < 6) { Refresh((2 * ((group * 3) + (place % 3))) + (place / 3)); }
                break;
            case >= FrequencyRegister and < ConnectionRegister when (_address & 0x0F) < Channels:
                int channel = _address & 0x0F;
                Refresh(2 * channel);
                Refresh((2 * channel) + 1);
                break;
            case RhythmRegister when _samples != 0:
                RefreshVibrato();
                break;
        }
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
        _vibrato = 0;
        for (int slot = 0; slot < Slots; slot++) { _slots[slot].Envelope = Silent; }
        RefreshAll();
        _address = 0;
        _samples = 0;
        _noise = 1;
        _timer1 = 0;
        _timer2 = 0;
        _flags = 0;
        _keysByTimer = false;
        _keysMoved = false;
        _active = 0;
        _output = 0;
    }

    /// <summary>
    ///  Runs the chip for a sample, <see cref="ClocksPerSample"/> clocks.
    /// </summary>
    public void Sample()
    {
        // From 1 to the cycle's length, so that the envelopes' steps can look back a sample.
        _samples = _samples == SampleCycle ? 1 : _samples + 1;
        _noise = FmOpl.NextNoise(_noise);
        RunTimers();
        if (_keysMoved) { MoveKeys(); }

        // The tremolo is a triangle of 210 steps, 64 samples each, 4.9 dB deep or a quarter of that.
        int depths = _registers[RhythmRegister];
        int step = (_samples - 1) / 64 % 210;
        int tremolo = (step < 105 ? step : 210 - step) >> ((depths & 0x80) != 0 ? 2 : 4);
        if ((_samples & 1023) == 1) { RefreshVibrato(); }

        for (uint slots = _active | (1 << HatSlot) | (1 << CymbalSlot); slots != 0; slots &= slots - 1)
        {
            Advance(BitOperations.TrailingZeroCount(slots));
        }

        bool rhythm = RhythmOn;
        int melodic = rhythm ? BassDrumChannel : Channels;
        int sum = 0;
        for (int channel = 0; channel < melodic; channel++)
        {
            // A modulator is heard for a sample more, and feeds back for two.
            if (((_active >> (2 * channel)) & 3) != 0 || (_last[channel] | _beforeLast[channel]) != 0)
            {
                sum += ChannelOutput(channel, tremolo);
            }
        }

        if (rhythm) { sum += Drums(tremolo); }
        _output = FmConverter.Convert(sum);
    }

    private static int RegisterOffset(int slot)
    {
        int channel = slot >> 1;
        return ((channel / 3) * 8) + (channel % 3) + ((slot & 1) * 3);
    }

    private void RefreshAll()
    {
        for (int slot = 0; slot < Slots; slot++) { Refresh(slot); }
    }

    // Works out what a slot's registers come to.
    private void Refresh(int number)
    {
        ref Slot slot = ref _slots[number];
        int offset = RegisterOffset(number);
        int key = _registers[KeyRegister + (number >> 1)];
        int octave = (key >> 2) & 0x07;
        int frequency = FrequencyOf(number >> 1);

        int control = _registers[ControlRegister + offset];
        slot.Tremolo = (control & 0x80) != 0;
        slot.Vibrato = (control & 0x40) != 0;
        slot.Step = StepOf(frequency, octave, control, slot.Vibrato ? _vibrato : 0);

        int level = _registers[LevelRegister + offset];
        int keyScale = FmOpl.KeyScaleLevel(octave, frequency >> 6);
        slot.Level = ((level & 0x3F) * 4) + ((level >> 6) switch
        {
            0 => 0,
            1 => 2 * keyScale,
            2 => keyScale,
            _ => 4 * keyScale
        });

        bool bySecondBit = (_registers[ModeRegister] & 0x40) != 0;
        int keyCode = (octave << 1) | ((frequency >> (bySecondBit ? 8 : 9)) & 1);
        int faster = (control & 0x10) != 0 ? keyCode : keyCode >> 2;
        int attackDecay = _registers[AttackRegister + offset];
        int sustainRelease = _registers[SustainRegister + offset];
        slot.AttackSpeed = EnvelopeSpeed(attackDecay >> 4, faster);
        slot.DecaySpeed = EnvelopeSpeed(attackDecay & 0x0F, faster);
        slot.ReleaseSpeed = EnvelopeSpeed(sustainRelease & 0x0F, faster);
        slot.SustainSpeed = (control & 0x20) != 0 ? 0 : slot.ReleaseSpeed;

        // Steps of 3 dB, of which the last is 93 dB.
        int sustain = sustainRelease >> 4;
        slot.SustainLevel = (sustain == 15 ? 31 : sustain) * 16;

        bool hasWaves = (_registers[TestRegister] & 0x20) != 0;
        slot.Wave = (byte)(hasWaves ? _registers[WaveRegister + offset] & 3 : 0);
    }

    private void RefreshVibrato()
    {
        int vibrato = VibratoSteps[((_samples - 1) >> 10) & 7] * ((_registers[RhythmRegister] & 0x40) != 0 ? 2 : 1);
        if (vibrato == _vibrato) { return; }
        _vibrato = vibrato;
        for (int number = 0; number < Slots; number++)
        {
            ref Slot slot = ref _slots[number];
            if (!slot.Vibrato) { continue; }
            int channel = number >> 1;
            slot.Step = StepOf(
                FrequencyOf(channel),
                (_registers[KeyRegister + channel] >> 2) & 0x07,
                _registers[ControlRegister + RegisterOffset(number)],
                vibrato);
        }
    }

    // The fastest four rates all have the same speed.
    private static int EnvelopeSpeed(int rate, int faster)
    {
        if (rate == 0) { return 0; }
        rate = Math.Min((4 * rate) + faster, 60);
        return (4 + (rate & 3)) << (rate >> 2);
    }

    private int FrequencyOf(int channel) =>
        _registers[FrequencyRegister + channel] | ((_registers[KeyRegister + channel] & 3) << 8);

    // The vibrato moves the frequency number by up to its top three bits (14 cents), in quarters.
    private static int StepOf(int frequency, int octave, int control, int vibrato)
    {
        int quarters = ((frequency << 2) + ((frequency >> 7) * vibrato)) & 0xFFF;
        return (((quarters << octave) >> 2) * FmOpl.Multiples[control & 0x0F]) >> 1;
    }

    // Timer 1 counts every fourth sample and timer 2 every sixteenth. A timer starts from its value when its bit
    // becomes 1.
    private void SetTimers(byte value)
    {
        if ((value & 0x80) != 0)
        {
            _flags = 0;
            return;
        }

        int old = _registers[TimerRegister];
        _registers[TimerRegister] = value;
        _flags &= ~value;
        if ((value & ~old & 1) != 0) { _timer1 = 256 - _registers[Timer1Register]; }
        if ((value & ~old & 2) != 0) { _timer2 = 256 - _registers[Timer2Register]; }
    }

    private void RunTimers()
    {
        if (_keysByTimer)
        {
            _keysByTimer = false;
            _keysMoved = true;
        }

        if ((_samples & 3) != 0) { return; }

        int control = _registers[TimerRegister];
        if ((control & 1) != 0 && --_timer1 == 0)
        {
            _timer1 = 256 - _registers[Timer1Register];
            _flags |= Timer1Flag & ~control;
            if ((_registers[ModeRegister] & 0x80) != 0) { _keysByTimer = _keysMoved = true; }
        }

        if ((control & 2) != 0 && (_samples & 15) == 0 && --_timer2 == 0)
        {
            _timer2 = 256 - _registers[Timer2Register];
            _flags |= Timer2Flag & ~control;
        }
    }

    private bool IsKeyDown(int slot)
    {
        int channel = slot >> 1;
        if (_keysByTimer || (_registers[KeyRegister + channel] & 0x20) != 0) { return true; }
        if (channel < BassDrumChannel || !RhythmOn) { return false; }

        int bit = slot switch
        {
            HatSlot => 0,
            HatSlot + 1 => 3,
            2 * CymbalChannel => 2,
            CymbalSlot => 1,
            _ => 4
        };

        return (_registers[RhythmRegister] & (1 << bit)) != 0;
    }

    // Starts the notes whose keys went down since the last sample, and releases those whose keys went up.
    private void MoveKeys()
    {
        _keysMoved = false;
        for (int number = 0; number < Slots; number++)
        {
            ref Slot slot = ref _slots[number];
            bool down = IsKeyDown(number);
            if (down == slot.Keyed) { continue; }
            slot.Keyed = down;
            slot.State = down ? EnvelopePhase.Attack : EnvelopePhase.Release;
            if (!down) { continue; }

            // The fastest rate takes no time.
            _active |= 1u << number;
            slot.Phase = 0;
            if (slot.AttackSpeed == FastestEnvelopeSpeed) { slot.Envelope = 0; }
        }
    }

    private void Advance(int number)
    {
        ref Slot slot = ref _slots[number];
        AdvanceEnvelope(ref slot);
        if (slot.Envelope == Silent && slot.State != EnvelopePhase.Attack) { _active &= ~(1u << number); }

        slot.Phase = (slot.Phase + slot.Step) & 0xFFFFF;
    }

    private void AdvanceEnvelope(ref Slot slot)
    {
        if (slot.State == EnvelopePhase.Attack && slot.Envelope == 0) { slot.State = EnvelopePhase.Decay; }
        if (slot.State == EnvelopePhase.Decay && slot.Envelope >= slot.SustainLevel)
        {
            slot.State = EnvelopePhase.Sustain;
        }

        switch (slot.State)
        {
            case EnvelopePhase.Attack:
                // Each step takes an eighth of what is left and one more. A note that is already rising stays where it
                // is when its rate becomes the fastest.
                if (slot.AttackSpeed != FastestEnvelopeSpeed)
                {
                    slot.Envelope += (~slot.Envelope * Steps(slot.AttackSpeed)) >> 3;
                }

                break;
            case EnvelopePhase.Decay:
                Fall(ref slot, slot.DecaySpeed);
                break;
            case EnvelopePhase.Sustain:
                Fall(ref slot, slot.SustainSpeed);
                break;
            default:
                Fall(ref slot, slot.ReleaseSpeed);
                break;
        }
    }

    private void Fall(ref Slot slot, int speed)
    {
        if (speed != 0 && slot.Envelope != Silent)
        {
            slot.Envelope = Math.Min(slot.Envelope + Steps(speed), Silent);
        }
    }

    // Only the previous sample's fractional part matters: count the carries from adding this sample's steps.
    private int Steps(int speed)
    {
        int fraction = unchecked((_samples - 1) * speed) & 0x7FFF;
        return (fraction + speed) >> 15;
    }

    // Full output of a modulator bends its carrier by 4 circles, a sample later. Its feedback averages its last two
    // outputs. The bass drum's modulator is never heard itself.
    private int ChannelOutput(int channel, int tremolo)
    {
        int control = _registers[ConnectionRegister + channel];
        int feedback = (control >> 1) & 7;
        int bend = feedback == 0 ? 0 : (_last[channel] + _beforeLast[channel]) >> (10 - feedback);
        int modulator = _last[channel];
        _beforeLast[channel] = modulator;
        _last[channel] = SlotOutput(2 * channel, _slots[2 * channel].Angle + bend, tremolo);

        int carrier = (2 * channel) + 1;
        bool isBent = (control & 1) == 0;
        int output = SlotOutput(carrier, _slots[carrier].Angle + (isBent ? modulator >> 1 : 0), tremolo);
        if (!isBent && !(channel == BassDrumChannel && RhythmOn)) { output += modulator; }
        return output >> 1;
    }

    // The rhythm sounds are twice as loud as a channel. Those of the last two channels, except the tom-tom, make their
    // waves from the hi-hat's and the cymbal's phases, and the hi-hat and the snare drum from noise too.
    private int Drums(int tremolo)
    {
        const int Tom = 2 * CymbalChannel;
        int noise = _noise & 1;
        int hat = _slots[HatSlot].Angle;
        int metal = FmOpl.MetalBit(hat, _slots[CymbalSlot].Angle);

        // The last two channels' modulators don't bend anything, and must leave nothing behind.
        _last[SnareChannel] = _beforeLast[SnareChannel] = 0;
        _last[CymbalChannel] = _beforeLast[CymbalChannel] = 0;
        return (2 * ChannelOutput(BassDrumChannel, tremolo))
            + SlotOutput(HatSlot, FmOpl.HiHatAngle(metal, noise), tremolo)
            + SlotOutput(HatSlot + 1, FmOpl.SnareAngle(hat, noise), tremolo)
            + SlotOutput(Tom, _slots[Tom].Angle, tremolo)
            + SlotOutput(CymbalSlot, FmOpl.CymbalAngle(metal), tremolo);
    }

    // The slot's output, -8168 to 8168.
    private int SlotOutput(int number, int angle, int tremolo)
    {
        ref Slot slot = ref _slots[number];
        int attenuation = slot.Envelope + slot.Level + (slot.Tremolo ? tremolo : 0);
        if (attenuation >= Silent) { return 0; }

        bool isSecondHalf = (angle & 0x200) != 0;
        int level = FmWave.Level(angle, attenuation << 3);
        return slot.Wave switch
        {
            0 => isSecondHalf ? -level : level,
            1 => isSecondHalf ? 0 : level,
            2 => level,
            _ => (angle & 0x100) != 0 ? 0 : level
        };
    }
}
