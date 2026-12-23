// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Atari;
using Retrocore.Media.Atari;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The 1050 at the hardware level: its firmware's start-up, and the OS's SIO commands reading, writing and formatting
///  disks in both densities. The firmware is MAME's <c>atari1050</c> set, or the SDK's build without it.
/// </summary>
[TestClass]
public class Atari1050Tests
{
    private const ushort Buffer = 0x4000;

    private static AtariMachine Machine(char revision = 'L') => new(
        new AtariRoms(AtariMachineTests.Roms().Image, AtariMachineTests.Firmware1050(revision)),
        diskDrives: 1,
        driveKind: AtariDiskDriveKind.Atari1050);

    /// <summary>
    ///  Runs an SIO command on drive 1, whose data is at <c>$4000</c>, and gets the status it ends with.
    /// </summary>
    /// <param name="machine">The machine, with its interrupts running.</param>
    /// <param name="command">The command.</param>
    /// <param name="sector">The sector.</param>
    /// <param name="length">The bytes of data.</param>
    /// <param name="direction"><c>$40</c> to read, <c>$80</c> to write.</param>
    /// <param name="timeout">The timeout, in about a second each.</param>
    /// <returns>DSTATS: 1 for success.</returns>
    internal static byte Sio(AtariMachine machine, byte command, int sector = 0, int length = 128, byte direction = 0x40, byte timeout = 7)
    {
        // The device control block, DDEVIC to DAUX2, and a program at $0600 that calls SIOV and stops.
        byte[] block =
        [
            0x31, 0x01, command, direction, Buffer & 0xFF, Buffer >> 8, timeout, 0,
            (byte)length, (byte)(length >> 8), (byte)sector, (byte)(sector >> 8)
        ];

        for (int i = 0; i < block.Length; i++) { machine.Bus.Write((ushort)(0x0300 + i), block[i]); }
        byte[] program = [0x58, 0x20, 0x59, 0xE4, 0x4C, 0x04, 0x06];
        for (int i = 0; i < program.Length; i++) { machine.Bus.Write((ushort)(0x0600 + i), program[i]); }
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        var registers = machine.Processor.Registers;
        registers.ProgramCounter = 0x0600;
        registers.StackPointer = 0xFF;
        machine.Processor.Registers = registers;
        for (int tenth = 0; tenth < 1200; tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
            bool stopped = machine.Processor.Registers.ProgramCounter is >= 0x0604 and <= 0x0606;
            if (stopped) { return machine.Bus.Peek(0x0303); }
        }

        throw new AssertFailedException($"SIO command ${command:X2} didn't end.");
    }

    // The machine started from a disk whose one boot sector stops it, then a disk changed for that one.
    private static (AtariMachine Machine, Atari1050 Drive) Started(AtariDisk disk, char revision = 'L')
    {
        AtariMachine machine = Machine(revision);
        Atari1050 drive = (Atari1050)machine.Drives[0];
        AtariDisk boot = AtariDisk.Create();
        byte[] sector = new byte[128];

        // No flags, one sector, loaded at $0600, DOSINI, and JMP $0606.
        ((ReadOnlySpan<byte>)[0x00, 0x01, 0x00, 0x06, 0x00, 0x06, 0x4C, 0x06, 0x06]).CopyTo(sector);
        boot.WriteSector(1, sector);
        drive.Insert(boot);
        machine.RunFor(TimeSpan.FromSeconds(3));
        machine.Processor.Registers.ProgramCounter.Should().BeInRange(0x0606, 0x0608, "the disk booted");
        drive.Insert(disk);
        machine.RunFor(TimeSpan.FromSeconds(2));
        return (machine, drive);
    }

    /// <summary>
    ///  Every revision passes its self-test at power-on, finds track 0 and stops its motor, as there's no disk; tells a
    ///  disk's density when one goes in; and stops the motor again after some seven seconds with nothing to do.
    /// </summary>
    /// <param name="revision">The firmware's revision.</param>
    [TestMethod]
    [DataRow('H')]
    [DataRow('J')]
    [DataRow('K')]
    [DataRow('L')]
    public void PowersOnAndTellsTheDensity(char revision)
    {
        Atari1050 drive = new(bus: null, number: 1, AtariMachineTests.Firmware1050(revision));
        drive.Revision.Should().Be(revision);
        drive.Track.Should().Be(0);
        drive.Motor.Should().BeFalse();
        drive.Processor.Registers.ProgramCounter.Should().BeInRange(0xF000, 0xF2BC, "the firmware is in its command loop");

        drive.Insert(AtariDisk.Create(1040));
        Run(2);
        drive.Motor.Should().BeTrue();
        drive.Fdc.DoubleDensity.Should().BeTrue();

        // Another disk in its place: the firmware sees the door open and looks again.
        drive.Insert(AtariDisk.Create());
        Run(4);
        drive.Fdc.DoubleDensity.Should().BeFalse();
        drive.Motor.Should().BeTrue();
        Run(12);
        drive.Motor.Should().BeFalse();

        void Run(int seconds)
        {
            for (long cycle = 0; cycle < (long)seconds * Atari1050.ClockHertz; cycle++) { drive.StepCycle(); }
        }
    }

    /// <summary>
    ///  Every revision writes a sector of an enhanced-density disk and reads it back.
    /// </summary>
    /// <param name="revision">The firmware's revision.</param>
    [TestMethod]
    [DataRow('H')]
    [DataRow('J')]
    [DataRow('K')]
    [DataRow('L')]
    public void WritesAndReadsEnhancedDensity(char revision)
    {
        AtariDisk disk = AtariDisk.Create(1040);
        (AtariMachine machine, _) = Started(disk, revision);
        WriteAndRead(machine, disk, 1040);
    }

    private static void WriteAndRead(AtariMachine machine, AtariDisk disk, int number)
    {
        for (int i = 0; i < 128; i++) { machine.Bus.Write((ushort)(Buffer + i), (byte)(i ^ 0x35)); }
        Sio(machine, 0x57, number, direction: 0x80).Should().Be(1);
        byte[] sector = new byte[128];
        disk.ReadSector(number, sector);
        sector.Should().Equal(Enumerable.Range(0, 128).Select(i => (byte)(i ^ 0x35)));
        for (int i = 0; i < 128; i++) { machine.Bus.Write((ushort)(Buffer + i), 0); }
        Sio(machine, 0x52, number).Should().Be(1);
        for (int i = 0; i < 128; i++) { machine.Bus.Peek((ushort)(Buffer + i)).Should().Be((byte)(i ^ 0x35)); }
    }

    /// <summary>
    ///  Formatting in enhanced density (<c>$22</c>) makes a disk of 1,040 sectors, 26 a track, whose last sector writes
    ///  and reads back; formatting it again in single density (<c>$21</c>) makes it one of 720.
    /// </summary>
    /// <param name="revision">The firmware's revision.</param>
    [TestMethod]
    [DataRow('J')]
    [DataRow('L')]
    public void FormatsInEachDensity(char revision)
    {
        AtariDisk disk = AtariDisk.Create();
        (AtariMachine machine, Atari1050 drive) = Started(disk, revision);

        Sio(machine, 0x22, timeout: 0xE0).Should().Be(1);
        disk.SectorCount.Should().Be(1040);
        Tracks(26, doubleDensity: true);
        machine.Bus.Peek(Buffer).Should().Be(0xFF, "the bad sector list is empty");

        WriteAndRead(machine, disk, 1040);

        // The status command's first byte: bit 7 is enhanced density, bit 4 the motor.
        Sio(machine, 0x53, length: 4).Should().Be(1);
        (machine.Bus.Peek(Buffer) & 0x90).Should().Be(0x90);

        Sio(machine, 0x21, timeout: 0xE0).Should().Be(1);
        disk.SectorCount.Should().Be(720);
        Tracks(18, doubleDensity: false);
        Sio(machine, 0x53, length: 4).Should().Be(1);
        (machine.Bus.Peek(Buffer) & 0x80).Should().Be(0);
        Sio(machine, 0x52, 1040).Should().Be(0x8B, "single density has no sector 1,040");

        void Tracks(int sectors, bool doubleDensity)
        {
            FloppyDisk floppy = drive.Fdc.Disk(0) ?? throw new AssertFailedException("The drive has no disk.");
            int[] order = [.. Enumerable.Range(0, (sectors + 1) / 2).Select(i => (i * 2) + 1), .. Enumerable.Range(1, sectors / 2).Select(i => i * 2)];
            for (int track = 0; track < Atari1050Disk.Tracks; track++)
            {
                floppy.Track(track, 0).Select(sector => (int)sector.Sector).Should().Equal(order, $"track {track}");
                floppy.Track(track, 0).Should().OnlyContain(sector => sector.Track == track && sector.DoubleDensity == doubleDensity);
            }

            // An image laid out afresh has the firmware's order.
            Atari1050Disk layout = new(disk);
            layout.Floppy.Track(7, 0).Select(sector => (int)sector.Sector).Should().Equal(order);
        }
    }

    /// <summary>
    ///  A write-protected disk refuses a write with Error, and its status shows the protection.
    /// </summary>
    [TestMethod]
    public void WriteProtectedDiskRefusesWrites()
    {
        AtariDisk disk = AtariDisk.Create();
        disk.IsWriteProtected = true;
        (AtariMachine machine, _) = Started(disk);
        Sio(machine, 0x57, 5, direction: 0x80).Should().Be(0x90);
        Sio(machine, 0x53, length: 4).Should().Be(1);
        (machine.Bus.Peek(Buffer) & 0x0C).Should().Be(0x0C, "a write failed on a protected disk");
        disk.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  Protecting and unprotecting a disk in the idle drive counts from the next write.
    /// </summary>
    [TestMethod]
    public void ProtectionChangesWithTheDiskIn()
    {
        AtariDisk disk = AtariDisk.Create();
        (AtariMachine machine, _) = Started(disk);
        disk.IsWriteProtected = true;
        Sio(machine, 0x50, 5, direction: 0x80).Should().Be(0x90);
        Sio(machine, 0x53, length: 4).Should().Be(1);
        (machine.Bus.Peek(Buffer) & 0x08).Should().Be(0x08);
        disk.IsDirty.Should().BeFalse();

        disk.IsWriteProtected = false;
        Sio(machine, 0x53, length: 4).Should().Be(1);
        (machine.Bus.Peek(Buffer) & 0x08).Should().Be(0);
        WriteAndRead(machine, disk, 5);
    }

    /// <summary>
    ///  Locking the disk while the drive formats it takes effect once the format is done, even when the computer
    ///  asserts the command line before that.
    /// </summary>
    [TestMethod]
    public void LockingDuringAFormatWaitsForItsEnd()
    {
        AtariDisk disk = AtariDisk.Create();
        (AtariMachine machine, Atari1050 drive) = Started(disk);
        drive.InstructionStarting = () =>
        {
            if (drive.Fdc.LastCommand != 0xF0) { return; }
            if (drive.Track == 5 && drive.Fdc.IsBusy) { disk.IsWriteProtected = true; }

            // PBCTL's CB2 output is the command line, low when asserted.
            if (drive.Track == 10) { machine.Bus.Write(0xD303, 0x34); }
            if (drive.Track == 12) { machine.Bus.Write(0xD303, 0x3C); }
        };

        Sio(machine, 0x21, timeout: 100).Should().Be(1);
        drive.InstructionStarting = null;
        disk.IsWriteProtected.Should().BeTrue();
        Sio(machine, 0x50, 5, direction: 0x80).Should().Be(0x90);
    }

    /// <summary>
    ///  A sector past the end of a short image isn't found, and formatting makes the image a whole one.
    /// </summary>
    /// <param name="sectors">The image's sectors.</param>
    /// <param name="format">The format command: <c>$21</c> for single density, <c>$22</c> for enhanced.</param>
    /// <param name="whole">The sectors of a whole disk.</param>
    [TestMethod]
    [DataRow(700, 0x21, 720)]
    [DataRow(1000, 0x22, 1040)]
    public void ShortImagesGrowWhenFormatted(int sectors, int format, int whole)
    {
        AtariDisk disk = AtariDisk.Create(sectors);
        (AtariMachine machine, _) = Started(disk);
        Sio(machine, 0x52, sectors).Should().Be(1);
        Sio(machine, 0x52, sectors + 1).Should().NotBe(1);
        Sio(machine, 0x50, sectors + 1, direction: 0x80).Should().NotBe(1);
        disk.SectorCount.Should().Be(sectors);

        Sio(machine, (byte)format, timeout: 100).Should().Be(1);
        disk.SectorCount.Should().Be(whole);
        WriteAndRead(machine, disk, whole);
    }

    /// <summary>
    ///  A disk ejected and another put in with no time between is a change the firmware sees: it tells the new density.
    /// </summary>
    [TestMethod]
    public void DisksChangedAtOnceAreSeen()
    {
        (AtariMachine machine, Atari1050 drive) = Started(AtariDisk.Create());
        drive.Fdc.DoubleDensity.Should().BeFalse();
        AtariDisk enhanced = AtariDisk.Create(1040);
        drive.Eject();
        drive.Insert(enhanced);
        machine.RunFor(TimeSpan.FromSeconds(2));
        drive.Fdc.DoubleDensity.Should().BeTrue();
        WriteAndRead(machine, enhanced, 1040);
    }

    /// <summary>
    ///  A double-density disk of 256-byte sectors is MFM, but the 1050's firmware takes only 128 bytes of a sector, so its
    ///  reads fail, and the image is left as it was.
    /// </summary>
    [TestMethod]
    public void DoubleDensityDiskDoesNotRead()
    {
        AtariDisk disk = AtariDisk.Create(720, 256);
        (AtariMachine machine, _) = Started(disk);
        Sio(machine, 0x52, 1).Should().NotBe(1);
        disk.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  With no disk the drive answers a read with Error at once.
    /// </summary>
    [TestMethod]
    public void EmptyDriveFailsToBoot()
    {
        AtariMachine machine = Machine();
        string[] screen = AtariMachineTests.RunUntil(machine, line => line.Contains("BOOT ERROR", StringComparison.Ordinal), seconds: 20);
        screen.Should().Contain(line => line.Trim() == "BOOT ERROR");
    }
}
