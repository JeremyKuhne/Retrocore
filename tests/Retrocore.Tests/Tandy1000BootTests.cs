// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Hosting;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The Tandy 1000 and 1000 SX on their own BIOS and Tandy's MS-DOS 3.20.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_TANDY1000_ROMS</c> names a folder with MAME's sets unzipped, each in its own folder (the plans
///   repository's <c>RetroCore/assets/tandy1000-roms/extract</c>), and <c>RETROCORE_TANDY1000_MEDIA</c> one with the
///   disk images (<c>RetroCore/assets/tandy1000-media</c>). Without the ROMs the machines run the SDK's build of them.
///  </para>
/// </remarks>
[TestClass]
public class Tandy1000BootTests
{
    // The BIOS tests all the RAM, so less of it starts sooner; MS-DOS and GW-BASIC fit in this.
    private const int Memory256K = 0x40000;

    private const ulong DotsPerSecond = 14_318_182;

    private static byte[] LoadOrSkip(string variable, params ReadOnlySpan<string> parts)
    {
        string? folder = Environment.GetEnvironmentVariable(variable);
        string? path = folder is null ? null : Path.Join([folder, .. parts]);
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive($"Set {variable} to a folder with {parts[^1]}.");
        }

        return File.ReadAllBytes(path);
    }

    private static Tandy1000Machine Create(
        Tandy1000Model model,
        string? disk,
        Tandy1000Serial serial = Tandy1000Serial.None,
        bool hasHardDiskCard = false)
    {
        Tandy1000Machine machine = new(Roms(model, hasHardDiskCard), model, Memory256K, serial);
        if (disk is not null)
        {
            machine.Bus.Floppy.Insert(0, StDiskFormat.Read(LoadOrSkip("RETROCORE_TANDY1000_MEDIA", disk)));
        }

        return machine;
    }

    // The dumps, else the SDK's build of the same ROMs.
    private static Tandy1000Roms Roms(Tandy1000Model model, bool hasHardDiskCard)
    {
        const string Folder = "RETROCORE_TANDY1000_ROMS";
        if (string.IsNullOrEmpty(Environment.GetEnvironmentVariable(Folder)))
        {
            return Tandy1000SdkModules.Build(directory: null, model, hasHardDiskCard);
        }

        return new(
            model == Tandy1000Model.Tandy1000
                ? LoadOrSkip(Folder, "t1000", "v010100.f0")
                : LoadOrSkip(Folder, "t1000sx", "8040328.u41"),
            LoadOrSkip(Folder, "t1000", "video-array.chr"),
            hasHardDiskCard ? LoadOrSkip(Folder, "wd1002s-wx2", "wdbios.rom") : []);
    }

    private static string Screen(Tandy1000Machine machine)
    {
        const int Columns = 80;
        char[] text = new char[(Columns + 1) * 25];
        for (int position = 0, cell = 0; position < text.Length; position++)
        {
            if (position % (Columns + 1) == 0)
            {
                text[position] = '\n';
                continue;
            }

            byte code = machine.Bus.Peek((uint)(0xB8000 + (cell++ * 2)));
            text[position] = code is >= 0x20 and < 0x7F ? (char)code : ' ';
        }

        return new(text);
    }

    private static void WaitFor(Tandy1000Machine machine, string text, int seconds)
    {
        ulong end = machine.Bus.Dots + ((ulong)seconds * DotsPerSecond);
        while (!Screen(machine).Contains(text, StringComparison.Ordinal))
        {
            if (machine.Bus.Dots >= end) { Assert.Fail($"No \"{text}\" in {seconds} s:{Screen(machine)}"); }
            machine.RunTo(machine.Bus.Dots + (DotsPerSecond / 10));
        }
    }

    private static void Type(Tandy1000Machine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
    }

    private static void StartDos(Tandy1000Machine machine)
    {
        WaitFor(machine, "Enter new date", seconds: 30);
        Type(machine, "\r");
        WaitFor(machine, "Enter new time", seconds: 5);
        Type(machine, "\r");
        WaitFor(machine, "\nA>", seconds: 10);
    }

    /// <summary>
    ///  Without a disk, the BIOS signs on.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="version">The BIOS's version.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000, "BIOS ROM version 01.01.00")]
    [DataRow(Tandy1000Model.Tandy1000Sx, "BIOS ROM version 01.02.00")]
    public void TheBiosSignsOn(Tandy1000Model model, string version)
    {
        Tandy1000Machine machine = Create(model, disk: null);
        WaitFor(machine, version, seconds: 20);
        machine.Bus.MemoryControl.Should().Be(0x02);
        machine.Bus.DotsPerClock.Should().Be(model == Tandy1000Model.Tandy1000 ? 3 : 2);
    }

    /// <summary>
    ///  MS-DOS starts, GW-BASIC loads from its disk, and a program draws in the 16-color 320-dot mode.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000)]
    [DataRow(Tandy1000Model.Tandy1000Sx)]
    public void MsDosRunsBasic(Tandy1000Model model)
    {
        Tandy1000Machine machine = Create(model, "msdos320-disk1.img");
        StartDos(machine);
        (machine.Bus.Video.Mode & 0x04).Should().Be(0, "the composite output is in color");
        Type(machine, "basic\r");
        WaitFor(machine, "\nOk", seconds: 15);

        Type(machine, "clear ,,,32768\r");
        WaitFor(machine, "clear ,,,32768", seconds: 5);
        Type(machine, "screen 5:line(0,0)-(319,199),4,bf\r");
        machine.RunTo(machine.Bus.Dots + (5 * DotsPerSecond));
        machine.Bus.Video.Mode.Should().Be(0x0B);
        machine.Bus.Video.ModeControl.Should().Be(0x14);
        machine.Bus.Peek(0xB8000 + (12 * 160) + 80).Should().Be(0x44);

        // The same color on the screen, dark red.
        int pixel = ((240 * machine.Bus.Video.Width) + 352) * 4;
        machine.Bus.Video.RenderBitmap().AsSpan(pixel, 3).ToArray().Should().Equal((byte)0xAA, (byte)0x00, (byte)0x00);
    }

    /// <summary>
    ///  Tandy's MS-DOS sets up a new disk on the hard disk card with its FDISK and FORMAT, and starts from it with no
    ///  floppy disk.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000)]
    [DataRow(Tandy1000Model.Tandy1000Sx)]
    public void MsDosStartsFromAHardDisk(Tandy1000Model model)
    {
        Tandy1000Machine machine = Create(model, "msdos320-disk1.img", hasHardDiskCard: true);
        machine.Bus.Floppy.Insert(1, StDiskFormat.Read(LoadOrSkip("RETROCORE_TANDY1000_MEDIA", "msdos320-disk2.img")));
        XtFixedDisk drive = machine.Bus.FixedDisks?.Drives[0] ?? throw new AssertFailedException("There is no card.");
        drive.Mount(drive.CreateBlank("20MB", size: null), "disk.img", "img");
        StartDos(machine);

        // A partition of 40 cylinders, as FORMAT reads all of it, and the active one.
        Type(machine, "b:fdisk\r");
        Answer("Enter Selection", "1\r");
        Answer("use the entire hard", "n\r");
        Answer("Enter partition size", "40\r");
        Answer("Enter starting cylinder", "0\r");
        Answer("Enter Selection", "2\r");
        Answer("want to make active", "1\r");
        WaitFor(machine, "Enter Selection", seconds: 20);

        Restart();
        StartDos(machine);
        Type(machine, "format c:/s\r");
        Answer("Proceed with Format (Y/N)?", "y\r");
        WaitFor(machine, "System transferred", seconds: 60);
        WaitFor(machine, "(Y/N)?", seconds: 10);

        machine.Drives[0].Eject();
        machine.Drives[1].Eject();
        Restart();
        WaitFor(machine, "Enter new date", seconds: 40);
        Type(machine, "\r");
        WaitFor(machine, "Enter new time", seconds: 5);
        Type(machine, "\r");
        WaitFor(machine, "\nC>", seconds: 10);
        Type(machine, "dir\r");
        WaitFor(machine, "COMMAND  COM", seconds: 5);

        // The old screen goes away first, as its text would do for the new start's.
        void Restart()
        {
            for (uint cell = 0; cell < 80 * 25; cell++) { machine.Bus.Poke(0xB8000 + (cell * 2), (byte)' '); }
            machine.Reset();
        }

        void Answer(string question, string answer)
        {
            WaitFor(machine, question, seconds: 30);
            Type(machine, answer);
        }
    }

    /// <summary>
    ///  The BIOS finds the RS-232 board, and GW-BASIC sends and receives over it.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000)]
    [DataRow(Tandy1000Model.Tandy1000Sx)]
    public void BasicUsesTheSerialPort(Tandy1000Model model)
    {
        Tandy1000Machine machine = Create(model, "msdos320-disk1.img", Tandy1000Serial.Line);
        PcSerialAdapter serial = machine.Bus.Serial ?? throw new AssertFailedException("There is no board.");
        StartDos(machine);
        (machine.Bus.Peek(0x400) | (machine.Bus.Peek(0x401) << 8)).Should().Be(0x3F8);
        ((machine.Bus.Peek(0x411) >> 1) & 7).Should().Be(1, "the equipment word counts one port");

        // The 1000's BIOS sets the port up with INT 14h and then has it send what is in AL, the modem's state.
        byte[] atStart = model == Tandy1000Model.Tandy1000 ? [0xB0] : [];
        serial.Device.Held.ToArray().Should().Equal(atStart);
        Type(machine, "basic\r");
        WaitFor(machine, "\nOk", seconds: 15);
        Line("10 open \"com1:9600,n,8,1\" as #1");
        Line("20 print #1,\"HELLO, WORLD\"");
        Line("30 input #1,a$,b$");
        Line("40 print \"GOT \";b$;a$");
        Line("run");
        System.Text.Encoding.ASCII.GetString(serial.Device.Held[atStart.Length..])
            .Should().Be("HELLO, WORLD\r", Screen(machine));

        serial.Uart.Divisor.Should().Be(12);
        serial.Sender.Send("AS IT SAYS,THE FAR END ANSWERS: \r"u8);
        WaitFor(machine, "GOT THE FAR END ANSWERS:AS IT SAYS", seconds: 5);

        void Line(string text)
        {
            Type(machine, text + "\r");
            machine.RunTo(machine.Bus.Dots + (4 * DotsPerSecond));
        }
    }

    /// <summary>
    ///  Microsoft's mouse driver finds the mouse on the RS-232 board, and tells a program of its steps and buttons.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000)]
    [DataRow(Tandy1000Model.Tandy1000Sx)]
    public void MicrosoftsDriverFindsTheMouse(Tandy1000Model model)
    {
        Tandy1000Machine machine = Create(model, "msdos320-disk1.img", Tandy1000Serial.Mouse);
        PcSerialMouse mouse = machine.Bus.Serial?.Mouse ?? throw new AssertFailedException("There is no mouse.");
        machine.Bus.Floppy.Insert(1, StDiskFormat.Read(LoadOrSkip("RETROCORE_IBMPC_MEDIA", "mouse400-disk1.img")));
        StartDos(machine);
        Type(machine, "b:mouse\r");
        WaitFor(machine, "--- Installing MOUSE", seconds: 20);
        machine.RunTo(machine.Bus.Dots + (3 * DotsPerSecond));
        mouse.IsPowered.Should().BeTrue(Screen(machine));

        // XOR AX,AX; INT 33h, which resets the driver, and MOV [200h],AX. Then, for good, MOV AX,3; INT 33h for the
        // buttons, column and row, and MOV [202h],BX; MOV [204h],CX; MOV [206h],DX.
        byte[] program =
        [
            0x31, 0xC0, 0xCD, 0x33, 0xA3, 0x00, 0x02,
            0xB8, 0x03, 0x00, 0xCD, 0x33, 0x89, 0x1E, 0x02, 0x02, 0x89, 0x0E, 0x04, 0x02, 0x89, 0x16, 0x06, 0x02, 0xEB, 0xED
        ];

        const uint start = 0x2_0000;
        for (int index = 0; index < program.Length; index++) { machine.Bus.Poke(start + (uint)index, program[index]); }
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with
        {
            CS = 0x2000,
            DS = 0x2000,
            SS = 0x2000,
            SP = 0x1000,
            IP = 0,
            Flags = I8086Flags.InterruptEnable
        };

        machine.RunTo(machine.Bus.Dots + (2 * DotsPerSecond));
        Word(0x200).Should().Be(0xFFFF, "the driver has its mouse");
        (Word(0x202), Word(0x204), Word(0x206)).Should().Be((0, 320, 96), "the pointer starts in the middle");

        // The driver doubles steps that come faster than 64 a second, so they come one by one: one of 640 dots for a
        // step across, and one of 200 lines for two down.
        for (int step = 0; step < 48; step++)
        {
            mouse.Move(1, -1);
            machine.RunTo(machine.Bus.Dots + (DotsPerSecond / 20));
        }

        mouse.SetButtons(left: false, right: true);
        machine.RunTo(machine.Bus.Dots + (DotsPerSecond / 10));
        (Word(0x202), Word(0x204), Word(0x206)).Should().Be((2, 368, 72));

        int Word(uint offset) => machine.Bus.Peek(start + offset) | (machine.Bus.Peek(start + offset + 1) << 8);
    }
}
