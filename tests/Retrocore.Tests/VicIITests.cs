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
    ///  of line 0. Each tick runs the next cycle, which the properties then describe.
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
        Advance(vic, cycles * lines);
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
        vic.Cycle.Should().Be(1);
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
        AdvanceTo(vic, 0x32, 63);
        List<int> held = [];
        List<int> off = [];
        for (int cycle = 1; cycle <= 63; cycle++)
        {
            vic.Tick();
            if (vic.BusUnavailable)
            {
                held.Add(vic.Cycle);
            }

            if (vic.ProcessorOffBus)
            {
                off.Add(vic.Cycle);
            }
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
            vic.Tick();
            stolen |= vic.BusUnavailable;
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

    /// <summary>
    ///  A raster interrupt for line 0 comes in its second cycle, since its first still reads the last line.
    /// </summary>
    [TestMethod]
    public void LineZeroInterruptsInItsSecondCycle()
    {
        VicII vic = new(new VicIITestMemory(), VicIIModel.Mos6569);
        vic.Write(0x1A, 1);
        vic.Write(0x12, 0);
        vic.Write(0x19, 1);
        Advance(vic, 2 * 63);
        vic.Write(0x19, 1);
        AdvanceTo(vic, 311, 63);
        vic.Tick();
        vic.InterruptRequested.Should().BeFalse("line 0's first cycle reads line 311");
        vic.Tick();
        vic.InterruptRequested.Should().BeTrue();
        vic.Cycle.Should().Be(2);
    }

    /// <summary>
    ///  The NTSC frame runs from line 41, past the vertical blank, to the last line and on through lines 0-12, so the
    ///  window's first line, 51, is its eleventh row.
    /// </summary>
    /// <param name="model">The NTSC chip.</param>
    /// <param name="height">Its frame's rows.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8, 235)]
    [DataRow(VicIIModel.Mos6567R56A, 234)]
    public void NtscFramesStartAfterTheBlank(VicIIModel model, int height)
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x0400] = 1;
        memory.Colours[0] = 7;
        memory.Bytes[0x1008] = 0x80;
        VicII vic = new(memory, model);
        vic.Height.Should().Be(height);
        vic.Write(0x11, 0x1B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x14);
        vic.Write(0x20, 14);
        vic.Write(0x21, 6);
        Advance(vic, vic.CyclesPerFrame * 2);
        vic.ScannedColour(32, 10).Should().Be(7);
        vic.ScannedColour(32, 9).Should().Be(14);
    }

    /// <summary>
    ///  Each row of characters reads the next 40 of the matrix, as VCBASE carries on from the row before.
    /// </summary>
    [TestMethod]
    public void RowsReadTheMatrixInTurn()
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x0428] = 1;
        memory.Colours[40] = 2;
        memory.Bytes[0x0400 + 999] = 1;
        memory.Colours[999] = 5;
        for (int row = 0; row < 8; row++)
        {
            memory.Bytes[0x1008 + row] = 0xFF;
        }

        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, 0x1B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x14);
        vic.Write(0x21, 6);
        Advance(vic, vic.CyclesPerFrame * 2);

        // Row 1 begins on line 59, frame row 43; the last character is row 24's column 39.
        vic.ScannedColour(32, 43).Should().Be(2);
        vic.ScannedColour(32, 42).Should().Be(6);
        vic.ScannedColour(32 + (39 * 8), 35 + (24 * 8)).Should().Be(5);
    }

    /// <summary>
    ///  A bad line that begins late in a line, in idle state, turns display state on there: each g-access then reads the
    ///  line buffer at VMLI and steps VC, and each c-access fills the next slot, so the row's characters start where its
    ///  first full g-access falls, shifted right. The first three c-accesses, before the chip has the bus, read $FF in
    ///  light grey.
    /// </summary>
    [TestMethod]
    public void LateBadLineShiftsTheRow()
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x0404] = 2;
        memory.Colours[4] = 7;
        for (int row = 0; row < 8; row++)
        {
            memory.Bytes[0x1010 + row] = 0xFF;
            memory.Bytes[0x17F8 + row] = 0xFF;
        }

        VicII vic = new(memory, VicIIModel.Mos6569);

        // A bad line after cycle 14 leaves RC as the idle rows left it, 7, so the characters' last dot lines show.
        // With YSCROLL 4 the frame's first bad line would be line 52, so line 51 starts idle; YSCROLL 3 makes it a bad
        // line from cycle 30.
        vic.Write(0x11, 0x1C);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x14);
        vic.Write(0x21, 6);
        Advance(vic, vic.CyclesPerFrame);
        AdvanceTo(vic, 0x33, 29);
        vic.Write(0x11, 0x1B);
        AdvanceTo(vic, 0x33, 63);

        // The c-access of cycle c fills slot c - 29, which the g-access of cycle c + 1 draws at column c - 15.
        int[] columns = [.. Enumerable.Range(15, 4).Select(column => vic.ScannedColour(32 + (column * 8), 35))];
        columns.Should().Equal(15, 15, 15, 7);
        vic.ScannedColour(32, 35).Should().Be(6, "the columns before are idle");
    }

    /// <summary>
    ///  Extended colour text picks each character's background from its top two bits, and idle state then reads
    ///  $39FF.
    /// </summary>
    [TestMethod]
    public void DrawsExtendedColourText()
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x0400] = 0xC1;
        memory.Colours[0] = 7;
        memory.Bytes[0x1008] = 0x0F;
        memory.Bytes[0x39FF] = 0x81;
        memory.Bytes[0x3FFF] = 0xFF;
        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, 0x5B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x14);
        vic.Write(0x21, 6);
        vic.Write(0x24, 4);
        Advance(vic, vic.CyclesPerFrame * 2);
        int[] dots = [.. Enumerable.Range(32, 8).Select(x => vic.ScannedColour(x, 35))];
        dots.Should().Equal(4, 4, 4, 4, 7, 7, 7, 7);

        // Line $20 is above the bad lines, so the chip is idle and its g-access in cycle 20 reads $39FF.
        AdvanceTo(vic, 0x20, 20);
        vic.LastFetch.Should().Be(0x81);
    }

    /// <summary>
    ///  XSCROLL moves the graphics right, leaving the background in the gap, and 38 columns cover seven dots on the
    ///  left and nine on the right with border.
    /// </summary>
    [TestMethod]
    public void ScrollsAndNarrowsTheWindow()
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x0400] = 1;
        memory.Colours[0] = 7;
        memory.Bytes[0x1008] = 0x80;
        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, 0x1B);
        vic.Write(0x16, 0x0B);
        vic.Write(0x18, 0x14);
        vic.Write(0x20, 14);
        vic.Write(0x21, 6);
        Advance(vic, vic.CyclesPerFrame * 2);
        vic.ScannedColour(32, 35).Should().Be(6);
        vic.ScannedColour(35, 35).Should().Be(7, "XSCROLL 3 moves the first dot three to the right");

        vic.Write(0x16, 0x00);
        Advance(vic, vic.CyclesPerFrame);
        vic.ScannedColour(38, 35).Should().Be(14);
        vic.ScannedColour(39, 35).Should().Be(6);
        vic.ScannedColour(342, 35).Should().Be(6);
        vic.ScannedColour(343, 35).Should().Be(14);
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
