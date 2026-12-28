// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  IBM's VGA card with its own BIOS, in the PC, in the AT with each of its three BIOSes and in the Tandy 1000 SX, all
///  of them the SDK's builds.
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
    /// <param name="machine">PC, SX, or the AT's BIOS by its date.</param>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow("PC", VgaMonitor.Color)]
    [DataRow("PC", VgaMonitor.Monochrome)]
    [DataRow("AT 1984", VgaMonitor.Color)]
    [DataRow("AT 1985-06", VgaMonitor.Monochrome)]
    [DataRow("AT 1985-11", VgaMonitor.Color)]
    [DataRow("SX", VgaMonitor.Color)]
    [DataRow("SX", VgaMonitor.Monochrome)]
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
    ///  The Tandy 1000 SX's BIOS turns the board's own video off for a color VGA, and gives DOS the memory that the
    ///  board's screen had. With a monochrome one the board's video stays on beside it. It writes the board's pages
    ///  where the VGA's BIOS keeps which displays there are.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    /// <param name="control">What the BIOS writes to port A0h: bit 0 turns the board's video off.</param>
    /// <param name="equipment">The display in the equipment word.</param>
    /// <param name="kilobytes">The memory for programs, of 256K.</param>
    [TestMethod]
    [DataRow(VgaMonitor.Color, 0x03, 0x20, 256)]
    [DataRow(VgaMonitor.Monochrome, 0x02, 0x30, 240)]
    public void TheSxsVideoMakesRoom(VgaMonitor monitor, int control, int equipment, int kilobytes)
    {
        VgaComputer computer = new("SX", monitor, BootSector);
        computer.RunUntil(() => computer.Machine.Peek(ModeWord) == 0xFF, seconds: 30);
        Tandy1000Bus bus = ((Tandy1000Machine)computer.Machine).Bus;
        ((int)bus.MemoryControl).Should().Be(control);
        (bus.Peek(0x410) & 0x30).Should().Be(equipment);
        (bus.Peek(0x413) | (bus.Peek(0x414) << 8)).Should().Be(kilobytes);
        bus.Peek(0x48A).Should().Be(0x3F);
    }

    /// <summary>
    ///  Every mode of the BIOS shows a character that it writes at the picture's upper left corner, and in graphics a
    ///  dot that it writes at the lower right one, on both monitors.
    /// </summary>
    /// <param name="machine">PC or SX. With the monochrome monitor the SX's own video is on too.</param>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow("PC", VgaMonitor.Color)]
    [DataRow("PC", VgaMonitor.Monochrome)]
    [DataRow("SX", VgaMonitor.Color)]
    [DataRow("SX", VgaMonitor.Monochrome)]
    public void EveryModeShows(string machine, VgaMonitor monitor)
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
        VgaComputer computer = new(machine, monitor, BootSector);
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
    ///  PC DOS 3.30 starts, and Tandy's MS-DOS 3.20 on the SX.
    /// </summary>
    /// <param name="machine">PC, SX, or the AT's BIOS by its date.</param>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow("PC", VgaMonitor.Color)]
    [DataRow("PC", VgaMonitor.Monochrome)]
    [DataRow("AT 1984", VgaMonitor.Color)]
    [DataRow("AT 1985-06", VgaMonitor.Color)]
    [DataRow("AT 1985-11", VgaMonitor.Monochrome)]
    [DataRow("SX", VgaMonitor.Color)]
    [DataRow("SX", VgaMonitor.Monochrome)]
    public void DosStarts(string machine, VgaMonitor monitor)
    {
        (string variable, string disk) = machine == "SX"
            ? ("RETROCORE_TANDY1000_MEDIA", "msdos320-disk1.img")
            : ("RETROCORE_IBMPC_MEDIA", "pcdos330-disk1.img");

        string? folder = Environment.GetEnvironmentVariable(variable);
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive($"{variable} isn't set."); }
        VgaComputer computer = new(machine, monitor, File.ReadAllBytes(Path.Join(folder, disk)));
        computer.RunUntil(
            () => computer.Screen.Any(line => line.StartsWith("Enter new date", StringComparison.Ordinal)),
            seconds: 60);
    }

    /// <summary>
    ///  The sample, <c>sample/vga</c>, draws its circles in 256 colors on the PC, the AT and the Tandy 1000 SX, and
    ///  changes the colors only while the VGA draws nothing.
    /// </summary>
    /// <param name="target">The sample's target.</param>
    [TestMethod]
    [DataRow("pc")]
    [DataRow("at")]
    [DataRow("sx")]
    public void SampleDrawsRings(string target)
    {
        string sample = Path.Join(RepositoryRoot(), "sample", "vga");
        string source = Path.Join(sample, "src", "main.s");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject { ["project"] = sample, ["target"] = target, ["stopOnEntry"] = false });

        // Where SetHalf has found the retrace, and where it has written the last color.
        string[] lines = File.ReadAllLines(source);
        int start = Array.FindIndex(lines, line => line.Contains("jz   Drawing")) + 2;
        int end = Array.FindIndex(lines, line => line.Contains("loop NextColor")) + 2;
        client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = source },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = start }, new JsonObject { ["line"] = end })
        });

        client.Request("configurationDone", []);
        client.Request("retro/key", new JsonObject { ["code"] = (int)'x' });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        byte[] picture = Convert.FromBase64String(client.Request("readMemory", new JsonObject
        {
            ["memoryReference"] = "0xA0000",
            ["count"] = 320 * 200
        }).String("data") ?? "");

        picture.Select((_, dot) => (X: (dot % 320) - 160, Y: (dot / 320) - 100))
            .Select(place => (byte)(((((place.X * place.X) + (place.Y * place.Y)) / 64) & 63) + 1))
            .Should().Equal(picture);

        // The retrace starts at line 412 and the picture at line 449, with 31.8 microseconds to a line.
        double hertz = target switch
        {
            "pc" => PcTiming.ClockHertz,
            "at" => 6_000_000,
            _ => 7_159_090
        };

        for (int half = 0; half < 4; half++)
        {
            long began = Cycles();
            Continue();
            ((Cycles() - began) / hertz).Should().BeLessThan(36 * 31.8e-6);
            Continue();
        }

        long Cycles() => (long?)client.Request("retro/text", [])["cycles"] ?? 0;

        void Continue()
        {
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
        }
    }

    private static string RepositoryRoot()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        return root ?? throw new InvalidOperationException("The repository root was not found.");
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
