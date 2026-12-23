// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Imsai;
using System.Runtime.InteropServices;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The IMSAI's VIO-C video board, checked against the VIO-D's manual, and its firmware, whose control codes and escape
///  sequences the PCS-80/15 user manual lists.
/// </summary>
[TestClass]
public class ImsaiVioTests
{
    private const ushort CommandPort = 0xF7FF;
    private const ushort Initialize = 0xF800;
    private const ushort Write = 0xF803;
    private const ushort Monitor = 0xF806;

    private static readonly byte[] s_firmware = ImsaiSdkModules.AssembleVioFirmware().Sections[0].Bytes.ToArray();
    private static readonly byte[] s_characters = ImsaiSdkModules.AssembleVioCharacters().Sections[0].Bytes.ToArray();

    /// <summary>
    ///  The board is over the RAM at $F000: its screen reads and writes, and its firmware only reads. The front panel's
    ///  DEPOSIT and the FIF, which use the bus's other write line, don't reach it.
    /// </summary>
    [TestMethod]
    public void TheBoardIsOverTheRam()
    {
        ImsaiMachine machine = Machine();
        ImsaiBus bus = machine.Bus;
        (bus.Area(0xEFFF), bus.Area(0xF000), bus.Area(0xF7FF), bus.Area(0xF800), bus.Area(0xFFFF)).Should().Be((
            ImsaiMemoryArea.Ram,
            ImsaiMemoryArea.VioScreen,
            ImsaiMemoryArea.VioScreen,
            ImsaiMemoryArea.VioFirmware,
            ImsaiMemoryArea.VioFirmware));

        bus.Write(0xF123, 0x55);
        bus.Write(0xF800, 0x55);
        (bus.Read(0xF123), bus.Read(0xF800)).Should().Be((0x55, 0xC3));
        bus.Deposit(0xF123, 0xAA);
        bus.Deposit(0xEFFF, 0xAA);
        (bus.Read(0xF123), bus.Read(0xEFFF)).Should().Be((0x55, 0xAA));

        ImsaiConfiguration small = new() { RamKilobytes = 4, Vio = true, VioCharacters = s_characters };
        bus = new ImsaiMachine(small).Bus;
        (bus.Area(0xEFFF), bus.Area(0xF000), bus.Read(0xF800)).Should().Be((ImsaiMemoryArea.None, ImsaiMemoryArea.VioScreen, 0xFF));
    }

    /// <summary>
    ///  The screen is dark until a program writes the command port, and again after a reset, which leaves the memory.
    /// </summary>
    [TestMethod]
    public void AResetBlanksTheScreen()
    {
        ImsaiMachine machine = Machine();
        Fill(machine, ' ');
        machine.Bus.Write(0xF000, 0x00);
        Lit(machine).Should().Be(0);
        machine.Bus.Write(CommandPort, 0x08);
        Lit(machine).Should().Be(70, "character $00 is a full block");
        machine.Reset();
        Lit(machine).Should().Be(0);
        (machine.Bus.Read(CommandPort), machine.Bus.Read(0xF000)).Should().Be((0x08, 0x00));
        machine.Bus.Write(CommandPort, 0x10);
        Lit(machine).Should().Be(560 * 240, "reverse video turns a blank screen light");
    }

    /// <summary>
    ///  The mode bits choose the characters: $80-$FF, reversed by bit 7, for 1, $00-$7F the same for 2, and all of them
    ///  for 3. Bit 4 reverses the whole screen.
    /// </summary>
    /// <param name="command">The command byte.</param>
    /// <param name="code">The code.</param>
    /// <param name="shown">The character the screen shows.</param>
    /// <param name="reversed">Whether it is reversed.</param>
    [TestMethod]
    [DataRow(0x04, 0x05, 0x85, false)]
    [DataRow(0x04, 0x85, 0x85, true)]
    [DataRow(0x08, 0x41, 0x41, false)]
    [DataRow(0x08, 0xC1, 0x41, true)]
    [DataRow(0x0C, 0x41, 0x41, false)]
    [DataRow(0x0C, 0xC1, 0xC1, false)]
    [DataRow(0x18, 0x41, 0x41, true)]
    [DataRow(0x18, 0xC1, 0x41, false)]
    public void TheModeChoosesTheCharacters(int command, int code, int shown, bool reversed)
    {
        ImsaiMachine machine = Machine();
        machine.Bus.Write(0xF000, (byte)code);
        machine.Bus.Write(CommandPort, (byte)command);
        uint[] frame = Frame(machine);
        for (int row = 0; row < 10; row++)
        {
            for (int column = 0; column < 7; column++)
            {
                IsLight(frame[(row * 560) + column]).Should().Be(Dot(shown, row, column) != reversed, $"row {row}, dot {column}");
            }
        }

        Vio(machine).IsLit((byte)code, line: 3, pixel: 3, flashed: false).Should().Be(Dot(shown, 3, 3) != reversed);
    }

    /// <summary>
    ///  Characters come from memory in order in each format, 40 of them on a line twice as wide, and 12 lines of them twice
    ///  as high.
    /// </summary>
    /// <param name="command">The command byte.</param>
    /// <param name="columns">The columns.</param>
    /// <param name="rows">The rows.</param>
    [TestMethod]
    [DataRow(0x08, 80, 24)]
    [DataRow(0x09, 40, 24)]
    [DataRow(0x0A, 80, 12)]
    [DataRow(0x0B, 40, 12)]
    public void EachFormatShowsMemoryInOrder(int command, int columns, int rows)
    {
        ImsaiMachine machine = Machine();
        Fill(machine, ' ');
        int last = (columns * rows) - 1;
        machine.Bus.Write((ushort)(0xF000 + columns + 2), (byte)'A');
        machine.Bus.Write((ushort)(0xF000 + last), (byte)'Z');
        machine.Bus.Write(CommandPort, (byte)command);
        ImsaiVio vio = Vio(machine);
        (vio.Columns, vio.Rows).Should().Be((columns, rows));
        vio.Line(1).Should().Be("  A".PadRight(columns));
        vio.Line(rows - 1).Should().Be("Z".PadLeft(columns));

        uint[] frame = Frame(machine);
        int wide = 80 / columns;
        int high = 24 / rows;
        for (int y = 0; y < 240; y++)
        {
            for (int x = 0; x < 560; x++)
            {
                int position = (y / (10 * high) * columns) + (x / (7 * wide));
                int code = position == columns + 2 ? 'A' : position == last ? 'Z' : ' ';
                bool dot = Dot(code, y / high % 10, x / wide % 7);
                if (IsLight(frame[(y * 560) + x]) != dot) { Assert.Fail($"Dot {x},{y} is wrong."); }
            }
        }
    }

    /// <summary>
    ///  A frame shows what the memory held when the beam finished the last shown line, 240 of a frame's 260.
    /// </summary>
    [TestMethod]
    public void TheScannedFrameIsTheBeams()
    {
        ImsaiMachine machine = Machine();
        Fill(machine, ' ');
        machine.Bus.Write(0xF000, 0x00);
        machine.Bus.Write(CommandPort, 0x08);
        Lit(machine, scanned: true).Should().Be(0);
        machine.Run(ImsaiTiming.CyclesPerFrame * 240 / 260);
        Lit(machine, scanned: true).Should().Be(70);
        machine.Bus.Write(CommandPort, 0x00);
        Lit(machine, scanned: true).Should().Be(70);
        machine.Run(ImsaiTiming.CyclesPerFrame);
        Lit(machine, scanned: true).Should().Be(0);
        Vio(machine).Frames.Should().Be(1);
    }

    /// <summary>
    ///  A screen of text in each of the firmware's modes: the manual's defaults, extended text, graphics, 40 columns, 12
    ///  lines, reverse video and lowercase.
    /// </summary>
    [TestMethod]
    public void TheFirmwareShowsEachMode()
    {
        ImsaiMachine machine = Started();
        ImsaiVio vio = Vio(machine);
        vio.Command.Should().Be(0x08);
        Send(machine, "Hello, World\r\nBye");
        Lines(machine)[..2].Should().Equal("HELLO, WORLD", "BYE");
        Codes(machine, 80, 5).Should().Equal('B', 'Y', 'E', 0xA0, ' ');

        Send(machine, "\eU");
        Send(machine, " bye");
        Lines(machine)[1].Should().Be("BYE bye");

        Send(machine, "\eE");
        Send(machine, "\r");
        vio.Command.Should().Be(0x04);
        Send(machine, "AB");
        Codes(machine, 80, 3).Should().Equal('A', 'B', 0xC5);

        // Control codes are characters in the graphics mode, and the cursor a checkerboard.
        Send(machine, "\eG");
        vio.Command.Should().Be(0x0C);
        Send(machine, "\u0001\u00C5");
        Codes(machine, 80, 5).Should().Equal('A', 'B', 0x01, 0xC5, 0x7F);

        Send(machine, "\eT");
        Send(machine, "\eC");
        (vio.Command, vio.Columns, vio.Rows).Should().Be((0x09, 40, 24));
        Send(machine, "\eL");
        (vio.Command, vio.Columns, vio.Rows).Should().Be((0x0B, 40, 12));
        Send(machine, "\eV");
        vio.Command.Should().Be(0x1B);
    }

    /// <summary>
    ///  The last line scrolls the others up, or with wrap-around the cursor goes back to the top.
    /// </summary>
    [TestMethod]
    public void TheFirmwareScrollsOrWraps()
    {
        ImsaiMachine machine = Started();
        for (int line = 1; line <= 25; line++) { Send(machine, $"{(line == 1 ? "" : "\r\n")}LINE {line}"); }
        string[] lines = Lines(machine);
        (lines[0], lines[23]).Should().Be(("LINE 2", "LINE 25"));

        Send(machine, "\eS");
        Send(machine, "\r\nTOP");
        lines = Lines(machine);
        (lines[0], lines[1], lines[23]).Should().Be(("TOPE 2", "LINE 3", "LINE 25"));
    }

    /// <summary>
    ///  The control codes that edit: insert, delete and enter lines and characters, erase, and place the cursor.
    /// </summary>
    [TestMethod]
    public void TheFirmwareEdits()
    {
        ImsaiMachine machine = Started();
        Send(machine, "ONE\r\nTWO\r\nTHREE");
        Send(machine, "\e=!!");
        Send(machine, "\u0014XY\u0014");
        Lines(machine)[1].Should().Be("TXYWO");
        Send(machine, "\u0008\u0008\u007F");
        Lines(machine)[1].Should().Be("TYWO");
        Send(machine, "\u0005NEW");
        Lines(machine)[..4].Should().Equal("ONE", "NEW", "TYWO", "THREE");
        Send(machine, "\u0004");
        Lines(machine)[..3].Should().Equal("ONE", "TYWO", "THREE");
        Send(machine, "\u000C\u0015");
        Lines(machine)[1].Should().Be("T");
        Send(machine, "\u000B\u000C!");
        Lines(machine)[0].Should().Be("ON!");
        Send(machine, "\u001A.");
        Lines(machine)[..3].Should().Equal(".", "", "");
    }

    /// <summary>
    ///  Protected fields: reversed characters that erasing leaves, and that the cursor and tabs go past. Tab stops are set
    ///  and cleared.
    /// </summary>
    [TestMethod]
    public void TheFirmwareProtectsFieldsAndTabs()
    {
        ImsaiMachine machine = Started();
        Send(machine, "\u0016NAME:\u0016ANN \u0016ZIP:\u0016");
        Codes(machine, 0, 6).Should().Equal('N' | 0x80, 'A' | 0x80, 'M' | 0x80, 'E' | 0x80, ':' | 0x80, 'A');
        Send(machine, "\u0010\u001A");
        Lines(machine)[0].Should().Be("NAME:    ZIP:");
        Send(machine, "\u0009BOB1234");
        Lines(machine)[0].Should().Be("NAME:BOB1ZIP:234");

        Send(machine, "\u0010\u001A");
        Send(machine, "\e= *");
        Send(machine, "\eI");
        Send(machine, "\u001E\u0009!");
        Lines(machine)[0].Should().Be("!".PadLeft(11));
        Send(machine, "\e\u0009");
        Send(machine, "\u001E\u0009?");
        Lines(machine)[0].Should().Be("?".PadRight(10) + "!", "without a stop the cursor goes to the top left");
    }

    /// <summary>
    ///  The monitor signs on, and takes its commands from the terminal's keys: it shows memory, enters and moves it, and
    ///  reads and writes ports.
    /// </summary>
    [TestMethod]
    public void TheMonitorRunsCommands()
    {
        ImsaiMachine machine = Machine();
        machine.Bus.Write(0, 0xC3);
        machine.Bus.Write(1, Monitor & 0xFF);
        machine.Bus.Write(2, Monitor >> 8);
        machine.FrontPanel.Run();
        machine.Run(ImsaiTiming.ClockHertz);
        Lines(machine)[..2].Should().Equal("IMSAI SMP/80.0", "?");

        Type(machine, "F1000,101F,3C\r");
        Type(machine, "E1002\r7E\r");
        Type(machine, "M1000,1007,1008\r");
        Type(machine, "D1000,100F\r");
        string.Join('\n', Lines(machine)).Should()
            .Contain("\n1000 3C 3C 7E 3C 3C 3C 3C 3C 3C 3C 7E 3C 3C 3C 3C 3C\n?");

        Type(machine, "R2000\r");
        Type(machine, "OFF,5A\r");
        machine.Bus.ProgrammedOutput.Should().Be(0x5A);
        machine.FrontPanel.Switches = 0xA500;
        Type(machine, "IFF\r");
        Lines(machine)[^1].Should().BeEmpty();
        string.Join('\n', Lines(machine)).Should().Contain("?IFF\nA5\n?");
        Type(machine, "S1000,100F,7E3C\r");
        string.Join('\n', Lines(machine)).TrimEnd().Should().EndWith("\n1002 7E 3C\n100A 7E 3C\n?");
    }

    /// <summary>
    ///  The monitor's H command stores the sum of a record's bytes, not each byte, and at an address of sums too, as the
    ///  source's comment says.
    /// </summary>
    [TestMethod]
    public void TheMonitorsHexLoaderAddsTheBytes()
    {
        ImsaiMachine machine = Machine();
        machine.Processor.Registers = machine.Processor.Registers with { PC = Monitor };
        machine.FrontPanel.Run();
        machine.Run(ImsaiTiming.ClockHertz);
        Type(machine, "H:01100000AA");
        (machine.Bus.Peek(0x1000), machine.Bus.Peek(0x1111)).Should().Be((0x00, 0xBB));
    }

    /// <summary>
    ///  CP/M 2.2 and IMDOS find the board, and run on its screen with the terminal as the keyboard, each on its channel.
    /// </summary>
    /// <param name="name">The disk's name.</param>
    /// <param name="port">The SIO 2's channel that the terminal is on.</param>
    [TestMethod]
    [Timeout(120000)]
    [DataRow("cpm22.dsk", "b")]
    [DataRow("imdos202.dsk", "a")]
    [DataRow("imdos205r0-1.dsk", "a")]
    public void DiskSystemsRunOnTheScreen(string name, string port)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-imsai-").FullName;
        try
        {
            string disk = Path.Join(folder, name);
            File.WriteAllBytes(disk, ImsaiTestFiles.DiskOrSkip(name));
            using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(new JsonObject
            {
                ["disks"] = new JsonArray(disk),
                ["vio"] = true,
                ["terminalPort"] = port
            });

            target.TypeAtPrompt("DIR STAT.COM", seconds: 60);
            target.Machine.Run(6 * ImsaiTiming.ClockHertz);
            JsonObject state = target.ScreenState();
            string.Join('\n', Lines(target.Machine)).Should().Contain("A>DIR STAT.COM\nA: STAT     COM\nA>");
            (state["rows"] as JsonArray)?.Count.Should().Be(24);
            (state.Int("columns"), target.VideoSize).Should().Be((80, (560, 240)));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch fits the board with the SDK's builds or the files it names, and the debugger shows the firmware's source.
    /// </summary>
    [TestMethod]
    public void ALaunchFitsTheBoard()
    {
        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(new JsonObject { ["vio"] = true });
        target.Machine.Configuration.TerminalOnChannelB.Should().BeFalse("the monitor and IMDOS read channel A");
        Action both = () => ImsaiDebugTarget.Launch(new JsonObject { ["mio"] = "terminal", ["terminalPort"] = "b" });
        both.Should().Throw<ArgumentException>();
        target.Machine.Configuration.VioFirmware.ToArray().Should().Equal(s_firmware);
        target.CharacterSet.Should().BeSameAs(target.Machine.Bus.Vio);
        target.Hardware().Single(row => row.Id == "video").Value.Should().Be("80x24 at $F000, firmware at $F800");
        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Modules.Should().ContainSingle();

        string folder = Directory.CreateTempSubdirectory("retrocore-imsai-").FullName;
        try
        {
            string file = Path.Join(folder, "short.bin");
            File.WriteAllBytes(file, new byte[0x400]);
            Refuses("vioFirmware").Should().Be("The VIO-C's firmware is 2048 bytes, not 1024.");
            Refuses("vioCharacters").Should().Be("The VIO-C's character generator is 3072 bytes, not 1024.");

            string Refuses(string option)
            {
                Action launch = () => ImsaiDebugTarget.Launch(new JsonObject { ["vio"] = true, [option] = file });
                return launch.Should().Throw<ArgumentException>().Which.Message;
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static ImsaiMachine Machine() =>
        new(new ImsaiConfiguration { Vio = true, VioFirmware = s_firmware, VioCharacters = s_characters });

    private static ImsaiVio Vio(ImsaiMachine machine) =>
        machine.Bus.Vio ?? throw new InvalidOperationException("The VIO-C is missing.");

    private static void Fill(ImsaiMachine machine, char character)
    {
        for (int address = 0xF000; address < 0xF780; address++) { machine.Bus.Write((ushort)address, (byte)character); }
    }

    // A machine whose firmware has set the terminal up.
    private static ImsaiMachine Started()
    {
        ImsaiMachine machine = Machine();
        machine.FrontPanel.Run();
        Call(machine, Initialize, 0);
        return machine;
    }

    // Writes characters through the firmware.
    private static void Send(ImsaiMachine machine, string text)
    {
        foreach (char character in text) { Call(machine, Write, (byte)character); }
    }

    // Calls a routine of the firmware, which must keep the registers.
    private static void Call(ImsaiMachine machine, ushort address, byte a)
    {
        const ushort Program = 0x0100;
        byte[] code = [0xCD, (byte)address, (byte)(address >> 8), 0x00];
        for (int index = 0; index < code.Length; index++) { machine.Bus.Write((ushort)(Program + index), code[index]); }
        var before = machine.Processor.Registers with
        {
            PC = Program,
            SP = 0x0800,
            A = a,
            BC = 0x1234,
            DE = 0x5678,
            HL = 0x9ABC
        };

        machine.Processor.Registers = before;
        for (int step = 0; step < 2_000_000 && machine.Processor.Registers.PC != Program + 3; step++)
        {
            machine.StepInstruction();
        }

        machine.Processor.Registers.Should().Be(before with { PC = Program + 3 });
    }

    private static void Type(ImsaiMachine machine, string keys)
    {
        foreach (char key in keys)
        {
            machine.Terminal.Type((byte)key);
            machine.Run(ImsaiTiming.ClockHertz / 10);
        }
    }

    private static string[] Lines(ImsaiMachine machine)
    {
        ImsaiVio vio = Vio(machine);
        return [.. Enumerable.Range(0, vio.Rows).Select(row => vio.Line(row).TrimEnd())];
    }

    private static int[] Codes(ImsaiMachine machine, int offset, int count) =>
        [.. Enumerable.Range(0, count).Select(index => (int)machine.Bus.Peek((ushort)(0xF000 + offset + index)))];

    private static uint[] Frame(ImsaiMachine machine, bool scanned = false)
    {
        IVideoSource video = ((IMachine)machine).Video ?? throw new InvalidOperationException("There is no screen.");
        (video.Width, video.Height).Should().Be((560, 240));
        byte[] pixels = new byte[560 * 240 * 4];
        video.Render(pixels, scanned);
        return MemoryMarshal.Cast<byte, uint>(pixels).ToArray();
    }

    private static int Lit(ImsaiMachine machine, bool scanned = false) => Frame(machine, scanned).Count(IsLight);

    private static bool IsLight(uint pixel) => (pixel & 0xFF) > 0x80;

    // Whether a dot of a character is lit, by the manual's tables III-2 and III-3 of the chips' addresses.
    private static bool Dot(int code, int row, int column)
    {
        int address = code < 0x80
            ? (row < 8 ? row * 0x80 : 0x800 + ((row - 8) * 0x80)) + code
            : (row < 8 ? 0x400 + (row * 0x80) : 0xA00 + ((row - 8) * 0x80)) + code - 0x80;

        return (s_characters[address] & (1 << column)) == 0;
    }
}
