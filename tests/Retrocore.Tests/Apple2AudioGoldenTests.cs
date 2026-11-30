// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  The Apple II's and the Apple III's PCM is bit for bit what <see cref="Apple2Audio"/> made before it was built on
///  the shared integrator: pinned by hashes of every sample, through pseudo-random speaker and AY levels, sinks
///  swapped and dropped, flushes, resets and muted stretches.
/// </summary>
[TestClass]
public sealed class Apple2AudioGoldenTests
{
    private const ulong Offset = 0xCBF2_9CE4_8422_2325;

    /// <summary>
    ///  A long run of pseudo-random levels and lifecycle calls gives the samples it gave before.
    /// </summary>
    /// <param name="rate">The PCM rate.</param>
    /// <param name="clocks">The input ticks every <paramref name="seconds"/> seconds.</param>
    /// <param name="seconds">The seconds those ticks take.</param>
    /// <param name="expected">The hash the old mixer gave.</param>
    [TestMethod]
    [DataRow(48000, 1_020_500, 1, 7631755151670699922UL)]
    [DataRow(44100, 1_020_500, 1, 17040598628262369436UL)]
    [DataRow(48000, 11_250_000, 11, 14610333586766897416UL)]
    [DataRow(22050, 11_250_000, 11, 4216096090341722879UL)]
    public void SamplesAreUnchanged(int rate, int clocks, int seconds, ulong expected)
    {
        Apple2Audio audio = new(rate, clocks, seconds);
        HashingAudioSink first = new();
        HashingAudioSink second = new();
        audio.Sink = first;
        uint random = 0xA5A5_1234;
        bool speaker = false;
        float left = 0;
        float right = 0;
        for (int cycle = 0; cycle < 6_000_000; cycle++)
        {
            uint value = Next(ref random);
            if ((value & 0x3F) == 0) { speaker = !speaker; }
            if ((value & 0xFFF) == 1)
            {
                left = (value >> 12 & 0xFF) / 255f;
                right = (value >> 20 & 0xFF) / 255f;
            }

            // About once every 65,536 cycles, at a pseudo-random point in the block's first 256: a flush, a reset, a sink
            // swapped for the other after a flush or before one, a sink dropped for a muted stretch, or a sink attached
            // again.
            if ((cycle & 0xFFFF) == (value >> 16 & 0xFF))
            {
                switch ((value >> 24) % 6)
                {
                    case 0:
                        audio.Flush();
                        break;
                    case 1:
                        audio.Reset();
                        break;
                    case 2:
                        audio.Flush();
                        audio.Sink = ReferenceEquals(audio.Sink, first) ? second : first;
                        break;
                    case 3:
                        audio.Flush();
                        audio.Sink = null;
                        break;
                    case 4:
                        audio.Sink ??= first;
                        break;
                    default:
                        // Swapped with samples not yet flushed, which the change discards.
                        audio.Sink = ReferenceEquals(audio.Sink, first) ? second : first;
                        break;
                }
            }

            audio.Tick(speaker, left, right);
        }

        audio.Flush();
        ulong hash = Mix(Mix(Offset, first.Hash), second.Hash);
        (first.Changes + second.Changes).Should().BeGreaterThan(10_000, "the run should make sound");
        hash.Should().Be(expected);
    }

    /// <summary>
    ///  A Mockingboard's two AYs, mixed and left out, give the samples they gave before.
    /// </summary>
    /// <param name="mix">Whether the AYs are mixed in.</param>
    /// <param name="expected">The hash the old mixer gave.</param>
    [TestMethod]
    [DataRow(true, 5457733967893967548UL)]
    [DataRow(false, 3625596212890338311UL)]
    public void MockingboardSamplesAreUnchanged(bool mix, ulong expected)
    {
        Mockingboard board = new();
        Apple2Audio audio = new() { MixMockingboard = mix };
        HashingAudioSink sink = new();
        audio.Sink = sink;
        uint random = 0x0BAD_F00D;
        bool speaker = false;
        for (int cycle = 0; cycle < 4_000_000; cycle++)
        {
            uint value = Next(ref random);
            if ((value & 0x7F) == 0) { speaker = !speaker; }
            if ((value & 0x3FF) == 1)
            {
                // Registers 0-13; about half the writes to the mixer, register 7, force its tone enables on so tones
                // sound, chosen by the stream's next word, as the gate fixes this one's low bits.
                int register = (int)((value >> 11) % 14);
                bool force = (Next(ref random) & 1) != 0;
                byte data = register == 7 && force ? (byte)0x38 : (byte)(value >> 16);
                WriteAy(board, (int)(value >> 10) & 1, register, data);
            }

            board.Tick();
            audio.Tick(speaker, board);
        }

        audio.Flush();
        sink.Changes.Should().BeGreaterThan(10_000, "the run should make sound");
        sink.Hash.Should().Be(expected);
    }

    // Latches a register of one of the board's AYs and writes it, through its VIA's ports as a program does: port B's
    // BC1 and BDIR lines latch (7) and write (6), port A carries the byte.
    private static void WriteAy(Mockingboard board, int chip, int register, byte value)
    {
        int offset = chip * 0x80;
        board.Write((byte)(offset + 2), 255);
        board.Write((byte)(offset + 3), 255);
        board.Write((byte)offset, 4);
        board.Write((byte)(offset + 1), (byte)register);
        board.Write((byte)offset, 7);
        board.Write((byte)offset, 4);
        board.Write((byte)(offset + 1), value);
        board.Write((byte)offset, 6);
        board.Write((byte)offset, 4);
    }

    private static ulong Mix(ulong hash, ulong value) => (hash ^ value) * 0x0000_0100_0000_01B3;

    private static uint Next(ref uint state)
    {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return state;
    }
}
