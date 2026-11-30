// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Trs80;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Tests;

/// <summary>
///  The Model I's video and the Model 100's LCD draw the frames they drew before they were drawn a character cell or
///  a driver's column at a time: pinned by hashes of the frames from the renderers that worked out each pixel's cell.
/// </summary>
[TestClass]
public sealed class Trs80RenderExactnessTests
{
    // At $4000: write C, counting up, to all of video RAM, again and again.
    private static readonly byte[] s_writer =
    [
        0x21, 0x00, 0x3C,       // ld hl,$3C00
        0x71,                   // ld [hl],c
        0x0C,                   // inc c
        0x23,                   // inc hl
        0xCB, 0x74,             // bit 6,h
        0x28, 0xF9,             // jr z,$4003
        0x0C,                   // inc c
        0x18, 0xF3              // jr $4000
    ];

    /// <summary>
    ///  Frames of every code, text and blocks, drawn from memory and as scanned, in 64 and 32 characters a line, with
    ///  the CPU's writes making snow, with and without the lowercase modification.
    /// </summary>
    /// <param name="lowercase">Whether the machine has the lowercase modification.</param>
    /// <param name="expected">The hash the old renderer gave.</param>
    [TestMethod]
    [DataRow(false, 3979519454828216549UL)]
    [DataRow(true, 16556686602364064005UL)]
    public void Model1FramesAreUnchanged(bool lowercase, ulong expected)
    {
        // A ROM that jumps to the writer, and a character generator of pseudo-random rows.
        byte[] rom = new byte[0x3000];
        rom[0] = 0xC3;
        rom[2] = 0x40;
        byte[] characters = new byte[Trs80Roms.CharacterGeneratorSize];
        uint random = 0x2545_F491;
        for (int index = 0; index < characters.Length; index++) { characters[index] = (byte)Next(ref random); }
        Trs80Machine machine = new(
            new Trs80Configuration { LowercaseModification = lowercase, VideoSnow = true },
            new Trs80Roms(rom, characters));

        IMemoryInspection memory = machine;
        for (int index = 0; index < s_writer.Length; index++)
        {
            memory.Poke((ushort)(0x4000 + index), s_writer[index]);
        }

        Trs80Video video = machine.Bus.Video;
        byte[] frame = new byte[video.Width * video.Height * 4];
        ulong hash = 0xCBF2_9CE4_8422_2325;
        for (int step = 0; step < 16; step++)
        {
            video.WideCharacters = (step & 1) != 0;
            video.Snow = (step & 2) == 0;
            for (int cycle = 0; cycle < Trs80Timing.CyclesPerFrame + (step * 997); cycle++)
            {
                machine.StepCycle();
            }

            video.Render(frame, scanned: false);
            hash = Mix(hash, frame);
            video.Render(frame, scanned: true);
            hash = Mix(hash, frame);
        }

        HashSet<byte> codes = [];
        for (int address = 0x3C00; address < 0x4000; address++) { codes.Add(machine.Bus.Peek((ushort)address)); }
        codes.Count.Should().Be(lowercase ? 256 : 128, "the writer fills video RAM with every code it holds");
        hash.Should().Be(expected);
    }

    /// <summary>
    ///  Frames of the LCD's ten drivers holding pseudo-random dots, each scrolled by its own start page, some turned
    ///  off, and the whole panel blank.
    /// </summary>
    [TestMethod]
    public void Model100FramesAreUnchanged()
    {
        Trs80Model100Lcd lcd = new();
        IVideoSource source = lcd;
        byte[] frame = new byte[source.Width * source.Height * 4];
        uint random = 0x6C07_8965;
        ulong hash = 0xCBF2_9CE4_8422_2325;
        for (int step = 0; step < 24; step++)
        {
            for (int driver = 0; driver < 10; driver++)
            {
                uint value = Next(ref random);
                lcd.Write(1 << driver, data: false, (value & 7) == 0 ? (byte)0x38 : (byte)0x39);
                lcd.Write(1 << driver, data: false, (byte)(0x3E | ((value >> 3) & 0xC0)));
                lcd.Write(1 << driver, data: false, (byte)((value >> 8) & 0xC0));
                for (int write = 0; write < 60; write++)
                {
                    lcd.Write(1 << driver, data: true, (byte)Next(ref random));
                }
            }

            lcd.Blank = step % 8 == 7;
            source.Render(frame, scanned: false);
            hash = Mix(hash, frame);
        }

        hash.Should().Be(4585132642430231109UL);
    }

    private static ulong Mix(ulong hash, ReadOnlySpan<byte> frame)
    {
        foreach (byte value in frame) { hash = (hash ^ value) * 0x0000_0100_0000_01B3; }
        return hash;
    }

    private static uint Next(ref uint state)
    {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return state;
    }
}
