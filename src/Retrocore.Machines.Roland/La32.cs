// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Roland;

/// <summary>
///  Roland's LA32 (Fujitsu's MB87136A), the sound chip of the MT-32 and the CM-32L: 32 partials, each a filtered square
///  or sawtooth wave or a sample from the sound ROM, 32,000 times a second.
/// </summary>
/// <remarks>
///  <para>
///   No public document describes the chip. Its registers' uses are worked out from what the MT-32's own firmware,
///   version 1.07, writes and expects of them, and its place on the board and its output's time slots are from the
///   MT-32's service notes. The shapes of the waves, the resonance's strength and decay, the ramps' speed and the sound
///   ROM's format are measured: from the ROM, and from recordings of the Munt emulator run as a separate program, fitted
///   with the formulas here. Nothing here is from Munt's source, which is under the LGPL.
///  </para>
///  <para>
///   There are 512 registers of a byte. Partial <c>p</c> has two of each of these, at the offset and twice <c>p</c>:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>000h</c>: the filter's ramp. The first byte is its speed, in eighths of a doubling, with bit 7 set to go
///     down; the second is the level it ends at. A speed of 0 takes the level at once. A sample has its
///     amplitude here instead.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>040h</c>: the pulse's width, where 80h and below is a square wave, and the filter's base: <c>80h</c> is the
///     note's own pitch, and each 16 an octave above it. For a sample, the second is its place in the ROM, in units of
///     2,048 samples.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>080h</c>: the amplitude's ramp, like the filter's. 16 steps are 6 dB.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>0C0h</c>: the pitch, low byte first, with 4,096 steps in an octave. <c>5000h</c> plays a sample at its own
///     speed. <c>FFFFh</c> stops the partial.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>100h</c>: bits 0 to 2 are the place from right to left, bit 3 keeps the partial from the reverb, bit 5 puts it
///     in a ring with its neighbor, bit 6 picks the sawtooth, or smooths a sample, and bit 7 plays a sample. The second
///     byte is the resonance, or a sample's length (bits 4 to 6, 2,048 doubled that often) and whether it repeats
///     (bit 7).
///    </description>
///   </item>
///  </list>
///  <para>
///   Bit 5 of an even partial silences it, and of an odd one has it play its product with the even one before it. The
///   registers from <c>140h</c> aren't understood; the firmware sets them once.
///  </para>
/// </remarks>
public sealed partial class La32
{
    /// <summary>
    ///  The partials.
    /// </summary>
    public const int PartialCount = 32;

    /// <summary>
    ///  The samples made in a second.
    /// </summary>
    public const int SampleRate = 32000;

    private const int SampleUnit = 2048;

    private const int CosineSteps = 4096;
    private const int AttenuationSteps = 64;
    private const int AttenuationRange = 320;

    // A ramp's level has this many bits below the register's eight.
    private const int RampShift = 22;

    // A sample's own speed is that of this pitch.
    private const int SampleRatePitch = 0x5000;

    private const int StoppedPitch = 0xFFFF;

    // The control byte's bits.
    private const int DryFlag = 0x08;
    private const int RingFlag = 0x20;
    private const int SawtoothFlag = 0x40;
    private const int SmoothFlag = 0x40;
    private const int SampleFlag = 0x80;

    private const int LoopFlag = 0x80;

    // The steps the resonance loses in the time of an edge of the wave, by the resonance's upper three bits.
    private static ReadOnlySpan<byte> ResonanceDecay => [64, 32, 24, 16, 10, 6, 4, 2];

    private static readonly float[] s_cosine = MakeCosine();
    private static readonly float[] s_attenuation = MakeAttenuation();
    private static readonly int[] s_rampSpeed = MakeRampSpeeds();
    private static readonly uint[] s_pitch = MakePitches();

    private readonly byte[] _registers = new byte[0x200];
    private readonly Partial[] _partials = new Partial[PartialCount];
    private readonly float[] _samples;

    // What has happened and isn't read yet, a bit for each partial.
    private uint _sampleEnds;
    private uint _amplitudeEnds;
    private uint _filterEnds;

    /// <summary>
    ///  Creates the chip.
    /// </summary>
    /// <param name="samples">The sound ROM, whose length is a power of two.</param>
    public La32(ReadOnlySpan<byte> samples)
    {
        _samples = DecodeSamples(samples);
        Reset();
    }

    /// <summary>
    ///  Gets whether something has happened that <see cref="ReadCause"/> would give.
    /// </summary>
    public bool InterruptRequested => (_sampleEnds | _amplitudeEnds | _filterEnds) != 0;

    /// <summary>
    ///  Gets the left level of the partials that the reverb hears, with a partial at its loudest at about 0.24.
    /// </summary>
    public float ReverbLeft { get; private set; }

    /// <summary>
    ///  Gets the right level of the partials that the reverb hears.
    /// </summary>
    public float ReverbRight { get; private set; }

    /// <summary>
    ///  Gets the left level of the other partials.
    /// </summary>
    public float DryLeft { get; private set; }

    /// <summary>
    ///  Gets the right level of the other partials.
    /// </summary>
    public float DryRight { get; private set; }

    /// <summary>
    ///  Gets the registers as they were written.
    /// </summary>
    public ReadOnlySpan<byte> Registers => _registers;

    /// <summary>
    ///  Stops every partial.
    /// </summary>
    public void Reset()
    {
        Array.Clear(_registers);
        Array.Clear(_partials);
        foreach (ref Partial partial in _partials.AsSpan()) { partial.High = 0.5f; }

        _registers.AsSpan(0xC0, 2 * PartialCount).Fill(0xFF);
        _sampleEnds = _amplitudeEnds = _filterEnds = 0;
        ReverbLeft = ReverbRight = DryLeft = DryRight = 0;
    }

    /// <summary>
    ///  Reads and forgets one thing that has happened.
    /// </summary>
    /// <returns>
    ///  The partial's number and one when its sample has ended. With bit 7 set a ramp has, of the partial in bits 0 to 4:
    ///  the amplitude's with bit 5 set, and otherwise the filter's.
    /// </returns>
    public byte ReadCause()
    {
        if (_sampleEnds != 0)
        {
            int partial = BitOperations.TrailingZeroCount(_sampleEnds);
            _sampleEnds &= _sampleEnds - 1;
            return (byte)(partial + 1);
        }

        if (_amplitudeEnds != 0)
        {
            int partial = BitOperations.TrailingZeroCount(_amplitudeEnds);
            _amplitudeEnds &= _amplitudeEnds - 1;
            return (byte)(0xA0 | partial);
        }

        if (_filterEnds != 0)
        {
            int partial = BitOperations.TrailingZeroCount(_filterEnds);
            _filterEnds &= _filterEnds - 1;
            return (byte)(0x80 | partial);
        }

        return 0;
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register, 0 to 1FFh.</param>
    /// <param name="value">The byte.</param>
    public void Write(int register, byte value)
    {
        register &= 0x1FF;
        _registers[register] = value;
        int index = (register >> 1) & 0x1F;
        ref Partial partial = ref _partials[index];
        bool second = (register & 1) != 0;
        switch (register >> 6)
        {
            case 0:
                // The ramp starts with its second byte, as every routine of the firmware writes them in this order.
                if (second)
                {
                    partial.Filter.Start(_registers[register - 1], value);
                    _filterEnds &= ~(1u << index);
                }

                break;

            case 1:
                if (second)
                {
                    partial.Base = value;
                }
                else
                {
                    partial.High = 0.5f * Attenuate(Math.Max(0, value - 0x80) / 4f);
                }

                break;

            case 2:
                if (second)
                {
                    partial.Amplitude.Start(_registers[register - 1], value);
                    _amplitudeEnds &= ~(1u << index);
                }

                break;

            case 3:
                if (second)
                {
                    SetPitch(ref partial, _registers[register - 1] | (value << 8));
                }

                break;

            case 4:
                if (second)
                {
                    partial.Shape = value;
                }
                else
                {
                    partial.Control = value;
                }

                break;
        }
    }

    /// <summary>
    ///  Makes the next sample.
    /// </summary>
    public void Sample()
    {
        float reverbLeft = 0, reverbRight = 0, dryLeft = 0, dryRight = 0;
        float previous = 0;
        for (int i = 0; i < _partials.Length; i++)
        {
            ref Partial partial = ref _partials[i];
            if (partial.Amplitude.Advance()) { _amplitudeEnds |= 1u << i; }
            if (partial.Filter.Advance()) { _filterEnds |= 1u << i; }

            float level = 0;
            bool odd = (i & 1) != 0;
            int control = partial.Control;
            if (partial.Running)
            {
                level = (control & SampleFlag) != 0 ? PlaySample(ref partial, i) : MakeWave(ref partial);
            }

            if ((control & RingFlag) != 0)
            {
                if (!odd)
                {
                    previous = level;
                    continue;
                }

                level = Wrap(level) * Wrap(previous);
            }

            previous = level;
            if (level == 0) { continue; }

            // Every other four partials come out upside down.
            if ((i & 4) != 0) { level = -level; }
            float left = level * ((control & 7) / 7f);
            float right = level - left;
            if ((control & DryFlag) != 0)
            {
                dryLeft += left;
                dryRight += right;
            }
            else
            {
                reverbLeft += left;
                reverbRight += right;
            }
        }

        // The chip's output has 16 bits, and four partials at their loudest fill it.
        ReverbLeft = Math.Clamp(reverbLeft / 4, -1, 1);
        ReverbRight = Math.Clamp(reverbRight / 4, -1, 1);
        DryLeft = Math.Clamp(dryLeft / 4, -1, 1);
        DryRight = Math.Clamp(dryRight / 4, -1, 1);
    }

    // The ring's multiplier has no room for the peaks of a resonant wave, which come out at the other end.
    private static float Wrap(float level) => level is >= 1 or < -1 ? level - (2 * MathF.Floor((level + 1) / 2)) : level;

    // The factor for a loss in sixteenths of 6 dB.
    private static float Attenuate(float steps)
    {
        int index = (int)((steps * AttenuationSteps) + 0.5f);
        return (uint)index < (uint)s_attenuation.Length ? s_attenuation[index] : 0;
    }

    // The cosine of a part of a circle, 0 or more.
    private static float Cosine(float circle)
    {
        float place = (circle - (int)circle) * CosineSteps;
        int index = (int)place;
        float first = s_cosine[index];
        return first + ((place - index) * (s_cosine[index + 1] - first));
    }

    private static void SetPitch(ref Partial partial, int pitch)
    {
        partial.Running = pitch != StoppedPitch;
        if (!partial.Running)
        {
            partial.Phase = 0;
            partial.Position = 0;
            partial.Ended = false;
            return;
        }

        // A wave takes 65,536 steps, and a pitch of 0 is a step a sample.
        uint mantissa = s_pitch[pitch & 0xFFF];
        int octave = pitch >> 12;
        partial.Step = (uint)(((ulong)mantissa << octave) >> 14);
        partial.SampleStep = ((ulong)mantissa << 2 << octave) >> (SampleRatePitch >> 12);
    }

    private static float MakeWave(ref Partial partial)
    {
        uint phase = partial.Phase;
        partial.Phase = phase + partial.Step;

        float amplitude = partial.Amplitude.Level;
        if (amplitude <= 0) { return 0; }
        amplitude = Attenuate(256 - amplitude);

        // Above the note's own pitch, the filter sets how steep the wave's edges are: each is half a cosine, as long as
        // half a period of the filter's frequency. Below it, a sine is left, which gets 12 dB softer in an octave.
        float filter = partial.Base + partial.Filter.Level - 0x80;
        if (filter < 0)
        {
            amplitude *= Attenuate(-2 * filter);
            filter = 0;
        }

        float edge = 0.5f * Attenuate(filter);
        float high = Math.Max(partial.High, edge);

        // The phase is counted from the middle of the edge that rises.
        float angle = phase / 4294967296f;
        float place = angle + (edge / 2);
        if (place >= 1) { place -= 1; }

        bool falls = place >= high;
        float length = falls ? 1 - high : high;
        float other = 1 - length;
        float time = (falls ? place - high : place) / edge;
        float level = time < 1 ? -Cosine(time / 2) : 1;

        int resonance = partial.Shape & 0x1F;
        float decay = ResonanceDecay[resonance >> 2];
        float loss = 112 - (4 * resonance) + (decay * (time - 0.5f));
        if (loss < 120)
        {
            // Each edge starts a wave at the filter's frequency, which fades in over the edge's second half while the one
            // from the edge before fades out over the first.
            float ring = 0;
            if (time >= 0.5f)
            {
                ring = -Cosine(time / 2) * Gain(loss);
                if (time < 1) { ring *= -Cosine(time / 2); }
            }
            else
            {
                float fade = Cosine(time / 2);
                ring = Cosine((time + (other / edge)) / 2) * Gain(loss + (decay * other / edge)) * fade * fade;
            }

            // It comes in over the filter's first octave.
            if (filter < 16) { ring *= Cosine(1.75f + (filter / 64)); }
            level += ring;
        }

        if (falls) { level = -level; }

        // The sawtooth is the square wave times a cosine, which turns the half below zero over and so gives two teeth a
        // period. The firmware sets its pitch an octave lower for that.
        if ((partial.Control & SawtoothFlag) != 0) { level *= Cosine(angle); }
        return level * amplitude;
    }

    private static float Gain(float loss) => loss >= 0 ? Attenuate(loss) : 1 / Attenuate(-loss);

    private float PlaySample(ref Partial partial, int index)
    {
        int length = SampleUnit << ((partial.Shape >> 4) & 7);
        bool loops = (partial.Shape & LoopFlag) != 0;
        long position = (long)(partial.Position >> 32);
        if (position >= length)
        {
            if (!loops)
            {
                if (!partial.Ended)
                {
                    partial.Ended = true;
                    _sampleEnds |= 1u << index;
                }

                return 0;
            }

            position %= length;
            partial.Position = ((ulong)position << 32) | (uint)partial.Position;
        }

        float fraction = (uint)partial.Position / 4294967296f;
        partial.Position += partial.SampleStep;

        // A sample has no filter, and its amplitude uses the filter's ramp.
        float amplitude = partial.Filter.Level;
        if (amplitude <= 0) { return 0; }

        int start = partial.Base * SampleUnit;
        int mask = _samples.Length - 1;
        float level = _samples[(start + (int)position) & mask];
        if ((partial.Control & SmoothFlag) != 0)
        {
            int next = (int)position + 1;
            if (next == length) { next = loops ? 0 : (int)position; }
            level += fraction * (_samples[(start + next) & mask] - level);
        }

        return level * Attenuate(256 - amplitude);
    }

    /// <summary>
    ///  Decodes the sound ROM's samples. Each is two bytes, first the one on the data lines D8 to D15: bit 15 is the
    ///  sign, and the rest the logarithm of the level, 2,048 steps for 6 dB, with its bits in the order the board wires
    ///  them.
    /// </summary>
    private static float[] DecodeSamples(ReadOnlySpan<byte> data)
    {
        ReadOnlySpan<byte> order = [6, 14, 13, 12, 11, 10, 9, 8, 5, 4, 3, 2, 1, 0, 7];
        float[] samples = new float[data.Length / 2];
        for (int i = 0; i < samples.Length; i++)
        {
            int word = (data[2 * i] << 8) | data[(2 * i) + 1];
            int logarithm = 0;
            foreach (byte bit in order)
            {
                logarithm = (logarithm << 1) | ((word >> bit) & 1);
            }

            float level = MathF.Pow(2, (logarithm - 32768) / 2048f);
            samples[i] = (word & 0x8000) != 0 ? -level : level;
        }

        return samples;
    }

    private static float[] MakeCosine()
    {
        float[] table = new float[CosineSteps + 1];
        for (int i = 0; i < table.Length; i++)
        {
            table[i] = (float)Math.Cos(2 * Math.PI * i / CosineSteps);
        }

        return table;
    }

    private static float[] MakeAttenuation()
    {
        float[] table = new float[AttenuationRange * AttenuationSteps];
        for (int i = 0; i < table.Length; i++)
        {
            table[i] = (float)Math.Pow(2, -i / (16.0 * AttenuationSteps));
        }

        return table;
    }

    private static int[] MakeRampSpeeds()
    {
        int[] table = new int[0x80];
        for (int i = 1; i < table.Length; i++)
        {
            table[i] = (int)Math.Round(Math.Pow(2, ((i - 64) / 8.0) - 7 + RampShift));
        }

        return table;
    }

    private static uint[] MakePitches()
    {
        uint[] table = new uint[0x1000];
        for (int i = 0; i < table.Length; i++)
        {
            table[i] = (uint)Math.Round(Math.Pow(2, 30 + (i / 4096.0)));
        }

        return table;
    }
}
