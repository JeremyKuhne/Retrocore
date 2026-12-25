// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Spectrum;

namespace Retrocore.Tests;

/// <summary>
///  The Spectrum against MAME's: the ROM run from power-on, instruction by instruction with each one's T-state count
///  and registers, and the screens it comes to.
/// </summary>
[TestClass]
public class SpectrumOracleTests
{
    /// <summary>
    ///  The ROM runs as MAME runs it: its check of the RAM, which the ULA shares, the start of BASIC, and the frame
    ///  interrupts from then on.
    /// </summary>
    [TestMethod]
    public void RomMatchesMame()
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = SpectrumMameTraces.Trace(3);
        SpectrumMachine machine = SpectrumMameTraces.MameStart(roms);
        ColecoMameTraces.ShouldMatch(expected, SpectrumMameTraces.Trace(machine, expected.Count));
    }

    /// <summary>
    ///  Every instruction takes as long as MAME's wherever in the picture it comes, in the RAM that the ULA shares and
    ///  with ports of every kind, and reads what MAME's reads from a port that nothing answers.
    /// </summary>
    /// <param name="interruptPage">The I register, out of the shared RAM and in it.</param>
    [TestMethod]
    [DataRow((byte)0x3F)]
    [DataRow((byte)0x40)]
    public void InstructionsMatchMame(byte interruptPage)
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        byte[] snapshot = SpectrumInstructionProgram.CreateSnapshot(interruptPage);
        List<ColecoTraceRow> expected = SpectrumMameTraces.Trace(1.2, snapshot: ("instructions.sna", snapshot));
        SpectrumMachine machine = SpectrumMameTraces.MameStart(roms, snapshot);
        List<ColecoTraceRow> actual = SpectrumMameTraces.Trace(machine, expected.Count);
        ColecoMameTraces.ShouldMatch(
            [.. expected.Select(SpectrumInstructionProgram.WithoutSlotClocks)],
            [.. actual.Select(SpectrumInstructionProgram.WithoutSlotClocks)]);
    }

    /// <summary>
    ///  The ROM's first screen, its copyright message, is MAME's.
    /// </summary>
    [TestMethod]
    public void FirstScreenMatchesMame()
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        ShouldShow(new(SpectrumModel.Spectrum48K, roms), SpectrumMameTraces.Screen(3), frames: 160);
    }

    /// <summary>
    ///  A border and attributes that change while the picture goes out change at the same dots as MAME's.
    /// </summary>
    [TestMethod]
    public void ChangingPictureMatchesMame()
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        byte[] snapshot = SpectrumInstructionProgram.CreatePictureSnapshot();
        PngImage expected = SpectrumMameTraces.Screen(1, snapshot: ("picture.sna", snapshot));
        ShouldShow(SpectrumMameTraces.MameStart(roms, snapshot), expected, frames: 40);
    }

    // Runs the frames given, then up to 40 more until the picture is the one expected.
    private static void ShouldShow(SpectrumMachine machine, PngImage expected, int frames)
    {
        SpectrumUla ula = machine.Bus.Ula;
        (expected.Width, expected.Height).Should().Be((ula.Width, ula.Height));
        machine.Run((ulong)(frames * ula.CyclesPerFrame) + (ulong)(ula.CyclesPerFrame - ula.Cycle));
        byte[] pixels = new byte[ula.Width * ula.Height * 4];
        int fewest = int.MaxValue;
        string where = "";
        for (int frame = 0; frame < 40 && fewest > 0; frame++)
        {
            ula.Render(pixels, scanned: true);
            int[] ours = [.. Enumerable.Range(0, ula.Width * ula.Height).Select(i =>
                (pixels[i * 4] << 16) | (pixels[(i * 4) + 1] << 8) | pixels[(i * 4) + 2])];

            List<int> different = [.. Enumerable.Range(0, ours.Length).Where(i =>
                ours[i] != expected[i % ula.Width, i / ula.Width])];

            if (different.Count < fewest)
            {
                fewest = different.Count;
                where = string.Join(' ', different.Take(12).Select(i =>
                    $"({i % ula.Width},{i / ula.Width}) {expected[i % ula.Width, i / ula.Width]:X6} {ours[i]:X6};"));
            }

            machine.Run((ulong)ula.CyclesPerFrame);
        }

        fewest.Should().Be(0, $"every dot is MAME's, not {where}");
    }
}
