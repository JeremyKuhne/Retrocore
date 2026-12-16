// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;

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
