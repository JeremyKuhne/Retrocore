// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  CPU mode writes around the ST and STE video comparisons.
/// </summary>
[TestClass]
public class StAccessPhaseTests
{
    private const uint Sync = 0xFF_820A;
    private const uint Resolution = 0xFF_8260;
    private const int Pal = 2;
    private const int High = 2;

    // The released detector's stimulus expressed as bus-cycle starts, not its TOS launcher or delay loops.
    private static readonly (int Clock, uint Address, int Value)[] s_detectorWrites =
    [
        (-8, Resolution, High), (0, Resolution, 0), (36, Sync, 0), (50, Sync, Pal),
        (164, Resolution, High), (172, Resolution, 0), (374, Resolution, High), (384, Resolution, 0)
    ];

    /// <summary>
    ///  The published last qualifying writes independently produce each of WSDETECT's five answers.
    /// </summary>
    [TestMethod]
    public void WsDetectAnswersFollowThePublishedComparisons()
    {
        // Troed, ST STE Scanlines: last qualifying FREQ/RES writes relative to the comparison.
        // The article places a write four clocks after the corresponding bus-cycle start here.
        (int Frequency, int Resolution, bool Enhanced, int Bytes)[] states =
        [
            (0, 0, false, 162), (2, 4, false, 54), (0, 2, false, 206), (2, 2, false, 204), (0, 0, true, 180)
        ];

        foreach (var (frequency, resolution, enhanced, bytes) in states)
        {
            int start = 60;
            if (enhanced && ModeAt(Resolution, 0, resolution, 0) == High) { start = 20; }
            if (!enhanced && ModeAt(Sync, 52, frequency, Pal) == 0) { start = 56; }
            int end = 380;
            if (ModeAt(Resolution, 376, resolution, 0) == High) { end = 468; }
            if (ModeAt(Resolution, 164, resolution, 0) == High) { end = 168; }
            ((end - start) / 2).Should().Be(bytes);
        }

        static int ModeAt(uint address, int compare, int lag, int initial)
        {
            foreach (var (clock, register, value) in s_detectorWrites)
            {
                if (register == address && clock + 4 <= compare + lag) { initial = value; }
            }

            return initial;
        }
    }

    /// <summary>
    ///  The actual board fetches the WS4 or GST MCU byte count under the detector's stimulus.
    /// </summary>
    /// <param name="id">The board's model.</param>
    /// <param name="bytes">The published count for the modeled chip.</param>
    [TestMethod]
    [DataRow("atarist", 204)]
    [DataRow("megast", 204)]
    [DataRow("stacy", 204)]
    [DataRow("atariste", 180)]
    [DataRow("megaste", 180)]
    public void WsDetectStimulusFetchesTheExpectedBytes(string id, int bytes) =>
        FetchBytes(StModel.All.Single(model => model.Id == id), s_detectorWrites).Should().Be(bytes);

    /// <summary>
    ///  Paulo Simões' three independent end-of-line pulses (Atari-Forum post 235739) identify WS4.
    /// </summary>
    [TestMethod]
    public void PauloSimoesPulsesIdentifyWs4()
    {
        FetchBytes(StModel.St, [(374, Resolution, High), (384, Resolution, 0)]).Should().Be(204);
        FetchBytes(StModel.St, [(376, Resolution, High), (386, Resolution, 0)]).Should().Be(160);
        FetchBytes(StModel.St, [(374, Sync, 0), (384, Sync, Pal)]).Should().Be(204);
    }

    /// <summary>
    ///  Troed's four-clock high-resolution pulses on a real STE (Atari-Forum post 238889).
    /// </summary>
    /// <param name="sync">The frequency used for the pulse, after the line length is chosen.</param>
    /// <param name="clock">The start of the write to high resolution.</param>
    /// <param name="bytes">The measured line byte count.</param>
    [TestMethod]
    [DataRow(Pal, 368, 160)]
    [DataRow(Pal, 372, 204)]
    [DataRow(0, 368, 204)]
    [DataRow(0, 372, 158)]
    public void SteRightBorderMatchesTroedsPulses(int sync, int clock, int bytes) =>
        FetchBytes(StModel.Ste, [(100, Sync, sync), (clock, Resolution, High), (clock + 4, Resolution, 0)])
            .Should().Be(bytes);

    /// <summary>
    ///  The ST decides the line length before a frequency write that starts at 54.
    /// </summary>
    [TestMethod]
    public void StLengthIsDecidedBeforeTheNextSlot()
    {
        StBus bus = CreatePal(StModel.St);
        bus.RunToBeam(100, 52);
        WriteAndStep(bus, bus.Glue.LineStart + 54, Sync, 0);
        bus.Glue.LineClocks.Should().Be(512);
    }

    /// <summary>
    ///  A frequency write that starts at 502 cannot hold the PAL bottom open on the ST.
    /// </summary>
    [TestMethod]
    public void StVerticalGateIsDecidedBeforeTheNextSlot() =>
        NextLineDisplays(StModel.St, 262, [(502, Sync, 0), (508, Sync, Pal)]).Should().BeFalse();

    /// <summary>
    ///  An unchanged write at 218 on a color line cannot skip the subsequent vertical decision.
    /// </summary>
    /// <param name="id">The board's model.</param>
    /// <param name="line">The last line before the display starts or stops.</param>
    /// <param name="displays">Whether the next line displays.</param>
    [TestMethod]
    [DataRow("atarist", 62, true)]
    [DataRow("atarist", 262, false)]
    [DataRow("atariste", 62, true)]
    [DataRow("atariste", 262, false)]
    public void ColorLineWriteAt218PreservesTheNextDisplayDecision(string id, int line, bool displays) =>
        NextLineDisplays(StModel.All.Single(model => model.Id == id), line, [(218, Sync, Pal)]).Should().Be(displays);

    /// <summary>
    ///  The STE's bottom border follows Troed's measured frequency pulses (Atari-Forum post 245652).
    /// </summary>
    /// <param name="from">The first write in the article's clocks.</param>
    /// <param name="to">The restoring write in the article's clocks.</param>
    /// <param name="opens">Whether the border opens.</param>
    [TestMethod]
    [DataRow(492, 502, false)]
    [DataRow(496, 504, true)]
    [DataRow(500, 508, true)]
    public void SteBottomBorderMatchesTroedsPulses(int from, int to, bool opens) =>
        NextLineDisplays(StModel.Ste, 262, [(from - 4, Sync, 0), (to - 4, Sync, Pal)]).Should().Be(opens);

    /// <summary>
    ///  MPPView and BLT_VERT need their 60 Hz pulse to straddle the top comparison after STOP.
    ///  The same writes one line earlier do not open the display.
    /// </summary>
    /// <param name="start">Clock of the NTSC write.</param>
    /// <param name="restore">Clock of the PAL write, relative to the prior line.</param>
    [TestMethod]
    [DataRow(468, 524)] // MPPView
    [DataRow(464, 512)] // BLT_VERT
    public void MppViewAndBltVertTopPulseNeedsLineThirtyThree(int start, int restore)
    {
        NextLineDisplays(StModel.Ste, 32, [(start, Sync, 0), (restore, Sync, Pal)]).Should().BeFalse();
        NextLineDisplays(StModel.Ste, 33, [(start, Sync, 0), (restore, Sync, Pal)]).Should().BeTrue();
    }

    /// <summary>
    ///  Bottom.py counts PAL lines with Timer B and pulses sync around the PAL shutoff. All seven pulse lengths
    ///  keep line 263 fetching and keep the field PAL, even when the next line's horizontal decision sees NTSC.
    /// </summary>
    /// <param name="hold">Board clocks between the two sync write starts.</param>
    [TestMethod]
    [DataRow(80)]
    [DataRow(88)]
    [DataRow(96)]
    [DataRow(104)]
    [DataRow(112)]
    [DataRow(120)]
    [DataRow(128)]
    public void BottomProbeKeepsPalDisplayOpen(int hold)
    {
        StBus bus = CreatePal(StModel.St);
        bus.RunToBeam(62, 400);
        bus.WriteByte(0xFF_FA07, 1);
        bus.WriteByte(0xFF_FA13, 1);
        bus.WriteByte(0xFF_FA21, 200);
        bus.WriteByte(0xFF_FA1B, 8);
        bus.RunToBeam(262, 376);
        ulong irq = bus.Glue.LineStart + 376;
        ulong limit = irq + 32;
        while (irq < limit)
        {
            bus.RunTo(irq);
            if (bus.InterruptLevel == 6) { break; }
            irq++;
        }

        bus.InterruptLevel.Should().Be(6);

        // The probe spends the remaining 83 clocks from the request on interrupt entry and its setup writes.
        ulong pulse = irq + 83;
        WriteAndStep(bus, pulse, Sync, 0);
        WriteAndStep(bus, pulse + (ulong)hold, Sync, Pal);
        bus.RunToBeam(263, 200);
        bus.Glue.DisplayEnabled.Should().BeTrue();
        bus.Glue.FrameClocks.Should().Be(512 * 313);
    }

    /// <summary>
    ///  An open right border on a 508-clock line ends one slot earlier, keeping the fetch total at 204 bytes.
    /// </summary>
    /// <param name="id">The board's model.</param>
    [TestMethod]
    [DataRow("atarist")]
    [DataRow("atariste")]
    public void OpenRightBorderFollowsTheLengthOfTheLine(string id) =>
        FetchBytes(StModel.All.Single(model => model.Id == id),
            [(20, Sync, 0), (364, Resolution, High), (376, Resolution, 0)], length: 508).Should().Be(204);

    /// <summary>
    ///  The GST MCU can choose the earlier start without changing the new line's length.
    /// </summary>
    /// <param name="restore">When PAL is restored in Troed's clocks (Atari-Forum post 245652).</param>
    /// <param name="early">Whether display starts at 52 rather than 56.</param>
    [TestMethod]
    [DataRow(36, false)]
    [DataRow(40, true)]
    public void SteSamplesTheNextColorStartBeforeItsLength(int restore, bool early)
    {
        StBus bus = CreatePal(StModel.Ste);
        bus.RunToBeam(100, 4);
        ulong start = bus.Glue.LineStart;
        WriteAndStep(bus, start + 492, Sync, 0);
        start += 512;
        WriteAndStep(bus, start + (uint)(restore - 4), Sync, Pal);
        bus.RunTo(start + 52);
        bus.Glue.DisplayEnabled.Should().Be(early);
        bus.RunTo(start + 56);
        bus.Glue.DisplayEnabled.Should().BeTrue();
        bus.Glue.LineClocks.Should().Be(512);
    }

    private static bool NextLineDisplays(
        StModel model, int line, ReadOnlySpan<(int Clock, uint Address, int Value)> writes)
    {
        StBus bus = CreatePal(model);
        bus.RunToBeam(line, 4);
        ulong start = bus.Glue.LineStart;
        foreach (var (clock, address, value) in writes) { WriteAndStep(bus, start + (uint)clock, address, value); }
        bus.RunToBeam(line + 1, 200);
        return bus.Glue.DisplayEnabled;
    }

    private static StBus CreatePal(StModel model)
    {
        StBus bus = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Color);
        bus.WriteByte(0xFF_8001, 5);
        bus.WriteByte(Sync, Pal);
        bus.RunToBeam(0, 4);
        return bus;
    }

    private static int FetchBytes(StModel model, ReadOnlySpan<(int Clock, uint Address, int Value)> writes, int length = 512)
    {
        StBus bus = CreatePal(model);
        bus.RunToBeam(99, 480);
        ulong start = bus.Glue.LineStart + 512;
        bus.RunTo(start - 12);
        uint before = bus.MemoryController.VideoAddress;
        foreach (var (clock, address, value) in writes)
        {
            WriteAndStep(bus, (ulong)((long)start + clock), address, value);
        }

        bus.RunTo(start + 488);
        bus.Glue.LineClocks.Should().Be(length);
        return (int)(bus.MemoryController.VideoAddress - before);
    }

    private static void WriteAndStep(StBus bus, ulong clock, uint address, int value)
    {
        bus.RunTo(clock);
        var response = bus.Write(
            address, M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, address), (ushort)(value * 0x101));

        bus.RunTo(clock + 4 + (uint)response.WaitClocks);
    }
}
