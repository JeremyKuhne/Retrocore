// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST's video: the GLUE's lines and frames, the borders that mode changes open, the interrupts, and the
///  Shifter's pixels.
/// </summary>
[TestClass]
public class StVideoTests
{
    private const uint SyncMode = 0xFF_820A;
    private const uint Resolution = 0xFF_8260;
    private const uint Palette = 0xFF_8240;
    private const uint Screen = 0x1_0000;
    private const int FiftyHertz = 2;
    private const int ColorWidth = 832;

    // The picture's line and column of the display's first pixel.
    private const int TopLine = 76;
    private const int LeftColumn = 96;

    /// <summary>
    ///  A permanent color frequency switch changes scanline length immediately, but the line count next frame.
    /// </summary>
    /// <param name="sync">The frequency before the switch.</param>
    /// <param name="mixedClocks">The length of the frame with scanlines in both modes.</param>
    [TestMethod]
    [DataRow(FiftyHertz, 159808)]
    [DataRow(0, 133852)]
    public void ColorFrameRetainsLineCountDuringAStandardSwitch(int sync, int mixedClocks)
    {
        foreach (StModel model in StModel.All)
        {
            StBus bus = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Color);
            bus.WriteByte(SyncMode, sync);
            bus.RunToBeam(0);
            ulong start = bus.Glue.LineStart;
            bus.RunToBeam(200, 240);
            bus.WriteByte(SyncMode, sync ^ FiftyHertz);
            Assert.AreEqual(sync == FiftyHertz ? 160256 : 133604, bus.Glue.FrameClocks, model.Id);
            bus.RunToBeam(0);
            Assert.AreEqual((ulong)mixedClocks, bus.Glue.LineStart - start, model.Id);
            start = bus.Glue.LineStart;
            bus.RunToBeam(0);
            Assert.AreEqual(sync == FiftyHertz ? 133604UL : 160256UL, bus.Glue.LineStart - start, model.Id);
        }
    }

    /// <summary>
    ///  The bottom-border field-count probe restores the mode on line zero, on either side of the sampled standard.
    /// </summary>
    /// <param name="sync">The frequency outside the pulse.</param>
    /// <param name="lastLine">The last line of the unmodified frame.</param>
    /// <param name="restore">The board clock at which the write restores the mode on line zero.</param>
    /// <param name="expected">The nominal length of the frame after the pulse.</param>
    [TestMethod]
    [DataRow(FiftyHertz, 312, 72, 160256)]
    [DataRow(FiftyHertz, 312, 76, 133604)]
    [DataRow(0, 262, 72, 133604)]
    [DataRow(0, 262, 76, 160256)]
    public void BottomBorderFieldCountDependsOnTheLineZeroRestore(int sync, int lastLine, int restore, int expected)
    {
        StBus bus = InMode(sync, 0);
        bus.RunToBeam(lastLine, 464);
        bus.WriteByte(SyncMode, sync ^ FiftyHertz);
        bus.RunToBeam(0, 60);
        ulong start = bus.Glue.LineStart;
        bus.RunTo(start + (uint)restore);
        bus.WriteByte(SyncMode, sync);
        bus.RunTo(start + 80);
        Assert.AreEqual(expected, bus.Glue.FrameClocks);
    }

    /// <summary>
    ///  The GST MCU chooses the frame's line count in the same slot as line one's width, not on line zero.
    /// </summary>
    /// <param name="id">The board model.</param>
    /// <param name="sync">The frequency outside the pulse.</param>
    /// <param name="restore">The CPU bus-cycle start on line one, not the next video slot.</param>
    /// <param name="expected">The nominal length of the frame after the pulse.</param>
    [TestMethod]
    [DataRow("atariste", FiftyHertz, 48, 160256)]
    [DataRow("atariste", FiftyHertz, 52, 160256)]
    [DataRow("atariste", FiftyHertz, 56, 133604)]
    [DataRow("megaste", 0, 48, 133604)]
    [DataRow("megaste", 0, 52, 133604)]
    [DataRow("megaste", 0, 56, 160256)]
    public void SteFrameStandardDependsOnTheLineOneRestore(string id, int sync, int restore, int expected)
    {
        StModel model = StModel.All.Single(candidate => candidate.Id == id);
        StBus bus = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Color);
        bus.WriteByte(SyncMode, sync);
        bus.RunToBeam(1, 60);
        bus.RunToBeam(0, 72);
        bus.WriteByte(SyncMode, sync ^ FiftyHertz);
        bus.RunToBeam(0, 80);

        int previous = sync == FiftyHertz ? 160256 : 133604;
        Assert.AreEqual(previous, bus.Glue.FrameClocks);
        ulong lineOne = bus.Glue.LineStart + (uint)bus.Glue.LineClocks;
        Assert.AreEqual(lineOne, bus.Glue.NextInterrupt(edges: false), "do not plan past the new comparison");

        bus.RunTo(lineOne + (uint)restore);
        bus.WriteByte(SyncMode, sync);
        bus.RunToBeam(1, 64);
        Assert.AreEqual(expected, bus.Glue.FrameClocks);
    }

    /// <summary>
    ///  With the horizontal interrupt left waiting, the next thing the board plans for is the start of the frame that
    ///  the sampled standard gives, not the one the mode has now.
    /// </summary>
    /// <param name="sync">The frequency before the switch.</param>
    /// <param name="lines">The lines of its frame.</param>
    /// <param name="switched">The clocks of a line after the switch.</param>
    [TestMethod]
    [DataRow(FiftyHertz, 313, 508)]
    [DataRow(0, 263, 512)]
    public void ThePlannedFrameStartKeepsTheSampledLines(int sync, int lines, int switched)
    {
        StBus bus = InMode(sync, 0);
        bus.RunToBeam(200, 240);
        bus.WriteByte(SyncMode, sync ^ FiftyHertz);
        bus.RunToBeam(201, 100);
        bus.Glue.HorizontalInterrupt.Should().BeTrue();
        ulong planned = bus.Glue.NextInterrupt(edges: false);
        planned.Should().Be(bus.Glue.LineStart + (ulong)((lines - 201) * switched));
        bus.RunToBeam(0);
        bus.Glue.LineStart.Should().Be(planned);
    }

    /// <summary>
    ///  The standard is sampled in a monochrome frame too, for the lines a color mode chosen within it has. That is the
    ///  model's step.
    /// </summary>
    [TestMethod]
    public void AMonochromeFrameSamplesTheColorStandard()
    {
        StBus bus = InMode(0, 2);
        bus.RunToBeam(400, 100);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(0);
        bus.RunToBeam(100, 100);
        bus.WriteByte(SyncMode, 0);
        bus.WriteByte(Resolution, 0);
        bus.Glue.FrameClocks.Should().Be(512 * 313);
        bus.RunToBeam(312, 100);
        bus.Glue.Line.Should().Be(312);
    }

    /// <summary>
    ///  With the bottom border open, a switch to 60 Hz for good in the last lines leaves the vertical sync undisplayed.
    /// </summary>
    [TestMethod]
    public void AnOpenBottomEndsAtTheFramesOwnSync()
    {
        StBus bus = InMode(FiftyHertz, 0);
        bus.RunToBeam(262, 476);
        bus.WriteByte(SyncMode, 0);
        bus.RunToBeam(263, 0);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(280, 100);
        bus.WriteByte(SyncMode, 0);
        bus.RunToBeam(309, 100);
        bus.Glue.DisplayEnabled.Should().BeTrue();
        bus.RunToBeam(310, 100);
        bus.Glue.DisplayEnabled.Should().BeFalse();
    }

    /// <summary>
    ///  A 60 Hz pulse over line 259's vertical comparison isn't the end of a 50 Hz frame's display.
    /// </summary>
    [TestMethod]
    public void AnNtscPulseDoesNotEndThePalDisplay()
    {
        StBus bus = InMode(FiftyHertz, 0);
        bus.RunToBeam(259, 484);
        bus.WriteByte(SyncMode, 0);
        bus.RunToBeam(260, 12);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(262, 100);
        bus.Glue.DisplayEnabled.Should().BeTrue();
    }

    /// <summary>
    ///  A 50 Hz frame that a 60 Hz pulse goes into is drawn as a 50 Hz one.
    /// </summary>
    [TestMethod]
    public void ThePictureHasTheFramesStandard()
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        WriteLine(bus, 0x8000, 0, 0, 0);
        bus.RunToBeam(312, 400);
        bus.WriteByte(SyncMode, 0);
        bus.RunToBeam(0, 40);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(1, 4);
        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        At(picture, LeftColumn - 1, 0).Should().Be(Rgba(0));
        At(picture, LeftColumn, 0).Should().Be(Rgba(1));
    }

    /// <summary>
    ///  The NTSC pulse can extend past the next line's horizontal decision without ending the PAL frame.
    /// </summary>
    [TestMethod]
    public void OpenPalBottomSurvivesLateSyncRestore()
    {
        StBus bus = InMode(FiftyHertz, 0);
        ulong start = bus.Glue.LineStart;
        bus.RunToBeam(262, 476);
        bus.WriteByte(SyncMode, 0);
        bus.RunToBeam(263, 68);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunTo(start + (264 * 512) - 4 + 56);
        Assert.AreEqual(264, bus.Glue.Line);
        Assert.IsTrue(bus.Glue.DisplayEnabled);
        bus.RunToBeam(0);
        Assert.AreEqual(160252UL, bus.Glue.LineStart - start);
    }

    /// <summary>
    ///  Each mode's line and frame, and the memory the display reads in a frame: 32,000 bytes.
    /// </summary>
    /// <param name="sync">The sync mode.</param>
    /// <param name="resolution">The resolution.</param>
    /// <param name="line">The clocks in a line.</param>
    /// <param name="lines">The lines in a frame.</param>
    /// <param name="first">The display's first line.</param>
    [TestMethod]
    [DataRow(0, 0, 508, 263, 34)]
    [DataRow(0, 1, 508, 263, 34)]
    [DataRow(FiftyHertz, 0, 512, 313, 63)]
    [DataRow(0, 2, 224, 501, 34)]
    [DataRow(FiftyHertz, 2, 224, 501, 34)]
    public void FramesAreTimed(int sync, int resolution, int line, int lines, int first)
    {
        StBus bus = InMode(sync, resolution);
        ulong start = bus.Glue.LineStart;
        bus.RunToBeam(1);
        bus.Glue.LineStart.Should().Be(start + (ulong)line);
        bus.RunToBeam(first);
        bus.MemoryController.VideoAddress.Should().Be(Screen);
        bus.RunToBeam(first + 1);
        int bytes = resolution == 2 ? 80 : 160;
        bus.MemoryController.VideoAddress.Should().Be(Screen + (uint)bytes);
        bus.RunToBeam(lines - 1);
        bus.MemoryController.VideoAddress.Should().Be(Screen + 32_000);
        bus.RunToBeam(0);
        bus.Glue.LineStart.Should().Be(start + (ulong)(line * lines));
        bus.Shifter.CyclesPerFrame.Should().Be(line * lines);
    }

    /// <summary>
    ///  The fetch counter delay used by Cuddly, Spectrum 512 and WSDETECT holds at both ends of the display line.
    /// </summary>
    /// <param name="sync">The frequency select.</param>
    /// <param name="resolution">The Shifter mode.</param>
    /// <param name="line">The first display line.</param>
    /// <param name="start">The first fetch's clock.</param>
    /// <param name="end">The first clock after the fetches.</param>
    /// <param name="bytes">The bytes fetched in a full row.</param>
    [TestMethod]
    [DataRow(0, 0, 34, 52, 372, 160)]
    [DataRow(FiftyHertz, 0, 63, 56, 376, 160)]
    [DataRow(0, 2, 34, 4, 164, 80)]
    public void SpectrumAndWsDetectReadTheVideoCounterAfterFetches(int sync, int resolution, int line, int start, int end, int bytes)
    {
        StBus bus = InMode(sync, resolution);
        bus.RunToBeam(line, start + 4);
        bus.MemoryController.VideoAddress.Should().Be(Screen + 2);
        bus.ReadByte(0xFF_8209).Should().Be(0);
        bus.RunToBeam(line, start + 12);
        bus.MemoryController.VideoAddress.Should().Be(Screen + 6);
        bus.ReadByte(0xFF_8209).Should().Be(2);
        bus.RunToBeam(line, end + 4);
        bus.MemoryController.VideoAddress.Should().Be(Screen + (uint)bytes);
        bus.ReadByte(0xFF_8209).Should().Be(bytes - 2);
        bus.RunToBeam(line, end + 8);
        bus.ReadByte(0xFF_8209).Should().Be(bytes);

        bus.WriteByte(0xFF_8201, 0x02);
        bus.RunToBeam(0, 4);
        bus.ReadByte(0xFF_8205).Should().Be(2);
        bus.ReadByte(0xFF_8207).Should().Be(0);
        bus.ReadByte(0xFF_8209).Should().Be(0);
    }

    /// <summary>
    ///  STE preload words and line offset reach the CPU late, even when the CPU writes the counter.
    /// </summary>
    [TestMethod]
    public void SteCounterFollowsScrollAndOffset()
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(0xFF_8201, 1);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.WriteByte(0xFF_8265, 1);
        bus.WriteByte(0xFF_820F, 3);
        bus.RunToBeam(0, 4);
        bus.RunToBeam(63, 44);
        bus.MemoryController.VideoAddress.Should().Be(Screen + 2);
        bus.ReadByte(0xFF_8209).Should().Be(0);
        bus.RunToBeam(63, 52);
        bus.ReadByte(0xFF_8209).Should().Be(2);

        bus.WriteByte(0xFF_8207, 0xFE);
        bus.WriteByte(0xFF_8209, 0xFE);
        bus.ReadByte(0xFF_8207).Should().Be(0xFE);
        bus.ReadByte(0xFF_8209).Should().Be(0xFE);
        bus.RunToBeam(63, 56);
        bus.MemoryController.VideoAddress.Should().Be(0x1_FF04);
        bus.ReadByte(0xFF_8207).Should().Be(0xFF);
        bus.ReadByte(0xFF_8209).Should().Be(0);
        bus.RunToBeam(63, 380);
        uint after = bus.MemoryController.VideoAddress;
        bus.WriteByte(0xFF_820F, 12);
        bus.ReadByte(0xFF_8209).Should().Be((int)((after - 8) & 0xFF));
        bus.RunToBeam(63, 384);
        bus.ReadByte(0xFF_8209).Should().Be((int)((after - 6) & 0xFF));
        bus.RunToBeam(63, 388);
        bus.ReadByte(0xFF_8209).Should().Be((byte)after);
    }

    /// <summary>
    ///  Replacing the high byte must not reveal a carry from fetches still pending in the CPU-visible counter.
    /// </summary>
    [TestMethod]
    public void SteCounterHighByteWriteKeepsTheVisibleLowBytes()
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(0xFF_8201, 1);
        bus.WriteByte(0xFF_8203, 0xFE);
        bus.WriteByte(0xFF_820D, 0xFC);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(0, 4);
        bus.RunToBeam(63, 64);
        bus.MemoryController.VideoAddress.Should().Be(0x1_FF00);

        bus.WriteByte(0xFF_8205, 2);
        bus.ReadByte(0xFF_8205).Should().Be(2);
        bus.ReadByte(0xFF_8207).Should().Be(0xFE);
        bus.ReadByte(0xFF_8209).Should().Be(0xFC);
        bus.MemoryController.VideoAddress.Should().Be(0x2_FF00);
        bus.RunToBeam(63, 72);
        bus.ReadByte(0xFF_8207).Should().Be(0xFF);
        bus.ReadByte(0xFF_8209).Should().Be(0);
    }

    /// <summary>
    ///  A low-byte write at the end of display retains both pending fetches and the end-of-line advance.
    /// </summary>
    /// <param name="slot">The first slot not yet run.</param>
    /// <param name="at384">The visible low byte at slot 384.</param>
    /// <param name="at388">The final low byte after the offset arrives.</param>
    [TestMethod]
    [DataRow(376, 0x44, 0x4A)]
    [DataRow(380, 0x42, 0x48)]
    public void SteCounterLowByteWriteKeepsTheLineOffset(int slot, int at384, int at388)
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(0xFF_8201, 1);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.WriteByte(0xFF_820F, 3);
        bus.RunToBeam(0, 4);
        bus.RunToBeam(63, slot);

        bus.WriteByte(0xFF_8209, 0x41);
        bus.ReadByte(0xFF_8209).Should().Be(0x40);
        bus.RunToBeam(63, 384);
        bus.ReadByte(0xFF_8209).Should().Be(at384);
        bus.RunToBeam(63, 388);
        bus.ReadByte(0xFF_8209).Should().Be(at388);
    }

    /// <summary>
    ///  A brief 60 Hz pulse at the start of a PAL line does not move the line's pixels.
    /// </summary>
    [TestMethod]
    public void ColorLinesShareTheFrameOrigin()
    {
        StBus bus = InMode(FiftyHertz, 0);
        bus.MemoryController.Ram.Fill(0xFF);
        bus.WriteWord(Palette, 0);
        bus.WriteWord(Palette + 30, 0x777);

        const int Line = 100;
        bus.RunToBeam(Line - 1, 508);
        bus.WriteByte(SyncMode, 0);
        bus.RunToBeam(Line, 12);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(0, 4);

        uint[] picture = Picture(bus, scanned: true);
        int row = 2 * (Line - 63);
        At(picture, LeftColumn - 1, row).Should().Be(0xFF00_0000);
        At(picture, LeftColumn, row).Should().Be(0xFFFF_FFFF);
        At(picture, LeftColumn + 639, row).Should().Be(0xFFFF_FFFF);
        At(picture, LeftColumn + 640, row).Should().Be(0xFF00_0000);
    }

    /// <summary>
    ///  An opened border moves the fetches, not the delay of the readable address.
    /// </summary>
    [TestMethod]
    public void CounterFollowsAnOpenedBorder()
    {
        StBus bus = InMode(FiftyHertz, 0);
        bus.RunToBeam(99, 508);
        bus.WriteByte(Resolution, 2);
        bus.RunToBeam(100, 8);
        uint start = bus.MemoryController.VideoAddress - 2;
        bus.ReadByte(0xFF_8209).Should().Be((byte)start);
        bus.WriteByte(Resolution, 0);
        bus.RunToBeam(100, 16);
        bus.ReadByte(0xFF_8209).Should().Be((byte)(start + 2));
    }

    /// <summary>
    ///  The two-slot window can include fetches on either side of a line boundary.
    /// </summary>
    [TestMethod]
    public void CounterFollowsFetchesAcrossAnOpenLineEnd()
    {
        StBus bus = StBoard.CreateSte(StMonitor.Monochrome);
        bus.WriteByte(0xFF_8201, 1);
        bus.WriteByte(Resolution, 2);
        bus.WriteByte(0xFF_8265, 1);
        bus.WriteByte(0xFF_820F, 3);
        bus.RunToBeam(0, 4);
        bus.RunToBeam(34, 100);
        bus.WriteByte(Resolution, 0);
        bus.RunToBeam(34, 180);
        bus.WriteByte(Resolution, 2);
        bus.RunToBeam(34, 220);
        uint beforeTail = bus.MemoryController.VideoAddress;

        bus.RunToBeam(35, 4);
        bus.MemoryController.VideoAddress.Should().Be(beforeTail + 10);
        bus.ReadByte(0xFF_8209).Should().Be((byte)beforeTail);
        bus.RunToBeam(35, 8);
        bus.ReadByte(0xFF_8209).Should().Be((byte)(beforeTail + 2));
        bus.RunToBeam(35, 12);
        bus.ReadByte(0xFF_8209).Should().Be((byte)(beforeTail + 10));
    }

    /// <summary>
    ///  The MOLZ pulse arms the STE's preload at clock 0, and the original ST's pulse starts its display at clock 4.
    /// </summary>
    /// <param name="id">The board's model.</param>
    /// <param name="early">Bytes fetched when only the STE's clock-0 comparison sees high resolution.</param>
    /// <param name="late">Bytes fetched when only the ST's clock-4 comparison sees high resolution.</param>
    [TestMethod]
    [DataRow("atarist", 204, 186)]
    [DataRow("megast", 204, 186)]
    [DataRow("stacy", 204, 186)]
    [DataRow("atariste", 224, 160)]
    [DataRow("megaste", 224, 160)]
    public void MoreOrLessZeroPreloadsTheLeftBorderAtLineStart(string id, int early, int late)
    {
        StModel model = StModel.All.Single(candidate => candidate.Id == id);
        StBus bus = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize]);
        bus.WriteByte(0xFF_8201, 1);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(0, 4);
        bus.RunToBeam(99, 504);
        uint start = bus.MemoryController.VideoAddress;
        bus.WriteByte(Resolution, 2);
        bus.RunToBeam(100, 4);
        bus.WriteByte(Resolution, 0);
        bus.RunToBeam(100, 376);
        bus.WriteByte(SyncMode, 0);
        bus.RunToBeam(100, 388);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(101);
        bus.MemoryController.VideoAddress.Should().Be(start + (uint)early);

        start = bus.MemoryController.VideoAddress;
        bus.RunToBeam(101, 4);
        bus.WriteByte(Resolution, 2);
        bus.RunToBeam(101, 12);
        bus.WriteByte(Resolution, 0);
        bus.RunToBeam(102);
        bus.MemoryController.VideoAddress.Should().Be(start + (uint)late);
    }

    /// <summary>
    ///  Fullast Vinner 2 and Soul Surfer retain the fetch request with zero displacement. A high-resolution pulse
    ///  across clock zero and an open right border fetch 232 bytes, the stride of the pictures in both guests' RAM.
    ///  Keeping displacement instead of clearing it uses the usual one-slot monochrome lead, not the new preload.
    /// </summary>
    /// <param name="displacement">The pixel displacement with the fetch request still set.</param>
    /// <param name="leadSlots">The expected number of fetch slots before pixels are shown.</param>
    [TestMethod]
    [DataRow(0, 0)]
    [DataRow(1, 1)]
    public void FullastVinner2AndSoulSurferFetchFromClockZero(int displacement, int leadSlots)
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(0xFF_8201, 1);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(99, 280);
        bus.WriteWord(0xFF_8264, 1);
        bus.RunToBeam(99, 300);
        bus.WriteByte(0xFF_8264, (byte)displacement);
        bus.RunToBeam(99, 508);
        bus.WriteByte(Resolution, 2);

        bus.RunToBeam(100);
        uint start = bus.MemoryController.VideoAddress;
        bus.RunToBeam(100, 4);
        bus.Glue.DisplayEnabled.Should().BeTrue();
        bus.Glue.LeadSlots.Should().Be(leadSlots);
        bus.MemoryController.VideoAddress.Should().Be(start + 2);
        bus.WriteWord(Resolution, 2);
        bus.RunToBeam(100, 376);
        bus.WriteWord(SyncMode, 2);
        bus.RunToBeam(100, 384);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(100, 468);
        bus.Glue.DisplayEnabled.Should().BeFalse();
        bus.MemoryController.VideoAddress.Should().Be(start + 232);
    }

    /// <summary>
    ///  Changing a mode around the clock where the GLUE looks at it opens a border or moves its edge by a word, and the
    ///  line reads as many bytes as the ST's programmers count.
    /// </summary>
    /// <param name="register">The register changed.</param>
    /// <param name="value">What it is changed to.</param>
    /// <param name="from">The clock in the line it changes at.</param>
    /// <param name="to">The clock it changes back at.</param>
    /// <param name="bytes">The bytes the line reads.</param>
    [TestMethod]
    [DataRow(Resolution, 2, 4, 12, 186)]
    [DataRow(SyncMode, 0, 376, 384, 204)]
    [DataRow(SyncMode, 0, 52, 56, 162)]
    [DataRow(SyncMode, 0, 372, 376, 158)]
    public void ModeChangesMoveTheBorders(uint register, int value, int from, int to, int bytes)
    {
        StBus bus = InMode(FiftyHertz, 0);
        bus.RunToBeam(100);
        uint start = bus.MemoryController.VideoAddress;
        ulong lineStart = bus.Glue.LineStart;
        bus.RunToBeam(100, from);
        bus.WriteByte(register, value);
        bus.RunToBeam(100, to);
        bus.WriteByte(register, register == SyncMode ? FiftyHertz : 0);
        bus.RunToBeam(101);
        bus.MemoryController.VideoAddress.Should().Be(start + (uint)bytes);
        bus.Glue.LineStart.Should().Be(lineStart + 512);
    }

    /// <summary>
    ///  A frequency pulse across the previous line's vertical comparison opens a border even if PAL is restored
    ///  before HBL, as in Cuddly Demos' top-border probe.
    /// </summary>
    [TestMethod]
    public void ModeChangesOpenTheTopAndBottom()
    {
        StBus bus = InMode(FiftyHertz, 0);
        SwitchAt(34);
        bus.RunToBeam(263);
        bus.MemoryController.VideoAddress.Should().Be(Screen + (229 * 160));

        bus = InMode(FiftyHertz, 0);
        SwitchAt(263);
        bus.RunToBeam(312);
        bus.MemoryController.VideoAddress.Should().Be(Screen + (247 * 160));

        void SwitchAt(int line)
        {
            bus.RunToBeam(line - 1, 420);
            bus.WriteByte(SyncMode, 0);
            bus.RunToBeam(line - 1, 508);
            bus.WriteByte(SyncMode, FiftyHertz);
        }
    }

    /// <summary>
    ///  A frequency pulse visible at HBL but starting after the vertical comparison doesn't open the top.
    /// </summary>
    [TestMethod]
    public void VerticalGateIsAlreadyLatchedAtHorizontalBlank()
    {
        StBus bus = InMode(FiftyHertz, 0);
        bus.RunToBeam(33, 508);
        bus.WriteByte(SyncMode, 0);
        bus.RunToBeam(34, 8);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(35);
        bus.MemoryController.VideoAddress.Should().Be(Screen);
    }

    /// <summary>
    ///  Line start asks for level 2 and vertical sync asks for level 4, until each is acknowledged.
    /// </summary>
    [TestMethod]
    public void BlankingInterrupts()
    {
        StBus bus = InMode(0, 0);
        bus.RunToBeam(0, 60);
        bus.Glue.Acknowledge(4);
        bus.Glue.Acknowledge(2);
        bus.InterruptLevel.Should().Be(0);
        bus.RunToBeam(1, 4);
        bus.InterruptLevel.Should().Be(2);
        bus.InterruptClock.Should().Be(bus.Glue.LineStart);
        bus.Glue.Acknowledge(2);
        bus.InterruptLevel.Should().Be(0);
        bus.RunToBeam(0, 60);
        bus.InterruptLevel.Should().Be(4);
        bus.Glue.Acknowledge(4);
        bus.InterruptLevel.Should().Be(2);
    }

    /// <summary>
    ///  A line cut to a monochrome one's length ends with the display on, and timer B still counts it.
    /// </summary>
    [TestMethod]
    public void TimerBCountsALineCutShort()
    {
        const uint TimerBData = 0xFF_FA21;
        StBus bus = InMode(0, 0);
        bus.RunToBeam(100, 56);
        bus.WriteByte(TimerBData, 5);
        bus.WriteByte(0xFF_FA1B, 8);
        ulong start = bus.Glue.LineStart;
        bus.WriteByte(Resolution, 2);
        bus.RunToBeam(100, 60);
        bus.WriteByte(Resolution, 0);
        bus.Glue.DisplayEnabled.Should().BeTrue();
        bus.RunToBeam(101);
        bus.Glue.LineStart.Should().Be(start + 224);
        bus.Mfp.TimerBInput.Should().BeTrue();
        bus.RunTo(bus.Glue.LineStart + 17);
        bus.Mfp.TimerBInput.Should().BeFalse();
        bus.ReadByte(TimerBData).Should().Be(4);
    }

    /// <summary>
    ///  Low resolution's four planes and medium's two choose the palette's colors, inside a border of color 0.
    /// </summary>
    [TestMethod]
    public void ColorPlanes()
    {
        // In low resolution, four planes: color 5 on the left and 8 on the right. In medium, two planes twice: 1 on the
        // left of each, and 2 on the right of the second.
        StBus bus = InMode(0, 0);
        WriteLine(bus, 0x8000, 0x0000, 0x8000, 0x0001);
        SetColors(bus);
        uint[] low = Scan(bus);
        At(low, LeftColumn, 0).Should().Be(Rgba(5));
        At(low, LeftColumn + 1, 1).Should().Be(Rgba(5), "a pixel is two wide and two high");
        At(low, LeftColumn + 2, 0).Should().Be(Rgba(0));
        At(low, LeftColumn + 30, 0).Should().Be(Rgba(8));
        At(low, LeftColumn - 1, 0).Should().Be(Rgba(0));
        At(low, 0, 0).Should().Be(Rgba(0));

        // At 60 Hz the picture's first lines are blank.
        low[0].Should().Be(0xFF00_0000);

        bus.WriteByte(Resolution, 1);
        uint[] medium = Scan(bus);

        // Medium starts four dots later (see StShifter.Reload.cs).
        At(medium, LeftColumn + 3, 0).Should().Be(Rgba(0));
        At(medium, LeftColumn + 4, 0).Should().Be(Rgba(1));
        At(medium, LeftColumn + 5, 0).Should().Be(Rgba(0));
        At(medium, LeftColumn + 20, 0).Should().Be(Rgba(1));
        At(medium, LeftColumn + 35, 0).Should().Be(Rgba(2));

        // The picture memory has now is the same.
        uint[] now = Picture(bus, scanned: false);
        now.AsSpan(TopLine * ColorWidth, 200 * ColorWidth).SequenceEqual(
            medium.AsSpan(TopLine * ColorWidth, 200 * ColorWidth)).Should().BeTrue();
    }

    /// <summary>
    ///  A quiet run of the medium desktop's planar display reads the same words, in order, as individually clocked
    ///  slots, without fetching a word before a RAM write or moving a palette change.
    /// </summary>
    [TestMethod]
    public void MediumDesktopFetchesAndPaletteMatchAcrossQuietRuns()
    {
        uint[] eager = Draw(batch: false);
        uint[] batched = Draw(batch: true);
        batched.AsSpan().SequenceEqual(eager).Should().BeTrue();

        static uint[] Draw(bool batch)
        {
            StBus bus = InMode(FiftyHertz, 1);
            WriteLine(bus, 0x8000, 0, 0x2000, 1, 0xFFFF, 0, 0x8000, 0x8000);
            SetColors(bus);
            bus.RunToBeam(63, 48);
            Advance(70);
            bus.WriteWord(Screen + 10, 0x00FF);
            Advance(96);
            bus.WriteWord(Palette + 2, 0x007);
            Advance(512);
            return Scan(bus);

            void Advance(int position)
            {
                ulong until = bus.Glue.LineStart + (uint)position;
                if (!batch)
                {
                    while (bus.Glue.NextSlot < until) { bus.RunTo(bus.Glue.NextSlot); }
                }

                bus.RunTo(until);
            }
        }
    }

    /// <summary>
    ///  The lines of a 50 Hz picture that a 60 Hz one hasn't are black after a change to 60 Hz.
    /// </summary>
    [TestMethod]
    public void NothingIsLeftOfTheLastMode()
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        uint[] picture = Scan(bus);
        (picture[0], picture[^1]).Should().Be((Rgba(0), Rgba(0)));
        bus.WriteByte(SyncMode, 0);

        // The frame the change came in is still a 50 Hz one.
        Scan(bus);
        picture = Scan(bus);
        (picture[0], picture[^1]).Should().Be((0xFF00_0000, 0xFF00_0000));
        At(picture, LeftColumn, 0).Should().Be(Rgba(0));
    }

    /// <summary>
    ///  A color changed in the middle of a line changes the rest of the line.
    /// </summary>
    [TestMethod]
    public void PaletteChangesWithinALine()
    {
        StBus bus = InMode(0, 0);
        SetColors(bus);
        bus.RunToBeam(0);
        bus.RunToBeam(34, 52 + 28 + 160);
        bus.WriteWord(Palette, 0x007);
        bus.RunToBeam(35);
        bus.WriteWord(Palette, Color(0));
        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        At(picture, LeftColumn + 321, 0).Should().Be(Rgba(0));
        At(picture, LeftColumn + 322, 0).Should().Be(0xFFFF_0000);
        At(picture, LeftColumn + 322, 2).Should().Be(Rgba(0));
    }

    /// <summary>
    ///  Cuddly's next-line palette comes from a falling-edge Timer B interrupt. Replay the measured 516-clock
    ///  scroller-handler path with a single store: the old indices at the right edge must still be black.
    /// </summary>
    [TestMethod]
    public void CuddlyTimerBPaletteMissesTheOldRightEdge()
    {
        StBus bus = InMode(FiftyHertz, 0);
        bus.WriteWord(Palette, 0);
        bus.RunToBeam(239, 300);
        bus.WriteByte(0xFF_FA07, 1);
        bus.WriteByte(0xFF_FA13, 1);
        bus.WriteByte(0xFF_FA21, 1);
        bus.WriteByte(0xFF_FA1B, 8);

        ulong request = bus.Glue.LineStart + 376;
        ulong limit = request + 32;
        while (request < limit)
        {
            bus.RunTo(request);
            if (bus.InterruptLevel == 6) { break; }
            request++;
        }

        bus.InterruptLevel.Should().Be(6);
        bus.WriteByte(0xFF_FA1B, 0);
        bus.RunTo((request + 516 + 3) & ~3UL);
        bus.WriteWord(Palette, 0x007);
        bus.RunToBeam(0, 4);

        uint[] picture = Picture(bus, scanned: true);
        int row = 2 * (240 - 63);
        At(picture, LeftColumn + 639, row).Should().Be(0xFF00_0000);
        At(picture, LeftColumn + 650, row).Should().Be(0xFFFF_0000);
    }

    /// <summary>
    ///  A palette write lands where a picture of 512 colors needs it: its viewers' second write to register 0 in each
    ///  50 Hz line is in the slot at 80, and by Steve Belczyk's description of the format the color changes at pixel 1.
    /// </summary>
    /// <param name="id">The board's model.</param>
    [TestMethod]
    [DataRow("atarist")]
    [DataRow("megast")]
    [DataRow("stacy")]
    [DataRow("atariste")]
    [DataRow("megaste")]
    public void PaletteWritesLandWhereSpectrumPicturesNeedThem(string id)
    {
        StModel model = StModel.All.Single(candidate => candidate.Id == id);
        StBus bus = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize]);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.WriteWord(Palette, 0x700);
        bus.RunToBeam(0, 4);
        bus.RunToBeam(100, 84);
        bus.WriteWord(Palette, 0x007);
        bus.RunToBeam(0, 4);

        uint[] picture = Picture(bus, scanned: true);
        int row = 2 * (100 - 63);
        At(picture, LeftColumn + 1, row).Should().Be(At(picture, LeftColumn - 1, row));
        At(picture, LeftColumn + 2, row).Should().Be(At(picture, LeftColumn + 639, row));
        At(picture, LeftColumn + 2, row).Should().NotBe(At(picture, LeftColumn + 1, row));
    }

    /// <summary>
    ///  A resolution change acts where pixels leave the Shifter's registers, so the seven that already have keep
    ///  theirs. A color change acts after that, on the pixels from the next slot's third dot.
    /// </summary>
    [TestMethod]
    public void PaletteWriteThenResolutionChangeKeepsTheOldColorForTwoDots()
    {
        StBus bus = InMode(0, 0);
        WriteLine(bus, 0x0FFF);
        bus.WriteWord(Palette + 2, 0x070);
        bus.RunToBeam(34, 52 + 28 + 4);
        bus.WriteWord(Palette + 2, 0x700);
        bus.WriteWord(Palette + 2, 0x007);
        bus.WriteByte(Resolution, 1);
        bus.RunToBeam(0, 4);

        uint[] picture = Picture(bus, scanned: true);
        At(picture, LeftColumn + 7, 0).Should().Be(0xFF00_0000);
        At(picture, LeftColumn + 8, 0).Should().Be(0xFF00_FF00);
        At(picture, LeftColumn + 9, 0).Should().Be(0xFF00_FF00);

        // Low resolution's pixels 5 to 10, two dots each, and the word's last five bits at a dot each.
        for (int dot = 10; dot < 22 + 5; dot++)
        {
            At(picture, LeftColumn + dot, 0).Should().Be(0xFFFF_0000, "dot {0}", dot);
        }

        At(picture, LeftColumn + 27, 0).Should().Be(0xFF00_0000);
    }

    /// <summary>
    ///  Medium resolution as a line with an open left border starts moves the ST's picture by four pixels for each four
    ///  clocks, plus one: the 13, 9, 5 and 1 pixels that Alien of ST-Connexion measured. The words that don't fit are
    ///  dropped at the line's start. With three dropped, 28 whole groups are left of the line's 115 words, so the next
    ///  line is the same; the others leave words over for it.
    /// </summary>
    /// <param name="low">The clock in the line from which the resolution is low.</param>
    /// <param name="dropped">The words not shown.</param>
    /// <param name="shift">The pixels the picture moves right.</param>
    [TestMethod]
    [DataRow(16, 3, 13)]
    [DataRow(20, 2, 9)]
    [DataRow(24, 1, 5)]
    [DataRow(28, 0, 1)]
    public void AMediumPulseMovesAnOverscanLine(int low, int dropped, int shift)
    {
        StBus bus = InMode(FiftyHertz, 0);
        const uint line = Screen + (37 * 160);

        // The first pixel of the second group shown, on two lines of 230 bytes.
        bus.WriteWord(line + (uint)(2 * (dropped + 4)), 0x8000);
        bus.WriteWord(line + 230 + (uint)(2 * (dropped + 4)), 0x8000);
        SetColors(bus);
        for (int beam = 100; beam < 102; beam++)
        {
            bus.RunToBeam(beam, 0);
            bus.WriteByte(Resolution, 2);
            bus.RunToBeam(beam, 8);
            bus.WriteByte(Resolution, 1);
            bus.RunToBeam(beam, low);
            bus.WriteByte(Resolution, 0);
            bus.RunToBeam(beam, 376);
            bus.WriteByte(SyncMode, 0);
            bus.RunToBeam(beam, 384);
            bus.WriteByte(SyncMode, FiftyHertz);
        }

        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);

        // An unmoved line of the same start shows its second group 36 pixels left of the display.
        int first = LeftColumn + (2 * (shift - 36));
        foreach (int row in dropped == 3 ? (int[])[2 * 37, 2 * 38] : [2 * 37])
        {
            ReadOnlySpan<uint> dots = picture.AsSpan((TopLine + row) * ColorWidth, ColorWidth - 100);
            dots.IndexOf(Rgba(1)).Should().Be(first);
            dots.Count(Rgba(1)).Should().Be(2);
        }
    }

    /// <summary>
    ///  MPPView mode 3 needs its first four words, even when the first LOAD arrives during high resolution.
    /// </summary>
    [TestMethod]
    public void MppViewModeThreeShowsTheFirstGroupOnSuccessiveLines()
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        bus.RunToBeam(99, 488);
        for (int line = 100; line < 104; line++)
        {
            DrawMarkedOverscanLine(bus, line, 230,
                [(0, Resolution, 2), (16, Resolution, 0), (376, SyncMode, 0), (384, SyncMode, FiftyHertz),
                    (444, Resolution, 2), (460, Resolution, 0)]);
        }

        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        for (int line = 100; line < 104; line++) { AssertMarkedGroup(picture, line, 0, 0); }
    }

    /// <summary>
    ///  SHFORSTV's three 186-byte setup lines and one 184-byte line do not scramble the first picture line.
    /// </summary>
    [TestMethod]
    public void ShforstvStartsWithACleanTopLine()
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        bus.RunToBeam(99, 488);
        for (int line = 100; line < 103; line++)
        {
            DrawMarkedOverscanLine(bus, line, 186,
                [(line == 100 ? -4 : 0, Resolution, 2), (12, Resolution, 0), (444, Resolution, 2), (456, Resolution, 0)]);
        }

        DrawMarkedOverscanLine(bus, 103, 184, [(0, Resolution, 2), (12, Resolution, 0), (28, SyncMode, 0),
                (36, SyncMode, FiftyHertz), (368, SyncMode, 0), (376, SyncMode, FiftyHertz)]);

        DrawMarkedOverscanLine(bus, 104, 230, [(0, Resolution, 2), (12, Resolution, 0), (376, SyncMode, 0),
                (384, SyncMode, FiftyHertz), (444, Resolution, 2), (456, Resolution, 0)]);

        bus.RunToBeam(0, 4);
        AssertMarkedGroup(Picture(bus, scanned: true), 104, 0, 0);
    }

    /// <summary>
    ///  Alien's usual 186-byte left overscan stays steady; an unstabilized 230-byte line still alternates.
    ///  The modeled alternating offset is four pixels, not the eight Alien reports in part 2d.
    /// </summary>
    /// <param name="bytes">The line length in bytes.</param>
    /// <param name="secondPhase">The expected word phase on the second and fourth lines.</param>
    [TestMethod]
    [DataRow(186, 0)]
    [DataRow(230, 3)]
    public void AlienLeftBorderLosesOneHeldWord(int bytes, int secondPhase)
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        bus.RunToBeam(99, 488);
        for (int line = 100; line < 104; line++)
        {
            DrawMarkedOverscanLine(bus, line, bytes, bytes == 186
                ? [(0, Resolution, 2), (12, Resolution, 0)]
                : [(0, Resolution, 2), (12, Resolution, 0), (376, SyncMode, 0), (384, SyncMode, FiftyHertz)]);
        }

        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        for (int line = 100; line < 104; line++)
        {
            AssertMarkedGroup(picture, line, (line & 1) * secondPhase, LeftColumn + 96);
        }
    }

    /// <summary>
    ///  Dyno's medium interval changes the complete group even with the same late stabilizer.
    /// </summary>
    /// <param name="low">The bus-cycle start restoring low resolution.</param>
    /// <param name="phase">The expected first word modulo four.</param>
    [TestMethod]
    [DataRow(24, 0)]
    [DataRow(20, 1)]
    [DataRow(28, 3)]
    public void DynosScrollerFollowsItsChangingWordPhase(int low, int phase)
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        bus.RunToBeam(99, 488);
        DrawMarkedOverscanLine(bus, 100, 230,
            [(0, Resolution, 2), (12, Resolution, 1), (low + 4, Resolution, 0), (376, SyncMode, 0),
            (384, SyncMode, FiftyHertz), (444, Resolution, 2), (456, Resolution, 0)]);

        bus.RunToBeam(0, 4);
        AssertMarkedGroup(Picture(bus, scanned: true), 100, phase, LeftColumn + 96);
    }

    /// <summary>
    ///  The what.if.game gate varies its stopped-clock span to move the Fuji by four-pixel steps.
    /// </summary>
    /// <param name="end">The bus-cycle start restoring low resolution.</param>
    /// <param name="phase">The expected first word modulo four after the pulse.</param>
    [TestMethod]
    [DataRow(76, 3)]
    [DataRow(80, 0)]
    [DataRow(84, 1)]
    [DataRow(88, 2)]
    public void WhatIfGameGateKeepsItsFourPhases(int end, int phase)
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        bus.RunToBeam(99, 488);
        DrawMarkedOverscanLine(bus, 100, 160, [(68, Resolution, 3), (end + 4, Resolution, 0)]);
        bus.RunToBeam(0, 4);
        AssertMarkedGroup(Picture(bus, scanned: true), 100, phase, LeftColumn + 96);
    }

    /// <summary>
    ///  what.if.game's repeated stopped-clock gate pulses retain their phase on ordinary left borders.
    /// </summary>
    [TestMethod]
    public void WhatIfGameGateCarriesPhaseAcrossOrdinaryLeftBorders()
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        bus.RunToBeam(99, 488);
        for (int line = 100; line < 104; line++)
        {
            DrawMarkedOverscanLine(bus, line, 160, [(68, Resolution, 3), (80, Resolution, 0)]);
        }

        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        for (int line = 100; line < 104; line++) { AssertMarkedGroup(picture, line, 103 - line, LeftColumn + 96); }
    }

    /// <summary>
    ///  Bottom 18's extra word stays held through subsequent lines whose left borders are not opened.
    /// </summary>
    [TestMethod]
    public void Bottom18KeepsItsShiftAcrossOrdinaryLeftBorders()
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        bus.RunToBeam(99, 488);
        DrawMarkedOverscanLine(bus, 100, 162, [(52, SyncMode, 0), (56, SyncMode, FiftyHertz)]);
        for (int line = 101; line < 104; line++) { DrawMarkedOverscanLine(bus, line, 160, []); }

        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        for (int line = 101; line < 104; line++) { AssertMarkedGroup(picture, line, 3, LeftColumn + 96); }
    }

    /// <summary>
    ///  The LoSTE Screens' 204/80/230/0-byte warm-up leaves the next ordinary logo line at word zero.
    /// </summary>
    [TestMethod]
    public void LosteScreensLogoStartsClean()
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        bus.RunToBeam(99, 488);
        DrawMarkedOverscanLine(bus, 100, 204, [(376, SyncMode, 0), (384, SyncMode, FiftyHertz)]);
        DrawMarkedOverscanLine(bus, 101, 80, [(0, Resolution, 2), (12, Resolution, 0), (120, Resolution, 2),
            (392, Resolution, 0), (440, Resolution, 1), (456, Resolution, 0)]);

        DrawMarkedOverscanLine(bus, 102, 230, [(0, Resolution, 2), (12, Resolution, 0), (376, SyncMode, 0),
            (384, SyncMode, FiftyHertz), (440, Resolution, 1), (456, Resolution, 0)]);

        bus.RunToBeam(103, 4);
        uint address = bus.MemoryController.VideoAddress;
        ulong start = bus.Glue.LineStart;
        bus.RunTo(start + 54);
        bus.WriteByte(SyncMode, 0);
        bus.RunTo(start + 68);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(103, 488);
        Assert.AreEqual(address, bus.MemoryController.VideoAddress, "Line 103 fetches no words");
        DrawMarkedOverscanLine(bus, 104, 160, []);
        bus.RunToBeam(0, 4);
        AssertMarkedGroup(Picture(bus, scanned: true), 104, 0, LeftColumn + 96);
    }

    /// <summary>
    ///  ULM's 16-clock medium stabilizer keeps successive 230-byte lines on word zero.
    /// </summary>
    [TestMethod]
    public void UlmsMediumStabilizerKeepsOverscanLinesSteady()
    {
        StBus bus = InMode(FiftyHertz, 0);
        SetColors(bus);
        bus.RunToBeam(99, 488);
        for (int line = 100; line < 104; line++)
        {
            DrawMarkedOverscanLine(bus, line, 230,
                [(0, Resolution, 2), (12, Resolution, 0), (376, SyncMode, 0), (384, SyncMode, FiftyHertz),
                    (440, Resolution, 1), (456, Resolution, 0)]);
        }

        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        for (int line = 100; line < 104; line++) { AssertMarkedGroup(picture, line, 0, LeftColumn + 96); }
    }

    private static void DrawMarkedOverscanLine(
        StBus bus, int line, int bytes, ReadOnlySpan<(int Clock, uint Address, int Value)> writes)
    {
        uint address = bus.MemoryController.VideoAddress;
        Span<byte> data = bus.MemoryController.Ram.Slice((int)address, bytes);
        for (int offset = 0; offset < data.Length; offset += 8) { data.Slice(offset, 2).Fill(0xFF); }
        foreach (var (clock, register, value) in writes)
        {
            bus.RunToBeam(clock < 0 ? line - 1 : line, clock < 0 ? 512 + clock : clock);
            bus.WriteByte(register, value);
        }

        bus.RunToBeam(line, 488);
        Assert.AreEqual((uint)bytes, bus.MemoryController.VideoAddress - address, $"Line {line} fetch length");
    }

    private static void AssertMarkedGroup(uint[] picture, int line, int phase, int firstDot)
    {
        uint color = Rgba(1 << ((4 - phase) & 3));
        for (int x = firstDot; x < firstDot + 24; x++)
        {
            Assert.AreEqual(color, At(picture, x, 2 * (line - 63)), $"Line {line}, dot {x}");
        }
    }

    /// <summary>
    ///  A line with both borders open leaves three words over. The next line's third word completes a group early, with
    ///  the last of those as its first plane: the line is four pixels to the left and each word is a plane late. A
    ///  high-resolution pulse near the first line's end has the Shifter drop the words instead.
    /// </summary>
    /// <param name="isStabilized">Whether the line has the pulse.</param>
    /// <param name="first">The next line's first dot.</param>
    /// <param name="color">The color number its first word gives.</param>
    [TestMethod]
    [DataRow(true, LeftColumn, 1)]
    [DataRow(false, LeftColumn - 8, 2)]
    public void LeftoverWordsMoveTheNextLine(bool isStabilized, int first, int color)
    {
        StBus bus = InMode(FiftyHertz, 0);
        const uint line = Screen + (37 * 160);
        bus.WriteWord(line + 230, 0x8000);
        SetColors(bus);
        bus.RunToBeam(100, 0);
        bus.WriteByte(Resolution, 2);
        bus.RunToBeam(100, 12);
        bus.WriteByte(Resolution, 0);
        bus.RunToBeam(100, 376);
        bus.WriteByte(SyncMode, 0);
        bus.RunToBeam(100, 384);
        bus.WriteByte(SyncMode, FiftyHertz);
        if (isStabilized)
        {
            bus.RunToBeam(100, 444);
            bus.WriteByte(Resolution, 2);
            bus.RunToBeam(100, 456);
            bus.WriteByte(Resolution, 0);
        }

        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        picture.AsSpan((TopLine + (2 * 38)) * ColorWidth, ColorWidth).IndexOfAnyExcept(Rgba(0)).Should().Be(first);
        At(picture, first, 2 * 38).Should().Be(Rgba(color));
    }

    /// <summary>
    ///  A change from medium to low resolution, in a line or as its last pixels come out, leaves the pixels already out
    ///  as the medium line above has them.
    /// </summary>
    /// <param name="low">The clock in the line from which the resolution is low.</param>
    [TestMethod]
    [DataRow(200)]
    [DataRow(392)]
    public void LeavingMediumKeepsThePixelsAlreadyOut(int low)
    {
        StBus bus = InMode(FiftyHertz, 1);
        for (uint i = 0; i < 160; i += 2)
        {
            ushort word = (ushort)((i * 0x3A5B) ^ 0x9E37);
            bus.WriteWord(Screen + (37 * 160) + i, word);
            bus.WriteWord(Screen + (36 * 160) + i, word);
        }

        SetColors(bus);
        bus.RunToBeam(100, low);
        bus.WriteByte(Resolution, 0);
        bus.RunToBeam(100, 480);
        bus.WriteByte(Resolution, 1);
        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);

        // A pixel is out seven clocks after it leaves the shift registers; the display starts at clock 84.
        int length = LeftColumn + (2 * (low + 7 - 84));
        ReadOnlySpan<uint> changed = picture.AsSpan((TopLine + (2 * 37)) * ColorWidth, ColorWidth);
        ReadOnlySpan<uint> whole = picture.AsSpan((TopLine + (2 * 36)) * ColorWidth, ColorWidth);
        whole[..length].ContainsAnyExcept(Rgba(0)).Should().BeTrue();
        changed.CommonPrefixLength(whole).Should().BeGreaterThanOrEqualTo(length);
        changed.SequenceEqual(whole).Should().BeFalse();
    }

    /// <summary>
    ///  With both of the resolution's bits set, an ST's pixel clock stops: a line shows only the border's color, and so
    ///  does the rest of a line in low resolution once its last seven clocks of pixels are out.
    /// </summary>
    [TestMethod]
    public void BothResolutionBitsStopThePixels()
    {
        StBus bus = InMode(FiftyHertz, 3);
        for (uint i = 0; i < 3 * 160; i += 8) { bus.WriteWord(Screen + (36 * 160) + i, 0xFFFF); }

        SetColors(bus);
        bus.RunToBeam(100, 480);
        bus.WriteByte(Resolution, 0);
        bus.RunToBeam(101, 200);
        bus.WriteByte(Resolution, 3);
        bus.RunToBeam(0, 4);
        uint[] scanned = Picture(bus, scanned: true);
        for (int row = 36; row < 38; row++)
        {
            scanned.AsSpan((TopLine + (2 * row)) * ColorWidth, ColorWidth).ContainsAnyExcept(Rgba(0)).Should().BeFalse();
        }

        ReadOnlySpan<uint> dots = scanned.AsSpan((TopLine + (2 * 38)) * ColorWidth, ColorWidth);
        int end = LeftColumn + (2 * (200 + 7 - 84));
        dots.LastIndexOf(Rgba(1)).Should().Be(end - 1);
        dots[end..].ContainsAnyExcept(Rgba(0)).Should().BeFalse();
        Picture(bus, scanned: false).AsSpan(TopLine * ColorWidth).ContainsAnyExcept(Rgba(0)).Should().BeFalse();
    }

    /// <summary>
    ///  A reset of the Shifter as a line's words arrive clears their count, so the group they belong to is never shown.
    ///  The groups after it keep their places.
    /// </summary>
    [TestMethod]
    public void ResetInALineLosesAGroup()
    {
        StBus bus = InMode(FiftyHertz, 0);
        for (uint i = 0; i < 160; i += 8) { bus.WriteWord(Screen + (37 * 160) + i, 0xFFFF); }

        SetColors(bus);

        // Two words of group 10 have come: their fetches start at clock 216, and each arrives 8 clocks later.
        bus.RunToBeam(100, 232);
        bus.Shifter.Reset();
        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        for (int group = 0; group < 20; group++)
        {
            int column = LeftColumn + (32 * group);
            uint color = Rgba(group == 10 ? 0 : 1);
            At(picture, column, 2 * 37).Should().Be(color, "group {0} starts there", group);
            At(picture, column + 31, 2 * 37).Should().Be(color, "group {0} ends there", group);
        }
    }

    /// <summary>
    ///  A reset of the Shifter four clocks after a line's display ends, with its last word still to come, loses the
    ///  line's last group.
    /// </summary>
    [TestMethod]
    public void ResetAfterTheDisplayEndsLosesTheLastGroup()
    {
        StBus bus = InMode(FiftyHertz, 0);
        for (uint i = 0; i < 160; i += 8) { bus.WriteWord(Screen + (37 * 160) + i, 0xFFFF); }

        // The last word's fetch starts at clock 372, and it arrives in the slot from 380.
        SetColors(bus);
        bus.RunToBeam(100, 380);
        bus.Shifter.Reset();
        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        At(picture, LeftColumn + (32 * 19) - 1, 2 * 37).Should().Be(Rgba(1));
        At(picture, LeftColumn + (32 * 19), 2 * 37).Should().Be(Rgba(0));
    }

    /// <summary>
    ///  An STE palette write can change the next group without moving the picture's pixel groups.
    /// </summary>
    [TestMethod]
    public void StePaletteWritePrecedesTheNextPixelGroup()
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(0xFF_8001, 0x05);
        bus.WriteByte(0xFF_8201, 1);
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.WriteWord(Screen, 0xFFFF);
        bus.WriteWord(Screen + 10, 0xFFFF);
        bus.WriteWord(Palette + 2, 0xF00);
        bus.WriteWord(Palette + 4, 0x0F0);

        bus.RunToBeam(0, 4);
        bus.RunToBeam(63, 92);
        bus.WriteWord(Palette + 4, 0x00F);
        bus.RunToBeam(0, 4);

        uint[] picture = Picture(bus, scanned: true);
        At(picture, LeftColumn - 1, 0).Should().Be(0xFF00_0000);
        At(picture, LeftColumn + 31, 0).Should().Be(0xFF00_00FF);
        At(picture, LeftColumn + 32, 0).Should().Be(0xFFFF_0000);
        At(picture, LeftColumn + 63, 0).Should().Be(0xFFFF_0000);
        At(picture, LeftColumn + 64, 0).Should().Be(0xFF00_0000);
    }

    /// <summary>
    ///  Both byte lanes and word writes leave the old data for the next video fetch.
    /// </summary>
    /// <param name="lane">The byte to write, or -1 for a word.</param>
    [TestMethod]
    [DataRow(-1)]
    [DataRow(0)]
    [DataRow(1)]
    public void OffSlotRamWriteFollowsTheVideoFetch(int lane)
    {
        StBus bus = InMode(0, 0);
        bus.WriteWord(Palette + 2, 0x007);
        bus.RunToBeam(34, 52);
        ulong start = bus.Glue.LineStart;
        bus.RunTo(start + 50);
        if (lane < 0) { bus.WriteWord(Screen, 0xFFFF); }
        else { bus.WriteByte(Screen + (uint)lane, 0xFF); }

        bus.RunTo(start + 56);
        bus.ReadWord(Screen).Should().Be(lane < 0 ? 0xFFFF : lane == 0 ? 0xFF00 : 0x00FF);
        bus.RunToBeam(0, 4);
        At(Picture(bus, scanned: true), LeftColumn + (lane == 1 ? 16 : 0), 0).Should().Be(0xFF00_0000);
    }

    /// <summary>
    ///  The pixel group in the aligned slot still uses the old palette.
    /// </summary>
    /// <param name="lane">The byte to write, or -1 for a word.</param>
    [TestMethod]
    [DataRow(-1)]
    [DataRow(0)]
    [DataRow(1)]
    public void OffSlotPaletteWriteFollowsTheNextPixelGroup(int lane)
    {
        StBus bus = InMode(0, 0);
        bus.WriteWord(Palette, 0x700);
        bus.RunToBeam(34, 84);
        ulong start = bus.Glue.LineStart;
        bus.RunTo(start + 82);
        if (lane < 0) { bus.WriteWord(Palette, 0x707); }
        else { bus.WriteByte(Palette + (uint)lane, 0x07); }

        bus.RunTo(start + 88);
        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        At(picture, LeftColumn + 15, 0).Should().Be(0xFF00_00FF);
        At(picture, LeftColumn + 18, 0).Should().Be(0xFFFF_00FF);
    }

    /// <summary>
    ///  A Mega STE write that starts half a clock before a slot has to wait for that slot too.
    /// </summary>
    [TestMethod]
    public void OffSlotMegaStePaletteWriteWaitsForTheRestOfTheClock()
    {
        StBus bus = StBoard.CreateMegaSte();
        bus.WriteByte(0xFF_8E21, 2);
        bus.WriteWord(Palette, 0x700);
        bus.RunToBeam(34, 84);
        ulong start = bus.Glue.LineStart;
        bus.RunTo(start + 83);
        MegaSteAccelerator accelerator = bus.Accelerator ?? throw new InvalidOperationException();
        accelerator.StartsHalfway = true;
        bus.WriteWord(Palette, 0x707);
        accelerator.StartsHalfway = false;
        bus.RunTo(start + 88);
        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        At(picture, LeftColumn + 15, 0).Should().Be(0xFF00_00EE);
        At(picture, LeftColumn + 18, 0).Should().Be(0xFFEE_00EE);
    }

    /// <summary>
    ///  A GST MCU write that waits for slot 56 cannot shorten that line in the same slot.
    /// </summary>
    [TestMethod]
    public void OffSlotSteFrequencyWriteMissesTheLineLengthDecision()
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(SyncMode, FiftyHertz);
        bus.RunToBeam(100, 56);
        ulong start = bus.Glue.LineStart;
        bus.RunTo(start + 54);
        bus.WriteByte(SyncMode, 0);
        bus.RunTo(start + 60);
        bus.Glue.LineClocks.Should().Be(512);
    }

    /// <summary>
    ///  Monochrome shows a 1 as black while the palette's first bit is set, and as white while it is clear.
    /// </summary>
    [TestMethod]
    public void MonochromeInverts()
    {
        const uint White = 0xFFFF_FFFF;
        const uint Black = 0xFF00_0000;
        StBus bus = InMode(0, 2, StMonitor.Monochrome);
        bus.WriteWord(Screen, 0x8001);
        bus.WriteWord(Palette, 0x777);
        uint[] picture = Scan(bus);
        (picture[0], picture[1], picture[15], picture[16]).Should().Be((Black, White, Black, White));
        picture.AsSpan().SequenceEqual(Picture(bus, scanned: false)).Should().BeTrue();
        bus.WriteWord(Palette, 0);
        picture = Scan(bus);
        (picture[0], picture[1], picture[15], picture[16]).Should().Be((White, Black, White, Black));
    }

    /// <summary>
    ///  A palette register keeps 9 bits, and a byte written to one sets both its halves, as the Shifter has no data
    ///  strobes.
    /// </summary>
    [TestMethod]
    public void PaletteRegisters()
    {
        StBus bus = StBoard.Create();
        bus.WriteWord(Palette + 30, 0xFFFF);
        bus.ReadWord(Palette + 30).Should().Be(0x777);
        bus.WriteByte(Palette, 0x12);
        bus.ReadWord(Palette).Should().Be(0x212);
    }

    // The board in a mode, at the start of a frame, its screen at $10000.
    private static StBus InMode(int sync, int resolution, StMonitor monitor = StMonitor.Color)
    {
        StBus bus = StBoard.Create(monitor);
        bus.WriteByte(0xFF_8001, 0x05);
        bus.WriteByte(0xFF_8201, (int)(Screen >> 16));
        bus.WriteByte(SyncMode, sync);
        bus.WriteByte(Resolution, resolution);
        bus.RunToBeam(0);
        bus.RunToBeam(0);
        return bus;
    }

    private static void WriteLine(StBus bus, params ReadOnlySpan<int> words)
    {
        for (int i = 0; i < words.Length; i++) { bus.WriteWord(Screen + (uint)(2 * i), words[i]); }
    }

    private static int Color(int index) => 0x700 - (index << 4);

    private static void SetColors(StBus bus)
    {
        for (int i = 0; i < 8; i++) { bus.WriteWord(Palette + (uint)(2 * i), (7 - i) << 4); }
        for (int i = 8; i < 16; i++) { bus.WriteWord(Palette + (uint)(2 * i), (i - 8) << 8 | 1); }
        bus.WriteWord(Palette, Color(0));
    }

    private static uint Rgba(int index)
    {
        (int red, int green, int blue) = index == 0 ? (7, 0, 0) : index < 8 ? (0, 7 - index, 0) : (index - 8, 0, 1);
        return (uint)((red * 255 / 7) | ((green * 255 / 7) << 8) | ((blue * 255 / 7) << 16)) | 0xFF00_0000;
    }

    // Has the beam draw a whole frame.
    private static uint[] Scan(StBus bus)
    {
        bus.RunToBeam(0);
        bus.RunToBeam(0, 4);
        return Picture(bus, scanned: true);
    }

    private static uint[] Picture(StBus bus, bool scanned)
    {
        StShifter video = bus.Shifter;
        uint[] pixels = new uint[video.Width * video.Height];
        video.Render(MemoryMarshal.AsBytes(pixels.AsSpan()), scanned);
        return pixels;
    }

    private static uint At(uint[] picture, int column, int line) => picture[((TopLine + line) * ColorWidth) + column];
}