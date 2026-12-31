// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Cpc;

namespace Retrocore.Tests;

/// <summary>
///  Where in a line the CPC's gate array takes what a program writes, and where its monitor then shows it. The rules are
///  those that the remarks of <see cref="CpcBeam"/>, <see cref="CpcVideo"/> and <see cref="CpcMonitor"/> give.
/// </summary>
[TestClass]
public class CpcBeamTests
{
    private const ushort GateArray = 0x7F00;
    private const int Border = CpcVideo.BorderPen;
    private const uint Black = 0xFF000000;

    /// <summary>
    ///  A colour changes from the middle of the character that is going out, in every mode.
    /// </summary>
    /// <param name="mode">The mode.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(2)]
    public void ColourChangesInTheMiddleOfACharacter(int mode)
    {
        CpcBus bus = Bus(mode);
        ToLine(bus, 150);
        Characters(bus, 30);
        SetColour(bus, Border, 0x0B);
        uint[] line = Line(bus, 150);
        int[] changes = Changes(line);
        changes.Should().ContainSingle();
        (changes[0] % 16).Should().Be(8);
    }

    /// <summary>
    ///  The picture is black from the fourth dot of a character as the horizontal sync starts, and until then as it ends.
    /// </summary>
    [TestMethod]
    public void SyncIsBlackFromTheFourthDot()
    {
        CpcBus bus = Bus(mode: 1);
        ToLine(bus, 150);

        // A second sync, in the middle of the line.
        SetCrtc(bus, 2, 20);
        Characters(bus, 40);
        SetCrtc(bus, 2, 46);
        uint[] line = Line(bus, 150);
        int start = Array.IndexOf(line, Black);
        int end = Array.LastIndexOf(line, Black) + 1;
        (start % 16).Should().Be(3);
        (end - start).Should().Be(14 * 16);
    }

    /// <summary>
    ///  A mode is taken two microseconds into the horizontal sync, or as it is written in the four after.
    /// </summary>
    [TestMethod]
    public void ModeIsTakenInTheSync()
    {
        CpcBus bus = Bus(mode: 1);
        ToLine(bus, 150);
        SetMode(bus, 2);
        while (!bus.Video.Crtc.HorizontalSync) { Characters(bus, 1); }
        Characters(bus, 1);
        bus.Video.Mode.Should().Be(1);
        Characters(bus, 1);
        bus.Video.Mode.Should().Be(2);
        Characters(bus, 3);
        SetMode(bus, 0);
        bus.Video.Mode.Should().Be(0);
        Characters(bus, 1);
        SetMode(bus, 1);
        bus.Video.Mode.Should().Be(0, "the pulse to the monitor is over");
        Characters(bus, 64);
        bus.Video.Mode.Should().Be(1);
    }

    /// <summary>
    ///  Writing R0 as the character it is in, or 0 to R6 in the frame's first line, makes the second half of that character
    ///  border.
    /// </summary>
    /// <param name="register">The register.</param>
    /// <param name="value">What it is before.</param>
    /// <param name="line">The line, from the vertical sync.</param>
    /// <param name="column">The character.</param>
    /// <param name="written">What is written.</param>
    [TestMethod]
    [DataRow(0, 70, 150, 63, 63)]
    [DataRow(6, 25, 72, 20, 0)]
    public void HalfBorderStartsAtOnce(int register, int value, int line, int column, int written)
    {
        CpcBus bus = Bus(mode: 1);
        SetColour(bus, 0, 0x0B);
        SetCrtc(bus, 1, 100);
        SetCrtc(bus, 8, 0x10);
        ToLine(bus, line);
        SetCrtc(bus, 8, 0);
        SetCrtc(bus, register, (byte)value);
        Characters(bus, column);
        SetCrtc(bus, register, (byte)written);
        uint[] shown = Line(bus, column < 46 ? line : line + 1);

        // The frame starts with the character 60, whose dots go out 15 after the sync starts.
        int start = (column + 4) % 64 * 16;
        shown[start + 7].Should().Be(Shade(0x0B));
        shown[(start + 8)..(start + 16)].Should().AllBeEquivalentTo(Shade(0x0A));
        shown[start + 16].Should().Be(Shade(0x0B));
    }

    /// <summary>
    ///  A sync that a write of R3 ends in its third microsecond shows the end of the byte in which the mode changes
    ///  (Compendium, 9.3.4.4).
    /// </summary>
    /// <param name="from">The mode before.</param>
    /// <param name="to">The mode after.</param>
    /// <param name="clocks">The T-states into the microsecond.</param>
    /// <param name="pens">The pens of the dots after the black.</param>
    [TestMethod]
    [DataRow(2, 0, 2, "5 66")]
    [DataRow(0, 1, 2, "1 22")]
    [DataRow(1, 3, 2, "1 22")]
    [DataRow(2, 0, 0, "1 5555 66")]
    [DataRow(0, 2, 0, "6 010 00")]
    public void SyncEndsAsTheModeChanges(int from, int to, int clocks, string pens)
    {
        CpcBus bus = Bus(mode: from);
        int[] colours = Fill(bus);
        ToLine(bus, 150);
        SetCrtc(bus, 2, 20);
        SetMode(bus, to);
        while (!bus.Video.Crtc.HorizontalSync) { Characters(bus, 1); }
        Characters(bus, 2);
        for (int clock = 0; clock < clocks; clock++) { bus.Tick(); }
        SetCrtc(bus, 3, 0x82);
        for (int clock = clocks; clock < 4; clock++) { bus.Tick(); }
        SetCrtc(bus, 2, 46);
        SetCrtc(bus, 3, 0x8E);
        uint[] line = Line(bus, 150);
        int end = Array.LastIndexOf(line, Black) + 1;
        (end % 16).Should().Be(clocks == 0 ? 3 : 7);
        ShouldShow(line.AsSpan(end), pens, colours);
    }

    /// <summary>
    ///  Mode 2's first dot of a character goes out with the one before, and is of the character as it is then: a border
    ///  that R1 has just started, and a byte that has just been written, in the line, in its last character and in the first one after the frame.
    /// </summary>
    [TestMethod]
    public void FirstDotOfMode2()
    {
        CpcBus bus = Bus(mode: 2);
        int[] colours = Fill(bus);
        bus.Ram.Fill(0xFF);
        ToLine(bus, 150);
        Characters(bus, 20);
        SetCrtc(bus, 1, 20);
        uint[] line = Line(bus, 150);
        int start = Array.IndexOf(line, Shade(0x0A), 100);
        (start % 16).Should().Be(15);
        ShouldShow(line.AsSpan(start - 2), "11", colours);

        SetCrtc(bus, 1, 64);
        foreach (int column in (ReadOnlySpan<int>)[20, 44, 63])
        {
            ToLine(bus, 150);
            Characters(bus, column);
            int address = CpcVideo.ScreenAddress(bus.Video.Crtc.Address, bus.Video.Crtc.RowAddress);
            bus.Write((ushort)address, 0);

            // The sync at 46 starts the next line of the frame.
            line = Line(bus, column < 46 ? 150 : 151);
            start = Array.IndexOf(line, Shade(colours[0]));
            (start % 16).Should().Be(15);

            // Only the first dot of character 44 is in the frame.
            Array.LastIndexOf(line, Shade(colours[0])).Should().Be(Math.Min(start + 7, line.Length - 1));
            bus.Ram[address] = 0xFF;
        }
    }

    /// <summary>
    ///  A mode is taken in the middle of a byte, whose bits have moved on by then: a dot in the old mode, then the rest of
    ///  the byte in pens that can be neither mode's, and the next byte (Compendium, 9.3.4.3, for a gate array 40010).
    /// </summary>
    /// <param name="from">The mode before.</param>
    /// <param name="to">The mode after.</param>
    /// <param name="pens">The pens of the dots after the black, up to the second of the next byte.</param>
    [TestMethod]
    [DataRow(0, 1, "6 2211 22")]
    [DataRow(0, 2, "6 010 00")]
    [DataRow(0, 3, "6 2222 22")]
    [DataRow(1, 0, "2 5555 66")]
    [DataRow(1, 2, "2 101 00")]
    [DataRow(1, 3, "2 1111 22")]
    [DataRow(2, 0, "1 5555 66")]
    [DataRow(2, 1, "1 1100 22")]
    [DataRow(2, 3, "1 1111 22")]
    [DataRow(3, 0, "2 AAAA 66")]
    [DataRow(3, 1, "2 2211 22")]
    [DataRow(3, 2, "2 010 00")]
    public void ByteInWhichTheModeChanges(int from, int to, string pens)
    {
        CpcBus bus = Bus(mode: from);
        int[] colours = Fill(bus);
        ToLine(bus, 150);

        // A second sync, of two microseconds in the middle of the line, at whose end the mode is taken.
        SetCrtc(bus, 3, 0x82);
        SetCrtc(bus, 2, 20);
        SetMode(bus, to);
        Characters(bus, 40);
        SetCrtc(bus, 3, 0x8E);
        SetCrtc(bus, 2, 46);
        uint[] line = Line(bus, 150);
        int end = Array.LastIndexOf(line, Black) + 1;
        (end % 16).Should().Be(3);
        ShouldShow(line.AsSpan(end), pens, colours);
    }

    /// <summary>
    ///  A line that ends before R1 has a border in the second half of its last character. The skew puts it off to the next
    ///  character. Taking the skew off in the last one brings it back, and putting it on there is in time to put it off. In
    ///  the next character it is too late, and that is border as well. The Compendium's 19.2.5 has it too late in the last
    ///  one already, but the photographs of SHAKER's screens A2 C and D, which write it in every character, don't.
    /// </summary>
    /// <param name="displayed">R1.</param>
    /// <param name="skew">R8 before.</param>
    /// <param name="column">The character in which R8 is written.</param>
    /// <param name="value">R8 then.</param>
    /// <param name="start">Where in a character the border starts.</param>
    /// <param name="length">Its dots.</param>
    [TestMethod]
    [DataRow(64, 0x10, 63, 0x10, 0, 16)]
    [DataRow(64, 0x10, 63, 0x00, 8, 8)]
    [DataRow(64, 0x00, 63, 0x00, 8, 8)]
    [DataRow(64, 0x00, 63, 0x10, 0, 16)]
    [DataRow(64, 0x00, 0, 0x10, 8, 24)]
    [DataRow(63, 0x00, 63, 0x00, 0, 16)]
    [DataRow(63, 0x00, 63, 0x10, 0, 16)]
    [DataRow(63, 0x00, 0, 0x10, 0, 32)]
    public void SkewIsWrittenAtALinesEnd(int displayed, int skew, int column, int value, int start, int length)
    {
        CpcBus bus = Bus(mode: 1);
        SetColour(bus, 0, 0x0B);
        SetCrtc(bus, 1, (byte)displayed);
        SetCrtc(bus, 8, (byte)skew);
        ToLine(bus, 150);
        Characters(bus, column == 0 ? 64 : column);
        SetCrtc(bus, 8, (byte)value);
        int[] changes = Changes(Line(bus, 151));
        changes.Length.Should().Be(2);
        (changes[0] % 16).Should().Be(start);
        (changes[1] - changes[0]).Should().Be(length);
    }

    /// <summary>
    ///  The gate array has the byte of an <c>OUT (C),r</c> a T-state into its third microsecond, and that of an <c>OUTI</c>
    ///  as its last starts.
    /// </summary>
    /// <param name="second">The instruction's second byte, after $ED.</param>
    /// <param name="clocks">The T-states from the start of its first microsecond.</param>
    [TestMethod]
    [DataRow(0x59, 10)]
    [DataRow(0xA3, 17)]
    public void OutputIsTakenEarly(int second, int clocks)
    {
        // The border's pen, then $4B from E or from the RAM at HL.
        byte[] system = new byte[0x8000];
        ReadOnlySpan<byte> program = [0x01, 0x10, 0x7F, 0xED, 0x49, 0x1E, 0x4B, 0x21, 0x00, 0x80, 0xED, (byte)second];
        program.CopyTo(system);
        CpcMachine machine = new(CpcModel.Cpc464, new(system));
        machine.Bus.Ram[0x8000] = 0x4B;
        while (machine.Processor.Registers.PC != 0x000A || !machine.Processor.IsInstructionBoundary)
        {
            machine.StepCycle();
        }

        // The instruction's first microsecond is the first whole one: the last T-state before it runs into its fetch.
        ulong start = (machine.Clock + 3) & ~3UL;
        while (machine.Bus.Video.Colour(Border) != 0x0B && machine.Clock < start + 100) { machine.StepCycle(); }
        (machine.Clock - start).Should().Be((ulong)clocks);
    }

    /// <summary>
    ///  A reset in the middle of an output leaves nothing of it, and a byte that something else puts out meanwhile is taken
    ///  too.
    /// </summary>
    [TestMethod]
    public void OutputThatIsCutShort()
    {
        byte[] system = new byte[0x8000];
        ReadOnlySpan<byte> program = [0x01, 0x10, 0x7F, 0xED, 0x49];
        program.CopyTo(system);
        CpcMachine machine = new(CpcModel.Cpc464, new(system));
        while (!machine.Processor.HasBegunOutput) { machine.StepCycle(); }
        machine.Bus.Out(GateArray, 0x8E);
        machine.Bus.Video.IsLowerRomOn.Should().BeFalse();
        machine.Reset();
        machine.Bus.Out(0x7F10, 0x10);
        machine.Bus.Out(GateArray, 0x4B);
        machine.Bus.Video.Colour(Border).Should().Be(0x0B);
    }

    /// <summary>
    ///  In step, the monitor stays where it is; a sync that is moved slides the picture to its new place over some lines,
    ///  and without one the lines go on as they were.
    /// </summary>
    [TestMethod]
    public void MonitorFollowsTheSync()
    {
        CpcMonitor monitor = new();

        // The pulse ends as the seventh character starts.
        Lines(ref monitor, 100, pulseEnd: 6);
        monitor.Dot.Should().Be(0);

        Lines(ref monitor, 1, pulseEnd: 8);
        monitor.Dot.Should().Be(0, "the pull of a line is of the next ones' length");
        Lines(ref monitor, 5, pulseEnd: 8);
        int soon = Offset(monitor.Dot);
        soon.Should().BeInRange(-31, -1);
        Lines(ref monitor, 200, pulseEnd: 8);
        Offset(monitor.Dot).Should().Be(-32, "the line starts two microseconds later");

        Lines(ref monitor, 100, pulseEnd: null);
        Offset(monitor.Dot).Should().Be(-32);

        // How far before the start of a line the beam is, as the 6845's starts.
        static int Offset(int dot) => dot > 512 ? dot - 1024 : dot;
    }

    /// <summary>
    ///  Wherever in the line its only sync comes at first, the monitor gets into step with it.
    /// </summary>
    [TestMethod]
    public void MonitorFindsASyncAnywhere()
    {
        for (int end = 1; end <= 64; end++)
        {
            CpcMonitor monitor = new();
            Lines(ref monitor, 2000, pulseEnd: end);
            ((monitor.Dot + ((end - 6) * 16)) & 1023).Should().Be(0, $"its pulses end at {end}");
        }
    }

    /// <summary>
    ///  A horizontal sync that ends as the vertical one starts isn't counted in it, and one that goes on into its first
    ///  line is, which puts the picture a line lower (Compendium, 16).
    /// </summary>
    /// <param name="position">R2, for a sync of 14 characters in lines of 64.</param>
    /// <param name="first">The frame's line that the picture starts on.</param>
    [TestMethod]
    [DataRow(46, 36)]
    [DataRow(50, 36)]
    [DataRow(51, 37)]
    public void SyncThatOverflowsLowersThePicture(int position, int first)
    {
        CpcBus bus = Bus(mode: 1);
        SetCrtc(bus, 1, 20);
        SetCrtc(bus, 2, (byte)position);
        SetColour(bus, 0, 0x0B);
        Characters(bus, 64 * 312 * 20);
        byte[] pixels = new byte[bus.Video.Width * bus.Video.Height * 4];
        bus.Video.Render(pixels, scanned: true);
        ReadOnlySpan<uint> frame = MemoryMarshal.Cast<byte, uint>(pixels);
        uint border = frame[0];
        int line = 0;
        while (!frame.Slice(line * 2 * bus.Video.Width, bus.Video.Width).ContainsAnyExcept(border)) { line++; }
        line.Should().Be(first);
    }

    /// <summary>
    ///  Without a vertical sync the monitor starts a frame by itself, and one that comes too soon doesn't start another.
    /// </summary>
    [TestMethod]
    public void MonitorStartsFrames()
    {
        CpcMonitor monitor = new();
        int frames = 0;
        for (int character = 0; character < 64 * 800; character++)
        {
            if (monitor.Move(1)) { frames++; }
        }

        frames.Should().Be(2);
        monitor.StartVerticalPulse().Should().BeFalse();
        Lines(ref monitor, 312, pulseEnd: 6);
        monitor.StartVerticalPulse().Should().BeTrue();
        monitor.Line.Should().Be(2);
    }

    // Runs lines of 64 characters, with a pulse of four that ends at one of them.
    private static void Lines(ref CpcMonitor monitor, int lines, int? pulseEnd)
    {
        for (int line = 0; line < lines; line++)
        {
            for (int character = 1; character <= 64; character++)
            {
                monitor.Move(1);
                if (character == pulseEnd) { monitor.EndHorizontalPulse(0, 4 * CpcMonitor.CharacterDots); }
            }
        }
    }

    // A CPC that shows only a border, whose syncs are the firmware's.
    private static CpcBus Bus(int mode)
    {
        CpcBus bus = new CpcMachine(CpcModel.Cpc464, new(new byte[0x8000])).Bus;
        ReadOnlySpan<byte> values = [63, 0, 46, 0x8E, 38, 0, 25, 30, 0, 7, 0, 0, 0x30, 0];
        for (int register = 0; register < values.Length; register++) { SetCrtc(bus, register, values[register]); }
        SetMode(bus, mode);
        SetColour(bus, Border, 0x0A);
        Characters(bus, 64 * 312 * 3);
        return bus;
    }

    // Runs to the start of a line, counted from the one in which the vertical sync starts.
    private static void ToLine(CpcBus bus, int line)
    {
        while (bus.Video.Crtc.VerticalSync) { Characters(bus, 1); }
        while (!bus.Video.Crtc.VerticalSync) { Characters(bus, 1); }
        Characters(bus, line * 64);
    }

    private static void Characters(CpcBus bus, int count)
    {
        for (int clock = 0; clock < count * 4; clock++) { bus.Tick(); }
    }

    // The frame's row that has the start of a line, once it has all been drawn.
    private static uint[] Line(CpcBus bus, int line)
    {
        Characters(bus, 64);
        byte[] pixels = new byte[bus.Video.Width * bus.Video.Height * 4];
        bus.Video.Render(pixels, scanned: true);
        ReadOnlySpan<uint> frame = MemoryMarshal.Cast<byte, uint>(pixels);
        return frame.Slice((line - 36) * 2 * bus.Video.Width, bus.Video.Width).ToArray();
    }

    // Shows a picture of one byte all over, and gives the pens sixteen of the gate array's colours that all differ, without
    // black or the border's.
    private static int[] Fill(CpcBus bus)
    {
        bus.Ram.Fill(0b00101101);
        int[] colours = [0, 2, 3, 4, 5, 6, 7, 21, 11, 12, 13, 14, 15, 18, 19, 22];
        for (int pen = 0; pen < colours.Length; pen++) { SetColour(bus, pen, colours[pen]); }
        SetCrtc(bus, 1, 60);
        SetCrtc(bus, 8, 0);
        return colours;
    }

    private static void ShouldShow(ReadOnlySpan<uint> dots, string pens, int[] colours)
    {
        string expected = pens.Replace(" ", "");
        Dictionary<char, uint> shades = expected.Distinct().ToDictionary(
            pen => pen,
            pen => Shade(colours[Convert.ToInt32(pen.ToString(), 16)]));

        dots[..expected.Length].ToArray().Should().Equal([.. expected.Select(pen => shades[pen])]);
    }

    // How the frame has one of the gate array's colours.
    private static uint Shade(int colour)
    {
        CpcBus bus = Bus(mode: 1);
        SetColour(bus, Border, colour);
        ToLine(bus, 150);
        return Line(bus, 150)[^1];
    }

    private static int[] Changes(uint[] line) =>
        [.. Enumerable.Range(1, line.Length - 1).Where(dot => line[dot] != line[dot - 1])];

    private static void SetCrtc(CpcBus bus, int register, byte value)
    {
        bus.Out(0xBC00, (byte)register);
        bus.Out(0xBD00, value);
    }

    private static void SetMode(CpcBus bus, int mode) => bus.Out(GateArray, (byte)(0x8C | mode));

    private static void SetColour(CpcBus bus, int pen, int colour)
    {
        bus.Out(GateArray, (byte)pen);
        bus.Out(GateArray, (byte)(0x40 | colour));
    }
}
