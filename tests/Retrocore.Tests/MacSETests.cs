// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh SE: its gate array's decoding and cycles, and Apple's ROM and System disks on it.
/// </summary>
[TestClass]
public class MacSETests
{
    private const uint ViaBase = 0xEF_E1FE;
    private const uint ViaPortB = ViaBase;
    private const uint ViaPortBDirection = ViaBase + (2 << 9);
    private const uint ViaPortADirection = ViaBase + (3 << 9);
    private const uint ViaPortA = ViaBase + (15 << 9);
    private const uint Scsi = 0x58_0000;
    private const uint ScsiDma = 0x58_0200;

    // The ROM's globals.
    private const int KeyLast = 0x184;
    private const int KeyboardType = 0x21E;
    private const int KeyMap = 0x174;
    private const int MouseButtonState = 0x172;

    // The screen with the Finder of 4.1 or 6.0.8 and its disk, which MAME's machine has too.
    private const string Finder = "7ae10e279496e38bf73f348c1aa04997d43afb9512f0f427057d96738c47eb54";

    private static readonly M68000BusAccess s_word =
        new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);

    private static readonly M68000BusAccess s_high =
        M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, 0);

    private static readonly M68000BusAccess s_low =
        M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, 1);

    /// <summary>
    ///  Each block without the overlay, at its ends (the prototype manual's address decodes).
    /// </summary>
    /// <param name="first">The first address.</param>
    /// <param name="last">The last address.</param>
    /// <param name="area">What answers both.</param>
    [TestMethod]
    [DataRow(0x00_0000u, 0x3F_FFFFu, MacMemoryArea.Ram)]
    [DataRow(0x40_0000u, 0x4F_FFFFu, MacMemoryArea.Rom)]
    [DataRow(0x50_0000u, 0x57_FFFFu, MacMemoryArea.None)]
    [DataRow(0x58_0000u, 0x5F_FFFFu, MacMemoryArea.Scsi)]
    [DataRow(0x60_0000u, 0x8F_FFFFu, MacMemoryArea.None)]
    [DataRow(0x90_0000u, 0x9F_FFFFu, MacMemoryArea.Scc)]
    [DataRow(0xA0_0000u, 0xAF_FFFFu, MacMemoryArea.None)]
    [DataRow(0xB0_0000u, 0xBF_FFFFu, MacMemoryArea.Scc)]
    [DataRow(0xC0_0000u, 0xCF_FFFFu, MacMemoryArea.None)]
    [DataRow(0xD0_0000u, 0xDF_FFFFu, MacMemoryArea.Iwm)]
    [DataRow(0xE0_0000u, 0xE7_FFFFu, MacMemoryArea.None)]
    [DataRow(0xE8_0000u, 0xEF_FFFFu, MacMemoryArea.Via)]
    [DataRow(0xF0_0000u, 0xFF_FFFFu, MacMemoryArea.None)]
    public void Decoding(uint first, uint last, MacMemoryArea area)
    {
        MacBus bus = WithoutOverlay();
        bus.Area(first).Should().Be(area);
        bus.Area(last).Should().Be(area);
    }

    /// <summary>
    ///  From reset the ROM is at 0 for reads and memory at <c>$600000</c>; the first access of the ROM's own addresses,
    ///  or the SCSI controller's, ends that, and the VIA's PA4 doesn't.
    /// </summary>
    /// <param name="address">The address that ends it.</param>
    [TestMethod]
    [DataRow(0x40_0002u)]
    [DataRow(0x5F_FFFEu)]
    public void RomAccessEndsTheOverlay(uint address)
    {
        MacBus bus = Create();
        bus.Area(0).Should().Be(MacMemoryArea.Rom);
        bus.Area(0x10_0000).Should().Be(MacMemoryArea.None);
        bus.Area(0x60_0000).Should().Be(MacMemoryArea.Ram);
        bus.Area(0x7F_FFFF).Should().Be(MacMemoryArea.Ram);
        bus.Write(0x60_0000, s_word, 0x1234);
        bus.Write(0, s_word, 0x5678);
        ReadWord(bus, 0).Should().Be(0x0001, "the ROM");
        MacBusTests.WriteByte(bus, ViaPortADirection, 0x10);
        MacBusTests.WriteByte(bus, ViaPortA, 0x00);
        bus.IsOverlaid.Should().BeTrue();
        bus.Peek(address);
        bus.IsOverlaid.Should().BeTrue("a debugger's look isn't an access");

        ReadWord(bus, address);
        bus.IsOverlaid.Should().BeFalse();
        ReadWord(bus, 0).Should().Be(0x1234);
        bus.Area(0x60_0000).Should().Be(MacMemoryArea.None);
        bus.Reset();
        bus.IsOverlaid.Should().BeTrue();
    }

    /// <summary>
    ///  The waits at clocks of a line of the screen: the 68000 meets DTACK every two clocks, and memory's slots every
    ///  four, of which the sound has the first and the screen every fourth from the third, for two words each.
    /// </summary>
    /// <param name="clock">The clock of the line.</param>
    /// <param name="ram">Memory's wait.</param>
    /// <param name="rom">The ROM's, and that of what isn't there.</param>
    /// <param name="scc">The serial controller's.</param>
    [TestMethod]
    [DataRow(0, 4, 0, 4)]
    [DataRow(2, 2, 0, 4)]
    [DataRow(3, 1, 1, 5)]
    [DataRow(4, 0, 0, 4)]
    [DataRow(8, 4, 0, 4)]
    [DataRow(12, 0, 0, 4)]
    [DataRow(16, 0, 0, 4)]
    [DataRow(20, 0, 0, 4)]
    [DataRow(24, 4, 0, 4)]
    [DataRow(248, 4, 0, 4)]
    [DataRow(256, 0, 0, 4)]
    [DataRow(264, 0, 0, 4)]
    [DataRow(349, 7, 1, 5)]
    public void CyclesWaitForTheirSlots(int clock, int ram, int rom, int scc)
    {
        MacBus bus = WithoutOverlay();
        bus.RunTo((ulong)((100 * MacVideo.ClocksPerLine) + clock));
        Wait(bus, 0).Should().Be(ram);
        Wait(bus, 0x40_0000).Should().Be(rom);
        Wait(bus, 0xC0_0000).Should().Be(rom);
        Wait(bus, 0xDF_E1FE).Should().Be(rom);
        Wait(bus, 0xBF_FFF8).Should().Be(scc);
    }

    /// <summary>
    ///  The memory's speed, over a frame, is the 3.2 MB a second of the <em>Guide</em>, against the 2.56 of the Plus's.
    /// </summary>
    [TestMethod]
    public void MemorySpeed()
    {
        Speed(WithoutOverlay()).Should().BeInRange(3.18, 3.25);
        Speed(MacBusTests.WithoutOverlay(MacModel.MacPlus)).Should().BeInRange(2.53, 2.6);

        static double Speed(MacBus bus)
        {
            int cycles = 0;
            for (ulong clock = 0; clock < MacVideo.ClocksPerFrame; cycles++)
            {
                bus.RunTo(clock);
                clock += 4 + (ulong)bus.Write(0, s_word, 0).WaitClocks;
            }

            return 2.0 * cycles * MacintoshMachine.ClocksPerSecond / MacVideo.ClocksPerFrame / 1e6;
        }
    }

    /// <summary>
    ///  An access of the serial controller is held until its recovery time since the last one is over.
    /// </summary>
    [TestMethod]
    public void SerialControllerRecovers()
    {
        MacBus bus = WithoutOverlay();
        bus.RunTo(1000);
        bus.Read(0x9F_FFF8, s_high, out _).WaitClocks.Should().Be(4);
        bus.RunTo(1008);
        bus.Read(0x9F_FFF8, s_high, out _).WaitClocks.Should().Be(18 + 4);
        bus.RunTo(1034 + 18);
        bus.Read(0x9F_FFF8, s_high, out _).WaitClocks.Should().Be(4);
    }

    /// <summary>
    ///  Interrupts: the SCSI controller's is level 1 while the VIA's PB6 is low, and only then.
    /// </summary>
    [TestMethod]
    public void ScsiInterruptIsMasked()
    {
        MacBus bus = WithoutOverlay();

        // A reset of the SCSI bus interrupts.
        WriteScsi(bus, 1, 0x80);
        (bus.Scsi?.InterruptRequest).Should().BeTrue();
        bus.InterruptLevel.Should().Be(0, "PB6 is an input, pulled up");
        MacBusTests.WriteByte(bus, ViaPortB, 0x70);
        MacBusTests.WriteByte(bus, ViaPortBDirection, 0x70);
        bus.InterruptLevel.Should().Be(0);
        MacBusTests.WriteByte(bus, ViaPortB, 0x30);
        bus.InterruptLevel.Should().Be(1);
        bus.InterruptSwitch = true;
        bus.InterruptLevel.Should().Be(5);
    }

    /// <summary>
    ///  A DMA access of the SCSI controller with no byte to move ends in a bus error after 265 ms, in which the board
    ///  runs on.
    /// </summary>
    [TestMethod]
    public void UnansweredDmaIsABusError()
    {
        MacintoshMachine machine = new(MacModel.MacSE, Pattern(), transceiver: new byte[1024]);
        machine.Bus.Read(0x40_0000, s_word, out _);
        machine.Bus.Read(ScsiDma, s_high, out _).Ending.Should().Be(BusEnding.BusError);
        machine.Bus.Write(ScsiDma, s_word, 0).Ending.Should().Be(BusEnding.BusError);
        machine.Bus.Read(Scsi, s_high, out _).Ending.Should().Be(BusEnding.Acknowledged);

        // The vectors of reset and the bus error, and MOVE.B $580200,D0.
        byte[] rom = Pattern();
        ((ReadOnlySpan<byte>)[0x00, 0x00, 0x10, 0x00, 0x00, 0x40, 0x00, 0x10, 0x00, 0x40, 0x00, 0x20]).CopyTo(rom);
        ((ReadOnlySpan<byte>)[0x10, 0x39, 0x00, 0x58, 0x02, 0x00]).CopyTo(rom.AsSpan(0x10));
        machine = new(MacModel.MacSE, rom, transceiver: new byte[1024]);
        machine.StepInstruction();
        machine.StepInstruction();
        machine.StepInstruction();
        double seconds = (double)machine.Clock / MacintoshMachine.ClocksPerSecond;
        seconds.Should().BeApproximately(0.265, 0.0001);
        machine.Bus.Video.Frames.Should().Be(15, "the screen goes on");
    }

    /// <summary>
    ///  The internal drive's enable goes to the upper drive while the VIA's PA4 is low, if the computer has it, and to
    ///  the lower one while it is high.
    /// </summary>
    [TestMethod]
    public void PortASelectsTheInternalDrive()
    {
        const uint EnableInternal = 0xDF_E1FF + (10 << 9);
        const uint MotorOn = 0xDF_E1FF + (9 << 9);
        MacBus bus = WithoutOverlay();
        MacDrives drives = bus.Drives;
        MacFloppyDrive upper = drives.Upper ?? throw new InvalidOperationException();
        MacBusTests.WriteByte(bus, ViaPortADirection, 0x10);
        MacBusTests.WriteByte(bus, ViaPortA, 0x10);
        bus.Read(EnableInternal & ~1u, s_low, out _);
        bus.Read(MotorOn & ~1u, s_low, out _);
        drives.IsEnabled(drives.Internal).Should().BeTrue();

        MacBusTests.WriteByte(bus, ViaPortA, 0x00);
        drives.IsEnabled(drives.Internal).Should().BeFalse();
        drives.IsEnabled(upper).Should().BeFalse("there is no upper drive");
        drives.Present.Should().Equal(drives.Internal);
        drives.HasUpper = true;
        drives.IsEnabled(upper).Should().BeTrue();
        drives.Present.Should().Equal(drives.Internal, upper);
        MacBusTests.WriteByte(bus, ViaPortA, 0x10);
        drives.IsEnabled(upper).Should().BeFalse();
        drives.IsEnabled(drives.Internal).Should().BeTrue();
    }

    /// <summary>
    ///  Only the Macintosh SE has a place for the upper drive.
    /// </summary>
    [TestMethod]
    public void OthersHaveNoUpperDrive()
    {
        MacintoshMachine plus = new(MacModel.MacPlus, new byte[MacModel.MacPlus.RomSize]);
        plus.Bus.Drives.Upper.Should().BeNull();
        Action none = () => plus.Bus.Drives.HasUpper = true;
        none.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  Other sizes of ROM and firmware are refused.
    /// </summary>
    [TestMethod]
    public void RomSizes()
    {
        Action rom = () => _ = new MacBus(MacModel.MacSE, new byte[0x2_0000], transceiver: new byte[1024]);
        rom.Should().Throw<ArgumentException>();
        Action transceiver = () => _ = new MacBus(MacModel.MacSE, Pattern());
        transceiver.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Apple's ROM starts the Finder of each System from its disk, with the screen that MAME's machine has.
    /// </summary>
    /// <param name="name">The disk's image.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("system-tools-2.0.img")]
    [DataRow("system-6.0.8-system-tools.img")]
    public void SystemDiskStartsTheFinder(string name)
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacSE);
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip(name));
        ShowsTheFinder(machine).Should().BeTrue();
    }

    /// <summary>
    ///  The Finder writes a new folder on the disk it was started from, through the IWM at the Macintosh SE's clock.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void FinderWritesTheDisk()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacSE);
        DiskCopyImage disk = MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img");
        disk.IsWriteProtected = false;
        machine.Bus.Drives.Internal.Insert(disk);
        ShowsTheFinder(machine).Should().BeTrue();
        int names = Names(disk);

        // Opens the disk, makes a folder, and ejects the disk, which writes what the System keeps in memory.
        foreach (char command in "ON")
        {
            machine.Bus.Keyboard.Type(MacKeyboard.CommandA + command - 'A').Should().BeTrue();
            machine.Run(10 * MacintoshMachine.ClocksPerSecond);
        }

        machine.Bus.Keyboard.Type(MacKeyboard.CommandA + 'E' - 'A').Should().BeTrue();
        machine.Run(20 * MacintoshMachine.ClocksPerSecond);
        Names(disk).Should().BeGreaterThan(names, "the catalog has the folder");
        machine.Bus.Drives.Internal.Medium.Should().BeNull();

        // The Finder's own text has the name too.
        static int Names(DiskCopyImage disk) => disk.Data.Count("Empty Folder"u8);
    }

    /// <summary>
    ///  Apple's ROM and System 6.0.8 take the keyboard and the mouse from the Apple Desktop Bus: the keys give the
    ///  characters they are typed by, Escape among them, and Control, which types nothing, is held.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void RomTakesTheKeyboardAndTheMouse()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacSE);
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip("system-6.0.8-utilities-1.img"));
        machine.RunTo(45 * MacintoshMachine.ClocksPerSecond);
        machine.Bus.Ram[KeyboardType].Should().Be(0x01, "the Apple Standard Keyboard");
        (MacKey Key, char Character)[] keys =
        [
            (MacKey.KeypadLeft, '\x1C'), (MacKey.KeypadRight, '\x1D'), (MacKey.KeypadUp, '\x1E'),
            (MacKey.KeypadDown, '\x1F'), (MacKey.KeypadPlus, '+'), (MacKey.KeypadMultiply, '*'),
            (MacKey.KeypadMinus, '-'), (MacKey.KeypadDivide, '/'), (MacKey.KeypadEquals, '='),
            (MacKey.KeypadPeriod, '.'), (MacKey.KeypadClear, '\x1B'), (MacKey.KeypadEnter, '\x03'),
            (MacKey.Keypad0, '0'), (MacKey.Keypad1, '1'), (MacKey.Keypad2, '2'), (MacKey.Keypad3, '3'),
            (MacKey.Keypad4, '4'), (MacKey.Keypad5, '5'), (MacKey.Keypad6, '6'), (MacKey.Keypad7, '7'),
            (MacKey.Keypad8, '8'), (MacKey.Keypad9, '9'), (MacKey.Escape, '\x1B'), (MacKey.Return, '\r'),
            (MacKey.Tab, '\t'), (MacKey.Backspace, '\b')
        ];

        foreach ((MacKey key, char character) in keys)
        {
            machine.Bus.Keyboard.Press(key);
            RunTenth(machine);
            ((char)machine.Bus.Ram[KeyLast + 1]).Should().Be(character, $"{key} types it");
            machine.Bus.Ram.Slice(KeyMap, 16).ToArray().Should().Contain(value => value != 0);
            machine.Bus.Keyboard.Release(key);
            RunTenth(machine);
            machine.Bus.Ram.Slice(KeyMap, 16).ToArray().Should().OnlyContain(value => value == 0);
        }

        // The system's key code for Control is $3B, bit 3 of the map's byte 7.
        machine.Bus.Keyboard.Press(MacKey.Control);
        RunTenth(machine);
        Convert.ToHexString(machine.Bus.Ram.Slice(KeyMap, 16)).Should().Be("00000000000000080000000000000000");
        machine.Bus.Keyboard.Release(MacKey.Control);
        RunTenth(machine);

        foreach (char character in "Az09`-=[]\\;',./~ {}|:\"<>?!@#$%^&*()_+")
        {
            machine.Bus.Keyboard.Type(character).Should().BeTrue();
            bool isTyped = false;
            for (int i = 0; i < 10; i++)
            {
                machine.Run(MacintoshMachine.ClocksPerSecond / 100);
                isTyped |= machine.Bus.Ram[KeyLast + 1] == character;
            }

            isTyped.Should().BeTrue($"{character} is typed");
        }

        MacDrivesTests.Point(machine, x: 300, y: 200);
        (machine.Bus.Ram[MouseButtonState] & 0x80).Should().NotBe(0);
        machine.Bus.Mouse.ButtonPressed = true;
        RunTenth(machine);
        (machine.Bus.Ram[MouseButtonState] & 0x80).Should().Be(0, "the button is down");
    }

    /// <summary>
    ///  Apple's ROM finds the three drives, and starts the Finder from the upper internal one.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void RomFindsTheThreeDrives()
    {
        const int DriveQueueHead = 0x30A;
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacSE);
        MacDrives drives = machine.Bus.Drives;
        drives.HasUpper = true;
        drives.HasExternal = true;
        drives.Upper?.Insert(MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img"));
        ShowsTheFinder(machine).Should().BeTrue();

        List<int> numbers = [];
        for (int element = Long(machine, DriveQueueHead); element != 0; element = Long(machine, element))
        {
            numbers.Add(machine.Bus.Ram[element + 7]);
        }

        numbers.Order().Should().Equal(1, 2, 3);
    }

    // The upper drive's takes 71 seconds, as the ROM tries the lower one first.
    private static bool ShowsTheFinder(MacintoshMachine machine) => MacDrivesTests.RunUntil(
        machine,
        () => MacintoshMachineTests.ScreenHash(machine) == Finder,
        seconds: 90);

    private static int Long(MacintoshMachine machine, int address) =>
        BinaryPrimitives.ReadInt32BigEndian(machine.Bus.Ram[address..]) & 0xFF_FFFF;

    private static void RunTenth(MacintoshMachine machine) => machine.Run(MacintoshMachine.ClocksPerSecond / 10);

    private static MacBus Create() => new(MacModel.MacSE, Pattern(), transceiver: new byte[1024]);

    private static MacBus WithoutOverlay()
    {
        MacBus bus = Create();
        ReadWord(bus, 0x40_0000);
        return bus;
    }

    private static byte[] Pattern()
    {
        byte[] rom = new byte[MacModel.MacSE.RomSize];
        for (int i = 0; i < rom.Length; i++) { rom[i] = (byte)i; }
        return rom;
    }

    private static int Wait(MacBus bus, uint address) => bus.Write(address, s_word, 0).WaitClocks;

    private static void WriteScsi(MacBus bus, uint register, byte value) =>
        MacBusTests.WriteByte(bus, Scsi + (register << 4) + 1, value);

    private static ushort ReadWord(MacBus bus, uint address)
    {
        bus.Read(address, s_word, out ushort value);
        return value;
    }
}
