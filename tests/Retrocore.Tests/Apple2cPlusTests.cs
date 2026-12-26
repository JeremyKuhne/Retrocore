// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIc Plus: its accelerator, the MIG that shares the IWM among its drives, its ROM, and Apple's disk for
///  it where it is set (<see cref="Apple2cRoms"/>).
/// </summary>
[TestClass]
public class Apple2cPlusTests
{
    private const int CyclesPerSecond = 1_020_484;

    /// <summary>
    ///  Without a disk the ROM asks for one, from the built-in drive.
    /// </summary>
    [TestMethod]
    public void StartsWithoutADisk()
    {
        Apple2Machine machine = Apple2cRoms.LoadMachine("apple2cp");
        RunUntil(machine, "UNABLE TO FIND A BOOTABLE DISK ONLINE.", seconds: 30);
    }

    /// <summary>
    ///  Apple's tour of the machine starts from the built-in drive, and shows its pictures.
    /// </summary>
    [TestMethod]
    public void StartsFromItsOwnDrive()
    {
        Apple2Machine machine = Apple2cRoms.LoadMachine("apple2cp");
        byte[] image = Apple2cRoms.LoadDiskOrSkip("your-tour-of-the-apple-iic-plus-disk-1.po");
        Ports(machine).Disks.Drive35(1).Insert(Disk35Disk.Load(image));
        machine.Run(CyclesPerSecond * 45L);
        machine.Bus.MainMemory[0xBF00].Should().Be(0x4C, "ProDOS is there");
        machine.Bus.Switches.Should().HaveFlag(Apple2Switches.HiRes | Apple2Switches.DoubleHiRes);
    }

    /// <summary>
    ///  The ROM starts from its own drive, or when that is empty from the first 3.5-inch one outside, of either kind.
    /// </summary>
    /// <param name="drive">Which of the port's devices has the disk.</param>
    [TestMethod]
    [DataRow("S5,D1")]
    [DataRow("S5,D2")]
    [DataRow("UniDisk")]
    public void StartsFromA35InchDrive(string drive)
    {
        Apple2Machine machine = Apple2cRoms.LoadMachine("apple2cp");
        DiskPort port = Ports(machine).Disks;
        Disk35Disk disk = Marked();
        if (drive == "UniDisk")
        {
            port.AddUniDisks(1);
            port.UniDisks[0].Insert(disk, "test", "PO");
        }
        else
        {
            port.AddDrives35(1);
            port.Drive35(drive == "S5,D1" ? 1 : 2).Insert(disk);
        }

        machine.Run(CyclesPerSecond * 15);
        machine.Bus.MainMemory[6].Should().Be(0x5A, Screen(machine));
    }

    /// <summary>
    ///  The ROM starts from a 5.25-inch drive after two 3.5-inch ones, a UniDisk 3.5 and its own, all empty.
    /// </summary>
    [TestMethod]
    public void StartsFromA525InchDrive()
    {
        Apple2Machine machine = Apple2cRoms.LoadMachine("apple2cp");
        DiskPort port = Ports(machine).Disks;
        port.AddDrives35(2);
        port.AddUniDisks(1);
        byte[] image = Apple2cRoms.LoadDiskOrSkip("apple-iic-system-utilities.dsk");
        port.Mount525(drive: 1, DiskIIImage.Load(image, ".dsk", writable: true).Disk);
        RunUntil(machine, "9.  Exit System Utilities", seconds: 60);
        port.Devices.Select(device => device.Info.Name).Should().Equal(
            "Built-in drive",
            "External 3.5 drive 1",
            "External 3.5 drive 2",
            "5.25 drive 1",
            "5.25 drive 2",
            "UniDisk 3.5 1");
    }

    /// <summary>
    ///  The firmware's SmartPort finds the drives and writes a block to each 3.5-inch one, with the built-in one first.
    /// </summary>
    [TestMethod]
    public void WritesBlocks()
    {
        Apple2Machine machine = Apple2cRoms.LoadMachine("apple2cp");
        DiskPort port = Ports(machine).Disks;
        port.AddDrives35(2);
        ToBasic(machine);
        for (int drive = 1; drive <= 3; drive++) { port.Drive35(drive).Insert(Disk35Disk.Blank(Disk35Format.Gcr800)); }

        // STATUS of unit 0 counts them.
        SmartPort(machine, command: 0, unit: 0, block: 0);
        machine.Bus.MainMemory[0x320].Should().Be(0);
        machine.Bus.MainMemory[0x2000].Should().Be(3);
        for (int unit = 1; unit <= 3; unit++)
        {
            byte[] data = [.. Enumerable.Range(0, 512).Select(i => (byte)(i ^ (unit * 17)))];
            Store(machine, 0x2000, data);
            SmartPort(machine, command: 2, unit, block: 1599 - unit);
            machine.Bus.MainMemory[0x320].Should().Be(0, $"unit {unit}");
            Store(machine, 0x2000, new byte[512]);
            SmartPort(machine, command: 1, unit, block: 1599 - unit);
            machine.Bus.MainMemory[0x320].Should().Be(0, $"unit {unit}");
            machine.Bus.MainMemory.Slice(0x2000, 512).ToArray().Should().Equal(data);
        }

        machine.Run(CyclesPerSecond * 2);
        for (int unit = 1; unit <= 3; unit++)
        {
            SonyDrive drive = port.Drive35(unit);
            drive.Store();
            byte[] block = new byte[512];
            Disk35Disk disk = drive.Disk ?? throw new AssertFailedException("The disk is gone.");
            disk.ReadBlock((uint)(1599 - unit), block);
            block[1].Should().Be((byte)(1 ^ (unit * 17)));
        }
    }

    /// <summary>
    ///  A program in the cache runs at nearly four times the speed, and with Escape down through a reset the ROM turns
    ///  the accelerator off and says so.
    /// </summary>
    [TestMethod]
    public void EscapeAtAResetTurnsTheAcceleratorOff()
    {
        Apple2Machine machine = Apple2cRoms.LoadMachine("apple2cp");
        ToBasic(machine);
        Speed(machine).Should().BeInRange(3.8, 3.93);

        Type(machine, "\u001B");
        machine.Reset();
        RunUntil(machine, "Normal", seconds: 5);
        Speed(machine).Should().Be(1);

        machine.Reset();
        machine.Run(CyclesPerSecond);
        Speed(machine).Should().BeGreaterThan(3.8);
    }

    /// <summary>
    ///  The firmware's call at <c>$C7C7</c> with the word that Apple's <em>IIc Plus Preliminary Reference</em> gives to
    ///  speed up ports 1 and 2 does so, and with the one that puts them back does that.
    /// </summary>
    [TestMethod]
    public void TheFirmwareSetsThePartsThatAreSlow()
    {
        Apple2Machine machine = Apple2cRoms.LoadMachine("apple2cp");
        ToBasic(machine);
        Speed(machine, port: 0xC09A).Should().BeLessThan(2);
        Call(0x61);
        Speed(machine, port: 0xC09A).Should().BeGreaterThan(3);
        Speed(machine, port: 0xC0AA).Should().BeGreaterThan(3);
        Speed(machine, port: 0xC0D0).Should().Be(1);
        Call(0x67);
        Speed(machine, port: 0xC0AA).Should().BeLessThan(2);

        // The high byte, the low byte and the command go on the stack.
        void Call(byte parts)
        {
            Store(machine, 0x300, [0xA9, 0x00, 0x48, 0xA9, parts, 0x48, 0xA9, 0x06, 0x48, 0x20, 0xC7, 0xC7, 0x60]);
            Type(machine, "CALL 768\r");
            machine.Run(CyclesPerSecond);
        }
    }

    /// <summary>
    ///  The memory expansion card works at the processor's speed as at the machine's.
    /// </summary>
    [TestMethod]
    public void TheMemoryCardIsADisk()
    {
        Apple2Machine machine = Apple2cRoms.LoadMachine("apple2cp");
        Apple2cMemoryCard card = new(1024);
        machine.Bus.InstallMemoryCard(card);
        ToBasic(machine);
        byte[] data = [.. Enumerable.Range(0, 512).Select(i => (byte)(i * 7))];
        Store(machine, 0x2000, data);
        Store(machine, 0x300, [0xA2, 0x05, 0xBD, 0x18, 0x03, 0x95, 0x42, 0xCA, 0x10, 0xF8, 0x20, machine.Bus.Peek(0xC4FF), 0xC4, 0x60]);
        Store(machine, 0x318, [0x02, 0x40, 0x00, 0x20, 0x05, 0x00]);
        Type(machine, "CALL 768\r");
        machine.Run(CyclesPerSecond);
        card.Ram.Slice(5 * 512, 512).SequenceEqual(data).Should().BeTrue();
    }

    /// <summary>
    ///  The accelerator's registers take nothing until <c>$5A</c> is written four times running, and nothing after
    ///  <c>$A5</c>.
    /// </summary>
    [TestMethod]
    public void TheAcceleratorsRegistersAreLocked()
    {
        Apple2Machine machine = Bare();
        Apple2cAccelerator? accelerator = Ports(machine).Accelerator;
        Assert.IsNotNull(accelerator);
        Write(0xC05A, 0);
        accelerator.IsEnabled.Should().BeTrue();
        for (int i = 0; i < 3; i++) { Write(0xC05A, 0x5A); }
        Write(0xC05A, 0);
        accelerator.IsEnabled.Should().BeTrue("another write came between");
        for (int i = 0; i < 4; i++) { Write(0xC05A, 0x5A); }
        Write(0xC05A, 0);
        accelerator.IsEnabled.Should().BeFalse();
        Write(0xC05B, 0);
        accelerator.IsEnabled.Should().BeTrue();
        Write(0xC05A, 0xA5);
        Write(0xC05A, 0);
        accelerator.IsEnabled.Should().BeTrue("they are locked");

        void Write(ushort address, byte value) => machine.Bus.Write(address, value);
    }

    /// <summary>
    ///  Stepping a T-state on the IIc Plus runs one processor cycle, using the accelerator's clock even though
    ///  there is no SoftCard half-cycle to finish.
    /// </summary>
    [TestMethod]
    public void APlusTStateUsesTheAcceleratorWithoutStoppingMidCycle()
    {
        Apple2Machine machine = Bare();
        Store(machine, 0x300, [0x4C, 0x00, 0x03]);
        machine.StepInstruction();
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = 0x300 };
        machine.Run(10);
        ulong start = machine.Bus.CycleCount;
        ulong steps = machine.Processor.CycleCount;
        for (int i = 0; i < 12; i++)
        {
            machine.StepTState();
            machine.MidCycle.Should().BeFalse();
        }

        (machine.Processor.CycleCount - steps).Should().Be(12);
        (machine.Bus.CycleCount - start).Should().BeInRange(2, 4);
    }

    /// <summary>
    ///  The MIG's page of RAM goes on after each access from <c>$CE20</c>, wraps after 2 KB, and goes back to the first
    ///  at <c>$CEA0</c>. It answers over the second bank of the ROM alone, and the first puts its page back but keeps its
    ///  RAM.
    /// </summary>
    [TestMethod]
    public void TheMigHasPagesOfRam()
    {
        Apple2Machine machine = Bare();
        Apple2Bus bus = machine.Bus;
        bus.Read(0xCE00).Should().Be(1, "the first bank's ROM is there");
        bus.Write(0xC028, 0);
        for (int page = 0; page < 65; page++) { bus.Write(0xCE21, (byte)page); }
        bus.Read(0xCE01).Should().Be(1);
        bus.Peek(0xCE21).Should().Be(1);
        bus.Peek(0xCE21).Should().Be(1, "a debugger's look changes nothing");
        bus.Read(0xCE21).Should().Be(1);
        bus.Read(0xCE21).Should().Be(2);
        bus.Read(0xCEA0);
        bus.Read(0xCE01).Should().Be(64);
        bus.Read(0xCF01).Should().Be(64, "the chip has no address line 8");
        bus.Read(0xCF21).Should().Be(64);
        bus.Read(0xCF01).Should().Be(1);
        bus.Read(0xCFA0);
        bus.Read(0xCC00).Should().Be(2, "the ROM's code is there");
        bus.Read(0xCE20);

        bus.Write(0xC028, 0);
        bus.Read(0xCE01).Should().Be(1);
        bus.Write(0xC028, 0);
        bus.Read(0xCE01).Should().Be(64);
    }

    /// <summary>
    ///  The IWM's second drive is the built-in one while the MIG says so. Those outside are chosen by its other line.
    ///  The ROM's first bank lets them all go.
    /// </summary>
    [TestMethod]
    public void TheMigSharesTheIwm()
    {
        Apple2Machine machine = Bare();
        Apple2Bus bus = machine.Bus;
        DiskPort port = Ports(machine).Disks;
        port.AddDrives35(2);
        bus.Write(0xC028, 0);
        bus.Read(0xC0E9);
        bus.Read(0xC0EB);
        Enabled().Should().BeEmpty();
        bus.Read(0xCC80);
        Enabled().Should().BeEmpty("a read there is the ROM's");
        bus.Write(0xCC80, 0);
        Enabled().Should().Equal(1);
        bus.Read(0xC0EA);
        Enabled().Should().BeEmpty("the first line goes to the connector");
        bus.Write(0xCE40, 0);
        Enabled().Should().Equal(2);
        bus.Read(0xC0EB);
        Enabled().Should().Equal(1);
        bus.Write(0xCCC0, 0);
        Enabled().Should().Equal(3);
        bus.Write(0xCE60, 0);
        Enabled().Should().BeEmpty();

        bus.Write(0xCC80, 0);
        Enabled().Should().Equal(1);
        port.Drive35(1).Side.Should().Be(0);
        bus.Read(0xCE60);
        port.Drive35(1).Side.Should().Be(1);
        bus.Read(0xCE40);
        port.Drive35(1).Side.Should().Be(0);
        bus.Write(0xC028, 0);
        Enabled().Should().BeEmpty();

        IEnumerable<int> Enabled() => Enumerable.Range(1, 3).Where(port.IsEnabled35);
    }

    /// <summary>
    ///  The built-in drive stays on for a while after the IWM lets go of it, unless the machine is reset.
    /// </summary>
    [TestMethod]
    public void ResetStopsTheBuiltInDrive()
    {
        Apple2Machine machine = Bare();
        Apple2Bus bus = machine.Bus;
        SonyDrive drive = Ports(machine).Disks.Drive35(1);
        drive.Insert(Marked());
        bus.Write(0xC028, 0);
        bus.Write(0xCC80, 0);
        bus.Read(0xC0E9);
        bus.Read(0xC0EB);

        // Phase 1 and the strobe, phase 3, start the motor.
        bus.Read(0xC0E3);
        bus.Read(0xC0E7);
        bus.Read(0xC0E6);
        drive.IsMotorOn.Should().BeTrue();
        bus.Write(0xCC40, 0);
        drive.IsMotorOn.Should().BeTrue("that resets the IWM alone");
        machine.Reset();
        drive.IsMotorOn.Should().BeFalse();
    }

    /// <summary>
    ///  A IIc Plus needs its 32 KB of ROM, and takes external 3.5-inch drives once.
    /// </summary>
    [TestMethod]
    public void TakesWhatItCan()
    {
        Action small = () => _ = new Apple2Machine(Apple2Model.IIcPlus, new Apple2Roms(new byte[16384], new byte[4096]));
        small.Should().Throw<ArgumentException>();
        Apple2Machine machine = Bare();
        DiskPort port = Ports(machine).Disks;
        Action add = () => port.AddDrives35(1);
        int before = machine.Devices.Count;
        add.Should().NotThrow();
        machine.Devices.Should().HaveCount(before + 1);
        add.Should().Throw<InvalidOperationException>();
    }

    // The bytes of the ROM's first bank are 1 and those of its second are 2.
    private static Apple2Machine Bare() => new(
        Apple2Model.IIcPlus,
        new Apple2Roms([.. Enumerable.Range(0, 32768).Select(i => (byte)((i / 16384) + 1))], new byte[4096]));

    // A disk whose first block leaves a mark and stops.
    private static Disk35Disk Marked()
    {
        Disk35Disk disk = Disk35Disk.Blank(Disk35Format.Gcr800);
        byte[] boot = new byte[512];
        byte[] program = [0x01, 0xA9, 0x5A, 0x85, 0x06, 0x4C, 0x05, 0x08];
        program.CopyTo(boot, 0);
        disk.WriteBlock(0, boot);
        return disk;
    }

    /// <summary>
    ///  The ROM passes its own test of the machine, which Control-Open Apple-Closed Apple-Reset starts.
    /// </summary>
    [TestMethod]
    public void PassesItsOwnTest()
    {
        Apple2Machine machine = Apple2cRoms.LoadMachine("apple2cp");
        ToBasic(machine);
        machine.Bus.SetButton(0, pressed: true);
        machine.Bus.SetButton(1, pressed: true);
        machine.Reset();
        machine.Run(CyclesPerSecond);
        machine.Bus.SetButton(0, pressed: false);
        machine.Bus.SetButton(1, pressed: false);
        RunUntil(machine, "System OK", seconds: 60);
    }

    // When no drive has a disk the ROM goes to BASIC.
    private static void ToBasic(Apple2Machine machine)
    {
        RunUntil(machine, "]", seconds: 30);
    }

    // How many of the processor's cycles go by in one of the machine's, in a loop that reads a port each 1280
    // or so, put between two instructions of what runs.
    private static double Speed(Apple2Machine machine, ushort port = 0)
    {
        machine.StepInstruction();
        ProcessorRegisters kept = machine.Processor.Registers;
        Store(machine, 0x340, [0xAD, (byte)port, (byte)(port >> 8), 0xA2, 0x00, 0xCA, 0xD0, 0xFD, 0x4C, 0x40, 0x03]);
        machine.Processor.Registers = kept with { ProgramCounter = 0x340 };
        machine.Run(CyclesPerSecond / 10);
        (ulong from, ulong processor) = (machine.Bus.CycleCount, machine.Processor.CycleCount);
        machine.Run(CyclesPerSecond / 10);
        double speed = (double)(machine.Processor.CycleCount - processor) / (machine.Bus.CycleCount - from);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = kept;
        return speed;
    }

    // Calls the SmartPort of slot 5 with a buffer at $2000, and leaves the error at $320.
    private static void SmartPort(Apple2Machine machine, byte command, int unit, int block)
    {
        byte entry = (byte)(machine.Bus.Peek(0xC5FF) + 3);
        Store(machine, 0x300, [0x20, entry, 0xC5, command, 0x10, 0x03, 0x8D, 0x20, 0x03, 0x60]);
        Store(machine, 0x310, [3, (byte)unit, 0x00, 0x20, (byte)block, (byte)(block >> 8), 0]);
        machine.Bus.SetRam(auxiliary: false, 0x320, 0xEE);
        Type(machine, "CALL 768\r");
        machine.Run(CyclesPerSecond * 4);
    }

    private static void Store(Apple2Machine machine, int address, byte[] bytes)
    {
        for (int i = 0; i < bytes.Length; i++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)(address + i), bytes[i]);
        }
    }

    private static Apple2cPorts Ports(Apple2Machine machine) =>
        machine.Bus.Ports ?? throw new AssertFailedException("The machine is not a IIc.");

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
