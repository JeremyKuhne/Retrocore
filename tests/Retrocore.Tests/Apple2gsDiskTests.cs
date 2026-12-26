// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's disk port with 5.25-inch and 3.5-inch drives, through its registers and from Apple's firmware.
/// </summary>
[TestClass]
public class Apple2gsDiskTests
{
    private static byte Read(Apple2gsMachine machine, uint address)
    {
        machine.Bus.Read(address, Cpu.W65C816.W65C816BusAccess.Data, out byte value);
        return value;
    }

    private static void Write(Apple2gsMachine machine, uint address, byte value) =>
        machine.Bus.Write(address, Cpu.W65C816.W65C816BusAccess.Data, value);

    // Runs a program from a ROM, at $FE00, until it loops at $FFF0.
    private static Apple2gsMachine Run(WozDisk disk, params byte[] program)
    {
        byte[] rom = new byte[0x2_0000];
        program.CopyTo(rom.AsSpan(0x1_FE00));
        ((ReadOnlySpan<byte>)[0x4C, 0xF0, 0xFF]).CopyTo(rom.AsSpan(0x1_FFF0));
        rom[0x1_FFFC] = 0x00;
        rom[0x1_FFFD] = 0xFE;
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, rom);
        machine.Bus.MegaII.Disks.Mount525(drive: 1, disk);
        for (int i = 0; machine.Processor.Registers.ProgramCounter != 0xFFF0; i++)
        {
            i.Should().BeLessThan(5_000_000, "the program ends");
            machine.StepCycle();
        }

        return machine;
    }

    /// <summary>
    ///  A drive steps by its phases, only while it is enabled, and shows its disk's write protection.
    /// </summary>
    [TestMethod]
    public void DrivesStepWhileEnabled()
    {
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, new byte[0x2_0000]);
        DiskPort disks = machine.Bus.MegaII.Disks;
        disks.Mount525(drive: 1, WozDisk.CreateBlank());
        Read(machine, 0xC0E3);
        disks.QuarterTrack(drive: 1).Should().Be(0);
        Read(machine, 0xC0E9);
        disks.QuarterTrack(drive: 1).Should().Be(2);
        Read(machine, 0xC0E5);
        Read(machine, 0xC0E2);
        disks.QuarterTrack(drive: 1).Should().Be(4);
        disks.QuarterTrack(drive: 2).Should().Be(0);

        Read(machine, 0xC0ED);
        (Read(machine, 0xC0EE) & 0x80).Should().Be(0);
        Read(machine, 0xC0EB);
        (Read(machine, 0xC0EE) & 0x80).Should().Be(0x80, "drive 2 is empty");
        disks.Eject525(drive: 1).Should().NotBeNull();
        WozDisk locked = WozDisk.CreateBlank();
        locked.IsWriteProtected = true;
        disks.Mount525(drive: 1, locked);
        Read(machine, 0xC0EA);
        (Read(machine, 0xC0EE) & 0x80).Should().Be(0x80, "the disk is protected");
        disks.Eject525(drive: 1).Should().BeSameAs(locked);
        disks.Eject525(drive: 1).Should().BeNull();
    }

    /// <summary>
    ///  Nothing is written on a 5.25-inch disk while phase 1 is on, as when the ROM looks for SmartPort devices.
    /// </summary>
    /// <param name="phase">The switch of the phase that is on.</param>
    /// <param name="isWritten">Whether the disk is written on.</param>
    [TestMethod]
    [DataRow(0xC0E1u, true)]
    [DataRow(0xC0E3u, false)]
    public void Phase1StopsWriting(uint phase, bool isWritten)
    {
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, new byte[0x2_0000]);
        WozDisk disk = WozDisk.CreateBlank();
        disk.SetTrack(0, new byte[6400], bitCount: 51_200);
        disk.MapTrack(2, 0);
        machine.Bus.MegaII.Disks.Mount525(drive: 1, disk);
        Read(machine, phase);
        Read(machine, 0xC0E9);
        Read(machine, 0xC0ED);
        Write(machine, 0xC0EF, 0xFF);
        machine.Run(seconds: 0.0001);
        Read(machine, 0xC0EE);
        DiskTrack track = disk.Track(0) ?? throw new AssertFailedException("The track is there.");
        Enumerable.Range(0, 100).Any(track.ReadBit).Should().Be(isWritten);
    }

    /// <summary>
    ///  A 3.5-inch drive's motor stays on for a second after the drive is deselected, or until another is selected.
    /// </summary>
    [TestMethod]
    public void MotorOutlastsTheSelection()
    {
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, new byte[0x2_0000]);
        DiskPort disks = machine.Bus.MegaII.Disks;
        disks.Drive35(drive: 1).Insert(Disk35Disk.Blank(Disk35Format.Gcr800));

        // The IWM's own timer is off, as Apple's firmware has it for these drives.
        Read(machine, 0xC0ED);
        Write(machine, 0xC0EF, 0x0F);
        Read(machine, 0xC0EE);
        Read(machine, 0xC0EC);
        Write(machine, 0xC031, 0x40);
        StartMotor();
        machine.Run(seconds: 0.9);
        disks.Drive35(drive: 1).IsMotorOn.Should().BeTrue();
        machine.Run(seconds: 0.2);
        disks.Drive35(drive: 1).IsMotorOn.Should().BeFalse();

        StartMotor();
        machine.Run(seconds: 0.6);
        Read(machine, 0xC0E9);
        Read(machine, 0xC0E8);
        machine.Run(seconds: 0.9);
        disks.Drive35(drive: 1).IsMotorOn.Should().BeTrue("the second starts again");
        machine.Run(seconds: 0.2);
        disks.Drive35(drive: 1).IsMotorOn.Should().BeFalse();

        StartMotor();
        Read(machine, 0xC0EB);
        Read(machine, 0xC0E9);
        disks.Drive35(drive: 1).IsMotorOn.Should().BeFalse("drive 2 is selected");

        Read(machine, 0xC0E8);
        StartMotor();
        Write(machine, 0xC031, 0x00);
        disks.Drive35(drive: 1).IsMotorOn.Should().BeTrue();
        Read(machine, 0xC0E9);
        disks.Drive35(drive: 1).IsMotorOn.Should().BeFalse("a 5.25-inch drive is selected");

        // CA1 alone, and the strobe.
        void StartMotor()
        {
            Read(machine, 0xC0EA);
            Read(machine, 0xC0E9);
            Read(machine, 0xC0E3);
            Read(machine, 0xC0E7);
            Read(machine, 0xC0E6);
            disks.Drive35(drive: 1).IsMotorOn.Should().BeTrue();
            Read(machine, 0xC0E8);
        }
    }

    /// <summary>
    ///  A program that writes a byte every 32 cycles finds the same bytes when it reads the track, at the speed the
    ///  machine keeps to while slot 6's motor is on.
    /// </summary>
    [TestMethod]
    public void ProgramWritesAndReadsATrack()
    {
        // Enables the drive, writes 16 self-sync bytes and 64 from $FE80, looks for D5 AA 96 and
        // puts the 48 bytes after it at $0300.
        byte[] program = new byte[0x80 + 0x40];
        ((ReadOnlySpan<byte>)
        [
            0x18, 0xFB, 0x38, 0xFB, 0xA9, 0x84, 0x8D, 0x36, 0xC0, 0xAD, 0xE9, 0xC0, 0xAD, 0xED,
            0xC0, 0xAD, 0xEE, 0xC0, 0xA2, 0x00, 0xA0, 0x10, 0xA9, 0xFF, 0x8D, 0xEF, 0xC0, 0x8D,
            0xED, 0xC0, 0xCD, 0xEC, 0xC0, 0x48, 0x68, 0x48, 0x68, 0x48, 0x68, 0xEA, 0xEA, 0xEA,
            0x88, 0xD0, 0xEE, 0xBD, 0x80, 0xFE, 0x8D, 0xED, 0xC0, 0xCD, 0xEC, 0xC0, 0x48, 0x68,
            0xEA, 0xEA, 0xEA, 0xE8, 0xE0, 0x40, 0xD0, 0xED, 0xAD, 0xEE, 0xC0, 0xAD, 0xEC, 0xC0,
            0x10, 0xFB, 0xC9, 0xD5, 0xD0, 0xF7, 0xAD, 0xEC, 0xC0, 0x10, 0xFB, 0xC9, 0xAA, 0xD0,
            0xF3, 0xAD, 0xEC, 0xC0, 0x10, 0xFB, 0xC9, 0x96, 0xD0, 0xEA, 0xA2, 0x00, 0xAD, 0xEC,
            0xC0, 0x10, 0xFB, 0x9D, 0x00, 0x03, 0xE8, 0xE0, 0x30, 0xD0, 0xF3, 0xAD, 0xE8, 0xC0,
            0x4C, 0xF0, 0xFF
        ]).CopyTo(program);

        byte[] bytes = new byte[0x40];
        for (int i = 0; i < bytes.Length; i++) { bytes[i] = SectorDiskConverter.Gcr[i]; }
        ((ReadOnlySpan<byte>)[0xFF, 0xD5, 0xAA, 0x96]).CopyTo(bytes);
        bytes.CopyTo(program, index: 0x80);

        WozDisk disk = WozDisk.CreateBlank();
        Apple2gsMachine machine = Run(disk, program);
        for (int i = 0; i < 0x30; i++) { Read(machine, 0x0300 + (uint)i).Should().Be(bytes[4 + i]); }

        DiskTrack track = disk.Track(quarterTrack: 0) ?? throw new AssertFailedException("The track was not written.");
        string bits = string.Concat(Enumerable.Range(0, track.BitCount).Select(i => track.ReadBit(i) ? '1' : '0'));
        bits.Should().Contain(string.Concat(bytes[..^1].Select(value => value.ToString("b8", CultureInfo.InvariantCulture))));
    }

    /// <summary>
    ///  Each ROM starts a 5.25-inch disk: its slot 6 firmware reads sectors from <c>$0800</c> on and runs them.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void EachRomStartsADisk(Apple2gsRomVersion version)
    {
        // The first byte is how many of the track's sectors to read, and the program fills the screen's first line.
        byte[] image = new byte[35 * 16 * 256];
        new Random(5).NextBytes(image);
        ((ReadOnlySpan<byte>)[0x03, 0xA2, 0x27, 0xA9, 0xC7, 0x9D, 0x00, 0x04, 0xCA, 0x10, 0xFA, 0x4C, 0x0B, 0x08])
            .CopyTo(image);

        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.Bus.MegaII.Disks.Mount525(drive: 1, SectorDiskConverter.Convert(image, proDosOrder: false));
        machine.RunUntil(new string('G', 40));
        for (int i = 0; i < 256; i++) { Read(machine, 0x0800 + (uint)i).Should().Be(image[i]); }
    }

    /// <summary>
    ///  Each ROM starts a 3.5-inch disk: its slot 5 firmware reads block 0 to <c>$0800</c> and runs it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void EachRomStartsA35Disk(Apple2gsRomVersion version)
    {
        byte[] image = new byte[1600 * 512];
        new Random(6).NextBytes(image);
        ((ReadOnlySpan<byte>)[0x01, 0xA2, 0x27, 0xA9, 0xC7, 0x9D, 0x00, 0x04, 0xCA, 0x10, 0xFA, 0x4C, 0x0B, 0x08])
            .CopyTo(image);

        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.Bus.MegaII.Disks.Drive35(drive: 1).Insert(Disk35Disk.Load(image));
        machine.RunUntil(new string('G', 40));
        for (int i = 0; i < 512; i++) { Read(machine, 0x0800 + (uint)i).Should().Be(image[i]); }
    }

    /// <summary>
    ///  Apple's firmware formats a 3.5-inch disk, writes a block on it and reads it back, each checked by the
    ///  SmartPort's own error flag, and the disk's image has the block.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void FirmwareFormatsAndWritesA35Disk(Apple2gsRomVersion version)
    {
        byte[] image = FormattingProgram();
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.Bus.MegaII.Disks.Drive35(drive: 1).Insert(Disk35Disk.Load(image));
        machine.RunUntil(new string('G', 40), seconds: 120);

        // The block's second half is past the 512 bytes that were loaded.
        byte[] block = new byte[512];
        Disk35Disk disk = machine.Bus.MegaII.Disks.Drive35(drive: 1).Disk ?? throw new AssertFailedException("No disk.");
        disk.IsDirty.Should().BeTrue();
        disk.ReadBlock(5, block);
        block.AsSpan(0, 256).SequenceEqual(image.AsSpan(256, 256)).Should().BeTrue();
        for (int i = 0; i < 512; i++) { Read(machine, 0x0C00 + (uint)i).Should().Be(block[i]); }
        foreach (uint formatted in (uint[])[0, 4, 6, 800, 1599])
        {
            disk.ReadBlock(formatted, block);
            block.Should().AllBeEquivalentTo(expectation: (byte)0);
        }
    }

    /// <summary>
    ///  Makes a disk whose program formats the disk in the drive that it is in, writes a block and reads that back.
    /// </summary>
    /// <returns>The disk's blocks.</returns>
    internal static byte[] FormattingProgram()
    {
        // Calls the SmartPort three times: FORMAT, WRITEBLOCK of $0900 to block 5 and READBLOCK of that to $0C00. Then
        // it fills the screen's first line with G, or after an error E.
        byte[] image = new byte[1600 * 512];
        new Random(7).NextBytes(image);
        ((ReadOnlySpan<byte>)
        [
            0x01, 0xAD, 0xFF, 0xC5, 0x18, 0x69, 0x03, 0x8D, 0x11, 0x08, 0x8D, 0x19, 0x08, 0x8D,
            0x21, 0x08, 0x20, 0x00, 0xC5, 0x03, 0x39, 0x08, 0xB0, 0x14, 0x20, 0x00, 0xC5, 0x02,
            0x3B, 0x08, 0xB0, 0x0C, 0x20, 0x00, 0xC5, 0x01, 0x42, 0x08, 0xB0, 0x04, 0xA9, 0xC7,
            0xD0, 0x02, 0xA9, 0xC5, 0xA2, 0x27, 0x9D, 0x00, 0x04, 0xCA, 0x10, 0xFA, 0x4C, 0x36,
            0x08, 0x01, 0x01, 0x03, 0x01, 0x00, 0x09, 0x05, 0x00, 0x00, 0x03, 0x01, 0x00, 0x0C,
            0x05, 0x00, 0x00
        ]).CopyTo(image);

        return image;
    }
}
