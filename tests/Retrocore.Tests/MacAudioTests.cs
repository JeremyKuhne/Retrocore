// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh's sound: the pulse widths of the sound buffer's bytes, through the board's filters, at the VIA's
///  volume.
/// </summary>
[TestClass]
public class MacAudioTests
{
    private const int LinesPerSecond = (int)(MacintoshMachine.ClocksPerSecond / MacVideo.ClocksPerLine);

    /// <summary>
    ///  The output is high from when the counters, loaded with the byte, reach 255 until the line's end, and never
    ///  while PB7 holds them clear.
    /// </summary>
    [TestMethod]
    public void PulseEndsTheLine()
    {
        MacAudio.HighFraction(255, enabled: true).Should().Be(1);
        MacAudio.HighFraction(254, enabled: true).Should().Be(351.0 / 352);
        MacAudio.HighFraction(0, enabled: true).Should().Be(97.0 / 352);
        MacAudio.HighFraction(255, enabled: false).Should().Be(0);
    }

    /// <summary>
    ///  A sine wave in the sound buffer plays at its frequency and at the level the filters' parts give, and the volume
    ///  in proportion to the conductance PA0-PA2 switch in.
    /// </summary>
    /// <param name="cycles">The wave's cycles in the 370 lines of the buffer.</param>
    /// <param name="volume">The volume on PA0-PA2.</param>
    /// <param name="conductance">That volume's conductance, in millisiemens.</param>
    [TestMethod]
    [DataRow(10, 7, (1 / 470.0) + (1 / 470.0) + (1 / 150.0) + (1 / 68.0))]
    [DataRow(100, 7, (1 / 470.0) + (1 / 470.0) + (1 / 150.0) + (1 / 68.0))]
    [DataRow(10, 4, (1 / 470.0) + (1 / 68.0))]
    [DataRow(10, 2, (1 / 470.0) + (1 / 150.0))]
    [DataRow(10, 1, (1 / 470.0) + (1 / 470.0))]
    [DataRow(10, 0, 1 / 470.0)]
    public void SineFollowsTheFilters(int cycles, int volume, double conductance)
    {
        (double hertz, double peak) = Play(cycles, volume, soundOff: false);
        double expected = cycles * (double)LinesPerSecond / MacVideo.LinesPerFrame;
        hertz.Should().BeApproximately(expected, expected * 0.02);

        // The analog filters' gain, that of a value held for a line, the sine's 100 of the line's 352 clocks, and the
        // half of the output's span each way.
        double radians = 2 * Math.PI * expected;
        double held = Math.PI * cycles / MacVideo.LinesPerFrame;
        double first = Magnitude(1 - (radians * radians * 47e3 * 47e3 * 1e-9 * 470e-12), radians * 2 * 47e3 * 470e-12);
        double second = Magnitude(1, radians * 200e3 * 220e-12);
        double loudest = (1 / 470.0) + (1 / 470.0) + (1 / 150.0) + (1 / 68.0);
        double level = 100.0 / MacVideo.ClocksPerLine * Math.Sin(held) / held / (first * second);
        level *= conductance / loudest;
        peak.Should().BeApproximately(level, level * 0.05);
    }

    /// <summary>
    ///  PB7 high silences the sound.
    /// </summary>
    [TestMethod]
    public void SoundOffIsSilent() => Play(cycles: 10, volume: 7, soundOff: true).Peak.Should().BeLessThan(0.001);

    private static double Magnitude(double real, double imaginary) =>
        Math.Sqrt((real * real) + (imaginary * imaginary));

    // Plays a third of a second of a sine wave in the sound buffer, and gives its frequency and peak past the first
    // 100 ms, while the high-pass filter settles.
    private static (double Hertz, double Peak) Play(int cycles, int volume, bool soundOff)
    {
        ClassicMacBus bus = new(new byte[MacModel.Mac128K.RomSize], MacModel.Mac128K.RamSize);
        CollectingAudioSink sink = new();
        bus.Audio.Sink = sink;
        M68000BusAccess high = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Upper);
        bus.Write(0xEF_E5FE, high, 0x8080);
        bus.Write(0xEF_E1FE, high, soundOff ? (ushort)0x8080 : (ushort)0);

        // PA3 high for the main sound buffer.
        bus.Write(0xEF_E7FE, high, 0x0F0F);
        bus.Write(0xEF_FFFE, high, (ushort)((volume | 8) * 0x0101));
        for (int line = 0; line < MacVideo.LinesPerFrame; line++)
        {
            double angle = 2 * Math.PI * cycles * line / MacVideo.LinesPerFrame;
            bus.Ram[bus.Video.SoundAddress + (2 * line)] = (byte)Math.Round(128 + (100 * Math.Sin(angle)));
        }

        for (ulong clock = 0; clock < MacintoshMachine.ClocksPerSecond / 3; clock += 10) { bus.RunTo(clock); }
        bus.Audio.Flush();
        ReadOnlySpan<float> samples = sink.Samples;
        int start = 2 * bus.Audio.SampleRate / 10;
        int rising = 0;
        double peak = 0;
        for (int i = start; i + 2 < samples.Length; i += 2)
        {
            if (samples[i] < 0 && samples[i + 2] >= 0) { rising++; }
            peak = Math.Max(peak, Math.Abs(samples[i]));
        }

        return (rising / ((samples.Length - start) / 2.0 / bus.Audio.SampleRate), peak);
    }
}
