// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Zx81;

namespace Retrocore.Tests;

/// <summary>
///  The ZX80 and ZX81 against MAME's: the ROMs run from power-on, instruction by instruction with each one's T-state
///  count and registers, and a screen of every character.
/// </summary>
/// <remarks>
///  <para>
///   Once the ZX81's ROM turns the NMI on, MAME's runs apart from this one. A real one's Z80 waits while each NMI
///   lasts, 16 of a line's 207 T-states (<see cref="Zx81Display"/>); MAME's waits for a few at most, so it runs
///   programs faster. The lines of text, which the Z80 times itself, are compared from there on.
///  </para>
/// </remarks>
[TestClass]
public class Zx81OracleTests
{
    // The ZX81's ROM from the end of the lines above the text to where the text's lines return.
    private const ushort TextStart = 0x0281;
    private const ushort TextEnd = 0x028B;

    // The interrupt's second instruction, after one that sets the flags.
    private const ushort AfterInterrupt = 0x0039;

    /// <summary>
    ///  The ZX80's ROM runs as MAME runs it: its check of the RAM, and the pictures from then on.
    /// </summary>
    [TestMethod]
    public void Zx80RomMatchesMame()
    {
        Zx81Roms roms = Zx81MameTraces.LoadRomsOrSkip(Zx81Model.Zx80);
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = Zx81MameTraces.Trace(3, Zx81Model.Zx80);
        ColecoMameTraces.ShouldMatch(
            expected,
            Zx81MameTraces.Trace(Zx81MameTraces.MameStart(Zx81Model.Zx80, roms), expected.Count));
    }

    /// <summary>
    ///  The ZX81's ROM runs as MAME runs it to the first NMI, and from then on in the part of each picture that has the
    ///  text, whose lines take 207 T-states.
    /// </summary>
    [TestMethod]
    public void Zx81RomMatchesMame()
    {
        const ushort NonMaskable = 0x0066;
        Zx81Roms roms = Zx81MameTraces.LoadRomsOrSkip(Zx81Model.Zx81);
        ColecoMameTraces.SkipWithoutMame();
        List<ColecoTraceRow> expected = Zx81MameTraces.Trace(3, Zx81Model.Zx81);
        List<ColecoTraceRow> actual =
            Zx81MameTraces.Trace(Zx81MameTraces.MameStart(Zx81Model.Zx81, roms), expected.Count);

        int first = expected.FindIndex(row => row.PC == NonMaskable);
        first.Should().BeGreaterThan(200_000);
        ColecoMameTraces.ShouldMatch(expected[..first], actual[..first]);
        List<ColecoTraceRow> text = LastText(expected);
        text.Count.Should().BeGreaterThan(1_000);
        ColecoMameTraces.ShouldMatch(text, LastText(actual));
    }

    /// <summary>
    ///  Every character, and every one inverted, is MAME's to the dot, in <c>SLOW</c> on the ZX81.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="left">Where the first dot of text is on MAME's screen.</param>
    /// <param name="top">The line where it is.</param>
    [TestMethod]
    [DataRow(Zx81Model.Zx81, 54, 56)]
    [DataRow(Zx81Model.Zx80, 80, 56)]
    public void CharactersMatchMame(Zx81Model model, int left, int top)
    {
        const int Columns = 32;
        const int Rows = 24;
        const byte NewLine = 0x76;
        Zx81Roms roms = Zx81MameTraces.LoadRomsOrSkip(model);
        ColecoMameTraces.SkipWithoutMame();
        Zx81Machine machine = Zx81MameTraces.MameStart(model, roms);
        machine.Run(4 * Zx81Machine.ClockHertz);
        ushort file = (ushort)(machine.Bus.Read(0x400C) | (machine.Bus.Read(0x400D) << 8));
        List<byte> text = [NewLine];
        for (int row = 0; row < Rows; row++)
        {
            int first = row * Columns;
            text.AddRange(Enumerable.Range(first, Columns).Select(i => (byte)((i & 0x3F) | ((i & 0x40) << 1))));
            text.Add(NewLine);
        }

        PngImage expected = Zx81MameTraces.Screen(5, model, file, [.. text]);
        for (int i = 0; i < text.Count; i++) { machine.Bus.Write((ushort)(file + i), text[i]); }
        machine.Run(Zx81Machine.ClockHertz);
        Zx81Display display = machine.Bus.Display;
        byte[] pixels = new byte[display.Width * display.Height * 4];
        display.Render(pixels, scanned: true);
        const int Border = 48;
        int black = 0;
        List<string> different = [];
        for (int y = 0; y < Rows * 8; y++)
        {
            for (int x = 0; x < Columns * 8; x++)
            {
                int ours = pixels[(((y + Border) * display.Width) + x + Zx81Display.SideBorder) * 4];
                if (ours == 0) { black++; }
                if (ours != (expected[left + x, top + y] & 0xFF)) { different.Add($"({x},{y})"); }
            }
        }

        black.Should().BeGreaterThan(10_000);
        different.Should().BeEmpty();
    }

    // The last whole run of the text's lines from its first interrupt, its T-states counted from there. Until then the
    // flags still show the refresh count, which the program before it left.
    private static List<ColecoTraceRow> LastText(List<ColecoTraceRow> rows)
    {
        int end = rows.FindLastIndex(row => row.PC == TextEnd);
        int start = rows.FindLastIndex(end, row => row.PC == TextStart);
        start = rows.FindIndex(start, row => row.PC == AfterInterrupt);
        ulong clock = rows[start].Clocks;
        return [.. rows[start..end].Select(row => row with { Clocks = row.Clocks - clock })];
    }
}
