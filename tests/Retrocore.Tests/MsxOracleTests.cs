// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Msx;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The MSX against MAME's <c>svi728</c>, a PAL machine there: the BIOS run from power-on, instruction by instruction
///  with each one's T-state count and registers, and the screens that it and cartridges come to.
/// </summary>
[TestClass]
public class MsxOracleTests
{
    /// <summary>
    ///  The BIOS runs as MAME runs it for its first 1.6 seconds: its search for RAM and for cartridges, its tables,
    ///  the start of BASIC and the frame interrupts from then on.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   MAME's screen runs at the video display processor's clock halved in whole hertz, 5,369,317 Hz for 5,369,317.5,
    ///   so its frames drift later against the Z80's clock, about a clock of the processor's crystal a second. After 82
    ///   frames it takes an interrupt an instruction later than here; 1.6 seconds end before that.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void BiosMatchesMame()
    {
        MsxRoms roms = MsxMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = MsxMameTraces.Trace(1.6);
        expected.Count(row => row.PC == 0x0038).Should().BeGreaterThan(20, "the frame interrupt runs");
        ColecoMameTraces.ShouldMatch(expected, MsxMameTraces.Trace(MsxMameTraces.MameStart(roms), expected.Count));
    }

    /// <summary>
    ///  The screen after 7.9 seconds, or for a game a frame later, is MAME's, dot for dot:
    ///  BASIC's prompt with no cartridge, else the game's. At 8 seconds the Antarctic starts to scroll, a dot a frame,
    ///  and the frames' clocks have drifted apart; so a game that moves by then can be a frame behind MAME's.
    /// </summary>
    /// <param name="name">The game's name in MAME's list, or empty for none.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow("antarct")]
    [DataRow("goonies")]
    [DataRow("doordoor")]
    [DataRow("kingval")]
    [DataRow("yiear")]
    [DataRow("pacman")]
    [DataRow("gradius")]
    [DataRow("a1spirit")]
    [DataRow("f1spirit")]
    [DataRow("1942")]
    [DataRow("dquest")]
    [DataRow("megamit")]
    [DataRow("blckony2")]
    [DataRow("galforce")]
    [DataRow("xanadu")]
    [DataRow("gmaster2")]
    [DataRow("rtype")]
    public void ScreenMatchesMame(string name)
    {
        MsxRoms roms = MsxMameTraces.LoadRomsOrSkip();
        byte[]? cartridge = name.Length == 0 ? null : MsxMameTraces.LoadMediaOrSkip("msx1_cart", name);
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = MsxMameTraces.Screen(7.9, cartridge is null ? null : name);
        MsxMachine machine = MsxMameTraces.MameStart(roms);
        if (cartridge is not null) { machine.Bus.Cartridge = new(cartridge); }
        machine.Run((ulong)(7.9 * MsxTiming.ClockHertz));

        int differences = Differences(machine.Bus.Video, expected);
        if (differences != 0 && cartridge is not null)
        {
            machine.Run((ulong)machine.Bus.Video.CyclesPerFrame);
            differences = Differences(machine.Bus.Video, expected);
        }

        differences.Should().Be(0);
    }

    /// <summary>
    ///  The screen with a disk interface, after 16 seconds, is MAME's: MSX-DOS asking for the date, or without a disk
    ///  Disk BASIC asking for it.
    /// </summary>
    /// <param name="version">Part of the MSX-DOS disk's name, or empty for no disk.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow("v1.8")]
    [DataRow("v1.03")]
    public void DiskScreenMatchesMame(string version)
    {
        MsxRoms roms = MsxMameTraces.LoadRomsOrSkip();
        MsxDiskInterface disks = MsxMameTraces.LoadDiskInterface();
        byte[]? image = version.Length == 0 ? null : MsxMameTraces.LoadDosOrSkip(version);
        ColecoMameTraces.SkipWithoutMame();
        MsxMameTraces.SkipWithoutDiskInterface();
        PngImage expected = MsxMameTraces.Screen(16, "fscf351", image);
        if (image is not null) { disks.Chip.Insert(0, StDiskFormat.Read(image)); }
        MsxMachine machine = MsxMameTraces.MameStart(roms, disks);
        machine.Run(16UL * MsxTiming.ClockHertz);
        Differences(machine.Bus.Video, expected).Should().Be(0);
    }

    /// <summary>
    ///  The CX5MU, an NTSC machine, runs as MAME runs it for its first 1.4 seconds, without its FM unit.
    ///  Then the frames have drifted apart, as <see cref="BiosMatchesMame"/> says.
    /// </summary>
    [TestMethod]
    public void Cx5muMatchesMame()
    {
        (MsxRoms roms, _) = MsxMameTraces.LoadCx5mOrSkip(pal: false);
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = MsxMameTraces.Trace(1.4, "cx5mu");
        MsxMachine machine = MsxMameTraces.MameStartCx5mu(roms, unit: null);
        ColecoMameTraces.ShouldMatch(expected, MsxMameTraces.Trace(machine, expected.Count));
    }

    /// <summary>
    ///  <c>CALL MUSIC</c> shows the synthesizer's screen that MAME shows, whose arrow blinks.
    /// </summary>
    [TestMethod]
    public void CallMusicMatchesMame()
    {
        (MsxRoms roms, MsxFmUnit unit) = MsxMameTraces.LoadCx5mOrSkip(pal: false);
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = MsxMameTraces.Screen(12, system: "cx5mu", typed: "call music\n");
        MsxMachine machine = MsxMameTraces.MameStartCx5mu(roms, unit);
        machine.Run(5UL * MsxTiming.ClockHertz);
        foreach (char character in "call music\r") { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        machine.Run(6UL * MsxTiming.ClockHertz);
        int differences = Differences(machine.Bus.Video, expected);
        for (int frame = 0; frame < 60 && differences != 0; frame++)
        {
            machine.Run((ulong)machine.Bus.Video.CyclesPerFrame);
            differences = Differences(machine.Bus.Video, expected);
        }

        differences.Should().Be(0);
    }

    // The dots that differ from MAME's picture, which has the CAPS LOCK light beside the screen, on the left.
    private static int Differences(IVideoSource video, PngImage expected)
    {
        int left = expected.Width - video.Width;
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned: true);
        int differences = 0;
        HashSet<int> colours = [];
        for (int y = 0; y < video.Height; y++)
        {
            for (int x = 0; x < video.Width; x++)
            {
                int offset = ((y * video.Width) + x) * 4;
                int colour = (pixels[offset] << 16) | (pixels[offset + 1] << 8) | pixels[offset + 2];
                colours.Add(colour);
                if (colour != expected[left + x, y]) { differences++; }
            }
        }

        colours.Count.Should().BeGreaterThan(1, "something shows");
        return differences;
    }
}
