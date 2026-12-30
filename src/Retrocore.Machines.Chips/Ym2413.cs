// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Yamaha's YM2413, the OPLL: nine channels of two-slot FM sound, or six and five rhythm sounds, with 15 built-in
///  tones and one that the program sets. It is the MSX-MUSIC's sound chip.
/// </summary>
/// <remarks>
///  <para>
///   Made from Yamaha's <i>YM2413 FM Operator Type-LL Application Manual</i>. The chip makes a sample every 72 clocks,
///   49,716 a second at 3.58 MHz. A channel's first slot, the modulator, bends the second's wave, the carrier's, which
///   is what is heard.
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$00</c>-<c>$07</c> are the program's own tone.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$0E</c> turns the rhythm sounds on (bit 5) and plays the bass drum, snare drum, tom-tom, top cymbal and
///     hi-hat (bits 4 to 0).
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$10</c>-<c>$18</c> are the low 8 bits of the channels' frequency numbers.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$20</c>-<c>$28</c> have their ninth bits, the octaves (bits 1 to 3), the keys (bit 4) and the slow
///     release (bit 5).
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$30</c>-<c>$38</c> are the channels' tones (high 4 bits) and volumes. With the rhythm sounds on,
///     <c>$36</c>-<c>$38</c> are their volumes instead.
///    </description>
///   </item>
///  </list>
///  <para>
///   The attack's curve is worked out from the manual's table III-7, which it matches within two samples or one of
///   its 42 steps. The manual gives neither the tones' settings nor how the noise and the LFOs are made. What it
///   leaves out is from Aaron Giles's ymfm (BSD-3-Clause) and, for the tones' settings, the second addresses of
///   <c>$10</c>-<c>$36</c> and the wave's lower half, Mitsutaka Okazaki's emu2413 (MIT); THIRD-PARTY-NOTICES lists it
///   all.
///  </para>
///  <para>
///   The key scale's 1 is 1.5 dB an octave and its 2 is 3 dB. The manual's table III-4 has them the other way around,
///   but emulators made from measured chips and from a chip's die agree on this.
///  </para>
///  <para>
///   The vibrato takes 8,192 samples, 6.1 a second, as those emulators have it. The manual says 6.4 Hz.
///  </para>
///  <para>
///   The test register, <c>$0F</c>, isn't modeled, and a write takes at once: the chip itself needs 12 clocks after
///   an address and 84 after a value.
///  </para>
/// </remarks>
public sealed partial class Ym2413
{
    /// <summary>
    ///  The channels.
    /// </summary>
    public const int Channels = 9;

    /// <summary>
    ///  The clocks a sample takes.
    /// </summary>
    public const int ClocksPerSample = 72;

    private const int Silent = 127;

    // The envelopes' steps repeat every 65,536 samples, the vibrato every 8,192 and the tremolo every 13,440, so all of
    // them do after this many.
    private const int SampleCycle = 65536 * 105;

    // Where the damping of an old note ends, almost silent.
    private const int Damped = 124;

    private const int RhythmRegister = 0x0E;
    private const int FrequencyRegister = 0x10;
    private const int KeyRegister = 0x20;
    private const int VolumeRegister = 0x30;

    private const int BassDrumChannel = 6;
    private const int SnareChannel = 7;
    private const int CymbalChannel = 8;

    // The rates of the fades that no register sets: 10 ms, 310 ms and 1.2 s for 48 dB.
    private const int DampRate = 12;
    private const int PercussiveRelease = 7;
    private const int SlowRelease = 5;

    private readonly byte[] _registers = new byte[0x40];
    private readonly Slot[] _slots = new Slot[2 * Channels];
    private int _address;
    private int _clocks;
    private bool _silent;
    private long _silentSamples;
    private int _samples;
    private int _noise;
    private int _sum;

    /// <summary>
    ///  Creates the chip.
    /// </summary>
    public Ym2413() => Reset();

    // The vibrato's eight steps, in halves of its depth.
    private static ReadOnlySpan<sbyte> Vibrato => [2, 1, 0, -1, -2, -1, 0, 1];

    // The built-in tones, 1 to 15, then the bass drum's, the hi-hat's with the snare drum's, and the tom-tom's with the
    // cymbal's: each as registers $00 to $07.
    private static ReadOnlySpan<byte> Tones =>
    [
        0x71, 0x61, 0x1E, 0x17, 0xD0, 0x78, 0x00, 0x17,
        0x13, 0x41, 0x1A, 0x0D, 0xD8, 0xF7, 0x23, 0x13,
        0x13, 0x01, 0x99, 0x00, 0xF2, 0xC4, 0x21, 0x23,
        0x11, 0x61, 0x0E, 0x07, 0x8D, 0x64, 0x70, 0x27,
        0x32, 0x21, 0x1E, 0x06, 0xE1, 0x76, 0x01, 0x28,
        0x31, 0x22, 0x16, 0x05, 0xE0, 0x71, 0x00, 0x18,
        0x21, 0x61, 0x1D, 0x07, 0x82, 0x81, 0x11, 0x07,
        0x33, 0x21, 0x2D, 0x13, 0xB0, 0x70, 0x00, 0x07,
        0x61, 0x61, 0x1B, 0x06, 0x64, 0x65, 0x10, 0x17,
        0x41, 0x61, 0x0B, 0x18, 0x85, 0xF0, 0x81, 0x07,
        0x33, 0x01, 0x83, 0x11, 0xEA, 0xEF, 0x10, 0x04,
        0x17, 0xC1, 0x24, 0x07, 0xF8, 0xF8, 0x22, 0x12,
        0x61, 0x50, 0x0C, 0x05, 0xD2, 0xF5, 0x40, 0x42,
        0x01, 0x01, 0x55, 0x03, 0xE9, 0x90, 0x03, 0x02,
        0x41, 0x41, 0x89, 0x03, 0xF1, 0xE4, 0xC0, 0x13,
        0x01, 0x01, 0x18, 0x0F, 0xDF, 0xF8, 0x6A, 0x6D,
        0x01, 0x01, 0x00, 0x00, 0xC8, 0xD8, 0xA7, 0x68,
        0x05, 0x01, 0x00, 0x00, 0xF8, 0xAA, 0x59, 0x55
    ];

    /// <summary>
    ///  Gets the sounds' sum over a sample's time, in which a channel at its loudest swings a ninth of the way to -1
    ///  and 1. The chip plays a rhythm sound twice in that time, so it swings two ninths.
    /// </summary>
    public float Output => _sum / (float)(Channels * 256);

    private bool RhythmOn => (_registers[RhythmRegister] & 0x20) != 0;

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

        if (_address >= _registers.Length) { return; }

        // $19-$1F, $29-$2F and $39-$3F are $10-$16, $20-$26 and $30-$36 again.
        bool isChannel = _address >= FrequencyRegister;
        int register = isChannel && (_address & 0x0F) >= Channels ? _address - Channels : _address;
        if (_registers[register] == value) { return; }
        CatchUpSilentPhases();
        _registers[register] = value;
        _silent = CanSleep();
    }

    /// <summary>
    ///  Runs one clock.
    /// </summary>
    public void Tick()
    {
        if (++_clocks < ClocksPerSample) { return; }
        _clocks = 0;
        Sample();
    }

    /// <summary>
    ///  Gets the clocks before the next that can change <see cref="Output"/>, or <see cref="int.MaxValue"/> while the
    ///  chip is silent and only a write can.
    /// </summary>
    internal int QuietClocks => _silent ? int.MaxValue : ClocksPerSample - 1 - _clocks;

    /// <summary>
    ///  Runs some clocks, as that many calls to <see cref="Tick"/> would.
    /// </summary>
    /// <param name="clocks">The clocks, zero or more.</param>
    internal void Advance(int clocks)
    {
        for (_clocks += clocks; _clocks >= ClocksPerSample; _clocks -= ClocksPerSample) { Sample(); }
    }

    /// <summary>
    ///  Resets the chip: every register becomes 0, and it is silent.
    /// </summary>
    public void Reset()
    {
        Array.Clear(_registers);
        Array.Clear(_slots);
        for (int slot = 0; slot < _slots.Length; slot++) { _slots[slot].Envelope = Silent; }
        _address = 0;
        _clocks = 0;
        _samples = 0;
        _noise = 1;
        _sum = 0;
        _silent = true;
        _silentSamples = 0;
    }

    // The slot's output, -8169 to 8168, for an angle of 1024ths of a circle and an attenuation in steps of 0.375 dB.
    private static int Wave(int angle, int attenuation, bool rectified)
    {
        bool negative = (angle & 0x200) != 0;
        if (negative && rectified) { return 0; }
        int level = FmWave.Level(angle, attenuation << 4);

        // The wave's lower half is its upper half with every bit turned over, so its smallest level is -1.
        return negative ? ~level : level;
    }

    // How many of a rate's steps fall in a sample, spread evenly: (4 + low 2 bits) x 2^high bits / 2^scale a sample.
    private int Steps(int rate, int scale)
    {
        long speed = (long)(4 + (rate & 3)) << (rate >> 2);
        return (int)((((_samples + 1) * speed) >> scale) - ((_samples * speed) >> scale));
    }

    private ReadOnlySpan<byte> Tone(int channel)
    {
        if (RhythmOn && channel >= BassDrumChannel)
        {
            return Tones.Slice((15 + channel - BassDrumChannel) * 8, 8);
        }

        int tone = _registers[VolumeRegister + channel] >> 4;
        return tone == 0 ? _registers.AsSpan(0, 8) : Tones.Slice((tone - 1) * 8, 8);
    }

    private void Sample()
    {
        _samples = (_samples + 1) % SampleCycle;
        _noise = FmOpl.NextNoise(_noise);

        if (_silent)
        {
            _silentSamples++;
            return;
        }

        bool rhythm = RhythmOn;
        int sum = 0;
        for (int channel = 0; channel < Channels; channel++)
        {
            ReadOnlySpan<byte> tone = Tone(channel);
            Advance(channel, carrier: 0, tone);
            Advance(channel, carrier: 1, tone);
            if (rhythm && channel > BassDrumChannel) { continue; }

            ref Slot modulator = ref _slots[2 * channel];
            ref Slot carrier = ref _slots[(2 * channel) + 1];
            int feedback = tone[3] & 0x07;
            int bend = feedback == 0 ? 0 : (modulator.Last + modulator.BeforeLast) >> (10 - feedback);
            bend = modulator.Keep(SlotOutput(channel, carrier: 0, tone, modulator.Angle + bend));
            int output = Converted(SlotOutput(channel, carrier: 1, tone, carrier.Angle + (bend >> 1)));
            sum += rhythm && channel == BassDrumChannel ? 2 * output : output;
        }

        _sum = rhythm ? sum + (2 * Drums()) : sum;
    }

    private bool CanSleep()
    {
        if (_sum != 0) { return false; }
        for (int channel = 0; channel < Channels; channel++)
        {
            for (int carrier = 0; carrier < 2; carrier++)
            {
                ref Slot slot = ref _slots[(2 * channel) + carrier];
                if (slot.State != EnvelopePhase.Release
                    || slot.Envelope != Silent
                    || slot.Keyed
                    || slot.Last != 0
                    || slot.BeforeLast != 0
                    || IsKeyDown(channel, carrier))
                {
                    return false;
                }
            }
        }

        return true;
    }

    private void CatchUpSilentPhases()
    {
        long samples = _silentSamples;
        if (samples == 0) { return; }
        _silentSamples = 0;

        // The vibrato has eight 1024-sample steps; split the tail at those same edges.
        const int Segment = 1024;
        const int Period = 8 * Segment;
        Span<long> counts = stackalloc long[8];
        counts.Fill(samples / Period * Segment);
        int remaining = (int)(samples % Period);
        int first = (_samples - remaining + 1) & (Period - 1);
        while (remaining > 0)
        {
            int count = Math.Min(remaining, Segment - (first & (Segment - 1)));
            counts[first / Segment] += count;
            first = (first + count) & (Period - 1);
            remaining -= count;
        }

        for (int channel = 0; channel < Channels; channel++)
        {
            int key = _registers[KeyRegister + channel];
            int frequency = _registers[FrequencyRegister + channel] | ((key & 1) << 8);
            if (frequency == 0) { continue; }
            int octave = (key >> 1) & 7;
            ReadOnlySpan<byte> tone = Tone(channel);
            for (int carrier = 0; carrier < 2; carrier++)
            {
                int control = tone[carrier];
                long steps = 0;
                if ((control & 0x40) == 0)
                {
                    steps = samples * PhaseDelta(frequency, octave, control, 0);
                }
                else
                {
                    for (int index = 0; index < counts.Length; index++)
                    {
                        steps += counts[index] * PhaseDelta(frequency, octave, control, Vibrato[index]);
                    }
                }

                ref Slot slot = ref _slots[(2 * channel) + carrier];
                slot.Phase = (int)((slot.Phase + steps) & 0x3FFFF);
            }
        }
    }

    // The four sounds of channels 8 and 9. All but the tom-tom make their waves from the hi-hat's and the cymbal's
    // phases, and the hi-hat and the snare drum from noise too.
    private int Drums()
    {
        int noise = _noise & 1;
        int hat = _slots[2 * SnareChannel].Angle;
        int cymbal = _slots[(2 * CymbalChannel) + 1].Angle;
        int metal = FmOpl.MetalBit(hat, cymbal);

        ReadOnlySpan<byte> first = Tone(SnareChannel);
        ReadOnlySpan<byte> second = Tone(CymbalChannel);
        return Converted(SlotOutput(SnareChannel, 0, first, FmOpl.HiHatAngle(metal, noise)))
            + Converted(SlotOutput(SnareChannel, 1, first, FmOpl.SnareAngle(hat, noise)))
            + Converted(SlotOutput(CymbalChannel, 0, second, _slots[2 * CymbalChannel].Angle))
            + Converted(SlotOutput(CymbalChannel, 1, second, FmOpl.CymbalAngle(metal)));
    }

    // The 9-bit converter's level.
    private static int Converted(int output) => output >> 5;

    private bool IsKeyDown(int channel, int carrier)
    {
        bool down = (_registers[KeyRegister + channel] & 0x10) != 0;
        if (down || !RhythmOn) { return down; }

        int bit = (channel, carrier) switch
        {
            (BassDrumChannel, _) => 4,
            (SnareChannel, 0) => 0,
            (SnareChannel, _) => 3,
            (CymbalChannel, 0) => 2,
            (CymbalChannel, _) => 1,
            _ => 5
        };

        return bit < 5 && (_registers[RhythmRegister] & (1 << bit)) != 0;
    }

    private void Advance(int channel, int carrier, ReadOnlySpan<byte> tone)
    {
        ref Slot slot = ref _slots[(2 * channel) + carrier];
        int octave = (_registers[KeyRegister + channel] >> 1) & 0x07;
        int frequency = _registers[FrequencyRegister + channel] | ((_registers[KeyRegister + channel] & 1) << 8);

        bool down = IsKeyDown(channel, carrier);
        bool isDrum = RhythmOn && channel > BassDrumChannel;
        if (down && !slot.Keyed)
        {
            slot.State = EnvelopePhase.Damp;
        }
        else if (!down && slot.Keyed)
        {
            slot.State = EnvelopePhase.Release;
        }

        slot.Keyed = down;

        int control = tone[carrier];
        int keyCode = (octave << 1) | (frequency >> 8);
        AdvanceEnvelope(
            ref slot,
            tone,
            carrier,
            (control & 0x10) != 0 ? keyCode : keyCode >> 2,
            isSlow: (_registers[KeyRegister + channel] & 0x20) != 0,
            isDrum);

        int vibrato = (control & 0x40) != 0 ? Vibrato[(_samples >> 10) & 7] : 0;
        slot.Phase = (slot.Phase + PhaseDelta(frequency, octave, control, vibrato)) & 0x3FFFF;
    }

    // The vibrato moves the frequency number by up to its top three bits, in halves.
    private static int PhaseDelta(int frequency, int octave, int control, int vibrato) =>
        ((((2 * frequency) + ((frequency >> 6) * vibrato / 2)) * FmOpl.Multiples[control & 0x0F]) << octave) >> 3;

    private void AdvanceEnvelope(
        ref Slot slot,
        ReadOnlySpan<byte> tone,
        int carrier,
        int keyScale,
        bool isSlow,
        bool isDrum)
    {
        if (slot.State == EnvelopePhase.Damp && slot.Envelope >= Damped)
        {
            slot.State = EnvelopePhase.Attack;
            slot.Phase = 0;
        }

        bool isSustained = (tone[carrier] & 0x20) != 0;
        int attackDecay = tone[4 + carrier];
        int sustainRelease = tone[6 + carrier];
        int rate = slot.State switch
        {
            EnvelopePhase.Damp => DampRate,
            EnvelopePhase.Attack => attackDecay >> 4,
            EnvelopePhase.Decay => attackDecay & 0x0F,
            EnvelopePhase.Sustain when isSustained => 0,
            EnvelopePhase.Sustain => sustainRelease & 0x0F,
            // A modulator stays as it was until the next note, except the hi-hat and the tom-tom, which are heard.
            _ when carrier == 0 && !isDrum => 0,
            _ when isSlow => SlowRelease,
            _ when isSustained || carrier == 0 => sustainRelease & 0x0F,
            _ => PercussiveRelease
        };

        if (rate != 0) { rate = Math.Min((4 * rate) + keyScale, 63); }

        if (slot.State == EnvelopePhase.Attack)
        {
            Attack(ref slot, rate);
            if (slot.Envelope == 0) { slot.State = EnvelopePhase.Decay; }
            return;
        }

        if (slot.State == EnvelopePhase.Decay && slot.Envelope >= (sustainRelease >> 4) * 8)
        {
            slot.State = EnvelopePhase.Sustain;
            return;
        }

        if (rate != 0)
        {
            // The fastest rate has one speed.
            slot.Envelope = Math.Min(slot.Envelope + Steps(rate >= 60 ? 60 : rate, 16), Silent);
        }
    }

    // Each step takes a sixteenth of what is left and one more. The rates that step every sample take up to half.
    private void Attack(ref Slot slot, int rate)
    {
        int high = rate >> 2;
        switch (high)
        {
            case 0:
                return;
            case 15:
                slot.Envelope = 0;
                return;
            case >= 12:
                int low = rate & 3;
                bool faster = (((_samples + 1) * low) >> 2) != ((_samples * low) >> 2);
                slot.Envelope -= (slot.Envelope >> (16 - high - (faster ? 1 : 0))) + 1;
                break;
            default:
                if (Steps(rate, 14) != 0) { slot.Envelope -= (slot.Envelope >> 4) + 1; }
                break;
        }

        slot.Envelope = Math.Max(slot.Envelope, 0);
    }

    private int SlotOutput(int channel, int carrier, ReadOnlySpan<byte> tone, int angle)
    {
        int envelope = _slots[(2 * channel) + carrier].Envelope;
        if (envelope >= Silent) { return 0; }

        // A volume's step is 3 dB and a modulator's level's 0.75 dB. The hi-hat and the tom-tom have volumes instead.
        int volume = _registers[VolumeRegister + channel];
        int attenuation = envelope + (carrier != 0
            ? (volume & 0x0F) * 8
            : RhythmOn && channel > BassDrumChannel ? (volume >> 4) * 8 : (tone[2] & 0x3F) * 2);

        int key = _registers[KeyRegister + channel];
        attenuation += KeyScaleLevel(
            tone[2 + carrier] >> 6,
            (key >> 1) & 0x07,
            ((key & 1) << 3) | (_registers[FrequencyRegister + channel] >> 5));

        // The tremolo is a triangle of 210 steps, 64 samples each, 4.9 dB deep.
        if ((tone[carrier] & 0x80) != 0)
        {
            int step = _samples / 64 % 210;
            attenuation += (step < 105 ? step : 210 - step) >> 3;
        }

        return Wave(angle, attenuation, rectified: (tone[3] & (carrier != 0 ? 0x10 : 0x08)) != 0);
    }

    // The levels fall 1.5 dB an octave for 1, 3 dB for 2 and 6 dB for 3.
    private static int KeyScaleLevel(int scale, int octave, int frequency)
    {
        int level = FmOpl.KeyScaleLevel(octave, frequency);
        return scale switch
        {
            0 => 0,
            1 => level / 2,
            2 => level,
            _ => 2 * level
        };
    }
}
