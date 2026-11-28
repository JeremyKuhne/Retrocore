// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The VIC-II's lines, raster interrupts, bad lines and display modes, on a memory of its own.
/// </summary>
[TestClass]
public class VicIITests
{
    /// <summary>
    ///  Each chip's frame is its lines of its cycles, and the raster counter reads the last line for the first cycle
    ///  of line 0.
    /// </summary>
    /// <param name="model">The chip.</param>
    /// <param name="cycles">Its cycles in a line.</param>
    /// <param name="lines">Its lines in a frame.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8, 65, 263)]
    [DataRow(VicIIModel.Mos6567R56A, 64, 262)]
    [DataRow(VicIIModel.Mos6569, 63, 312)]
    public void FramesHaveTheirLinesAndCycles(VicIIModel model, int cycles, int lines)
    {
        VicII vic = new(new VicIITestMemory(), model);
        vic.CyclesPerFrame.Should().Be(cycles * lines);
        Advance(vic, (cycles * lines) - 1);
        vic.Line.Should().Be(lines - 1);
        vic.Cycle.Should().Be(cycles);
        vic.Tick();
        vic.Line.Should().Be(0);
        vic.Cycle.Should().Be(1);
        vic.Peek(0x12).Should().Be((byte)(lines - 1), "line 0's first cycle still reads the last line");
        (vic.Peek(0x11) & 0x80).Should().Be(0x80);
        vic.Tick();
        vic.Peek(0x12).Should().Be(0);
    }

    /// <summary>
    ///  A raster interrupt comes in the first cycle of the compare line, once the mask enables it, and writing the
    ///  line being drawn as the compare value raises it at once; writing the flag back clears it.
    /// </summary>
    [TestMethod]
    public void RasterInterruptsAtTheCompareLine()
    {
        VicII vic = new(new VicIITestMemory(), VicIIModel.Mos6569);
        vic.Write(0x1A, 1);
        vic.Write(0x12, 100);
        int ticks = 0;
        while (!vic.InterruptRequested)
        {
            vic.Tick();
            ticks++;
        }

        ticks.Should().Be((100 * 63) + 1, "the tick of line 100's first cycle raises it");
        vic.Line.Should().Be(100);
        vic.Cycle.Should().Be(2, "the interrupt came in cycle 1");
        vic.Peek(0x19).Should().Be(0xF1);
        vic.Write(0x19, 1);
        vic.InterruptRequested.Should().BeFalse();
        vic.Peek(0x19).Should().Be(0x70);

        Advance(vic, 30);
        vic.Write(0x12, 100);
        vic.InterruptRequested.Should().BeFalse("the line already matched");
        vic.Write(0x12, 101);
        vic.Write(0x12, 100);
        vic.InterruptRequested.Should().BeTrue("writing the line being drawn matches it");
    }

    /// <summary>
    ///  On a bad line BA falls for cycles 12-54 and the chip takes the bus for cycles 15-54, and bad lines need DEN
    ///  set during line <c>$30</c>.
    /// </summary>
    [TestMethod]
    public void BadLinesTakeTheBus()
    {
        VicII vic = new(new VicIITestMemory(), VicIIModel.Mos6569);
        vic.Write(0x11, 0x1B);
        AdvanceTo(vic, 0x33, 1);
        List<int> held = [];
        List<int> off = [];
        for (int cycle = 1; cycle <= 63; cycle++)
        {
            if (vic.BusUnavailable)
            {
                held.Add(vic.Cycle);
            }

            if (vic.ProcessorOffBus)
            {
                off.Add(vic.Cycle);
            }

            vic.Tick();
        }

        held.Should().Equal(Enumerable.Range(12, 43));
        off.Should().Equal(Enumerable.Range(15, 40));

        // In the next frame DEN is set only after line $30, so it has no bad lines.
        vic.Write(0x11, 0x0B);
        AdvanceTo(vic, 0x31, 1);
        vic.Write(0x11, 0x1B);
        bool stolen = false;
        while (vic.Line < 0xF8)
        {
            stolen |= vic.BusUnavailable;
            vic.Tick();
        }

        stolen.Should().BeFalse();
    }

    /// <summary>
    ///  A frame draws the border, the background, and characters' dots in their colours from the matrix, colour RAM and
    ///  character generator the registers point to.
    /// </summary>
    [TestMethod]
    public void DrawsStandardText()
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x0400] = 1;
        memory.Colours[0] = 7;
        for (int row = 0; row < 8; row++)
        {
            memory.Bytes[0x1008 + row] = 0x80;
        }

        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, 0x1B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x14);
        vic.Write(0x20, 14);
        vic.Write(0x21, 6);
        Advance(vic, vic.CyclesPerFrame * 2);

        // The window's first line is line 51, row 35 of the frame from line 16; its first column is 32.
        vic.ScannedColour(0, 0).Should().Be(14);
        vic.ScannedColour(32, 35).Should().Be(7, "character 1's first dot");
        vic.ScannedColour(33, 35).Should().Be(6);
        vic.ScannedColour(32, 34).Should().Be(14, "the border above the window");
    }

    /// <summary>
    ///  Multicolour text takes a character's dots in pairs when its colour has bit 3 set, and a standard bitmap takes
    ///  its colours from the matrix.
    /// </summary>
    [TestMethod]
    public void DrawsMulticolourTextAndBitmaps()
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x0400] = 1;
        memory.Colours[0] = 0x0D;
        memory.Bytes[0x1008] = 0b_00_01_10_11;
        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, 0x1B);
        vic.Write(0x16, 0x18);
        vic.Write(0x18, 0x14);
        vic.Write(0x21, 6);
        vic.Write(0x22, 2);
        vic.Write(0x23, 3);
        Advance(vic, vic.CyclesPerFrame * 2);
        int[] dots = [.. Enumerable.Range(32, 8).Select(x => vic.ScannedColour(x, 35))];
        dots.Should().Equal(6, 6, 2, 2, 3, 3, 5, 5);

        memory.Bytes[0x0400] = 0x2A;
        memory.Bytes[0x2000] = 0xF0;
        vic.Write(0x11, 0x3B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x18);
        Advance(vic, vic.CyclesPerFrame * 2);
        dots = [.. Enumerable.Range(32, 8).Select(x => vic.ScannedColour(x, 35))];
        dots.Should().Equal(2, 2, 2, 2, 10, 10, 10, 10);
    }

    private static void Advance(VicII vic, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            vic.Tick();
        }
    }

    private static void AdvanceTo(VicII vic, int line, int cycle)
    {
        while (vic.Line != line || vic.Cycle != cycle)
        {
            vic.Tick();
        }
    }
}
