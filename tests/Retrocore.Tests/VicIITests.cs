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
    ///  line being drawn as the compare value raises it in the next cycle, while that line lasts; writing the flag back
    ///  clears it. The comparison is made once a cycle and raises the interrupt only as it starts to match, so a
    ///  compare value written as the next line in a line's last cycle never stops matching and raises none.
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
        vic.Tick();
        vic.InterruptRequested.Should().BeFalse("the line already matched");
        vic.Write(0x12, 101);
        vic.Tick();
        vic.Write(0x12, 100);
        vic.InterruptRequested.Should().BeFalse("the comparison is made in the next cycle");
        vic.Tick();
        vic.InterruptRequested.Should().BeTrue("writing the line being drawn matches it");
        vic.Write(0x19, 1);

        // Written as the next line in the line's last cycle, the compare value matches through the line's change.
        AdvanceTo(vic, 100, 63);
        vic.Write(0x12, 101);
        vic.Tick();
        vic.Line.Should().Be(101);
        vic.InterruptRequested.Should().BeFalse("the comparison never stopped matching");
    }

    /// <summary>
    ///  Checks that the chip draws and acts on every cycle as it does a dot at a time, with random memory, writes to and
    ///  reads of its registers, and the light pen.
    /// </summary>
    /// <param name="model">The chip.</param>
    /// <param name="spacing">The cycles between accesses, on average.</param>
    /// <param name="sprites">Whether sprites come on.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6569, 4, false)]
    [DataRow(VicIIModel.Mos6569, 40, false)]
    [DataRow(VicIIModel.Mos6569, 40, true)]
    [DataRow(VicIIModel.Mos6567R8, 400, false)]
    [DataRow(VicIIModel.Mos6567R8, 400, true)]
    [DataRow(VicIIModel.Mos6567R56A, 1000, true)]
    public void SpansMatchTheDotLoopCycleByCycle(VicIIModel model, int spacing, bool sprites)
    {
        Random random = new(spacing);
        VicIITestMemory memory = new();
        random.NextBytes(memory.Bytes);
        random.NextBytes(memory.Colours);
        VicII spans = new(memory, model);
        VicII dots = new(memory, model) { DrawsSpans = false };
        void Write(int register, byte value)
        {
            spans.Write(register, value);
            dots.Write(register, value);
        }

        Write(0x11, 0x1B);
        Write(0x16, 0x08);
        Write(0x18, 0x14);
        for (int register = 0x20; register < 0x2F; register++) { Write(register, (byte)random.Next(16)); }

        int cycles = 12 * spans.CyclesPerFrame;
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            spans.Tick();
            dots.Tick();
            if (Differs(spans, dots) is { } what)
            {
                Assert.Fail($"{what} differs on cycle {cycle}, line {spans.Line}, cycle {spans.Cycle} of it.");
            }

            if (random.Next(spacing) != 0) { continue; }

            int register = random.Next(0x2F);
            byte value = (byte)random.Next(256);
            switch (random.Next(sprites ? 12 : 9))
            {
                case 0:
                    spans.Read(register).Should().Be(dots.Read(register), $"${register:X2} on cycle {cycle}");
                    break;
                case 1:
                    spans.LightPen = dots.LightPen = (value & 1) != 0;
                    break;
                case 2:
                    memory.Bytes[random.Next(memory.Bytes.Length)] = value;
                    break;
                case 3 or 4:
                    Write(0x20 + random.Next(5), value);
                    break;
                case 5:
                    // Mostly with DEN set, so that most frames have a window.
                    Write(0x11, (byte)(random.Next(8) == 0 ? value : value | 0x10));
                    break;
                case 6:
                    Write(0x16, value);
                    break;
                case 8:
                    spans.ReleasesBus = dots.ReleasesBus = random.Next(4) == 0;
                    break;
                case 9:
                    // Mostly on or all off, for lines on which one ends or none is left.
                    Write(0x15, random.Next(3) == 0 ? (byte)0 : value);
                    break;
                case 10:
                    Write((2 * random.Next(8)) + 1, (byte)(spans.Line + random.Next(8)));
                    break;
                case 11:
                    register = 0x1E + random.Next(2);
                    spans.Read(register).Should().Be(dots.Read(register), $"${register:X2} on cycle {cycle}");
                    break;
                default:
                    Write(register, register == 0x15 && !sprites ? (byte)0 : value);
                    break;
            }
        }
    }

    private static string? Differs(VicII one, VicII other)
    {
        if (one.BusUnavailable != other.BusUnavailable) { return "BA"; }
        if (one.ProcessorOffBus != other.ProcessorOffBus) { return "AEC"; }
        if (one.InterruptRequested != other.InterruptRequested) { return "the interrupt"; }
        if (one.LastFetch != other.LastFetch) { return "the last fetch"; }
        if (one.Line != other.Line || one.Cycle != other.Cycle) { return "the beam"; }
        for (int register = 0x11; register < 0x20; register++)
        {
            if (one.Peek(register) != other.Peek(register)) { return $"${register:X2}"; }
        }

        // Once a line, the line before, as a write to a colour register reaches back a few dots.
        if (one.Cycle != 1) { return null; }

        int firstLine = one.Model == VicIIModel.Mos6569 ? 16 : 41;
        int row = (one.Line - 1 - firstLine + one.LinesPerFrame) % one.LinesPerFrame;
        if (row < one.Height && !SameDots(one, other, row)) { return "the line before"; }
        if (one.Line != 0) { return null; }

        // And every row once a frame.
        for (row = 0; row < one.Height; row++)
        {
            if (!SameDots(one, other, row)) { return $"row {row}"; }
        }

        return null;
    }

    private static bool SameDots(VicII one, VicII other, int row)
    {
        for (int x = 0; x < one.Width; x++)
        {
            if (one.ScannedColour(x, row) != other.ScannedColour(x, row)) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  On a bad line BA falls for cycles 12-54 and the chip takes the bus for cycles 15-54, and bad lines need DEN
    ///  set during line <c>$30</c> or the first cycle of line <c>$31</c>.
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

        // In the next frame DEN is set only after the first cycle of line $31, so it has no bad lines.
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

        // In the next, DEN reaches the chip in the first cycle of line $31, which still enables them.
        vic.Write(0x11, 0x0B);
        AdvanceTo(vic, 0x30, 63);
        vic.Write(0x11, 0x1B);
        while (vic.Line < 0xF8)
        {
            vic.Tick();
            stolen |= vic.BusUnavailable;
        }

        stolen.Should().BeTrue();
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
    ///  A bad line that begins late in a line, in idle state, turns display state on after its first cycle's g-access:
    ///  each g-access then reads the line buffer at VMLI and steps VC, and each c-access fills the next slot, so the
    ///  row's characters start where its first full g-access falls, shifted right. The first three c-accesses, before
    ///  the chip has the bus, read $FF, coloured from the processor's byte, which this memory gives as $FF: light grey.
    /// </summary>
    [TestMethod]
    public void LateBadLineShiftsTheRow()
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x0403] = 2;
        memory.Colours[3] = 7;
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

        // Cycle 30's g-access is idle; the c-access of cycle c fills slot c - 30, from VC c - 30, which the g-access of
        // cycle c + 1 draws at column c - 15.
        int[] columns = [.. Enumerable.Range(14, 5).Select(column => vic.ScannedColour(32 + (column * 8), 35))];
        columns.Should().Equal(6, 15, 15, 15, 7);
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
    ///  Leaving the invalid ECM and BMM mode by clearing BMM shows the new mode a dot sooner than clearing BMM alone
    ///  does, as modesplit's and vicii_reg_timing's references have it.
    /// </summary>
    [TestMethod]
    public void LeavingTheInvalidBitmapModeShowsTheNewModeADotSooner()
    {
        int FirstNewDot(byte before)
        {
            VicIITestMemory memory = new();
            Array.Fill(memory.Bytes, (byte)0xFF, 0x2000, 0x2000);
            Array.Fill(memory.Bytes, (byte)0x25, 0x0400, 0x400);
            Array.Fill(memory.Colours, (byte)7);
            VicII vic = new(memory, VicIIModel.Mos6569);
            vic.Write(0x11, before);
            vic.Write(0x16, 0x08);
            vic.Write(0x18, 0x1C);
            vic.Write(0x21, 6);
            Advance(vic, vic.CyclesPerFrame);
            AdvanceTo(vic, 0x3C, 30);
            vic.Write(0x11, 0x1B);
            AdvanceTo(vic, 0x3D, 1);

            // Text draws its set dots in colour RAM's 7; the bitmap in its matrix byte's 2, and the invalid mode black.
            return Enumerable.Range(0, 320).First(x => vic.ScannedColour(32 + x, 35 + 9) == 7);
        }

        int fromBitmap = FirstNewDot(0x3B);
        FirstNewDot(0x7B).Should().Be(fromBitmap - 1);
    }

    /// <summary>
    ///  A g-access in the cycle BMM sets while ECM clears still takes ECM's clearing of address bits 9 and 10, as
    ///  videomode-v's and modesplit's references have it; the next cycle's does not.
    /// </summary>
    [TestMethod]
    public void BitmapTurnedOnKeepsTheExtendedColourAddressACycle()
    {
        VicIITestMemory memory = new();
        Array.Fill(memory.Bytes, (byte)0xFF, 0x2000, 0x2000);
        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, 0x5B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x1C);
        Advance(vic, vic.CyclesPerFrame);

        // Line $3C is row 1's second line: column 24's matrix index is 64, so its bitmap byte is at $2201, $2001 with
        // ECM's mask.
        memory.Bytes[0x2201] = 0x55;
        memory.Bytes[0x2001] = 0xAA;
        memory.Bytes[0x2209] = 0x66;
        memory.Bytes[0x2009] = 0x99;
        AdvanceTo(vic, 0x3C, 39);
        vic.Write(0x11, 0x3B);
        AdvanceTo(vic, 0x3C, 40);
        vic.LastFetch.Should().Be(0xAA);
        AdvanceTo(vic, 0x3C, 41);
        vic.LastFetch.Should().Be(0x66);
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

    /// <summary>
    ///  Snapshot rendering preserves the legacy frame's bytes in every mode, including idle rows and both borders.
    /// </summary>
    /// <param name="model">The chip's visible frame geometry.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8)]
    [DataRow(VicIIModel.Mos6567R56A)]
    [DataRow(VicIIModel.Mos6569)]
    public void SnapshotRenderMatchesLegacyFrame(VicIIModel model)
    {
        VicIITestMemory memory = SnapshotMemory();
        VicII vic = new(memory, model);
        byte[] registers = new byte[0x40];
        byte[] actual = new byte[vic.Width * vic.Height * 4];
        byte[] scanned = new byte[actual.Length];
        vic.Write(0x11, 0x1B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x14);
        Advance(vic, vic.CyclesPerFrame * 2);
        vic.Render(scanned, scanned: true);
        byte lastFetch = vic.LastFetch;
        for (int mode = 0; mode < 8; mode++)
        {
            for (int variant = 0; variant < 4; variant++)
            {
                int vertical = variant == 1 ? 7 : variant == 2 ? 8 : 11;
                registers[0x11] = (byte)(((mode & 6) << 4) | (variant == 3 ? 0 : 0x10) | vertical);
                registers[0x16] = (byte)(((mode & 1) << 4) | (variant == 1 ? 7 : variant == 2 ? 11 : 8));
                registers[0x18] = variant == 2 ? (byte)0xF8 : (byte)0x14;
                for (int colour = 0; colour < 5; colour++) { registers[0x20 + colour] = (byte)(14 - (colour * 2)); }
                foreach (int register in new[] { 0x11, 0x16, 0x18, 0x20, 0x21, 0x22, 0x23, 0x24 })
                {
                    vic.Write(register, registers[register]);
                }

                actual.AsSpan().Fill(0xA5);
                vic.Render(actual, scanned: false);
                byte[] expected = new byte[actual.Length];
                LegacySnapshot(vic, memory, registers, expected);
                Assert.IsTrue(actual.AsSpan().SequenceEqual(expected), $"Model {model}, mode {mode}, variant {variant}");
            }
        }

        vic.Render(actual, scanned: true);
        Assert.IsTrue(actual.AsSpan().SequenceEqual(scanned), "Snapshot rendering must not replace the scanned frame.");
        Assert.AreEqual(vic.LinesPerFrame - 1, vic.Line);
        Assert.AreEqual(vic.CyclesPerLine, vic.Cycle);
        Assert.AreEqual(lastFetch, vic.LastFetch);
    }

    /// <summary>
    ///  Repeated renders into caller-owned storage allocate neither a frame nor character scratch arrays.
    /// </summary>
    [TestMethod]
    public void SnapshotRenderAllocatesNoManagedMemory()
    {
        const int Frames = 8;
        VicIITestMemory memory = SnapshotMemory();
        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, 0x1B);
        vic.Write(0x16, 0x0B);
        vic.Write(0x18, 0x14);
        byte[] pixels = new byte[vic.Width * vic.Height * 4];
        byte[] referencePixels = new byte[pixels.Length];
        byte[] registers = new byte[0x40];
        registers[0x11] = 0x1B;
        registers[0x16] = 0x0B;
        registers[0x18] = 0x14;
        LegacyFrames();
        OptimizedFrames();
        Assert.IsTrue(pixels.AsSpan().SequenceEqual(referencePixels));
        long legacyAllocated = Allocations.During(LegacyFrames);
        long allocated = Allocations.During(OptimizedFrames);
        Console.WriteLine($"VIC-II {vic.Model}: legacy {legacyAllocated / Frames} bytes/frame; optimized {allocated / Frames} bytes/frame.");
        Assert.IsTrue(legacyAllocated > (long)Frames * vic.Width * vic.Height);
        Assert.AreEqual(0L, allocated, "Eight warmed snapshot renders should allocate zero managed bytes.");
        Assert.IsTrue(pixels.AsSpan().SequenceEqual(referencePixels));
        Assert.AreEqual((byte)0xFF, pixels[^1]);

        void LegacyFrames()
        {
            for (int frame = 0; frame < Frames; frame++) { LegacySnapshot(vic, memory, registers, referencePixels); }
        }

        void OptimizedFrames()
        {
            for (int frame = 0; frame < Frames; frame++) { vic.Render(pixels, scanned: false); }
        }
    }

    private static VicIITestMemory SnapshotMemory()
    {
        VicIITestMemory memory = new();
        for (int index = 0; index < memory.Bytes.Length; index++)
        {
            memory.Bytes[index] = (byte)((index * 73) ^ (index >> 3) ^ (index >> 8));
        }

        for (int index = 0; index < memory.Colours.Length; index++) { memory.Colours[index] = (byte)(index * 11); }
        return memory;
    }

    // Independent scalar oracle for the pre-optimization indexed-frame renderer, not the chip's row helper.
    private static void LegacySnapshot(VicII vic, VicIITestMemory memory, byte[] registers, Span<byte> pixels)
    {
        byte[] frame = new byte[vic.Width * vic.Height];
        byte[] graphics = new byte[40];
        byte[] characters = new byte[40];
        byte[] colours = new byte[40];
        int firstLine = vic.Model == VicIIModel.Mos6569 ? 16 : 41;
        int mode = ((registers[0x11] >> 4) & 6) | ((registers[0x16] >> 4) & 1);
        int top = (registers[0x11] & 8) != 0 ? 51 : 55;
        int bottom = (registers[0x11] & 8) != 0 ? 251 : 247;
        int windowStart = (registers[0x16] & 8) != 0 ? 32 : 39;
        int windowEnd = (registers[0x16] & 8) != 0 ? 352 : 343;
        for (int row = 0; row < vic.Height; row++)
        {
            int line = (row + firstLine) % vic.LinesPerFrame;
            int y = line - 48 - (registers[0x11] & 7);
            bool border = (registers[0x11] & 0x10) == 0 || line < top || line >= bottom;
            if (!border)
            {
                bool shown = y is >= 0 and < 200;
                for (int column = 0; column < 40; column++)
                {
                    int vc = ((y >> 3) * 40) + column;
                    characters[column] = shown ? memory.Fetch(((registers[0x18] & 0xF0) << 6) | vc) : (byte)0;
                    colours[column] = shown ? (byte)(memory.FetchColour(vc) & 15) : (byte)0;
                    int address = !shown ? 0x3FFF : (mode & 2) != 0
                        ? ((registers[0x18] & 8) << 10) | (vc << 3) | (y & 7)
                        : ((registers[0x18] & 14) << 10) | (characters[column] << 3) | (y & 7);

                    graphics[column] = memory.Fetch((mode & 4) != 0 ? address & 0x39FF : address);
                }
            }

            for (int x = 0; x < vic.Width; x++)
            {
                byte colour = (byte)(registers[0x20] & 15);
                if (!border && x >= windowStart && x < windowEnd)
                {
                    int dot = x - 32 - (registers[0x16] & 7);
                    colour = mode > 4 ? (byte)0 : (byte)(registers[0x21] & 15);
                    if (dot >= 0)
                    {
                        byte character = characters[dot >> 3];
                        byte foreground = colours[dot >> 3];
                        byte data = graphics[dot >> 3];
                        bool set = (data & (0x80 >> (dot & 7))) != 0;
                        int pair = (data >> (6 - (dot & 6))) & 3;
                        colour = mode switch
                        {
                            0 => set ? foreground : (byte)(registers[0x21] & 15),
                            1 when (foreground & 8) == 0 => set ? (byte)(foreground & 7) : (byte)(registers[0x21] & 15),
                            1 => pair == 3 ? (byte)(foreground & 7) : (byte)(registers[0x21 + pair] & 15),
                            2 => set ? (byte)(character >> 4) : (byte)(character & 15),
                            3 => pair switch
                            {
                                0 => (byte)(registers[0x21] & 15),
                                1 => (byte)(character >> 4),
                                2 => (byte)(character & 15),
                                _ => foreground
                            },
                            4 => set ? foreground : (byte)(registers[0x21 + (character >> 6)] & 15),
                            _ => 0
                        };
                    }
                }

                frame[(row * vic.Width) + x] = colour;
            }
        }

        for (int index = 0; index < frame.Length; index++)
        {
            uint rgb = VicII.Rgb(frame[index]);
            pixels[index * 4] = (byte)(rgb >> 16);
            pixels[(index * 4) + 1] = (byte)(rgb >> 8);
            pixels[(index * 4) + 2] = (byte)rgb;
            pixels[(index * 4) + 3] = 0xFF;
        }
    }

    /// <summary>
    ///  In 2 MHz mode a bad line's c-accesses take their colour from the processor's byte and the character from the
    ///  chip's own bus: $FF, or the byte the processor read from or wrote to a register in the cycle. The '@' in the
    ///  photographs of real 128s that come with VICE's 2mhztest program is the 0 it writes to $D030.
    /// </summary>
    [TestMethod]
    public void TwoMegahertzCharactersAreTheRegisterBus()
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x1000 + (0x42 * 8) + 1] = 0xF0;
        memory.Bytes[0x1000 + (0xFF * 8) + 1] = 0x0F;
        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, 0x1B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x14);
        vic.Write(0x21, 6);
        AdvanceTo(vic, 51, 1);
        vic.ReleasesBus = true;
        AdvanceTo(vic, 51, 20);
        vic.TakeRegisterBus(0x42);
        vic.TakeSecondHalf(0xA5);
        vic.Tick();
        vic.TakeSecondHalf(0xA7);
        vic.ReleasesBus = false;
        AdvanceTo(vic, 53, 1);
        for (int dot = 0; dot < 8; dot++)
        {
            vic.ScannedColour(32 + (8 * 5) + dot, 52 - 16).Should().Be(dot < 4 ? 5 : 6);
            vic.ScannedColour(32 + (8 * 6) + dot, 52 - 16).Should().Be(dot < 4 ? 6 : 7);
        }
    }

    /// <summary>
    ///  A bad line that the processor's write ends in a c-access's cycle still has that access, and one that its write
    ///  begins has none before the next cycle.
    /// </summary>
    [TestMethod]
    public void TwoMegahertzBadLineIsTheCyclesOwn()
    {
        VicIITestMemory memory = new();
        memory.Bytes.AsSpan(0x1000, 0x800).Fill(0xFF);
        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, 0x1B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x14);
        AdvanceTo(vic, 51, 1);
        vic.ReleasesBus = true;
        AdvanceTo(vic, 51, 20);
        vic.Write(0x11, 0x1C);
        vic.TakeSecondHalf(0xA5);
        vic.Tick();
        vic.Write(0x11, 0x1B);
        vic.TakeSecondHalf(0xA7);
        vic.ReleasesBus = false;
        vic.Write(0x11, 0x1C);
        AdvanceTo(vic, 52, 1);
        vic.Write(0x11, 0x1D);
        AdvanceTo(vic, 53, 1);
        vic.ScannedColour(32 + (8 * 5), 52 - 16).Should().Be(5, "the access had begun");
        vic.ScannedColour(32 + (8 * 6), 52 - 16).Should().Be(0, "no access had begun");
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
