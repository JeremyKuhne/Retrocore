// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The YM3812 against the figures in Yamaha's application manual, whose times are for a clock of 3.6 MHz: 50,000
///  samples a second.
/// </summary>
[TestClass]
public class Ym3812Tests
{
    private const double SampleRate = 50000;

    // A channel's slot at its loudest, as the converter has it.
    private const double Loudest = 4080 / 32768.0;

    // Table 3-6's attack times from 96 dB to full level, for the rates 15-3 to 1-0, in milliseconds.
    private static readonly double[] s_attackTimes =
    [
        0.00, 0.00, 0.00, 0.00,
        0.20, 0.24, 0.30, 0.38,
        0.42, 0.46, 0.56, 0.70,
        0.80, 0.92, 1.12, 1.40,
        1.56, 1.84, 2.20, 2.76,
        3.12, 3.68, 4.40, 5.52,
        6.24, 7.36, 8.80, 11.04,
        12.48, 14.72, 17.60, 22.08,
        24.96, 29.44, 35.20, 44.16,
        49.92, 58.88, 70.40, 88.32,
        99.84, 117.76, 140.80, 176.64,
        199.68, 235.52, 281.60, 353.28,
        399.36, 471.04, 563.20, 706.56,
        798.72, 942.08, 1126.40, 1413.12,
        1597.44, 1884.16, 2252.80, 2826.24
    ];

    // Its decay times from full level to 96 dB. They are those of 480 of the envelope's 512 steps.
    private static readonly double[] s_decayTimes =
    [
        2.40, 2.40, 2.40, 2.40,
        2.74, 3.20, 3.84, 4.80,
        5.48, 6.40, 7.68, 9.60,
        10.96, 12.80, 15.36, 19.20,
        21.92, 25.56, 30.68, 38.36,
        43.84, 51.12, 61.36, 76.72,
        87.68, 102.24, 122.72, 153.44,
        175.36, 204.48, 245.44, 306.88,
        350.72, 408.96, 490.88, 613.76,
        701.44, 817.92, 981.76, 1227.52,
        1402.88, 1635.84, 1963.52, 2455.04,
        2805.76, 3271.68, 3927.04, 4910.08,
        5611.52, 6543.36, 7854.08, 9820.16,
        11223.04, 13086.72, 15708.16, 19640.32,
        22446.08, 26173.44, 31416.32, 39280.64
    ];

    // Table 3-5: the attenuation for 3 dB an octave by octave and the frequency number's top four bits, in decibels.
    private static readonly double[][] s_keyScale =
    [
        [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        [0, 0, 0, 0, 0, 0, 0, 0, 0, 0.75, 1.125, 1.5, 1.875, 2.25, 2.625, 3],
        [0, 0, 0, 0, 0, 1.125, 1.875, 2.625, 3, 3.75, 4.125, 4.5, 4.875, 5.25, 5.625, 6],
        [0, 0, 0, 1.875, 3, 4.125, 4.875, 5.625, 6, 6.75, 7.125, 7.5, 7.875, 8.25, 8.625, 9],
        [0, 0, 3, 4.875, 6, 7.125, 7.875, 8.625, 9, 9.75, 10.125, 10.5, 10.875, 11.25, 11.625, 12],
        [0, 3, 6, 7.875, 9, 10.125, 10.875, 11.625, 12, 12.75, 13.125, 13.5, 13.875, 14.25, 14.625, 15],
        [0, 6, 9, 10.875, 12, 13.125, 13.875, 14.625, 15, 15.75, 16.125, 16.5, 16.875, 17.25, 17.625, 18],
        [0, 9, 12, 13.875, 15, 16.125, 16.875, 17.625, 18, 18.75, 19.125, 19.5, 19.875, 20.25, 20.625, 21]
    ];

    /// <summary>
    ///  A chip just reset is silent, with every register 0. The status's bits 1 and 2 are always 1.
    /// </summary>
    [TestMethod]
    public void SilentAfterReset()
    {
        Ym3812 chip = new();
        Samples(chip, 1000).Should().OnlyContain(s => s == 0);

        PlayPlain(chip, octave: 4, frequency: 577);
        Set(chip, 0x02, 0xFF);
        Set(chip, 0x04, 0x01);
        Samples(chip, 1000).Any(s => s != 0).Should().BeTrue();
        chip.Status.Should().Be(0xC6);

        chip.Reset();
        chip.Status.Should().Be(0x06);
        Enumerable.Range(0, 256).Should().OnlyContain(r => chip.Register(r) == 0);
        Samples(chip, 1000).Should().OnlyContain(s => s == 0);
        chip.Status.Should().Be(0x06);
    }

    /// <summary>
    ///  Matches the samples and timer status recorded before caching the envelope and vibrato steps.
    /// </summary>
    /// <param name="seed">The register sequence's seed.</param>
    /// <param name="expected">The original output and status trace hash.</param>
    [TestMethod]
    [DataRow(1289, "A609624C3D21D5B6")]
    [DataRow(7531, "82AB8C1933FF9DE6")]
    public void RegisterWritesMatchTheOriginalSampleTrace(int seed, string expected)
    {
        Ym3812 chip = new();
        Random random = new(seed);
        ulong trace = 0;
        int[] slotRegisters = [0x20, 0x40, 0x60, 0x80, 0xE0];
        int[] channelRegisters = [0xA0, 0xB0, 0xC0];
        int[] globalRegisters = [0x01, 0x02, 0x03, 0x04, 0x08, 0xBD];

        Run(50_000);
        Set(chip, 0x01, 0x20);
        Set(chip, 0xBD, 0xC0);
        for (int channel = 0; channel < Ym3812.Channels; channel++)
        {
            int offset = ((channel / 3) * 8) + (channel % 3);
            for (int op = 0; op <= 3; op += 3)
            {
                Set(chip, 0x20 + offset + op, (byte)(0xF1 + channel));
                Set(chip, 0x40 + offset + op, (byte)((channel % 4) << 6));
                Set(chip, 0x60 + offset + op, (byte)(0xF0 + channel));
                Set(chip, 0x80 + offset + op, 0x41);
                Set(chip, 0xE0 + offset + op, (byte)((channel + op) % 4));
            }

            Set(chip, 0xA0 + channel, (byte)(0xFF - (11 * channel)));
            Set(chip, 0xB0 + channel, (byte)(0x3F - (channel % 4)));
            Set(chip, 0xC0 + channel, (byte)((2 * (channel % 8)) + (channel % 2)));
        }

        // Cross the chip's complete envelope/vibrato/tremolo cycle while notes are held.
        Run(seed == 1289 ? 3_442_000 : 100_000);
        for (int channel = 6; channel < Ym3812.Channels; channel++) { Set(chip, 0xB0 + channel, 0x1F); }
        Set(chip, 0xBD, 0xFF);
        Run(8_201);
        Set(chip, 0xBD, 0x3F);
        Set(chip, 0x08, 0xC0);
        Set(chip, 0x02, 0xFE);
        Set(chip, 0x03, 0xFF);
        Set(chip, 0x04, 0x03);
        Run(4_103);

        for (int write = 0; write < 2_000; write++)
        {
            if (write is 711 or 1_369) { chip.Reset(); }
            int register = random.Next(8) switch
            {
                < 5 => slotRegisters[random.Next(slotRegisters.Length)] + (random.Next(3) * 8) + random.Next(6),
                < 7 => channelRegisters[random.Next(channelRegisters.Length)] + random.Next(Ym3812.Channels),
                _ => globalRegisters[random.Next(globalRegisters.Length)]
            };

            Set(chip, register, (byte)random.Next(256));
            Run(random.Next(258));
        }

        chip.Reset();
        Run(50_000);
        Assert.AreEqual(expected, trace.ToString("X16"));

        void Run(int samples)
        {
            for (int i = 0; i < samples; i++)
            {
                chip.Sample();
                trace = (trace * 1_099_511_628_211) ^ (uint)BitConverter.SingleToInt32Bits(chip.Output);
                trace = (trace * 1_099_511_628_211) ^ chip.Status;
            }
        }
    }

    /// <summary>
    ///  The notes of table 3-7 sound at their pitches.
    /// </summary>
    /// <param name="frequency">The frequency number.</param>
    /// <param name="hertz">The table's pitch, in octave 4.</param>
    [TestMethod]
    [DataRow(363, 277.2)]
    [DataRow(385, 293.7)]
    [DataRow(408, 311.1)]
    [DataRow(432, 329.6)]
    [DataRow(458, 349.2)]
    [DataRow(485, 370.0)]
    [DataRow(514, 392.0)]
    [DataRow(544, 415.3)]
    [DataRow(577, 440.0)]
    [DataRow(611, 466.2)]
    [DataRow(647, 493.9)]
    [DataRow(686, 523.3)]
    [DataRow(727, 554.4)]
    [DataRow(770, 587.3)]
    [DataRow(816, 622.2)]
    [DataRow(864, 659.3)]
    [DataRow(916, 698.5)]
    [DataRow(970, 740.0)]
    public void NotesSoundAtTheirPitches(int frequency, double hertz)
    {
        Ym3812 chip = new();
        PlayPlain(chip, octave: 4, frequency);
        (Rises(Samples(chip, 100000)) / 2.0).Should().BeApproximately(hertz, 1);
    }

    /// <summary>
    ///  An octave doubles the pitch, and MULTI multiplies it as table 3-1 says.
    /// </summary>
    /// <param name="octave">The octave.</param>
    /// <param name="multiple">MULTI.</param>
    /// <param name="hertz">The pitch.</param>
    [TestMethod]
    [DataRow(5, 1, 880.0)]
    [DataRow(1, 1, 55.0)]
    [DataRow(4, 0, 220.0)]
    [DataRow(2, 2, 220.0)]
    [DataRow(2, 9, 990.0)]
    [DataRow(2, 10, 1100.0)]
    [DataRow(2, 11, 1100.0)]
    [DataRow(2, 12, 1320.0)]
    [DataRow(2, 13, 1320.0)]
    [DataRow(2, 14, 1650.0)]
    [DataRow(2, 15, 1650.0)]
    public void OctavesAndMultiplesMoveThePitch(int octave, int multiple, double hertz)
    {
        Ym3812 chip = new();
        PlayPlain(chip, octave, frequency: 577, multiple);
        (Rises(Samples(chip, 100000)) / 2.0).Should().BeApproximately(hertz, (hertz * 0.002) + 0.6);
    }

    /// <summary>
    ///  Each bit of the total level takes off what table 3-3 says.
    /// </summary>
    /// <param name="level">The level.</param>
    /// <param name="decibels">The attenuation.</param>
    [TestMethod]
    [DataRow(1, 0.75)]
    [DataRow(2, 1.5)]
    [DataRow(4, 3.0)]
    [DataRow(8, 6.0)]
    [DataRow(16, 12.0)]
    [DataRow(32, 24.0)]
    [DataRow(40, 30.0)]
    public void TotalLevelLowersTheSound(int level, double decibels)
    {
        Ym3812 chip = new();
        PlayPlain(chip, octave: 4, frequency: 577);
        Peak(chip).Should().BeApproximately(Loudest, 0.0002);
        Set(chip, 0x43, (byte)level);
        Decibels(Peak(chip)).Should().BeApproximately(decibels, 0.3);
    }

    /// <summary>
    ///  The key scale lowers high notes as table 3-5 has it for 3 dB an octave, which is setting 1. Setting 2 takes off
    ///  half of that and 3 twice as much.
    /// </summary>
    [TestMethod]
    public void KeyScaleLowersHighNotes()
    {
        for (int octave = 0; octave < 8; octave++)
        {
            for (int top = 1; top < 16; top++)
            {
                double expected = s_keyScale[octave][top];
                Level(1).Should().BeApproximately(expected, 0.4, $"octave {octave}, number {top}");
                Level(2).Should().BeApproximately(expected / 2, 0.4, $"octave {octave}, number {top}");
                if (expected < 15)
                {
                    Level(3).Should().BeApproximately(expected * 2, 0.6, $"octave {octave}, number {top}");
                }

                double Level(int scale)
                {
                    Ym3812 chip = new();
                    Set(chip, 0x43, (byte)(scale << 6));

                    // The multiple keeps the low notes' waves short enough to have peaks in the samples.
                    PlayPlain(chip, octave, (top << 6) | 1, multiple: octave < 4 ? 15 : 1, keepLevel: true);
                    return Decibels(Peak(chip, 4000));
                }
            }
        }
    }

    /// <summary>
    ///  A decay takes table 3-6's time at every rate. It is measured over its first 24 dB.
    /// </summary>
    /// <param name="high">The rate's high four bits.</param>
    [TestMethod]
    [DataRow(15)]
    [DataRow(14)]
    [DataRow(13)]
    [DataRow(12)]
    [DataRow(11)]
    [DataRow(10)]
    [DataRow(9)]
    [DataRow(8)]
    [DataRow(7)]
    [DataRow(6)]
    [DataRow(5)]
    [DataRow(4)]
    [DataRow(3)]
    [DataRow(2)]
    [DataRow(1)]
    public void DecayTakesTheTablesTime(int high)
    {
        for (int low = 0; low < 4; low++)
        {
            double samples = s_decayTimes[((15 - high) * 4) + 3 - low] * SampleRate / 1000 * 128 / 480;
            Ym3812 chip = new();
            int period = PlayAtRate(chip, high, low, isAttack: false);
            int reached = 0;
            for (int i = 1, quiet = 0; quiet <= period; i++)
            {
                quiet++;
                if (Next(chip) > Loudest / 16)
                {
                    reached = i;
                    quiet = 0;
                }
            }

            ((double)reached).Should().BeApproximately(samples, (samples * 0.01) + period + 1, $"rate {high}-{low}");
        }
    }

    /// <summary>
    ///  An attack takes table 3-6's time from silence to full level at every rate.
    /// </summary>
    /// <param name="high">The rate's high four bits.</param>
    [TestMethod]
    [DataRow(15)]
    [DataRow(14)]
    [DataRow(13)]
    [DataRow(12)]
    [DataRow(11)]
    [DataRow(10)]
    [DataRow(9)]
    [DataRow(8)]
    [DataRow(7)]
    [DataRow(6)]
    [DataRow(5)]
    [DataRow(4)]
    [DataRow(3)]
    [DataRow(2)]
    [DataRow(1)]
    public void AttackTakesTheTablesTime(int high)
    {
        for (int low = 0; low < 4; low++)
        {
            double samples = s_attackTimes[((15 - high) * 4) + 3 - low] * SampleRate / 1000;
            Ym3812 chip = new();
            int period = PlayAtRate(chip, high, low, isAttack: true);
            int reached = 1;
            while (Next(chip) < Loudest * 0.99) { reached++; }
            ((double)reached).Should().BeApproximately(samples, (samples * 0.05) + period + 1, $"rate {high}-{low}");
        }
    }

    /// <summary>
    ///  The key scale of the rates is a quarter of the keyboard's split number, or all of it with KSR on, and NOTE SEL
    ///  picks the frequency number's bit that the split takes: the first, or the second with NOTE SEL on.
    /// </summary>
    /// <param name="control">The carrier's KSR.</param>
    /// <param name="mode">NOTE SEL.</param>
    /// <param name="frequency">The frequency number.</param>
    /// <param name="offset">What octave 6 adds to the rate.</param>
    [TestMethod]
    [DataRow(0x00, 0x00, 0x200, 3)]
    [DataRow(0x00, 0x40, 0x200, 3)]
    [DataRow(0x10, 0x00, 0x200, 13)]
    [DataRow(0x10, 0x00, 0x300, 13)]
    [DataRow(0x10, 0x00, 0x100, 12)]
    [DataRow(0x10, 0x40, 0x100, 13)]
    [DataRow(0x10, 0x40, 0x200, 12)]
    public void KeyScaleQuickensTheRates(int control, int mode, int frequency, int offset)
    {
        Ym3812 chip = new();
        Set(chip, 0x08, (byte)mode);
        Set(chip, 0x01, 0x20);
        Set(chip, 0xE3, 0x02);
        Set(chip, 0x23, (byte)(control | 8));
        Set(chip, 0x63, 0xF4);
        Set(chip, 0x83, 0xF0);
        PlayNote(chip, octave: 6, frequency);

        // Rate 4 is 16 before the offset.
        int rate = 16 + offset;
        double samples = s_decayTimes[63 - rate] * SampleRate / 1000 * 128 / 480;
        double[] sound = Samples(chip, (int)(samples * 1.5));
        int last = Array.FindLastIndex(sound, s => s > Loudest / 16);
        last.Should().BeInRange((int)(samples * 0.98), (int)(samples * 1.02));
    }

    /// <summary>
    ///  Rate 0 holds the envelope, whatever the key scale.
    /// </summary>
    [TestMethod]
    public void RateZeroHolds()
    {
        Ym3812 chip = new();
        Set(chip, 0x23, 0x11);
        Set(chip, 0x63, 0xF0);
        Set(chip, 0x83, 0xF0);
        PlayNote(chip, octave: 7, frequency: 1000);
        Samples(chip, 50000);
        Peak(chip).Should().BeApproximately(Loudest, 0.0002);

        chip.Reset();
        Set(chip, 0x23, 0x11);
        Set(chip, 0x63, 0x00);
        PlayNote(chip, octave: 7, frequency: 1000);
        Samples(chip, 50000).Should().OnlyContain(s => s == 0);
    }

    /// <summary>
    ///  A continuing sound holds at its sustain level, and fades at its release rate once the key is up. A diminishing
    ///  one fades at once.
    /// </summary>
    /// <param name="sustain">The sustain level.</param>
    /// <param name="decibels">What it takes off.</param>
    [TestMethod]
    [DataRow(1, 3.0)]
    [DataRow(2, 6.0)]
    [DataRow(4, 12.0)]
    [DataRow(8, 24.0)]
    public void SustainLevelHoldsOrFades(int sustain, double decibels)
    {
        // Release rate 8 takes 306.88 ms for 90 dB, with no offset in octave 1.
        Ym3812 held = Play(0x20);
        Decibels(Peak(held)).Should().BeApproximately(decibels, 0.4);
        Samples(held, 50000);
        double level = Peak(held);
        Decibels(level).Should().BeApproximately(decibels, 0.4);
        Set(held, 0xB0, (1 << 2) | 2);
        Samples(held, (int)(0.30688 * SampleRate * 12 / 90) - 250);
        Decibels(Peak(held, 500)).Should().BeApproximately(decibels + 12, 1.5);

        Ym3812 fading = Play(0x00);
        Samples(fading, 20000);
        Peak(fading).Should().Be(0);

        Ym3812 Play(int control)
        {
            Ym3812 chip = new();
            Set(chip, 0x23, (byte)(control | 15));
            Set(chip, 0x63, 0xFF);
            Set(chip, 0x83, (byte)((sustain << 4) | 8));
            PlayNote(chip, octave: 1, frequency: 577);
            Samples(chip, 200);
            return chip;
        }
    }

    /// <summary>
    ///  Sustain level 15 is 93 dB, which is silence, and not 45.
    /// </summary>
    [TestMethod]
    public void LastSustainLevelIsSilent()
    {
        Ym3812 chip = new();
        Set(chip, 0x23, 0x21);
        Set(chip, 0x63, 0xFF);
        Set(chip, 0x83, 0xE0);
        PlayNote(chip, octave: 4, frequency: 577);
        Samples(chip, 500);
        Peak(chip).Should().BeGreaterThan(0);
        Set(chip, 0x83, 0xF0);
        Set(chip, 0xB0, 0x00);
        Samples(chip, 1);
        PlayNote(chip, octave: 4, frequency: 577);
        Samples(chip, 500);
        Samples(chip, 2000).Should().OnlyContain(s => s == 0);
    }

    /// <summary>
    ///  The four waves are table 3-10's: a sine, its upper half, both halves turned up, and each rising quarter. They
    ///  need bit 5 of register 1.
    /// </summary>
    [TestMethod]
    public void WavesHaveTheirShapes()
    {
        // A period of 256 samples: frequency number 512 in octave 3.
        double[] sine = Wave(0, 0x20);
        Wave(3, 0x00).Should().Equal(sine);
        for (int i = 0; i < 256; i++)
        {
            sine[i].Should().BeApproximately(Loudest * Math.Sin(2 * Math.PI * (i + 1) / 256), 0.003);
        }

        double[] half = Wave(1, 0x20);
        double[] whole = Wave(2, 0x20);
        double[] quarter = Wave(3, 0x20);
        for (int i = 0; i < 255; i++)
        {
            int place = i + 1;
            half[i].Should().Be(place < 128 ? sine[i] : 0);
            whole[i].Should().BeApproximately(Math.Abs(sine[i]), 0.0003);
            quarter[i].Should().Be(place % 128 < 64 ? whole[i] : 0);
        }

        static double[] Wave(byte wave, byte select)
        {
            Ym3812 chip = new();
            Set(chip, 0x01, select);
            Set(chip, 0xE3, wave);
            PlayPlain(chip, octave: 3, frequency: 512, skip: 0);
            return Samples(chip, 256);
        }
    }

    /// <summary>
    ///  A modulator adds harmonics to its carrier, more with feedback. With the other connection both are heard.
    /// </summary>
    [TestMethod]
    public void ConnectionAndFeedbackShapeTheSound()
    {
        Harmonics(level: 63, connection: 0, attack: 0).Should().Be(1);
        int bent = Harmonics(level: 24, connection: 0);
        bent.Should().BeGreaterThan(2);
        Harmonics(level: 24, connection: 7 << 1).Should().BeGreaterThan(bent);

        // The modulator sounds an octave higher.
        Harmonics(level: 0, connection: 1, multiple: 2).Should().Be(2);

        static int Harmonics(byte level, byte connection, int multiple = 1, byte attack = 0xF0)
        {
            Ym3812 chip = new();
            Set(chip, 0x20, (byte)(0x20 | multiple));
            Set(chip, 0x40, level);
            Set(chip, 0x60, attack);
            Set(chip, 0xC0, connection);
            PlayPlain(chip, octave: 3, frequency: 512);
            return CountHarmonics(Samples(chip, 256));
        }
    }

    /// <summary>
    ///  A modulator at full level bends itself by table 3-8's angles, pi/16 with the weakest feedback to 4 pi with the
    ///  strongest. The weak ones are compared with the table, and the strong ones only must bend much.
    /// </summary>
    [TestMethod]
    public void FeedbackBendsByTheTablesAngle()
    {
        for (int feedback = 1; feedback < 8; feedback++)
        {
            Ym3812 chip = new();
            Set(chip, 0x20, 0x21);
            Set(chip, 0x60, 0xF0);
            Set(chip, 0xC0, (byte)((feedback << 1) | 1));
            Set(chip, 0x43, 63);
            PlayNote(chip, octave: 0, frequency: 64);
            double[] sound = Samples(chip, 16384);

            // The slowest wave of 2^19 / 32 samples: y = sin(x + b y), solved at the start, where y is small. Its
            // slope there is 1 / (1 - b), so weak feedback steepens it.
            double bend = Math.PI / 16 * (1 << (feedback - 1));
            if (bend < 0.9)
            {
                double x = 2 * Math.PI * 200 / 16384;
                double y = x;
                for (int i = 0; i < 1000; i++) { y = Math.Sin(x + (bend * y)); }
                sound[199].Should().BeApproximately(Loudest * y, Loudest * 0.03, $"feedback {feedback}");
            }
            else
            {
                sound.Take(200).Max().Should().BeGreaterThan(Loudest * 0.3, $"feedback {feedback}");
            }
        }
    }

    /// <summary>
    ///  The tremolo runs at 3.7 Hz and takes off up to 4.8 dB, or 1 dB.
    /// </summary>
    /// <param name="depth">AM-DEPTH.</param>
    /// <param name="decibels">The manual's depth.</param>
    [TestMethod]
    [DataRow(0x80, 4.8)]
    [DataRow(0x00, 1.0)]
    public void TremoloHasItsSpeedAndDepth(int depth, double decibels)
    {
        Ym3812 chip = new();
        Set(chip, 0xBD, (byte)depth);
        PlayPlain(chip, octave: 6, frequency: 512, multiple: 1, control: 0xA0);
        double[] peaks = [.. Samples(chip, 200000).Chunk(80).Select(c => c.Max())];
        Decibels(peaks.Max()).Should().BeApproximately(0, 0.1);
        Decibels(peaks.Min()).Should().BeApproximately(decibels, 0.3);

        double middle = (peaks.Max() + peaks.Min()) / 2;
        IEnumerable<int> later = Enumerable.Range(1, peaks.Length - 1);
        int[] rises = [.. later.Where(i => peaks[i] > middle && peaks[i - 1] <= middle)];
        double seconds = (rises[^1] - rises[0]) * 80 / SampleRate;
        ((rises.Length - 1) / seconds).Should().BeApproximately(3.7, 0.1);
    }

    /// <summary>
    ///  The vibrato moves the pitch by up to 14 cents each way, or 7, 6 times a second.
    /// </summary>
    /// <param name="depth">VIB-DEPTH.</param>
    /// <param name="cents">The manual's depth.</param>
    [TestMethod]
    [DataRow(0x40, 14.0)]
    [DataRow(0x00, 7.0)]
    public void VibratoHasItsSpeedAndDepth(int depth, double cents)
    {
        // The number's top three bits are exactly 1/128 of it.
        Ym3812 chip = new();
        Set(chip, 0xBD, (byte)depth);
        PlayPlain(chip, octave: 7, frequency: 512, multiple: 2, control: 0x60, skip: 0);

        // The waves take 8 samples. The pitch is constant for 1,024 samples at a time, so count them there.
        double[] cycle = Samples(chip, 8192 * 8);
        double[] pitches = [.. cycle.Chunk(1024).Select(PitchOf)];
        double plain = 0.125;
        (1200 * Math.Log2(pitches.Max() / plain)).Should().BeApproximately(cents, 1);
        (1200 * Math.Log2(plain / pitches.Min())).Should().BeApproximately(cents, 1);

        // 6.1 Hz: the pitches repeat every eighth.
        for (int i = 8; i < pitches.Length; i++) { pitches[i].Should().BeApproximately(pitches[i - 8], 0.00002); }

        // The waves in a sample, from how far the wave's angle turns between two spans.
        static double PitchOf(double[] samples)
        {
            const int Span = 256;
            double first = PhaseAt(samples.AsSpan(0, Span));
            double second = PhaseAt(samples.AsSpan(Span, Span));
            double turn = second - first;
            turn -= Math.Round(turn);
            return 0.125 + (turn / Span);
        }

        static double PhaseAt(ReadOnlySpan<double> samples)
        {
            double sine = 0;
            double cosine = 0;
            for (int i = 0; i < samples.Length; i++)
            {
                (double s, double c) = Math.SinCos(2 * Math.PI * i / 8);
                sine += samples[i] * s;
                cosine += samples[i] * c;
            }

            return Math.Atan2(cosine, sine) / (2 * Math.PI);
        }
    }

    /// <summary>
    ///  Each rhythm sound plays on its own bit of <c>$BD</c>, from table 3-9's slot, and louder than a channel.
    /// </summary>
    /// <param name="bit">The sound's bit.</param>
    /// <param name="slot">Its slot's register offset, of the bass drum's two the one that is heard.</param>
    [TestMethod]
    [DataRow(0x10, 0x13)]
    [DataRow(0x08, 0x14)]
    [DataRow(0x04, 0x12)]
    [DataRow(0x02, 0x15)]
    [DataRow(0x01, 0x11)]
    public void RhythmSoundsPlayFromTheirSlots(int bit, int slot)
    {
        int[] slots = [0x10, 0x11, 0x12, 0x13, 0x14, 0x15];
        Play(0, 0).Should().Be(0);
        Play(bit, 0).Should().BeGreaterThan(1.8 * Loudest);
        Play(bit, 0, slot).Should().BeLessThan(0.01 * Loudest);
        Play(bit, 0, [.. slots.Where(s => s != slot)]).Should().BeGreaterThan(1.8 * Loudest);

        double Play(int bits, int skip, params int[] quiet)
        {
            Ym3812 chip = new();
            foreach (int s in slots)
            {
                Set(chip, 0x20 + s, 0x21);
                Set(chip, 0x40 + s, (byte)(quiet.Contains(s) ? 63 : 0));
                Set(chip, 0x60 + s, 0xF0);
                Set(chip, 0x80 + s, 0x0F);
            }

            Set(chip, 0xA6, 0x20);
            Set(chip, 0xB6, 0x09);
            Set(chip, 0xA7, 0x50);
            Set(chip, 0xB7, 0x09);
            Set(chip, 0xA8, 0xC0);
            Set(chip, 0xB8, 0x05);
            Set(chip, 0xBD, 0x20);
            Samples(chip, 100 + skip).Should().OnlyContain(s => s == 0);
            Set(chip, 0xBD, (byte)(0x20 | bits));
            return Samples(chip, 4000).Max(Math.Abs);
        }
    }

    /// <summary>
    ///  A carrier hears its modulator a sample late, and so does the converter when both are heard.
    /// </summary>
    [TestMethod]
    public void ModulatorIsHeardASampleLate()
    {
        // Both slots play the same wave, side by side, and then each alone.
        double[] modulator = Play(0, 63);
        double[] carrier = Play(63, 0);
        modulator[0].Should().Be(0);
        for (int i = 0; i < 200; i++) { modulator[i + 1].Should().Be(carrier[i]); }

        static double[] Play(byte modulatorLevel, byte carrierLevel)
        {
            Ym3812 chip = new();
            Set(chip, 0xC0, 0x01);
            Set(chip, 0x20, 0x21);
            Set(chip, 0x23, 0x21);
            Set(chip, 0x40, modulatorLevel);
            Set(chip, 0x43, carrierLevel);
            Set(chip, 0x60, (byte)(modulatorLevel == 0 ? 0xF0 : 0));
            Set(chip, 0x63, (byte)(carrierLevel == 0 ? 0xF0 : 0));
            PlayNote(chip, octave: 4, frequency: 577);
            return Samples(chip, 201);
        }
    }

    /// <summary>
    ///  The bass drum's modulator is never heard, also with the connection that lets a channel's be.
    /// </summary>
    [TestMethod]
    public void BassDrumsModulatorIsSilent()
    {
        Ym3812 chip = new();
        Set(chip, 0xC6, 0x01);
        Set(chip, 0x30, 0x21);
        Set(chip, 0x70, 0xF0);
        Set(chip, 0xBD, 0x20);
        PlayNote(chip, 4, 577, channel: 6);
        Samples(chip, 1000).Should().OnlyContain(s => s == 0);

        // Without the rhythm sounds it is.
        Set(chip, 0xBD, 0x00);
        Samples(chip, 1000).Max().Should().BeGreaterThan(Loudest * 0.9);
    }

    /// <summary>
    ///  A note that is cut off when the rhythm sounds are turned on leaves nothing to hear when they are turned off.
    /// </summary>
    /// <param name="channel">The note's channel.</param>
    [TestMethod]
    [DataRow(7)]
    [DataRow(8)]
    public void NothingIsLeftWhenRhythmSoundsAreTurnedOff(int channel)
    {
        Ym3812 chip = new();
        Set(chip, 0xC0 + channel, 0x01);
        Set(chip, 0x2A + channel, 0x21);
        Set(chip, 0x6A + channel, 0xF0);
        Set(chip, 0x8A + channel, 0x0F);
        PlayNote(chip, 4, 577, channel);
        Samples(chip, 30).Max().Should().BeGreaterThan(Loudest / 2);
        Set(chip, 0xB0 + channel, 0x00);
        Set(chip, 0xBD, 0x20);
        Samples(chip, 1000);
        Set(chip, 0xBD, 0x00);
        Samples(chip, 1000).Should().OnlyContain(s => s == 0);
    }

    /// <summary>
    ///  The timers count 80 and 320 microseconds, 4 and 16 samples, and go on by themselves.
    /// </summary>
    /// <param name="timer">1 or 2.</param>
    /// <param name="value">Its register.</param>
    /// <param name="samples">Its time in samples.</param>
    [TestMethod]
    [DataRow(1, 0xFF, 4)]
    [DataRow(1, 0xF0, 64)]
    [DataRow(1, 0x00, 1024)]
    [DataRow(2, 0xFF, 16)]
    [DataRow(2, 0xF0, 256)]
    [DataRow(2, 0x00, 4096)]
    public void TimersTakeTheirTimes(int timer, int value, int samples)
    {
        byte flag = timer == 1 ? (byte)0xC6 : (byte)0xA6;
        Ym3812 chip = new();
        Set(chip, 1 + timer, (byte)value);
        Set(chip, 0x04, (byte)timer);
        for (int turn = 0; turn < 3; turn++)
        {
            Samples(chip, samples - 1);
            chip.Status.Should().Be(0x06);
            chip.Interrupt.Should().BeFalse();
            Samples(chip, 1);
            chip.Status.Should().Be(flag);
            chip.Interrupt.Should().BeTrue();

            // The reset leaves the timer running, and its other bits don't count.
            Set(chip, 0x04, 0x80);
            chip.Status.Should().Be(0x06);
        }
    }

    /// <summary>
    ///  A masked timer's flag stays 0, a stopped timer doesn't count, and a flag stays until it is reset.
    /// </summary>
    [TestMethod]
    public void TimersCanBeMaskedAndStopped()
    {
        Ym3812 chip = new();
        Set(chip, 0x02, 0xFE);
        Set(chip, 0x03, 0xFF);
        Set(chip, 0x04, 0x43);
        Samples(chip, 100);
        chip.Status.Should().Be(0xA6);

        Set(chip, 0x04, 0x03);
        Samples(chip, 100);
        chip.Status.Should().Be(0xE6);

        Set(chip, 0x04, 0x00);
        Samples(chip, 100);
        chip.Status.Should().Be(0xE6);
        Set(chip, 0x04, 0x60);
        chip.Status.Should().Be(0x06);
        Set(chip, 0x04, 0x00);
        Samples(chip, 5000);
        chip.Status.Should().Be(0x06);
    }

    /// <summary>
    ///  What Ad Lib's <c>TEST.EXE</c> does to find its card: timer 1 set to 80 microseconds must raise its flag alone.
    /// </summary>
    [TestMethod]
    public void AdLibsTestFindsTheChip()
    {
        Ym3812 chip = new();
        Set(chip, 0x04, 0x60);
        Set(chip, 0x04, 0x80);
        (chip.Status & 0xE0).Should().Be(0);
        Set(chip, 0x02, 0xFF);
        Set(chip, 0x04, 0x21);
        Samples(chip, 5);
        (chip.Status & 0xE0).Should().Be(0xC0);
        Set(chip, 0x04, 0x60);
        Set(chip, 0x04, 0x80);
        chip.Status.Should().Be(0x06);
    }

    /// <summary>
    ///  In speech mode timer 1 plays every channel with its key up.
    /// </summary>
    [TestMethod]
    public void SpeechModeKeysTheChannels()
    {
        Ym3812 chip = new();
        Set(chip, 0x23, 0x21);
        Set(chip, 0x63, 0xF0);
        Set(chip, 0x83, 0x08);
        Set(chip, 0x02, 0x00);
        Set(chip, 0x04, 0x01);
        Set(chip, 0xA0, 0x00);
        Set(chip, 0xB0, (4 << 2) | 2);
        Samples(chip, 3000).Should().OnlyContain(s => s == 0);

        Set(chip, 0x08, 0x80);
        double[] sound = Samples(chip, 4096);
        sound.Max().Should().BeGreaterThan(Loudest * 0.8);

        // The wave starts again every 1,024 samples.
        int first = Array.FindIndex(sound, s => s != 0);
        first.Should().BeLessThan(1024);
        for (int i = first; i < first + 200; i++)
        {
            sound[i + 1024].Should().BeApproximately(sound[i], 0.001);
        }
    }

    /// <summary>
    ///  The addresses between the groups of registers do nothing.
    /// </summary>
    [TestMethod]
    public void UnusedRegistersDoNothing()
    {
        Ym3812 chip = new();
        PlayPlain(chip, octave: 4, frequency: 577);
        Ym3812 other = new();
        PlayPlain(other, octave: 4, frequency: 577);
        int[] unused = [0x26, 0x27, 0x36, 0x3F, 0x46, 0x56, 0x66, 0x86, 0xA9, 0xAF, 0xB9, 0xBE, 0xC9, 0xF6];
        foreach (int register in unused)
        {
            Set(other, register, 0xFF);
        }

        Samples(other, 2000).Should().Equal(Samples(chip, 2000));
    }

    // Starts a note whose envelope has a rate, with peaks at most the returned number of samples apart.
    private static int PlayAtRate(Ym3812 chip, int high, int low, bool isAttack)
    {
        Set(chip, 0x01, 0x20);
        Set(chip, 0xE3, 0x02);
        Set(chip, 0x83, 0xF0);

        // A quarter of a wave a sample has a peak every other one, in octaves 6 and 7, whose split numbers 12 to 15 are
        // the rate's offset with KSR on. Slow rates have no room for that, but can have slower waves.
        bool isFast = high > 3;
        int rate = isFast ? high - 3 : high;
        Set(chip, 0x63, (byte)(isAttack ? rate << 4 : 0xF0 | rate));
        if (isFast)
        {
            Set(chip, 0x08, (byte)((~low & 1) << 6));
            Set(chip, 0x23, (byte)(0x30 | (low < 2 ? 8 : 4)));
            PlayNote(chip, octave: 6 + (low >> 1), frequency: 512);
            return 2;
        }

        Set(chip, 0x23, 0x2F);
        PlayNote(chip, octave: 2 * low, frequency: 1023);
        return 40;
    }

    // A carrier alone at full level: it attacks at once and holds.
    private static void PlayPlain(
        Ym3812 chip,
        int octave,
        int frequency,
        int multiple = 1,
        int control = 0x20,
        int skip = 100,
        bool keepLevel = false)
    {
        Set(chip, 0x23, (byte)(control | multiple));
        if (!keepLevel) { Set(chip, 0x43, 0); }
        Set(chip, 0x63, 0xF0);
        Set(chip, 0x83, 0x0F);
        PlayNote(chip, octave, frequency);
        Samples(chip, skip);
    }

    private static void PlayNote(Ym3812 chip, int octave, int frequency, int channel = 0)
    {
        Set(chip, 0xA0 + channel, (byte)frequency);
        Set(chip, 0xB0 + channel, (byte)(0x20 | (octave << 2) | (frequency >> 8)));
    }

    private static void Set(Ym3812 chip, int register, byte value)
    {
        chip.Write(0, (byte)register);
        chip.Write(1, value);
    }

    private static double Decibels(double level) => 20 * Math.Log10(Loudest / level);

    private static double Next(Ym3812 chip)
    {
        chip.Sample();
        return chip.Output;
    }

    private static double[] Samples(Ym3812 chip, int count)
    {
        double[] samples = new double[count];
        for (int i = 0; i < count; i++) { samples[i] = Next(chip); }
        return samples;
    }

    private static double Peak(Ym3812 chip, int count = 2000) => Samples(chip, count).Max();

    private static int CountHarmonics(double[] samples)
    {
        int harmonics = 0;
        for (int harmonic = 1; harmonic < 64; harmonic++)
        {
            double sine = 0;
            double cosine = 0;
            for (int i = 0; i < samples.Length; i++)
            {
                (double s, double c) = Math.SinCos(2 * Math.PI * harmonic * i / samples.Length);
                sine += samples[i] * s;
                cosine += samples[i] * c;
            }

            double level = Math.Sqrt((sine * sine) + (cosine * cosine)) * 2 / samples.Length;
            if (level > 0.01 * Loudest) { harmonics++; }
        }

        return harmonics;
    }

    private static int Rises(double[] samples)
    {
        int rises = 0;
        bool high = samples[0] > 0;
        foreach (double sample in samples)
        {
            if (sample > 0 && !high) { rises++; }
            if (sample != 0) { high = sample > 0; }
        }

        return rises;
    }
}
