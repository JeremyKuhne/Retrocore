// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The AY-3-8910 advanced many clocks at once against <see cref="ReferenceAy38910"/>, the AY ticked every clock, and
///  the Mockingboard that runs its AYs only when their output is read or their bus changes, or with the clock while
///  their output is read every cycle, against <see cref="ReferenceMockingboard"/>, which ticks them every cycle.
/// </summary>
[TestClass]
public class Ay38910LazyTests
{
    private static readonly string[] s_state =
    [
        "_registers", "_toneCounters", "_tones", "_divider", "_noiseCounter", "_noise", "_envelopeCounter",
        "_envelopeStep", "_envelopeRising", "_envelopeHolding", "_address"
    ];

    /// <summary>
    ///  The ST samples the new level on a generator tick, and a register write can change the level between ticks.
    /// </summary>
    /// <param name="sampleRate">The rate at which to integrate the chip's output.</param>
    [TestMethod]
    [DataRow(48_000)]
    [DataRow(1_000_003)]
    public void StAudioMatchesTickingEveryClock(int sampleRate)
    {
        Ay38910 reference = new(Ay38910Model.Ym2149);
        Ay38910 chip = new(Ay38910Model.Ym2149);
        HashingAudioSink expected = new();
        HashingAudioSink actual = new();
        PcmIntegrator pcm = new(sampleRate, (int)StMachine.ClocksPerSecond / StAudio.ClocksPerTick, 1)
        {
            Sink = expected
        };

        StAudio audio = new(chip, sampleRate: sampleRate) { Sink = actual };

        Write(0, 1);
        Write(2, 2);
        Write(4, 3);
        Write(6, 1);
        Write(7, 0x30);
        Write(8, 15);
        Write(9, 0x10);
        Write(10, 4);
        Write(11, 1);
        Random random = new(2149);
        for (int run = 0; run < 400; run++)
        {
            if (run % 10 == 0) { Write(13, (byte)(run / 10 % 16)); }
            if (run % 7 == 0) { Write(10, (byte)(run % 16)); }
            int clocks = random.Next(150);
            audio.Advance(clocks);
            for (int tick = 0; tick < clocks; tick++)
            {
                reference.Tick();
                pcm.Tick(reference.Output);
            }
        }

        audio.Flush();
        pcm.Flush();
        Assert.AreEqual(expected.Hash, actual.Hash);

        void Write(byte register, byte value)
        {
            chip.LatchAddress(register);
            chip.Write(value);
            reference.LatchAddress(register);
            reference.Write(value);
        }
    }

    /// <summary>
    ///  Random register writes between runs of clocks, short and now and then very long, with periods short enough
    ///  for every generator to fire many times in a run: the whole state must match ticking every clock.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    public void AdvanceMatchesTickingEveryClock(int seed)
    {
        Random random = new(seed);
        Ay38910 lazy = new();
        ReferenceAy38910 reference = new();
        for (int operation = 0; operation < 3000; operation++)
        {
            int register = random.Next(14);
            byte value = register switch
            {
                // Short periods, so the generators fire within a run, now and then a long one.
                0 or 2 or 4 or 6 or 11 => random.Next(4) == 0 ? (byte)random.Next(256) : (byte)random.Next(6),
                1 or 3 or 5 or 12 => random.Next(8) == 0 ? (byte)random.Next(256) : (byte)0,
                _ => (byte)random.Next(256)
            };

            lazy.LatchAddress((byte)register);
            reference.LatchAddress((byte)register);
            lazy.Write(value);
            reference.Write(value);

            int clocks = random.Next(50) == 0 ? random.Next(200_000) : random.Next(100);
            for (int clock = 0; clock < clocks; clock++) { reference.Tick(); }

            // In pieces, as reads come at random.
            while (clocks > 0)
            {
                int piece = random.Next(3) == 0 ? clocks : random.Next(clocks + 1);
                lazy.Advance(piece);
                clocks -= piece;
            }

            CompareState(lazy, reference, $"operation {operation}, register {register} = ${value:X2}");
        }
    }

    /// <summary>
    ///  Random writes through the VIAs to the AYs, as a program drives them, reads of the AYs' registers, the VIAs'
    ///  timers and resets of the card, with the outputs read now and then, in stretches every cycle, and after long
    ///  silences: the outputs, the registers read and the interrupt must match ticking every cycle.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void MockingboardMatchesTickingEveryCycle(int seed)
    {
        Random random = new(seed);
        Mockingboard card = new();
        ReferenceMockingboard reference = new();
        DriveBuses(card, reference);
        int looks = 0;
        int silence = 0;
        bool listening = false;
        for (int cycle = 0; cycle < 1_000_000; cycle++)
        {
            // Now and then a long silence: no access and no look at the outputs, so the next catches the AYs up a
            // long way.
            if (silence > 0)
            {
                silence--;
            }
            else if (random.Next(200_000) == 0)
            {
                silence = 100_000 + random.Next(100_000);
            }
            else if (random.Next(60) == 0)
            {
                byte side = (byte)(random.Next(2) * 128);
                switch (random.Next(10))
                {
                    case < 6:
                        int register = random.Next(14);
                        byte value = register is 0 or 2 or 4 or 6 or 11
                            ? (byte)random.Next(random.Next(4) == 0 ? 256 : 8)
                            : register is 1 or 3 or 5 or 12 ? (byte)random.Next(2) : (byte)random.Next(256);

                        // Latch the address, go inactive, write the data.
                        Write(card, reference, (byte)(side | 1), (byte)register);
                        Write(card, reference, side, 7);
                        Write(card, reference, side, 4);
                        Write(card, reference, (byte)(side | 1), value);
                        Write(card, reference, side, 6);
                        Write(card, reference, side, 4);
                        break;
                    case 6:
                        // RESET low a while, which holds the AY.
                        Write(card, reference, side, (byte)random.Next(4));
                        break;
                    case 7:
                        Write(card, reference, side, 4);
                        break;
                    case 8:
                        // A VIA timer with its interrupt, or now and then a reset of the card.
                        if (random.Next(20) == 0)
                        {
                            card.Reset();
                            reference.Reset();
                            DriveBuses(card, reference);
                            break;
                        }

                        Write(card, reference, (byte)(side | 14), 0xC0);
                        Write(card, reference, (byte)(side | 4), (byte)random.Next(256));
                        Write(card, reference, (byte)(side | 5), (byte)random.Next(4));
                        break;
                    default:
                        // A register read through port A: latch the address, let port A in, read, drive it again.
                        byte read = (byte)random.Next(16);
                        Write(card, reference, (byte)(side | 1), read);
                        Write(card, reference, side, 7);
                        Write(card, reference, side, 4);
                        Write(card, reference, (byte)(side | 3), 0);
                        Write(card, reference, side, 5);
                        byte expected = reference.Read((byte)(side | 1));
                        card.Read((byte)(side | 1)).Should().Be(expected, $"AY register {read}");
                        Write(card, reference, side, 4);
                        Write(card, reference, (byte)(side | 3), 255);
                        card.Read((byte)(side | 4)).Should().Be(reference.Read((byte)(side | 4)), $"cycle {cycle}");
                        break;
                }
            }

            card.InterruptRequested.Should().Be(reference.InterruptRequested, $"the interrupt on cycle {cycle}");

            // Now and then a stretch of reading every cycle, as a mixer that is heard does, which runs the AYs with
            // the clock.
            if (random.Next(20_000) == 0) { listening = !listening; }
            if (silence == 0 && (listening || random.Next(500) == 0))
            {
                looks++;
                card.Left.Should().Be(reference.Left, $"the left output on cycle {cycle}");
                card.Right.Should().Be(reference.Right, $"the right output on cycle {cycle}");
            }

            card.Tick();
            reference.Tick();
        }

        looks.Should().BeGreaterThan(100);
        card.Left.Should().Be(reference.Left);
        card.Right.Should().Be(reference.Right);
    }

    /// <summary>
    ///  The noise register's turn of 2^17 - 1 shifts, which a long catch-up skips, against shifting every one: the
    ///  turn is prime, so coming back to the same state after it is the register's whole cycle. The random tests'
    ///  silences are shorter than a turn, so this is the one that reaches it.
    /// </summary>
    [TestMethod]
    public void NoiseRepeatsAfterItsTurn()
    {
        Ay38910 lazy = new();
        ReferenceAy38910 reference = new();
        // Noise period 1: a shift every 2 generator clocks, 16 input clocks.
        lazy.LatchAddress(6);
        reference.LatchAddress(6);
        lazy.Write(1);
        reference.Write(1);
        int clocks = 16 * ((1 << 17) - 1 + 37);
        for (int clock = 0; clock < clocks; clock++) { reference.Tick(); }
        lazy.Advance(clocks);
        lazy.NoiseState.Should().Be(reference.NoiseState);
        CompareState(lazy, reference, "a turn and 37 shifts of noise");
    }

    // Both ports driven: A the AY's data, B's low bits its control lines.
    private static void DriveBuses(Mockingboard card, ReferenceMockingboard reference)
    {
        foreach (byte side in (byte[])[0, 128])
        {
            Write(card, reference, (byte)(side | 3), 255);
            Write(card, reference, (byte)(side | 2), 7);
            Write(card, reference, side, 4);
        }
    }

    private static void Write(Mockingboard card, ReferenceMockingboard reference, byte offset, byte value)
    {
        card.Write(offset, value);
        reference.Write(offset, value);
    }

    private static void CompareState(Ay38910 lazy, ReferenceAy38910 reference, string after)
    {
        lazy.Output.Should().Be(reference.Output, $"the output after {after}");
        foreach (string name in s_state)
        {
            Field(lazy, name).Should().BeEquivalentTo(
                Field(reference, name),
                options => options.WithStrictOrdering(),
                $"{name} after {after}");
        }
    }

    private static object? Field(object instance, string name) =>
        instance.GetType().GetField(name, BindingFlags.NonPublic | BindingFlags.Instance) is { } field
            ? field.GetValue(instance)
            : throw new InvalidOperationException($"{instance.GetType().Name} has no field {name}.");
}
