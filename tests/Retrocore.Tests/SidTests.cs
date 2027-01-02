// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The SID's voices, envelopes, registers and sound, read through OSC3, ENV3 and the samples it makes.
/// </summary>
[TestClass]
public class SidTests
{
    private const int Voice3 = 14;
    private const int Control = 4;
    private const int AttackDecay = 5;
    private const int SustainRelease = 6;
    private const int Osc3 = 0x1B;
    private const int Env3 = 0x1C;

    /// <summary>
    ///  The accumulator adds the frequency each cycle; OSC3 reads the sawtooth's top eight bits, the accumulator's bits
    ///  23-16, as the next cycle has them on the 6581.
    /// </summary>
    [TestMethod]
    public void SawtoothFollowsTheAccumulator()
    {
        Sid sid = Chip();
        SetFrequency(sid, 2, 0x1000);
        sid.Write(Voice3 + Control, 0x20);
        Advance(sid, 256);
        sid.Read(Osc3).Should().Be(0x10, "257 × $1000 is $101000");
        Advance(sid, (256 * 15) - 2);
        sid.Read(Osc3).Should().Be(0xFF, "4,095 × $1000 is $FFF000");
        sid.Tick();
        sid.Read(Osc3).Should().Be(0x00, "the accumulator wraps at 24 bits");
    }

    /// <summary>
    ///  The triangle is bits 22-11 of the accumulator, inverted while bit 23 is set.
    /// </summary>
    [TestMethod]
    public void TriangleFoldsAtBit23()
    {
        Sid sid = Chip();
        SetFrequency(sid, 2, 0x8000);
        sid.Write(Voice3 + Control, 0x10);
        Advance(sid, 127);
        sid.Read(Osc3).Should().Be(0x80, "$400000: bits 22-15 are $80");
        Advance(sid, 256);
        sid.Read(Osc3).Should().Be(0x7F, "$C00000: bit 23 inverts $800 to $7FF");
    }

    /// <summary>
    ///  The pulse is high while the sawtooth's 12 bits are at or above the pulse width, and while TEST is set; TEST
    ///  also holds the accumulator at 0.
    /// </summary>
    [TestMethod]
    public void PulseComparesWithTheWidth()
    {
        Sid sid = Chip();
        SetFrequency(sid, 2, 0x8000);
        sid.Write(Voice3 + 2, 0x00);
        sid.Write(Voice3 + 3, 0x08);
        sid.Write(Voice3 + Control, 0x40);
        Advance(sid, 255);
        sid.Read(Osc3).Should().Be(0x00, "$7F8000's top 12 bits are below $800");
        sid.Tick();
        sid.Read(Osc3).Should().Be(0xFF, "$800000's are at it");

        sid.Write(Voice3 + Control, 0x48);
        Advance(sid, 100);
        sid.Read(Osc3).Should().Be(0xFF, "TEST holds the pulse high");
        sid.Write(Voice3 + Control, 0x20);
        sid.Read(Osc3).Should().Be(0, "and the accumulator at 0");
    }

    /// <summary>
    ///  The noise starts as a reset leaves it, all ones shifted once with bit 17 inverted, and steps the cycle after bit
    ///  19 rises, shifting in bit 22 exclusive-or bit 17; OSC3 reads its taps, bit 0 last.
    /// </summary>
    [TestMethod]
    public void NoiseStepsAsBit19Rises()
    {
        Sid sid = Chip();
        SetFrequency(sid, 2, 0x8000);
        sid.Write(Voice3 + Control, 0x80);
        sid.Read(Osc3).Should().Be(0xFE, "the reset shifted in a 0");
        Advance(sid, 48);
        sid.Read(Osc3).Should().Be(0xFE);
        sid.Tick();
        sid.Read(Osc3).Should().Be(0xFC, "bit 19 rose at cycle 48 and the register shifted the cycle after; the first shift, at 17, cleared only bit 1, no tap");

        HashSet<byte> seen = [];
        for (int step = 0; step < 64; step++)
        {
            Advance(sid, 32);
            seen.Add(sid.Read(Osc3));
        }

        seen.Count.Should().BeGreaterThan(25, "the noise varies, one step a sample");
    }

    /// <summary>
    ///  SYNC resets a voice's accumulator as the voice before it reaches bit 23, and RING, from the cycle after it is
    ///  written, inverts its triangle while that voice's bit 23 is clear.
    /// </summary>
    [TestMethod]
    public void SyncAndRingFollowTheVoiceBefore()
    {
        Sid sid = Chip();
        SetFrequency(sid, 1, 0x8000);
        SetFrequency(sid, 2, 0x0100);
        sid.Write(Voice3 + Control, 0x22);
        Advance(sid, 300);
        sid.Read(Osc3).Should().Be(0, "synced at cycle 256, the accumulator is $2C00, not $12C00");

        Sid ring = Chip();
        SetFrequency(ring, 1, 0x8000);
        ring.Write(Voice3 + Control, 0x14);
        ring.Read(Osc3).Should().Be(0, "RING takes hold the cycle after");
        ring.Tick();
        ring.Read(Osc3).Should().Be(0xFF, "voice 2's bit 23 is clear, which inverts voice 3's triangle, 0, to $FFF");
        Advance(ring, 253);
        ring.Read(Osc3).Should().Be(0xFF);
        ring.Tick();
        ring.Read(Osc3).Should().Be(0, "voice 2's bit 23 is set next");
    }

    /// <summary>
    ///  Ring and sync take the voice before, voice 1 voice 3's: the same voices in each place sound the same, and
    ///  differ without ring and sync.
    /// </summary>
    [TestMethod]
    public void RingAndSyncWrapFromVoiceOneToThree()
    {
        IReadOnlyList<float> Play(int target, byte control)
        {
            Sid sid = Chip();
            SampleRecorder samples = new();
            sid.AudioSink = samples;
            int source = (target + 2) % 3;
            SetFrequency(sid, source, 0x0731);
            SetFrequency(sid, target, 0x1234);
            sid.Write((7 * target) + SustainRelease, 0xF0);
            sid.Write((7 * target) + Control, control);
            sid.Write(0x18, 0x0F);
            Advance(sid, 20_000);
            sid.FlushAudio();
            return samples.Values;
        }

        IReadOnlyList<float> first = Play(0, 0x17);
        Play(1, 0x17).Should().Equal(first);
        Play(2, 0x17).Should().Equal(first);
        Play(0, 0x11).Should().NotEqual(first, "ring and sync change the sound");
    }

    /// <summary>
    ///  A voice reset by sync makes no sync of its own that cycle: voice 1 and voice 2 both reach bit 23 at cycle 256,
    ///  voice 1 resets voice 2, and voice 3 runs on until voice 2 next rises, at 512.
    /// </summary>
    [TestMethod]
    public void AVoiceResetBySyncSyncsNothing()
    {
        Sid sid = Chip();
        SetFrequency(sid, 0, 0x8000);
        SetFrequency(sid, 1, 0x8000);
        SetFrequency(sid, 2, 0x0100);
        sid.Write(7 + Control, 0x02);
        sid.Write(Voice3 + Control, 0x22);
        Advance(sid, 300);
        sid.Read(Osc3).Should().Be(0x01, "$12C00, not synced at 256");
        Advance(sid, 210);
        sid.Read(Osc3).Should().Be(0x01, "$1FF00 is next");
        Advance(sid, 2);
        sid.Read(Osc3).Should().Be(0x00, "synced at 512");
    }

    /// <summary>
    ///  The 6581's OSC3, a cycle early, goes by the ring modulator's source as sync leaves it: voice 2, whose bit 23 is
    ///  set, is reset by voice 1 at cycle 512, and voice 3's triangle, at 0, is then inverted.
    /// </summary>
    [TestMethod]
    public void OscillatorThreeForeseesItsSourcesSync()
    {
        Sid sid = Chip();
        SetFrequency(sid, 0, 0x4000);
        sid.Write(7 + Control, 0x02);
        SetFrequency(sid, 1, 0x5000);
        sid.Write(Voice3 + Control, 0x14);
        Advance(sid, 510);
        sid.Read(Osc3).Should().Be(0x00);
        sid.Tick();
        sid.Read(Osc3).Should().Be(0xFF);
        sid.Tick();
        sid.Read(Osc3).Should().Be(0xFF);
    }

    /// <summary>
    ///  The 6581's OSC3, a cycle early, reads 0 in the cycle before a sync reset, by the rule the cycle applies: voice
    ///  2 reaches bit 23 at cycle 512 and resets voice 3, which would otherwise go on to $C00000; but when voice 1
    ///  resets voice 2 in the same cycle, voice 3 runs on.
    /// </summary>
    [TestMethod]
    public void OscillatorThreeForeseesTheSyncTheCycleApplies()
    {
        Sid Run(bool chain)
        {
            Sid sid = Chip();
            if (chain)
            {
                SetFrequency(sid, 0, 0x4000);
                sid.Write(7 + Control, 0x02);
            }

            SetFrequency(sid, 1, 0x4000);
            SetFrequency(sid, 2, 0x6000);
            sid.Write(Voice3 + Control, 0x22);
            Advance(sid, 511);
            return sid;
        }

        Sid synced = Run(chain: false);
        synced.Read(Osc3).Should().Be(0x00, "sync resets the accumulator next");
        synced.Tick();
        synced.Read(Osc3).Should().Be(0x00);

        Sid chained = Run(chain: true);
        chained.Read(Osc3).Should().Be(0xC0, "voice 2 is reset itself, so voice 3 is not");
        chained.Tick();
        chained.Read(Osc3).Should().Be(0xC0);
    }

    /// <summary>
    ///  Noise and pulse lock the noise register at 0; TEST held $A000 cycles fills it with ones, so its end shifts in a
    ///  0 and the noise reads $FE, where TEST held less leaves it at 0, its end shifting in a 1.
    /// </summary>
    [TestMethod]
    public void TestHeldLongFillsTheNoiseRegister()
    {
        byte Recover(int held)
        {
            Sid sid = Chip();
            SetFrequency(sid, 2, 0x2345);
            sid.Write(Voice3 + 3, 0x08);
            sid.Write(Voice3 + Control, 0xC0);
            Advance(sid, 20_000);
            sid.Read(Osc3).Should().Be(0, "locked up");
            sid.Write(Voice3 + Control, 0x88);
            Advance(sid, held);
            sid.Write(Voice3 + Control, 0x80);
            sid.Tick();
            return sid.Read(Osc3);
        }

        Recover(0xA000 + 10).Should().Be(0xFE);
        Recover(0x9000).Should().Be(0x01, "only bit 0, a tap, is set");
    }

    /// <summary>
    ///  Attack at rate 0 steps the envelope every 9 cycles, each step landing 3 cycles after the rate counter's match,
    ///  to 255 in 2,298.
    /// </summary>
    [TestMethod]
    public void AttackStepsAtItsRate()
    {
        Sid sid = Chip();
        sid.Write(Voice3 + AttackDecay, 0x00);
        sid.Write(Voice3 + SustainRelease, 0xF0);
        sid.Write(Voice3 + Control, 0x01);
        Advance(sid, 92);
        sid.Read(Env3).Should().Be(9);
        sid.Tick();
        sid.Read(Env3).Should().Be(10, "the match at cycle 90 lands at 93");
        Advance(sid, (255 * 9) + 3 - 93);
        sid.Read(Env3).Should().Be(255);
        Advance(sid, 1000);
        sid.Read(Env3).Should().Be(255, "the sustain level is 255");
    }

    /// <summary>
    ///  Decay and release step only every 1, 2, 4, 8, 16 or 30 rate periods as the envelope passes 93, 54, 26, 14 and 6,
    ///  so at rate 0 decay takes 756 periods of 9 cycles from 255 to 0, where the envelope freezes.
    /// </summary>
    [TestMethod]
    public void DecayIsExponentialAndFreezesAtZero()
    {
        Sid sid = Chip();
        sid.Write(Voice3 + AttackDecay, 0x00);
        sid.Write(Voice3 + SustainRelease, 0x00);
        sid.Write(Voice3 + Control, 0x01);
        int top = Until(sid, () => sid.Read(Env3) == 255);
        int bottom = Until(sid, () => sid.Read(Env3) == 0);
        bottom.Should().Be((756 * 9) + 1, "steps with the divider in use land a cycle later than the attack's");
        Advance(sid, 50_000);
        sid.Read(Env3).Should().Be(0);
        top.Should().Be((255 * 9) + 3);
    }

    /// <summary>
    ///  The rate counter resets only on reaching its period, so a rate lowered below its count runs through the counter's 32,767 states
    ///  before the envelope steps again.
    /// </summary>
    [TestMethod]
    public void LoweringTheRateDelaysTheEnvelope()
    {
        Sid sid = Chip();
        sid.Write(Voice3 + AttackDecay, 0x00);
        sid.Write(Voice3 + SustainRelease, 0xFF);
        sid.Write(Voice3 + Control, 0x01);
        Until(sid, () => sid.Read(Env3) == 255);
        sid.Write(Voice3 + Control, 0x00);
        Advance(sid, 1000);
        sid.Read(Env3).Should().Be(255, "release at rate 15 waits 31,251 cycles");

        sid.Write(Voice3 + SustainRelease, 0xF0);
        int delay = Until(sid, () => sid.Read(Env3) != 255);
        delay.Should().Be(32767 - 1000 + 9, "the 15-bit LFSR runs from 1,000 through its 32,767 states to 9");
    }

    /// <summary>
    ///  A write-only register reads the last byte written to the chip until it fades, and the paddles' registers take
    ///  their inputs every 512 cycles.
    /// </summary>
    [TestMethod]
    public void RegistersReadTheBusAndThePaddles()
    {
        Sid sid = Chip();
        sid.Write(0x05, 0x5A);
        sid.Read(0x00).Should().Be(0x5A);
        sid.Read(0x18).Should().Be(0x5A);
        Advance(sid, 0x2000 - 1);
        sid.Read(0x00).Should().Be(0x5A);
        sid.Tick();
        sid.Read(0x00).Should().Be(0, "the 6581's data lines have discharged");

        sid.Read(0x19).Should().Be(0xFF);
        sid.PaddleX = 100;
        sid.PaddleY = 7;
        Advance(sid, 512);
        sid.Read(0x19).Should().Be(100);
        sid.Read(0x1A).Should().Be(7);
    }

    /// <summary>
    ///  The sound is a voice's waveform times its envelope times the volume; voice 3 is silent with its OFF bit set
    ///  unless it is filtered; and the 6581's DC level makes the volume audible alone, where the 8580's barely does.
    /// </summary>
    [TestMethod]
    public void VoicesMixIntoTheSound()
    {
        Sid sid = Chip();
        SampleRecorder samples = new();
        sid.AudioSink = samples;
        SetFrequency(sid, 0, 0x1000);
        sid.Write(AttackDecay, 0x00);
        sid.Write(SustainRelease, 0xF0);
        sid.Write(Control, 0x21);
        sid.Write(0x18, 0x0F);
        Advance(sid, 20_000);
        sid.FlushAudio();
        samples.Spread.Should().BeGreaterThan(0.2f, "a full sawtooth at full volume");

        // The sink's 20 Hz high-pass would carry a step down for a while, so volume 0 plays from the start.
        Sid silent = Chip();
        SampleRecorder none = new();
        silent.AudioSink = none;
        SetFrequency(silent, 0, 0x1000);
        silent.Write(SustainRelease, 0xF0);
        silent.Write(Control, 0x21);
        Advance(silent, 20_000);
        silent.FlushAudio();
        none.Spread.Should().BeLessThan(0.01f, "volume 0");

        Sid three = Chip();
        SampleRecorder off = new();
        three.AudioSink = off;
        SetFrequency(three, 2, 0x1000);
        three.Write(Voice3 + SustainRelease, 0xF0);
        three.Write(Voice3 + Control, 0x21);
        three.Write(0x18, 0x8F);

        // The volume's write steps the 6581's DC level, which the sink's high-pass takes 100 ms to settle.
        Advance(three, 100_000);
        three.FlushAudio();
        off.Clear();
        Advance(three, 20_000);
        three.FlushAudio();
        off.Spread.Should().BeLessThan(0.01f, "voice 3 is off");

        // Filtered, OFF does not silence it.
        three.Write(0x15, 7);
        three.Write(0x16, 0xFF);
        three.Write(0x17, 0x04);
        three.Write(0x18, 0x9F);
        Advance(three, 100_000);
        three.FlushAudio();
        off.Clear();
        Advance(three, 20_000);
        three.FlushAudio();
        off.Spread.Should().BeGreaterThan(0.1f, "voice 3 is filtered");

        // The step a volume write makes, before the sink's 20 Hz high-pass takes the DC away, is the sound heard.
        (float quiet, float loud) = Offsets(SidModel.Mos6581);
        float step = Math.Abs(loud - quiet);
        step.Should().BeGreaterThan(0.05f, "the 6581's volume alone moves the output");
        (float quiet8580, float loud8580) = Offsets(SidModel.Mos8580);
        Math.Abs(loud8580 - quiet8580).Should().BeLessThan(step / 10);
    }

    /// <summary>
    ///  The low-pass filter at its lowest cutoff takes most of a 2.9 kHz sawtooth away, where a voice not filtered keeps
    ///  it; at its highest it passes most of it.
    /// </summary>
    [TestMethod]
    public void LowPassFilterAttenuates()
    {
        float Play(byte routing)
        {
            Sid sid = Chip();
            SampleRecorder samples = new();
            sid.AudioSink = samples;
            SetFrequency(sid, 0, 0xC000);
            sid.Write(SustainRelease, 0xF0);
            sid.Write(Control, 0x21);
            sid.Write(0x15, 0);
            sid.Write(0x16, 0);
            sid.Write(0x17, routing);
            sid.Write(0x18, 0x1F);
            Advance(sid, 50_000);
            samples.Clear();
            Advance(sid, 50_000);
            sid.FlushAudio();
            return samples.Spread;
        }

        float direct = Play(0x00);
        float filtered = Play(0x01);
        filtered.Should().BeLessThan(direct / 10);

        Sid open = Chip();
        SampleRecorder passed = new();
        open.AudioSink = passed;
        SetFrequency(open, 0, 0xC000);
        open.Write(SustainRelease, 0xF0);
        open.Write(Control, 0x21);
        open.Write(0x15, 7);
        open.Write(0x16, 0xFF);
        open.Write(0x17, 0x01);
        open.Write(0x18, 0x1F);
        Advance(open, 50_000);
        passed.Clear();
        Advance(open, 50_000);
        open.FlushAudio();
        passed.Spread.Should().BeGreaterThan(direct / 2);
    }

    /// <summary>
    ///  Each model's cutoff lies on its curve: with the resonance at its highest, the low-pass output of a quiet
    ///  triangle a fifth below the cutoff is louder than the high-pass output, and a fifth above it is quieter.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="cutoff">The cutoff register's 11 bits.</param>
    /// <param name="hertz">The cutoff on the model's curve.</param>
    [TestMethod]
    [DataRow(SidModel.Mos8580, 64, 493)]
    [DataRow(SidModel.Mos8580, 300, 1980)]
    [DataRow(SidModel.Mos6581, 100, 241)]
    [DataRow(SidModel.Mos6581, 800, 278)]
    [DataRow(SidModel.Mos6581, 1216, 578)]
    [DataRow(SidModel.Mos6581, 1500, 1613)]
    public void TheCutoffFollowsTheModelsCurve(SidModel model, int cutoff, int hertz)
    {
        // At the quietest sustain the 6581's cutoff rises little with the signal.
        float below = Filtered(model, cutoff, 0x10, hertz * 0.8, 0x10) / Filtered(model, cutoff, 0x40, hertz * 0.8, 0x10);
        float above = Filtered(model, cutoff, 0x10, hertz * 1.2, 0x10) / Filtered(model, cutoff, 0x40, hertz * 1.2, 0x10);
        below.Should().BeGreaterThan(1.1f);
        above.Should().BeLessThan(0.9f);
    }

    /// <summary>
    ///  A loud signal raises the 6581's cutoff, so more of it passes than of a quiet one; the 8580's filter is linear.
    /// </summary>
    [TestMethod]
    public void OnlyThe6581sCutoffRisesWithTheSignal()
    {
        static float Gain(SidModel model, int cutoff)
        {
            // A sustain of 15 is 15 times a sustain of 1.
            float loud = Filtered(model, cutoff, 0x10, 2500, 0xF0);
            return loud / (15 * Filtered(model, cutoff, 0x10, 2500, 0x10));
        }

        Gain(SidModel.Mos8580, 100).Should().BeApproximately(1, 0.02f);
        Gain(SidModel.Mos6581, 1216).Should().BeGreaterThan(1.5f);
    }

    /// <summary>
    ///  The 6581's voices take their DC level with them: through the low-pass output it comes out inverted, and through
    ///  the other outputs, or with no output chosen, not at all.
    /// </summary>
    [TestMethod]
    public void TheFilterTakesTheVoicesDcLevel()
    {
        float direct = Step(0x00, 0x0F);
        direct.Should().BeLessThan(-0.1f);
        Step(0x07, 0x1F).Should().BeApproximately(-direct, 0.01f);
        Step(0x07, 0x0F).Should().BeApproximately(0, 0.001f);
        Step(0x07, 0x6F).Should().BeApproximately(0, 0.001f);
        Step(0x01, 0x8F).Should().BeApproximately(direct / 3, 0.01f, "voice 2 alone is heard");

        static float Step(byte routing, byte modeVolume)
        {
            // The filter settles at volume 0, and the volume then steps by the level.
            Sid sid = Chip();
            SampleRecorder samples = new();
            sid.AudioSink = samples;
            sid.Write(0x17, routing);
            Advance(sid, 50_000);
            samples.Clear();
            sid.Write(0x18, modeVolume);
            Advance(sid, 2_000);
            sid.FlushAudio();
            return samples.Mean;
        }
    }

    /// <summary>
    ///  After a sound the filter comes fully to rest, whatever its cutoff and resonance and the voices it takes, which
    ///  lets a silent chip run many cycles at once.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(SidModel.Mos6581)]
    [DataRow(SidModel.Mos8580)]
    public void TheFilterComesToRestAfterASound(SidModel model)
    {
        foreach (byte cutoff in (ReadOnlySpan<byte>)[0x00, 0x60, 0xFF])
        {
            foreach (byte routing in (ReadOnlySpan<byte>)[0x01, 0x07, 0xF1, 0xF7])
            {
                Sid sid = new(model, 1_000_000) { AudioSink = new SampleRecorder() };
                SetFrequency(sid, 0, 0x1000);
                sid.Write(SustainRelease, 0xF0);
                sid.Write(Control, 0x21);
                sid.Write(0x16, cutoff);
                sid.Write(0x17, routing);
                sid.Write(0x18, 0x1F);
                Advance(sid, 20_000);
                sid.FlushAudio();
                sid.FilterAtRest.Should().BeFalse();
                sid.Write(Control, 0x20);
                Advance(sid, 400_000);
                sid.FlushAudio();
                sid.FilterAtRest.Should().BeTrue($"cutoff {cutoff:X2}, routing {routing:X2}");
            }
        }
    }

    // The swing of a filtered triangle at the sustain given, with the highest resonance, once it has settled.
    private static float Filtered(SidModel model, int cutoff, byte mode, double hertz, byte sustain)
    {
        Sid sid = new(model, 1_000_000);
        SampleRecorder samples = new();
        sid.AudioSink = samples;
        SetFrequency(sid, 0, (int)Math.Round(hertz * 16.777216));
        sid.Write(SustainRelease, sustain);
        sid.Write(Control, 0x11);
        sid.Write(0x15, (byte)(cutoff & 7));
        sid.Write(0x16, (byte)(cutoff >> 3));
        sid.Write(0x17, 0xF1);
        sid.Write(0x18, (byte)(mode | 0x8F));
        Advance(sid, 200_000);
        sid.FlushAudio();
        samples.Clear();
        Advance(sid, 50_000);
        sid.FlushAudio();
        return samples.Spread;
    }

    /// <summary>
    ///  The noise register steps as the specification gives it: from <c>$7FFFFE</c>, as a reset leaves it, each rise of
    ///  bit 19 shifts in bit 22 exclusive-or bit 17, and OSC3 reads bits 20, 18, 14, 11, 9, 5, 2 and 0.
    /// </summary>
    [TestMethod]
    public void NoiseFollowsItsRegisterForManySteps()
    {
        Sid sid = Chip();
        SetFrequency(sid, 2, 0x8000);
        sid.Write(Voice3 + Control, 0x80);
        int register = 0x7FFFFE;
        int[] taps = [20, 18, 14, 11, 9, 5, 2, 0];
        for (int step = 0; step < 200; step++)
        {
            Advance(sid, 32);
            register = ((register << 1) | (((register >> 22) ^ (register >> 17)) & 1)) & 0x7FFFFF;
            int expected = 0;
            for (int bit = 0; bit < 8; bit++)
            {
                expected |= ((register >> taps[bit]) & 1) << (7 - bit);
            }

            sid.Read(Osc3).Should().Be((byte)expected, $"step {step}");
        }
    }

    /// <summary>
    ///  Noise with the pulse clears the noise register's bits as they shift, so on the 6581 it locks up at 0 the same
    ///  way whether the sound is heard or OSC3 is read; a peek changes nothing. As OSC3 reads 0 with the two selected,
    ///  a cycle of noise alone shows the register.
    /// </summary>
    [TestMethod]
    public void CombinedNoiseLocksUpTheSameHeardOrNot()
    {
        byte[] Run(bool listen, bool read)
        {
            Sid sid = Chip();
            if (listen)
            {
                sid.AudioSink = new SampleRecorder();
            }

            SetFrequency(sid, 2, 0x2345);
            sid.Write(Voice3 + 3, 0x08);
            sid.Write(Voice3 + Control, 0xC0);
            List<byte> seen = [];
            for (int step = 0; step < 200; step++)
            {
                Advance(sid, 12);
                sid.Peek(Osc3);
                if (read)
                {
                    sid.Read(Osc3);
                }

                Advance(sid, 11);
                sid.Write(Voice3 + Control, 0x80);
                sid.Tick();
                if (read)
                {
                    sid.Read(Osc3);
                }

                seen.Add(sid.Peek(Osc3));
                sid.Write(Voice3 + Control, 0xC0);
            }

            return [.. seen];
        }

        byte[] quiet = Run(listen: false, read: false);
        Run(listen: true, read: false).Should().Equal(quiet);
        Run(listen: false, read: true).Should().Equal(quiet);
        quiet[0].Should().NotBe(0);
        quiet[^1].Should().Be(0, "noise and pulse pull the register down to 0");
    }

    /// <summary>
    ///  The pulse width takes only the low four bits of its high register, and the AND of the sawtooth and the pulse
    ///  is the sawtooth while the pulse is high, on the 8580.
    /// </summary>
    [TestMethod]
    public void PulseWidthAndCombinedWaveforms()
    {
        Sid sid = Chip(SidModel.Mos8580);
        SetFrequency(sid, 2, 0x8000);
        sid.Write(Voice3 + 2, 0x00);
        sid.Write(Voice3 + 3, 0xF8);
        sid.Write(Voice3 + Control, 0x40);
        Advance(sid, 257);
        sid.Read(Osc3).Should().Be(0xFF, "the width is $800, its top four bits ignored, and $808 is above it");

        sid.Write(Voice3 + Control, 0x60);
        sid.Read(Osc3).Should().Be(0x80, "sawtooth $808 AND a high pulse");
        Advance(sid, 256);
        sid.Read(Osc3).Should().Be(0x00, "sawtooth $000, pulse low");
    }

    /// <summary>
    ///  The accumulator powers up as $555555, and a reset leaves it alone (VICE's oscinit, from real chips).
    /// </summary>
    [TestMethod]
    public void TheAccumulatorOutlivesAReset()
    {
        Sid sid = new(SidModel.Mos6581, 1_000_000);
        sid.Write(Voice3 + Control, 0x20);
        sid.Read(Osc3).Should().Be(0x55);
        SetFrequency(sid, 2, 0x1000);
        Advance(sid, 0x200);
        sid.Reset();
        sid.Write(Voice3 + Control, 0x20);
        sid.Read(Osc3).Should().Be(0x75, "$200 × $1000 further");
    }

    /// <summary>
    ///  With no waveform selected OSC3 keeps the last one, then fades to 0 within three seconds (VICE's osc3-wave0),
    ///  whether each cycle runs in full or not.
    /// </summary>
    /// <param name="sync">Whether SYNC makes each cycle run in full.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AWaveformLetGoFades(bool sync)
    {
        Sid sid = Chip();
        sid.Write(Voice3 + Control, 0x40);
        sid.Tick();
        sid.Write(Voice3 + Control, (byte)(sync ? 2 : 0));
        Advance(sid, 1_000_000);
        sid.Read(Osc3).Should().Be(0xFF);
        Advance(sid, 2_000_000);
        sid.Read(Osc3).Should().Be(0);
    }

    /// <summary>
    ///  A waveform held fades in the same cycle of the sound whether the cycles run one by one or together.
    /// </summary>
    [TestMethod]
    public void AWaveformHeldFadesInTheSameCycleHeard()
    {
        IReadOnlyList<float> Play(bool together)
        {
            Sid sid = Chip();
            SampleRecorder samples = new();
            sid.AudioSink = samples;
            sid.Write(0x18, 0x0F);
            sid.Tick();
            sid.Write(Voice3 + SustainRelease, 0xF0);
            sid.Tick();
            sid.Write(Voice3 + Control, 0x41);
            Advance(sid, 5_000);
            sid.Write(Voice3 + Control, 0x01);
            Advance(sid, 0x200000 - 600);
            for (int cycle = 0; cycle < 1_200; cycle++)
            {
                sid.Tick();
                if (!together)
                {
                    sid.Read(Env3);
                }
            }

            sid.FlushAudio();
            return samples.Values;
        }

        IReadOnlyList<float> stepped = Play(together: false);
        stepped[^1].Should().NotBe(stepped[^60], "the waveform faded");
        Play(together: true).Should().Equal(stepped);
    }

    /// <summary>
    ///  A reset fills the noise register, and the accumulator's bit 19, which it leaves set, doesn't shift it.
    /// </summary>
    [TestMethod]
    public void AResetShiftsTheNoiseOnce()
    {
        Sid sid = Chip();
        SetFrequency(sid, 2, 0x8000);
        sid.Write(Voice3 + Control, 0x80);
        Advance(sid, 17 + (32 * 40));
        sid.Read(Osc3).Should().NotBe(0xFE);
        sid.Reset();
        sid.Write(Voice3 + Control, 0x80);
        Advance(sid, 4);
        for (int shift = 0; shift < 3; shift++)
        {
            // Only TEST's end shifts it: a shift by the reset would show $FC a turn sooner.
            sid.Read(Osc3).Should().Be(shift < 2 ? (byte)0xFE : (byte)0xFC);
            sid.Write(Voice3 + Control, 0x88);
            sid.Tick();
            sid.Write(Voice3 + Control, 0x80);
            Advance(sid, 2);
        }
    }

    /// <summary>
    ///  With the sawtooth the triangle isn't inverted while bit 23 is set: it is the accumulator from bit 22 down, so
    ///  the two give the bits set beside a set one. Chips measured in VICE's oscsample1 have no others.
    /// </summary>
    [TestMethod]
    public void TriangleWithSawtoothIsNotInverted()
    {
        Sid sid = Chip(SidModel.Mos8580);
        SetFrequency(sid, 2, 0x1000);
        sid.Write(Voice3 + Control, 0x30);
        Advance(sid, 0xFFF);
        sid.Read(Osc3).Should().Be(0xFF);
        Advance(sid, 0x1000 - 0x100);
        sid.Read(Osc3).Should().Be(0xCF, "the sawtooth is $EF and the triangle $DF");
    }

    /// <summary>
    ///  TEST's end shifts what the lines still hold into the noise register, for the waveforms before and after it: the
    ///  values that VICE's wb_testsuite and noisewriteback programs and logs carry from real chips, each read after a
    ///  shift by TEST.
    /// </summary>
    /// <param name="model">The chip.</param>
    /// <param name="before">The waveforms selected in TEST, as the control register's top four bits.</param>
    /// <param name="after">The waveforms selected as it ends.</param>
    /// <param name="measured">OSC3's values after it.</param>
    [TestMethod]
    [DataRow(SidModel.Mos6581, 0x8, 0x8, "FE FC FC FC F8 F8 F8 F8 F0 F0")]
    [DataRow(SidModel.Mos6581, 0x8, 0xE, "FE 6C D8 B5 D8 6A B1 F8 07 F0")]
    [DataRow(SidModel.Mos6581, 0x9, 0x9, "6C 48 91 91 4A 23 B1 07 07 62")]
    [DataRow(SidModel.Mos6581, 0x9, 0x8, "FE FC FC FC F8 F8 F8 F8 F0 F0")]
    [DataRow(SidModel.Mos6581, 0x9, 0xA, "FE 6C D8 B5 D8 6A B1 F8 07 F0")]
    [DataRow(SidModel.Mos6581, 0x9, 0xC, "FE FC FC FC F8 F8 F8 F8 F0 F0")]
    [DataRow(SidModel.Mos6581, 0xC, 0xC, "FE FC FC FC F8 F8 F8 F8 F0 F0")]
    [DataRow(SidModel.Mos6581, 0xD, 0xC, "FC F8 F4 F8 E8 F0 F8 C0 F0 E0")]
    [DataRow(SidModel.Mos6581, 0xD, 0xE, "FC 68 D0 B1 C8 62 B1 C0 07 E0")]
    [DataRow(SidModel.Mos8580, 0x8, 0xE, "FE 6C D8 B5 D8 6A B1 F8 07 F0")]
    [DataRow(SidModel.Mos8580, 0x9, 0x8, "FE FC FC FC F8 F8 F8 F8 F0 F0")]
    [DataRow(SidModel.Mos8580, 0xA, 0xD, "6C 48 91 91 4A 23 B1 07")]
    [DataRow(SidModel.Mos8580, 0xC, 0x8, "FE FC FC FC F8 F8 F8 F8 F0 F0")]
    [DataRow(SidModel.Mos8580, 0xC, 0x9, "FC 68 D8 B1 D8 62 B1")]
    [DataRow(SidModel.Mos8580, 0xC, 0xA, "FE 6C D8 B5 D8 6A B1 F8 07 F0")]
    [DataRow(SidModel.Mos8580, 0xC, 0xC, "FE FC FC FC F8 F8 F8 F8 F0 F0")]
    [DataRow(SidModel.Mos8580, 0xC, 0xE, "FC 68 D8 B1 D8 62 B1 E0 07 E0")]
    [DataRow(SidModel.Mos8580, 0xC, 0xF, "6C 48 91 91 4A 23 B1 07 07 62")]
    public void TestsEndShiftsWhatTheLinesHold(SidModel model, int before, int after, string measured)
    {
        Sid sid = Chip(model);
        Set(0x88, 50_000);
        Set((before << 4) | 8, 8);
        Set(after << 4, 12);
        string read = string.Empty;
        for (int count = 0; count < measured.Length; count += 3)
        {
            Set(0x88, 6);
            Set(0x80, 4);
            read += $" {sid.Read(Osc3):X2}";
        }

        read.TrimStart().Should().Be(measured);

        void Set(int control, int cycles)
        {
            sid.Write(Voice3 + Control, (byte)control);
            Advance(sid, cycles);
        }
    }

    /// <summary>
    ///  Setting TEST and noise with the triangle or the sawtooth in one write clears the noise register's taps, as
    ///  VICE's noiselfsrinit does to clear it all; with TEST set already, that keeps them.
    /// </summary>
    [TestMethod]
    public void TestSetWithAWaveformClearsTheNoise()
    {
        Read(0x98).Should().Be(0);
        Read(0x88, 0x98).Should().Be(0xFE);

        byte Read(params byte[] controls)
        {
            Sid sid = Chip(SidModel.Mos8580);
            sid.Write(Voice3 + Control, 0x80);
            sid.Tick();
            foreach (byte control in controls)
            {
                sid.Write(Voice3 + Control, control);
                sid.Tick();
            }

            sid.Write(Voice3 + Control, 0x88);
            sid.Tick();
            return sid.Read(Osc3);
        }
    }

    /// <summary>
    ///  Noise with the pulse reads 0 at once on the 6581, whose register each shift clears; the 8580 loses its low
    ///  bits, and so fades out (VICE's wf12nsr, from both chips).
    /// </summary>
    [TestMethod]
    public void NoiseWithPulseDependsOnTheModel()
    {
        Read(SidModel.Mos6581).Should().OnlyContain(value => value == 0);
        List<byte> later = Read(SidModel.Mos8580);
        later.Take(2).Should().Equal(0xF8, 0xF8);
        later[^1].Should().Be(0);

        static List<byte> Read(SidModel model)
        {
            Sid sid = Chip(model);
            SetFrequency(sid, 2, 0xFFFF);
            sid.Write(Voice3 + Control, 0xC0);
            List<byte> values = [];
            for (int read = 0; read < 200; read++)
            {
                Advance(sid, 16);
                values.Add(sid.Read(Osc3));
            }

            return values;
        }
    }

    /// <summary>
    ///  A waveform that pulls the sawtooth's top bit low clears the accumulator's bit 23 on the 6581, but not
    ///  on the 8580 (VICE's osc_topbit, from both chips).
    /// </summary>
    /// <param name="model">The chip.</param>
    /// <param name="frequency">The frequency, 256 cycles of which give the accumulator.</param>
    /// <param name="expected">Its top bit after.</param>
    [TestMethod]
    [DataRow(SidModel.Mos6581, 0x8000, 0x00)]
    [DataRow(SidModel.Mos8580, 0x8000, 0x80)]
    [DataRow(SidModel.Mos6581, 0xE000, 0x00)]
    [DataRow(SidModel.Mos8580, 0xE000, 0x80)]
    public void ASawtoothPulledLowClearsTheTopBit(SidModel model, int frequency, int expected)
    {
        Sid sid = Chip(model);
        SetFrequency(sid, 2, frequency);
        sid.Write(Voice3 + Control, 0x20);
        Advance(sid, 256);
        SetFrequency(sid, 2, 0);
        sid.Tick();
        (sid.Read(Osc3) & 0x80).Should().Be(0x80);
        sid.Write(Voice3 + Control, 0x30);
        Advance(sid, 2);
        sid.Write(Voice3 + Control, 0x20);
        sid.Tick();
        (sid.Read(Osc3) & 0x80).Should().Be(expected);
    }

    /// <summary>
    ///  A step the rate counter starts as the gate goes on is still the release's: three cycles of gate at each of the
    ///  nine phases of its period, from $40. With the attack's it is $40, not $3E, at phase 2, and VICE's env_test
    ///  programs then differ from real chips.
    /// </summary>
    [TestMethod]
    public void AStepUnderWayIsNotTheAttacks()
    {
        List<byte> values = [];
        for (int phase = 0; phase < 9; phase++)
        {
            Sid sid = Chip();
            sid.Write(Voice3 + SustainRelease, 0xF0);
            sid.Write(Voice3 + Control, 1);
            Advance(sid, 3_000);
            sid.Write(Voice3 + Control, 0);
            Until(sid, () => sid.Peek(Env3) == 0x40);
            Advance(sid, 20 + phase);
            sid.Write(Voice3 + Control, 1);
            Advance(sid, 3);
            sid.Write(Voice3 + Control, 0);
            Advance(sid, 14);
            values.Add(sid.Peek(Env3));
        }

        values.Should().Equal(0x40, 0x40, 0x3E, 0x3E, 0x3E, 0x3E, 0x3E, 0x3E, 0x3E);
    }

    /// <summary>
    ///  Decay stops at the sustain level, the nibble times 17; rate 1 steps every 32 cycles; and an attack begun at 255
    ///  wraps the envelope to 0, where it freezes until the next gate (release rate 0, so the delay bug does not hold it).
    /// </summary>
    [TestMethod]
    public void EnvelopeSustainsAndFreezesOnTheWrap()
    {
        Sid sid = Chip();
        sid.Write(Voice3 + AttackDecay, 0x10);
        sid.Write(Voice3 + SustainRelease, 0x80);
        sid.Write(Voice3 + Control, 0x01);
        Until(sid, () => sid.Read(Env3) == 1).Should().Be(35, "rate 1's period, and the step 3 cycles later");
        Until(sid, () => sid.Read(Env3) == 255);
        Advance(sid, 200_000);
        sid.Read(Env3).Should().Be(0x88, "sustain 8 holds at $88");

        Sid wrap = Chip();
        wrap.Write(Voice3 + AttackDecay, 0x00);
        wrap.Write(Voice3 + SustainRelease, 0xF0);
        wrap.Write(Voice3 + Control, 0x01);
        Until(wrap, () => wrap.Read(Env3) == 255);
        wrap.Write(Voice3 + Control, 0x00);
        wrap.Write(Voice3 + Control, 0x01);
        Until(wrap, () => wrap.Read(Env3) == 0);
        Advance(wrap, 50_000);
        wrap.Read(Env3).Should().Be(0, "the wrap froze it");
        wrap.Write(Voice3 + Control, 0x00);
        Advance(wrap, 50_000);
        wrap.Read(Env3).Should().Be(0);
        wrap.Write(Voice3 + Control, 0x01);
        Advance(wrap, 100);
        wrap.Read(Env3).Should().BeGreaterThan(0, "a new gate starts the attack");
    }

    /// <summary>
    ///  An envelope passes the cycles between its rate counter's events by counting alone, and lands on each event as
    ///  a voice stepped in full each cycle does. Writing the attack and decay their own value makes a voice step in
    ///  full, so one written so every cycle is the reference. Random writes come close together, to land on both sides
    ///  of matches and in the count pipeline, and far apart, to run the delay bug's 32,767 states, with sustain,
    ///  release to the freeze, and resets.
    /// </summary>
    [TestMethod]
    public void SkippedEnvelopeCyclesMatchFullSteps()
    {
        SidVoice source = new(SidModel.Mos6581);
        SidVoice skipping = new(SidModel.Mos6581);
        SidVoice stepped = new(SidModel.Mos6581);
        Random random = new(6581);
        int next = 0;
        for (int cycle = 0; cycle < 4_000_000; cycle++)
        {
            if (cycle == next)
            {
                int action = random.Next(100);
                byte value = (byte)((Rate(random) << 4) | Rate(random));
                switch (action)
                {
                    case < 30:
                        skipping.AttackDecay = stepped.AttackDecay = value;
                        break;
                    case < 55:
                        skipping.SustainRelease = stepped.SustainRelease = value;
                        break;
                    case < 99:
                        byte control = (byte)((skipping.Control & 0xF0) | (random.Next(2) == 0 ? 0 : 1));
                        skipping.WriteControl(control, source);
                        stepped.WriteControl(control, source);
                        break;
                    default:
                        skipping.Reset();
                        stepped.Reset();
                        break;
                }

                next = cycle + 1 + (random.Next(4) == 0 ? random.Next(70_000) : random.Next(40));
            }

            stepped.AttackDecay = stepped.AttackDecay;
            skipping.ClockEnvelope();
            stepped.ClockEnvelope();
            if (skipping.Envelope != stepped.Envelope
                || skipping.State != stepped.State
                || skipping.RateCounter != stepped.RateCounter)
            {
                (skipping.Envelope, skipping.State, skipping.RateCounter).Should().Be(
                    (stepped.Envelope, stepped.State, stepped.RateCounter), $"cycle {cycle}");
            }
        }

        // Mostly the fast rates, so the counter meets its period often.
        static int Rate(Random random) => random.Next(2) == 0 ? random.Next(4) : random.Next(16);
    }

    /// <summary>
    ///  A reset clears the voices, envelopes, paddles and data lines; the 8580's lines hold a byte for 65,536 cycles and
    ///  more; a read of OSC3 leaves its value on them; and the paddles hold until the next 512-cycle read, which
    ///  <see cref="Sid.ReadsPaddlesNext"/> marks a cycle ahead.
    /// </summary>
    [TestMethod]
    public void ResetFadeAndPaddleTiming()
    {
        Sid sid = Chip();
        SetFrequency(sid, 2, 0x1000);
        sid.Write(Voice3 + SustainRelease, 0xF0);
        sid.Write(Voice3 + Control, 0x21);
        sid.PaddleX = 9;
        Advance(sid, 511);
        sid.Read(0x19).Should().Be(0xFF, "not yet read");
        sid.Tick();
        sid.Read(0x19).Should().Be(9);
        sid.Read(Osc3).Should().Be(sid.Peek(0x00), "the read left OSC3 on the lines");
        sid.Reset();
        sid.Read(Osc3).Should().Be(0);
        sid.Read(Env3).Should().Be(0);
        sid.Read(0x19).Should().Be(0xFF);
        sid.Read(0x00).Should().Be(0xFF, "the read of POTX left $FF on the lines");

        Sid modern = new(SidModel.Mos8580, 1_000_000);
        modern.Write(0x00, 0x77);
        Advance(modern, 0x10000);
        modern.Read(0x05).Should().Be(0x77, "the 8580 holds it for $A2000 cycles");

        Sid fresh = Chip();
        for (int cycle = 0; cycle < 1024; cycle++)
        {
            fresh.ReadsPaddlesNext.Should().Be((cycle & 511) == 511, $"cycle {cycle}");
            fresh.Tick();
        }
    }

    private static (float Quiet, float Loud) Offsets(SidModel model)
    {
        Sid sid = new(model, 1_000_000);
        SampleRecorder samples = new();
        sid.AudioSink = samples;
        Advance(sid, 5_000);
        sid.FlushAudio();
        float quiet = samples.Mean;
        samples.Clear();
        sid.Write(0x18, 0x0F);
        Advance(sid, 5_000);
        sid.FlushAudio();
        return (quiet, samples.Mean);
    }

    /// <summary>
    ///  A chip whose cycles wait until something looks at it gives the same registers and the same sound as one that
    ///  runs each cycle in full, whatever is written.
    /// </summary>
    /// <param name="seed">The run's seed.</param>
    /// <param name="listening">Whether a sink takes the sound.</param>
    [TestMethod]
    [DataRow(1, true)]
    [DataRow(2, true)]
    [DataRow(3, false)]
    [DataRow(4, false)]
    public void CyclesThatWaitAreRunTheSame(int seed, bool listening)
    {
        Random random = new(seed);
        Sid each = Chip();
        Sid later = Chip();
        CollectingAudioSink eachSound = new();
        CollectingAudioSink laterSound = new();
        if (listening)
        {
            each.AudioSink = eachSound;
            later.AudioSink = laterSound;
        }

        for (int step = 0; step < 20_000; step++)
        {
            // Now and then a while with every voice off, and mostly no sync, nor noise with another waveform.
            bool quiet = (step / 2_000) % 2 == 1;
            int register = random.Next(25);
            int value = random.Next(256);
            if (register < 21 && register % 7 == 4)
            {
                value = quiet ? random.Next(4) << 5 : random.Next(4) != 0 ? (0x10 << random.Next(4)) | (value & 0x0D) : value;
            }
            else if (register < 21 && register % 7 >= 5 && random.Next(3) != 0)
            {
                value &= 0x33;
            }

            if (random.Next(1_000) == 0)
            {
                each.Reset();
                later.Reset();
            }

            // A sink that comes back takes up the sound where it is then.
            if (listening && random.Next(1_000) == 0)
            {
                each.AudioSink = later.AudioSink = null;
            }
            else if (listening && each.AudioSink is null && random.Next(20) == 0)
            {
                each.AudioSink = eachSound;
                later.AudioSink = laterSound;
            }

            each.Write(register, (byte)value);
            later.Write(register, (byte)value);
            if (random.Next(4) == 0) { each.PaddleX = later.PaddleX = (byte)value; }
            int cycles = random.Next(500) == 0 ? 9_000 : random.Next(8) == 0 ? random.Next(3_000) : random.Next(60);
            for (int cycle = 0; cycle < cycles; cycle++)
            {
                later.ReadsPaddlesNext.Should().Be(each.ReadsPaddlesNext);
                each.TickAtOnce();
                later.Tick();
            }

            if (random.Next(3) == 0)
            {
                for (int read = 0x18; read < 0x1D; read++)
                {
                    later.Peek(read).Should().Be(each.Peek(read), $"step {step}");
                }
            }
        }

        // What a chip that nothing listened to comes to is heard at the end.
        each.Write(24, 15);
        later.Write(24, 15);
        each.AudioSink = eachSound;
        later.AudioSink = laterSound;
        for (int cycle = 0; cycle < 50_000; cycle++)
        {
            each.TickAtOnce();
            later.Tick();
        }

        each.FlushAudio();
        later.FlushAudio();
        laterSound.Samples.Length.Should().Be(eachSound.Samples.Length);
        laterSound.Samples.SequenceEqual(eachSound.Samples).Should().BeTrue();
    }

    /// <summary>
    ///  A sink that looks at the chip, writes to it, resets it, lets go of it or throws finds it as it is in the cycle
    ///  that fills the block, and cycles that wait come to the same after.
    /// </summary>
    /// <param name="act">What the sink does.</param>
    [TestMethod]
    [DataRow("look")]
    [DataRow("write")]
    [DataRow("reset")]
    [DataRow("detach")]
    [DataRow("throw")]
    public void ASinkFindsAWholeChip(string act)
    {
        List<int> each = Run(sid => sid.TickAtOnce());
        List<int> later = Run(sid => sid.Tick());
        later.Should().Equal(each);

        List<int> Run(Action<Sid> tick)
        {
            Random random = new(5);
            Sid sid = Chip();
            List<int> seen = [];
            int blocks = 0;
            CallbackAudioSink? sink = null;
            sink = new(() =>
            {
                blocks++;
                Look();
                if (act == "write")
                {
                    sid.Write(5 + (7 * (blocks % 3)), (byte)(blocks * 0x35));
                    sid.Write(24, (byte)blocks);
                }

                if (act == "reset" && blocks % 5 == 0) { sid.Reset(); }
                if (act == "detach") { sid.AudioSink = null; }
                if (act == "throw") { throw new InvalidOperationException(); }
            });

            sid.AudioSink = sink;
            for (int cycle = 0; cycle < 400_000; cycle++)
            {
                if (cycle % 1_000 == 0)
                {
                    int register = random.Next(25);
                    sid.Write(register, (byte)(register % 7 == 4 ? random.Next(2) | (0x10 << random.Next(4)) : random.Next(256)));
                    if (act == "detach") { sid.AudioSink = sink; }
                }

                if (sid.ReadsPaddlesNext) { sid.PaddleX = (byte)random.Next(256); }
                try
                {
                    tick(sid);
                }
                catch (InvalidOperationException)
                {
                    seen.Add(cycle);
                }

                if (cycle % 7_001 == 0) { Look(); }
            }

            blocks.Should().BeGreaterThan(20);
            return seen;

            void Look()
            {
                for (int register = 0x18; register < 0x1D; register++) { seen.Add(sid.Peek(register)); }
            }
        }
    }

    // A chip just reset, with the accumulators at 0: TEST clears them, and a reset leaves them alone.
    private static Sid Chip(SidModel model = SidModel.Mos6581)
    {
        Sid sid = new(model, 1_000_000);
        for (int voice = 0; voice < 3; voice++)
        {
            sid.Write((7 * voice) + Control, 8);
            sid.Tick();
        }

        sid.Reset();
        return sid;
    }

    private static void SetFrequency(Sid sid, int voice, int frequency)
    {
        sid.Write(voice * 7, (byte)frequency);
        sid.Write((voice * 7) + 1, (byte)(frequency >> 8));
    }

    private static void Advance(Sid sid, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            sid.Tick();
        }
    }

    private static int Until(Sid sid, Func<bool> condition)
    {
        for (int cycle = 1; cycle <= 1_000_000; cycle++)
        {
            sid.Tick();
            if (condition())
            {
                return cycle;
            }
        }

        throw new InvalidOperationException("The condition never held.");
    }
}
