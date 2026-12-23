// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Xerox's diagnostics pack (<c>diags.dsk</c> in <c>RETROCORE_ALTO_MEDIA</c>) on the machine: it boots to the
///  Executive and its diagnostics run from there.
/// </summary>
[TestClass]
public class AltoDiagnosticsTests
{
    private static readonly string[] s_digits =
        ["Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"];

    /// <summary>
    ///  "1 pass" as MadTest's summary line shows it, the points from (208, 72), '#' black.
    /// </summary>
    private static readonly string[] s_onePass =
    [
        "....................................................",
        ".....##.............................................",
        "....#.#...........#.##.....##....###....###.........",
        "......#...........##..#...#..#..#...#..#...#........",
        "......#...........#...#......#...#......#...........",
        "......#...........#...#...####....##.....##.........",
        "......#...........#...#..#...#......#......#........",
        "......#...........##..#..#...#..#...#..#...#........",
        "....#####.........#.##....#####..###....###.........",
        "..................#.................................",
        "..................#.................................",
        "..................#.................................",
    ];

    /// <summary>
    ///  "Testing ..... Done" as DiEx shows it, the points from (24, 538).
    /// </summary>
    private static readonly string[] s_testingDone =
    [
        "..................................................................................................",
        ".#######.................#..........................................######........................",
        ".#..#..#.............#...............................................#....#.......................",
        "....#.....###...###.###.##..##.##.....##.#...........................#.....#..###..##.##....###...",
        "....#....#...#.#.....#...#...##..#...#..#............................#.....#.#...#..##..#..#...#..",
        "....#....#####..##...#...#...#...#...#..#............................#.....#.#...#..#...#..#####..",
        "....#....#........#..#...#...#...#....##.............................#.....#.#...#..#...#..#......",
        "....#....#...#.#..#..#.#.#...#...#...#...........#..#..#..#..#.......#....#..#...#..#...#..#...#..",
        "...###....###..###....#.###.###.###...###........#..#..#..#..#......######....###..###.###..###...",
        ".....................................#...#........................................................",
        ".....................................####.........................................................",
        "..................................................................................................",
    ];

    /// <summary>
    ///  "Last track = 202," in DiEx's second status report, the points from (246, 562).
    /// </summary>
    private static readonly string[] s_lastTrack202 =
    [
        "..............................................................................................",
        "###..............................................##.......................##....##....##......",
        ".#..................#........#....................#......................#..#..#..#..#..#.....",
        ".#.......###...###.###......###.####..###...###...#..##.....................#..#..#.....#.....",
        ".#..........#.#.....#........#...#.#.....#.#...#..#.#.......................#..#..#.....#.....",
        ".#.......####..##...#........#...#....####.#......##..........####.........#...#..#....#......",
        ".#......#...#....#..#........#...#...#...#.#......#.#.....................#....#..#...#.......",
        ".#....#.#...#.#..#..#.#......#.#.#...#...#.#...#..#..#........####.......#...#.#..#..#...#.##.",
        "######...###.####....#........#.###...###.#.###..###.##..................####...##...####...#.",
        "............................................................................................#.",
        "...........................................................................................#..",
        "..............................................................................................",
    ];

    /// <summary>
    ///  "No errors." under DiEx's second status report, the points from (22, 574).
    /// </summary>
    private static readonly string[] s_noErrors =
    [
        "..........................................................",
        ".###..###.................................................",
        "..##...#..................................................",
        "..#.#..#...###........###..####.####..###..####..###......",
        "..#.#..#..#...#......#...#..#.#..#.#.#...#..#.#.#.........",
        "..#..#.#..#...#......#####..#....#...#...#..#....##.......",
        "..#..#.#..#...#......#......#....#...#...#..#......#......",
        "..#...##..#...#......#...#..#....#...#...#..#...#..#..#...",
        ".###..##...###........###..###..###...###..###..###...#...",
        "..........................................................",
        "..........................................................",
    ];

    /// <summary>
    ///  Where KeyTest draws each key: the top left of the cap it inverts while the key is down, and how far the right
    ///  edge is from the left (the bottom edge is always 16 below the top; edges are included, so a 20 is 21 points).
    /// </summary>
    private static readonly (AltoKey Key, int X, int Y, int Width)[] s_keyCaps =
    [
        (AltoKey.Five, 230, 474, 20), (AltoKey.Four, 206, 474, 20), (AltoKey.Six, 254, 474, 20),
        (AltoKey.E, 190, 494, 20), (AltoKey.Seven, 278, 474, 20), (AltoKey.D, 198, 514, 20),
        (AltoKey.U, 286, 494, 20), (AltoKey.V, 230, 534, 20), (AltoKey.Zero, 350, 474, 20), (AltoKey.K, 318, 514, 20),
        (AltoKey.Minus, 374, 474, 20), (AltoKey.P, 358, 494, 20), (AltoKey.Slash, 374, 534, 20),
        (AltoKey.Backslash, 484, 474, 44), (AltoKey.LineFeed, 26, 494, 44), (AltoKey.Backspace, 382, 494, 44),
        (AltoKey.Three, 182, 474, 20), (AltoKey.Two, 158, 474, 20), (AltoKey.W, 166, 494, 20),
        (AltoKey.Q, 142, 494, 20), (AltoKey.S, 174, 514, 20), (AltoKey.A, 150, 514, 20), (AltoKey.Nine, 326, 474, 20),
        (AltoKey.I, 310, 494, 20), (AltoKey.X, 182, 534, 20), (AltoKey.O, 334, 494, 20), (AltoKey.L, 342, 514, 20),
        (AltoKey.Comma, 326, 534, 20), (AltoKey.Quote, 390, 514, 20), (AltoKey.RightBracket, 446, 474, 20),
        (AltoKey.BlankMiddle, 484, 514, 44), (AltoKey.BlankTop, 430, 494, 20), (AltoKey.One, 134, 474, 20),
        (AltoKey.Escape, 110, 474, 20), (AltoKey.Tab, 94, 494, 44), (AltoKey.F, 222, 514, 20),
        (AltoKey.Control, 102, 514, 44), (AltoKey.C, 206, 534, 20), (AltoKey.J, 294, 514, 20),
        (AltoKey.B, 254, 534, 20), (AltoKey.Z, 158, 534, 20), (AltoKey.LeftShift, 110, 534, 44),
        (AltoKey.Period, 350, 534, 20), (AltoKey.Semicolon, 366, 514, 20), (AltoKey.Return, 414, 514, 44),
        (AltoKey.LeftArrow, 484, 494, 44), (AltoKey.Delete, 26, 474, 44), (AltoKey.R, 214, 494, 20),
        (AltoKey.T, 238, 494, 20), (AltoKey.G, 246, 514, 20), (AltoKey.Y, 262, 494, 20), (AltoKey.H, 270, 514, 20),
        (AltoKey.Eight, 302, 474, 20), (AltoKey.N, 278, 534, 20), (AltoKey.M, 302, 534, 20),
        (AltoKey.Lock, 86, 534, 20), (AltoKey.Space, 174, 554, 212), (AltoKey.LeftBracket, 422, 474, 20),
        (AltoKey.Plus, 398, 474, 20), (AltoKey.RightShift, 398, 534, 44), (AltoKey.BlankBottom, 484, 454, 44)
    ];

    /// <summary>
    ///  The left edge of the mark KeyTest inverts in the cursor for each mouse button.
    /// </summary>
    private static readonly (AltoMouseButtons Button, int X)[] s_buttonMarks =
    [
        (AltoMouseButtons.Red, 3),
        (AltoMouseButtons.Yellow, 7),
        (AltoMouseButtons.Blue, 11),
    ];

    /// <summary>
    ///  MadTest ("Microcode Alto Diagnostic", the catalog's test of the RAM, ALU and emulator) completes a pass of its
    ///  tests on ROM0 and the SDK's PROMs: its summary line counts "1 pass".
    /// </summary>
    [TestMethod]
    public void MadTestCompletesAPass()
    {
        AltoMachine alto = BootDiagnostics();
        Type(alto, "madtest~");

        bool passed = false;
        for (int i = 0; i < 400 && !passed; i++)
        {
            AltoDisplayTests.RunFor(alto, 5_000_000);
            passed = Points(alto, 208, 72, s_onePass[0].Length, s_onePass.Length).SequenceEqual(s_onePass);
        }

        passed.Should().BeTrue("MadTest's summary line reads \"1 pass\"");
    }

    /// <summary>
    ///  DiEx, the Diablo exerciser, run with the settings its menu starts with (writing disabled, "All Disk", one
    ///  repeat), finishes, and its status report then says the last track was 202 with no errors.
    /// </summary>
    [TestMethod]
    public void DiExReadsThePack()
    {
        AltoMachine alto = BootDiagnostics();

        // Return runs it and a space declines its offer to enable writing. The cursor starts at the top left.
        Type(alto, "diex~ ");
        Click(alto, 440, 75);
        bool done = false;
        for (int i = 0; i < 100 && !done; i++)
        {
            AltoDisplayTests.RunFor(alto, 5_000_000);
            done = Points(alto, 24, 538, s_testingDone[0].Length, s_testingDone.Length).SequenceEqual(s_testingDone);
        }

        done.Should().BeTrue("DiEx's \"Do Test\" finishes");

        // "Print Status", 200 points to the left on the same menu line.
        Click(alto, -200, 0);
        AltoDisplayTests.RunFor(alto, 30_000_000);
        Points(alto, 246, 562, s_lastTrack202[0].Length, s_lastTrack202.Length).Should().Equal(s_lastTrack202);
        Points(alto, 22, 574, s_noErrors[0].Length, s_noErrors.Length).Should().Equal(s_noErrors);
    }

    /// <summary>
    ///  KeyTest draws the keyboard, the keyset and the mouse and inverts what is down: each key inverts its own cap and
    ///  nothing outside it (the letters and digits under their labels), each keyset key its own column, left to right,
    ///  and each mouse button its own mark in the cursor (red on the left, yellow in the middle, blue on the right).
    /// </summary>
    [TestMethod]
    public void KeyTestShowsEachKey()
    {
        AltoMachine alto = BootDiagnostics();
        Type(alto, "keytest~");
        AltoDisplayTests.RunFor(alto, 60_000_000);

        Enum.GetValues<AltoKey>().Should().BeEquivalentTo(s_keyCaps.Select(cap => cap.Key));
        foreach ((AltoKey key, int x, int y, int width) in s_keyCaps)
        {
            WhileDown(alto, down => SetKey(alto, key, down)).Should().Be((x, y, x + width, y + 16), $"{key}'s cap");
        }

        for (int key = 0; key < AltoMouse.KeysetKeys; key++)
        {
            int k = key;
            int left = 112 + (20 * key);
            WhileDown(alto, down => alto.Mouse.SetKeyset(k, down))
                .Should().Be((left, 199, left + 16, 280), $"keyset key {key}");
        }

        foreach ((AltoMouseButtons button, int x) in s_buttonMarks)
        {
            WhileDown(alto, down => alto.Mouse.SetButtons(button, down))
                .Should().Be((x, 4, x + 1, 9), $"the {button} button");
        }
    }

    /// <summary>
    ///  Xerox's CopyDisk copies the diagnostics pack onto a blank one in drive 1, every sector's header, label and data
    ///  alike. On a Model 44, where it finds 406 cylinders, the pack is the diagnostics one with formatted, empty
    ///  sectors after it.
    /// </summary>
    /// <param name="modelName">The drive's model.</param>
    /// <param name="answers">
    ///  The answers to CopyDisk's questions: on a Model 44, not to pretend it is a Model 31; to overwrite DP1; and to do
    ///  it still.
    /// </param>
    [TestMethod]
    [DataRow("Model 31", "yy")]
    [DataRow("Model 44", "nyy")]
    public void CopyDiskWritesABlankPack(string modelName, string answers)
    {
        DiabloModel model = modelName == DiabloModel.Model44.Name ? DiabloModel.Model44 : DiabloModel.Model31;
        DiabloPack source = DiabloPack.FromImage(File.ReadAllBytes(AltoDiskTests.MediaFile("diags.dsk")));
        if (model == DiabloModel.Model44)
        {
            source = OnModel44(source);
        }

        AltoMachine alto = Boot(source);
        DiabloPack copy = new(model);
        alto.Disk.Drives[1].Insert(copy, "copy", DiabloPackCodec.Name);
        Type(alto, "copydisk from dp0 to dp1~");
        AltoDisplayTests.RunFor(alto, 80_000_000);

        // CopyDisk finds no Ethernet and calls Swat, where <ctrl>P goes on without it.
        alto.Keyboard.Press(AltoKey.Control);
        Type(alto, "p");
        alto.Keyboard.Release(AltoKey.Control);
        AltoDisplayTests.RunFor(alto, 40_000_000);
        foreach (char answer in answers)
        {
            Type(alto, answer.ToString());
            AltoDisplayTests.RunFor(alto, 60_000_000);
        }

        // The last sector's header and label aren't a blank's.
        int last = model.SectorCount - 1;
        for (int i = 0; i < 60 && !copy.Words(last).SequenceEqual(source.Words(last)); i++)
        {
            AltoDisplayTests.RunFor(alto, 10_000_000);
        }

        copy.ToImage().AsSpan().SequenceEqual(source.ToImage()).Should().BeTrue("every sector is copied");
    }

    /// <summary>
    ///  Boots the diagnostics pack to the Executive's prompt.
    /// </summary>
    /// <returns>The machine.</returns>
    internal static AltoMachine BootDiagnostics()
    {
        return Boot(DiabloPack.FromImage(File.ReadAllBytes(AltoDiskTests.MediaFile("diags.dsk"))));
    }

    private static AltoMachine Boot(DiabloPack pack)
    {
        AltoMachine alto = new(diskModel: pack.Model);
        alto.Disk.Drives[0].Insert(pack, "diags.dsk", DiabloPackCodec.Name);
        alto.Boot();
        AltoDisplayTests.RunFor(alto, 60_000_000);
        return alto;
    }

    // A Model 44 pack that starts with a Model 31 pack's sectors; each of the rest has its disk address in its header, as
    // a formatted pack's sectors do, and a free page's label of all ones.
    private static DiabloPack OnModel44(DiabloPack small)
    {
        DiabloPack large = new(DiabloModel.Model44);
        ushort[] words = new ushort[DiabloPack.ImageSectorWords - 1];
        words.AsSpan(DiabloPack.HeaderWords, DiabloPack.LabelWords).Fill(0xFFFF);
        for (int index = 0; index < large.Model.SectorCount; index++)
        {
            int track = Math.DivRem(index, DiabloPack.Sectors, out int sector);
            words[1] = (ushort)((sector << 12) | (track << 2));
            large.SetWords(index, index < small.Model.SectorCount ? small.Words(index) : words);
        }

        return large;
    }

    /// <summary>
    ///  Types <paramref name="text"/>, each key down and up for about 50 ms; '~' is Return.
    /// </summary>
    /// <param name="alto">The machine.</param>
    /// <param name="text">Letters, digits, spaces, periods and '~'.</param>
    internal static void Type(AltoMachine alto, string text)
    {
        foreach (char c in text)
        {
            AltoKey key = KeyFor(c);
            alto.Keyboard.Press(key);
            AltoDisplayTests.RunFor(alto, 300_000);
            alto.Keyboard.Release(key);
            AltoDisplayTests.RunFor(alto, 300_000);
        }
    }

    /// <summary>
    ///  Moves the mouse and clicks its left (red) button.
    /// </summary>
    /// <param name="alto">The machine.</param>
    /// <param name="x">The motion across.</param>
    /// <param name="y">The motion down.</param>
    internal static void Click(AltoMachine alto, int x, int y)
    {
        alto.Mouse.Move(x, y);
        AltoDisplayTests.RunFor(alto, 20_000_000);
        alto.Mouse.SetButtons(AltoMouseButtons.Red, down: true);
        AltoDisplayTests.RunFor(alto, 1_000_000);
        alto.Mouse.SetButtons(AltoMouseButtons.Red, down: false);
    }

    /// <summary>
    ///  A rectangle of the display, a string a line, '#' black and '.' white.
    /// </summary>
    /// <param name="alto">The machine.</param>
    /// <param name="x">The left edge.</param>
    /// <param name="y">The top edge.</param>
    /// <param name="width">The width.</param>
    /// <param name="height">The height.</param>
    /// <returns>The lines.</returns>
    internal static string[] Points(AltoMachine alto, int x, int y, int width, int height)
    {
        string[] lines = new string[height];
        for (int line = 0; line < height; line++)
        {
            char[] points = new char[width];
            for (int point = 0; point < width; point++)
            {
                points[point] = alto.Display.IsBlack(x + point, y + line) ? '#' : '.';
            }

            lines[line] = new string(points);
        }

        return lines;
    }

    /// <summary>
    ///  Holds something down for a million cycles (170 ms, about 10 fields), finds the rectangle around what changed
    ///  on the display, edges included, then lets it go and runs another million cycles so the display is restored.
    /// </summary>
    /// <param name="alto">The machine.</param>
    /// <param name="set">Puts the thing down (<see langword="true"/>) or lets it go.</param>
    /// <returns>The rectangle's edges, or <see cref="int.MaxValue"/> and -1 if nothing changed.</returns>
    internal static (int Left, int Top, int Right, int Bottom) WhileDown(AltoMachine alto, Action<bool> set)
    {
        byte[] before = alto.Display.Frame.ToArray();
        set(obj: true);
        AltoDisplayTests.RunFor(alto, 1_000_000);
        ReadOnlySpan<byte> after = alto.Display.Frame;
        int left = int.MaxValue;
        int top = int.MaxValue;
        int right = -1;
        int bottom = -1;
        for (int i = 0; i < after.Length; i++)
        {
            if (after[i] != before[i])
            {
                left = Math.Min(left, i % AltoDisplay.Width);
                right = Math.Max(right, i % AltoDisplay.Width);
                top = Math.Min(top, i / AltoDisplay.Width);
                bottom = Math.Max(bottom, i / AltoDisplay.Width);
            }
        }

        set(obj: false);
        AltoDisplayTests.RunFor(alto, 1_000_000);
        return (left, top, right, bottom);
    }

    private static void SetKey(AltoMachine alto, AltoKey key, bool down)
    {
        if (down)
        {
            alto.Keyboard.Press(key);
        }
        else
        {
            alto.Keyboard.Release(key);
        }
    }

    private static AltoKey KeyFor(char c)
    {
        if (c == ' ')
        {
            return AltoKey.Space;
        }

        if (c == '~')
        {
            return AltoKey.Return;
        }

        if (c == '.')
        {
            return AltoKey.Period;
        }

        if (char.IsAsciiDigit(c))
        {
            return Enum.Parse<AltoKey>(s_digits[c - '0']);
        }

        return Enum.Parse<AltoKey>(char.ToUpperInvariant(c).ToString());
    }
}
