// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIc: its switches, mouse port, keyboard and serial ports, and Apple's ROMs and disks running on it.
/// </summary>
[TestClass]
public class Apple2cTests
{
    private const int CyclesPerSecond = 1_020_484;
    private const int BlankLine = 192;

    private static Apple2Machine Bare(int banks = 1) =>
        new(Apple2Model.IIc, new Apple2Roms([.. Enumerable.Range(0, banks * 16384).Select(i => (byte)(i / 16384))], new byte[4096]));

    private static Apple2cPorts Ports(Apple2Machine machine) =>
        machine.Bus.Ports ?? throw new AssertFailedException("The machine is not a IIc.");

    private static bool Flag(Apple2Machine machine, ushort address) => (machine.Bus.Read(address) & 128) != 0;

    /// <summary>
    ///  <c>$C078</c>-<c>$C07F</c> turn the IOU's switches off and on, and tell whether they are, and whether double
    ///  hi-res is on, by A0 alone. While they are on <c>$C058</c>-<c>$C05F</c> are the interrupts'.
    /// </summary>
    [TestMethod]
    public void TheIousSwitchesShareTheirAddresses()
    {
        Apple2Machine machine = Bare();
        machine.Bus.Write(0xC07A, value: 0);
        Flag(machine, 0xC07E).Should().BeTrue("the IOU's switches are off");
        Flag(machine, 0xC078).Should().BeTrue();
        Flag(machine, 0xC07F).Should().BeTrue("double hi-res is off");
        machine.Bus.Read(0xC05E);
        Flag(machine, 0xC07F).Should().BeFalse("double hi-res is on");
        Flag(machine, 0xC079).Should().BeFalse();
        machine.Bus.Read(0xC05D);
        Flag(machine, 0xC042).Should().BeFalse("the IOU did not see the access");

        machine.Bus.Write(0xC07D, value: 0);
        Flag(machine, 0xC07E).Should().BeFalse("the IOU's switches are on");
        machine.Bus.Read(0xC05F);
        Flag(machine, 0xC07F).Should().BeFalse("double hi-res stays on");
        Flag(machine, 0xC043).Should().BeTrue("Y0's falling edge");
        machine.Bus.Read(0xC05D);
        Flag(machine, 0xC042).Should().BeTrue("X0's falling edge");
        Flag(machine, 0xC040).Should().BeTrue("the mouse is masked");
        Flag(machine, 0xC041).Should().BeTrue("vertical blanking is masked");
        machine.Bus.Read(0xC059);
        machine.Bus.Read(0xC05B);
        Flag(machine, 0xC040).Should().BeFalse();
        Flag(machine, 0xC041).Should().BeFalse();

        machine.Reset();
        Flag(machine, 0xC040).Should().BeTrue();
        Flag(machine, 0xC041).Should().BeTrue();
        Flag(machine, 0xC042).Should().BeFalse();
        Flag(machine, 0xC043).Should().BeFalse();
    }

    /// <summary>
    ///  Vertical blanking interrupts as the beam leaves the picture, only when it is enabled. Reading the flag leaves
    ///  it, and <c>$C070</c> clears it.
    /// </summary>
    [TestMethod]
    public void VerticalBlankingInterrupts()
    {
        Apple2Machine machine = Bare();
        RunToLine(machine, BlankLine + 1);
        Flag(machine, 0xC019).Should().BeFalse("it is masked");

        machine.Bus.Write(0xC079, value: 0);
        machine.Bus.Read(0xC05B);
        Flag(machine, 0xC019).Should().BeFalse("this blanking began before");
        RunToLine(machine, BlankLine - 1);
        machine.Bus.PortInterruptRequested.Should().BeFalse();
        RunToLine(machine, BlankLine);
        machine.Bus.Tick();
        machine.Bus.PortInterruptRequested.Should().BeTrue();
        Flag(machine, 0xC019).Should().BeTrue();
        Flag(machine, 0xC019).Should().BeTrue("a read does not clear it");
        machine.Bus.Read(0xC070);
        Flag(machine, 0xC019).Should().BeFalse();
        machine.Bus.PortInterruptRequested.Should().BeFalse();
    }

    private static void RunToLine(Apple2Machine machine, int line)
    {
        while (machine.Bus.Scanline == line) { machine.Bus.Tick(); }
        while (machine.Bus.Scanline != line) { machine.Bus.Tick(); }
    }

    /// <summary>
    ///  The mouse interrupts once for each count, on the edge that was picked, with X1 and Y1 giving the direction, and
    ///  waits while an interrupt is not cleared.
    /// </summary>
    /// <param name="right">The counts to the right.</param>
    /// <param name="down">The counts down.</param>
    /// <param name="falling">Whether the falling edges are picked, where X1 and Y1 are the other way round.</param>
    [TestMethod]
    [DataRow(5, 0, false)]
    [DataRow(-5, 3, false)]
    [DataRow(2, -4, true)]
    public void TheMouseInterruptsOnEachCount(int right, int down, bool falling)
    {
        Apple2Machine machine = Bare();
        Apple2cPorts ports = Ports(machine);
        machine.Bus.Write(0xC079, value: 0);
        machine.Bus.Read(0xC059);
        machine.Bus.Read((ushort)(falling ? 0xC05D : 0xC05C));
        machine.Bus.Read((ushort)(falling ? 0xC05F : 0xC05E));
        ports.Mouse.Move(right, down);
        int x = 0;
        int y = 0;
        for (int cycle = 0; cycle < 20_000; cycle++)
        {
            machine.Bus.Tick();
            if (!machine.Bus.PortInterruptRequested) { continue; }
            if (cycle < 5_000 && cycle % 1000 != 0) { continue; }
            if (Flag(machine, 0xC015)) { x += Flag(machine, 0xC066) != falling ? 1 : -1; }
            if (Flag(machine, 0xC017)) { y += Flag(machine, 0xC067) != falling ? -1 : 1; }
            machine.Bus.Read(0xC048);
            machine.Bus.PortInterruptRequested.Should().BeFalse();
        }

        (x, y).Should().Be((right, down));
    }

    /// <summary>
    ///  A key reads as down until a program has taken it and a little longer, and the next goes down after that.
    ///  Serial port 2's 6551 interrupts as the line changes.
    /// </summary>
    [TestMethod]
    public void KeysGoDownAndUpOnSerialPort2()
    {
        Apple2Machine machine = Bare();
        machine.Bus.Write(0xC0AA, value: 0x09);
        machine.Bus.Read(0xC0A9);
        machine.Bus.QueueKey((byte)'A');
        machine.Bus.QueueKey((byte)'B');
        machine.Bus.PortInterruptRequested.Should().BeTrue("a key went down");
        (machine.Bus.Read(0xC0A9) & Acia6551.DataSetNotReady).Should().NotBe(0);
        machine.Bus.PortInterruptRequested.Should().BeFalse();
        machine.Bus.Peek(0xC000).Should().Be((byte)('A' | 128));
        Flag(machine, 0xC010).Should().BeTrue("the key is still down");
        machine.Bus.Peek(0xC000).Should().Be((byte)'A');

        for (int i = 0; i < 520; i++) { machine.Bus.Tick(); }
        machine.Bus.PortInterruptRequested.Should().BeTrue("the key went up");
        (machine.Bus.Read(0xC0A9) & Acia6551.DataSetNotReady).Should().Be(0);
        Flag(machine, 0xC010).Should().BeFalse();
        for (int i = 0; i < 520; i++) { machine.Bus.Tick(); }
        machine.Bus.Peek(0xC000).Should().Be((byte)('B' | 128));
    }

    /// <summary>
    ///  With the mouse in the port its button is alone, reading 0 when down, and the paddles' timers never end; with a
    ///  joystick there, its buttons are the Apple keys'.
    /// </summary>
    [TestMethod]
    public void TheMousePortIsTheJoysticksToo()
    {
        Apple2Machine machine = Bare();
        Apple2cPorts ports = Ports(machine);
        machine.Bus.GamePort.SetPaddle(0, 10);
        machine.Bus.GamePort.SetButton(0, pressed: true);
        machine.Bus.Read(0xC070);
        for (int i = 0; i < 5000; i++) { machine.Bus.Tick(); }
        Flag(machine, 0xC064).Should().BeTrue();
        Flag(machine, 0xC061).Should().BeFalse("there is no joystick");
        Flag(machine, 0xC063).Should().BeTrue();
        ports.Mouse.Button = true;
        Flag(machine, 0xC063).Should().BeFalse();
        Flag(machine, 0xC061).Should().BeFalse("a mouse's button does not set it");
        Flag(machine, 0xC06B).Should().BeFalse("A3 is not decoded");

        ports.Mouse.IsConnected = false;
        machine.Bus.Read(0xC070);
        for (int i = 0; i < 5000; i++) { machine.Bus.Tick(); }
        Flag(machine, 0xC064).Should().BeFalse();
        Flag(machine, 0xC061).Should().BeTrue("the joystick's button");
        Flag(machine, 0xC063).Should().BeTrue();

        Flag(machine, 0xC060).Should().BeFalse("the switch is up, for 80 columns");
        ports.Is40Columns = true;
        Flag(machine, 0xC060).Should().BeTrue();
    }

    /// <summary>
    ///  Any access to <c>$C020</c>-<c>$C02F</c> changes a later ROM's bank, and a reset goes back to the first. The
    ///  original has one bank.
    /// </summary>
    [TestMethod]
    public void TheRomBankToggles()
    {
        Apple2Machine machine = Bare(banks: 2);
        machine.Processor.Variant.Should().Be(ProcessorVariant.Ncr65C02);
        machine.Bus.Peek(0xC100).Should().Be(0);
        machine.Bus.Write(0xC028, value: 0);
        machine.Bus.Peek(0xC100).Should().Be(1);
        machine.Bus.Peek(0xFFFF).Should().Be(1);
        machine.Bus.Read(0xC020);
        machine.Bus.Peek(0xD000).Should().Be(0);
        machine.Bus.Read(0xC028);
        machine.Reset();
        machine.Bus.Peek(0xFFFF).Should().Be(0);

        machine = Bare();
        machine.Bus.Read(0xC028);
        machine.Bus.IsSecondRomBank.Should().BeFalse();
    }

    /// <summary>
    ///  There are no slots: nothing can be put in one, and the switches for their ROMs do nothing.
    /// </summary>
    [TestMethod]
    public void ThereAreNoSlots()
    {
        Apple2Roms roms = new([.. Enumerable.Repeat((byte)0xAA, 16384)], new byte[4096]);
        Action controller = () => new Apple2Machine(Apple2Model.IIc, roms, blockController: true).Reset();
        controller.Should().Throw<ArgumentException>();
        Action large = () => new Apple2Machine(Apple2Model.IIe, new Apple2Roms(new byte[32768], new byte[4096])).Reset();
        large.Should().Throw<ArgumentException>("a IIe has no second bank");
        Apple2Machine machine = new(Apple2Model.IIc, roms);
        for (int slot = 0; slot < 8; slot++) { machine.Bus.IsSlotFree(slot).Should().BeFalse(); }
        machine.Bus.Write(0xC006, value: 0);
        machine.Bus.Write(0xC00B, value: 0);
        machine.Bus.Read(0xCFFF);
        machine.Bus.Peek(0xC300).Should().Be(0xAA);
        machine.Bus.Peek(0xC800).Should().Be(0xAA);
        machine.Bus.Peek(0xC600).Should().Be(0xAA);
        machine.Devices.Select(device => device.Id).Should().Equal("disk1", "disk2", "serial1", "serial2");
        machine.Bus.ConnectSerial(1, imageWriter: true);
        machine.Devices.Select(device => device.Id).Should().Equal("disk1", "disk2", "serial1printer", "serial2");
    }

    /// <summary>
    ///  The disk controller answers at even addresses, and the serial ports each have eight addresses.
    /// </summary>
    [TestMethod]
    public void ThePortsDecodeTheirAddresses()
    {
        Apple2Machine machine = Bare();
        machine.Bus.Write(0xC09B, value: 0x1E);
        machine.Bus.Write(0xC0AF, value: 0x16);
        Apple2cPorts ports = Ports(machine);
        ports.SerialPorts[0].Acia.Control.Should().Be(0x1E);
        ports.SerialPorts[1].Acia.Control.Should().Be(0x16);
        machine.Bus.Read(0xC09F).Should().Be(0x1E);
        (machine.Bus.Read(0xC099) & Acia6551.DataSetNotReady).Should().NotBe(0, "nothing pulls the external interrupt line");
        (machine.Bus.Read(0xC0A9) & Acia6551.DataSetNotReady).Should().Be(0, "no key is down");
        machine.Bus.Read(0xC0E9);
        ports.Iwm.EnabledDrive.Should().Be(1);
    }

    /// <summary>
    ///  Every version of the ROM starts and asks for a disk. All but the first, which has none, pass their own test,
    ///  which Control-Open Apple-Closed Apple-Reset starts.
    /// </summary>
    /// <param name="set">MAME's name for the machine.</param>
    /// <param name="hasTest">Whether the ROM has a test of the machine.</param>
    [TestMethod]
    [DataRow("apple2c", false)]
    [DataRow("apple2c0", true)]
    [DataRow("apple2c3", true)]
    [DataRow("apple2c4", true)]
    public void StartsAndPassesItsOwnTest(string set, bool hasTest)
    {
        Apple2Machine machine = Apple2cRoms.LoadMachineOrSkip(set);
        RunUntil(machine, "Check Disk Drive.", seconds: 20);
        if (!hasTest) { return; }
        machine.Bus.SetButton(0, pressed: true);
        machine.Bus.SetButton(1, pressed: true);
        machine.Reset();
        machine.Run(CyclesPerSecond);
        machine.Bus.SetButton(0, pressed: false);
        machine.Bus.SetButton(1, pressed: false);
        RunUntil(machine, "System OK", seconds: 60);
    }

    /// <summary>
    ///  Apple's System Utilities starts from the built-in drive in 80 columns.
    /// </summary>
    /// <param name="set">MAME's name for the machine.</param>
    [TestMethod]
    [DataRow("apple2c")]
    [DataRow("apple2c0")]
    [DataRow("apple2c3")]
    [DataRow("apple2c4")]
    public void StartsSystemUtilities(string set)
    {
        Apple2Machine machine = Apple2cRoms.LoadMachineOrSkip(set);
        Insert(machine, "apple-iic-system-utilities.dsk");
        RunUntil(machine, "9.  Exit System Utilities", seconds: 60);
    }

    /// <summary>
    ///  The first ROM's <c>PR#7</c> starts the external drive's disk. Its entry at $C700 begins with an op code that is
    ///  no instruction, $FF, and counts on the NCR 65C02 doing nothing for it.
    /// </summary>
    [TestMethod]
    public void Slot7StartsTheExternalDrive()
    {
        Apple2Machine machine = StartBasic("apple2c");
        machine.Bus.Peek(0xC700).Should().Be(0xFF);
        Insert(machine, "apple-iic-system-utilities.dsk", drive: 2);
        Type(machine, "PR#7\r");
        RunUntil(machine, "9.  Exit System Utilities", seconds: 60);
    }

    /// <summary>
    ///  Apple's service diagnostic passes its tests of the main board, with the serial ports joined by a cable, and of
    ///  the built-in drive, which it writes to and tests for speed.
    /// </summary>
    [TestMethod]
    public void PassesApplesDiagnostic()
    {
        const ushort WaitingForAProtectedDisk = 0x8E13;
        const ushort Failures = 0xF5;
        Apple2Machine machine = Apple2cRoms.LoadMachineOrSkip("apple2c");
        Insert(machine, "apple-iic-diagnostic-077-8125-A.dsk");
        Acia6551 first = Ports(machine).SerialPorts[0].Acia;
        Acia6551 second = Ports(machine).SerialPorts[1].Acia;
        first.Transmitted = second.Receive;
        second.Transmitted = first.Receive;

        RunUntil(machine, "Press 1 for United States", seconds: 60);
        machine.Bus.QueueKey((byte)'1');
        RunUntil(machine, "Press the SPACEBAR to continue.", seconds: 10);

        // It asks the user whether each picture is right, and at last for a disk that is write-protected.
        for (int tick = 0; tick < 120 * 20; tick++)
        {
            machine.Run(CyclesPerSecond / 20);
            for (int i = 0; i < 5; i++)
            {
                if (machine.Processor.Registers.ProgramCounter == WaitingForAProtectedDisk)
                {
                    machine.Bus.MainMemory[Failures].Should().Be(0);
                    return;
                }

                machine.StepInstruction();
            }

            if (tick % 40 == 0) { machine.Bus.QueueKey((byte)' '); }
        }

        Assert.Fail($"The diagnostic did not finish. It reports {machine.Bus.MainMemory[Failures]:X2} as failures.");
    }

    /// <summary>
    ///  BASIC prints on serial port 1, to a serial line or an ImageWriter, and takes its input from port 2.
    /// </summary>
    /// <param name="set">MAME's name for the machine.</param>
    [TestMethod]
    [DataRow("apple2c")]
    [DataRow("apple2c4")]
    public void BasicUsesTheSerialPorts(string set)
    {
        Apple2Machine machine = StartBasic(set);
        MemoryStream printed = new();
        Ports(machine).SerialPorts[0].Device.Attach(printed, "printed", "txt");
        Type(machine, "PR#1\rPRINT \"HELLO\"\rPR#0\r");
        machine.Run(3 * CyclesPerSecond);
        Ports(machine).SerialPorts[0].Device.Flush();
        Encoding.ASCII.GetString([.. printed.ToArray().Select(value => (byte)(value & 127))]).Should().Contain("HELLO\r");

        Type(machine, "IN#2\r");
        machine.Run(CyclesPerSecond);
        ISerialInput input = Ports(machine).SerialPorts[1].Device.Input
            ?? throw new AssertFailedException("The port takes no input.");

        input.Send("PRINT 6*7\r"u8);
        RunUntil(machine, "\n42", seconds: 5);

        machine.Bus.ConnectSerial(1, imageWriter: true);
        ImageWriter printer = Ports(machine).SerialPorts[0].Printer as ImageWriter
            ?? throw new AssertFailedException("The ImageWriter is not there.");

        printer.IsReady.Should().BeTrue();
    }

    /// <summary>
    ///  The ROM's mouse routines follow the mouse through its interrupts.
    /// </summary>
    /// <param name="set">MAME's name for the machine.</param>
    /// <param name="port">The port its firmware is at.</param>
    [TestMethod]
    [DataRow("apple2c", 4)]
    [DataRow("apple2c0", 4)]
    [DataRow("apple2c3", 7)]
    [DataRow("apple2c4", 7)]
    public void TheRomFollowsTheMouse(string set, int port)
    {
        Apple2Machine machine = StartBasic(set);

        // INITMOUSE and SETMOUSE with mode 1, then wait with interrupts on and READMOUSE at each key.
        byte page = (byte)(0xC0 | port);
        byte Entry(int offset) => machine.Bus.Peek((ushort)((page << 8) | offset));
        byte[] program =
        [
            0x78, 0xA2, page, 0xA0, (byte)(port << 4), 0x20, Entry(0x19), page,
            0xA9, 0x01, 0xA2, page, 0xA0, (byte)(port << 4), 0x20, Entry(0x12), page, 0x58,
            0x2C, 0x00, 0xC0, 0x10, 0xFB, 0x2C, 0x10, 0xC0,
            0x78, 0xA2, page, 0xA0, (byte)(port << 4), 0x20, Entry(0x14), page, 0x58, 0x80, 0xED
        ];

        for (int i = 0; i < program.Length; i++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)(0x300 + i), program[i]);
        }

        Type(machine, "CALL 768\r");
        machine.Run(CyclesPerSecond);
        Apple2cMousePort mouse = Ports(machine).Mouse;
        mouse.IsMovementEnabled.Should().BeTrue();
        mouse.Move(150, 80);
        machine.Run(CyclesPerSecond);
        mouse.Move(-40, -10);
        mouse.Button = true;
        machine.Run(CyclesPerSecond);
        machine.Bus.QueueKey((byte)' ');
        machine.Run(CyclesPerSecond / 10);
        Hole(0x478).Should().Be(110);
        Hole(0x4F8).Should().Be(70);
        (machine.Bus.MainMemory[0x778 + port] & 0xA0).Should().Be(0xA0, "it moved, with the button down");

        int Hole(int address) => machine.Bus.MainMemory[address + port] | (machine.Bus.MainMemory[address + 0x100 + port] << 8);
    }

    /// <summary>
    ///  The memory expansion card's address goes on after each byte, wraps, and reads with ones above its 20 bits; past
    ///  the RAM there is nothing. A reset leaves its contents, and only the later boards take one.
    /// </summary>
    [TestMethod]
    public void TheMemoryCardCountsItsAddress()
    {
        byte[] rom = new byte[32768];
        rom[0xFBBF - 0xC000] = 4;
        Apple2Machine machine = new(Apple2Model.IIc, new Apple2Roms(rom, new byte[4096]));
        machine.Bus.InstallMemoryCard(new Apple2cMemoryCard(512));
        Address(0x7FFFE);
        foreach (byte value in (byte[])[1, 2, 3]) { machine.Bus.Write(0xC0C3, value); }
        (machine.Bus.Read(0xC0C0), machine.Bus.Read(0xC0C1), machine.Bus.Read(0xC0C2)).Should().Be(((byte)1, (byte)0, (byte)0xF8));
        Address(0x7FFFE);
        machine.Bus.Peek(0xC0C3).Should().Be(1);
        machine.Reset();
        machine.Bus.Read(0xC0C3).Should().Be(1);
        machine.Bus.Read(0xC0C3).Should().Be(2);
        machine.Bus.Read(0xC0C3).Should().Be(0xFF, "there is no RAM there");
        Address(0xFFFFF);
        machine.Bus.Read(0xC0C3);
        (machine.Bus.Read(0xC0C0), machine.Bus.Read(0xC0C1), machine.Bus.Read(0xC0C2)).Should().Be(((byte)0, (byte)0, (byte)0xF0));

        Action first = () => Bare().Bus.InstallMemoryCard(new Apple2cMemoryCard(256));
        first.Should().Throw<InvalidOperationException>();
        Action odd = () => _ = new Apple2cMemoryCard(128);
        odd.Should().Throw<ArgumentOutOfRangeException>();

        void Address(int address)
        {
            for (int i = 0; i < 3; i++) { machine.Bus.Write((ushort)(0xC0C0 + i), (byte)(address >> (8 * i))); }
        }
    }

    /// <summary>
    ///  The firmware finds the memory expansion card's size, reads and writes its blocks by ProDOS's calls to slot 4, and
    ///  after Control-Open Apple-Reset starts from it.
    /// </summary>
    /// <param name="set">MAME's name for the machine.</param>
    /// <param name="kilobytes">The card's size.</param>
    [TestMethod]
    [DataRow("apple2c3", 256)]
    [DataRow("apple2c3", 1024)]
    [DataRow("apple2c4", 256)]
    [DataRow("apple2c4", 768)]
    public void TheMemoryCardIsADisk(string set, int kilobytes)
    {
        Apple2cMemoryCard card = new(kilobytes);
        Apple2Machine machine = Apple2cRoms.LoadMachineOrSkip(set);
        machine.Bus.InstallMemoryCard(card);
        machine.Run(CyclesPerSecond / 2);
        machine.Reset();
        RunUntil(machine, "]", seconds: 5);

        // STATUS gives the blocks in X and Y.
        Call(command: 0, number: 0);
        (machine.Bus.MainMemory[0x320] & 1).Should().Be(0, "the carry is clear");
        (machine.Bus.MainMemory[0x321] | (machine.Bus.MainMemory[0x322] << 8)).Should().Be(kilobytes * 2);

        // A boot block that prints an A and stops, written, then read somewhere else.
        byte[] boot = [0x01, 0xA9, 0xC1, 0x20, 0xED, 0xFD, 0x4C, 0x06, 0x08];
        byte[] block = [.. boot, .. Enumerable.Range(boot.Length, 512 - boot.Length).Select(i => (byte)i)];
        Store(0x2000, block);
        int last = (kilobytes * 2) - 1;
        Call(command: 2, number: last);
        Call(command: 2, number: 0);
        card.Ram[..boot.Length].SequenceEqual(boot).Should().BeTrue();
        card.Ram[((last * 512) + 511)..].ToArray().Should().Equal(0xFF);
        machine.Bus.SetRam(auxiliary: false, 0x20FF, 0);
        Call(command: 1, number: last);
        machine.Bus.MainMemory[0x20FF].Should().Be(0xFF);

        machine.Bus.SetButton(0, pressed: true);
        machine.Reset();
        machine.Run(CyclesPerSecond);
        machine.Bus.SetButton(0, pressed: false);
        machine.Run(CyclesPerSecond);
        ((int)machine.Processor.Registers.ProgramCounter).Should().BeInRange(0x801, 0x809);

        void Call(int command, int number)
        {
            byte entry = machine.Bus.Peek(0xC4FF);
            byte[] program =
            [
                0xA9, (byte)command, 0x85, 0x42, 0xA9, 0x40, 0x85, 0x43, 0xA9, 0x00, 0x85, 0x44, 0xA9, 0x20, 0x85, 0x45,
                0xA9, (byte)number, 0x85, 0x46, 0xA9, (byte)(number >> 8), 0x85, 0x47,
                0x20, entry, 0xC4, 0x4C, 0x30, 0x03
            ];

            Store(0x300, program);
            Store(0x330, [0x08, 0x68, 0x8D, 0x20, 0x03, 0x8E, 0x21, 0x03, 0x8C, 0x22, 0x03, 0x60]);
            Type(machine, "CALL 768\r");
            machine.Run(CyclesPerSecond);
        }

        void Store(int address, byte[] bytes)
        {
            for (int i = 0; i < bytes.Length; i++)
            {
                machine.Bus.SetRam(auxiliary: false, (ushort)(address + i), bytes[i]);
            }
        }
    }

    /// <summary>
    ///  The memory expansion card passes the test that the ROMs have for it at $C40A.
    /// </summary>
    /// <param name="set">MAME's name for the machine.</param>
    [TestMethod]
    [DataRow("apple2c3")]
    [DataRow("apple2c4")]
    public void TheMemoryCardPassesItsTest(string set)
    {
        Apple2Machine machine = Apple2cRoms.LoadMachineOrSkip(set);
        machine.Bus.InstallMemoryCard(new Apple2cMemoryCard(256));
        machine.Run(CyclesPerSecond / 2);
        machine.Reset();
        RunUntil(machine, "]", seconds: 5);
        Type(machine, "CALL 50186\r");
        RunUntil(machine, "PASSES = 0001", seconds: 60);
        Screen(machine).Should().Contain("TEST WILL TAKE 45 SECONDS").And.Contain("CARD SIZE = 256K").And.Contain("CARD OK");
    }

    /// <summary>
    ///  The ROMs from version 0 find UniDisk 3.5 drives over the disk port's lines, and start one's disk when the built-in
    ///  drive has none.
    /// </summary>
    /// <param name="set">MAME's name for the machine.</param>
    [TestMethod]
    [DataRow("apple2c0")]
    [DataRow("apple2c3")]
    [DataRow("apple2c4")]
    public void AUniDiskStarts(string set)
    {
        Apple2Machine machine = Apple2cRoms.LoadMachineOrSkip(set);
        DiskPort port = Ports(machine).Disks;
        port.AddUniDisks(2);

        // The first block leaves a mark and stops.
        Disk35Disk disk = Disk35Disk.Blank(Disk35Format.Gcr800);
        byte[] boot = new byte[512];
        byte[] program = [0x01, 0xA9, 0x5A, 0x85, 0x06, 0x4C, 0x05, 0x08];
        program.CopyTo(boot, 0);
        disk.WriteBlock(0, boot);
        port.UniDisks[0].Insert(disk, "test", "PO");
        machine.Run(CyclesPerSecond * 8);
        machine.Bus.MainMemory[6].Should().Be(0x5A, Screen(machine));
        port.UniDisks.Select(drive => drive.Unit).Should().Equal(1, 2);
    }

    /// <summary>
    ///  ProDOS starts from a UniDisk 3.5: Apple's tour of the IIc Plus, on an 800K disk.
    /// </summary>
    [TestMethod]
    public void ProDosStartsFromAUniDisk()
    {
        Apple2Machine machine = Apple2cRoms.LoadMachineOrSkip("apple2c4");
        DiskPort port = Ports(machine).Disks;
        port.AddUniDisks(1);
        byte[] image = Apple2cRoms.LoadDiskOrSkip("your-tour-of-the-apple-iic-plus-disk-1.po");
        port.UniDisks[0].Insert(Disk35Disk.Load(image), "tour", "PO");
        machine.Run(CyclesPerSecond * 40L);

        // Its pictures are double high resolution, drawn by a program from past the first side's tracks.
        machine.Bus.Switches.Should().HaveFlag(Apple2Switches.HiRes | Apple2Switches.DoubleHiRes);
        machine.Bus.MainMemory[0xBF00].Should().Be(0x4C, "ProDOS is there");
        port.UniDisks[0].Head.Side.Should().Be(1);
    }

    private static void Insert(Apple2Machine machine, string file, int drive = 1) => Ports(machine).Disks.Mount525(
        drive,
        DiskIIImage.Load(Apple2cRoms.LoadDiskOrSkip(file), Path.GetExtension(file), writable: true).Disk);

    // Control-Reset while the ROM looks for a disk gets to BASIC.
    private static Apple2Machine StartBasic(string set)
    {
        Apple2Machine machine = Apple2cRoms.LoadMachineOrSkip(set);
        machine.Run(CyclesPerSecond / 2);
        machine.Reset();
        RunUntil(machine, "]", seconds: 5);
        return machine;
    }

    private static void Type(Apple2Machine machine, string text)
    {
        foreach (char key in text) { machine.Bus.QueueKey((byte)key); }
    }

    private static void RunUntil(Apple2Machine machine, string text, int seconds)
    {
        for (int i = 0; i < seconds * 10; i++)
        {
            machine.Run(CyclesPerSecond / 10);
            if (Screen(machine).Contains(text, StringComparison.Ordinal)) { return; }
        }

        Assert.Fail($"No \"{text}\" after {seconds} seconds:\n{Screen(machine)}");
    }

    // The text screen, 40 or 80 columns.
    private static string Screen(Apple2Machine machine)
    {
        bool wide = (machine.Bus.Switches & Apple2Switches.Column80) != 0;
        return string.Join('\n', Enumerable.Range(0, 24).Select(row => string.Concat(
            Enumerable.Range(0x400 + ((row % 8) * 128) + ((row / 8) * 40), 40).SelectMany(address => wide
                ? [Character(machine.Bus.AuxiliaryMemory[address]), Character(machine.Bus.MainMemory[address])]
                : new char[] { Character(machine.Bus.MainMemory[address]) }))));

        static char Character(byte code) => (char)((code & 127) < 32 ? (code & 127) + 64 : code & 127);
    }
}
