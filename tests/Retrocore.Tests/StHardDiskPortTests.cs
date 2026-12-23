// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST's hard disk port: its command handshake, the DMA chip's transfers, and TOS starting from a disk.
/// </summary>
[TestClass]
public sealed class StHardDiskPortTests
{
    private const uint Data = 0xFF_8604;
    private const uint Mode = 0xFF_8606;
    private const uint Lines = 0xFF_FA01;
    private const int DiskLine = 0x20;

    // The mode for a command's first byte, and for the others and the status, with a transfer to memory or to the disk.
    private const int First = 0x88;
    private const int Others = 0x8A;
    private const int ToDisk = 0x100;
    private const int Buffer = 0x2000;

    /// <summary>
    ///  Each byte of a command but the last pulls the interrupt line low, and then the status does until it is read.
    /// </summary>
    [TestMethod]
    public void CommandHandshake()
    {
        AcsiHostAdapter adapter = new(3, new(0, new MemoryBlockDevice(new byte[4 * 512], isReadOnly: false)));
        adapter.Write(0x60, isFirst: true);
        for (int i = 1; i < 6; i++)
        {
            adapter.InterruptRequest.Should().BeTrue();
            adapter.Read().Should().BeNull("there is no status yet");
            adapter.Write(0, isFirst: false);
        }

        adapter.InterruptRequest.Should().BeTrue();
        adapter.DataRequest.Should().BeFalse();
        adapter.Peek().Should().Be(0);
        adapter.Read().Should().Be(0);
        adapter.InterruptRequest.Should().BeFalse();
        adapter.Read().Should().BeNull("the status has been read");
        adapter.Write(0, isFirst: false);
        adapter.InterruptRequest.Should().BeFalse("no command has started");
    }

    /// <summary>
    ///  A disk answers its own number alone, and not without its blocks.
    /// </summary>
    [TestMethod]
    public void OnlyItsNumberAnswers()
    {
        ScsiHardDisk disk = new(0, new MemoryBlockDevice(new byte[512], isReadOnly: false));
        AcsiHostAdapter adapter = new(3, disk);
        adapter.Write(0x40, isFirst: true);
        adapter.InterruptRequest.Should().BeFalse();
        adapter.Write(0x60, isFirst: true);
        adapter.InterruptRequest.Should().BeTrue();
        adapter.Write(0x80, isFirst: true);
        adapter.InterruptRequest.Should().BeFalse("another is selected");
        adapter.Write(0x60, isFirst: true);
        disk.Blocks = null;
        for (int i = 1; i < 6; i++) { adapter.Write(0, isFirst: false); }
        adapter.InterruptRequest.Should().BeFalse("the disk is gone");
        adapter.Read().Should().BeNull();
        adapter.Write(0x60, isFirst: true);
        adapter.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  A command that is cut off, by the reset line or another command, leaves the disk ready for the next.
    /// </summary>
    /// <param name="isReset">Whether the reset line cuts it off.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CutOffCommandIsForgotten(bool isReset)
    {
        byte[] image = new byte[2 * 512];
        image[512] = 0xA5;
        AcsiHostAdapter adapter = new(0, new(0, new MemoryBlockDevice(image, isReadOnly: false)));
        Send(0x08, 0, 0, 0, 1, 0);
        adapter.ReadData().Should().Be(0);
        if (isReset)
        {
            adapter.Reset();
            adapter.DataRequest.Should().BeFalse();
        }

        Send(0x08, 0, 0, 1, 1, 0);
        adapter.DataRequest.Should().BeTrue();
        adapter.InterruptRequest.Should().BeFalse();
        adapter.ReadData().Should().Be(0xA5);
        for (int i = 1; i < 512; i++) { adapter.ReadData(); }
        adapter.DataRequest.Should().BeFalse();
        adapter.Read().Should().Be(0);

        void Send(params ReadOnlySpan<byte> command)
        {
            for (int i = 0; i < command.Length; i++) { adapter.Write(command[i], isFirst: i == 0); }
        }
    }

    /// <summary>
    ///  Sectors go to memory and back through the DMA chip, a byte in 8 clocks, with the interrupt line low at the end.
    /// </summary>
    [TestMethod]
    public void SectorsMoveThroughTheDmaChip()
    {
        byte[] image = [.. Enumerable.Range(0, 8 * 512).Select(i => (byte)(i ^ (i >> 8)))];
        StBus bus = Board(image);
        SetAddress(bus);
        StartTransfer(bus, sectors: 2, toDisk: false);
        ulong start = Clock(bus);
        Send(bus, 0x08, 0, 0, 3, 2, 0);
        bus.ReadWord(Mode).Should().Be(0xFF07, "sectors are left and the disk requests");
        RunUntilInterrupt(bus);
        (Clock(bus) - start).Should().BeInRange(1024 * 8, (1024 * 8) + 100);
        Status(bus).Should().Be(0);
        Interrupts(bus).Should().BeFalse();
        bus.ReadWord(Mode).Should().Be(0xFF01);
        bus.MemoryController.Ram.Slice(Buffer, 1024).SequenceEqual(image.AsSpan(3 * 512, 1024)).Should().BeTrue();

        // The same bytes to block 6, which the disk's last block follows.
        SetAddress(bus);
        StartTransfer(bus, sectors: 2, toDisk: true);
        Send(bus, 0x0A, 0, 0, 6, 2, 0);
        RunUntilInterrupt(bus);
        Status(bus).Should().Be(0);
        byte[] block = new byte[512];
        bus.HardDisks[0].Disk?.ReadBlock(7, block);
        block.Should().Equal(image.AsSpan(4 * 512, 512).ToArray());
        bus.HardDisks[0].LastBlock.Should().Be(7);
        bus.HardDisks[0].Activity.Should().Be(DeviceActivity.Writing);
    }

    /// <summary>
    ///  A block past the end gives the error status, and Request Sense then says which.
    /// </summary>
    [TestMethod]
    public void ErrorsHaveSense()
    {
        StBus bus = Board(new byte[8 * 512]);
        SetAddress(bus);
        StartTransfer(bus, sectors: 1, toDisk: false);
        Send(bus, 0x08, 0, 0, 8, 1, 0);
        RunUntilInterrupt(bus);
        Status(bus).Should().Be(2);

        // 16 bytes, as the DMA chip moves no fewer to memory.
        SetAddress(bus);
        StartTransfer(bus, sectors: 1, toDisk: false);
        Send(bus, 0x03, 0, 0, 0, 16, 0);
        RunUntilInterrupt(bus);
        Status(bus).Should().Be(0);
        bus.MemoryController.Ram.Slice(Buffer, 7).ToArray().Should().Equal(0xF0, 0, 5, 0, 0, 0, 8);
    }

    /// <summary>
    ///  A disk that is taking a command takes its bytes whatever A1 is, as TOS 1.00 needs, and no other disk does.
    /// </summary>
    [TestMethod]
    public void CommandUnderWayIgnoresTheAddressLine()
    {
        StBus bus = StBoard.Create();
        bus.SetHardDiskCount(2);
        foreach (ScsiHardDiskSlot disk in bus.HardDisks) { disk.Insert(new(new byte[512], isReadOnly: false)); }
        bus.WriteWord(Mode, First);
        foreach (int value in (ReadOnlySpan<int>)[0x20, 0, 0, 0, 0, 0]) { bus.WriteWord(Data, value); }
        Interrupts(bus).Should().BeTrue();
        Status(bus).Should().Be(0);
        Interrupts(bus).Should().BeFalse("disk 0 took none of it");
    }

    /// <summary>
    ///  With no disk nothing answers, and the port reads as 1s.
    /// </summary>
    [TestMethod]
    public void EmptyPortIsSilent()
    {
        StBus bus = StBoard.Create();
        bus.WriteWord(Mode, First);
        bus.WriteWord(Data, 0);
        Interrupts(bus).Should().BeFalse();
        bus.ReadWord(Data).Should().Be(0xFFFF);
    }

    /// <summary>
    ///  The port takes eight disks, each with its number's device id.
    /// </summary>
    [TestMethod]
    public void PortTakesEightDisks()
    {
        StBus bus = StBoard.Create();
        bus.HardDisks.Should().ContainSingle();
        bus.SetHardDiskCount(StBus.MostHardDisks);
        bus.HardDisks.Select(disk => disk.Id).Should().Equal(Enumerable.Range(0, 8).Select(number => $"acsi{number}"));
        bus.HardDisks[7].Insert(new(new byte[512], isReadOnly: false));
        Send(bus, 0xE0, 0, 0, 0, 0, 0);
        RunUntilInterrupt(bus);
        Status(bus).Should().Be(0);
        bus.SetHardDiskCount(2);
        bus.WriteWord(Mode, First);
        bus.WriteWord(Data, 0xE0);
        Interrupts(bus).Should().BeFalse("its place is gone");
        ((Action)(() => bus.SetHardDiskCount(9))).Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  TOS runs the first block of a disk whose words add up to $1234, as it starts Atari's driver.
    /// </summary>
    /// <param name="rom">TOS's dump.</param>
    [TestMethod]
    [DataRow("tos100.bin")]
    [DataRow("tos102.bin")]
    [DataRow("tos104.bin")]
    public void TosRunsTheFirstBlock(string rom)
    {
        const int Marker = 0x3F8;
        StMachine machine = StRoms.LoadMachineOrSkip(rom, StMonitor.Color);
        byte[] image = new byte[64 * 512];

        // move.l #"DISK",Marker.w and rts, and a last word for the sum.
        ushort[] program = [0x21FC, 0x4449, 0x534B, Marker, 0x4E75];
        ushort sum = 0;
        for (int i = 0; i < program.Length; i++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(i * 2), program[i]);
            sum += program[i];
        }

        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(510), (ushort)(0x1234 - sum));
        machine.Bus.HardDisks[0].Insert(new(image, isReadOnly: false));
        machine.Drives[0].Insert(StBoard.Disk(StBoard.FormattedImage()), "", "");
        machine.RunTo(4 * StMachine.ClocksPerSecond);
        machine.Bus.MemoryController.Ram.Slice(Marker, 4).SequenceEqual("DISK"u8).Should().BeTrue();
    }

    /// <summary>
    ///  TOS starts Atari's driver from a hard disk that Atari's utilities made in this machine. The driver finds its
    ///  four partitions, and the desktop makes a folder on the first.
    /// </summary>
    /// <param name="rom">TOS's dump.</param>
    [TestMethod]
    [DataRow("tos100.bin")]
    [DataRow("tos102.bin")]
    [DataRow("tos104.bin")]
    [DataRow("tos206.bin")]
    public void TosStartsAtarisDriver(string rom)
    {
        const int DriveBits = 0x4C2;
        StModel model = rom == "tos206.bin" ? StModel.MegaSte : StModel.St;
        StMachine machine = StRoms.LoadMachineOrSkip(rom, StMonitor.Color, model: model);
        MemoryBlockDevice disk = new(StRoms.LoadHardDiskOrSkip(), isReadOnly: false);
        machine.Bus.HardDisks[0].Insert(disk);
        machine.Drives[0].Insert(StBoard.Disk(StBoard.FormattedImage()), "", "");
        if (model.IsAccelerated)
        {
            // TOS 2 waits 80 seconds for the disk, however soon it answers, unless a key is pressed.
            Run(3);
            machine.Bus.Keyboard.Type(' ');
        }

        Run(9);
        machine.Bus.MemoryController.Ram[DriveBits + 3].Should().Be(0x3F, "drives C to F are there");
        if (rom != "tos104.bin") { return; }

        // From the middle of the screen to drive C's icon, for a double click, and to New Folder in the File menu.
        StKeyboard keyboard = machine.Bus.Keyboard;
        keyboard.MoveMouse(-45, -70);
        Run(0.5);
        Click();
        Click();
        Run(3);
        keyboard.MoveMouse(-28, -26);
        Run(0.5);
        keyboard.MoveMouse(5, 35);
        Run(0.5);
        Click();
        Run(1);
        foreach (char letter in "Stuff\r") { keyboard.Type(letter).Should().BeTrue(); }
        Run(3);

        // The first partition starts at block 2: a boot sector, two file tables and the root directory.
        byte[] blocks = new byte[128 * 512];
        for (uint i = 0; i < 128; i++) { disk.ReadBlock(i, blocks.AsSpan((int)i * 512, 512)); }
        blocks.AsSpan().IndexOf("SHDRIVERSYS"u8).Should().BePositive();
        blocks.AsSpan().IndexOf("STUFF      \x10"u8).Should().BePositive();

        void Run(double seconds) => machine.Run((ulong)(seconds * StMachine.ClocksPerSecond));

        void Click()
        {
            keyboard.SetMouseButtons(left: true, right: false);
            Run(0.05);
            keyboard.SetMouseButtons(left: false, right: false);
            Run(0.1);
        }
    }

    private static StBus Board(byte[] image)
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(0xFF_8001, 0x5);
        bus.HardDisks[0].Insert(new(image, isReadOnly: false));
        return bus;
    }

    private static ulong Clock(StBus bus) => bus.Glue.NextSlot;

    private static void SetAddress(StBus bus)
    {
        bus.WriteByte(0xFF_860D, Buffer & 0xFF);
        bus.WriteByte(0xFF_860B, (Buffer >> 8) & 0xFF);
        bus.WriteByte(0xFF_8609, Buffer >> 16);
    }

    // Clears the chip with the direction bit, and gives it the count of sectors.
    private static void StartTransfer(StBus bus, int sectors, bool toDisk)
    {
        int direction = toDisk ? ToDisk : 0;
        bus.WriteWord(Mode, 0x90 | (direction ^ ToDisk));
        bus.WriteWord(Mode, 0x90 | direction);
        bus.WriteWord(Data, sectors);
        bus.WriteWord(Mode, First | direction);
    }

    // Sends a command as Atari's driver does, waiting for the line after each byte, and starts the DMA with the last.
    private static void Send(StBus bus, params ReadOnlySpan<byte> command)
    {
        int direction = bus.Dma.Mode & ToDisk;
        bus.WriteWord(Mode, First | direction);
        for (int i = 0; i < command.Length; i++)
        {
            bus.WriteWord(Data, command[i]);
            bus.WriteWord(Mode, i == command.Length - 1 ? direction : Others | direction);
            if (i < command.Length - 1) { Interrupts(bus).Should().BeTrue(); }
        }
    }

    private static bool Interrupts(StBus bus)
    {
        bus.RunTo(Clock(bus));
        return (bus.ReadByte(Lines) & DiskLine) == 0;
    }

    private static void RunUntilInterrupt(StBus bus)
    {
        for (int i = 0; i < 20_000 && !Interrupts(bus); i++) { }
        Interrupts(bus).Should().BeTrue();
    }

    private static int Status(StBus bus)
    {
        bus.WriteWord(Mode, Others | (bus.Dma.Mode & ToDisk));
        return bus.ReadWord(Data) & 0xFF;
    }
}
