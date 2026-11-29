// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.Vic20;

namespace Retrocore.Tests;

/// <summary>
///  The VIC's registers and what it reads, on a VIC-20 with blank ROMs, so no dumps are needed.
/// </summary>
[TestClass]
public class Vic6560Tests
{
    /// <summary>
    ///  The light pen's registers read 0 whatever is written to them, since no pen is connected; the others written
    ///  read back.
    /// </summary>
    [TestMethod]
    public void LightPenRegistersReadZero()
    {
        Vic20Machine machine = Blank();
        machine.Bus.Write(0x9006, 0x55);
        machine.Bus.Write(0x9007, 0xAA);
        machine.Bus.Write(0x900E, 0x3C);
        machine.Bus.Peek(0x9006).Should().Be(0);
        machine.Bus.Peek(0x9007).Should().Be(0);
        machine.Bus.Peek(0x900E).Should().Be(0x3C);
    }

    /// <summary>
    ///  The VIC sees colour RAM at its <c>$1400-$17FF</c>, the processor's <c>$9400</c>: four bits under the high
    ///  nybble of its last fetch. Its I/O around it answers nothing, so reads as that fetch.
    /// </summary>
    [TestMethod]
    public void VicSeesColourRam()
    {
        byte[] characters = new byte[0x1000];
        characters[0x1C] = 0xC3;
        Vic20Machine machine = new(new Vic20Roms(new byte[0x2000], new byte[0x2000], characters));
        machine.Bus.Write(0x9400, 0x05);
        machine.Bus.Write(0x97FF, 0x0A);
        IVicMemory vic = machine.Bus;

        // Outside its window the chip's last fetch is its idle read of $001C, here the character ROM's $C3.
        machine.Vic.LastFetch.Should().Be(0xC3);
        vic.FetchVideo(0x1400).Should().Be(0xC5);
        vic.FetchVideo(0x17FF).Should().Be(0xCA);
        vic.FetchVideo(0x1000).Should().Be(0xC3);
        vic.FetchVideo(0x1800).Should().Be(0xC3);
    }

    /// <summary>
    ///  The window's rows are taken at the frame's start and its columns at each line's, as MAME's 6560 takes them:
    ///  rows written mid-frame show from the next frame, and columns written mid-line from the next line.
    /// </summary>
    [TestMethod]
    public void WindowSizeIsTakenAtTheFrameAndLine()
    {
        const byte Border = 2;
        const byte Background = 6;
        Vic20Machine machine = Blank();
        Vic6560 chip = machine.Vic;

        // A 22-column window from cycle 10 and line 40, with no rows, on NTSC; blank characters show the background.
        chip.Write(0, 10);
        chip.Write(1, 20);
        chip.Write(2, 22);
        chip.Write(3, 0);
        chip.Write(15, (Background << 4) | 8 | Border);

        // Rows written at line 100 leave this frame all border, and open the window in the next.
        RunTo(chip, 100, 0);
        chip.Write(3, 23 << 1);
        RunTo(chip, 160, 0);
        Dot(chip, 20, 150).Should().Be(Border, "the frame took no rows");
        RunTo(chip, 0, 0);
        RunTo(chip, 150, 5);

        // Two columns written at line 150, after the line took its columns, narrow the window from line 151.
        chip.Write(2, 2);
        RunTo(chip, 152, 0);
        Dot(chip, 20, 150).Should().Be(Background, "line 150 took 22 columns");
        Dot(chip, 20, 151).Should().Be(Border, "line 151 took 2");
    }

    /// <summary>
    ///  Snapshot rendering preserves the legacy frame for clipped, empty, reversed and tall text windows.
    /// </summary>
    /// <param name="standard">The chip's geometry and palette.</param>
    [TestMethod]
    [DataRow(VicVideoStandard.Ntsc)]
    [DataRow(VicVideoStandard.Pal)]
    public void SnapshotRenderMatchesLegacyFrame(VicVideoStandard standard)
    {
        Vic20Machine machine = SnapshotMachine(standard);
        IVicMemory memory = machine.Bus;
        Vic6560 chip = machine.Vic;
        byte[] actual = new byte[chip.Width * chip.Height * 4];
        byte[] scanned = new byte[actual.Length];
        chip.Write(0, 10);
        chip.Write(1, 20);
        chip.Write(2, 22);
        chip.Write(3, 46);
        chip.Write(5, 0xC1);
        chip.Write(15, 0x6A);
        for (int cycle = 0; cycle < chip.CyclesPerFrame * 2; cycle++) { chip.Tick(); }
        chip.Render(scanned, scanned: true);
        byte lastFetch = chip.LastFetch;
        for (int variant = 0; variant < 8; variant++)
        {
            byte[] registers = new byte[16];
            registers[0] = variant switch { 1 => 0, 2 => (byte)(chip.CyclesPerLine - 2), 3 => 127, _ => 10 };
            registers[1] = variant switch { 1 => 0, 2 => 50, 3 => 127, 6 => 1, _ => 20 };
            registers[2] = (byte)(0x80 | (variant == 4 ? 0 : variant == 1 ? 127 : variant == 2 ? 4 : 22));
            registers[3] = variant == 5 ? (byte)0 : variant is 1 or 7 ? (byte)127 : (byte)46;
            registers[5] = variant == 7 ? (byte)0xFF : (byte)0xC1;
            registers[14] = 0xB0;
            registers[15] = variant is 1 or 6 ? (byte)0x62 : (byte)0x6A;

            for (int register = 0; register < registers.Length; register++)
            {
                chip.Write(register, registers[register]);
            }

            actual.AsSpan().Fill(0xA5);
            chip.Render(actual, scanned: false);
            byte[] expected = new byte[actual.Length];
            LegacySnapshot(chip, memory, registers, expected);
            Assert.IsTrue(actual.AsSpan().SequenceEqual(expected), $"Standard {standard}, variant {variant}");
            Assert.AreEqual(lastFetch, chip.LastFetch, "Snapshot fetches must not change the scanned bus latch.");
        }

        chip.Render(actual, scanned: true);
        Assert.IsTrue(actual.AsSpan().SequenceEqual(scanned), "Snapshot rendering must not replace the scanned frame.");
        Assert.AreEqual(0, chip.Line);
        Assert.AreEqual(0, chip.Cycle);
    }

    /// <summary>
    ///  Repeated renders into caller-owned storage allocate no indexed frame.
    /// </summary>
    /// <param name="standard">The chip's geometry.</param>
    [TestMethod]
    [DataRow(VicVideoStandard.Ntsc)]
    [DataRow(VicVideoStandard.Pal)]
    public void SnapshotRenderAllocatesNoManagedMemory(VicVideoStandard standard)
    {
        const int Frames = 8;
        Vic20Machine machine = SnapshotMachine(standard);
        Vic6560 chip = machine.Vic;
        chip.Write(0, 10);
        chip.Write(1, 20);
        chip.Write(2, 22);
        chip.Write(3, 46);
        chip.Write(5, 0xC1);
        chip.Write(15, 0x6A);
        byte[] pixels = new byte[chip.Width * chip.Height * 4];
        byte[] referencePixels = new byte[pixels.Length];
        byte[] registers = new byte[16];
        registers[0] = 10;
        registers[1] = 20;
        registers[2] = 22;
        registers[3] = 46;
        registers[5] = 0xC1;
        registers[15] = 0x6A;
        LegacyFrames();
        OptimizedFrames();
        Assert.IsTrue(pixels.AsSpan().SequenceEqual(referencePixels));
        long legacyAllocated = Allocations.During(LegacyFrames);
        long allocated = Allocations.During(OptimizedFrames);
        Console.WriteLine($"VIC {standard}: legacy {legacyAllocated / Frames} bytes/frame; optimized {allocated / Frames} bytes/frame.");
        Assert.IsTrue(legacyAllocated > (long)Frames * chip.Width * chip.Height);
        Assert.AreEqual(0L, allocated, "Eight warmed snapshot renders should allocate zero managed bytes.");
        Assert.IsTrue(pixels.AsSpan().SequenceEqual(referencePixels));
        Assert.AreEqual((byte)0xFF, pixels[^1]);

        void LegacyFrames()
        {
            for (int frame = 0; frame < Frames; frame++)
            {
                LegacySnapshot(chip, machine.Bus, registers, referencePixels);
            }
        }

        void OptimizedFrames()
        {
            for (int frame = 0; frame < Frames; frame++) { chip.Render(pixels, scanned: false); }
        }
    }

    // Independent scalar oracle for the legacy indexed-frame path; it does not call DrawCycle or Fill.
    private static void LegacySnapshot(Vic6560 chip, IVicMemory memory, byte[] registers, Span<byte> pixels)
    {
        byte[] frame = new byte[chip.Width * chip.Height];
        int firstLine = chip.Standard == VicVideoStandard.Ntsc ? 12 : 14;
        int firstDot = chip.Standard == VicVideoStandard.Ntsc ? 8 : 24;
        int columns = Math.Min(registers[2] & 127, chip.Standard == VicVideoStandard.Ntsc ? 31 : 32);
        int rows = (registers[3] >> 1) & 63;
        int height = (registers[3] & 1) != 0 ? 16 : 8;
        int screenBase = ((registers[5] & 0xF0) << 6) | ((registers[2] & 0x80) << 2);
        for (int y = 0; y < chip.Height; y++)
        {
            int textY = y + firstLine - (registers[1] * 2);
            for (int x = 0; x < chip.Width; x++)
            {
                int textX = x + firstDot - ((registers[0] & 127) * 4);
                byte border = (byte)(registers[15] & 7);
                byte colour = border;
                if (textY >= 0 && textY < rows * height && textX >= 0 && textX < columns * 8)
                {
                    int screen = (screenBase + ((textY / height) * columns) + (textX / 8)) & 0x3FFF;
                    byte code = memory.FetchVideo(screen);
                    byte characterColour = (byte)(memory.FetchColour(screen & 0x3FF) & 15);
                    byte dots = memory.FetchVideo(((registers[5] & 15) * 1024 + (code * height) + (textY % height)) & 0x3FFF);
                    byte background = (byte)(registers[15] >> 4);
                    byte foreground = (byte)(characterColour & 7);
                    if ((characterColour & 8) != 0)
                    {
                        int pair = (dots >> (6 - (textX & 6))) & 3;
                        colour = pair switch
                        {
                            0 => background,
                            1 => border,
                            2 => foreground,
                            _ => (byte)(registers[14] >> 4)
                        };
                    }
                    else
                    {
                        bool set = (dots & (0x80 >> (textX & 7))) != 0;
                        if ((registers[15] & 8) == 0) { set = !set; }
                        colour = set ? foreground : background;
                    }
                }

                frame[(y * chip.Width) + x] = colour;
            }
        }

        for (int index = 0; index < frame.Length; index++)
        {
            uint rgb = chip.Rgb(frame[index]);
            pixels[index * 4] = (byte)(rgb >> 16);
            pixels[(index * 4) + 1] = (byte)(rgb >> 8);
            pixels[(index * 4) + 2] = (byte)rgb;
            pixels[(index * 4) + 3] = 0xFF;
        }
    }

    private static Vic20Machine SnapshotMachine(VicVideoStandard standard)
    {
        byte[] characters = new byte[0x1000];
        for (int address = 0; address < characters.Length; address++)
        {
            characters[address] = (byte)((address * 73) ^ (address >> 3) ^ (address >> 8));
        }

        Vic20Machine machine = new(new Vic20Roms(new byte[0x2000], new byte[0x2000], characters), standard);
        for (int address = 0; address < 0x2000; address++)
        {
            machine.Bus.Write((ushort)address, (byte)((address * 73) ^ (address >> 3) ^ (address >> 8)));
        }

        for (int address = 0; address < 0x400; address++)
        {
            machine.Bus.Write((ushort)(0x9400 + address), (byte)(address * 11));
        }

        return machine;
    }

    // Ticks the chip to a line and cycle.
    private static void RunTo(Vic6560 chip, int line, int cycle)
    {
        do { chip.Tick(); } while (chip.Line != line || chip.Cycle != cycle);
    }

    // The colour drawn at a cycle's first dot on a line, NTSC's frame starting at cycle 2 and line 12.
    private static int Dot(Vic6560 chip, int cycle, int line) => chip.ScannedColour((cycle * 4) - 8, line - 12);

    private static Vic20Machine Blank() => new(new Vic20Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]));
}
