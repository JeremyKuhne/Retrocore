// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Cpc;

namespace Retrocore.Tests;

/// <summary>
///  The CPC against MAME's: the ROM run from power-on, and programs in its place that time every instruction and the
///  interrupt and change the picture while it goes out.
/// </summary>
[TestClass]
public class CpcOracleTests
{
    /// <summary>
    ///  The ROM runs as MAME runs it, to the first interrupt.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Port B reads differently: MAME's 6845 has no vertical sync before its registers are set, and it has /EXP low
    ///   on a 464, too. The ROM looks at the links there only.
    ///  </para>
    /// </remarks>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc664)]
    [DataRow(CpcModel.Cpc6128)]
    public void RomMatchesMame(CpcModel model)
    {
        const ushort Interrupt = 0x0038;
        const byte PortB = 0xF5;
        CpcRoms roms = CpcMameTraces.LoadRomsOrSkip(model);
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = [.. CpcMameTraces.Trace(0.1, model).TakeWhile(row => row.PC != Interrupt)];
        List<ColecoTraceRow> actual = CpcMameTraces.Trace(CpcMameTraces.MameStart(roms, model), expected.Count);
        ColecoMameTraces.ShouldMatch([.. expected.Select(WithoutPortB)], [.. actual.Select(WithoutPortB)]);

        static ColecoTraceRow WithoutPortB(ColecoTraceRow row)
        {
            ColecoTraceRow result = CpcMameTraces.InMicroseconds(row);
            return row.BC >> 8 == PortB ? result with { AF = 0 } : result;
        }
    }

    /// <summary>
    ///  Every instruction takes as long as MAME's.
    /// </summary>
    [TestMethod]
    public void InstructionsMatchMame()
    {
        _ = CpcMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        byte[] program = CpcTestPrograms.CreateInstructions();
        List<ColecoTraceRow> expected = CpcMameTraces.Trace(0.8, program: program);
        CpcMachine machine = CpcMameTraces.MameStart(new(program));
        List<ColecoTraceRow> actual = CpcMameTraces.Trace(machine, expected.Count);
        ColecoMameTraces.ShouldMatch([.. expected.Select(Microseconds)], [.. actual.Select(Microseconds)]);

        static ColecoTraceRow Microseconds(ColecoTraceRow row) =>
            SpectrumInstructionProgram.WithoutSlotClocks(CpcMameTraces.InMicroseconds(row));
    }

    /// <summary>
    ///  The interrupts come as many lines apart as MAME's, while a program puts them off, clears their counter and moves
    ///  the vertical sync.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   MAME's Z80 takes a microsecond less to answer an interrupt than its seven T-states and three of a write come
    ///   to with one access in each microsecond, so an interrupt that has waited comes a little sooner.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void InterruptsMatchMame()
    {
        const ushort Interrupt = 0x0038;
        const double Line = 64 * 4;
        _ = CpcMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        byte[] program = CpcTestPrograms.CreateInterrupts();
        List<ulong> expected = Interrupts(CpcMameTraces.Trace(4, program: program));
        expected.Count.Should().BeGreaterThan(600);

        CpcMachine machine = CpcMameTraces.MameStart(new(program));
        List<ulong> actual = [];
        while (actual.Count < expected.Count) { actual.AddRange(Interrupts(CpcMameTraces.Trace(machine, 10_000))); }
        for (int i = 1; i < expected.Count; i++)
        {
            double mames = (expected[i] - expected[0]) / Line;
            double ours = (actual[i] - actual[0]) / Line;
            ours.Should().BeApproximately(mames, 0.1, $"interrupt {i} comes on MAME's line");
        }

        static List<ulong> Interrupts(List<ColecoTraceRow> rows) =>
            [.. rows.Where(row => row.PC == Interrupt).Select(row => row.Clocks)];
    }

    /// <summary>
    ///  The ROM's first screen is MAME's.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc664)]
    [DataRow(CpcModel.Cpc6128)]
    public void FirstScreenMatchesMame(CpcModel model)
    {
        CpcRoms roms = CpcMameTraces.LoadRomsOrSkip(model);
        ColecoMameTraces.SkipWithoutMame();
        CpcMachine machine = new(model, roms);
        machine.Run(3 * (ulong)CpcBus.ClockHertz);
        ShouldShow(machine, CpcMameTraces.Screen(3, model), firstDot: 0);
    }

    /// <summary>
    ///  Colours and modes that change while the picture goes out change at the same dots as MAME's.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   MAME's interrupt comes 45 microseconds later in the picture than the firmware manual's 125 after the vertical
    ///   sync starts and the Z80's answer have it here, so this machine's program waits so much longer. MAME also draws
    ///   the first pixel of each line of the picture in another pen than its byte says.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void ChangingPictureMatchesMame()
    {
        const int Wait = 55;
        const int MamesDelay = 45;
        const int Border = 64;
        _ = CpcMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        PngImage expected = CpcMameTraces.Screen(1, program: CpcTestPrograms.CreatePicture(Wait));
        CpcMachine machine = new(CpcModel.Cpc464, new(CpcTestPrograms.CreatePicture(Wait + MamesDelay)));
        machine.Run((ulong)CpcBus.ClockHertz / 2);
        while (!machine.Bus.Video.Crtc.VerticalSync) { machine.StepCycle(); }
        ShouldShow(machine, expected, firstDot: Border);
    }

    // Compares every dot but a pixel's from the one given, where that isn't 0. MAME's screen starts a line later in the
    // picture, and its half levels are $60.
    private static void ShouldShow(CpcMachine machine, PngImage expected, int firstDot)
    {
        const int Pixel = 4;
        CpcVideo video = machine.Bus.Video;
        (expected.Width, expected.Height).Should().Be((video.Width, video.Height / 2));
        byte[] pixels = new byte[video.Width * video.Height * 4];
        ((Machines.IVideoSource)video).Render(pixels, scanned: true);
        List<string> different = [];
        for (int y = 0; y < expected.Height - 1; y++)
        {
            for (int x = 0; x < expected.Width; x++)
            {
                if (firstDot > 0 && x >= firstDot && x < firstDot + Pixel) { continue; }
                int place = ((y * 2 * video.Width) + x) * 4;
                int ours = (Level(pixels[place]) << 16) | (Level(pixels[place + 1]) << 8) | Level(pixels[place + 2]);
                if (ours != expected[x, y + 1]) { different.Add($"({x},{y}) {expected[x, y + 1]:X6} {ours:X6}"); }
            }
        }

        different.Take(12).Should().BeEmpty($"every dot is MAME's, but {different.Count} aren't");

        static int Level(byte level) => level == 0x80 ? 0x60 : level;
    }
}
