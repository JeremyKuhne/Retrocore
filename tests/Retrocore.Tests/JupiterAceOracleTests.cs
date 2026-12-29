// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.JupiterAce;

namespace Retrocore.Tests;

/// <summary>
///  The Jupiter Ace against MAME's: the ROM run from power-on, instruction by instruction with each one's T-state count
///  and registers, and a screen of every character.
/// </summary>
/// <remarks>
///  <para>
///   MAME's Z80 never waits for the picture, as this one's does (<see cref="JupiterAceVideo"/>), so its T-states are
///   compared with ours less the waits, and only until the first interrupt, which then comes elsewhere in the program.
///  </para>
/// </remarks>
[TestClass]
public class JupiterAceOracleTests
{
    // The first instruction of the ROM's interrupt routine.
    private const ushort Interrupt = 0x0038;

    /// <summary>
    ///  The ROM starts as MAME's does: it looks for the RAM, makes the characters' shapes and clears the screen.
    /// </summary>
    [TestMethod]
    public void RomMatchesMame()
    {
        JupiterAceRoms roms = JupiterAceMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = JupiterAceMameTraces.Trace(1);
        expected = expected[..expected.FindIndex(row => row.PC == Interrupt)];
        expected.Count.Should().BeGreaterThan(5_000);
        List<ColecoTraceRow> actual = Trace(JupiterAceMameTraces.MameStart(roms), expected.Count);
        ColecoMameTraces.ShouldMatch(expected, actual);
    }

    /// <summary>
    ///  Every character, and every one inverted, is MAME's to the dot.
    /// </summary>
    [TestMethod]
    public void CharactersMatchMame()
    {
        const int Left = 40;
        const int Top = 56;
        JupiterAceRoms roms = JupiterAceMameTraces.LoadRomsOrSkip();
        ColecoMameTraces.SkipWithoutMame();
        JupiterAceMachine machine = JupiterAceMameTraces.MameStart(roms);
        machine.Run(4 * JupiterAceMachine.ClockHertz);
        byte[] text = [.. Enumerable.Range(0, 0x200).Select(i => (byte)i)];
        PngImage expected = JupiterAceMameTraces.Screen(5, 0x2400, text);
        text.CopyTo(machine.Bus.Video.Screen);
        machine.Run(JupiterAceMachine.ClockHertz);
        JupiterAceVideo video = machine.Bus.Video;
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned: true);
        int white = 0;
        List<string> different = [];
        for (int y = 0; y < text.Length / 4; y++)
        {
            for (int x = 0; x < 256; x++)
            {
                int place = ((y + JupiterAceVideo.TopBorder) * video.Width) + x + JupiterAceVideo.SideBorder;
                int ours = pixels[place * 4];
                if (ours != 0) { white++; }
                if (ours != (expected[Left + x, Top + y] & 0xFF)) { different.Add($"({x},{y})"); }
            }
        }

        white.Should().BeGreaterThan(10_000);
        different.Should().BeEmpty();
    }

    // Traces as MAME does, without the T-states in which the Z80 waits for the picture.
    private static List<ColecoTraceRow> Trace(JupiterAceMachine machine, int count)
    {
        List<ColecoTraceRow> rows = [];
        ulong waits = 0;
        while (rows.Count < count)
        {
            rows.Add(ColecoMameTraces.Row(machine.Clock - waits, machine.Processor.Registers));
            do
            {
                machine.StepCycle();
                if (machine.Processor.IsHeld) { waits++; }
            }
            while (!machine.Processor.IsInstructionBoundary);
        }

        waits.Should().BeGreaterThan(JupiterAceVideo.CyclesPerLine);
        return rows;
    }
}
