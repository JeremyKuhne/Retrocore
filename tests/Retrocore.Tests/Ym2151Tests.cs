// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The YM2151 against the figures in Yamaha's user manual.
/// </summary>
[TestClass]
public class Ym2151Tests
{
    private const double SampleRate = 3579545 / 64.0;

    // A channel's slots, as the registers have them.
    private const int M1 = 0;
    private const int M2 = 8;
    private const int C1 = 16;
    private const int C2 = 24;

    /// <summary>
    ///  A chip just reset is silent.
    /// </summary>
    [TestMethod]
    public void SilentAfterReset()
    {
        Ym2151 chip = new();
        Samples(chip, 500).Should().OnlyContain(s => s == 0);
        Play(chip, 0x4A);
        Samples(chip, 500).Any(s => s != 0).Should().BeTrue();
        chip.Reset();
        Samples(chip, 500).Should().OnlyContain(s => s == 0);
    }

    /// <summary>
    ///  Figure 2.4: <c>$4A</c> is 440 Hz, the notes skip every fourth code, the fraction is 64ths of a note, and the
    ///  multiple's 0 is a half.
    /// </summary>
    /// <param name="keyCode">The key code.</param>
    /// <param name="fraction">The key fraction.</param>
    /// <param name="multiple">The multiple.</param>
    /// <param name="cents">How far it is from 440 Hz.</param>
    [TestMethod]
    [DataRow(0x4A, 0, 1, 0.0)]
    [DataRow(0x4A, 32, 1, 50.0)]
    [DataRow(0x4C, 0, 1, 100.0)]
    [DataRow(0x4E, 0, 1, 300.0)]
    [DataRow(0x50, 0, 1, 400.0)]
    [DataRow(0x49, 0, 1, -100.0)]
    [DataRow(0x40, 0, 1, -800.0)]
    [DataRow(0x2A, 0, 1, -2400.0)]
    [DataRow(0x7E, 0, 1, 3900.0)]
    [DataRow(0x4A, 0, 0, -1200.0)]
    [DataRow(0x4A, 0, 4, 2400.0)]
    public void PitchFollowsTheKeyCode(int keyCode, int fraction, int multiple, double cents)
    {
        Ym2151 chip = new();
        Play(chip, keyCode, fraction, multiple);
        CentsOf(Hertz(chip, seconds: 2) / 440).Should().BeApproximately(cents, 1.5);
    }

    /// <summary>
    ///  The chip's G sharp in octave 4 moves the phase by 4 x 1,946 a sample, which is 0.24 cents under the tuning.
    /// </summary>
    [TestMethod]
    public void GSharpHasTheChipsStep()
    {
        Ym2151 chip = new();
        Play(chip, 0x49);
        Hertz(chip, seconds: 2).Should().BeApproximately(SampleRate * (1946 * 4) / (1 << 20), 0.08);
    }

    /// <summary>
    ///  Figure 2.6: the first detune, which its bit 2 turns the other way, moves a note by some 0.0533 Hz steps that
    ///  depend on the note. In octave 7's last notes the chip's differences stop growing, as the figure's don't.
    /// </summary>
    /// <param name="detune">DT1.</param>
    /// <param name="octave">The octave.</param>
    /// <param name="note">The note's top two bits.</param>
    /// <param name="hertz">The figure's difference, or the chip's where that stops growing.</param>
    [TestMethod]
    [DataRow(1, 0, 3, 0.000)]
    [DataRow(1, 1, 0, 0.053)]
    [DataRow(1, 6, 3, 0.373)]
    [DataRow(1, 7, 3, 0.427)]
    [DataRow(2, 7, 3, 0.853)]
    [DataRow(2, 4, 2, 0.320)]
    [DataRow(2, 6, 3, 0.747)]
    [DataRow(3, 0, 0, 0.107)]
    [DataRow(3, 5, 1, 0.640)]
    [DataRow(3, 7, 0, 1.173)]
    [DataRow(7, 7, 0, -1.173)]
    [DataRow(5, 3, 1, -0.107)]
    public void Detune1MovesTheNote(int detune, int octave, int note, double hertz)
    {
        Ym2151 plain = new();
        Ym2151 detuned = new();
        int keyCode = (octave << 4) | (note << 2);
        Play(plain, keyCode);
        Play(detuned, keyCode, multiple: (detune << 4) | 1);
        const int Seconds = 10;
        double difference = Cycles(detuned, Seconds) - Cycles(plain, Seconds);
        (difference / Seconds).Should().BeApproximately(hertz, 0.03);
    }

    /// <summary>
    ///  Figure 2.7: the second detune raises a note by up to 950 cents.
    /// </summary>
    /// <param name="detune">DT2.</param>
    /// <param name="cents">How far.</param>
    [TestMethod]
    [DataRow(1, 600.0)]
    [DataRow(2, 781.0)]
    [DataRow(3, 950.0)]
    public void Detune2RaisesTheNote(int detune, double cents)
    {
        Ym2151 chip = new();
        Set(chip, 0xC0 + C2, detune << 6);
        Play(chip, 0x4A);
        CentsOf(Hertz(chip, seconds: 2) / 440).Should().BeApproximately(cents, 1.5);
    }

    /// <summary>
    ///  Figure 2.11's times for the whole 96 dB, at 3.6 MHz.
    /// </summary>
    /// <param name="high">The rate's high four bits.</param>
    /// <param name="low">Its low two bits.</param>
    /// <param name="attack">The attack, in milliseconds.</param>
    /// <param name="decay">The decay.</param>
    [TestMethod]
    [DataRow(15, 0, 0.53, 6.73)]
    [DataRow(14, 3, 0.64, 7.69)]
    [DataRow(14, 2, 0.75, 8.97)]
    [DataRow(14, 1, 0.90, 10.76)]
    [DataRow(14, 0, 1.12, 13.45)]
    [DataRow(13, 0, 2.13, 26.91)]
    [DataRow(12, 2, 2.60, 35.88)]
    [DataRow(12, 0, 3.89, 53.81)]
    [DataRow(11, 3, 4.45, 61.50)]
    [DataRow(11, 0, 7.79, 107.63)]
    [DataRow(9, 1, 24.92, 344.41)]
    [DataRow(7, 0, 124.59, 1722.03)]
    [DataRow(5, 2, 332.23, 4592.07)]
    [DataRow(3, 0, 1993.39, 27552.43)]
    [DataRow(1, 3, 4556.31, 62976.98)]
    [DataRow(1, 1, 6378.84, 88167.77)]
    public void EnvelopesTakeTheManualsTimes(int high, int low, double attack, double decay)
    {
        // The rate is twice the register's and what the key scale adds, which gives the odd rates.
        int rate = (4 * high) + low;
        Ym2151 chip = new();
        int keyCode = (rate & 1) != 0 ? 0x08 : 0x00;
        Set(chip, 0x80 + C2 + 7, 0x80 | (rate >> 1));
        Set(chip, 0xA0 + C2 + 7, rate >> 1);
        Set(chip, 0xE0 + C2 + 7, 0xF0);
        PlayNoise(chip, keyCode);

        int rise = SamplesUntil(chip, envelope => envelope <= 1);
        int fall = SamplesUntil(chip, envelope => envelope >= 992);

        // The figure's attack is worked out, and the chip's is a few steps shorter.
        (rise / 56.25).Should().BeApproximately(attack, (attack * 0.05) + 0.2);

        // The first decay ends at 93 dB, and the figure's time is for about 94.5.
        (fall / 56.25 * 1008 / 992).Should().BeApproximately(decay, (decay * 0.01) + 0.2);
    }

    /// <summary>
    ///  A register's rate of 0 holds the envelope, whatever the key scale.
    /// </summary>
    [TestMethod]
    public void RateZeroHolds()
    {
        Ym2151 chip = new();
        Set(chip, 0x80 + C2 + 7, 0xDF);
        PlayNoise(chip, 0x7E);
        Samples(chip, 20000);
        Envelope(chip).Should().BeInRange(-1, 1);
    }

    /// <summary>
    ///  Figure 2.13: the second decay starts at the first decay level, 3 dB a step, of which the last is 93 dB.
    /// </summary>
    /// <param name="level">D1L.</param>
    /// <param name="decibels">The level.</param>
    [TestMethod]
    [DataRow(0, 0)]
    [DataRow(1, 3)]
    [DataRow(8, 24)]
    [DataRow(14, 42)]
    [DataRow(15, 93)]
    public void SecondDecayStartsAtItsLevel(int level, int decibels)
    {
        Ym2151 chip = new();
        Set(chip, 0x80 + C2 + 7, 0x1F);
        Set(chip, 0xA0 + C2 + 7, 0x18);
        Set(chip, 0xE0 + C2 + 7, level << 4);
        PlayNoise(chip, 0x00);
        Samples(chip, 60000);
        (Envelope(chip) * 0.09375).Should().BeApproximately(decibels, 0.2);
    }

    /// <summary>
    ///  The second decay goes on at its own rate, and a rate of 0 holds it.
    /// </summary>
    [TestMethod]
    public void SecondDecayHasItsRate()
    {
        Ym2151 chip = new();
        Set(chip, 0x80 + C2 + 7, 0x1F);
        Set(chip, 0xA0 + C2 + 7, 0x1F);
        Set(chip, 0xE0 + C2 + 7, 0x10);
        PlayNoise(chip, 0x00);
        Samples(chip, 2000);
        Envelope(chip).Should().BeInRange(31, 41);
        int start = Envelope(chip);
        Set(chip, 0xC0 + C2 + 7, 0x10);
        int fall = SamplesUntil(chip, envelope => envelope >= 992);

        // The register's 16 makes rate 32, the figure's 8 0.
        (fall / 56.25 * 1008 / (992 - start)).Should().BeApproximately(861.02, 10);
    }

    /// <summary>
    ///  A key that goes up lets the sound fade at the release rate, twice the register's and one more.
    /// </summary>
    [TestMethod]
    public void ReleaseFades()
    {
        Ym2151 chip = new();
        Set(chip, 0x80 + C2 + 7, 0x1F);
        Set(chip, 0xE0 + C2 + 7, 0x0A);
        PlayNoise(chip, 0x00);
        Samples(chip, 100);
        Envelope(chip).Should().BeInRange(-1, 1);
        Set(chip, 0x08, 7);
        int fall = SamplesUntil(chip, envelope => envelope >= 1008);

        // The register's 10 makes rate 42, the figure's 10 2.
        (fall / 56.25).Should().BeApproximately(143.5, 1.5);
    }

    /// <summary>
    ///  Figure 2.14: a level's step is 0.75 dB.
    /// </summary>
    /// <param name="level">TL.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(4)]
    [DataRow(8)]
    [DataRow(32)]
    public void LevelFallsBy3QuartersOfADecibel(int level)
    {
        Ym2151 chip = new();
        Play(chip, 0x4A);
        double loudest = Peak(chip);
        loudest.Should().BeApproximately(0.25, 0.001);
        Set(chip, 0x60 + C2, level);
        (20 * Math.Log10(loudest / Peak(chip))).Should().BeApproximately(level * 0.75, 0.15);
    }

    /// <summary>
    ///  Bits 6 and 7 of a channel's register send it left and right.
    /// </summary>
    /// <param name="control">The two bits.</param>
    /// <param name="left">Whether it is heard on the left.</param>
    /// <param name="right">Whether it is heard on the right.</param>
    [TestMethod]
    [DataRow(0x00, false, false)]
    [DataRow(0x40, true, false)]
    [DataRow(0x80, false, true)]
    [DataRow(0xC0, true, true)]
    public void ChannelsGoLeftAndRight(int control, bool left, bool right)
    {
        Ym2151 chip = new();
        Play(chip, 0x4A);
        Set(chip, 0x20, control);
        bool leftHeard = false;
        bool rightHeard = false;
        for (int i = 0; i < 500 * Ym2151.ClocksPerSample; i++)
        {
            chip.Tick();
            if (i < 2 * Ym2151.ClocksPerSample) { continue; }
            leftHeard |= chip.Left != 0;
            rightHeard |= chip.Right != 0;
        }

        leftHeard.Should().Be(left);
        rightHeard.Should().Be(right);
    }

    /// <summary>
    ///  Figure 2.9: which slots of each connection are heard. Alone, a slot that only bends another's wave is silent.
    /// </summary>
    /// <param name="connection">CON.</param>
    /// <param name="heard">The slots that are heard.</param>
    [TestMethod]
    [DataRow(0, new[] { C2 })]
    [DataRow(1, new[] { C2 })]
    [DataRow(2, new[] { C2 })]
    [DataRow(3, new[] { C2 })]
    [DataRow(4, new[] { C1, C2 })]
    [DataRow(5, new[] { C1, M2, C2 })]
    [DataRow(6, new[] { C1, M2, C2 })]
    [DataRow(7, new[] { M1, C1, M2, C2 })]
    public void ConnectionsSayWhatIsHeard(int connection, int[] heard)
    {
        foreach (int slot in new[] { M1, C1, M2, C2 })
        {
            Ym2151 chip = new();
            Set(chip, 0x20, 0xC0 | connection);
            Set(chip, 0x40 + slot, 1);
            Set(chip, 0x80 + slot, 0x1F);
            Set(chip, 0x28, 0x4A);
            Set(chip, 0x08, 0x78);
            (Peak(chip) > 0).Should().Be(heard.Contains(slot), $"connection {connection}, slot {slot}");
        }
    }

    /// <summary>
    ///  Figure 2.9: which slots bend which. A slot that bends another's wave changes what is heard.
    /// </summary>
    /// <param name="connection">CON.</param>
    /// <param name="modulator">The slot that bends.</param>
    /// <param name="carrier">The slot it bends, straight or not.</param>
    /// <param name="bends">Whether it does.</param>
    [TestMethod]
    [DataRow(0, M1, C1, true)]
    [DataRow(0, C1, M2, true)]
    [DataRow(0, M2, C2, true)]
    [DataRow(0, M1, C2, false)]
    [DataRow(1, M1, M2, true)]
    [DataRow(1, C1, M2, true)]
    [DataRow(1, M1, C2, false)]
    [DataRow(2, M1, C2, true)]
    [DataRow(2, C1, M2, true)]
    [DataRow(2, C1, C2, false)]
    [DataRow(3, M1, C1, true)]
    [DataRow(3, C1, C2, true)]
    [DataRow(3, M2, C2, true)]
    [DataRow(3, M1, C2, false)]
    [DataRow(4, M1, C1, true)]
    [DataRow(4, M2, C2, true)]
    [DataRow(4, M1, C2, false)]
    [DataRow(5, M1, C1, true)]
    [DataRow(5, M1, M2, true)]
    [DataRow(5, M1, C2, true)]
    [DataRow(6, M1, C1, true)]
    [DataRow(6, M1, M2, false)]
    [DataRow(6, M1, C2, false)]
    [DataRow(7, M1, C2, false)]
    public void ConnectionsSayWhatBends(int connection, int modulator, int carrier, bool bends)
    {
        // Two slots sound as their sum unless one bends the other. Where the carrier isn't heard, those after it play
        // too, so that their sound shows the carrier's.
        int[] extra = connection >= 4 ? [] : connection == 0 && carrier == C1 ? [M2, C2] : [C2];
        float[] both = Playing(connection, [modulator, carrier, .. extra]);
        float[] without = Playing(connection, [carrier, .. extra]);
        float[] alone = Playing(connection, modulator);
        bool isSum = both.Zip(without, alone).All(s => Math.Abs(s.First - s.Second - s.Third) < 0.01);
        isSum.Should().Be(!bends);
    }

    /// <summary>
    ///  The key register's bits 3 to 6 are M1's, C1's, M2's and C2's keys.
    /// </summary>
    /// <param name="keys">The register.</param>
    /// <param name="slot">The slot that plays.</param>
    [TestMethod]
    [DataRow(0x08, M1)]
    [DataRow(0x10, C1)]
    [DataRow(0x20, M2)]
    [DataRow(0x40, C2)]
    public void KeysAreInTheirOrder(int keys, int slot)
    {
        foreach (int audible in new[] { M1, C1, M2, C2 })
        {
            Ym2151 chip = new();
            Set(chip, 0x20, 0xC7);
            Set(chip, 0x80 + audible, 0x1F);
            Set(chip, 0x28, 0x4A);
            Set(chip, 0x08, keys);
            (Peak(chip) > 0).Should().Be(audible == slot, $"slot {audible}");
        }
    }

    /// <summary>
    ///  Figure 2.10: M1 bends itself, by a sixteenth of pi with a feedback of 1 and twice as much with each more.
    /// </summary>
    /// <param name="feedback">FL.</param>
    /// <param name="harmonic">The second harmonic for the figure's level, 2 J2(2b) / 2b over 2 J1(b) / b.</param>
    [TestMethod]
    [DataRow(0, 0.0)]
    [DataRow(1, 0.097)]
    [DataRow(2, 0.190)]
    [DataRow(3, 0.344)]
    public void FeedbackBendsM1(int feedback, double harmonic)
    {
        Ym2151 chip = new();
        Set(chip, 0x20, 0xC7 | (feedback << 3));
        Set(chip, 0x40, 1);
        Set(chip, 0x80, 0x1F);
        Set(chip, 0x28, 0x4A);
        Set(chip, 0x08, 0x08);
        Samples(chip, 1000);
        float[] samples = Samples(chip, (int)SampleRate);
        (Harmonic(samples, 880) / Harmonic(samples, 440)).Should().BeApproximately(harmonic, (harmonic * 0.06) + 0.002);
    }

    /// <summary>
    ///  Section 2.1.5: the noise is looked at 3.5 to 111.9 thousand times a second, and changes at half of those.
    /// </summary>
    /// <param name="register">NFRQ.</param>
    /// <param name="perSample">How often it is looked at in a sample.</param>
    [TestMethod]
    [DataRow(0, 1 / 16.0)]
    [DataRow(16, 1 / 8.0)]
    [DataRow(28, 1 / 2.0)]
    [DataRow(30, 1.0)]
    public void NoiseFollowsItsFrequency(int register, double perSample)
    {
        Ym2151 chip = new();
        Set(chip, 0x80 + C2 + 7, 0x1F);
        PlayNoise(chip, 0x4A);
        Set(chip, 0x0F, 0x80 | register);
        float[] samples = Samples(chip, 40000);
        int changes = samples.Zip(samples.Skip(1)).Count(s => Math.Sign(s.First) != Math.Sign(s.Second));
        (changes / 40000.0).Should().BeApproximately(perSample / 2, perSample * 0.05);
    }

    /// <summary>
    ///  Section 2.1.6: the oscillator's waves, heard as levels: a falling saw, a square, a triangle that starts high,
    ///  and noise.
    /// </summary>
    /// <param name="wave">W.</param>
    /// <param name="levels">How far each quarter starts below full level, or null for noise.</param>
    [TestMethod]
    [DataRow(0, new[] { 253, 190, 126, 63 })]
    [DataRow(1, new[] { 253, 253, 0, 0 })]
    [DataRow(2, new[] { 252, 125, 0, 127 })]
    [DataRow(3, null)]
    public void OscillatorHasFourWaves(int wave, int[]? levels)
    {
        Ym2151 chip = new();
        Set(chip, 0x80 + C2 + 7, 0x1F);
        Set(chip, 0xA0 + C2 + 7, 0x80);
        Set(chip, 0x01, 2);
        Set(chip, 0x18, 0xE0);
        Set(chip, 0x19, 0x7F);
        Set(chip, 0x1B, wave);
        Set(chip, 0x3F, 1);
        PlayNoise(chip, 0x4A);
        Samples(chip, 10);
        Set(chip, 0x01, 0);

        // At this speed a step takes 16 samples, and a turn 4,096.
        int[] turn = new int[4096];
        for (int i = 0; i < turn.Length; i++)
        {
            Samples(chip, 1);
            turn[i] = Envelope(chip);
        }

        if (levels is null)
        {
            turn.Where((_, i) => i % 16 == 8).Distinct().Should().HaveCountGreaterThan(80);
            return;
        }

        for (int quarter = 0; quarter < 4; quarter++)
        {
            turn[(quarter * 1024) + 8].Should().BeCloseTo(levels[quarter], 3);
        }
    }

    /// <summary>
    ///  Figure 2.16: the low frequency oscillator's speed, here heard as a level that goes up and down.
    /// </summary>
    /// <param name="speed">LFRQ.</param>
    /// <param name="hertz">The figure's frequency.</param>
    [TestMethod]
    [DataRow(0xFF, 52.9127)]
    [DataRow(0xF0, 27.3098)]
    [DataRow(0xE8, 20.4823)]
    [DataRow(0xC0, 3.4137)]
    [DataRow(0xB7, 2.4536)]
    public void OscillatorRunsAtTheManualsSpeed(int speed, double hertz)
    {
        Ym2151 chip = new();
        Set(chip, 0x80 + C2 + 7, 0x1F);
        Set(chip, 0xA0 + C2 + 7, 0x80);
        Set(chip, 0x18, speed);
        Set(chip, 0x19, 0x7F);
        Set(chip, 0x1B, 1);
        Set(chip, 0x3F, 3);
        PlayNoise(chip, 0x4A);
        const int Turns = 5;
        int samples = 0;
        SamplesUntil(chip, envelope => envelope < 100);
        for (int turn = 0; turn < Turns; turn++)
        {
            samples += SamplesUntil(chip, envelope => envelope > 900);
            samples += SamplesUntil(chip, envelope => envelope < 100);
        }

        (Turns * SampleRate / samples).Should().BeApproximately(hertz, hertz * 0.1);
    }

    /// <summary>
    ///  Figure 2.15: how far the oscillator lowers a level at its most, where the slot's bit lets it.
    /// </summary>
    /// <param name="isOn">AMS-EN.</param>
    /// <param name="sensitivity">AMS.</param>
    /// <param name="decibels">The figure's level.</param>
    [TestMethod]
    [DataRow(true, 0, 0.0)]
    [DataRow(true, 1, 23.90625)]
    [DataRow(true, 2, 47.8125)]
    [DataRow(true, 3, 95.625)]
    [DataRow(false, 3, 0.0)]
    public void OscillatorLowersTheLevel(bool isOn, int sensitivity, double decibels)
    {
        Ym2151 chip = new();
        Set(chip, 0x80 + C2 + 7, 0x1F);
        Set(chip, 0xA0 + C2 + 7, isOn ? 0x80 : 0);
        Set(chip, 0x18, 0xFF);
        Set(chip, 0x19, 0x7F);
        Set(chip, 0x1B, 2);
        Set(chip, 0x3F, sensitivity);
        PlayNoise(chip, 0x4A);
        int most = 0;
        for (int i = 0; i < 3000; i++)
        {
            Samples(chip, 1);
            if (i > 100) { most = Math.Max(most, Envelope(chip)); }
        }

        (most * 0.09375).Should().BeApproximately(decibels, 1.5);
    }

    /// <summary>
    ///  Figure 2.8: how far the oscillator moves a note. At its most the chip moves it 800 cents, not the figure's 700.
    /// </summary>
    /// <param name="sensitivity">PMS.</param>
    /// <param name="cents">How far.</param>
    [TestMethod]
    [DataRow(0, 0)]
    [DataRow(1, 5)]
    [DataRow(3, 20)]
    [DataRow(4, 50)]
    [DataRow(5, 100)]
    [DataRow(6, 400)]
    [DataRow(7, 800)]
    public void OscillatorMovesTheNote(int sensitivity, int cents)
    {
        // The slowest square wave stays in its first half, at the most.
        Ym2151 chip = new();
        Set(chip, 0x19, 0xFF);
        Set(chip, 0x1B, 1);
        Set(chip, 0x38, sensitivity << 4);
        Play(chip, 0x4A);
        CentsOf(Hertz(chip, seconds: 2) / 440).Should().BeApproximately(cents, (cents * 0.02) + 3.5);
    }

    /// <summary>
    ///  The triangle bends the pitch up from the middle, then down.
    /// </summary>
    /// <param name="eighth">Where in its turn, in eighths.</param>
    /// <param name="cents">How far.</param>
    [TestMethod]
    [DataRow(1, 400)]
    [DataRow(2, 780)]
    [DataRow(3, 400)]
    [DataRow(5, -400)]
    [DataRow(6, -780)]
    [DataRow(7, -400)]
    public void TriangleBendsThePitchBothWays(int eighth, int cents)
    {
        // At this speed a turn takes 16,384 samples.
        Ym2151 chip = new();
        Set(chip, 0x18, 0xC0);
        Set(chip, 0x19, 0xFF);
        Set(chip, 0x1B, 2);
        Set(chip, 0x38, 0x70);
        Play(chip, 0x6A);
        const int Window = 400;
        Samples(chip, (eighth * 2048) - (Window / 2));
        double hertz = Cycles(Samples(chip, Window)) * SampleRate / Window;
        CentsOf(hertz / 1760).Should().BeApproximately(cents, 25);
    }

    /// <summary>
    ///  Bit 1 of the test register holds the oscillator at its start.
    /// </summary>
    [TestMethod]
    public void TestBitHoldsTheOscillator()
    {
        Ym2151 chip = new();
        Set(chip, 0x01, 2);
        Set(chip, 0x18, 0xFF);
        Set(chip, 0x19, 0xFF);
        Set(chip, 0x38, 0x70);
        Play(chip, 0x4A);
        CentsOf(Hertz(chip, seconds: 1) / 440).Should().BeApproximately(0, 2);
    }

    /// <summary>
    ///  Timer A takes 64 x (1024 - its value) clocks and timer B 1024 x (256 - its value). The flag shows and asks
    ///  for an interrupt only when it may, and stays until it is reset.
    /// </summary>
    /// <param name="isB">Whether it is timer B.</param>
    /// <param name="value">Its value.</param>
    /// <param name="clocks">The clocks it takes.</param>
    [TestMethod]
    [DataRow(false, 1023, 64)]
    [DataRow(false, 1000, 1536)]
    [DataRow(false, 0, 65536)]
    [DataRow(true, 255, 1024)]
    [DataRow(true, 250, 6144)]
    public void TimersRunOut(bool isB, int value, int clocks)
    {
        Ym2151 chip = new();
        Set(chip, 0x10, value >> 2);
        Set(chip, 0x11, value & 3);
        Set(chip, 0x12, value & 0xFF);
        int flag = isB ? 2 : 1;
        Set(chip, 0x14, 5 * flag);
        for (int i = 0; i < clocks - 1; i++) { chip.Tick(); }
        chip.Interrupt.Should().BeFalse();
        chip.Tick();
        chip.Interrupt.Should().BeTrue();
        (chip.ReadStatus() & 3).Should().Be(flag);

        Set(chip, 0x14, 0x15 * flag);
        chip.Interrupt.Should().BeFalse();
        for (int i = 0; i < clocks; i++) { chip.Tick(); }
        chip.Interrupt.Should().BeTrue("a timer goes on");

        Set(chip, 0x14, 0x11 * flag);
        for (int i = 0; i < 2 * clocks; i++) { chip.Tick(); }
        chip.Interrupt.Should().BeFalse("it may not");
    }

    /// <summary>
    ///  Timer B counts every sixteenth sample of the chip's, whenever it starts.
    /// </summary>
    [TestMethod]
    public void TimerBCountsTheChipsOwnTurns()
    {
        Ym2151 chip = new();
        Set(chip, 0x12, 254);
        Samples(chip, 5);
        Set(chip, 0x14, 0x0A);
        Samples(chip, 26);
        chip.Interrupt.Should().BeFalse();
        Samples(chip, 1);
        chip.Interrupt.Should().BeTrue();
    }

    /// <summary>
    ///  Timer A can press every key for a moment.
    /// </summary>
    [TestMethod]
    public void TimerPressesKeys()
    {
        Ym2151 chip = new();
        Set(chip, 0x20, 0xC7);
        Set(chip, 0x40 + C2, 1);
        Set(chip, 0x80 + C2, 0x1F);
        Set(chip, 0xE0 + C2, 0x0F);
        Set(chip, 0x28, 0x4A);
        Set(chip, 0x14, 0x01);
        Peak(chip).Should().Be(0);
        Set(chip, 0x14, 0x81);

        // The release takes some 390 of the timer's 1,024 samples, and then it is silent.
        float[] samples = Samples(chip, 4096);
        samples.Max().Should().BeGreaterThan(0.1f);
        samples.Count(s => s == 0).Should().BeGreaterThan(2000);
    }

    /// <summary>
    ///  A write shows as busy for 68 clocks.
    /// </summary>
    [TestMethod]
    public void WriteIsBusy()
    {
        Ym2151 chip = new();
        chip.Write(0, 0x20);
        chip.ReadStatus().Should().Be(0);
        chip.Write(1, 0xC0);
        for (int i = 0; i < 67; i++) { chip.Tick(); }
        chip.ReadStatus().Should().Be(0x80);
        chip.Tick();
        chip.ReadStatus().Should().Be(0);
    }

    /// <summary>
    ///  Bits 6 and 7 of <c>$1B</c> are the output pins.
    /// </summary>
    [TestMethod]
    public void ControlOutputsFollowTheirBits()
    {
        Ym2151 chip = new();
        Set(chip, 0x1B, 0x40);
        chip.ControlOutputs.Should().Be(1);
        Set(chip, 0x1B, 0x83);
        chip.ControlOutputs.Should().Be(2);
    }

    /// <summary>
    ///  The YM3012 keeps the top 9 bits of a level and its sign.
    /// </summary>
    [TestMethod]
    public void ConverterDropsLowBits()
    {
        Ym2151 chip = new();
        Play(chip, 0x4A);
        foreach (float sample in Samples(chip, 2000))
        {
            int level = (int)(sample * 32768);
            int size = Math.Abs(level);
            int unit = size >= 4096 ? 16 : size >= 2048 ? 8 : size >= 1024 ? 4 : size >= 512 ? 2 : 1;
            (level % unit).Should().Be(0);
        }
    }

    private static void Set(Ym2151 chip, int register, int value)
    {
        chip.Write(0, (byte)register);
        chip.Write(1, (byte)value);
    }

    // Plays C2 of channel 1 alone, at full level at once.
    private static void Play(Ym2151 chip, int keyCode, int fraction = 0, int multiple = 1)
    {
        Set(chip, 0x40 + C2, multiple);
        Set(chip, 0x20, 0xC7);
        Set(chip, 0x28, keyCode);
        Set(chip, 0x30, fraction << 2);
        Set(chip, 0x80 + C2, 0x1F);
        Set(chip, 0x08, 0x40);
    }

    // Plays channel 8's C2 as noise, whose level is the envelope itself.
    private static void PlayNoise(Ym2151 chip, int keyCode)
    {
        Set(chip, 0x0F, 0x9F);
        Set(chip, 0x27, 0xC7);
        Set(chip, 0x2F, keyCode);
        Set(chip, 0x08, 0x47);
    }

    // The converter's steps make it one off near full level.
    private static int Envelope(Ym2151 chip) => 1023 - (int)Math.Round(Math.Abs(chip.Left) * 16384);

    private static int SamplesUntil(Ym2151 chip, Func<int, bool> reached)
    {
        int samples = 0;
        do
        {
            Samples(chip, 1);
            samples++;
            samples.Should().BeLessThan(6_000_000);
        }
        while (!reached(Envelope(chip)));

        return samples;
    }

    private static float[] Samples(Ym2151 chip, int count)
    {
        float[] samples = new float[count];
        for (int i = 0; i < count; i++)
        {
            for (int clock = 0; clock < Ym2151.ClocksPerSample; clock++) { chip.Tick(); }
            samples[i] = chip.Left;
        }

        return samples;
    }

    private static float[] Playing(int connection, params int[] slots)
    {
        Ym2151 chip = new();
        Set(chip, 0x20, 0xC0 | connection);
        foreach (int slot in slots)
        {
            Set(chip, 0x40 + slot, 1 + (slot >> 3));
            Set(chip, 0x60 + slot, 0x10);
            Set(chip, 0x80 + slot, 0x1F);
        }

        Set(chip, 0x28, 0x4A);
        Set(chip, 0x08, 0x78);
        return Samples(chip, 500);
    }

    // How strong a frequency is in a second of sound.
    private static double Harmonic(float[] samples, int hertz)
    {
        double sine = 0;
        double cosine = 0;
        for (int i = 0; i < samples.Length; i++)
        {
            double angle = 2 * Math.PI * hertz * i / SampleRate;
            sine += samples[i] * Math.Sin(angle);
            cosine += samples[i] * Math.Cos(angle);
        }

        return Math.Sqrt((sine * sine) + (cosine * cosine));
    }

    private static double Peak(Ym2151 chip) => Samples(chip, 2000).Max(Math.Abs);

    // The waves in some time, with the part of the last one.
    private static double Cycles(Ym2151 chip, int seconds) => Cycles(Samples(chip, (int)(SampleRate * seconds)));

    private static double Cycles(float[] samples)
    {
        int rises = 0;
        double first = 0;
        double last = 0;
        for (int i = 1; i < samples.Length; i++)
        {
            if (samples[i - 1] >= 0 || samples[i] < 0) { continue; }
            last = i - (samples[i] / (samples[i] - samples[i - 1]));
            if (rises++ == 0) { first = last; }
        }

        return (double)(rises - 1) * samples.Length / (last - first);
    }

    private static double Hertz(Ym2151 chip, int seconds) => Cycles(chip, seconds) / seconds;

    private static double CentsOf(double ratio) => 1200 * Math.Log2(ratio);
}
