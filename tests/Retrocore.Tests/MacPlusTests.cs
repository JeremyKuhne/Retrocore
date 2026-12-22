// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh Plus: what its board has that the 512K's doesn't, and Apple's ROM and System disks on it.
/// </summary>
[TestClass]
public class MacPlusTests
{
    private const uint Scsi = 0x58_0000;
    private const uint ScsiDma = 0x58_0200;
    private const uint ViaPortADirection = 0xEF_E1FE + (3 << 9);
    private const uint ViaPortA = 0xEF_E1FE + (15 << 9);

    // The ROM's globals.
    private const int MemTop = 0x108;
    private const int ScreenBase = 0x824;
    private const int HardwareFlags = 0xB22;

    // The Finder of System 1.1 with its disk's icon, and that of 4.1 and 6.0.8 with theirs: MAME's screens.
    private const string Finder11 = "6f0396bbaa87018574af4832fddb43b09519fddeb5184f2b83fb925bac8bbc03";
    private const string FinderFromHardDisk = "d941e47fe50f7ab4b4f946a2f728b5fe12f23376ec38fd36dba5ee95f52c3776";
    private const string Finder41 = "7ae10e279496e38bf73f348c1aa04997d43afb9512f0f427057d96738c47eb54";

    private static readonly M68000BusAccess s_word =
        new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);

    /// <summary>
    ///  Each part's block with the overlay off, at its ends. The ROM's chips are enabled only where A17 is 0.
    /// </summary>
    /// <param name="first">The first address.</param>
    /// <param name="last">The last address.</param>
    /// <param name="area">What answers both.</param>
    [TestMethod]
    [DataRow(0x00_0000u, 0x3F_FFFFu, MacMemoryArea.Ram)]
    [DataRow(0x40_0000u, 0x41_FFFFu, MacMemoryArea.Rom)]
    [DataRow(0x42_0000u, 0x43_FFFFu, MacMemoryArea.None)]
    [DataRow(0x44_0000u, 0x45_FFFFu, MacMemoryArea.Rom)]
    [DataRow(0x4E_0000u, 0x57_FFFFu, MacMemoryArea.None)]
    [DataRow(0x58_0000u, 0x5F_FFFFu, MacMemoryArea.Scsi)]
    [DataRow(0x60_0000u, 0x7F_FFFFu, MacMemoryArea.None)]
    [DataRow(0x80_0000u, 0xBF_FFFFu, MacMemoryArea.Scc)]
    [DataRow(0xC0_0000u, 0xDF_FFFFu, MacMemoryArea.Iwm)]
    [DataRow(0xE0_0000u, 0xEF_FFFFu, MacMemoryArea.Via)]
    [DataRow(0xF0_0000u, 0xF7_FFFFu, MacMemoryArea.Phase)]
    public void Decoding(uint first, uint last, MacMemoryArea area)
    {
        MacBus bus = MacBusTests.WithoutOverlay(MacModel.MacPlus);
        bus.Area(first).Should().Be(area);
        bus.Area(last).Should().Be(area);
    }

    /// <summary>
    ///  At reset the ROM is at 0 and memory from <c>$600000</c>, as on the 512K, and the SCSI controller is where it
    ///  always is.
    /// </summary>
    [TestMethod]
    public void OverlayPutsTheRomAtZero()
    {
        MacBus bus = new(MacModel.MacPlus, new byte[MacModel.MacPlus.RomSize]);
        bus.Area(0).Should().Be(MacMemoryArea.Rom);
        bus.Area(0x02_0000).Should().Be(MacMemoryArea.None);
        bus.Area(0x60_0000).Should().Be(MacMemoryArea.Ram);
        bus.Area(0x7F_FFFF).Should().Be(MacMemoryArea.Ram);
        bus.Area(Scsi).Should().Be(MacMemoryArea.Scsi);
    }

    /// <summary>
    ///  Memory of 1, 2 or 4 MB repeats through its 4 MB, and other sizes and ROMs are refused.
    /// </summary>
    /// <param name="megabytes">The memory's size.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(4)]
    public void MemorySizes(int megabytes)
    {
        const uint Megabyte = 0x10_0000;
        byte[] rom = new byte[MacModel.MacPlus.RomSize];
        MacBus bus = new(MacModel.MacPlus, rom, megabytes * (int)Megabyte);
        MacBusTests.WriteByte(bus, ViaPortADirection, 0x10);
        MacBusTests.WriteByte(bus, ViaPortA, 0x00);
        for (uint i = 0; i < 4; i++) { bus.Write(i * Megabyte, s_word, (ushort)i); }
        bus.Ram.Length.Should().Be(megabytes * (int)Megabyte);
        for (uint i = 0; i < 4; i++)
        {
            bus.Read(i * Megabyte, s_word, out ushort value);
            value.Should().Be((ushort)(4 - megabytes + (i % megabytes)));
        }

        Action odd = () => _ = new MacBus(MacModel.MacPlus, rom, 3 * (int)Megabyte);
        odd.Should().Throw<ArgumentOutOfRangeException>();
        Action small = () => _ = new MacBus(MacModel.Mac512K, new byte[0x1_0000], (int)Megabyte);
        small.Should().Throw<ArgumentOutOfRangeException>();
        Action wrongRom = () => _ = new MacBus(MacModel.MacPlus, new byte[0x1_0000]);
        wrongRom.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  With 2.5 MB, the last half a megabyte repeats through the second 2 MB, and the screen is at its end, where
    ///  <em>Inside Macintosh</em> IV has it.
    /// </summary>
    [TestMethod]
    public void TwoAndAHalfMegabytes()
    {
        MacBus bus = new(MacModel.MacPlus, new byte[MacModel.MacPlus.RomSize], 0x28_0000);
        MacBusTests.WriteByte(bus, ViaPortADirection, 0x10);
        MacBusTests.WriteByte(bus, ViaPortA, 0x00);
        bus.Video.ScreenAddress.Should().Be(0x27_A700);
        for (uint address = 0; address < 0x28_0000; address += 0x8_0000)
        {
            bus.Write(address + 0x1234, s_word, (ushort)(address >> 16));
        }

        for (uint address = 0; address < 0x40_0000; address += 0x8_0000)
        {
            bus.Read(address + 0x1234, s_word, out ushort value);
            value.Should().Be((ushort)(Math.Min(address, 0x20_0000) >> 16));
            bus.Peek(address + 0x1235).Should().Be((byte)value);
        }

        bus.Peek(0x3F_FFFF).Should().Be(bus.Ram[0x27_FFFF]);
    }

    /// <summary>
    ///  The SCSI controller's registers are read at even addresses and written at odd ones, by A4-A6, and an access
    ///  with A9 moves a DMA transfer's byte. Its cycles end with DTACK, as the ROM's do.
    /// </summary>
    [TestMethod]
    public void ScsiRegistersByAddress()
    {
        MacBus bus = MacBusTests.WithoutOverlay(MacModel.MacPlus);
        MacBusTests.WithoutOverlay(MacModel.Mac512K).Scsi.Should().BeNull();

        MacBusTests.WriteByte(bus, Scsi + 0x21, 0x10);
        Read(bus, Scsi + 0x20).Should().Be(0x10, "the mode register");
        Read(bus, Scsi + 0x7_FDA0).Should().Be(0x10, "the other address lines aren't decoded");
        MacBusTests.WriteByte(bus, Scsi + 0x20, 0x00);
        Read(bus, Scsi + 0x20).Should().Be(0x10, "a write to an even address has the other strobe");
        bus.Peek(Scsi + 0x20).Should().Be(0x10);
        bus.Peek(Scsi + 0x21).Should().Be(0xFF);
        BusResponse response = bus.Read(Scsi + 0x20, s_word, out ushort word);
        response.Ending.Should().Be(BusEnding.Acknowledged);
        response.WaitClocks.Should().Be(bus.Read(0x40_0000, s_word, out _).WaitClocks);
        word.Should().Be(0x10FF);

        bus.Reset();
        Read(bus, Scsi + 0x20).Should().Be(0, "the reset switch reaches the chip");
    }

    /// <summary>
    ///  A program reads a disk's block through the bus, its bytes by pseudo-DMA: polling the controller's DMA request,
    ///  and reading with DACK.
    /// </summary>
    [TestMethod]
    public void PseudoDmaReadsABlock()
    {
        MacBus bus = MacBusTests.WithoutOverlay(MacModel.MacPlus);
        byte[] data = new byte[1024];
        for (int i = 0; i < data.Length; i++) { data[i] = (byte)(i * 7); }
        bus.HardDisks[0].Insert(new MemoryBlockDevice(data));

        Write(bus, 0, 0x01);
        Write(bus, 1, 0x05);
        (Read(bus, Scsi + 0x40) & 0x40).Should().Be(0x40, "the disk answers");
        Write(bus, 1, 0);
        Write(bus, 3, 2);
        foreach (byte value in (ReadOnlySpan<byte>)[0x08, 0, 0, 1, 1, 0])
        {
            Write(bus, 0, value);
            Write(bus, 1, 0x01);
            Write(bus, 1, 0x11);
            Write(bus, 1, 0);
        }

        Write(bus, 3, 1);
        Write(bus, 2, 0x02);
        Write(bus, 7, 0);
        byte[] block = new byte[512];
        for (int i = 0; i < block.Length; i++)
        {
            (Read(bus, Scsi + 0x50) & 0x40).Should().Be(0x40);
            bus.Peek(ScsiDma).Should().Be(data[512 + i], "DACK reads the input data, whatever the register");
            block[i] = Read(bus, ScsiDma + 0x60);
        }

        block.Should().Equal(data[512..]);
    }

    /// <summary>
    ///  The drives take 400K and 800K disks, and make blanks of both.
    /// </summary>
    [TestMethod]
    public void DrivesTakeBothSizes()
    {
        MacintoshMachine machine = new(MacModel.MacPlus, new byte[MacModel.MacPlus.RomSize]);
        MacFloppyDrive drive = machine.Bus.Drives.Internal;
        drive.Info.Sides.Should().Be(2);
        drive.Info.Blanks.Select(blank => blank.Id).Should().Equal("800K", "400K");
        foreach ((string kind, int sides) in new[] { ("800K", 2), ("400K", 1) })
        {
            DiskCopyImage disk = (DiskCopyImage)drive.CreateBlank(kind, size: null);
            disk.Sides.Should().Be(sides);
            drive.Insert(disk);
            drive.Medium.Should().BeSameAs(disk);
        }
    }

    /// <summary>
    ///  Apple's ROM starts the Finder of each System from its disk, 400K or 800K, with the screen that MAME's machine
    ///  has.
    /// </summary>
    /// <param name="name">The disk's image.</param>
    /// <param name="screen">The screen's hash.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("system-1.1.img", Finder11)]
    [DataRow("system-tools-2.0.img", Finder41)]
    [DataRow("system-6.0.8-system-tools.img", Finder41)]
    public void SystemDiskStartsTheFinder(string name, string screen)
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip(name));
        ShowsWithinAMinute(machine, screen).Should().BeTrue();
    }

    /// <summary>
    ///  Apple's ROM finds 2.5 MB of memory, and starts the Finder with its screen at the end.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void RomFindsTwoAndAHalfMegabytes()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus, 0x28_0000);
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img"));
        ShowsWithinAMinute(machine, Finder41).Should().BeTrue();
        BinaryPrimitives.ReadUInt32BigEndian(machine.Bus.Ram[MemTop..]).Should().Be(0x28_0000);
        BinaryPrimitives.ReadUInt32BigEndian(machine.Bus.Ram[ScreenBase..]).Should().Be(0x27_A700);
    }

    /// <summary>
    ///  The 512K enhanced, the 512K's board with the Plus's ROM, starts the Finder from an 800K disk, with the screen
    ///  that MAME's machine has, and the ROM finds that it has no SCSI controller, the ROM repeating at <c>$420000</c>.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void EnhancedStartsTheFinder()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.Mac512KEnhanced);
        machine.Bus.Scsi.Should().BeNull();
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img"));
        ShowsWithinAMinute(machine, Finder41).Should().BeTrue();
        machine.Bus.Area(0x42_0000).Should().Be(MacMemoryArea.Rom);
        (machine.Bus.Ram[HardwareFlags] & 0x80).Should().Be(0, "it has no SCSI port");
        machine.Bus.RealTimeClock.Ram.Length.Should().Be(256);
    }

    /// <summary>
    ///  The ROM takes parameter memory that is valid, and keeps what it holds: here the speaker's volume.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void RomKeepsParameterMemory()
    {
        const int Copy = 0x1F8;
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        Seconds(machine, 15);
        byte[] memory = machine.Bus.RealTimeClock.Ram.ToArray();
        memory[0x10].Should().Be(0xA8, "the ROM writes its defaults and their mark");
        machine.Bus.Ram.Slice(Copy, 16).ToArray().Should().Equal(memory[0x10..0x20]);
        machine.Bus.Ram.Slice(Copy + 16, 4).ToArray().Should().Equal(memory[0x08..0x0C]);

        memory[0x08] ^= 0x07;
        machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        memory.CopyTo(machine.Bus.RealTimeClock.Ram);
        Seconds(machine, 15);
        machine.Bus.Ram[Copy + 16].Should().Be(memory[0x08]);
        machine.Bus.RealTimeClock.Ram.ToArray().Should().Equal(memory);
    }

    /// <summary>
    ///  Apple's HD SC Setup initializes a disk on the SCSI port and puts its driver there, the Finder copies the System
    ///  Folder to it, and Apple's ROM then starts the Finder from it, with no floppy disk, on the Plus and on the
    ///  Macintosh SE.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void SetUpHardDiskStartsTheFinder()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        MemoryBlockDevice blocks = new(new byte[4 * 1024 * 1024], isReadOnly: false);
        machine.Bus.HardDisks[0].Insert(blocks);
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip("system-6.0.8-utilities-1.img"));
        Seconds(machine, 45);

        // Opens the disk, then Apple HD SC Setup, and initializes the disk: Initialize, Init, a name, OK and Quit.
        Click(machine, x: 471, y: 45, count: 2);
        Seconds(machine, 8);
        Click(machine, x: 197, y: 90, count: 2);
        Seconds(machine, 25);
        Click(machine, x: 180, y: 121);
        Seconds(machine, 3);
        Click(machine, x: 366, y: 195);
        Seconds(machine, 40);
        foreach (char character in "HD") { machine.Bus.Keyboard.Type(character).Should().BeTrue(); }
        Seconds(machine, 1);
        Click(machine, x: 199, y: 182);
        Seconds(machine, 30);
        Click(machine, x: 180, y: 222);
        Seconds(machine, 20);

        // Drags the System Folder to the disk's icon.
        MacDrivesTests.Point(machine, x: 69, y: 95);
        machine.Bus.Mouse.ButtonPressed = true;
        Seconds(machine, 1);
        MacDrivesTests.Point(machine, x: 471, y: 110);
        machine.Bus.Mouse.ButtonPressed = false;
        Seconds(machine, 90);

        // HD SC Setup's partitions hold the volume, with what the Finder copied.
        byte[] image = new byte[(int)blocks.BlockCount * 512];
        for (uint block = 0; block < blocks.BlockCount; block++)
        {
            blocks.ReadBlock(block, image.AsSpan((int)block * 512, 512));
        }

        MediaReading reading = MediaRecognizer.Read(image, "hda").Should().ContainSingle().Which;
        IMediaVolume volume = reading.Volumes.Should().ContainSingle().Which;
        volume.Name.Should().Be("HD");
        volume.Problems.Should().BeEmpty();
        volume.List("System Folder").Should().Contain(file => file.Name == "Finder")
            .Which.Problem.Should().BeNull();

        machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        machine.Bus.HardDisks[0].Insert(blocks);
        ShowsWithinAMinute(machine, FinderFromHardDisk).Should().BeTrue();

        // The Macintosh SE's ROM reads the disk in transfers its gate array holds until each byte is there.
        machine = MacRoms.LoadMachineOrSkip(MacModel.MacSE);
        machine.Bus.HardDisks[0].Insert(blocks);
        ShowsWithinAMinute(machine, FinderFromHardDisk).Should().BeTrue();
    }

    private static bool ShowsWithinAMinute(MacintoshMachine machine, string screen) =>
        MacDrivesTests.RunUntil(machine, () => MacintoshMachineTests.ScreenHash(machine) == screen, seconds: 60);

    private static void Seconds(MacintoshMachine machine, int seconds) =>
        machine.Run((ulong)seconds * MacintoshMachine.ClocksPerSecond);

    private static void Click(MacintoshMachine machine, int x, int y, int count = 1)
    {
        MacDrivesTests.Point(machine, x, y);
        for (int i = 0; i < count; i++)
        {
            machine.Bus.Mouse.ButtonPressed = true;
            machine.Run(MacintoshMachine.ClocksPerSecond / 15);
            machine.Bus.Mouse.ButtonPressed = false;
            machine.Run(MacintoshMachine.ClocksPerSecond / 10);
        }
    }

    private static byte Read(MacBus bus, uint address)
    {
        bus.Read(address & ~1u, M68000BusAccess.ForByte(M68000FunctionCode.SupervisorData, address), out ushort value);
        return (byte)((address & 1) == 0 ? value >> 8 : value);
    }

    // Writes a register of the SCSI controller.
    private static void Write(MacBus bus, uint register, byte value) =>
        MacBusTests.WriteByte(bus, Scsi + 1 + (register << 4), value);
}
