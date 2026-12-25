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
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K)]
    [DataRow(SpectrumModel.Spectrum128)]
    [DataRow(SpectrumModel.Plus2)]
    [DataRow(SpectrumModel.Plus2A)]
    [DataRow(SpectrumModel.Plus3)]
    public void RomMatchesMame(SpectrumModel model)
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRomsOrSkip(model);
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = SpectrumMameTraces.Trace(3, SpectrumMameTraces.MameSystem(model));
        SpectrumMachine machine = SpectrumMameTraces.MameStart(roms, model);
        ColecoMameTraces.ShouldMatch(
            expected,
            machine.Bus.Is128
                ? SpectrumMameTraces.TraceAsMame(machine, expected)
                : SpectrumMameTraces.Trace(machine, expected.Count));
    }

    /// <summary>
    ///  Every instruction takes as long as MAME's wherever in the picture it comes, in the RAM that the ULA shares and
    ///  with ports of every kind, and reads what MAME's reads from a port that nothing answers.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The +3's run has no ports: MAME makes its Z80 wait for them, where the FAQ says that it doesn't.
    ///  </para>
    /// </remarks>
    /// <param name="model">The model.</param>
    /// <param name="interruptPage">The I register, out of the shared RAM and in it.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K, (byte)0x3F)]
    [DataRow(SpectrumModel.Spectrum48K, (byte)0x40)]
    [DataRow(SpectrumModel.Spectrum128, (byte)0x3F)]
    [DataRow(SpectrumModel.Spectrum128, (byte)0x40)]
    [DataRow(SpectrumModel.Plus3, (byte)0x3F)]
    [DataRow(SpectrumModel.Plus3, (byte)0x40)]
    public void InstructionsMatchMame(SpectrumModel model, byte interruptPage)
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRomsOrSkip(model);
        ColecoMameTraces.SkipWithoutMame();
        byte[] snapshot = SpectrumInstructionProgram.CreateSnapshot(interruptPage, ports: model != SpectrumModel.Plus3);
        if (model >= SpectrumModel.Spectrum128) { snapshot = SpectrumInstructionProgram.To128(snapshot, bank: 0x10); }
        List<ColecoTraceRow> expected = SpectrumMameTraces.Trace(
            1.2,
            SpectrumMameTraces.MameSystem(model),
            ("instructions.sna", snapshot));

        SpectrumMachine machine = SpectrumMameTraces.MameStart(roms, snapshot);
        List<ColecoTraceRow> actual = model == SpectrumModel.Plus3
            ? SpectrumMameTraces.TraceAsMame(machine, expected)
            : SpectrumMameTraces.Trace(machine, expected.Count);

        ColecoMameTraces.ShouldMatch(
            [.. expected.Select(SpectrumInstructionProgram.WithoutSlotClocks)],
            [.. actual.Select(SpectrumInstructionProgram.WithoutSlotClocks)]);
    }

    /// <summary>
    ///  The ROM's first screen, its copyright message or a 128's menu, is MAME's.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   MAME's +3 finds no drive B, so its menu's last line is another and isn't compared; <see cref="SpectrumPlus3Tests"/>
    ///   checks this one's line.
    ///  </para>
    /// </remarks>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K)]
    [DataRow(SpectrumModel.Spectrum128)]
    [DataRow(SpectrumModel.Plus2)]
    [DataRow(SpectrumModel.Plus2A)]
    public void FirstScreenMatchesMame(SpectrumModel model)
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRomsOrSkip(model);
        ColecoMameTraces.SkipWithoutMame();
        ShouldShow(
            new(model, roms),
            SpectrumMameTraces.Screen(3, SpectrumMameTraces.MameSystem(model)),
            frames: 160);
    }

    /// <summary>
    ///  A border and attributes that change while the picture goes out change at the same dots as MAME's.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   MAME's border on the 128 changes about a T-state away from where the FAQ has it, which
    ///   <see cref="Spectrum128Tests"/> checks, so only the picture is compared there.
    ///  </para>
    /// </remarks>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K)]
    [DataRow(SpectrumModel.Spectrum128)]
    [DataRow(SpectrumModel.Plus3)]
    public void ChangingPictureMatchesMame(SpectrumModel model)
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRomsOrSkip(model);
        ColecoMameTraces.SkipWithoutMame();
        byte[] snapshot = SpectrumInstructionProgram.CreatePictureSnapshot();
        if (model >= SpectrumModel.Spectrum128) { snapshot = SpectrumInstructionProgram.To128(snapshot, bank: 0x10); }
        string system = SpectrumMameTraces.MameSystem(model);
        PngImage picture = SpectrumMameTraces.Screen(1, system, ("picture.sna", snapshot));
        ShouldShow(SpectrumMameTraces.MameStart(roms, snapshot), picture, frames: 40, border: model == SpectrumModel.Spectrum48K);
    }

    // Runs the frames given, then up to 40 more until the picture, with its border or without, is the one expected.
    private static void ShouldShow(SpectrumMachine machine, PngImage expected, int frames, bool border = true)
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
                (border || InPicture(i % ula.Width, i / ula.Width))
                    && ours[i] != expected[i % ula.Width, i / ula.Width])];

            if (different.Count < fewest)
            {
                fewest = different.Count;
                where = string.Join(' ', different.Take(12).Select(i =>
                    $"({i % ula.Width},{i / ula.Width}) {expected[i % ula.Width, i / ula.Width]:X6} {ours[i]:X6};"));
            }

            machine.Run((ulong)ula.CyclesPerFrame);
        }

        fewest.Should().Be(0, $"every dot is MAME's, not {where}");

        bool InPicture(int x, int y) =>
            x >= SpectrumUla.SideBorder
                && x < ula.Width - SpectrumUla.SideBorder
                && y >= SpectrumUla.TopBorder
                && y < ula.Height - SpectrumUla.BottomBorder;
    }
}
