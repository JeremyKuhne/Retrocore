// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The 6845's counters, syncs, cursor and interlace, stepped a character at a time.
/// </summary>
[TestClass]
public class Crtc6845Tests
{
    /// <summary>
    ///  A small frame: 10 characters a line, 6 displayed, sync at 8 for 2; 4 rows of 2 lines and 1 adjust line, 3
    ///  displayed, vertical sync at row 3 for 1 line; start address $100.
    /// </summary>
    /// <returns>The CRTC, at the top of the frame.</returns>
    private static Crtc6845 Small()
    {
        Crtc6845 crtc = new();
        byte[] values = [9, 6, 8, 0x12, 3, 1, 3, 3, 0, 1, 0x00, 0, 0x01, 0x00, 0x01, 0x07];
        for (int register = 0; register < values.Length; register++)
        {
            crtc.Write(0, (byte)register);
            crtc.Write(1, values[register]);
        }

        crtc.Reset();
        return crtc;
    }

    /// <summary>
    ///  The frame ends with the line that was its last as the line's first two characters went by, whatever R4 becomes
    ///  later in it. Area 5150 sets a frame up with this (see <see cref="Crtc6845"/>).
    /// </summary>
    /// <param name="characters">The characters of the last line before R4 changes.</param>
    /// <param name="ends">Whether the frame still ends with that line.</param>
    [TestMethod]
    [DataRow(1, false)]
    [DataRow(2, true)]
    [DataRow(9, true)]
    public void TheLastLineIsSettledAsItStarts(int characters, bool ends)
    {
        Crtc6845 crtc = Small();
        crtc.Write(0, 5);
        crtc.Write(1, 0);

        // The fourth and last row's second line starts after 7 lines. The character it starts with is the first.
        for (int i = 0; i < (7 * 10) + characters - 1; i++) { crtc.Tick(); }
        crtc.Write(0, 4);
        crtc.Write(1, 5);
        for (int i = characters - 1; i < 10; i++) { crtc.Tick(); }
        crtc.Fields.Should().Be(ends ? 1 : 0);
        crtc.DisplayEnable.Should().Be(ends);
    }

    /// <summary>
    ///  Area 5150's twister has frames of one row of two lines. In the first line it makes the row one line high and
    ///  the frame two rows, and the frame goes on with the second row.
    /// </summary>
    [TestMethod]
    public void ALineMadeARowsLastDoesNotEndTheFrame()
    {
        Crtc6845 crtc = Small();
        SetFrame(rows: 0, adjust: 0, height: 1);
        crtc.Reset();
        for (int i = 0; i < 20; i++) { crtc.Tick(); }
        crtc.Fields.Should().Be(1);
        for (int i = 0; i < 5; i++) { crtc.Tick(); }
        SetFrame(rows: 1, adjust: 0, height: 0);
        for (int i = 0; i < 5; i++) { crtc.Tick(); }
        crtc.Fields.Should().Be(1);
        crtc.Address.Should().Be(0x106, "the second row follows");
        for (int i = 0; i < 10; i++) { crtc.Tick(); }
        crtc.Fields.Should().Be(2);

        void SetFrame(byte rows, byte adjust, byte height)
        {
            foreach ((byte register, byte value) in ((byte, byte)[])[(4, rows), (5, adjust), (9, height)])
            {
                crtc.Write(0, register);
                crtc.Write(1, value);
            }
        }
    }

    /// <summary>
    ///  Skipping characters settles the last line as stepping through them does.
    /// </summary>
    [TestMethod]
    public void SkippedCharactersSettleTheLastLine()
    {
        Crtc6845 stepped = Small();
        Crtc6845 skipped = Small();
        for (int i = 0; i < 4000; i++)
        {
            if (i % 7 == 0)
            {
                byte value = (byte)(1 + (i % 3));
                foreach (Crtc6845 crtc in (Crtc6845[])[stepped, skipped])
                {
                    crtc.Write(0, (byte)(i % 2 == 0 ? 4 : 9));
                    crtc.Write(1, value);
                }
            }

            stepped.Tick();
            if (skipped.QuietCharacters > 0) { skipped.SkipQuietCharacters(1); } else { skipped.Tick(); }
            (skipped.Address, skipped.RowAddress, skipped.Fields, skipped.VerticalSync).Should()
                .Be((stepped.Address, stepped.RowAddress, stepped.Fields, stepped.VerticalSync), $"character {i}");
        }
    }

    /// <summary>
    ///  Each line steps the address across the displayed characters; each row starts R1 on from the last.
    /// </summary>
    [TestMethod]
    public void AddressesFollowRowsAndLines()
    {
        Crtc6845 crtc = Small();
        crtc.Address.Should().Be(0x100);
        crtc.DisplayEnable.Should().BeTrue();

        for (int i = 0; i < 6; i++) { crtc.Tick(); }
        crtc.DisplayEnable.Should().BeFalse("character 6 is past R1");
        crtc.Address.Should().Be(0x106);

        for (int i = 0; i < 4; i++) { crtc.Tick(); }
        crtc.RowAddress.Should().Be(1);
        crtc.Address.Should().Be(0x100, "the second line of a row repeats its addresses");

        for (int i = 0; i < 10; i++) { crtc.Tick(); }
        crtc.RowAddress.Should().Be(0);
        crtc.Address.Should().Be(0x106, "the next row starts R1 characters on");
    }

    /// <summary>
    ///  The horizontal sync starts at R2 and lasts R3's low nibble; the vertical sync starts at row R7 and lasts R3's
    ///  high nibble in lines; a frame is (R4 + 1) × (R9 + 1) + R5 lines.
    /// </summary>
    [TestMethod]
    public void SyncsAndFrameLength()
    {
        Crtc6845 crtc = Small();
        int horizontal = 0;
        int firstHorizontal = -1;
        for (int i = 0; i < 10; i++)
        {
            crtc.Tick();
            if (crtc.HorizontalSync)
            {
                horizontal++;
                if (firstHorizontal < 0) { firstHorizontal = i + 1; }
            }
        }

        firstHorizontal.Should().Be(8);
        horizontal.Should().Be(2);

        crtc.Reset();
        int fields = crtc.Fields;
        int lines = 0;
        int verticalLines = 0;
        while (crtc.Fields == fields)
        {
            for (int i = 0; i < 10; i++) { crtc.Tick(); }
            lines++;
            if (crtc.VerticalSync) { verticalLines++; }
        }

        lines.Should().Be(9, "4 rows of 2 lines and 1 adjust line");
        verticalLines.Should().Be(1);
    }

    /// <summary>
    ///  The cursor shows at R14-R15 on lines R10-R11; blink mode 1 hides it.
    /// </summary>
    [TestMethod]
    public void CursorShowsAtItsAddress()
    {
        Crtc6845 crtc = Small();
        crtc.Write(0, 15);
        crtc.Write(1, 0x02);
        crtc.Write(0, 11);
        crtc.Write(1, 1);
        crtc.Reset();
        crtc.Tick();
        crtc.Tick();
        crtc.Cursor.Should().BeTrue();
        crtc.Tick();
        crtc.Cursor.Should().BeFalse();

        crtc.Write(0, 10);
        crtc.Write(1, 0x20);
        crtc.Reset();
        crtc.Tick();
        crtc.Tick();
        crtc.Cursor.Should().BeFalse("blink mode 1 turns the cursor off");
    }

    /// <summary>
    ///  In interlace sync and video mode the raster line counts by two from the field's parity, and the skews delay
    ///  the display enable and cursor.
    /// </summary>
    [TestMethod]
    public void InterlaceAndSkew()
    {
        Crtc6845 crtc = Small();
        crtc.Write(0, 8);
        crtc.Write(1, 0x13);
        crtc.Write(0, 9);
        crtc.Write(1, 3);
        crtc.Reset();
        crtc.DisplayEnable.Should().BeFalse("the display skew is 1");
        crtc.Displayed.Should().BeTrue();
        crtc.Tick();
        crtc.DisplayEnable.Should().BeTrue();

        for (int i = 0; i < 9; i++) { crtc.Tick(); }
        crtc.RowAddress.Should().Be(2, "lines count by two");

        int fields = crtc.Fields;
        while (crtc.Fields == fields) { crtc.Tick(); }
        crtc.OddField.Should().BeTrue();
        crtc.RowAddress.Should().Be(1, "the odd field starts on line 1");

        crtc.Reset();
        crtc.RowAddress.Should().Be(1, "a reset in the odd field starts on its line");
    }

    /// <summary>
    ///  The raster and adjust counters end on a match: lowered below the count, R9 and R5 are met only after the 5-bit
    ///  counter wraps. R2 = 0 starts the horizontal sync on the first line after a reset, and R12 and R13 read back.
    /// </summary>
    [TestMethod]
    public void CountersEndOnAMatch()
    {
        Crtc6845 crtc = Small();
        crtc.Write(0, 9);
        crtc.Write(1, 7);                       // eight lines a row
        crtc.Reset();
        for (int i = 0; i < 10 * 4; i++) { crtc.Tick(); }
        crtc.RowAddress.Should().Be(4);
        crtc.Write(1, 2);                       // R9 lowered below line 4
        int lines = 0;
        while (crtc.Address != 0x106 && lines < 100)
        {
            for (int i = 0; i < 10; i++) { crtc.Tick(); }
            lines++;
        }

        lines.Should().Be(32 - 4 + 2 + 1, "the counter runs to 31, wraps and ends the row on line 2; the next starts R1 on");

        crtc = Small();
        crtc.Write(0, 2);
        crtc.Write(1, 0);
        crtc.Reset();
        crtc.HorizontalSync.Should().BeTrue("R2 = 0 matches column 0");

        crtc.Write(0, 12);
        crtc.Read(1).Should().Be(0x01, "the HD6845S reads the start address back");
    }

    /// <summary>
    ///  A clone has registers of its own.
    /// </summary>
    [TestMethod]
    public void CloneKeepsItsOwnRegisters()
    {
        Crtc6845 crtc = Small();
        Crtc6845 copy = crtc.Clone();
        crtc.Write(0, 14);
        crtc.Write(1, 0x22);
        copy.Write(0, 14);
        copy.Read(1).Should().Be(0x01);
        crtc.Read(1).Should().Be(0x22);
    }

    /// <summary>
    ///  When R0 is lowered below the current character, the 8-bit counter wraps round to meet it.
    /// </summary>
    [TestMethod]
    public void LoweringTheTotalWrapsTheCounter()
    {
        Crtc6845 crtc = Small();
        for (int i = 0; i < 8; i++) { crtc.Tick(); }
        crtc.Write(0, 0);
        crtc.Write(1, 4);
        int ticks = 0;
        while (crtc.RowAddress == 0 && ticks < 1000) { crtc.Tick(); ticks++; }
        ticks.Should().Be(256 - 8 + 4 + 1, "the counter runs to 255, wraps and ends the line at the new total");
    }

    /// <summary>
    ///  A reset takes row 0's matches at once: R6 = 0 blanks the display, R7 = 0 starts the vertical sync and R1 = 0
    ///  blanks the first character.
    /// </summary>
    [TestMethod]
    public void ResetTakesRowZeroMatches()
    {
        Crtc6845 crtc = Small();
        crtc.Write(0, 6);
        crtc.Write(1, 0);
        crtc.Write(0, 7);
        crtc.Write(1, 0);
        crtc.Reset();
        crtc.Displayed.Should().BeFalse();
        crtc.VerticalSync.Should().BeTrue();

        crtc = Small();
        crtc.Write(0, 1);
        crtc.Write(1, 0);
        crtc.Reset();
        crtc.Displayed.Should().BeFalse();
    }
}
