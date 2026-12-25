// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The YM2413 against the figures in Yamaha's application manual.
/// </summary>
[TestClass]
public class Ym2413Tests
{
    private const double SampleRate = 3579545 / 72.0;

    // A carrier alone: the modulator never attacks, and the carrier attacks at once and holds.
    private static readonly byte[] s_plain = [0x20, 0x21, 0x3F, 0x00, 0x00, 0xF0, 0x0F, 0x0F];

    /// <summary>
    ///  A chip just reset is silent, with every register 0.
    /// </summary>
    [TestMethod]
    public void SilentAfterReset()
    {
        Ym2413 chip = new();
        Samples(chip, 1000).Should().OnlyContain(s => s == 0);

        Play(chip, s_plain, octave: 4, frequency: 290);
        Samples(chip, 1000).Any(s => s != 0).Should().BeTrue();
        chip.Reset();
        Samples(chip, 1000).Should().OnlyContain(s => s == 0);
    }

    /// <summary>
    ///  The sound changes every 72 clocks.
    /// </summary>
    [TestMethod]
    public void OneSampleTakes72Clocks()
    {
        Ym2413 chip = new();
        Play(chip, s_plain, octave: 7, frequency: 511);
        Samples(chip, 100);
        float before = chip.Output;
        for (int i = 0; i < 71; i++)
        {
            chip.Tick();
            chip.Output.Should().Be(before);
        }

        chip.Tick();
        chip.Output.Should().NotBe(before);
    }

    /// <summary>
    ///  A note sounds at frequency number x 2^(octave - 1) / 2^18 of the sample rate, times the multiple, of which 0 is
    ///  a half and some are given twice.
    /// </summary>
    /// <param name="octave">The octave.</param>
    /// <param name="frequency">The frequency number.</param>
    /// <param name="multiple">The carrier's MULTI.</param>
    /// <param name="hertz">The pitch expected.</param>
    [TestMethod]
    [DataRow(4, 290, 1, 440.0)]
    [DataRow(5, 290, 1, 880.0)]
    [DataRow(4, 290, 0, 220.0)]
    [DataRow(3, 290, 2, 440.0)]
    [DataRow(2, 290, 10, 1100.0)]
    [DataRow(2, 290, 11, 1100.0)]
    [DataRow(2, 290, 12, 1320.0)]
    [DataRow(2, 290, 13, 1320.0)]
    [DataRow(2, 290, 14, 1650.0)]
    [DataRow(2, 290, 15, 1650.0)]
    public void PitchFollowsTheFrequencyNumber(int octave, int frequency, int multiple, double hertz)
    {
        Ym2413 chip = new();
        byte[] tone = [.. s_plain];
        tone[1] = (byte)(0x20 | multiple);
        Play(chip, tone, octave, frequency);
        Samples(chip, 1000);

        double measured = Rises(Samples(chip, (int)SampleRate * 2)) / 2.0;
        measured.Should().BeApproximately(hertz, (hertz * 0.002) + 1);
    }

    /// <summary>
    ///  A step of the volume is 3 dB.
    /// </summary>
    /// <param name="volume">The volume register.</param>
    /// <param name="decibels">How far under the loudest it is.</param>
    [TestMethod]
    [DataRow(0, 0.0)]
    [DataRow(1, 3.0)]
    [DataRow(2, 6.0)]
    [DataRow(4, 12.0)]
    [DataRow(8, 24.0)]
    public void VolumeFallsBy3Decibels(int volume, double decibels)
    {
        Ym2413 chip = new();
        Play(chip, s_plain, octave: 4, frequency: 290);
        Samples(chip, 500);
        double loudest = Peak(chip);
        loudest.Should().BeApproximately(1 / 9.0, 0.001);

        Set(chip, 0x30, (byte)volume);
        (20 * Math.Log10(loudest / Peak(chip))).Should().BeApproximately(decibels, 0.7);
    }

    /// <summary>
    ///  The key scale lowers high notes as in table III-5, which is for 3 dB an octave: setting 2, and not 1 as table
    ///  III-4 has it.
    /// </summary>
    /// <param name="scale">The carrier's KSL.</param>
    /// <param name="octave">The octave.</param>
    /// <param name="top">The frequency number's top four bits.</param>
    /// <param name="decibels">The table's level.</param>
    [TestMethod]
    [DataRow(0, 7, 15, 0.0)]
    [DataRow(2, 7, 15, 21.0)]
    [DataRow(1, 7, 15, 10.5)]
    [DataRow(2, 7, 1, 9.0)]
    [DataRow(3, 7, 1, 18.0)]
    [DataRow(2, 4, 8, 9.0)]
    [DataRow(2, 5, 5, 10.125)]
    [DataRow(2, 0, 15, 0.0)]
    [DataRow(3, 3, 4, 6.0)]
    public void KeyScaleLowersHighNotes(int scale, int octave, int top, double decibels)
    {
        double loudest = 1 / 9.0;
        byte[] tone = [.. s_plain];
        tone[3] = (byte)(scale << 6);
        Ym2413 chip = new();
        Play(chip, tone, octave, (top << 5) | 1);
        Samples(chip, 500);
        (20 * Math.Log10(loudest / Peak(chip, 60000))).Should().BeApproximately(decibels, 0.6);
    }

    /// <summary>
    ///  A decay takes table III-7's time for 48 dB, which is measured here over the first 24.
    /// </summary>
    /// <param name="high">The rate's high four bits.</param>
    /// <param name="low">Its low two, which come from the key.</param>
    /// <param name="milliseconds">The table's time.</param>
    [TestMethod]
    [DataRow(15, 0, 1.27)]
    [DataRow(14, 0, 2.55)]
    [DataRow(13, 0, 5.11)]
    [DataRow(12, 0, 10.22)]
    [DataRow(12, 3, 5.87)]
    [DataRow(9, 0, 81.74)]
    [DataRow(7, 2, 218.84)]
    public void DecayTakesTheTablesTime(int high, int low, double milliseconds)
    {
        // The key code's low bits reach the rate's with KSR on in octaves 0 and 1.
        byte[] tone = [0x20, 0x3F, 0x3F, 0x00, 0xF0, (byte)(0xF0 | high), 0x0F, 0xF0];
        Ym2413 chip = new();
        Play(chip, tone, low >> 1, ((low & 1) << 8) | 255);
        SkipToSound(chip);

        // From full level to SL's 45 dB, where it stays: SL 15 is 120 of the 127 steps.
        double[] samples = Samples(chip, (int)(milliseconds * SampleRate / 1000 * 1.5) + 400);
        int reached = Array.FindLastIndex(samples, s => Math.Abs(s) > Math.Pow(10, -24 / 20.0) / 9);
        (reached * 1000 / SampleRate).Should().BeApproximately(milliseconds / 2, (milliseconds * 0.05) + 0.5);
    }

    /// <summary>
    ///  An attack takes table III-7's time to reach full level.
    /// </summary>
    /// <param name="high">The rate's high four bits.</param>
    /// <param name="low">Its low two, which come from the key.</param>
    /// <param name="milliseconds">The table's time.</param>
    [TestMethod]
    [DataRow(14, 0, 0.28)]
    [DataRow(14, 3, 0.14)]
    [DataRow(13, 0, 0.50)]
    [DataRow(13, 2, 0.34)]
    [DataRow(12, 0, 0.84)]
    [DataRow(12, 1, 0.70)]
    [DataRow(12, 3, 0.54)]
    [DataRow(11, 0, 1.69)]
    [DataRow(11, 2, 1.13)]
    [DataRow(10, 0, 3.38)]
    [DataRow(10, 1, 2.74)]
    [DataRow(10, 3, 1.93)]
    public void AttackTakesTheTablesTime(int high, int low, double milliseconds)
    {
        // Each of these notes moves a quarter of a wave a sample, so every other sample is a peak, and its key adds 3
        // to the rate's high bits.
        (int octave, int frequency, int multiple) = low switch
        {
            0 => (6, 205, 10),
            1 => (6, 256, 8),
            2 => (7, 128, 8),
            _ => (7, 256, 4)
        };

        byte[] tone = [0x20, (byte)(0x30 | multiple), 0x3F, 0x00, 0x00, (byte)((high - 3) << 4), 0x0F, 0x0F];
        Ym2413 chip = new();
        Play(chip, tone, octave, frequency);
        TimeToFullLevel(chip).Should().BeApproximately(milliseconds * SampleRate / 1000, 3 + (milliseconds * 2));
    }

    /// <summary>
    ///  The slowest attacks take table III-7's time too.
    /// </summary>
    /// <param name="low">The rate's low two bits, which come from the key.</param>
    /// <param name="milliseconds">The table's time.</param>
    [TestMethod]
    [DataRow(0, 1730.15)]
    [DataRow(1, 1400.60)]
    [DataRow(3, 988.66)]
    public void SlowAttackTakesTheTablesTime(int low, double milliseconds)
    {
        byte[] tone = [0x20, 0x3F, 0x3F, 0x00, 0x00, 0x10, 0x0F, 0x0F];
        Ym2413 chip = new();
        Play(chip, tone, low >> 1, ((low & 1) << 8) | 255);
        TimeToFullLevel(chip)
            .Should().BeApproximately(milliseconds * SampleRate / 1000, milliseconds * SampleRate / 1000 * 0.05);
    }

    /// <summary>
    ///  A modulator keeps its level once the key is up.
    /// </summary>
    [TestMethod]
    public void ModulatorHoldsWhenTheKeyGoesUp()
    {
        // Going on at the rate it gets as the key goes up, the modulator would fade 48 dB in 10 ms.
        byte[] tone = [0x01, 0x21, 0x18, 0x00, 0xF0, 0xF0, 0x00, 0x00];
        Ym2413 chip = new();
        Play(chip, tone, octave: 3, frequency: 256);
        Samples(chip, 1000);
        Harmonics(chip).Should().BeGreaterThan(3);

        Set(chip, 0x06, 0x0C);
        Set(chip, 0x20, (3 << 1) | 1);
        Samples(chip, 1000);
        Harmonics(chip).Should().BeGreaterThan(3);
    }

    /// <summary>
    ///  The slow release holds for the hi-hat and the tom-tom as for the other sounds.
    /// </summary>
    /// <param name="bit">The sound's bit in <c>$0E</c>.</param>
    /// <param name="key">The register with its slow release.</param>
    [TestMethod]
    [DataRow(0x01, 0x27)]
    [DataRow(0x04, 0x28)]
    public void SlowReleaseHoldsForDrums(int bit, int key)
    {
        LevelAfterRelease(0x20).Should().BeGreaterThan(4 * LevelAfterRelease(0));

        double LevelAfterRelease(byte slow)
        {
            Ym2413 chip = new();
            Set(chip, 0x17, 0x50);
            Set(chip, 0x18, 0xC0);
            Set(chip, key, (byte)(slow | 0x05));
            Set(chip, 0x0E, (byte)(0x20 | bit));
            Samples(chip, 200);
            Set(chip, 0x0E, 0x20);
            Samples(chip, 7000);
            return Samples(chip, 1000).Max(Math.Abs) + 0.0001;
        }
    }

    /// <summary>
    ///  A sustained tone holds at its sustain level of 6 dB, and a percussive one fades on from it at its release rate.
    /// </summary>
    [TestMethod]
    public void SustainedToneHoldsAndPercussiveToneFades()
    {
        // SL 2 is 6 dB; RR 7 fades 48 dB in 310 ms.
        byte[] tone = [0x20, 0x21, 0x3F, 0x00, 0xF0, 0xFF, 0x0F, 0x27];
        Ym2413 held = new();
        Play(held, tone, octave: 4, frequency: 290);
        Samples(held, 500);
        double level = Peak(held);
        (20 * Math.Log10(1 / 9.0 / level)).Should().BeApproximately(6.0, 0.6);
        Samples(held, 40000);
        Peak(held).Should().BeApproximately(level, 0.0005);

        tone[1] = 0x01;
        Ym2413 fading = new();
        Play(fading, tone, octave: 4, frequency: 290);
        Samples(fading, 500);
        Peak(fading).Should().BeGreaterThan(level * 0.7);
        Samples(fading, (int)(0.31 * SampleRate));
        Peak(fading).Should().Be(0);
    }

    /// <summary>
    ///  Once the key is up, a sustained tone fades at its release rate, a percussive one in 310 ms, and either in 1.2
    ///  seconds with the slow release on.
    /// </summary>
    /// <param name="control">The carrier's register.</param>
    /// <param name="release">Its sustain level and release rate.</param>
    /// <param name="slow">Whether SUS is on.</param>
    /// <param name="seconds">The time for 48 dB.</param>
    [TestMethod]
    [DataRow(0x0F, 0x0F, false, 0.310)]
    [DataRow(0x0F, 0x0F, true, 1.2)]
    [DataRow(0x2F, 0x07, false, 0.310)]
    [DataRow(0x2F, 0x0F, true, 1.2)]
    [DataRow(0x2F, 0x0F, false, 0.0013)]
    public void ReleaseFades(int control, int release, bool slow, double seconds)
    {
        // In octave 1 the key doesn't make the rates faster. SL 0 with RR 0 would hold a percussive
        // tone; its own RR is given only once the key is up.
        byte[] tone = [0x20, (byte)control, 0x3F, 0x00, 0xF0, 0xF0, 0x0F, 0x00];
        Ym2413 chip = new();
        Play(chip, tone, octave: 1, frequency: 290);
        Samples(chip, 1000);
        Peak(chip).Should().BeApproximately(1 / 9.0, 0.001);

        Set(chip, 0x07, (byte)release);
        Set(chip, 0x20, (byte)((slow ? 0x20 : 0) | (1 << 1) | (290 >> 8)));
        double[] samples = Samples(chip, 90000);
        int last = Array.FindLastIndex(samples, s => Math.Abs(s) > Math.Pow(10, -24 / 20.0) / 9);
        (last / SampleRate).Should().BeApproximately(seconds / 2, (seconds * 0.05) + 0.002);
    }

    /// <summary>
    ///  A new note first fades the old one at 48 dB in 10 ms.
    /// </summary>
    [TestMethod]
    public void NewNoteDampsTheOldOneFirst()
    {
        Ym2413 chip = new();
        byte[] tone = [.. s_plain];
        tone[1] = 0x2F;
        Play(chip, tone, octave: 1, frequency: 290);
        Samples(chip, 1000);
        Set(chip, 0x20, (1 << 1) | 1);
        Samples(chip, 1);
        Set(chip, 0x20, 0x10 | (1 << 1) | 1);

        // 10 ms for 48 dB, half of it for 24 dB, then the attack at once.
        double[] samples = Samples(chip, 800);
        samples.Skip(300).Take(150).All(s => Math.Abs(s) < 0.08 / 9).Should().BeTrue();
        samples.Skip(550).Max().Should().BeGreaterThan(0.99 / 9);
    }

    /// <summary>
    ///  The distortion bit leaves out the wave's lower half.
    /// </summary>
    [TestMethod]
    public void DistortionCutsHalfOfTheWave()
    {
        byte[] tone = [.. s_plain];
        tone[3] = 0x10;
        Ym2413 chip = new();
        Play(chip, tone, octave: 4, frequency: 290);
        double[] samples = Samples(chip, 2000);
        samples.Max().Should().BeApproximately(1 / 9.0, 0.001);
        samples.Min().Should().Be(0);
    }

    /// <summary>
    ///  The modulator adds harmonics to the carrier's plain sine, and its feedback adds more.
    /// </summary>
    [TestMethod]
    public void ModulatorAndFeedbackAddHarmonics()
    {
        Harmonics([.. s_plain]).Should().Be(1);

        byte[] bent = [.. s_plain];
        bent[2] = 0x28;
        bent[4] = 0xF0;
        int plain = Harmonics(bent);
        plain.Should().BeGreaterThan(2);

        bent[3] = 0x07;
        Harmonics(bent).Should().BeGreaterThan(plain);
    }

    /// <summary>
    ///  The tremolo runs at 3.7 Hz, 4.9 dB deep, and the vibrato at 6.1 Hz.
    /// </summary>
    [TestMethod]
    public void TremoloAndVibratoRunAtTheirRates()
    {
        // The peaks of the sound sink to their lowest every 13,440 samples.
        byte[] tone = [.. s_plain];
        tone[1] = 0xA1;
        Ym2413 chip = new();
        Play(chip, tone, octave: 5, frequency: 290);
        Samples(chip, 1000);
        double[] peaks = [.. Samples(chip, 13440 * 5).Chunk(120).Select(c => c.Max())];
        (20 * Math.Log10(peaks.Max() / peaks.Min())).Should().BeApproximately(4.875, 0.3);
        double middle = (peaks.Max() + peaks.Min()) / 2;
        List<int> rises = [];
        for (int i = 1; i < peaks.Length; i++)
        {
            if (peaks[i] > middle && peaks[i - 1] <= middle) { rises.Add(i); }
        }

        int first = rises[0];
        int last = rises[^1];
        double periods = Math.Round((last - first) * 120 / 13440.0);
        periods.Should().BeGreaterThan(2);
        ((last - first) * 120 / periods).Should().BeApproximately(13440, 200);

        // The vibrato's eight steps of 1,024 samples are high in the last and the first two, and low in the middle
        // three: 7 / 896 of a pitch of 224 waves a step, and half as far in the steps at the sides.
        tone[1] = 0x62;
        chip = new();
        Play(chip, tone, octave: 7, frequency: 448);
        Samples(chip, 7 * 1024);
        for (int i = 0; i < 4; i++)
        {
            int high = Rises(Samples(chip, 3 * 1024));
            Samples(chip, 1024);
            int low = Rises(Samples(chip, 3 * 1024));
            Samples(chip, 1024);
            (high - low).Should().BeInRange(5, 8);
        }
    }

    /// <summary>
    ///  Each built-in tone makes a sound.
    /// </summary>
    [TestMethod]
    public void EveryToneSounds()
    {
        for (int tone = 1; tone < 16; tone++)
        {
            Ym2413 chip = new();
            Set(chip, 0x10, 290 & 0xFF);
            Set(chip, 0x30, (byte)(tone << 4));
            Set(chip, 0x20, 0x10 | (4 << 1) | 1);
            Samples(chip, 20000).Max().Should().BeGreaterThan(0.3 / 9, $"Tone {tone}");
        }
    }

    /// <summary>
    ///  Each rhythm sound plays on its own bit, with its own half of a volume register.
    /// </summary>
    /// <param name="bit">The sound's bit in <c>$0E</c>.</param>
    /// <param name="register">The register with its volume.</param>
    /// <param name="mask">The volume's bits.</param>
    [TestMethod]
    [DataRow(0x10, 0x36, 0x0F)]
    [DataRow(0x08, 0x37, 0x0F)]
    [DataRow(0x04, 0x38, 0xF0)]
    [DataRow(0x02, 0x38, 0x0F)]
    [DataRow(0x01, 0x37, 0xF0)]
    public void RhythmSoundsPlayWithTheirVolumes(int bit, int register, int mask)
    {
        Play(0).Should().BeGreaterThan(1.5 / 9, "Loud");
        Play((byte)~mask).Should().BeGreaterThan(1.5 / 9, "The other volume counts");
        Play((byte)mask).Should().BeLessThan(0.03 / 9, "The volume doesn't count");

        double Play(byte volume)
        {
            Ym2413 chip = new();
            Set(chip, 0x16, 0x20);
            Set(chip, 0x17, 0x50);
            Set(chip, 0x18, 0xC0);
            Set(chip, 0x26, 0x05);
            Set(chip, 0x27, 0x05);
            Set(chip, 0x28, 0x01);
            Set(chip, register, volume);
            Set(chip, 0x0E, 0x20);
            Samples(chip, 100).Should().OnlyContain(s => s == 0);
            Set(chip, 0x0E, (byte)(0x20 | bit));
            return Samples(chip, 4000).Max(Math.Abs);
        }
    }

    /// <summary>
    ///  The nine channels' registers come again after the ninth, and nothing is above <c>$3F</c>.
    /// </summary>
    [TestMethod]
    public void HighAddressesRepeatTheChannels()
    {
        Ym2413 chip = new();
        for (int i = 0; i < s_plain.Length; i++) { Set(chip, i, s_plain[i]); }
        Set(chip, 0x19, 290 & 0xFF);
        Set(chip, 0x29, 0x10 | (4 << 1) | 1);
        Samples(chip, 1000).Max().Should().BeGreaterThan(0.9 / 9);

        Set(chip, 0x39, 0x0F);
        Peak(chip).Should().BeLessThan(0.01 / 9);

        // Above $3F there is nothing.
        chip.Reset();
        for (int i = 0; i < s_plain.Length; i++) { Set(chip, i, s_plain[i]); }
        Set(chip, 0x60, 0x1F);
        Samples(chip, 1000).Should().OnlyContain(s => s == 0);
    }

    private static int Harmonics(byte[] tone)
    {
        Ym2413 chip = new();
        Play(chip, tone, octave: 3, frequency: 256);
        Samples(chip, 1000);
        return Harmonics(chip);
    }

    private static int Harmonics(Ym2413 chip)
    {
        // 2^18 / (256 x 2^2) is a period of 256 samples.
        double[] samples = Samples(chip, 256);
        int harmonics = 0;
        for (int harmonic = 1; harmonic < 64; harmonic++)
        {
            double sine = 0;
            double cosine = 0;
            for (int i = 0; i < samples.Length; i++)
            {
                (double s, double c) = Math.SinCos(2 * Math.PI * harmonic * i / 256);
                sine += samples[i] * s;
                cosine += samples[i] * c;
            }

            if (Math.Sqrt((sine * sine) + (cosine * cosine)) / 128 > 0.01 / 9) { harmonics++; }
        }

        return harmonics;
    }

    private static void Play(Ym2413 chip, byte[] tone, int octave, int frequency)
    {
        for (int i = 0; i < tone.Length; i++) { Set(chip, i, tone[i]); }
        Set(chip, 0x10, (byte)frequency);
        Set(chip, 0x30, 0x00);
        Set(chip, 0x20, (byte)(0x10 | (octave << 1) | (frequency >> 8)));
    }

    private static void Set(Ym2413 chip, int register, byte value)
    {
        chip.Write(0, (byte)register);
        chip.Write(1, value);
    }

    private static double TimeToFullLevel(Ym2413 chip)
    {
        int samples = 0;
        while (Math.Abs(Next(chip)) < 240 / 2304.0 && samples < 200000) { samples++; }
        return samples;
    }

    private static void SkipToSound(Ym2413 chip)
    {
        for (int i = 0; i < 1000 && Next(chip) == 0; i++) { }
    }

    private static double Next(Ym2413 chip)
    {
        for (int i = 0; i < Ym2413.ClocksPerSample; i++) { chip.Tick(); }
        return chip.Output;
    }

    private static double[] Samples(Ym2413 chip, int count)
    {
        double[] samples = new double[count];
        for (int i = 0; i < count; i++) { samples[i] = Next(chip); }
        return samples;
    }

    private static double Peak(Ym2413 chip, int count = 2000) => Samples(chip, count).Max();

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
