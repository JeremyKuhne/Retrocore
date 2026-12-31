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
    ///  The picture is black from the fifth dot of a character as the horizontal sync starts, and until then as it ends.
    /// </summary>
    [TestMethod]
    public void SyncIsBlackFromTheFifthDot()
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
        (start % 16).Should().Be(4);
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
