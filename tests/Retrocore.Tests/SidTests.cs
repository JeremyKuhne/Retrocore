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
    ///  23-16.
    /// </summary>
    [TestMethod]
    public void SawtoothFollowsTheAccumulator()
    {
        Sid sid = Chip();
        SetFrequency(sid, 2, 0x1000);
        sid.Write(Voice3 + Control, 0x20);
        Advance(sid, 256);
        sid.Read(Osc3).Should().Be(0x10, "256 × $1000 is $100000");
        Advance(sid, (256 * 15) - 1);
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
        Advance(sid, 128);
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
        sid.Read(Osc3).Should().Be(0x00);
        sid.Tick();
        sid.Read(Osc3).Should().Be(0xFF, "$800000's top 12 bits reach $800");

        sid.Write(Voice3 + Control, 0x48);
        Advance(sid, 100);
        sid.Read(Osc3).Should().Be(0xFF, "TEST holds the pulse high");
        sid.Write(Voice3 + Control, 0x20);
        sid.Read(Osc3).Should().Be(0, "and the accumulator at 0");
    }

    /// <summary>
    ///  The noise starts all ones and steps as bit 19 rises, shifting in bit 22 exclusive-or bit 17; OSC3 reads its taps,
    ///  bit 0 last.
    /// </summary>
    [TestMethod]
    public void NoiseStepsAsBit19Rises()
    {
        Sid sid = Chip();
        SetFrequency(sid, 2, 0x8000);
        sid.Write(Voice3 + Control, 0x80);
        sid.Read(Osc3).Should().Be(0xFF);
        Advance(sid, 15);
        sid.Read(Osc3).Should().Be(0xFF);
        sid.Tick();
        sid.Read(Osc3).Should().Be(0xFE, "bits 22 and 17 were both 1, so a 0 shifted in");

        HashSet<byte> seen = [];
        for (int step = 0; step < 64; step++)
        {
            Advance(sid, 32);
            seen.Add(sid.Read(Osc3));
        }

        seen.Count.Should().BeGreaterThan(25, "the noise varies, one step a sample");
    }

    /// <summary>
    ///  SYNC resets a voice's accumulator as the voice before it reaches bit 23, and RING inverts its triangle while
    ///  that voice's bit 23 is set.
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
        Advance(ring, 255);
        ring.Read(Osc3).Should().Be(0);
        ring.Tick();
        ring.Read(Osc3).Should().Be(0xFF, "voice 2's bit 23 inverts voice 3's triangle, 0, to $FFF");
    }

    /// <summary>
    ///  Attack at rate 0 steps the envelope every 9 cycles, to 255 in 2,295.
    /// </summary>
    [TestMethod]
    public void AttackStepsAtItsRate()
    {
        Sid sid = Chip();
        sid.Write(Voice3 + AttackDecay, 0x00);
        sid.Write(Voice3 + SustainRelease, 0xF0);
        sid.Write(Voice3 + Control, 0x01);
        Advance(sid, 89);
        sid.Read(Env3).Should().Be(9);
        sid.Tick();
        sid.Read(Env3).Should().Be(10);
        Advance(sid, (255 * 9) - 90);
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
        bottom.Should().Be(756 * 9);
        Advance(sid, 50_000);
        sid.Read(Env3).Should().Be(0);
        top.Should().Be(255 * 9);
    }

    /// <summary>
    ///  The rate counter resets only on reaching its period, so a rate lowered below its count runs on to 32,768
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
        delay.Should().Be(32768 - 1000 + 9, "the counter runs from 1,000 to 32,767, wraps, and reaches 9");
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
    ///  unless it is filtered; and the 6581's offset makes the volume audible alone, where the 8580's barely does.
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

        // The volume's write steps the 6581's offset, which the sink's high-pass takes 100 ms to settle.
        Advance(three, 100_000);
        three.FlushAudio();
        off.Clear();
        Advance(three, 20_000);
        three.FlushAudio();
        off.Spread.Should().BeLessThan(0.01f, "voice 3 is off");

        // The step a volume write makes, before the sink's 20 Hz high-pass takes the DC away, is the sound heard.
        (float quiet, float loud) = Offsets(SidModel.Mos6581);
        (loud - quiet).Should().BeGreaterThan(0.05f, "the 6581's volume alone moves the output");
        (float quiet8580, float loud8580) = Offsets(SidModel.Mos8580);
        (loud8580 - quiet8580).Should().BeLessThan((loud - quiet) / 10);
    }

    /// <summary>
    ///  The low-pass filter at its lowest cutoff takes most of a 4 kHz sawtooth away, where a voice not filtered keeps
    ///  it.
    /// </summary>
    [TestMethod]
    public void LowPassFilterAttenuates()
    {
        float Play(byte routing)
        {
            Sid sid = Chip();
            SampleRecorder samples = new();
            sid.AudioSink = samples;
            SetFrequency(sid, 0, 0x10C0);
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

    private static Sid Chip() => new(SidModel.Mos6581, 1_000_000);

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
