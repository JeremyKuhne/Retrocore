// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Roland;

namespace Retrocore.Tests;

/// <summary>
///  The LA32's partials and the reverbs, by the facts that <see cref="La32"/> and <see cref="RolandReverb"/> give, and
///  a module with a small firmware of its own. Roland's ROMs aren't needed.
/// </summary>
[TestClass]
public class RolandModuleTests
{
    private const int Second = La32.SampleRate;
    private const byte Left = 7;
    private const byte Square = Left;

    /// <summary>
    ///  4,096 steps of the pitch are an octave, and A000h is 500 Hz.
    /// </summary>
    /// <param name="pitch">The pitch.</param>
    /// <param name="frequency">The frequency in hertz.</param>
    [TestMethod]
    [DataRow(0xA000, 500)]
    [DataRow(0xB000, 1000)]
    [DataRow(0xA800, 707)]
    public void PitchSetsTheFrequency(int pitch, int frequency)
    {
        La32 chip = CreateChip();
        Play(chip, 0, Square, pitch);
        float[] samples = Record(chip, Second);
        samples.Zip(samples.Skip(1)).Count(pair => pair.First < 0 && pair.Second >= 0).Should().BeInRange(frequency - 1, frequency + 1);
    }

    /// <summary>
    ///  Sixteen steps of the amplitude are 6 dB. So are eight of the filter below the note's own pitch.
    /// </summary>
    [TestMethod]
    public void LevelsAreLogarithmic()
    {
        float full = Peak(amplitude: 200, filter: 0x80);
        (Peak(amplitude: 184, filter: 0x80) / full).Should().BeApproximately(0.5f, 0.01f);
        (Peak(amplitude: 200, filter: 0x70) / full).Should().BeApproximately(0.25f, 0.01f);

        static float Peak(byte amplitude, byte filter)
        {
            La32 chip = CreateChip();
            Play(chip, 0, Square, 0xA000, amplitude, filter);
            return Record(chip, 1000).Max();
        }
    }

    /// <summary>
    ///  The place goes from right to left, and a partial that the reverb doesn't hear has an output of its own.
    /// </summary>
    [TestMethod]
    public void ControlPlacesTheSound()
    {
        La32 chip = CreateChip();
        Play(chip, 0, 0, 0xA000);
        chip.Sample();
        chip.ReverbLeft.Should().Be(0);
        chip.ReverbRight.Should().NotBe(0);
        Play(chip, 0, 0x08 | Left, 0xA000);
        chip.Sample();
        chip.ReverbRight.Should().Be(0);
        chip.DryRight.Should().Be(0);
        chip.DryLeft.Should().NotBe(0);
    }

    /// <summary>
    ///  Partials 4 to 7 come out upside down, so one there takes its like in 0 to 3 away.
    /// </summary>
    [TestMethod]
    public void EveryOtherFourAreInverted()
    {
        La32 chip = CreateChip();
        Play(chip, 1, Square, 0xA000);
        Play(chip, 4, Square, 0xA000);
        Record(chip, 1000).Should().OnlyContain(level => level == 0);
    }

    /// <summary>
    ///  A ramp of speed 40h takes 128 samples for each step, and then asks for the processor.
    /// </summary>
    [TestMethod]
    public void RampAsksAtItsEnd()
    {
        La32 chip = CreateChip();
        Write(chip, 0x80 + (2 * 5), 0x40, 64);
        Record(chip, (64 * 128) - 1);
        chip.InterruptRequested.Should().BeFalse();
        chip.Sample();
        chip.InterruptRequested.Should().BeTrue();
        chip.ReadCause().Should().Be(0xA5);
        chip.InterruptRequested.Should().BeFalse();

        // A speed of 0 is there at once, and doesn't ask.
        Write(chip, 0x80 + (2 * 5), 0, 10);
        Record(chip, 10);
        chip.InterruptRequested.Should().BeFalse();
    }

    /// <summary>
    ///  A sample from the ROM plays at its own speed at the pitch 5000h, and asks for the processor when it has ended,
    ///  unless it repeats.
    /// </summary>
    [TestMethod]
    public void SamplePlaysAndEnds()
    {
        La32 chip = CreateChip();
        Play(chip, 2, 0x80 | Left, 0x5000, filter: 0xFF, shape: 0);
        float[] samples = Record(chip, 2048);

        // The ROM's first half is loud, and a quarter as loud further on.
        (samples[1500] / samples[500]).Should().BeApproximately(0.25f, 0.001f);
        chip.InterruptRequested.Should().BeFalse();
        chip.Sample();
        chip.ReadCause().Should().Be(3);
        Record(chip, 100).Should().OnlyContain(level => level == 0);

        chip = CreateChip();
        Play(chip, 2, 0x80 | Left, 0x5000, filter: 0xFF, shape: 0x80);
        samples = Record(chip, 5000);
        samples[2048 + 500].Should().Be(samples[500]);
        chip.InterruptRequested.Should().BeFalse();
    }

    /// <summary>
    ///  The even partial of a ring is silent, and the odd one plays their product: here of two
    ///  square waves an octave apart.
    /// </summary>
    [TestMethod]
    public void RingMultiplies()
    {
        La32 chip = CreateChip();
        Play(chip, 0, 0x20 | Square, 0xA000, amplitude: 255);
        Record(chip, 1000).Should().OnlyContain(level => level == 0);
        Play(chip, 1, 0x20 | Square, 0xB000, amplitude: 255);
        float[] samples = Record(chip, Second);
        samples.Should().Contain(level => level > 0.01f);

        // The product has the waves' difference and sum, 500 and 1,500 Hz, and so rises three times in each 500th.
        samples.Zip(samples.Skip(1)).Count(pair => pair.First < 0 && pair.Second >= 0).Should().BeInRange(1490, 1510);
    }

    /// <summary>
    ///  The delay repeats a click at the chosen time, each time fainter, and the rooms die away.
    /// </summary>
    /// <param name="model">The module.</param>
    [TestMethod]
    [DataRow(RolandModel.Mt32)]
    [DataRow(RolandModel.Cm32L)]
    public void ReverbRepeatsAndDiesAway(RolandModel model)
    {
        RolandReverb reverb = new(model);
        reverb.Select(mode: 3, time: 2, level: 7);
        List<float> heard = Click(4000);
        int first = heard.FindIndex(level => level != 0);
        first.Should().BeInRange(960, 965);
        Math.Abs(heard[first]).Should().BeApproximately(model == RolandModel.Cm32L ? 0.1514f : 0.0605f, 0.001f);
        (heard[first + 1921] / heard[first]).Should().BeApproximately(-0.40625f, 0.001f);

        for (int mode = 0; mode < 3; mode++)
        {
            reverb.Select(mode, time: 7, level: 7);
            heard = Click(10 * Second);
            float start = Loudest(heard[..Second]);
            start.Should().BeGreaterThan(0.01f);
            Loudest(heard[^Second..]).Should().BeLessThan(start / 50);
        }

        reverb.Select(mode: 0, time: 7, level: 7);
        Click(5000);
        reverb.Clear();
        reverb.Sample(0);
        reverb.Left.Should().Be(0);

        List<float> Click(int samples)
        {
            List<float> levels = [];
            for (int index = 0; index < samples; index++)
            {
                reverb.Sample(index == 0 ? 1 : 0);
                levels.Add(reverb.Left);
            }

            return levels;
        }

        static float Loudest(IEnumerable<float> levels) => levels.Max(Math.Abs);
    }

    /// <summary>
    ///  The firmware gets MIDI's bytes at their speed, and its characters are shown where its command says.
    /// </summary>
    [TestMethod]
    public void FirmwareReceivesAndShows()
    {
        RolandModule module = new(RolandModel.Mt32, EchoFirmware(), new byte[RolandModule.SoundLength(RolandModel.Mt32)]);
        for (int index = 0; index < 100; index++) { module.Sample(); }
        foreach (byte character in "Hi"u8) { module.Receive(character); }
        module.Display.Trim().Should().BeEmpty();

        // A byte takes 10.24 samples' time.
        for (int index = 0; index < 11; index++) { module.Sample(); }
        module.Display.Trim().Should().Be("H");
        for (int index = 0; index < 7; index++) { module.Sample(); }
        module.Display.Trim().Should().Be("H");
        for (int index = 0; index < 5; index++) { module.Sample(); }
        module.Display.Should().StartWith("i");

        Action mismatch = () => _ = new RolandModule(RolandModel.Cm32L, EchoFirmware(), new byte[RolandModule.SoundLength(RolandModel.Mt32)]);
        mismatch.Should().Throw<ArgumentException>().WithMessage("*1024 KB*");
    }

    /// <summary>
    ///  Makes a firmware that shows each byte of MIDI at the display's first place.
    /// </summary>
    /// <returns>The ROM.</returns>
    internal static byte[] EchoFirmware()
    {
        // BAUD_RATE 8005h; SP_CON 9; wait: JBC SP_STAT.6,wait (read into 40h first); LDB 42,SBUF; STB 42,0300; LDB 44,80;
        // STB 44,0380; SJMP wait
        byte[] rom = new byte[RolandModule.FirmwareLength];
        Convert.FromHexString("B1050EB1800EB10911B011403640FAB00742C701000342B18044C701800344" + "27E8").CopyTo(rom, 0x2080);
        return rom;
    }

    // The ROM's first 1,024 samples are at a steady level, and the next a quarter of it: 4,096 steps down.
    private static La32 CreateChip()
    {
        byte[] rom = new byte[0x2000];
        for (int index = 0; index < rom.Length; index += 2)
        {
            // All the bits of the logarithm, whose weight 1000h is the word's bit 13.
            int word = index < 2048 ? 0x7FFF : 0x7FFF & ~0x2000;
            (rom[index], rom[index + 1]) = ((byte)(word >> 8), (byte)word);
        }

        return new(rom);
    }

    private static void Play(
        La32 chip,
        int partial,
        byte control,
        int pitch,
        byte amplitude = 200,
        byte filter = 0x80,
        byte shape = 0)
    {
        bool isSample = (control & 0x80) != 0;
        int place = partial * 2;
        Write(chip, 0x100 + place, control, shape);
        Write(chip, 0x40 + place, 0x80, isSample ? (byte)0 : filter);
        Write(chip, place, 0, isSample ? filter : (byte)0);
        Write(chip, 0x80 + place, 0, amplitude);
        Write(chip, 0xC0 + place, (byte)pitch, (byte)(pitch >> 8));
    }

    private static void Write(La32 chip, int register, byte first, byte second)
    {
        chip.Write(register, first);
        chip.Write(register + 1, second);
    }

    private static float[] Record(La32 chip, int samples)
    {
        float[] levels = new float[samples];
        for (int index = 0; index < samples; index++)
        {
            chip.Sample();
            levels[index] = chip.ReverbLeft;
        }

        return levels;
    }
}
