// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The VGA's CRT controller, with the values of IBM's BIOS, against the registers and the timing diagrams of its
///  <i>Personal System/2 Hardware Interface Technical Reference</i>.
/// </summary>
[TestClass]
public class VgaCrtcTests
{
    private const int CursorStart = 0x0A;
    private const int CursorEnd = 0x0B;
    private const int VerticalRetraceEnd = 0x11;

    // The registers from 0 to 18h, by the BIOS's mode. 03+ is mode 3 with 400 lines, and 03 the one with 200.
    private static readonly Dictionary<string, string> s_modes = new()
    {
        ["01"] = "2D2728902BA0BF1F00C70607000000009C8E8F141F96B9A3FF",
        ["03"] = "5F4F50825581BF1F00C70607000000009C8E8F281F96B9A3FF",
        ["03+"] = "5F4F50825581BF1F004F0D0E000000009C8E8F281F96B9A3FF",
        ["06"] = "5F4F50825480BF1F00C10000000000009C8E8F280096B9C2FF",
        ["07"] = "5F4F50825581BF1F004D0B0C0000000083855D280D63BAA3FF",
        ["0E"] = "5F4F50825480BF1F00C00000000000009C8E8F280096B9E3FF",
        ["10"] = "5F4F50825480BF1F004000000000000083855D280F63BAE3FF",
        ["12"] = "5F4F508254800B3E0040000000000000EA8CDF2800E704E3FF",
        ["13"] = "5F4F50825480BF1F00410000000000009C8E8F284096B9A3FF"
    };

    /// <summary>
    ///  The BIOS's values give the frames of IBM's timing diagrams: the whole of it, what shows with the border, the
    ///  picture, the lines between the border's end and the vertical retrace, and the retrace's two.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="dots">The dots of a character.</param>
    /// <param name="width">The dots of a line.</param>
    /// <param name="height">The lines of a frame.</param>
    /// <param name="shownWidth">The dots of a line that aren't blanked.</param>
    /// <param name="shownHeight">The lines that aren't blanked.</param>
    /// <param name="lines">The picture's lines.</param>
    /// <param name="porch">The lines from the vertical blanking's start to the retrace's.</param>
    [TestMethod]
    [DataRow("03+", 9, 900, 449, 738, 414, 400, 5)]
    [DataRow("07", 9, 900, 449, 738, 362, 350, 31)]
    [DataRow("0E", 8, 800, 449, 656, 414, 400, 5)]
    [DataRow("13", 8, 800, 449, 656, 414, 400, 5)]
    [DataRow("10", 8, 800, 449, 656, 362, 350, 31)]
    [DataRow("12", 8, 800, 525, 656, 496, 480, 2)]
    public void ModesHaveIbmsTiming(
        string mode,
        int dots,
        int width,
        int height,
        int shownWidth,
        int shownHeight,
        int lines,
        int porch)
    {
        VgaCrtc crtc = Create(mode);
        int fields = crtc.Fields;
        int characters = 0;
        int shown = 0;
        int picture = 0;
        int retraces = 0;
        int firstBlank = -1;
        int firstRetrace = -1;
        HashSet<int> shownLines = [];
        do
        {
            characters++;
            if (crtc.DisplayEnable)
            {
                picture++;
                crtc.Blank.Should().BeFalse();
            }

            if (!crtc.Blank)
            {
                // The border's left side comes before its line is counted.
                shown++;
                if (crtc.Cell <= 80) { shownLines.Add(crtc.Line); }
            }

            if (crtc.Cell == 0)
            {
                if (crtc.VerticalSync)
                {
                    retraces++;
                    if (firstRetrace < 0) { firstRetrace = crtc.Line; }
                }

                if (firstBlank < 0 && crtc.Blank) { firstBlank = crtc.Line; }
            }

            crtc.Tick();
        }
        while (crtc.Line != 0 || crtc.Cell != 0);

        (characters * dots).Should().Be(width * height);
        shownLines.Count.Should().Be(shownHeight);
        (shown * dots).Should().Be(shownWidth * shownHeight);
        picture.Should().Be(80 * lines);
        (firstRetrace - firstBlank).Should().Be(porch);
        retraces.Should().Be(2);
        crtc.Fields.Should().Be(fields + 1);

        // The border is as wide on the left as on the right, and as high above as below.
        int border = (shownHeight - lines) / 2;
        firstBlank.Should().Be(lines + border);
        shownLines.Count(line => line >= firstBlank).Should().Be(border);
        for (int cell = 0; cell < 80; cell++) { crtc.Tick(); }
        crtc.Blank.Should().BeFalse();
        crtc.Tick();
        crtc.Blank.Should().BeTrue();
        while (crtc.Cell != 98) { crtc.Tick(); }
        crtc.Blank.Should().BeTrue();
        crtc.Tick();
        crtc.Blank.Should().BeFalse();
    }

    /// <summary>
    ///  The horizontal retrace is twelve characters, moved by the delay of its register.
    /// </summary>
    /// <param name="delay">The delay.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(3)]
    public void HorizontalRetraceCanBeDelayed(int delay)
    {
        VgaCrtc crtc = Create("12");
        Write(crtc, 0x05, (byte)(0x80 | (delay << 5)));
        List<int> cells = [];
        for (int cell = 0; cell < 100; cell++)
        {
            if (crtc.HorizontalSync) { cells.Add(crtc.Cell); }
            crtc.Tick();
        }

        cells.Should().Equal(Enumerable.Range(84 + delay, 12));
        Write(crtc, 0x17, 0x63);
        for (int cell = 0; cell < 100; cell++)
        {
            crtc.HorizontalSync.Should().BeFalse();
            crtc.Tick();
        }
    }

    /// <summary>
    ///  Turning the retraces off holds the vertical one off as well.
    /// </summary>
    [TestMethod]
    public void RetracesCanBeOff()
    {
        VgaCrtc crtc = Create("12");
        Write(crtc, 0x17, 0x63);
        int fields = crtc.Fields;
        for (int line = 0; line < 525; line++)
        {
            RunLine(crtc);
            crtc.VerticalSync.Should().BeFalse();
        }

        crtc.Fields.Should().Be(fields);

        Write(crtc, 0x17, 0xE3);
        while (!crtc.VerticalSync) { RunLine(crtc); }
        Write(crtc, 0x17, 0x63);
        crtc.VerticalSync.Should().BeFalse("it ends at once");
    }

    /// <summary>
    ///  The skew of the display enable signal moves the picture.
    /// </summary>
    [TestMethod]
    public void DisplayEnableCanBeSkewed()
    {
        VgaCrtc crtc = Create("12");
        Write(crtc, 0x03, 0xC2);
        crtc.Cell.Should().Be(-2);
        crtc.DisplayEnable.Should().BeFalse();
        crtc.Tick();
        crtc.Tick();
        crtc.Cell.Should().Be(0);
        crtc.DisplayEnable.Should().BeTrue();
        for (int cell = 0; cell < 79; cell++) { crtc.Tick(); }
        crtc.DisplayEnable.Should().BeTrue();
        crtc.Tick();
        crtc.DisplayEnable.Should().BeFalse();
    }

    /// <summary>
    ///  A mode's rows start where the offset register puts them, and each row has its lines, twice where the mode
    ///  doubles them.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="line">The line of the frame.</param>
    /// <param name="cell">The character of the line.</param>
    /// <param name="rowScan">The line of the row.</param>
    /// <param name="address">The address in the planes.</param>
    [TestMethod]
    [DataRow("03+", 0, 1, 0, 0x0002)]
    [DataRow("03+", 15, 1, 15, 0x0002)]
    [DataRow("03+", 16, 1, 0, 0x00A2)]
    [DataRow("03+", 399, 79, 15, 0x0F9E)]
    [DataRow("03", 1, 0, 0, 0x0000)]
    [DataRow("03", 2, 0, 1, 0x0000)]
    [DataRow("03", 16, 0, 0, 0x00A0)]
    [DataRow("01", 16, 39, 0, 0x009E)]
    [DataRow("06", 1, 1, 0, 0x0001)]
    [DataRow("06", 2, 1, 1, 0x2001)]
    [DataRow("06", 4, 1, 0, 0x0051)]
    [DataRow("0E", 3, 5, 0, 0x0055)]
    [DataRow("12", 479, 79, 0, 0x95FF)]
    [DataRow("13", 2, 1, 0, 0x0144)]
    [DataRow("13", 103, 16, 1, 0x4001)]
    public void RowsAdvance(string mode, int line, int cell, int rowScan, int address)
    {
        VgaCrtc crtc = Create(mode);
        for (int index = 0; index < line; index++) { RunLine(crtc); }
        crtc.Line.Should().Be(line);
        crtc.RowScan.Should().Be(rowScan);
        crtc.AddressAt(cell).Should().Be(address);
    }

    /// <summary>
    ///  The mode control and underline registers choose how the counter goes on and how its bits reach the address
    ///  pins.
    /// </summary>
    /// <param name="modeControl">The mode control register.</param>
    /// <param name="underline">The underline location register.</param>
    /// <param name="start">The start address.</param>
    /// <param name="cell">The character of the line.</param>
    /// <param name="address">The address.</param>
    [TestMethod]
    [DataRow(0xE3, 0x00, 0x8000, 5, 0x8005)]
    [DataRow(0xEB, 0x00, 0x8000, 5, 0x8002)]
    [DataRow(0xE3, 0x20, 0x8000, 9, 0x8002)]
    [DataRow(0xEB, 0x20, 0x8000, 9, 0x8004)]
    [DataRow(0xA3, 0x00, 0x8000, 5, 0x000B)]
    [DataRow(0x83, 0x00, 0x8000, 5, 0x000A)]
    [DataRow(0x83, 0x00, 0x2000, 5, 0x400B)]
    [DataRow(0xA3, 0x40, 0x1000, 5, 0x4015)]
    [DataRow(0xE3, 0x40, 0x2000, 5, 0x8016)]
    [DataRow(0xE2, 0x00, 0x2000, 5, 0x0005)]
    [DataRow(0xE1, 0x00, 0x4000, 5, 0x0005)]
    [DataRow(0xE3, 0x00, 0xFFFF, 2, 0x0001)]
    public void CounterReachesTheAddress(int modeControl, int underline, int start, int cell, int address)
    {
        VgaCrtc crtc = Create("12");
        Write(crtc, 0x17, (byte)modeControl);
        Write(crtc, 0x14, (byte)underline);
        SetStart(crtc, start);
        RunFrame(crtc);
        crtc.AddressAt(cell).Should().Be(address);
    }

    /// <summary>
    ///  Row scan counter bits 0 and 1 take the place of address bits 13 and 14.
    /// </summary>
    [TestMethod]
    public void RowScanReplacesAddressBits()
    {
        VgaCrtc crtc = Create("12");
        Write(crtc, 0x09, 0x43);
        Write(crtc, 0x17, 0xE0);
        RunFrame(crtc);
        List<int> addresses = [];
        for (int line = 0; line < 5; line++)
        {
            addresses.Add(crtc.AddressAt(1));
            RunLine(crtc);
        }

        addresses.Should().Equal(0x0001, 0x2001, 0x4001, 0x6001, 0x0051);
    }

    /// <summary>
    ///  A new start address waits for the vertical retrace, and the preset row scan is the first row's alone.
    /// </summary>
    [TestMethod]
    public void StartAddressWaitsForTheRetrace()
    {
        VgaCrtc crtc = Create("03+");
        SetStart(crtc, 0x0100);
        Write(crtc, 0x08, 0x0E);
        crtc.AddressAt(0).Should().Be(0);
        while (!crtc.VerticalSync) { RunLine(crtc); }
        SetStart(crtc, 0x0200);
        while (crtc.Line != 0) { RunLine(crtc); }
        crtc.AddressAt(0).Should().Be(0x0200, "the counter 100h is a word's address");
        crtc.RowScan.Should().Be(14);
        RunLine(crtc);
        RunLine(crtc);
        crtc.RowScan.Should().Be(0);
        crtc.AddressAt(0).Should().Be(0x02A0);
        RunFrame(crtc);
        crtc.AddressAt(0).Should().Be(0x0400);
    }

    /// <summary>
    ///  The line compare, with its bits in three registers, starts the memory's address 0 at the next line.
    /// </summary>
    /// <param name="line">The line compare.</param>
    [TestMethod]
    [DataRow(0x040)]
    [DataRow(0x100)]
    [DataRow(0x1A3)]
    [DataRow(0x201)]
    public void LineCompareSplitsTheScreen(int line)
    {
        VgaCrtc crtc = Create("12");
        Write(crtc, 0x06, 0xFF);
        SetStart(crtc, 0x1000);
        Write(crtc, 0x18, (byte)line);
        Write(crtc, 0x07, (byte)(0x2E | ((line & 0x100) >> 4)));
        Write(crtc, 0x09, (byte)((line & 0x200) >> 3));
        RunFrame(crtc);
        crtc.IsSplit.Should().BeFalse();
        for (int index = 0; index < line; index++) { RunLine(crtc); }
        crtc.Line.Should().Be(line);
        crtc.IsSplit.Should().BeFalse();
        crtc.AddressAt(0).Should().Be((0x1000 + (line * 80)) & 0xFFFF);
        RunLine(crtc);
        crtc.IsSplit.Should().BeTrue();
        crtc.AddressAt(0).Should().Be(0);
        RunLine(crtc);
        crtc.AddressAt(0).Should().Be(80);
    }

    /// <summary>
    ///  A split in a row of characters starts a row, without the preset row scan.
    /// </summary>
    [TestMethod]
    public void LineCompareStartsARow()
    {
        VgaCrtc crtc = Create("03+");
        Write(crtc, 0x08, 0x03);
        Write(crtc, 0x18, 20);
        Write(crtc, 0x07, 0x0F);
        Write(crtc, 0x09, 0x0F);
        RunFrame(crtc);
        for (int index = 0; index <= 20; index++) { RunLine(crtc); }
        crtc.RowScan.Should().Be(0);
        crtc.AddressAt(0).Should().Be(0);
    }

    /// <summary>
    ///  With doubled lines a split waits for the end of the pair, and its rows are whole pairs.
    /// </summary>
    /// <param name="compare">The line compare.</param>
    [TestMethod]
    [DataRow(20)]
    [DataRow(21)]
    public void SplitKeepsDoubledLinesInPairs(int compare)
    {
        VgaCrtc crtc = Create("0E");
        SetStart(crtc, 0x1000);
        Write(crtc, 0x18, (byte)compare);
        Write(crtc, 0x07, 0x0F);
        Write(crtc, 0x09, 0x80);
        RunFrame(crtc);
        for (int line = 0; line < 20; line++) { RunLine(crtc); }
        List<int> addresses = [];
        for (int line = 20; line < 26; line++)
        {
            addresses.Add(crtc.AddressAt(0));
            crtc.IsSplit.Should().Be(line >= 22);
            RunLine(crtc);
        }

        addresses.Should().Equal(0x1320, 0x1320, 0, 0, 80, 80);
        RunFrame(crtc);
        crtc.IsSplit.Should().BeFalse();
    }

    /// <summary>
    ///  With the vertical clock halved, the vertical registers count pairs of lines, and the rows' lines stay single.
    /// </summary>
    [TestMethod]
    public void VerticalClockCanBeHalved()
    {
        VgaCrtc crtc = Create("12");
        Write(crtc, 0x17, 0xE7);
        RunFrame(crtc);
        crtc.AddressAt(0).Should().Be(0);
        RunLine(crtc);
        crtc.Line.Should().Be(0);
        crtc.AddressAt(0).Should().Be(80);
        int lines = 1;
        do
        {
            RunLine(crtc);
            lines++;
        }
        while (crtc.Line != 0);

        lines.Should().Be(1050);
    }

    /// <summary>
    ///  The cursor shows from its first line to its last, not at all when the first is the higher or it is off, and as
    ///  far to the right as its skew says.
    /// </summary>
    /// <param name="start">The cursor start register.</param>
    /// <param name="end">The cursor end register.</param>
    /// <param name="cell">The character that has the cursor.</param>
    /// <param name="lines">The lines of the row that have it.</param>
    [TestMethod]
    [DataRow(0x0D, 0x0E, 7, new int[] { 13, 14 })]
    [DataRow(0x03, 0x03, 7, new int[] { 3 })]
    [DataRow(0x0D, 0x1F, 7, new int[] { 13, 14, 15 })]
    [DataRow(0x0E, 0x0D, 7, new int[] { })]
    [DataRow(0x2D, 0x0E, 7, new int[] { })]
    [DataRow(0x0D, 0x2E, 8, new int[] { 13, 14 })]
    [DataRow(0x0D, 0x6E, 10, new int[] { 13, 14 })]
    public void CursorHasItsLines(int start, int end, int cell, int[] lines)
    {
        VgaCrtc crtc = Create("03+");
        Write(crtc, CursorStart, (byte)start);
        Write(crtc, CursorEnd, (byte)end);
        Write(crtc, 0x0E, 0);
        Write(crtc, 0x0F, 80 + 7);
        List<int> found = [];
        for (int line = 0; line < 400; line++)
        {
            for (int index = 0; index < 80; index++)
            {
                if (!crtc.IsCursorAt(index)) { continue; }
                index.Should().Be(cell);
                (line / 16).Should().Be(1);
                found.Add(crtc.RowScan);
            }

            RunLine(crtc);
        }

        found.Should().Equal(lines);
    }

    /// <summary>
    ///  The underline is at one line of the row.
    /// </summary>
    [TestMethod]
    public void UnderlineHasItsLine()
    {
        VgaCrtc crtc = Create("07");
        List<int> lines = [];
        for (int line = 0; line < 28; line++)
        {
            if (crtc.IsUnderline) { lines.Add(line); }
            RunLine(crtc);
        }

        lines.Should().Equal(13, 27);
    }

    /// <summary>
    ///  The interrupt comes at the picture's end, holds until its register clears it, and can be kept off the line.
    /// </summary>
    [TestMethod]
    public void PictureEndInterrupts()
    {
        VgaCrtc crtc = Create("12");
        Write(crtc, VerticalRetraceEnd, 0x0C);
        RunFrame(crtc);
        crtc.Interrupt.Should().BeFalse("the clear bit is still 0");

        Write(crtc, VerticalRetraceEnd, 0x1C);
        while (crtc.Line < 479) { RunLine(crtc); }
        crtc.Interrupt.Should().BeFalse();
        RunLine(crtc);
        crtc.Interrupt.Should().BeTrue();
        RunFrame(crtc);
        crtc.Interrupt.Should().BeTrue();
        Write(crtc, VerticalRetraceEnd, 0x3C);
        crtc.Interrupt.Should().BeFalse("bit 5 turns the line off");
        Write(crtc, VerticalRetraceEnd, 0x1C);
        crtc.Interrupt.Should().BeTrue("and not the flip-flop");
        Write(crtc, VerticalRetraceEnd, 0x0C);
        crtc.Interrupt.Should().BeFalse();
        Write(crtc, VerticalRetraceEnd, 0x1C);
        crtc.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  The protection keeps registers 0 to 7 as they are, but for the line compare's bit.
    /// </summary>
    [TestMethod]
    public void ProtectionKeepsTheTiming()
    {
        VgaCrtc crtc = Create("12");
        byte[] before = crtc.Registers[..8].ToArray();
        Write(crtc, VerticalRetraceEnd, 0x8C);
        for (int index = 0; index < 8; index++) { Write(crtc, index, (byte)~before[index]); }
        crtc.Registers[..7].ToArray().Should().Equal(before[..7]);
        crtc.Registers[7].Should().Be(0x2E);
        Write(crtc, 0x07, 0xFF);
        crtc.Registers[7].Should().Be(0x3E);
        Write(crtc, 0x08, 0x05);
        crtc.Registers[8].Should().Be(0x05);
        Write(crtc, VerticalRetraceEnd, 0x0C);
        Write(crtc, 0x00, 0x12);
        crtc.Registers[0].Should().Be(0x12);
    }

    /// <summary>
    ///  The index and the registers read back the bits that they have, and an index with no register reads
    ///  <c>FFh</c>.
    /// </summary>
    [TestMethod]
    public void RegistersReadBack()
    {
        VgaCrtc crtc = new();
        byte[] expected =
        [
            0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F, 0xFF, 0x3F, 0x7F, 0xFF,
            0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F, 0xFF, 0xFF, 0xEF, 0xFF, 0xFF
        ];

        for (int index = 0; index < expected.Length; index++)
        {
            Write(crtc, index, 0xFF);
            crtc.Read(0).Should().Be((byte)index);
            crtc.Read(1).Should().Be(expected[index], $"register {index:X2}h");
        }

        crtc.Write(0, 0xE5);
        crtc.Read(0).Should().Be(0x05);
        crtc.Reset();
        crtc.Read(0).Should().Be(0);
        crtc.Registers.ToArray().Should().OnlyContain(value => value == 0);
    }

    /// <summary>
    ///  Registers <c>10h</c> and <c>11h</c> give the address counter while the end horizontal blanking register's bit 7
    ///  is off, and take writes all the same.
    /// </summary>
    [TestMethod]
    public void CounterReadsInTheLightPensPlace()
    {
        VgaCrtc crtc = Create("12");
        SetStart(crtc, 0x1234);
        RunFrame(crtc);
        for (int cell = 0; cell < 5; cell++) { crtc.Tick(); }
        Read(crtc, 0x10).Should().Be(0xEA);
        Read(crtc, 0x11).Should().Be(0x0C);
        Write(crtc, 0x03, 0x02);
        Read(crtc, 0x10).Should().Be(0x12);
        Read(crtc, 0x11).Should().Be(0x39);
        Write(crtc, 0x10, 0xEB);
        crtc.Registers[0x10].Should().Be(0xEB);
        Read(crtc, 0x12).Should().Be(0xDF);
    }

    /// <summary>
    ///  Makes a controller in a mode of the BIOS, at the first character of a frame.
    /// </summary>
    /// <param name="mode">The mode's name in the table.</param>
    /// <returns>The controller.</returns>
    internal static VgaCrtc Create(string mode)
    {
        VgaCrtc crtc = new();
        byte[] registers = Convert.FromHexString(s_modes[mode]);
        for (int index = 0; index < registers.Length; index++) { Write(crtc, index, registers[index]); }

        // The BIOS leaves registers 0 to 7 protected, and most tests change them.
        Write(crtc, VerticalRetraceEnd, (byte)(registers[VerticalRetraceEnd] & 0x7F));

        // One frame takes the start address and settles the signals.
        RunFrame(crtc);
        RunFrame(crtc);
        return crtc;
    }

    /// <summary>
    ///  Goes on to the first character of the next line.
    /// </summary>
    /// <param name="crtc">The controller, at the first character of a line.</param>
    internal static void RunLine(VgaCrtc crtc)
    {
        for (int cell = crtc.Registers[0] + 5; cell > 0; cell--) { crtc.Tick(); }
    }

    private static void RunFrame(VgaCrtc crtc)
    {
        while (crtc.Line == 0) { crtc.Tick(); }
        while (crtc.Line != 0) { crtc.Tick(); }
    }

    private static void SetStart(VgaCrtc crtc, int address)
    {
        Write(crtc, 0x0C, (byte)(address >> 8));
        Write(crtc, 0x0D, (byte)address);
    }

    private static byte Read(VgaCrtc crtc, int index)
    {
        crtc.Write(0, (byte)index);
        return crtc.Read(1);
    }

    private static void Write(VgaCrtc crtc, int index, byte value)
    {
        crtc.Write(0, (byte)index);
        crtc.Write(1, value);
    }
}
