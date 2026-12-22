// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The YM2149 as Yamaha's catalog LSI-2121492 (September 1992) describes it, where it differs from the AY-3-8910.
/// </summary>
[TestClass]
public class Ym2149Tests
{
    /// <summary>
    ///  The envelope takes 32 steps where the AY-3-8910's takes 16, in the same 256 clocks for each unit of its period.
    /// </summary>
    [TestMethod]
    public void TheEnvelopeHas32Steps()
    {
        Ay38910 chip = Enveloped(shape: 0x0C, period: 3);
        for (int ramp = 0; ramp < 2; ramp++)
        {
            for (int step = 0; step < 32; step++)
            {
                chip.EnvelopeLevel.Should().Be(step);
                for (int clock = 0; clock < 23; clock++) { chip.Tick(); }
                chip.EnvelopeLevel.Should().Be(step);
                chip.Tick();
            }
        }
    }

    /// <summary>
    ///  Table 4's shapes, as the first and last steps of three ramps.
    /// </summary>
    /// <param name="shape">The shape register.</param>
    /// <param name="steps">The steps expected.</param>
    [TestMethod]
    [DataRow(0x0, new int[] { 31, 0, 0, 0, 0, 0 })]
    [DataRow(0x4, new int[] { 0, 31, 0, 0, 0, 0 })]
    [DataRow(0x8, new int[] { 31, 0, 31, 0, 31, 0 })]
    [DataRow(0x9, new int[] { 31, 0, 0, 0, 0, 0 })]
    [DataRow(0xA, new int[] { 31, 0, 0, 31, 31, 0 })]
    [DataRow(0xB, new int[] { 31, 0, 31, 31, 31, 31 })]
    [DataRow(0xC, new int[] { 0, 31, 0, 31, 0, 31 })]
    [DataRow(0xD, new int[] { 0, 31, 31, 31, 31, 31 })]
    [DataRow(0xE, new int[] { 0, 31, 31, 0, 0, 31 })]
    [DataRow(0xF, new int[] { 0, 31, 0, 0, 0, 0 })]
    public void EveryShapeHas32Levels(int shape, int[] steps)
    {
        Ay38910 chip = Enveloped((byte)shape, period: 1);
        List<int> found = [];
        for (int ramp = 0; ramp < 3; ramp++)
        {
            found.Add(chip.EnvelopeLevel);
            chip.Advance(31 * 8);
            found.Add(chip.EnvelopeLevel);
            chip.Advance(8);
        }

        found.Should().Equal(steps);
    }

    /// <summary>
    ///  Figure 1's levels, each 1.5 dB from the next: the envelope's top steps, and the fixed levels at its odd steps.
    /// </summary>
    [TestMethod]
    public void TheLevelsAreFigure1s()
    {
        float[] figure = [1, 0.841f, 0.707f, 0.595f, 0.5f, 0.42f, 0.354f, 0.297f, 0.25f, 0.21f, 0.177f, 0.149f, 0.125f];
        Ay38910 envelope = Enveloped(shape: 0x08, period: 1);
        for (int step = 0; step < figure.Length; step++)
        {
            Level(envelope).Should().BeApproximately(figure[step], 0.002f, $"step {31 - step}");
            envelope.Advance(8);
        }

        Ay38910 chip = Silent();
        for (int level = 15; level >= 9; level--)
        {
            Write(chip, 8, (byte)level);
            Level(chip).Should().BeApproximately(figure[2 * (15 - level)], 0.002f, $"level {level}");
        }

        Write(chip, 8, 0);
        chip.Output.Should().Be(0);
    }

    /// <summary>
    ///  Many clocks at once leave the chip as one at a time do, in every shape.
    /// </summary>
    [TestMethod]
    public void ManyClocksAtOnceMatchOneByOne()
    {
        Random random = new(2149);
        Ay38910 fast = Silent();
        Ay38910 slow = Silent();
        for (int step = 0; step < 2000; step++)
        {
            int register = random.Next(11, 14);
            byte value = register == 12 ? (byte)0 : (byte)random.Next(16);
            Write(fast, register, value);
            Write(slow, register, value);
            Write(fast, 8, 16);
            Write(slow, 8, 16);
            int clocks = random.Next(10) == 0 ? random.Next(20_000) : random.Next(300);
            fast.Advance(clocks);
            for (int clock = 0; clock < clocks; clock++) { slow.Tick(); }
            fast.EnvelopeLevel.Should().Be(slow.EnvelopeLevel, $"step {step}");
            fast.Output.Should().Be(slow.Output);
        }
    }

    // Channel A alone, with neither tone nor noise, so that its level is the output.
    private static Ay38910 Silent()
    {
        Ay38910 chip = new(Ay38910Model.Ym2149);
        Write(chip, 7, 0x3F);
        return chip;
    }

    private static Ay38910 Enveloped(byte shape, byte period)
    {
        Ay38910 chip = Silent();
        Write(chip, 8, 16);
        Write(chip, 11, period);
        Write(chip, 13, shape);
        return chip;
    }

    private static float Level(Ay38910 chip) => chip.Output * 3;

    private static void Write(Ay38910 chip, int register, byte value)
    {
        chip.LatchAddress((byte)register);
        chip.Write(value);
    }
}
