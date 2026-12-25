// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines;
using Retrocore.Machines.Msx;
using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The NMS 8250 against MAME's <c>nms8250</c>: the BIOS run from power-on, instruction by instruction with each one's
///  T-state count and registers, and the screens that MSX-DOS and BASIC programs in each of the MSX2's modes come to.
/// </summary>
[TestClass]
public class Msx2OracleTests
{
    private const string System = "nms8250";

    /// <summary>
    ///  The BIOS runs as MAME runs it for its first 1.8 seconds: its search of the slots for RAM and ROMs, the
    ///  mapper's and the clock chip's setting up, the extension ROM's routines and the first frame interrupts.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Soon after, the BIOS waits for a command of the V9938, whose times the data book doesn't give, and the two
    ///   take different ones. Bits that the program doesn't use are not compared (<c>Masked</c>).
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void BiosMatchesMame()
    {
        (MsxRoms roms, MsxDiskInterface disks) = MsxMameTraces.LoadNmsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = Masked(MsxMameTraces.Trace(1.8, System));
        expected.Count(row => row.PC == 0x0038).Should().BeGreaterThan(20, "the frame interrupt runs");
        MsxMachine machine = MsxMameTraces.MameStartNms(roms, disks);
        ColecoMameTraces.ShouldMatch(expected, Masked(MsxMameTraces.Trace(machine, expected.Count)));
    }

    /// <summary>
    ///  Without a disk, Disk BASIC's prompt is MAME's, and with MSX-DOS's, its prompt.
    /// </summary>
    /// <param name="version">Part of the MSX-DOS disk's name, or empty for no disk.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow("v1.8")]
    public void PromptMatchesMame(string version)
    {
        byte[]? disk = version.Length == 0 ? null : MsxMameTraces.LoadDosOrSkip(version);
        ShouldMatch(disk, seconds: 14, isText: true);
    }

    /// <summary>
    ///  BASIC's drawing in each mode is MAME's, dot for dot: lines, boxes, circles, painting and copies, which the
    ///  V9938's commands do in the bit map modes, sprites and their colors a line, and the palette.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   In mode 8 the sprites have only colors 8 to 15: MAME's 4 to 7 have a brighter green than the data book's table
    ///   (page 98), which the model follows.
    ///  </para>
    /// </remarks>
    /// <param name="mode">SCREEN's mode, or 0 for 80 columns.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    [DataRow(5)]
    [DataRow(6)]
    [DataRow(7)]
    [DataRow(8)]
    public void DrawingMatchesMame(int mode)
    {
        string sprites =
            "100 SPRITE$(0)=CHR$(24)+CHR$(60)+CHR$(126)+CHR$(255)+CHR$(255)+CHR$(126)+CHR$(60)+CHR$(24)\n"
                + "110 FOR I=0 TO 9:PUT SPRITE I,(20+I*12,150),"
                + (mode == 8 ? "8+(I AND 7)" : "I+3")
                + ",0:NEXT\n";

        const string Copies =
            "50 COPY(20,60)-(100,140) TO (150,100),0,XOR\n60 COPY(0,0)-(50,20) TO (200,190)\n"
                + "70 COLOR=(3,7,2,5):COLOR=(4,1,1,1)\n";

        string lineColors = mode == 8
            ? ""
            : "120 COLOR SPRITE$(2)=CHR$(1)+CHR$(2)+CHR$(3)+CHR$(4)+CHR$(5)+CHR$(6)+CHR$(7)+CHR$(8)\n";

        string program = mode switch
        {
            0 => "10 SCREEN 0:WIDTH 80:COLOR 10,5,8\n20 FOR I=0 TO 20:PRINT \"LINE\";I;STRING$(60,33+I):NEXT\n",
            1 => "10 COLOR 15,4,7:SCREEN 1:WIDTH 32\n20 FOR I=33 TO 126:PRINT CHR$(I);:NEXT\n" + sprites,
            2 or 3 => $"10 COLOR 15,4,7:SCREEN {mode}\n20 CIRCLE(60,100),30,8\n30 LINE(0,0)-(255,191),3\n" + sprites,
            4 => "10 COLOR 15,4,7:SCREEN 4,3\n20 CIRCLE(60,100),30,8\n30 LINE(0,0)-(255,191),3\n"
                + sprites
                + lineColors,
            _ => $"10 COLOR 15,1,4:SCREEN {mode}\n20 FOR I=0 TO 15:LINE(I*16,0)-STEP(15,40),I*{(mode == 8 ? 17 : 1)},BF:NEXT\n"
                + "30 CIRCLE(60,100),40,2:PAINT(60,100),1,2\n40 LINE(100,60)-(250,180),3:LINE(110,70)-(140,90),2,B\n"
                + Copies
                + sprites
                + lineColors
        };

        ShouldMatch(Disk(program + "990 GOTO 990\n"), seconds: 40, isText: mode == 0);
    }

    /// <summary>
    ///  With Konami's Game Master 2 in the first slot and a game of theirs in the second, the screen is MAME's, the Game
    ///  Master's menu, whose first choice starts the game. The game's alone there is MAME's too.
    /// </summary>
    /// <param name="first">The first slot's cartridge in MAME's list, or empty for none.</param>
    /// <param name="second">The second's.</param>
    /// <param name="seconds">The emulated seconds until the menu or the title.</param>
    [TestMethod]
    [DataRow("gmaster2", "gradius", 24)]
    [DataRow("", "gradius", 14)]
    public void CartridgesMatchMame(string first, string second, int seconds)
    {
        (MsxRoms roms, MsxDiskInterface disks) = MsxMameTraces.LoadNmsOrSkip();
        byte[]? firstImage = first.Length == 0 ? null : MsxMameTraces.LoadMediaOrSkip("msx1_cart", first);
        byte[] secondImage = MsxMameTraces.LoadMediaOrSkip("msx1_cart", second);
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = MsxMameTraces.Screen(seconds, firstImage is null ? null : first, disk: null, System, second);
        MsxMachine machine = MsxMameTraces.MameStartNms(roms, disks);
        if (firstImage is not null) { machine.Bus.Cartridge = new(firstImage); }
        machine.Bus.SecondCartridge = new(secondImage);
        machine.Run((ulong)seconds * MsxTiming.ClockHertz);
        Differences(machine.Bus.Video, expected, isText: false).Should().Be(0);
        if (firstImage is null) { return; }
        machine.Bus.Typing.Type(' ').Should().BeTrue();
        machine.Run(10UL * MsxTiming.ClockHertz);
        PngImage title = MsxMameTraces.Screen(14, cartridge: null, disk: null, System, second);
        Differences(machine.Bus.Video, title, isText: false).Should().BeLessThan(400, "only the pointer at the choice blinks");
    }

    // A disk whose program Disk BASIC runs as it starts.
    private static byte[] Disk(string program)
    {
        byte[] blank = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx"), ".dsk");
        FatVolume volume = FatVolume.Read(blank, FatMedium.Floppy) ?? throw new AssertFailedException();
        return volume.Write("AUTOEXEC.BAS", Encoding.ASCII.GetBytes(program.Replace("\n", "\r\n") + "\x1A"));
    }

    private static void ShouldMatch(byte[]? disk, int seconds, bool isText)
    {
        (MsxRoms roms, MsxDiskInterface disks) = MsxMameTraces.LoadNmsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = MsxMameTraces.Screen(seconds, cartridge: null, disk, System);
        if (disk is not null) { disks.Chip.Insert(0, StDiskFormat.Read(disk)); }
        MsxMachine machine = MsxMameTraces.MameStartNms(roms, disks);
        machine.Run((ulong)seconds * MsxTiming.ClockHertz);
        Differences(machine.Bus.Video, expected, isText).Should().Be(0);
    }

    // The dots that differ from MAME's picture, which has its lights at the left and less of the border. The data book
    // has the text modes' picture start 36 clocks, 18 of these dots, after the others', and MAME 16.
    private static int Differences(IVideoSource video, PngImage expected, bool isText)
    {
        const int Lights = 40;
        const int Top = 10;
        int left = isText ? 14 : 12;
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned: true);
        HashSet<int> colors = [];
        int differences = 0;
        for (int y = 0; y < expected.Height; y++)
        {
            for (int x = Lights; x < expected.Width; x++)
            {
                int offset = (((y + Top) * video.Width) + x - Lights + left) * 4;
                int color = (pixels[offset] << 16) | (pixels[offset + 1] << 8) | pixels[offset + 2];
                colors.Add(color);
                if (color != expected[x, y]) { differences++; }
            }
        }

        colors.Count.Should().BeGreaterThan(1, "something shows");
        return differences;
    }

    // Leaves out what the two read differently and the BIOS drops. At $1CD8 it has just read the clock chip, whose high
    // four bits are 0 in MAME, where the board pulls them up. From $148E its interrupt handler has the V9938's status
    // register 0, of which it tests bits 5 to 7: the others number the sprite too many on a line, and with none MAME has
    // 0 there and the model 31, the last looked at.
    private static List<ColecoTraceRow> Masked(List<ColecoTraceRow> rows) => [.. rows.Select(Masked)];

    private static ColecoTraceRow Masked(ColecoTraceRow row) => row.PC switch
    {
        0x1CD8 => row with { AF = (ushort)(row.AF & 0x0FFF) },
        0x148E or 0x148F or (>= 0x0C50 and <= 0x0C5A) or 0xFD9F => row with { AF = (ushort)(row.AF & 0xE000) },
        _ => row
    };
}
