// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  What an HD6845S does as a program changes its registers in the middle of a line, by the chapters of Longshot's
///  <i>Amstrad CPC CRTC Compendium</i> that each test names, whose CRTC 0 it is.
/// </summary>
[TestClass]
public class Hd6845STests
{
    /// <summary>
    ///  A chip whose registers stay as they are, with a display and syncs that end before the lines and the frame do, has
    ///  the counters, syncs and display of the shared one, whether it is run a character at a time or by all those that are
    ///  quiet. Only where nothing shows may the address and the raster differ: the shared one doesn't count the lines that
    ///  R5 adds.
    /// </summary>
    [TestMethod]
    public void IsACrtc6845WhenNothingChanges()
    {
        Random random = new(6845);
        for (int setting = 0; setting < 200; setting++)
        {
            int total = random.Next(20, 80);
            int raster = random.Next(1, 12);
            int rows = random.Next(6, 40);
            byte[] values =
            [
                (byte)total, (byte)random.Next(2, total - 2), (byte)random.Next(1, total),
                (byte)((random.Next(16) << 4) | random.Next(1, 16)),
                (byte)rows, (byte)random.Next(raster + 1), (byte)random.Next(1, rows), (byte)random.Next(rows),
                0, (byte)raster,
                0, 0, (byte)random.Next(0x40), (byte)random.Next(0x100)
            ];

            Hd6845S chip = Chip(values);
            Hd6845S quick = Chip(values);
            Crtc6845 shared = new();
            for (int register = 0; register < values.Length; register++)
            {
                shared.Write(0, (byte)register);
                shared.Write(1, values[register]);
            }

            shared.Reset();
            int reached = 0;
            for (int character = 1; character < 20000; character++)
            {
                chip.Tick();
                shared.Tick();
                if (reached < character)
                {
                    int quiet = quick.QuietCharacters;
                    if (quiet > 0)
                    {
                        quick.SkipQuietCharacters(quiet);
                    }
                    else
                    {
                        quick.Tick();
                    }

                    reached += Math.Max(quiet, 1);
                }

                string where = $"setting {setting}, character {character}, registers {Convert.ToHexString(values)}";
                if (reached == character) { Outputs(chip).Should().Be(Outputs(quick), where); }
                chip.DisplayEnable.Should().Be(shared.DisplayEnable, where);
                chip.HorizontalSync.Should().Be(shared.HorizontalSync, where);
                chip.VerticalSync.Should().Be(shared.VerticalSync, where);
                if (!chip.DisplayEnable) { continue; }
                chip.Address.Should().Be(shared.Address, where);
                chip.RowAddress.Should().Be(shared.RowAddress, where);
            }
        }

        static (int Address, int Raster, bool Display, bool Halfway, bool Horizontal, bool Vertical) Outputs(Hd6845S chip) =>
            (chip.Address, chip.RowAddress, chip.DisplayEnable, chip.EndsDisplayHalfway, chip.HorizontalSync, chip.VerticalSync);
    }

    /// <summary>
    ///  Characters run together, and the time given to the next vertical sync, are as good as one character at a time,
    ///  whatever is written and when.
    /// </summary>
    [TestMethod]
    public void QuietCharactersAreQuietAfterAnyWrite()
    {
        Random random = new(19968);
        ReadOnlySpan<byte> most = [12, 12, 12, 0x34, 5, 4, 5, 5, 0x34, 4];
        Hd6845S chip = Small();
        Hd6845S quick = Small();
        for (int step = 0; step < 200_000; step++)
        {
            // Most writes come a few characters after the last, so that they meet in the same line.
            int register = random.Next(most.Length);
            byte value = (byte)random.Next(most[register] + 1);
            if (register == 8) { value &= 0x33; }
            Set(chip, register, value);
            Set(quick, register, value);
            int left = random.Next(4) == 0 ? random.Next(200) : random.Next(6);
            int untilSync = chip.CharactersToVerticalSync;
            bool awaitsSync = !chip.VerticalSync;
            string where = $"step {step}";
            while (left > 0)
            {
                int count = Math.Min(left, quick.QuietCharacters);
                (bool, bool, bool, bool, int) before = Outputs(chip);
                for (int i = 0; i < Math.Max(count, 1); i++)
                {
                    chip.Tick();
                    if (count > 0) { Outputs(chip).Should().Be(before, where); }
                    untilSync--;
                    if (awaitsSync && chip.VerticalSync)
                    {
                        untilSync.Should().BeLessThanOrEqualTo(0, where);
                        awaitsSync = false;
                    }
                }

                if (count > 0)
                {
                    quick.SkipQuietCharacters(count);
                }
                else
                {
                    quick.Tick();
                }

                Outputs(quick).Should().Be(Outputs(chip), where);
                quick.Address.Should().Be(chip.Address, where);
                left -= Math.Max(count, 1);
            }
        }

        static (bool Display, bool Halfway, bool Horizontal, bool Vertical, int Raster) Outputs(Hd6845S chip) =>
            (chip.DisplayEnable, chip.EndsDisplayHalfway, chip.HorizontalSync, chip.VerticalSync, chip.RowAddress);
    }

    /// <summary>
    ///  Whether a line is the frame's last is settled in its first two characters: R4 and R9 written then count, and later
    ///  don't (chapter 12).
    /// </summary>
    /// <param name="column">The character of the last line in which R4 is made larger.</param>
    /// <param name="endsFrame">Whether the frame still ends with the line.</param>
    [TestMethod]
    [DataRow(0, false)]
    [DataRow(2, true)]
    [DataRow(5, true)]
    public void LastLineIsSettledEarly(int column, bool endsFrame)
    {
        Hd6845S chip = Small();
        GoTo(chip, row: 3, raster: 1);
        for (int i = 0; i < column; i++) { chip.Tick(); }
        Set(chip, 4, 9);
        FinishLine(chip, column);
        chip.RowStart.Should().Be(endsFrame ? 0x100 : 0x118);
    }

    /// <summary>
    ///  R5 has lines added if it isn't 0 as the third character starts, or is written in it (chapter 11).
    /// </summary>
    /// <param name="column">The character of the last line in which R5 becomes 0.</param>
    /// <param name="added">Whether a line is still added.</param>
    [TestMethod]
    [DataRow(1, false)]
    [DataRow(3, true)]
    public void AddedLinesAreSettledByTheThirdCharacter(int column, bool added)
    {
        Hd6845S chip = Small(adjust: 1);
        GoTo(chip, row: 3, raster: 1);
        for (int i = 0; i < column; i++) { chip.Tick(); }
        Set(chip, 5, 0);
        FinishLine(chip, column);
        chip.RowStart.Should().Be(added ? 0x118 : 0x100);
    }

    /// <summary>
    ///  Lines of one character after another don't count: the raster stays, and the address with it (chapter 13).
    /// </summary>
    [TestMethod]
    public void LinesOfOneCharacterDontCount()
    {
        Hd6845S chip = Small();
        GoTo(chip, row: 1, raster: 0);
        Set(chip, 0, 0);
        chip.Tick();
        for (int i = 0; i < 100; i++)
        {
            chip.RowAddress.Should().Be(0, $"character {i}");
            chip.Address.Should().Be(0x106, $"character {i}");
            chip.Tick();
        }

        Set(chip, 0, 9);
        for (int i = 0; i < 10; i++) { chip.Tick(); }
        chip.RowAddress.Should().Be(1);
    }

    /// <summary>
    ///  The display goes off at R1, and for half of a line's last character if R1 hasn't been reached; writing R1 as the
    ///  counter is at it takes it off at once (chapter 17).
    /// </summary>
    [TestMethod]
    public void DisplayEndsAtR1()
    {
        Hd6845S chip = Small();
        Set(chip, 1, 50);
        for (int i = 0; i < 9; i++)
        {
            (chip.DisplayEnable, chip.EndsDisplayHalfway).Should().Be((true, false), $"character {i}");
            chip.Tick();
        }

        (chip.DisplayEnable, chip.EndsDisplayHalfway).Should().Be((true, true));
        for (int i = 0; i < 4; i++) { chip.Tick(); }
        chip.DisplayEnable.Should().BeTrue();
        Set(chip, 1, 3);
        chip.DisplayEnable.Should().BeFalse();
    }

    /// <summary>
    ///  A write of the row to R6 ends the display from the next character on, until the next frame, as the photographs of
    ///  SHAKER's screens AP F, G and K show.
    /// </summary>
    [TestMethod]
    public void DisplayEndsAfterAWriteToR6()
    {
        Hd6845S chip = Small();
        GoTo(chip, row: 1, raster: 1);
        string shown = "";
        for (int column = 0; column < 80; column++, chip.Tick())
        {
            if (column == 2) { Set(chip, 6, 1); }
            if (column == 3) { Set(chip, 6, 3); }
            shown += chip.DisplayEnable ? '#' : '.';
        }

        // Five lines are left of the frame.
        shown.Should().Be("###" + new string('.', 47) + "######....######....######....");
    }

    /// <summary>
    ///  The skew passes on how a character ended, so a write of R0 or R1 that makes it border counts, as the photographs of
    ///  SHAKER's screens BU G and H show for R0.
    /// </summary>
    /// <param name="register">The register written, in the line's third character.</param>
    /// <param name="value">What is written.</param>
    /// <param name="shown">The first characters of the line that are shown.</param>
    [TestMethod]
    [DataRow(0, 9, ".######")]
    [DataRow(0, 2, ".##.##.")]
    [DataRow(1, 2, ".##....")]
    public void SkewPassesOnHowACharacterEnds(int register, int value, string shown)
    {
        Hd6845S chip = Small();
        Set(chip, 8, 0x10);
        GoTo(chip, row: 1, raster: 0);
        string line = "";
        for (int column = 0; column < shown.Length; column++, chip.Tick())
        {
            if (column == 2) { Set(chip, register, (byte)value); }
            line += chip.DisplayEnable ? '#' : '.';
        }

        line.Should().Be(shown);
    }

    /// <summary>
    ///  A sync that ends in the character that R2 starts one in keeps it from starting, unless R3 is changed there, and
    ///  not to 0: then it does, and is counted on from the last one's width (chapter 15.3.3).
    /// </summary>
    /// <param name="value">What is written to R3, which is 8.</param>
    /// <param name="column">The character it is written in; the sync ends in 6.</param>
    /// <param name="length">The characters the sync lasts from there.</param>
    [TestMethod]
    [DataRow(0x08, 6, 0)]
    [DataRow(0x0B, 6, 3)]
    [DataRow(0x01, 6, 9)]
    [DataRow(0x10, 6, 0)]
    [DataRow(0x0B, 7, 0)]
    public void HorizontalSyncStartsAsOneEnds(int value, int column, int length)
    {
        Hd6845S chip = Chip([7, 6, 6, 0x18, 3, 0, 3, 60, 0, 1, 0, 0, 0x01, 0x00]);
        for (int i = 0; i < 14; i++) { chip.Tick(); }
        chip.HorizontalSync.Should().BeFalse();
        for (int i = 6; i < column; i++) { chip.Tick(); }
        Set(chip, 3, (byte)value);
        int count = 0;
        for (; chip.HorizontalSync; chip.Tick()) { count++; }
        count.Should().Be(length);
    }

    /// <summary>
    ///  A width of 0 has no sync, and none starts as R3 is written after R2 was reached, since none has ended there.
    /// </summary>
    [TestMethod]
    public void HorizontalSyncDoesntStartLate()
    {
        Hd6845S chip = Chip([7, 6, 6, 0x10, 3, 0, 3, 60, 0, 1, 0, 0, 0x01, 0x00]);
        for (int i = 0; i < 6; i++) { chip.Tick(); }
        Set(chip, 3, 0x1B);
        chip.HorizontalSync.Should().BeFalse();
        chip.Tick();
        chip.HorizontalSync.Should().BeFalse();
    }

    /// <summary>
    ///  The skew bits of R8 put the display off by a character or two, or take it away (chapter 19.2).
    /// </summary>
    /// <param name="skew">The bits.</param>
    /// <param name="shown">The characters of a line that are shown.</param>
    [TestMethod]
    [DataRow(0, "######....")]
    [DataRow(1, ".######...")]
    [DataRow(2, "..######..")]
    [DataRow(3, "..........")]
    public void DisplaySkew(int skew, string shown)
    {
        Hd6845S chip = Small();
        Set(chip, 8, (byte)(skew << 4));
        for (int i = 0; i < 10; i++) { chip.Tick(); }
        string line = "";
        for (int i = 0; i < 10; i++, chip.Tick()) { line += chip.DisplayEnable ? '#' : '.'; }
        line.Should().Be(shown);
    }

    /// <summary>
    ///  A horizontal sync starts as R2 is written with the character the counter is at, runs on past a write that moves it,
    ///  and is never started with a width of 0 (chapters 14 and 15).
    /// </summary>
    [TestMethod]
    public void HorizontalSyncFollowsItsRegisters()
    {
        Hd6845S chip = Small();
        for (int i = 0; i < 4; i++) { chip.Tick(); }
        chip.HorizontalSync.Should().BeFalse();
        Set(chip, 2, 4);
        chip.HorizontalSync.Should().BeTrue();
        Set(chip, 2, 30);
        chip.Tick();
        chip.HorizontalSync.Should().BeTrue();
        chip.Tick();
        chip.HorizontalSync.Should().BeFalse("its width is 2");

        Set(chip, 3, 0x10);
        Set(chip, 2, 6);
        chip.HorizontalSync.Should().BeFalse("its width is 0");
    }

    /// <summary>
    ///  A vertical sync starts as R7 is written with the row, but not in a line's first two characters, where the match is
    ///  spent (chapter 16), or in its last, where the next line's row is what counts (the photograph of SHAKER's screen
    ///  B6 A).
    /// </summary>
    /// <param name="column">The character in which R7 is written.</param>
    /// <param name="starts">Whether a sync is on as the next line starts.</param>
    /// <param name="raster">The row's line in which it is, of the 2.</param>
    [TestMethod]
    [DataRow(0, false, 0)]
    [DataRow(1, false, 0)]
    [DataRow(2, true, 0)]
    [DataRow(7, true, 0)]
    [DataRow(1, false, 1)]
    [DataRow(7, true, 1)]
    [DataRow(9, true, 0)]
    [DataRow(8, true, 1)]
    [DataRow(9, false, 1)]
    public void VerticalSyncStartsOnAWrite(int column, bool starts, int raster)
    {
        Hd6845S chip = Small();
        GoTo(chip, row: 1, raster);
        for (int i = 0; i < column; i++) { chip.Tick(); }
        Set(chip, 7, 1);
        chip.VerticalSync.Should().Be(starts && column < 9);
        for (int i = column; i < 10; i++) { chip.Tick(); }
        chip.VerticalSync.Should().Be(starts, "a match that was spent doesn't start one on the next line");
    }

    /// <summary>
    ///  R7 written in a line's last character starts a sync with the next line if that has the row, also among the lines
    ///  that R5 adds and as a frame of one row starts again (chapter 16.4).
    /// </summary>
    /// <param name="rows">R4.</param>
    /// <param name="adjust">R5.</param>
    /// <param name="line">The frame's line in which R7 is written.</param>
    /// <param name="position">R7.</param>
    /// <param name="starts">Whether a sync starts.</param>
    [TestMethod]
    [DataRow(3, 4, 9, 4, true)]
    [DataRow(3, 4, 11, 4, false)]
    [DataRow(3, 4, 11, 0, true)]
    [DataRow(0, 0, 1, 0, true)]
    public void VerticalSyncWaitsForTheNextLine(int rows, int adjust, int line, int position, bool starts)
    {
        Hd6845S chip = Chip([9, 6, 8, 0x12, (byte)rows, (byte)adjust, 3, 60, 0, 1]);
        for (int i = 0; i < (line * 10) + 9; i++) { chip.Tick(); }
        Set(chip, 7, (byte)position);
        chip.VerticalSync.Should().BeFalse();
        chip.Tick();
        chip.VerticalSync.Should().Be(starts);
    }

    /// <summary>
    ///  A match that was spent isn't had back by moving R7 away and back in the row, but is when the row comes again
    ///  (chapter 16.3, and the photograph of SHAKER's screen AI E).
    /// </summary>
    /// <param name="column">The character in which R7 is written with the row.</param>
    /// <param name="lines">The lines from there to the one that writes it so again.</param>
    /// <param name="starts">Whether a sync starts then.</param>
    [TestMethod]
    [DataRow(0, 0, false)]
    [DataRow(1, 1, false)]
    [DataRow(1, 8, true)]
    public void SpentMatchIsReleasedByTheNextRow(int column, int lines, bool starts)
    {
        Hd6845S chip = Small();
        GoTo(chip, row: 1, raster: 0);
        for (int i = 0; i < column; i++) { chip.Tick(); }
        Set(chip, 7, 1);
        for (int i = column; i < 4; i++) { chip.Tick(); }
        Set(chip, 7, 60);
        for (int i = 0; i < 2 + (lines * 10); i++) { chip.Tick(); }
        chip.VerticalSync.Should().BeFalse();
        Set(chip, 7, 1);
        chip.VerticalSync.Should().Be(starts);
    }

    /// <summary>
    ///  In interlace mode the row that ends the display decides that the next frame is odd, and that has a line added before
    ///  it. When no row ends the display, no frame has one (chapter 19.6).
    /// </summary>
    /// <param name="displayed">R6: the rows shown, of the 4 there are.</param>
    /// <param name="lines">The lines of two frames.</param>
    [TestMethod]
    [DataRow(3, 17)]
    [DataRow(9, 16)]
    public void InterlaceAddsALineBeforeAnOddFrame(int displayed, int lines)
    {
        Hd6845S chip = Small();
        Set(chip, 6, (byte)displayed);
        Set(chip, 8, 1);

        // The start address moves on by a frame's rows, and goes back as a frame starts.
        List<int> starts = [];
        int last = chip.RowStart;
        for (int line = 1; starts.Count < 7; line++)
        {
            for (int i = 0; i < 10; i++) { chip.Tick(); }
            if (chip.RowStart < last) { starts.Add(line); }
            last = chip.RowStart;
        }

        (starts[6] - starts[2]).Should().Be(lines * 2);
    }

    /// <summary>
    ///  In interlace sync and video mode a field shows every other raster. An odd R9 makes a row's lines an odd number, and
    ///  the fields take turns at the longer half (chapter 19.5.2).
    /// </summary>
    /// <param name="maximum">R9.</param>
    /// <param name="even">The rasters of the even field's two rows.</param>
    /// <param name="odd">Those of the odd one's, which a line comes before.</param>
    [TestMethod]
    [DataRow(6, "0 2 4 6 0 2 4 6", "1 3 5 7 1 3 5 7")]
    [DataRow(7, "0 2 4 6 8 1 3 5 7", "1 3 5 7 0 2 4 6 8")]
    public void FieldsShowEveryOtherRaster(int maximum, string even, string odd)
    {
        Hd6845S chip = Chip([9, 6, 8, 0x12, 1, 0, 1, 60, 3, (byte)maximum]);
        int lines = even.Split(' ').Length;
        Rasters(chip, lines).Should().Be(even);
        FinishLine(chip, 0);
        Rasters(chip, lines).Should().Be(odd);
        Rasters(chip, lines).Should().Be(even);
    }

    /// <summary>
    ///  As the mode comes on or goes off R9 is compared with what it is to be at once, and the raster is only the other one
    ///  on the next line, so the row can miss its end and go round (chapter 19.8.1, and the photographs of SHAKER's test of
    ///  it, module B, where R9 is odd).
    /// </summary>
    /// <param name="from">R8 before.</param>
    /// <param name="to">R8 after.</param>
    /// <param name="maximum">R9.</param>
    /// <param name="line">The frame's line that writes it.</param>
    /// <param name="rasters">The rasters from there on.</param>
    [TestMethod]
    [DataRow(0, 3, 6, 0, "0 2 4 6 0 2")]
    [DataRow(0, 3, 6, 2, "2 6 0 2")]
    [DataRow(0, 3, 6, 3, "3 8 10 12 14 16 18 20 22 24 26 28 30 0 2 4 6 0 2")]
    [DataRow(0, 3, 6, 6, "6 0 2 4 6 0")]
    [DataRow(0, 3, 5, 1, "1 4 6 1 3 5 0")]
    [DataRow(0, 3, 5, 2, "2 6 8 10 12 14 16 18 20 22 24 26 28 30 0 2 4 6 1 3")]
    [DataRow(0, 3, 5, 4, "4 10 1 3 5 0")]
    [DataRow(0, 3, 5, 5, "5 12 14 16")]
    [DataRow(3, 0, 6, 2, "4 3 4 5 6 0 1")]
    [DataRow(3, 0, 6, 3, "6 0 1 2")]
    public void InterlaceChangesWithinARow(int from, int to, int maximum, int line, string rasters)
    {
        Hd6845S chip = Chip([9, 6, 8, 0x12, 20, 0, 20, 60, (byte)from, (byte)maximum]);
        Rasters(chip, line);
        for (int i = 0; i < 5; i++) { chip.Tick(); }
        Set(chip, 8, (byte)to);
        string first = chip.RowAddress.ToString();
        FinishLine(chip, 5);
        int rest = rasters.Split(' ').Length - 1;
        (first + " " + Rasters(chip, rest)).Should().Be(rasters);
    }

    /// <summary>
    ///  A line of one character after a row's last still counts the row, also when R9 is written in it (chapter 13.2.4).
    /// </summary>
    /// <param name="maximum">What R9 is written with: 1 as it was, or another.</param>
    /// <param name="counts">Whether the row is counted.</param>
    [TestMethod]
    [DataRow(1, true)]
    [DataRow(2, false)]
    public void LineOfOneCharacterCountsTheRow(int maximum, bool counts)
    {
        Hd6845S chip = Small();
        Set(chip, 7, 2);
        GoTo(chip, row: 0, raster: 1);
        Set(chip, 0, 0);
        Set(chip, 9, (byte)maximum);
        chip.Tick();
        Set(chip, 0, 9);
        Set(chip, 9, 1);
        int characters = 0;
        while (!chip.VerticalSync && characters < 1000)
        {
            chip.Tick();
            characters++;
        }

        // What is left of the row, and another when the first wasn't counted.
        characters.Should().Be(counts ? 10 : 30);
    }

    /// <summary>
    ///  While lines of one character follow each other, a row isn't counted when R9 comes to match (chapter 13.2.1), and a
    ///  match with R7 is spent, as in any line's first two characters (chapter 16.4.1).
    /// </summary>
    [TestMethod]
    public void WritesWhileLinesDontCount()
    {
        Hd6845S chip = Small();
        Set(chip, 7, 1);
        Rasters(chip, 8);
        chip.VerticalSync.Should().BeFalse();
        Set(chip, 0, 0);
        chip.Tick();
        Set(chip, 9, 0);
        chip.Tick();
        Set(chip, 9, 1);
        Set(chip, 7, 60);
        Set(chip, 7, 0);
        Set(chip, 0, 9);
        FinishLine(chip, 0);
        chip.RowAddress.Should().Be(1, "the raster counts again");
        chip.VerticalSync.Should().BeFalse("the match was spent");
        Set(chip, 7, 1);
        FinishLine(chip, 0);
        chip.VerticalSync.Should().BeTrue("the second row starts here");
    }

    /// <summary>
    ///  The mode going off in the first two characters of a frame's last line has it settled again whether it is the last,
    ///  as a change of R9 does (chapter 13.2.1).
    /// </summary>
    /// <param name="column">The character in which R8 is written.</param>
    /// <param name="rasters">The rasters from there on, of an odd field whose rows end at 7.</param>
    [TestMethod]
    [DataRow(1, "7 4 5 6")]
    [DataRow(2, "7 0 1 2")]
    public void InterlaceSettlesTheLastLine(int column, string rasters)
    {
        Hd6845S chip = Chip([9, 6, 8, 0x12, 1, 0, 1, 60, 3, 6]);
        Rasters(chip, 9);
        Rasters(chip, 7).Should().Be("1 3 5 7 1 3 5");
        for (int i = 0; i < column; i++) { chip.Tick(); }
        Set(chip, 8, 0);
        string first = chip.RowAddress.ToString();
        FinishLine(chip, column);
        (first + " " + Rasters(chip, 3)).Should().Be(rasters);
    }

    /// <summary>
    ///  Which rasters a row shows is settled as it starts, whatever R9 becomes in it (chapter 19.8.1).
    /// </summary>
    [TestMethod]
    public void RowKeepsItsRastersAsR9Changes()
    {
        Hd6845S chip = Chip([9, 6, 8, 0x12, 5, 0, 5, 60, 3, 7]);
        Rasters(chip, 6).Should().Be("0 2 4 6 8 1");
        Set(chip, 9, 6);
        Rasters(chip, 5).Should().Be("3 5 7 0 2");
    }

    /// <summary>
    ///  Lines that R5 adds in interlace sync and video mode end the frame without shortening the next one's first row.
    /// </summary>
    /// <param name="adjust">R5.</param>
    [TestMethod]
    [DataRow(3)]
    [DataRow(4)]
    [DataRow(5)]
    public void AddedLinesLeaveTheNextFrameWhole(int adjust)
    {
        Hd6845S chip = Chip([9, 6, 8, 0x12, 2, (byte)adjust, 1, 60, 3, 7]);
        const string Even = "0 2 4 6 8 1 3 5 7 0 2 4 6 8";
        const string Odd = "1 3 5 7 0 2 4 6 8 1 3 5 7";
        for (int i = 0; i < 2; i++)
        {
            // The line before an odd field is one more.
            Rasters(chip, 14).Should().Be(Even);
            Rasters(chip, adjust + 1);
            Rasters(chip, 13).Should().Be(Odd);
            Rasters(chip, adjust);
        }
    }

    /// <summary>
    ///  The time given to the next vertical sync isn't too long where interlace sync and video mode goes off before the line
    ///  that it held the sync for.
    /// </summary>
    [TestMethod]
    public void HeldVerticalSyncIsExpected()
    {
        // The second frame is an odd field, whose second row is the longer one.
        Hd6845S chip = Chip([9, 6, 8, 0x12, 3, 0, 1, 60, 0, 7]);
        Rasters(chip, 40);
        chip.Tick();
        Set(chip, 8, 3);
        Set(chip, 7, 1);
        Set(chip, 8, 0);
        chip.VerticalSync.Should().BeFalse();
        SyncComesNoSooner(chip).Should().Be(9, "the next line starts it");
    }

    /// <summary>
    ///  The time given to the next vertical sync isn't too long where the mode goes off in the line that ends a longer row.
    /// </summary>
    [TestMethod]
    public void VerticalSyncAfterALongerRowIsExpected()
    {
        // That line is one character long, so the row is counted before it ends.
        Hd6845S chip = Chip([9, 6, 8, 0x12, 5, 0, 5, 2, 3, 3]);
        FinishLine(chip, 0);
        FinishLine(chip, 0);
        chip.RowAddress.Should().Be(4);
        Set(chip, 0, 0);
        Set(chip, 8, 0);
        chip.Tick();
        Set(chip, 0, 9);
        SyncComesNoSooner(chip).Should().Be(10, "the next line starts it");
    }

    private static int SyncComesNoSooner(Hd6845S chip)
    {
        int expected = chip.CharactersToVerticalSync;
        int characters = 0;
        while (!chip.VerticalSync && characters < 1000)
        {
            chip.Tick();
            characters++;
        }

        chip.VerticalSync.Should().BeTrue();
        characters.Should().BeGreaterThanOrEqualTo(expected);
        return characters;
    }

    /// <summary>
    ///  The fields' vertical syncs are as far apart one way as the other, also when R7 is a row that is a line longer in
    ///  the odd field (chapter 19.5.2).
    /// </summary>
    /// <param name="position">R7.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    public void FieldsAreHalfALineApart(int position)
    {
        Hd6845S chip = Chip([9, 6, 8, 0x12, 1, 0, 1, (byte)position, 3, 7]);
        List<int> starts = [];
        for (int i = 0; starts.Count < 6; i++)
        {
            bool was = chip.VerticalSync;
            chip.Tick();
            if (chip.VerticalSync && !was) { starts.Add(i); }
        }

        // Two fields of 9 lines, and the one added.
        for (int i = 2; i < 6; i++) { (starts[i] - starts[i - 1]).Should().Be(95); }
    }

    /// <summary>
    ///  The cursor shows at R14-R15 on lines R10-R11, which can wrap round, and blinks as R10 says.
    /// </summary>
    [TestMethod]
    public void CursorShowsAtItsAddressAndLines()
    {
        Hd6845S chip = Small();
        Set(chip, 14, 0x01);
        Set(chip, 15, 0x02);
        Set(chip, 11, 1);
        chip.CursorAddress.Should().Be(0x102);
        chip.ShowsCursor(0x102, 0).Should().BeTrue();
        chip.ShowsCursor(0x102, 1).Should().BeTrue();
        chip.ShowsCursor(0x102, 2).Should().BeFalse();
        chip.ShowsCursor(0x103, 1).Should().BeFalse();
        Set(chip, 10, 3);
        chip.ShowsCursor(0x102, 2).Should().BeFalse("the lines go round from 3 to 1");
        chip.ShowsCursor(0x102, 4).Should().BeTrue();

        Set(chip, 10, 0x20);
        chip.ShowsCursor(0x102, 0).Should().BeFalse("blink mode 1 turns the cursor off");
        foreach ((byte start, int period) in ((byte, int)[])[(0x40, 8), (0x60, 16)])
        {
            Set(chip, 10, start);
            for (int field = 0; field < 40; field++)
            {
                chip.ShowsCursor(0x102, 0).Should().Be((chip.Fields & period) != 0);
                int was = chip.Fields;
                while (chip.Fields == was) { chip.Tick(); }
            }
        }

        Set(chip, 8, 0x90);
        (chip.DisplaySkew, chip.CursorSkew, chip.Interlaced).Should().Be((1, 2, false));
    }

    /// <summary>
    ///  The light pen's strobe latches the current address into R16 and R17, which can be read.
    /// </summary>
    [TestMethod]
    public void LightPenLatchesTheAddress()
    {
        Hd6845S chip = Small();
        for (int i = 0; i < 5; i++) { chip.Tick(); }
        chip.StrobeLightPen();
        chip.Tick();
        chip.Write(0, 16);
        chip.Read(1).Should().Be(0x01);
        chip.Write(0, 17);
        chip.Read(1).Should().Be(0x05);
    }

    private static string Rasters(Hd6845S chip, int lines)
    {
        List<int> rasters = [];
        for (int i = 0; i < lines; i++)
        {
            rasters.Add(chip.RowAddress);
            FinishLine(chip, 0);
        }

        return string.Join(' ', rasters);
    }

    // Ten characters a line, 6 shown, sync at 8 for 2; 4 rows of 2 lines, 3 shown, and a sync no row reaches.
    private static Hd6845S Small(byte adjust = 0) => Chip([9, 6, 8, 0x12, 3, adjust, 3, 60, 0, 1, 0, 0, 0x01, 0x00]);

    private static Hd6845S Chip(ReadOnlySpan<byte> values)
    {
        Hd6845S chip = new();
        for (int register = 0; register < values.Length; register++) { Set(chip, register, values[register]); }
        chip.Reset();
        return chip;
    }

    private static void Set(Hd6845S chip, int register, byte value)
    {
        chip.Write(0, (byte)register);
        chip.Write(1, value);
    }

    // Runs the small frame to the start of a line, from the start of the frame.
    private static void GoTo(Hd6845S chip, int row, int raster)
    {
        for (int i = 0; i < ((row * 2) + raster) * 10; i++) { chip.Tick(); }
        chip.RowAddress.Should().Be(raster);
    }

    private static void FinishLine(Hd6845S chip, int column)
    {
        for (int i = column; i < 10; i++) { chip.Tick(); }
    }
}
