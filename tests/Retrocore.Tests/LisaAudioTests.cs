// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Lisa;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa's speaker: the keyboard VIA's CB2 tone at the volume on its PB1-PB3.
/// </summary>
[TestClass]
public class LisaAudioTests
{
    /// <summary>
    ///  Set up as the boot ROM's <c>SoundTone</c> sets the VIA (PB1-PB3 outputs with the volume, the shift register
    ///  shifting out at timer 2's rate, timer 2's low byte <c>$A0</c>, the pattern <c>$0F</c>), the speaker plays a
    ///  square wave of eight bits, each two timeouts of <c>$A0 + 2</c> VIA cycles, about 197 Hz, its level in proportion
    ///  to the volume, and nothing at volume 0.
    /// </summary>
    [TestMethod]
    public void ToneFollowsTimer2AndVolume()
    {
        (double hertz, float loudest) = Play(volume: 7);
        double expected = LisaMachine.ClocksPerSecond / (double)LisaBus.ClocksPerViaCycle / (16 * (0xA0 + 2));
        hertz.Should().BeApproximately(expected, expected * 0.03);

        (_, float quieter) = Play(volume: 3);
        (quieter / loudest).Should().BeApproximately(3f / 7, 0.03f);

        (_, float silent) = Play(volume: 0);
        silent.Should().BeLessThan(0.001f);
    }

    // Plays a quarter second of the tone and gives its frequency, from the left channel's rising zero crossings, and
    // its peak level.
    private static (double Hertz, float Peak) Play(int volume)
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        CollectingAudioSink sink = new();
        bus.Audio.Sink = sink;

        // DDRB, ORB, ACR, T2 low and the shift register.
        bus.KeyboardVia.Write(2, 0x0E);
        bus.KeyboardVia.Write(0, (byte)(volume << 1));
        bus.KeyboardVia.Write(11, 0x10);
        bus.KeyboardVia.Write(8, 0xA0);
        bus.KeyboardVia.Write(10, 0x0F);

        const double Seconds = 0.25;
        bus.RunTo((ulong)(LisaMachine.ClocksPerSecond * Seconds));
        bus.Audio.Flush();

        // Past the first 50 ms, while the high-pass filter settles.
        ReadOnlySpan<float> samples = sink.Samples;
        int start = 2 * bus.Audio.SampleRate / 20;
        int rising = 0;
        float peak = 0;
        for (int i = start; i + 2 < samples.Length; i += 2)
        {
            if (samples[i] < 0 && samples[i + 2] >= 0) { rising++; }
            peak = Math.Max(peak, Math.Abs(samples[i]));
        }

        double seconds = (samples.Length - start) / 2.0 / bus.Audio.SampleRate;
        return (rising / seconds, peak);
    }
}
