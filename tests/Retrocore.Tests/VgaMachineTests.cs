// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  IBM's VGA card with its own BIOS, in the PC and in the AT with each of its three BIOSes. These need the dumps: the
///  <c>ibm_vga</c> set beside the machines' own.
/// </summary>
[TestClass]
public class VgaMachineTests
{
    // Where the BIOS writes the monitor's kind, with bit 0 for a VGA that works.
    private const uint VgaFlags = 0x489;

    // The BIOS beeps here when one of its tests of the card fails.
    private const uint BiosBeep = 0xC0590;

    // The boot sector's words: the mode to set, or FFh when it is done, and a dot's color, column and row.
    private const uint ModeWord = 0x600;
    private const uint ColorWord = 0x601;
    private const uint ColumnWord = 0x602;
    private const uint RowWord = 0x604;

    /// <summary>
    ///  The card's BIOS finds its timing, its outputs, its memory and its color table good, and knows the monitor.
    /// </summary>
    /// <param name="machine">PC, or the AT's BIOS by its date.</param>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow("PC", VgaMonitor.Color)]
    [DataRow("PC", VgaMonitor.Monochrome)]
    [DataRow("AT 1984", VgaMonitor.Color)]
    [DataRow("AT 1985-06", VgaMonitor.Monochrome)]
    [DataRow("AT 1985-11", VgaMonitor.Color)]
    public void BiosFindsTheCardGood(string machine, VgaMonitor monitor)
    {
        VgaComputer computer = new(machine, monitor, BootSector);
        bool isMonochrome = monitor == VgaMonitor.Monochrome;
        for (int step = 0; computer.Machine.Peek(ModeWord) != 0xFF; step++)
        {
            computer.StepInstruction();
            computer.Machine.Cpu.ProgramCounter.Should().NotBe(BiosBeep);
            step.Should().BeLessThan(60_000_000);
        }

        computer.Machine.Peek(0x449).Should().Be((byte)(isMonochrome ? 0x07 : 0x03));
        (computer.Machine.Peek(0x487) & 0x02).Should().Be(isMonochrome ? 0x02 : 0x00);
        (computer.Machine.Peek(VgaFlags) & 0x05).Should().Be(isMonochrome ? 0x05 : 0x01);
        computer.Video.IsEnabled.Should().BeTrue();
    }

    /// <summary>
    ///  Every mode of the BIOS shows a character that it writes at the picture's upper left corner, and in graphics a
    ///  dot that it writes at the lower right one, on both monitors.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow(VgaMonitor.Color)]
    [DataRow(VgaMonitor.Monochrome)]
    public void EveryModeShows(VgaMonitor monitor)
    {
        // The mode; the border's dots and lines; the picture's, of the monitor's and of the program's; a character's
        // lines; and the dot's color as it shows on the color monitor.
        (byte Mode, int X, int Y, int Width, int Height, int Columns, int Rows, int Lines, uint Dot)[] modes =
        [
            (0x00, 18, 7, 720, 400, 0, 0, 16, 0),
            (0x01, 18, 7, 720, 400, 0, 0, 16, 0),
            (0x02, 9, 7, 720, 400, 0, 0, 16, 0),
            (0x03, 9, 7, 720, 400, 0, 0, 16, 0),
            (0x04, 16, 7, 640, 400, 320, 200, 8, 0x55FFFF),
            (0x05, 16, 7, 640, 400, 320, 200, 8, 0x55FFFF),
            (0x06, 8, 7, 640, 400, 640, 200, 8, 0xFFFFFF),
            (0x07, 9, 7, 720, 400, 0, 0, 16, 0),
            (0x0D, 16, 7, 640, 400, 320, 200, 8, 0x0000AA),
            (0x0E, 8, 7, 640, 400, 640, 200, 8, 0x0000AA),
            (0x0F, 8, 6, 640, 350, 640, 350, 14, 0xAAAAAA),
            (0x10, 8, 6, 640, 350, 640, 350, 14, 0x0000AA),
            (0x11, 8, 8, 640, 480, 640, 480, 16, 0xFFFFFF),
            (0x12, 8, 8, 640, 480, 640, 480, 16, 0x0000AA),
            (0x13, 8, 7, 640, 400, 320, 200, 8, 0xFFFF00)
        ];

        bool isColor = monitor == VgaMonitor.Color;
        VgaComputer computer = new("PC", monitor, BootSector);
        computer.RunUntil(() => computer.Machine.Peek(ModeWord) == 0xFF, seconds: 30);
        foreach ((byte mode, int x, int y, int width, int height, int columns, int rows, int lines, uint dot) in modes)
        {
            // The equipment word chooses between the monochrome modes and the others, on either monitor.
            byte equipment = (byte)((computer.Machine.Peek(0x410) & 0xCF) | (mode is 0x07 or 0x0F ? 0x30 : 0x20));
            computer.Poke(0x410, equipment);
            computer.Poke(ColorWord, (byte)(columns == 0 ? 0xFF : mode == 0x13 ? 0x2C : 0x01));
            computer.Poke(ColumnWord, (byte)(columns - 1), (byte)((columns - 1) >> 8));
            computer.Poke(RowWord, (byte)(rows - 1), (byte)((rows - 1) >> 8));
            computer.Poke(ModeWord, mode);
            computer.RunUntil(() => computer.Machine.Peek(ModeWord) == 0xFF, seconds: 5);
            computer.Run(tenths: 1);
            computer.Machine.Peek(0x449).Should().Be(mode);

            Vga video = computer.Video;
            string name = $"mode {mode:X2}h";
            (video.Width, video.Height).Should().Be((width + (2 * x), height + (2 * y)), name);
            uint[] pixels = Pixels(video);
            int dotLines = rows == 200 || lines == 8 ? 2 : 1;
            int dotWidth = columns == 320 || mode < 2 ? 2 : 1;
            uint ink = columns == 0 ? 0xAAAAAAu : 0xFFFFFF;
            byte[] shape = new byte[lines];
            for (int line = 0; line < lines; line++)
            {
                for (int bit = 0; bit < 8; bit++)
                {
                    uint pixel = pixels[((y + (line * dotLines)) * video.Width) + x + (bit * dotWidth)];
                    if (isColor) { pixel.Should().BeOneOf([0u, ink], name); }
                    shape[line] |= (byte)(pixel == 0 ? 0 : 0x80 >> bit);
                }
            }

            Convert.ToHexString(shape).Should().Be(
                lines switch
                {
                    8 => "3078CCCCFCCCCC00",
                    14 => "000010386CC6C6FEC6C6C6000000",
                    _ => "000010386CC6C6FEC6C6C6C600000000"
                },
                name);

            if (columns == 0) { continue; }
            uint last = pixels[((y + height - 1) * video.Width) + x + width - 1];
            if (isColor)
            {
                last.Should().Be(dot, name);
            }
            else
            {
                (last & 0xFF).Should().BePositive(name);
                last.Should().Be((last & 0xFF) * 0x010101, name);
            }
        }
    }

    /// <summary>
    ///  PC DOS 3.30 starts.
    /// </summary>
    /// <param name="machine">PC, or the AT's BIOS by its date.</param>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow("PC", VgaMonitor.Color)]
    [DataRow("PC", VgaMonitor.Monochrome)]
    [DataRow("AT 1984", VgaMonitor.Color)]
    [DataRow("AT 1985-06", VgaMonitor.Color)]
    [DataRow("AT 1985-11", VgaMonitor.Monochrome)]
    public void DosStarts(string machine, VgaMonitor monitor)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_MEDIA");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_MEDIA isn't set."); }
        VgaComputer computer = new(machine, monitor, File.ReadAllBytes(Path.Join(folder, "pcdos330-disk1.img")));
        computer.RunUntil(
            () => computer.Screen.Any(line => line.StartsWith("Enter new date", StringComparison.Ordinal)),
            seconds: 60);
    }

    // Sets the mode at 600h, writes "AB" in color 15, and a dot. XOR AX,AX; MOV DS,AX; MOV AL,FFh; MOV [600h],AL; then
    // for good: SUB AH,AH; MOV AL,[600h]; CMP AL,FFh; JE; INT 10h; MOV AX,0E41h; MOV BX,000Fh; INT 10h; MOV AX,0E42h;
    // INT 10h; MOV AL,[601h]; CMP AL,FFh; JE; MOV AH,0Ch; MOV CX,[602h]; MOV DX,[604h]; INT 10h; MOV BYTE [600h],FFh.
    private static byte[] BootSector
    {
        get
        {
            byte[] image = new byte[360 * 1024];
            Convert.FromHexString(
                "31C08ED8B0FFA200062AE4A000063CFF74F7CD10B8410EBB0F00CD10"
                    + "B8420ECD10A001063CFF740CB40C8B0E02068B160406CD10C6060006FFEBCE").CopyTo(image, 0);

            image[510] = 0x55;
            image[511] = 0xAA;
            return image;
        }
    }

    private static uint[] Pixels(Vga video)
    {
        byte[] bitmap = video.RenderBitmap();
        uint[] pixels = new uint[bitmap.Length / 4];
        for (int index = 0; index < pixels.Length; index++)
        {
            int dot = index * 4;
            pixels[index] = (uint)((bitmap[dot] << 16) | (bitmap[dot + 1] << 8) | bitmap[dot + 2]);
        }

        return pixels;
    }
}
