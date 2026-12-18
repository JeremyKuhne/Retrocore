// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The ColecoVision against MAME's <c>coleco</c> (and <c>colecop</c> for PAL): OS7 run from power-on, instruction by
///  instruction, with each instruction's T-state count and registers.
/// </summary>
[TestClass]
public class ColecoVisionOracleTests
{
    /// <summary>
    ///  OS7 without a cartridge runs as MAME runs it for its first half second: its start-up, the sound chip's writes
    ///  and their waits, the frame NMIs and the screen asking for a cartridge.
    /// </summary>
    [TestMethod]
    public void Os7MatchesMame()
    {
        ColecoRoms roms = ColecoMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = ColecoMameTraces.Trace(0.5);
        expected.Count.Should().BeGreaterThan(100_000);

        ColecoVisionMachine machine = MameStart(roms);
        ColecoMameTraces.ShouldMatch(expected, ColecoMameTraces.Trace(machine, expected.Count));
    }

    /// <summary>
    ///  Ten seconds from power-on without a cartridge, OS7's screen asking for one is MAME's, dot for dot.
    /// </summary>
    [TestMethod]
    public void Os7ScreenMatchesMame()
    {
        ColecoRoms roms = ColecoMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = ColecoMameTraces.Screen(10);

        ColecoVisionMachine machine = MameStart(roms);
        machine.Run((ulong)(10.0 * ColecoTiming.ClockHertz));
        ShouldShow(machine, expected);
    }

    /// <summary>
    ///  Frogger (16K), which starts at once and runs from the frame interrupt, runs as MAME runs it for its first
    ///  second: 60 NMIs, from instructions and from HALT, each response 11 T-states, and the sound chip's writes.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   MAME's screen runs at the video display processor's clock halved in whole hertz, 5,369,317 Hz for
    ///   5,369,317.5, so its frames drift later against the Z80's clock, about a sixtieth of a master clock a frame.
    ///   After 79 frames it takes an NMI one HALT later than here; a second keeps clear of that.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void CartridgeMatchesMame()
    {
        ColecoRoms roms = ColecoMameTraces.LoadRomsOrSkip();
        byte[] cartridge = ColecoMameTraces.LoadCartridgeOrSkip("frogger", "frogger.1", "frogger.2");
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = ColecoMameTraces.Trace(1, cartridge);
        expected.Count(row => row.PC == 0x0066).Should().BeGreaterThan(50, "the frame interrupt runs the game");

        ColecoVisionMachine machine = MameStart(roms);
        machine.Bus.Cartridge = new(cartridge);
        ColecoMameTraces.ShouldMatch(expected, ColecoMameTraces.Trace(machine, expected.Count));
    }

    /// <summary>
    ///  Ten seconds from power-on, Smurf Rescue's title on OS7's screen is MAME's, dot for dot.
    /// </summary>
    [TestMethod]
    public void CartridgeScreenMatchesMame()
    {
        ColecoRoms roms = ColecoMameTraces.LoadRomsOrSkip();
        byte[] cartridge = ColecoMameTraces.LoadCartridgeOrSkip("smurf", "smurfrgc.1", "smurfrgc.2");
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = ColecoMameTraces.Screen(10, cartridge);

        ColecoVisionMachine machine = MameStart(roms);
        machine.Bus.Cartridge = new(cartridge);
        machine.Run((ulong)(10.0 * ColecoTiming.ClockHertz));
        ShouldShow(machine, expected);
    }

    /// <summary>
    ///  Ten seconds from power-on, the 31-in-1 multicart's menu, run from its last 32K game, is MAME's, dot for dot.
    /// </summary>
    [TestMethod]
    public void XIn1ScreenMatchesMame()
    {
        ColecoRoms roms = ColecoMameTraces.LoadRomsOrSkip();
        byte[] cartridge = ColecoMameTraces.LoadCartridgeOrSkip("31in1", "31in1-eprom-15012013-rev2.rom");
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = ColecoMameTraces.Screen(10, cartridge);

        ColecoVisionMachine machine = MameStart(roms);
        machine.Bus.Cartridge = new(cartridge);
        machine.Bus.Cartridge.Kind.Should().Be(ColecoCartridgeKind.XIn1);
        machine.Run((ulong)(10.0 * ColecoTiming.ClockHertz));
        ShouldShow(machine, expected);
        HashSet<int> colours = [];
        for (int y = 0; y < expected.Height; y++)
        {
            for (int x = 0; x < expected.Width; x++) { colours.Add(expected[x, y]); }
        }

        colours.Count.Should().BeGreaterThan(1, "the menu shows, not a blank screen");
    }

    /// <summary>
    ///  The PAL ColecoVision (MAME's <c>colecop</c>: its OS7 and the TMS9929A's 313 lines) runs OS7 as MAME runs it
    ///  for its first half second.
    /// </summary>
    [TestMethod]
    public void PalOs7MatchesMame()
    {
        ColecoRoms roms = ColecoMameTraces.LoadPalRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = ColecoMameTraces.Trace(0.5, system: "colecop");
        expected.Count.Should().BeGreaterThan(100_000);

        ColecoVisionMachine machine = MameStart(roms, Tms9918Model.Tms9929A);
        ColecoMameTraces.ShouldMatch(expected, ColecoMameTraces.Trace(machine, expected.Count));
    }

    /// <summary>
    ///  Ten seconds from power-on, the PAL ColecoVision's screen asking for a cartridge is MAME's, dot for dot.
    /// </summary>
    [TestMethod]
    public void PalOs7ScreenMatchesMame()
    {
        ColecoRoms roms = ColecoMameTraces.LoadPalRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = ColecoMameTraces.Screen(10, system: "colecop");

        ColecoVisionMachine machine = MameStart(roms, Tms9918Model.Tms9929A);
        machine.Run((ulong)(10.0 * ColecoTiming.ClockHertz));
        ShouldShow(machine, expected);
    }

    /// <summary>
    ///  On the PAL ColecoVision, Frogger runs as MAME runs it for its first second: 50 frame NMIs a second, the
    ///  TMS9929A's 313 lines.
    /// </summary>
    [TestMethod]
    public void PalCartridgeMatchesMame()
    {
        ColecoRoms roms = ColecoMameTraces.LoadPalRomsOrSkip();
        byte[] cartridge = ColecoMameTraces.LoadCartridgeOrSkip("frogger", "frogger.1", "frogger.2");
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = ColecoMameTraces.Trace(1, cartridge, "colecop");
        expected.Count(row => row.PC == 0x0066).Should().BeInRange(45, 51, "the frame interrupt comes 50 times a second");

        ColecoVisionMachine machine = MameStart(roms, Tms9918Model.Tms9929A);
        machine.Bus.Cartridge = new(cartridge);
        ColecoMameTraces.ShouldMatch(expected, ColecoMameTraces.Trace(machine, expected.Count));
    }

    /// <summary>
    ///  Ten seconds from power-on, Smurf Rescue's title on the PAL ColecoVision is MAME's, dot for dot.
    /// </summary>
    [TestMethod]
    public void PalCartridgeScreenMatchesMame()
    {
        ColecoRoms roms = ColecoMameTraces.LoadPalRomsOrSkip();
        byte[] cartridge = ColecoMameTraces.LoadCartridgeOrSkip("smurf", "smurfrgc.1", "smurfrgc.2");
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = ColecoMameTraces.Screen(10, cartridge, "colecop");

        ColecoVisionMachine machine = MameStart(roms, Tms9918Model.Tms9929A);
        machine.Bus.Cartridge = new(cartridge);
        machine.Run((ulong)(10.0 * ColecoTiming.ClockHertz));
        ShouldShow(machine, expected);
    }

    // The Z80's registers come up undefined; these are MAME's power-on values.
    private static ColecoVisionMachine MameStart(ColecoRoms roms, Tms9918Model video = Tms9918Model.Tms9928A)
    {
        ColecoVisionMachine machine = new(roms, video);
        machine.Processor.Registers = machine.Processor.Registers with
        {
            A = 0x00,
            F = 0x40,
            IX = 0xFFFF,
            IY = 0xFFFF,
            SP = 0x0000
        };

        return machine;
    }

    // Every dot of the frame MAME's snapshot has.
    private static void ShouldShow(ColecoVisionMachine machine, PngImage expected)
    {
        Tms9918 video = machine.Bus.Video;
        expected.Width.Should().Be(video.Width);
        expected.Height.Should().Be(video.Height);
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned: true);
        int differences = 0;
        for (int y = 0; y < video.Height; y++)
        {
            for (int x = 0; x < video.Width; x++)
            {
                int offset = ((y * video.Width) + x) * 4;
                int colour = (pixels[offset] << 16) | (pixels[offset + 1] << 8) | pixels[offset + 2];
                if (colour != expected[x, y]) { differences++; }
            }
        }

        differences.Should().Be(0);
    }
}
