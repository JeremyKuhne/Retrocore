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
    public void DetectorAnswersFollowThePublishedComparisons()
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
    public void DetectorStimulusFetchesTheExpectedBytes(string id, int bytes) =>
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

    private static StBus CreatePal(StModel model)
    {
        StBus bus = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize], StMonitor.Color);
        bus.WriteByte(0xFF_8001, 5);
        bus.WriteByte(Sync, Pal);
        bus.RunToBeam(0, 4);
        return bus;
    }

    private static int FetchBytes(StModel model, ReadOnlySpan<(int Clock, uint Address, int Value)> writes)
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
