// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  The CX5M's own ROMs on the model: MSX BASIC, and the FM unit's synthesizer played from the music keyboard and MIDI.
/// </summary>
[TestClass]
public class Cx5mRomTests
{
    /// <summary>
    ///  BASIC starts with 28,815 bytes free, as a machine with 32K of RAM has.
    /// </summary>
    [TestMethod]
    public void BasicStarts()
    {
        MsxMachine machine = Start();
        Type(machine, "print fre(0)\r");
        Screen(machine).Should().Contain("print fre(0)\n28815\nOk");
    }

    /// <summary>
    ///  A disk interface in slot 2 starts Disk BASIC beside the FM unit.
    /// </summary>
    [TestMethod]
    public void DiskBasicStarts()
    {
        (MsxRoms roms, MsxFmUnit unit) = MsxMameTraces.LoadCx5mOrSkip();
        MsxMachine machine = MsxMachine.CreateCx5m(roms, unit, diskInterface: MsxMameTraces.LoadDiskInterfaceOrSkip());
        machine.Run(12UL * MsxTiming.ClockHertz);
        Type(machine, "\r", seconds: 3);
        Screen(machine).Should().Contain("Disk BASIC").And.Contain("Ok");
    }

    /// <summary>
    ///  <c>CALL MUSIC</c> plays the music keyboard's keys, from the C two octaves below the middle one, and what comes from
    ///  MIDI, in tune.
    /// </summary>
    [TestMethod]
    public void MusicPlays()
    {
        MsxMachine machine = Start();
        MsxFmUnit unit = machine.Bus.FmUnit ?? throw new AssertFailedException("There is no unit.");
        Type(machine, "call music\r", seconds: 4);
        IsSilent(Listen(machine)).Should().BeTrue();
        foreach (int key in new[] { 0, 1, 9, 21, 24, 33, 48 })
        {
            unit.Keyboard.SetKey(key, down: true);
            ShouldPlay(Listen(machine), 65.406 * Math.Pow(2, key / 12.0));
            unit.Keyboard.SetKey(key, down: false);
            machine.Run(MsxTiming.ClockHertz / 2);
        }

        IsSilent(Listen(machine)).Should().BeTrue();
        unit.MidiSender.Send([0x90, 69, 100]);
        ShouldPlay(Listen(machine), 440);
        unit.MidiSender.Send([0x80, 69, 0]);
        machine.Run(MsxTiming.ClockHertz);
        IsSilent(Listen(machine)).Should().BeTrue();
    }

    private static MsxMachine Start()
    {
        (MsxRoms roms, MsxFmUnit unit) = MsxMameTraces.LoadCx5mOrSkip();
        MsxMachine machine = MsxMachine.CreateCx5m(roms, unit);
        machine.Run(6UL * MsxTiming.ClockHertz);
        Screen(machine).Should().Contain("MSX BASIC version 1.0").And.Contain("28815 Bytes free\nOk");
        return machine;
    }

    // Runs for four tenths of a second and returns the last three's sound.
    private static float[] Listen(MsxMachine machine)
    {
        IAudioSource source = machine;
        machine.Run(MsxTiming.ClockHertz / 10);
        CollectingAudioSink sink = new();
        source.Attach(sink);
        machine.Run(3 * MsxTiming.ClockHertz / 10);
        source.Flush();
        source.Attach(sink: null);
        float[] left = new float[sink.Samples.Length / 2];
        for (int i = 0; i < left.Length; i++) { left[i] = sink.Samples[2 * i]; }
        return left;
    }

    private static bool IsSilent(float[] samples) => samples.Max() - samples.Min() < 0.001f;

    // A note is much stronger than its neighbors.
    private static void ShouldPlay(float[] samples, double hertz)
    {
        double strength = Strength(samples, hertz);
        strength.Should().BeGreaterThan(0.005);
        strength.Should().BeGreaterThan(2 * Strength(samples, hertz * 1.0595), $"{hertz:F1} Hz");
        strength.Should().BeGreaterThan(2 * Strength(samples, hertz / 1.0595), $"{hertz:F1} Hz");
    }

    private static double Strength(float[] samples, double hertz)
    {
        double sine = 0;
        double cosine = 0;
        for (int i = 0; i < samples.Length; i++)
        {
            double angle = 2 * Math.PI * hertz * i / 48000;
            sine += samples[i] * Math.Sin(angle);
            cosine += samples[i] * Math.Cos(angle);
        }

        return 2 * Math.Sqrt((sine * sine) + (cosine * cosine)) / samples.Length;
    }

    // Types on the keyboard, then runs on.
    private static void Type(MsxMachine machine, string text, double seconds = 1)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.Run(10_000); }
        machine.Run((ulong)(seconds * MsxTiming.ClockHertz));
    }

    // The text screen's lines, whose names are at $0000.
    private static string Screen(MsxMachine machine)
    {
        string[] lines = new string[24];
        for (int row = 0; row < lines.Length; row++)
        {
            lines[row] = Encoding.Latin1.GetString(MsxMameTraces.VideoMemory(machine.Bus).Slice(row * 40, 40)).Trim();
        }

        return string.Join('\n', lines);
    }
}
