// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Msx;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The FS-A1WX against MAME's <c>fsa1wx</c>: the BIOS run from power-on, instruction by instruction, the built-in
///  programs' menu, and the screens that BASIC programs on a disk come to in the MSX2+'s own modes.
/// </summary>
/// <remarks>
///  <para>
///   MAME's machine doesn't get to BASIC's prompt without a disk: its controller doesn't have the drive's READY.
///  </para>
///  <para>
///   Three things in which the model's V9958 differs from MAME's are left out: MAME doesn't scroll to the side, its
///   sprites have the fixed colors of SCREEN 8 in the YJK modes too, and a transparent dot there shows the border's
///   palette color. Its five bits of a YJK color become eight by another rounding, at most one step off.
///  </para>
/// </remarks>
[TestClass]
public class FsA1wxOracleTests
{
    private const string System = "fsa1wx";

    /// <summary>
    ///  The BIOS runs as MAME runs it at first: its search of the slots, both expanded ones among them, for RAM and ROMs.
    /// </summary>
    [TestMethod]
    public void BiosMatchesMame()
    {
        (MsxRoms roms, MsxTc8566DiskInterface disks) = MsxMameTraces.LoadWxOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = MsxMameTraces.Trace(1.0, System);
        MsxMachine machine = MsxMameTraces.MameStartWx(roms, disks);
        ColecoMameTraces.ShouldMatch(expected, MsxMameTraces.Trace(machine, expected.Count));
    }

    /// <summary>
    ///  With the program switch on, a start comes to the built-in programs' menu, which is MAME's dot for dot: the
    ///  firmware's banks and the Kanji ROM.
    /// </summary>
    [TestMethod]
    public void MenuMatchesMame()
    {
        (MsxRoms roms, MsxTc8566DiskInterface disks) = MsxMameTraces.LoadWxOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = MsxMameTraces.Screen(25, system: System, programs: true);
        MsxMachine machine = MsxMameTraces.MameStartWx(roms, disks);
        (machine.Bus.PanasonicPorts ?? throw new AssertFailedException()).ProgramSwitch = true;
        machine.Run(25UL * MsxTiming.ClockHertz);
        MsxMameTraces.Differences(machine.Bus.Video, expected, isText: false).Should().Be(0);
    }

    /// <summary>
    ///  BASIC 3.0's drawing is MAME's, dot for dot: the modes whose dots share their colors by fours, scrolling, and
    ///  Kanji.
    /// </summary>
    /// <param name="name">What it draws.</param>
    [TestMethod]
    [DataRow("prompt")]
    [DataRow("screen 5")]
    [DataRow("screen 8")]
    [DataRow("screen 10")]
    [DataRow("screen 11")]
    [DataRow("screen 12")]
    [DataRow("scroll")]
    [DataRow("kanji")]
    public void DrawingMatchesMame(string name)
    {
        const string Bars = "20 FOR I=0 TO 255:LINE(I,0)-(I,120),(I*7) AND 255:NEXT\n";
        const string Shapes = "30 CIRCLE(60,160),40,2:PAINT(60,160),1,2:LINE(110,130)-(240,200),3,B\n";
        const string Sprites =
            "40 SPRITE$(0)=STRING$(8,255):FOR I=0 TO 9:PUT SPRITE I,(20+I*12,150),8+(I AND 7),0:NEXT\n";

        string program = name switch
        {
            "prompt" => "10 COLOR 15,4,7\n20 PRINT \"MSX2+\":END\n",
            "screen 5" => "10 SCREEN 5\n20 FOR I=0 TO 255:LINE(I,0)-(I,120),(I\\16):NEXT\n" + Shapes + Sprites,
            "screen 8" => "10 SCREEN 8\n" + Bars + Shapes + Sprites,
            "screen 10" => "10 SCREEN 10\n" + Shapes,
            "screen 11" => "10 SCREEN 11\n" + Bars.Replace("255:NEXT", "255 OR 16:NEXT") + Shapes,
            "screen 12" => "10 SCREEN 12\n" + Bars + Shapes,
            "scroll" => "10 SCREEN 8\n" + Bars + Shapes + "50 SET SCROLL 0,20\n",
            _ => "10 CALL KANJI0\n20 PRINT CHR$(&H93);CHR$(&HFA);CHR$(&H96);CHR$(&H7B);CHR$(&H8C);CHR$(&HEA)\n"
        };

        (MsxRoms roms, MsxTc8566DiskInterface disks) = MsxMameTraces.LoadWxOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        byte[] disk = MsxMameTraces.ProgramDisk(name == "prompt" ? program : program + "990 GOTO 990\n");
        PngImage expected = MsxMameTraces.Screen(45, disk: disk, system: System);
        disks.Chip.Insert(0, StDiskFormat.Read(disk));
        MsxMachine machine = MsxMameTraces.MameStartWx(roms, disks);
        machine.Run(45UL * MsxTiming.ClockHertz);
        int tolerance = name is "screen 10" or "screen 11" or "screen 12" ? 1 : 0;
        MsxMameTraces.Differences(machine.Bus.Video, expected, isText: false, tolerance).Should().Be(0);
    }
}
