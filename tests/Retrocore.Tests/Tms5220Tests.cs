// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The TMS 5220 Voice Synthesis Processor (<see cref="Tms5220"/>): its commands, status, FIFO, READY and INT from
///  its data manual, and the frames, interpolation and end of speech from it and TI's patents.
/// </summary>
[TestClass]
public class Tms5220Tests
{
    private const int TicksPerFrame =
        Tms5220.TicksPerSample * Tms5220.SamplesPerInterpolation * Tms5220.InterpolationsPerFrame;

    private const int TicksPerInterpolation = Tms5220.TicksPerSample * Tms5220.SamplesPerInterpolation;

    // A voiced frame: energy 10, not repeated, pitch 30, then K1-K10.
    private static readonly int[] s_voicedFrame = [10, 4, 0, 1, 30, 6, 20, 5, 10, 5, 8, 4, 8, 4, 8, 4, 8, 4, 8, 4,
        4, 3, 4, 3, 4, 3];

    // A repeat frame: energy 10, repeated, pitch 30.
    private static readonly int[] s_repeatFrame = [10, 4, 1, 1, 30, 6];

    private static readonly int[] s_stopFrame = [15, 4];

    // Packs (value, bits) pairs, each value most significant bit first, into bytes taken least significant bit first.
    private static byte[] Pack(params int[][] frames)
    {
        List<byte> bytes = [];
        int count = 0;
        foreach (int[] frame in frames)
        {
            for (int i = 0; i < frame.Length; i += 2)
            {
                for (int bit = frame[i + 1] - 1; bit >= 0; bit--)
                {
                    if (count % 8 == 0)
                    {
                        bytes.Add(0);
                    }

                    bytes[^1] |= (byte)((frame[i] >> bit & 1) << (count % 8));
                    count++;
                }
            }
        }

        return [.. bytes];
    }

    private static void LoadAddress(Tms5220 chip, int address)
    {
        for (int nibble = 0; nibble < 5; nibble++)
        {
            chip.Write((byte)(0x40 | (address >> (4 * nibble) & 0xF)));
        }
    }

    private static void SpeakExternal(Tms5220 chip, byte[] data)
    {
        chip.Write(0x60);
        foreach (byte value in data)
        {
            chip.Write(value);
        }
    }

    /// <summary>
    ///  Power-up clear purges the FIFO, so BL and BE read set, with TS clear, INT inactive and the DAC at rest.
    /// </summary>
    [TestMethod]
    public void PowerOnPurgesTheFifo()
    {
        Tms5220 chip = new([]);
        chip.Status.Should().Be(Tms5220.BufferLow | Tms5220.BufferEmpty);
        chip.Interrupt.Should().BeFalse();
        chip.Output.Should().Be(Tms5220.RestingOutput);
        chip.Read().Should().Be(Tms5220.BufferLow | Tms5220.BufferEmpty);
    }

    /// <summary>
    ///  Load Address sends nibbles to the speech ROM, the first the least significant, and Read Byte reads the next
    ///  eight bits for the next read only, the first bit, the ROM byte's least significant, as D0, the most
    ///  significant; reads after it give the status.
    /// </summary>
    [TestMethod]
    public void ReadByteReadsTheSpeechRom()
    {
        byte[] contents = new byte[Tms6100.Size];
        contents[0x351A] = 0b0011_0101;
        contents[0x351B] = 0x48;
        Tms5220 chip = new([new Tms6100(contents, bank: 0)]);
        LoadAddress(chip, 0x351A);
        chip.Write(0x10);
        chip.Read().Should().Be(0b1010_1100);
        chip.Read().Should().Be(Tms5220.BufferLow | Tms5220.BufferEmpty);
        chip.Write(0x10);
        chip.Read().Should().Be(0x12);
    }

    /// <summary>
    ///  An access holds READY for its pulse and for what is left of the command before it: a load address's 42 µs, and
    ///  Read Byte's 80 µs before its byte can be read.
    /// </summary>
    [TestMethod]
    public void AccessesWaitForTheCommandBefore()
    {
        Tms5220 chip = new([]);
        chip.Write(0x40);
        chip.TakeWaitTicks().Should().Be(3, "a write's pulse is 18.75 µs");
        chip.Clock(3);
        chip.Write(0x40);
        chip.TakeWaitTicks().Should().Be(4 + 3, "the load address before runs 42 µs (7 ticks) from its access's start");
        chip.Clock(4 + 3 + 4);
        chip.Write(0x10);
        chip.TakeWaitTicks().Should().Be(3);
        chip.Clock(3);
        chip.Read();
        chip.TakeWaitTicks().Should().Be(10 + 2, "10 ticks of Read Byte's 13 are left, then the read's pulse");
        chip.Clock(12 + 2);
        chip.Write(0x40);
        chip.TakeWaitTicks().Should().Be(3);
        chip.Clock(3);
        chip.Write(0x40);
        chip.TakeWaitTicks().Should().Be(4 + 3, "the second write waits out the rest of the first's 42 µs");
        chip.Clock(4 + 3);
        chip.Write(0x40);
        chip.TakeWaitTicks().Should().Be(4 + 3, "the second load address's 42 µs began as the first's ended");
    }

    /// <summary>
    ///  Speak External purges the FIFO and takes the writes into it; the first byte clears BE, and the ninth sets TS
    ///  and clears BL.
    /// </summary>
    [TestMethod]
    public void SpeakExternalStartsOnTheNinthByte()
    {
        Tms5220 chip = new([]);
        chip.Write(0x60);
        chip.IsSpeakingExternal.Should().BeTrue();
        for (int i = 0; i < 8; i++)
        {
            chip.Write(0xFF);
        }

        chip.Status.Should().Be(Tms5220.BufferLow);
        chip.Write(0xFF);
        chip.Status.Should().Be(Tms5220.TalkStatus);
        chip.FifoCount.Should().Be(9);
        chip.Write(0x70);
        chip.FifoCount.Should().Be(10, "a Reset during Speak External is speech data");
    }

    /// <summary>
    ///  A frame after silence holds the old values until the next frame boundary; a repeat frame then keeps K1-K10; a
    ///  stop frame interpolates the energy to zero, an eighth of the way at IC1, and the boundary after it ends speech,
    ///  clearing TS and Speak External and raising INT.
    /// </summary>
    [TestMethod]
    public void FramesInterpolateAndTheStopCodeEndsSpeech()
    {
        Tms5220 chip = new([]);
        byte[] data = Pack(s_voicedFrame, s_repeatFrame, s_stopFrame);
        data.Should().HaveCount(9);
        SpeakExternal(chip, data);

        chip.Clock(Tms5220.TicksPerSample);
        chip.CurrentEnergy.Should().Be(0);
        chip.Clock(TicksPerFrame - Tms5220.TicksPerSample);
        chip.CurrentEnergy.Should().Be(0);
        chip.Clock(Tms5220.TicksPerSample);
        chip.CurrentEnergy.Should().Be(1385, "IC0 reaches the target, energy code 10");
        chip.CurrentPitch.Should().Be(46, "pitch code 30");
        chip.GetCoefficient(1).Should().Be(-227, "K1 code 20 is -0.44296");
        chip.GetCoefficient(10).Should().Be(88, "K10 code 4 is 0.17143");

        int lowest = 0;
        int highest = 0;
        for (int i = 0; i < Tms5220.SamplesPerInterpolation * 4; i++)
        {
            chip.Clock(Tms5220.TicksPerSample);
            lowest = Math.Min(lowest, chip.Output);
            highest = Math.Max(highest, chip.Output);
        }

        lowest.Should().BeNegative("speech swings both ways");
        highest.Should().BePositive();

        chip.Clock(TicksPerFrame - (Tms5220.TicksPerSample * Tms5220.SamplesPerInterpolation * 4));
        chip.CurrentEnergy.Should().Be(1385, "the repeat frame's target is reached as the stop frame is read");
        chip.GetCoefficient(1).Should().Be(-227, "the repeat frame kept K1");
        chip.Status.Should().Be(Tms5220.TalkStatus | Tms5220.BufferLow);
        chip.Read();
        chip.Clock(TicksPerInterpolation);
        chip.CurrentEnergy.Should().Be(1385 - 174, "IC1 steps an eighth of the way to zero, floored");
        chip.Clock(TicksPerFrame - TicksPerInterpolation);
        chip.Status.Should().Be(Tms5220.BufferLow, "the boundary after the stop frame ends speech");
        chip.Interrupt.Should().BeTrue("TS fell");
        chip.IsSpeakingExternal.Should().BeFalse();
        chip.Output.Should().Be(Tms5220.RestingOutput);
    }

    /// <summary>
    ///  An unvoiced frame is 29 bits, K1-K4 after the pitch, and zeroes K5-K10; the stop code right after it is read.
    /// </summary>
    [TestMethod]
    public void AnUnvoicedFrameReadsFourCoefficients()
    {
        Tms5220 chip = new([]);
        int[] unvoiced = [6, 4, 0, 1, 0, 6, 20, 5, 10, 5, 8, 4, 8, 4];
        byte[] data = Pack(s_voicedFrame, unvoiced, s_stopFrame);
        data.Should().HaveCount(11);
        SpeakExternal(chip, data);
        chip.Clock(TicksPerFrame + Tms5220.TicksPerSample);
        chip.GetCoefficient(5).Should().Be(44, "the voiced frame's K5 code 8 is 0.08533");
        chip.Clock(TicksPerFrame);
        chip.CurrentPitch.Should().Be(0);
        chip.GetCoefficient(4).Should().Be(117, "K4 code 8 is 0.22843");
        for (int k = 5; k <= 10; k++)
        {
            chip.GetCoefficient(k).Should().Be(0, "an unvoiced frame zeroes K5-K10");
        }

        chip.Clock(TicksPerFrame);
        chip.Status.Should().Be(Tms5220.BufferLow, "the stop code ended speech");
        chip.FifoCount.Should().Be(1, "the stop code ends in the eleventh byte, whose padding wasn't taken");
    }

    /// <summary>
    ///  A FIFO that runs out ends speech at once: BE sets, TS clears, INT goes active, and writes are commands again.
    /// </summary>
    [TestMethod]
    public void AnEmptyFifoEndsSpeech()
    {
        Tms5220 chip = new([]);
        byte[] data = Pack(s_voicedFrame, s_repeatFrame, s_repeatFrame);
        data.Should().HaveCount(9);
        SpeakExternal(chip, data);
        chip.Clock(Tms5220.TicksPerSample);
        chip.Interrupt.Should().BeTrue("BL rose as the first frame emptied the first byte");
        chip.Read().Should().Be(Tms5220.TalkStatus | Tms5220.BufferLow);
        chip.Interrupt.Should().BeFalse("reading the status clears INT");

        chip.Clock(TicksPerFrame * 2);
        chip.Status.Should().Be(Tms5220.BufferLow | Tms5220.BufferEmpty);
        chip.Interrupt.Should().BeTrue();
        chip.IsSpeakingExternal.Should().BeFalse();
        chip.Output.Should().Be(Tms5220.RestingOutput);
        chip.Write(0x60);
        chip.FifoCount.Should().Be(0, "the write was a command");
        chip.IsSpeakingExternal.Should().BeTrue();
    }

    /// <summary>
    ///  Speak takes its frames from the speech ROM, bits least significant first, and a Reset halts it at once and
    ///  leaves INT inactive.
    /// </summary>
    [TestMethod]
    public void SpeakReadsTheSpeechRomAndResetHaltsIt()
    {
        byte[] contents = new byte[Tms6100.Size];
        byte[] frames = Pack(s_voicedFrame, s_repeatFrame, s_repeatFrame, s_stopFrame);
        frames.CopyTo(contents, 0x100);
        Tms5220 chip = new([new Tms6100(contents, bank: 0)]);
        LoadAddress(chip, 0x100);
        chip.Write(0x50);
        chip.Status.Should().Be(Tms5220.TalkStatus | Tms5220.BufferLow | Tms5220.BufferEmpty);
        chip.Clock(TicksPerFrame + Tms5220.TicksPerSample);
        chip.CurrentEnergy.Should().Be(1385);
        chip.GetCoefficient(1).Should().Be(-227);

        bool spoke = false;
        for (int i = 0; i < Tms5220.SamplesPerInterpolation; i++)
        {
            chip.Clock(Tms5220.TicksPerSample);
            spoke |= chip.Output != Tms5220.RestingOutput;
        }

        spoke.Should().BeTrue();
        chip.Write(0x70);
        chip.Status.Should().Be(Tms5220.BufferLow | Tms5220.BufferEmpty);
        chip.Interrupt.Should().BeFalse();
        chip.Output.Should().Be(Tms5220.RestingOutput);
        chip.CurrentEnergy.Should().Be(0);
    }

    // HELLO, the Editor/Assembler manual's speech data for Speak External (§22.2.2), as printed; its program sends
    // 16 bytes, then 8 more each time BL sets.
    private static readonly byte[] s_hello =
    [
        166, 209, 198, 37, 104, 82, 151, 206, 91, 138, 224, 232, 116, 186, 18, 85,
        130, 204, 247, 169, 124, 180, 116, 239, 185, 183, 184, 197, 45, 20, 32, 131,
        7, 7, 90, 29, 179, 6, 90, 206, 91, 77, 136, 166, 108, 126, 167, 181,
        81, 155, 177, 233, 230, 0, 4, 170, 236, 1, 11, 0, 170, 100, 53, 247,
        66, 175, 185, 104, 185, 26, 150, 25, 208, 101, 228, 106, 86, 121, 192, 234,
        147, 57, 95, 83, 228, 141, 111, 118, 139, 83, 151, 106, 102, 156, 181, 251,
        216, 167, 58, 135, 185, 84, 49, 209, 106, 4, 0, 6, 200, 54, 194, 0,
        59, 176, 192, 3, 0,
    ];

    /// <summary>
    ///  The Editor/Assembler manual's HELLO, fed as its program feeds it, parses with its bits least significant
    ///  first: its 34 frames run to the stop code and speech ends without the FIFO running out.
    /// </summary>
    [TestMethod]
    public void TheManualsHelloSpeaksToItsStopCode()
    {
        Tms5220 chip = new([]);
        chip.Write(0x60);
        int sent = 0;
        for (; sent < 16; sent++)
        {
            chip.Write(s_hello[sent]);
        }

        int frames = 0;
        int clipped = 0;
        int peak = 0;
        while ((chip.Status & Tms5220.TalkStatus) != 0 && frames < 100)
        {
            for (int sample = 0; sample < Tms5220.SamplesPerInterpolation * Tms5220.InterpolationsPerFrame; sample++)
            {
                chip.Clock(Tms5220.TicksPerSample);
                peak = Math.Max(peak, Math.Abs(chip.Output));
                clipped += chip.Output is 127 or -128 ? 1 : 0;
                if ((chip.Status & Tms5220.BufferLow) != 0 && chip.IsSpeakingExternal)
                {
                    for (int i = 0; i < 8 && sent < s_hello.Length; i++)
                    {
                        chip.Write(s_hello[sent++]);
                    }
                }
            }

            frames++;
        }

        frames.Should().Be(36, "34 frames and the stop code, then the boundary that ends speech");
        peak.Should().BeGreaterThan(64, "it speaks aloud");
        clipped.Should().BeLessThan(400, "the loudest frames clip, but not the whole phrase");
        (chip.Status & Tms5220.BufferEmpty).Should().Be(0, "the stop code, not an empty FIFO, ended it");
    }

    /// <summary>
    ///  A Reset after a load address passes the dummy read first, so its own dummy load lands on the low nibble
    ///  (with the TMS 6100 model's reading that a single load changes its nibble).
    /// </summary>
    [TestMethod]
    public void ResetReadsBeforeItsDummyLoad()
    {
        Tms6100 memory = new([], bank: 0);
        Tms5220 chip = new([memory]);
        LoadAddress(chip, 0x351A);
        chip.Write(0x70);
        memory.Counter.Should().Be(0x3510);
    }

    /// <summary>
    ///  The constructor takes up to sixteen speech ROMs.
    /// </summary>
    [TestMethod]
    public void TheConstructorChecksItsArguments()
    {
        Tms6100[] memories = [.. Enumerable.Range(0, 17).Select(bank => new Tms6100([], bank & 15))];
        Action tooMany = () => _ = new Tms5220(memories);
        tooMany.Should().ThrowExactly<ArgumentException>();
        Action coefficient = () => new Tms5220([]).GetCoefficient(11);
        coefficient.Should().ThrowExactly<ArgumentOutOfRangeException>();
    }
}
