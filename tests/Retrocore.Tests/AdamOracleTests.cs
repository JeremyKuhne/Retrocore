// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The Adam against MAME's.
/// </summary>
[TestClass]
public class AdamOracleTests
{
    /// <summary>
    ///  From power-on, with only the keyboard on ADAMnet, the Z80 runs as MAME's does for its first 0.4 s: EOS's
    ///  start-up, its tests of memory and the master 6801's DMA writes of the device control blocks.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   At about 0.42 s the two part, in EOS's poll of a device's status at $F9FE: MAME's master 6801 samples each
    ///   serial bit once, from a timer that runs from power-on, so its bytes arrive some E cycles earlier than here,
    ///   and the poll loops a different number of times. <see cref="SmartWriterScreenMatchesMame"/> checks that the
    ///   two end up at the same place.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void BootMatchesMame()
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRomsOrSkip();
        List<ColecoTraceRow> expected = AdamMameTraces.TraceZ80(0.4);
        expected.Count.Should().BeGreaterThan(150_000);

        AdamMachine machine = MameStart(roms);
        ColecoMameTraces.ShouldMatch(expected, AdamMameTraces.Trace(machine, expected.Count));
    }

    /// <summary>
    ///  Ten seconds from power-on, SmartWriter's screen is MAME's, dot for dot.
    /// </summary>
    [TestMethod]
    public void SmartWriterScreenMatchesMame()
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRomsOrSkip();
        PngImage expected = AdamMameTraces.Screen(10);

        AdamMachine machine = MameStart(roms);
        machine.Run((ulong)(10.0 * ColecoTiming.ClockHertz));
        ShouldShow(machine, expected);
    }

    /// <summary>
    ///  Typed into SmartWriter ten seconds from power-on, a line with capitals, digits and symbols shows as in MAME,
    ///  typed with its natural keyboard.
    /// </summary>
    [TestMethod]
    public void TypingMatchesMame()
    {
        const string Text = "Hello, Adam! 1+2=3; (x) \"ok\"?";
        AdamRoms roms = AdamMameTraces.LoadAdamRomsOrSkip();
        PngImage expected = AdamMameTraces.Screen(20, Text, typeAt: 10);

        AdamMachine machine = MameStart(roms);
        machine.Run((ulong)(10.0 * ColecoTiming.ClockHertz));
        foreach (char c in Text)
        {
            machine.Bus.Typing.Type(c).Should().BeTrue();
        }

        machine.Run((ulong)(10.0 * ColecoTiming.ClockHertz));
        machine.Bus.Typing.Pending.Should().Be(0);
        ShouldShow(machine, expected);
    }

    /// <summary>
    ///  With SmartBASIC's data pack in the drive, EOS boots it from tape, and 130 seconds from power-on its screen is
    ///  MAME's, dot for dot.
    /// </summary>
    [TestMethod]
    public void SmartBasicLoadsAsMame()
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRomsOrSkip(dataPack: true);
        string image = AdamMameTraces.ExtractDataPackOrSkip("smartbas", "smartbasic v1.0 (1983) (coleco).ddp");
        try
        {
            PngImage expected = AdamMameTraces.Screen(130, dataPack: image);
            AdamMachine machine = MameStart(roms);
            AdamDataPackController drive = machine.Bus.DataPack ?? throw new InvalidOperationException("No drive.");
            drive.Drives[0].Insert(new AdamDataPack(File.ReadAllBytes(image)));
            machine.Run((ulong)(130.0 * ColecoTiming.ClockHertz));
            ShouldShow(machine, expected);
        }
        finally
        {
            File.Delete(image);
        }
    }

    /// <summary>
    ///  With CP/M 2.2's disk in either disk drive and the other empty, EOS boots it from disk, and 30 seconds from
    ///  power-on its screen is MAME's, dot for dot.
    /// </summary>
    /// <param name="secondDrive">Whether the disk goes in the second drive.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CpmBootsAsMame(bool secondDrive)
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRomsOrSkip(disk: true);
        string image = AdamMameTraces.ExtractDiskOrSkip("cpm", "cp-m 2.2 v1.50 (1984) (coleco).dsk");
        try
        {
            PngImage expected = AdamMameTraces.Screen(30, disk: image, secondDrive: secondDrive);
            AdamMachine machine = MameStart(roms);
            AdamDiskController drive = (secondDrive ? machine.Bus.Disk2 : machine.Bus.Disk)
                ?? throw new InvalidOperationException("No drive.");

            drive.Insert(AdamDiskFormat.Read(File.ReadAllBytes(image)));
            machine.Run((ulong)(30.0 * ColecoTiming.ClockHertz));
            ShouldShow(machine, expected);
        }
        finally
        {
            File.Delete(image);
        }
    }

    // Compares the screen with MAME's snapshot, dot for dot.
    private static void ShouldShow(AdamMachine machine, PngImage expected)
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

    // An Adam as MAME starts one: its Z80's registers at power-on, and no bus requests, as MAME's DMA doesn't stall
    // the Z80.
    private static AdamMachine MameStart(AdamRoms roms)
    {
        AdamMachine machine = new(roms) { BusRequests = false };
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
}
