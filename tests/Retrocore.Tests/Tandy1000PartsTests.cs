// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Tandy1000;

namespace Retrocore.Tests;

/// <summary>
///  The Tandy 1000's keyboard, sound switching and joysticks.
/// </summary>
[TestClass]
public class Tandy1000PartsTests
{
    private const int Second = 14_318_182;

    /// <summary>
    ///  A key's code interrupts and waits, and the next comes only after port 61h bit 7 clears it.
    /// </summary>
    [TestMethod]
    public void KeyboardWaitsForTheClear()
    {
        Tandy1000Keyboard keyboard = new();
        keyboard.SetKey(Tandy1000Key.A, down: true);
        keyboard.SetKey(Tandy1000Key.A, down: false);
        keyboard.Interrupt.Should().BeFalse();
        Run(keyboard, 20);
        keyboard.Interrupt.Should().BeTrue();
        keyboard.Data.Should().Be(0x1E);
        keyboard.Pending.Should().Be(1);

        keyboard.Clear = true;
        keyboard.Interrupt.Should().BeFalse();
        keyboard.Data.Should().Be(0);
        Run(keyboard, 20);
        keyboard.Interrupt.Should().BeFalse();
        keyboard.Clear = false;
        Run(keyboard, 20);
        keyboard.Data.Should().Be(0x9E);
    }

    /// <summary>
    ///  CAPS and NUM LOCK make on one press and break on the next, and send nothing when let go.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="code">Its make code.</param>
    [TestMethod]
    [DataRow(Tandy1000Key.CapsLock, 0x3A)]
    [DataRow(Tandy1000Key.NumLock, 0x45)]
    public void LockKeysAlternate(Tandy1000Key key, int code)
    {
        Tandy1000Keyboard keyboard = new();
        Press(keyboard, key).Should().Equal((byte)code);
        Press(keyboard, key).Should().Equal((byte)(code | 0x80));
        Press(keyboard, key).Should().Equal((byte)code);
    }

    /// <summary>
    ///  A key held for a second repeats 9 to 15 times a second, but SHIFT and ENTER don't.
    /// </summary>
    [TestMethod]
    public void HeldKeysRepeat()
    {
        Tandy1000Keyboard keyboard = new();
        keyboard.SetKey(Tandy1000Key.X, down: true);
        Take(keyboard, 990).Should().Equal(0x2D);
        List<byte> repeats = Take(keyboard, 1000);
        repeats.Count.Should().BeInRange(9, 15);
        repeats.Should().OnlyContain(code => code == 0x2D);
        keyboard.SetKey(Tandy1000Key.X, down: false);
        Take(keyboard, 2000).Should().Equal(0xAD);

        keyboard.SetKey(Tandy1000Key.LeftShift, down: true);
        Take(keyboard, 2000).Should().Equal(0x2A);
        keyboard.SetKey(Tandy1000Key.Enter, down: true);
        Take(keyboard, 2000).Should().Equal(0x1C);
        keyboard.ReleaseAll();
        Take(keyboard, 2000).Should().Equal(0x9C, 0xAA);
    }

    /// <summary>
    ///  The switch gives the jack the timer, nothing, the bus or the sound chip; the speaker has the chip but for the
    ///  bus's place in the switch, or none when turned off.
    /// </summary>
    /// <param name="control">Port 61h.</param>
    /// <param name="speaker">Whether the speaker has a sound.</param>
    /// <param name="jack">Whether the audio jack has one.</param>
    [TestMethod]
    [DataRow(0x00, true, true)]
    [DataRow(0x20, true, false)]
    [DataRow(0x40, false, false)]
    [DataRow(0x60, true, true)]
    [DataRow(0x10, false, true)]
    [DataRow(0x70, false, true)]
    public void SoundSwitchChoosesTheSource(int control, bool speaker, bool jack)
    {
        Tandy1000Sound sound = new(speakerSwitch: true) { Timer = true, Control = (byte)control };
        (sound.Speaker > 0).Should().Be(speaker);
        (sound.Jack > 0).Should().Be(jack);
        sound.Level.Should().Be((control & 0x10) != 0 ? sound.Jack : sound.Speaker);

        Tandy1000Sound first = new(speakerSwitch: false) { Timer = true, Control = (byte)control };
        first.Speaker.Should().BeGreaterThan(0);
        first.Level.Should().Be(first.Speaker);
    }

    /// <summary>
    ///  The generator's tones reach the speaker from source 0, and the jack only from source 3.
    /// </summary>
    [TestMethod]
    public void JackGetsTheChipFromSource3()
    {
        Tandy1000Sound sound = new(speakerSwitch: true);
        sound.Write(0x8F);
        sound.Write(0x3F);
        sound.Write(0x90);
        while (sound.Chip.Output == 0) { sound.Advance(64); }
        sound.Speaker.Should().Be(0.25f);
        sound.Jack.Should().Be(0);
        sound.Control = 0x60;
        sound.Jack.Should().Be(0.25f);
    }

    /// <summary>
    ///  A tone's pitch is the 3.58 MHz clock over 32 times its period, whatever steps the clock runs in.
    /// </summary>
    /// <param name="step">The dots of each step.</param>
    [TestMethod]
    [DataRow(3)]
    [DataRow(14)]
    [DataRow(1000)]
    public void ToneHasItsPitch(int step)
    {
        CollectingAudioSink samples = new();
        Tandy1000Sound sound = new(speakerSwitch: true) { Sink = samples };
        sound.Write(0x8E);     // Period 254: 440.4 Hz.
        sound.Write(0x0F);
        sound.Write(0x90);
        for (int dots = 0; dots < Second; dots += step) { sound.Advance(step); }
        sound.Flush();

        int rises = 0;
        bool high = false;
        ReadOnlySpan<float> pcm = samples.Samples;
        (pcm.Length / 2).Should().BeInRange(47_990, 48_010);
        for (int index = 0; index < pcm.Length; index += 2)
        {
            bool now = pcm[index] > (high ? -0.02f : 0.02f);
            if (now && !high) { rises++; }
            high = now;
        }

        rises.Should().BeInRange(439, 442);
    }

    /// <summary>
    ///  The sink receives a full block on the CPU clock that produces its last sample.
    /// </summary>
    /// <param name="dots">Dots in a CPU clock.</param>
    [TestMethod]
    [DataRow(2)]
    [DataRow(3)]
    public void FullSoundBlockIsDeliveredOnTime(int dots)
    {
        Tandy1000Sound sound = new(speakerSwitch: true);
        CollectingAudioSink sink = new();
        sound.Sink = sink;
        const long BlockPhase = 256 * 157_500_000L;
        int clocks = (int)((BlockPhase + (dots * 528_000) - 1) / (dots * 528_000));
        for (int clock = 1; clock < clocks; clock++) { sound.Advance(dots); }
        sink.Samples.Length.Should().Be(0);
        sound.Advance(dots);
        sink.Samples.Length.Should().Be(512);
    }

    /// <summary>
    ///  An axis reads 1 for its position's share of the 1.12 ms ramp, and an empty connector's just past it.
    /// </summary>
    [TestMethod]
    public void JoysticksAreTimed()
    {
        Tandy1000Joysticks joysticks = new();
        joysticks.Set(0, 0.25f, 1, button1: true, button2: false);
        joysticks.Read().Should().Be(0xE0);
        joysticks.Write();
        joysticks.Read().Should().Be(0xEF);
        joysticks.Advance(Second / 1000 * 27 / 100);
        joysticks.Read().Should().Be(0xEF);
        joysticks.Advance(Second / 1000 * 2 / 100);
        joysticks.Read().Should().Be(0xEE);
        joysticks.Advance(Second / 1000 * 80 / 100);
        joysticks.Read().Should().Be(0xEE);
        joysticks.Advance(Second / 1000 * 4 / 100);
        joysticks.Read().Should().Be(0xE0);

        joysticks.Set(1, 0, 0, button1: false, button2: true);
        joysticks.Read().Should().Be(0x60);
        joysticks.Unplug(0);
        joysticks.Read().Should().Be(0x70);
        joysticks.Write();
        joysticks.Advance(16_036);
        joysticks.Read().Should().Be(0x73);
        joysticks.Advance(200);
        joysticks.Read().Should().Be(0x70);
    }

    private static void Run(Tandy1000Keyboard keyboard, int milliseconds)
    {
        for (int dots = 0; dots < milliseconds * (Second / 1000); dots += 12) { keyboard.Advance(12); }
    }

    private static List<byte> Press(Tandy1000Keyboard keyboard, Tandy1000Key key)
    {
        keyboard.SetKey(key, down: true);
        keyboard.SetKey(key, down: false);
        return Take(keyboard, 50);
    }

    // Takes codes as a program does, clearing each.
    private static List<byte> Take(Tandy1000Keyboard keyboard, int milliseconds)
    {
        List<byte> codes = [];
        for (int time = 0; time < milliseconds; time++)
        {
            Run(keyboard, 1);
            if (!keyboard.Interrupt) { continue; }
            codes.Add(keyboard.Data);
            keyboard.Clear = true;
            keyboard.Clear = false;
        }

        return codes;
    }
}
