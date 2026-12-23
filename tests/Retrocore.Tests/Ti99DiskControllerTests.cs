// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  TI's disk controller card (<see cref="Ti99DiskController"/>): its DSR ROM with the 1771's registers trapped at
///  <c>&gt;5FF0</c>, its CRU bits at <c>&gt;1100</c>, the motor keep-alive and the READY wait [4 §11-12], with a
///  made-up DSR ROM as no dumps are in the repository.
/// </summary>
[TestClass]
public class Ti99DiskControllerTests
{
    // The card's first CRU bit address (>1100 / 2).
    private const ushort Bit = Ti99DiskController.CruAddress >> 1;

    private static byte[] Rom()
    {
        byte[] rom = new byte[Ti99PeripheralCard.DsrSpace];
        for (int i = 0; i < rom.Length; i++)
        {
            rom[i] = (byte)(i * 7);
        }

        rom[0] = 0xAA;
        return rom;
    }

    // A single-sided disk whose sector n's bytes are n + their offset.
    private static FloppyDisk Disk()
    {
        byte[] image = new byte[92_160];
        for (int i = 0; i < image.Length; i++)
        {
            image[i] = (byte)((i / Ti99DiskFormat.SectorSize) + i);
        }

        return Ti99DiskFormat.Read(image);
    }

    // A register as the 1771 holds it: the complement of what the processor reads.
    private static byte Read(Ti99DiskController card, ushort address) =>
        (byte)~(card.ReadMemory(address) ?? throw new AssertFailedException($"Nothing answered >{address:X4}."));

    // DSR on, drive 1 selected and the motors started.
    private static Ti99DiskController Card(FloppyDisk? disk = null, int connected = Ti99DiskController.MaximumDrives)
    {
        Ti99DiskController card = new(Rom(), connected);
        card.Insert(0, disk);
        card.WriteCru(Bit, value: true);
        card.WriteCru(Bit + 4, value: true);
        card.WriteCru(Bit + 1, value: true);
        card.WriteCru(Bit + 1, value: false);
        return card;
    }

    /// <summary>
    ///  The ROM answers <c>&gt;4000</c>-<c>&gt;5FEF</c>; from <c>&gt;5FF0</c> the 1771 is read at even bytes to
    ///  <c>&gt;5FF6</c> and written at even bytes from <c>&gt;5FF8</c>, through inverted data lines, and the odd
    ///  bytes and the other half select nothing [4 §12.2.2, §12.2.4] (sheet 1, U24).
    /// </summary>
    [TestMethod]
    public void TheRomAndTheTrappedRegisters()
    {
        Ti99DiskController card = Card();
        byte[] rom = Rom();
        card.ReadMemory(0x4000).Should().Be(0xAA);
        card.ReadMemory(0x5FEF).Should().Be(rom[0x1FEF]);

        card.WriteMemory(0x5FFA, 0xF5);
        card.WriteMemory(0x5FFC, 0xFC);
        card.Controller.Track.Should().Be(0x0A, "the processor writes each register's complement");
        card.Controller.Sector.Should().Be(0x03);
        card.ReadMemory(0x5FF2).Should().Be(0xF5);
        card.ReadMemory(0x5FF4).Should().Be(0xFC);
        card.PeekMemory(0x5FF2).Should().Be(0xF5);

        card.ReadMemory(0x5FF3).Should().BeNull("A15 gates the 1771's read enable");
        card.ReadMemory(0x5FFA).Should().BeNull("a read in the write half enables nothing");
        card.WriteMemory(0x5FF2, 0x00);
        card.WriteMemory(0x5FFB, 0x00);
        card.Controller.Track.Should().Be(0x0A);

        card.WriteCru(Bit, value: false);
        card.ReadMemory(0x5FF2).Should().BeNull("the trap is in the DSR's space, paged out with it");
        card.WriteMemory(0x5FFA, 0x00);
        card.Controller.Track.Should().Be(0x0A);
    }

    /// <summary>
    ///  The CRU inputs: the drives connected read 0, the motor on reads 0, bits 5-6 are Vcc and 7 ground [4 §11.7.2];
    ///  the outputs select the drive and side [4 §11.7.1].
    /// </summary>
    [TestMethod]
    public void TheCruBits()
    {
        Ti99DiskController card = Card(connected: 2);

        card.ReadCru(Bit + 1).Should().BeFalse();
        card.ReadCru(Bit + 2).Should().BeFalse();
        card.ReadCru(Bit + 3).Should().BeTrue("drive 3 isn't connected");
        card.ReadCru(Bit + 4).Should().BeFalse("the motors are on");
        card.ReadCru(Bit + 5).Should().BeTrue();
        card.ReadCru(Bit + 6).Should().BeTrue();
        card.ReadCru(Bit + 7).Should().BeFalse();
        card.ReadCru(Bit + 8).Should().BeNull();

        Action fourth = () => card.Insert(3, disk: null);
        fourth.Should().Throw<ArgumentOutOfRangeException>("the card controls three drives");

        card.Controller.SelectedDrive.Should().Be(0);
        card.WriteCru(Bit + 4, value: false);
        card.WriteCru(Bit + 6, value: true);
        card.WriteCru(Bit + 7, value: true);
        card.Controller.SelectedDrive.Should().Be(2);
        card.Controller.Side.Should().Be(1);
        card.Outputs.Should().Be(0b1100_0001);
    }

    /// <summary>
    ///  The strobe keeps the motors on for 5 seconds of the 1771's 1 MHz clock, three of the processor's each
    ///  [4 §11.10-11.11]; RESET clears the outputs [4 §11.7].
    /// </summary>
    [TestMethod]
    public void TheKeepAliveRunsFiveSeconds()
    {
        Ti99DiskController card = Card();
        card.Advance((3L * Ti99DiskController.KeepAliveClocks) - 3);
        card.MotorOn.Should().BeTrue();
        card.Controller.MotorOn.Should().BeTrue();
        card.Advance(3);
        card.MotorOn.Should().BeFalse();
        card.Controller.MotorOn.Should().BeFalse();
        card.ReadCru(Bit + 4).Should().BeTrue();

        card.WriteCru(Bit + 1, value: true);
        card.MotorOn.Should().BeTrue();
        card.PowerOn();
        card.Outputs.Should().Be(0);
        card.IsDsrSelected.Should().BeFalse();
        card.MotorOn.Should().BeFalse();
        card.Controller.SelectedDrive.Should().Be(-1);
    }

    /// <summary>
    ///  A read sector with the wait enabled: each data read holds READY until the 1771's DRQ [4 §12.2.3] and gives
    ///  the byte's complement; the clocks held are taken once, and the card skips them as the console catches up.
    /// </summary>
    [TestMethod]
    public void ReadingASectorWaitsForEachByte()
    {
        FloppyDisk disk = Disk();
        Ti99DiskController card = Card(disk);
        card.WriteMemory(0x5FFA, 0xFF);                // track 0
        card.WriteMemory(0x5FFC, unchecked((byte)~3)); // sector 3
        card.WriteMemory(0x5FF8, unchecked((byte)~0x88));
        card.WriteCru(Bit + 2, value: true);

        byte first = Read(card, 0x5FF6);
        long waited = card.TakeReadyClocks();
        waited.Should().BePositive("the sector has to come around");
        card.TakeReadyClocks().Should().Be(0);

        byte[] data = new byte[Ti99DiskFormat.SectorSize];
        data[0] = first;
        for (int i = 1; i < data.Length; i++)
        {
            data[i] = Read(card, 0x5FF6);
        }

        data.Should().Equal(disk.Track(0, 0)[3].Data.ToArray());
        long total = waited + card.TakeReadyClocks();
        total.Should().BeGreaterThan(255L * 64 * 3 - 64 * 3, "a byte comes each 64 µs");

        card.WriteCru(Bit + 2, value: false);
        card.Advance(total);
        card.Advance(10_000);
        (Read(card, 0x5FF0) & 0x9D).Should().Be(0, "the read ended without errors or busy");

        // The keep-alive counted the wait once: 5 s from the strobe less the time run.
        card.Advance((3L * Ti99DiskController.KeepAliveClocks) - total - 10_000 - 3);
        card.MotorOn.Should().BeTrue();
        card.Advance(3);
        card.MotorOn.Should().BeFalse();
    }

    /// <summary>
    ///  With the wait off, or once the keep-alive has run out, an access holds nothing [4 §12.2.3].
    /// </summary>
    [TestMethod]
    public void NoWaitWithoutTheEnableOrTheKeepAlive()
    {
        Ti99DiskController card = Card(Disk());
        card.WriteMemory(0x5FF8, unchecked((byte)~0x88));
        card.ReadMemory(0x5FF6);
        card.TakeReadyClocks().Should().Be(0);

        card.WriteCru(Bit + 2, value: true);
        card.Advance(3L * Ti99DiskController.KeepAliveClocks);
        card.ReadMemory(0x5FF6);
        card.TakeReadyClocks().Should().Be(0);
    }

    /// <summary>
    ///  The console adds the clocks the I/O port held READY to the instruction's and runs the port for them all.
    /// </summary>
    [TestMethod]
    public void TheConsoleAddsThePortsReadyClocks()
    {
        byte[] rom = new byte[Ti99Bus.RomSize];
        rom[0] = 0x83;
        rom[3] = 0x10;
        rom[0x10] = 0xC0;
        rom[0x11] = 0x60;
        rom[0x12] = 0x40;
        rom[0x13] = 0x00; // MOV @>4000,R1
        Ti99Machine machine = new(new Ti99Roms(rom, new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size]));
        Ti99RecordingPort port = new();
        machine.Console.Bus.IoPort = port;
        machine.StepInstruction();

        ulong before = machine.Console.Processor.Clocks;
        long advanced = port.Advanced;
        port.ReadyClocks = 1_000;
        machine.StepInstruction();
        ulong clocks = machine.Console.Processor.Clocks - before;

        clocks.Should().BeGreaterThan(1_000);
        (port.Advanced - advanced).Should().Be((long)clocks);
    }
}
