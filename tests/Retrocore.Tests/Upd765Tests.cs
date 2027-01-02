// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  NEC's µPD765 (<see cref="Upd765"/>) by its data sheet, with drives wired as IBM's adapter has them.
/// </summary>
[TestClass]
public class Upd765Tests
{
    // The 1000's CPU clock, and the ticks between a request and its DMA cycle.
    private const int Clock = 4_772_727;
    private const int Service = 16;

    private static readonly Upd765DriveKind s_drive = new(LastCylinder: 39);

    // The controller, with 9-sector double-density disk in drive 0 whose sectors hold their cylinder, side and number.
    private static Upd765FloppyDrives Drives()
    {
        Upd765FloppyDrives drives = new(Clock, s_drive, s_drive);
        drives.Insert(0, Disk());
        drives.Select(0);
        drives.SetMotor(0, on: true);
        Run(drives, 0x03, 0xDF, 0x02);

        // The four units come ready after power-on.
        drives.Controller.Advance(Clock / 100);
        for (int unit = 0; unit < 4; unit++) { SenseInterrupt(drives); }
        return drives;
    }

    private static FloppyDisk Disk(int sectors = 9)
    {
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < 40; cylinder++)
        {
            for (int side = 0; side < 2; side++)
            {
                for (int sector = 1; sector <= sectors; sector++)
                {
                    disk.Add(cylinder, side, Sector(cylinder, side, sector));
                }
            }
        }

        return disk;
    }

    private static FloppySector Sector(int cylinder, int side, int sector, byte mark = 0xFB, bool crcError = false) =>
        new((byte)cylinder, (byte)side, (byte)sector, Fill(cylinder, side, sector), doubleDensity: true, mark)
        {
            CrcError = crcError
        };

    private static byte[] Fill(int cylinder, int side, int sector) =>
        [.. Enumerable.Repeat((byte)((cylinder * 32) + (side * 16) + sector), 512)];

    // Cylinder 0 of the disk in drive 0.
    private static IReadOnlyList<FloppySector> Track(Upd765FloppyDrives drives, int side) =>
        drives.Disk(0)?.Track(0, side) ?? [];

    // Sends a command as a program does, a byte when the main status register asks for it.
    private static void Send(Upd765FloppyDrives drives, params ReadOnlySpan<byte> command)
    {
        foreach (byte value in command)
        {
            Await(drives, 0x80);
            drives.Controller.WriteData(value);
        }
    }

    // Waits up to a millisecond for the controller to ask for a byte (0x80) or offer one (0xC0).
    private static void Await(Upd765FloppyDrives drives, int status)
    {
        for (int i = 0; i < 100 && (drives.Controller.ReadStatus() & 0xC0) != status; i++)
        {
            drives.Controller.Advance(48);
        }

        (drives.Controller.ReadStatus() & 0xC0).Should().Be(status);
    }

    private static byte[] Results(Upd765FloppyDrives drives)
    {
        List<byte> results = [];
        do
        {
            Await(drives, 0xC0);
            results.Add(drives.Controller.ReadData());
            drives.Controller.Advance(200);
        }
        while ((drives.Controller.ReadStatus() & 0x10) != 0);

        return [.. results];
    }

    // Sends a command and moves its data by DMA, giving the terminal count with the last byte, until it interrupts or
    // three seconds pass. Gives the results of a command that has them.
    private static byte[] Run(Upd765FloppyDrives drives, params ReadOnlySpan<byte> command) =>
        Transfer(drives, new byte[0x10000], 0, command);

    private static byte[] Transfer(Upd765FloppyDrives drives, Memory<byte> memory, int count, params ReadOnlySpan<byte> command)
    {
        Upd765 chip = drives.Controller;
        Send(drives, command);
        if ((command[0] & 0x1F) == 0x03) { return []; }
        int moved = 0;
        for (long end = chip.Time + (3L * Clock); !chip.Interrupt && chip.Time < end;)
        {
            if (chip.DataRequest)
            {
                bool toMemory = (chip.ReadStatus() & 0x40) != 0;
                if (toMemory)
                {
                    memory.Span[moved] = chip.AcknowledgeRead();
                }
                else
                {
                    chip.AcknowledgeWrite(memory.Span[moved]);
                }

                if (++moved == count) { chip.TerminalCount(); }
            }

            chip.Advance(Service);
        }

        chip.Interrupt.Should().BeTrue();
        if ((command[0] & 0x1F) is 0x07 or 0x0F) { return []; }
        byte[] results = Results(drives);
        chip.Interrupt.Should().BeFalse("reading the results ends the interrupt");
        return results;
    }

    private static byte[] SenseInterrupt(Upd765FloppyDrives drives)
    {
        Send(drives, 0x08);
        return Results(drives);
    }

    private static byte[] SenseDrive(Upd765FloppyDrives drives, byte unit)
    {
        Send(drives, 0x04, unit);
        return Results(drives);
    }

    private static void Seek(Upd765FloppyDrives drives, int cylinder)
    {
        Run(drives, 0x0F, 0x00, (byte)cylinder);
        SenseInterrupt(drives).Should().Equal(0x20, (byte)cylinder);
    }

    /// <summary>
    ///  A reset interrupts for the four units that are ready; each Sense Interrupt Status gives one, and one too many is an
    ///  invalid command.
    /// </summary>
    [TestMethod]
    public void ResetReportsReadyUnits()
    {
        Upd765FloppyDrives drives = Drives();
        Upd765 chip = drives.Controller;
        chip.ResetLine = true;
        chip.ReadStatus().Should().Be(0);
        chip.Advance(Clock);
        chip.Interrupt.Should().BeFalse();
        chip.ResetLine = false;
        chip.ReadStatus().Should().Be(0x80);
        chip.Advance(Clock / 1000);
        chip.Interrupt.Should().BeFalse();
        chip.Advance(Clock / 500);
        chip.Interrupt.Should().BeTrue();
        for (int unit = 0; unit < 4; unit++) { SenseInterrupt(drives).Should().Equal((byte)(0xC0 | unit), 0); }
        chip.Interrupt.Should().BeFalse();
        SenseInterrupt(drives).Should().Equal(0x80);
        Run(drives, 0x4A, 0x00)[0].Should().Be(0, "the controller goes on");
    }

    /// <summary>
    ///  Commands sent one after the other from the reset don't keep the controller from finding the drives ready.
    /// </summary>
    [TestMethod]
    public void PollingAfterAResetFindsTheDrives()
    {
        Upd765FloppyDrives drives = Drives();
        Upd765 chip = drives.Controller;
        chip.ResetLine = true;
        chip.ResetLine = false;
        long start = chip.Time;
        byte[] results;
        do
        {
            results = SenseInterrupt(drives);
        }
        while (results.Length == 1 && chip.Time - start < Clock / 10);

        results.Should().Equal(0xC0, 0);
        ((double)(chip.Time - start) / Clock).Should().BeLessThan(0.003);
    }

    /// <summary>
    ///  IBM's BIOS reads one of the four and goes on, so the next seek's interrupt is its own.
    /// </summary>
    [TestMethod]
    public void SeekFollowsAResetReadOnce()
    {
        Upd765FloppyDrives drives = Drives();
        drives.Controller.ResetLine = true;
        drives.Controller.ResetLine = false;
        drives.Controller.Advance(Clock / 100);
        SenseInterrupt(drives).Should().Equal(0xC0, 0);
        Seek(drives, 3);
        drives.Cylinder(0).Should().Be(3);
    }

    /// <summary>
    ///  A seek steps at the rate Specify set, doubled at 4 MHz, and a recalibrate goes to the track 0 sensor.
    /// </summary>
    [TestMethod]
    public void SeeksStepAtTheirRate()
    {
        Upd765FloppyDrives drives = Drives();
        Upd765 chip = drives.Controller;
        long start = chip.Time;
        Send(drives, 0x0F, 0x04, 10);
        chip.ReadStatus().Should().Be(0x01, "unit 0 is seeking");
        drives.Activity(0).Should().Be(DeviceActivity.Seeking);
        chip.Advance(Clock / 100);
        drives.Cylinder(0).Should().Be(2);
        while (!chip.Interrupt) { chip.Advance(Service); }

        // Ten steps of 3 ms, twice that at 4 MHz.
        ((double)(chip.Time - start) / Clock).Should().BeApproximately(0.060, 0.001);
        SenseInterrupt(drives).Should().Equal(0x24, 10);
        SenseDrive(drives, 0x04).Should().Equal(0x2C);
        Run(drives, 0x07, 0x00);
        SenseInterrupt(drives).Should().Equal(0x20, 0);
        drives.Cylinder(0).Should().Be(0);
        SenseDrive(drives, 0x00).Should().Equal(0x38);
    }

    /// <summary>
    ///  With its waits skipped, the controller gives the same data and results of the same sectors in much less time.
    /// </summary>
    [TestMethod]
    public void SkippedWaitsChangeOnlyTheTime()
    {
        (List<byte[]> Results, long Time) usual = Run(skips: false);
        (List<byte[]> Results, long Time) skipped = Run(skips: true);
        skipped.Results.Should().BeEquivalentTo(usual.Results, options => options.WithStrictOrdering());
        ((double)skipped.Time / usual.Time).Should().BeLessThan(0.25);

        static (List<byte[]> Results, long Time) Run(bool skips)
        {
            Upd765FloppyDrives drives = Drives();
            FloppyDisk disk = Disk();

            // Two sectors with one number, of which the first to come is read; a damaged one; and a deleted one.
            List<FloppySector> sectors = [.. disk.Track(0, 0)];
            byte[] twin = [.. Enumerable.Repeat((byte)0xEE, 512)];
            sectors.Insert(7, new(0, 0, 2, twin, doubleDensity: true, 0xFB));
            sectors[4] = Sector(0, 0, 5, crcError: true);
            sectors[5] = Sector(0, 0, 6, mark: 0xF8);
            disk.Format(0, 0, sectors);
            drives.Insert(0, disk);
            drives.Controller.SkipsWaits = skips;
            drives.HasHurriedDrive.Should().BeFalse();
            long start = drives.Controller.Time;
            List<byte[]> all = [];
            byte[] memory = new byte[1024];
            foreach (byte sector in (ReadOnlySpan<byte>)[9, 1, 4, 5, 6, 3, 8, 7])
            {
                Array.Clear(memory);
                all.Add(Transfer(drives, memory, 512, 0x46, 0x00, 0, 0, sector, 2, 9, 0x2A, 0xFF));
                all.Add([.. memory]);
            }

            drives.HasHurriedDrive.Should().Be(skips);
            drives.TakeHurriedDrive().Should().Be(skips ? 0 : -1);
            drives.HasHurriedDrive.Should().BeFalse();

            // Two sectors written from one side to the other, far from there.
            Seek(drives, 30);
            byte[] written = [.. Enumerable.Repeat((byte)0x5A, 1024)];
            all.Add(Transfer(drives, written, 1024, 0xC5, 0x00, 30, 0, 9, 2, 9, 0x2A, 0xFF));
            all.Add([.. disk.Track(30, 0)[8].Data]);
            all.Add([.. disk.Track(30, 1)[0].Data]);
            Seek(drives, 0);
            return (all, drives.Controller.Time - start);
        }
    }

    /// <summary>
    ///  Of two sectors with one number, a skipped wait ends at the first to come, as without.
    /// </summary>
    [TestMethod]
    public void SkippedWaitsFindTheFirstOfTwins()
    {
        Upd765FloppyDrives drives = Drives();
        FloppyDisk disk = new();
        byte[] first = [.. Enumerable.Repeat((byte)1, 512)];
        byte[] second = [.. Enumerable.Repeat((byte)2, 512)];
        disk.Format(0, 0,
        [
            new(0, 0, 1, first, doubleDensity: true, 0xFB),
            Sector(0, 0, 2),
            new(0, 0, 1, second, doubleDensity: true, 0xFB),
            Sector(0, 0, 3)
        ]);

        drives.Insert(0, disk);
        drives.Controller.SkipsWaits = true;
        byte[] memory = new byte[512];
        foreach ((byte after, byte value) in (ReadOnlySpan<(byte, byte)>)[(2, 2), (3, 1), (2, 2), (1, 2)])
        {
            Transfer(drives, memory, 512, 0x46, 0x00, 0, 0, after, 2, 9, 0x2A, 0xFF);
            Transfer(drives, memory, 512, 0x46, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF);
            memory.Should().AllBeEquivalentTo(value);
        }
    }

    /// <summary>
    ///  With its waits skipped, a sector whose ID is damaged gives the same status after the others that passed.
    /// </summary>
    [TestMethod]
    public void SkippedWaitsKeepADamagedIdsStatus()
    {
        Run(skips: true).Should().Equal(Run(skips: false));

        static byte[] Run(bool skips)
        {
            Upd765FloppyDrives drives = Drives();
            FloppyDisk disk = new();
            FloppySector other = new(7, 0, 1, new byte[512], doubleDensity: true, 0xFB);
            FloppySector damaged = new(0, 0, 3, new byte[512], doubleDensity: true, 0xFB) { IdCrcError = true };
            disk.Format(0, 0, [Sector(0, 0, 2), other, damaged]);
            drives.Insert(0, disk);
            drives.Controller.SkipsWaits = skips;
            Transfer(drives, new byte[512], 512, 0x46, 0x00, 0, 0, 2, 2, 9, 0x2A, 0xFF);
            byte[] results = Upd765Tests.Run(drives, 0x46, 0x00, 0, 0, 3, 2, 9, 0x2A, 0xFF);
            results[2].Should().Be(0x10, "another cylinder's ID passed first");
            return results;
        }
    }

    /// <summary>
    ///  With its waits skipped, a sector that isn't there still takes two turns to miss, and Read ID gives the sectors in
    ///  the order and at the time that they pass.
    /// </summary>
    [TestMethod]
    public void SkippedWaitsLeaveOtherCommandsTheirTime()
    {
        Upd765FloppyDrives drives = Drives();
        Upd765 chip = drives.Controller;
        chip.SkipsWaits = true;
        long start = chip.Time;
        Run(drives, 0x4A, 0x00);
        ((double)(chip.Time - start) / Clock).Should().BeGreaterThan(0.002, "the head loads in its time");
        start = chip.Time;
        Run(drives, 0x46, 0x00, 0, 0, 20, 2, 9, 0x2A, 0xFF).Should().Equal(0x40, 0x04, 0, 0, 0, 20, 2);
        ((double)(chip.Time - start) / Clock).Should().BeInRange(0.2, 0.41);
        drives.HasHurriedDrive.Should().BeFalse();

        int last = Run(drives, 0x4A, 0x00)[5];
        start = chip.Time;
        for (int i = 0; i < 9; i++)
        {
            int next = Run(drives, 0x4A, 0x00)[5];
            next.Should().Be((last % 9) + 1);
            last = next;
        }

        ((double)(chip.Time - start) / Clock).Should().BeApproximately(0.2, 0.01);
        drives.HasHurriedDrive.Should().BeFalse();
    }

    /// <summary>
    ///  A seek whose end was not read stops interrupting when another seek of the unit starts.
    /// </summary>
    [TestMethod]
    public void NewSeekReplacesAnUnreadOne()
    {
        Upd765FloppyDrives drives = Drives();
        Run(drives, 0x0F, 0x00, 2);
        Send(drives, 0x0F, 0x00, 4);
        drives.Controller.Interrupt.Should().BeFalse();
        drives.Controller.Advance(Clock / 10);
        drives.Controller.Interrupt.Should().BeTrue();
        SenseInterrupt(drives).Should().Equal(0x20, 4);
    }

    /// <summary>
    ///  A recalibrate gives up after 77 steps when no drive answers.
    /// </summary>
    [TestMethod]
    public void RecalibrateOfAMissingDriveFails()
    {
        Upd765FloppyDrives drives = Drives();
        drives.Select(3);
        Run(drives, 0x07, 0x03);
        SenseInterrupt(drives).Should().Equal(0x73, 0);
    }

    /// <summary>
    ///  A read ends with the terminal count, and its results name the sector after the last one read, as the data sheet's
    ///  table has them.
    /// </summary>
    /// <param name="command">The command byte.</param>
    /// <param name="head">The head it starts on.</param>
    /// <param name="first">The first sector.</param>
    /// <param name="count">The sectors to read.</param>
    /// <param name="expected">The cylinder, head and sector of the results.</param>
    [TestMethod]
    [DataRow(0x46, 0, 1, 1, "2 0 2")]
    [DataRow(0x46, 0, 8, 2, "3 0 1")]
    [DataRow(0x46, 1, 3, 1, "2 1 4")]
    [DataRow(0x46, 1, 9, 1, "3 1 1")]
    [DataRow(0xC6, 0, 4, 2, "2 0 6")]
    [DataRow(0xC6, 0, 9, 1, "2 1 1")]
    [DataRow(0xC6, 0, 8, 4, "2 1 3")]
    [DataRow(0xC6, 1, 9, 1, "3 0 1")]
    public void ReadsSectors(int command, int head, int first, int count, string expected)
    {
        Upd765FloppyDrives drives = Drives();
        Seek(drives, 2);
        byte[] memory = new byte[count * 512];
        byte[] results = Transfer(
            drives, memory, memory.Length, (byte)command, (byte)(head << 2), 2, (byte)head, (byte)first, 2, 9, 0x2A, 0xFF);

        (results[0] & 0xFB).Should().Be(0);
        results[1..3].Should().Equal(0, 0);
        $"{results[3]} {results[4]} {results[5]}".Should().Be(expected);
        results[6].Should().Be(2);
        for (int sector = 0; sector < count; sector++)
        {
            int number = first + sector;
            byte[] data = number <= 9 ? Fill(2, head, number) : Fill(2, 1, number - 9);
            memory.AsSpan(sector * 512, 512).ToArray().Should().Equal(data);
        }
    }

    /// <summary>
    ///  Nine sectors read in one turn, and a read with no terminal count goes past the last sector and fails, naming
    ///  the last sector it read.
    /// </summary>
    [TestMethod]
    public void ReadWithoutTerminalCountEndsTheCylinder()
    {
        Upd765FloppyDrives drives = Drives();
        Run(drives, 0x4A, 0x00);
        long start = drives.Controller.Time;
        byte[] memory = new byte[0x2000];
        byte[] results = Transfer(drives, memory, 0, 0x46, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF);
        results.Should().Equal(0x40, 0x80, 0x00, 0, 0, 9, 2);
        memory.AsSpan(8 * 512, 512).ToArray().Should().Equal(Fill(0, 0, 9));
        ((double)(drives.Controller.Time - start) / Clock).Should().BeLessThan(0.4);
    }

    /// <summary>
    ///  The controller goes by all of a size code's bits, so a sector whose field is said to be 8K gives what goes past the
    ///  head for that long, with its own CRC.
    /// </summary>
    /// <param name="crcError">Whether the CRC is wrong.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void LongSectorsReadWhole(bool crcError)
    {
        byte[] whole = [.. Enumerable.Range(0, 8192).Select(index => (byte)(index * 7))];
        FloppyDisk disk = new();
        disk.Add(0, 0, new(track: 0, side: 0, sector: 0xC1, whole.AsSpan(0, 512), doubleDensity: true, dataAddressMark: 0xFB)
        {
            SizeCode = 6,
            LongData = whole,
            LongCrcError = crcError
        });

        Upd765FloppyDrives drives = Drives();
        drives.Insert(0, disk);
        byte[] memory = new byte[8192];
        Transfer(drives, memory, 8192, 0x46, 0x00, 0, 0, 0xC1, 6, 0xC1, 0x2A, 0xFF)[..3]
            .Should().Equal(crcError ? (byte[])[0x40, 0x20, 0x20] : [0x00, 0x00, 0x00]);

        memory.Should().Equal(whole);
    }

    /// <summary>
    ///  Where the unit select outputs choose the drive, each unit is its own, and with US1 left open units 2 and 3 are
    ///  drives 0 and 1.
    /// </summary>
    [TestMethod]
    public void UnitsSelectDrives()
    {
        Upd765FloppyDrives drives = Drives();
        drives.UnitSelectMask = 1;
        drives.IsReadyWired = true;
        drives.Insert(1, disk: null);
        (SenseDrive(drives, 0)[0] & 0x20).Should().Be(0x20);
        (SenseDrive(drives, 1)[0] & 0x20).Should().Be(0x00);
        (SenseDrive(drives, 2)[0] & 0x20).Should().Be(0x20);
        drives.Insert(1, Disk());
        drives.SetMotor(1, on: true);
        Run(drives, 0x0F, 0x01, 5);
        SenseInterrupt(drives);
        (drives.Cylinder(0), drives.Cylinder(1)).Should().Be((0, 5));
        drives.SelectedDrive.Should().Be(1);
    }

    /// <summary>
    ///  A sector that isn't there, a disk without address marks for the density, and a track of another cylinder each have
    ///  their own status.
    /// </summary>
    [TestMethod]
    public void MissingSectorsHaveTheirStatus()
    {
        Upd765FloppyDrives drives = Drives();
        Run(drives, 0x46, 0x00, 0, 0, 10, 2, 12, 0x2A, 0xFF)[..3].Should().Equal(0x40, 0x04, 0x00);
        Run(drives, 0x46, 0x00, 5, 0, 1, 2, 9, 0x2A, 0xFF)[..3].Should().Equal(0x40, 0x04, 0x10);
        Run(drives, 0x06, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF)[..3].Should().Equal(0x40, 0x01, 0x00);
        Run(drives, 0x0A, 0x00)[..3].Should().Equal(0x40, 0x01, 0x00);
        drives.Controller.DataRate = 500_000;
        Run(drives, 0x4A, 0x00)[..3].Should().Equal(0x40, 0x01, 0x00);
        drives.Controller.DataRate = 250_000;
        FloppyDisk marked = new();
        marked.Add(0, 0, Sector(255, 0, 1));
        drives.Insert(0, marked);
        Run(drives, 0x46, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF)[..3].Should().Equal(0x40, 0x04, 0x12);
    }

    /// <summary>
    ///  A deleted sector ends a read once it has been read, or is skipped when the command says so; Read Deleted Data takes
    ///  it as Read Data takes the others. A bad CRC in the data ends the command.
    /// </summary>
    [TestMethod]
    public void MarksAndErrorsEndReads()
    {
        Upd765FloppyDrives drives = Drives();
        FloppyDisk disk = new();
        disk.Add(0, 0, Sector(0, 0, 1));
        disk.Add(0, 0, Sector(0, 0, 2, mark: 0xF8));
        disk.Add(0, 0, Sector(0, 0, 3));
        disk.Add(0, 0, Sector(0, 0, 4, crcError: true));
        drives.Insert(0, disk);
        byte[] memory = new byte[4096];
        Transfer(drives, memory, 0, 0x46, 0x00, 0, 0, 1, 2, 4, 0x2A, 0xFF).Should().Equal(0x00, 0x00, 0x40, 0, 0, 2, 2);
        memory[512].Should().Be(2);
        Transfer(drives, memory, 1024, 0x66, 0x00, 0, 0, 1, 2, 4, 0x2A, 0xFF).Should().Equal(0x00, 0x00, 0x40, 0, 0, 4, 2);
        memory[512].Should().Be(3);
        Transfer(drives, memory, 512, 0x4C, 0x00, 0, 0, 2, 2, 4, 0x2A, 0xFF).Should().Equal(0x00, 0x00, 0x00, 0, 0, 3, 2);
        Transfer(drives, memory, 512, 0x46, 0x00, 0, 0, 4, 2, 4, 0x2A, 0xFF).Should().Equal(0x40, 0x20, 0x20, 0, 0, 4, 2);
    }

    /// <summary>
    ///  A write ends with zeros after the terminal count, writes the deleted mark when asked, and refuses a protected disk.
    /// </summary>
    [TestMethod]
    public void WritesSectors()
    {
        Upd765FloppyDrives drives = Drives();
        byte[] memory = [.. Enumerable.Range(0, 700).Select(value => (byte)(value | 1))];
        Transfer(drives, memory, 700, 0x45, 0x00, 0, 0, 3, 2, 9, 0x2A, 0xFF).Should().Equal(0, 0, 0, 0, 0, 5, 2);
        Track(drives, 0)[2].Data.ToArray().Should().Equal(memory[..512]);
        Track(drives, 0)[3].Data.ToArray().Should().Equal([.. memory[512..], .. new byte[512 - 188]]);
        Track(drives, 0)[4].Data[0].Should().Be(5);
        Track(drives, 0)[2].DataAddressMark.Should().Be(0xFB);
        Transfer(drives, memory, 512, 0x49, 0x00, 0, 0, 3, 2, 9, 0x2A, 0xFF)[0].Should().Be(0);
        Track(drives, 0)[2].DataAddressMark.Should().Be(0xF8);
        drives.Disk(0)?.IsWriteProtected = true;
        Run(drives, 0x45, 0x00, 0, 0, 3, 2, 9, 0x2A, 0xFF)[..2].Should().Equal(0x40, 0x02);
        SenseDrive(drives, 0x00).Should().Equal(0x78);
    }

    /// <summary>
    ///  A byte that comes too late is an overrun, and a reset partway through a write leaves the sector without its CRC.
    /// </summary>
    [TestMethod]
    public void LateBytesOverrun()
    {
        Upd765FloppyDrives drives = Drives();
        Upd765 chip = drives.Controller;
        foreach (byte command in new byte[] { 0x46, 0x45 })
        {
            Send(drives, command, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF);
            while (!chip.Interrupt) { chip.Advance(Service); }
            Results(drives)[..2].Should().Equal(0x40, 0x10);
        }

        FloppySector sector = Track(drives, 0)[0];
        sector.Data[0].Should().Be(1, "no byte came to write");
        Send(drives, 0x45, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF);
        for (int moved = 0; moved < 100; chip.Advance(Service))
        {
            if (!chip.DataRequest) { continue; }
            chip.AcknowledgeWrite(0xAA);
            moved++;
        }

        chip.ResetLine = true;
        chip.DataRequest.Should().BeFalse();
        sector.CrcError.Should().BeTrue();
        sector.Data[50].Should().Be(0xAA);
        sector.Data[200].Should().Be(1);
    }

    /// <summary>
    ///  A reset between a write's last byte and its CRC leaves the data without one, and a reset partway through a format
    ///  leaves the sectors it had written.
    /// </summary>
    [TestMethod]
    public void ResetKeepsWhatWasWritten()
    {
        Upd765FloppyDrives drives = Drives();
        Upd765 chip = drives.Controller;
        Send(drives, 0x45, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF);
        for (int moved = 0; moved < 512; chip.Advance(Service))
        {
            if (!chip.DataRequest) { continue; }
            chip.AcknowledgeWrite(0xAA);
            moved++;
        }

        // The last byte passes in 32 µs, and its CRC in 64 more.
        chip.Advance(Clock / 25_000);
        chip.ResetLine = true;
        chip.ResetLine = false;
        FloppySector sector = Track(drives, 0)[0];
        sector.Data[511].Should().Be(0xAA);
        sector.CrcError.Should().BeTrue();

        Send(drives, 0x4D, 0x00, 2, 9, 0x50, 0xF6);
        for (int moved = 0; moved < 10; chip.Advance(Service))
        {
            if (!chip.DataRequest) { continue; }
            chip.AcknowledgeWrite(0x02);
            moved++;
        }

        chip.ResetLine = true;
        Track(drives, 0).Count.Should().Be(2);
    }

    /// <summary>
    ///  Format writes the IDs the program gives and fills the data, and read ID and read data find them.
    /// </summary>
    [TestMethod]
    public void FormatsATrack()
    {
        Upd765FloppyDrives drives = Drives();
        byte[] ids = new byte[8 * 4];
        for (int sector = 0; sector < 8; sector++)
        {
            byte[] id = [0, 1, (byte)(((sector * 3) % 8) + 1), 2];
            id.CopyTo(ids, sector * 4);
        }

        long start = drives.Controller.Time;
        Transfer(drives, ids, 0, 0x4D, 0x04, 2, 8, 0x50, 0xF6)[..3].Should().Equal(0x04, 0, 0);
        ((double)(drives.Controller.Time - start) / Clock).Should().BeInRange(0.2, 0.42, "it writes from one index hole to the next");
        IReadOnlyList<FloppySector> track = Track(drives, 1);
        track.Select(sector => (int)sector.Sector).Should().Equal(1, 4, 7, 2, 5, 8, 3, 6);
        track.All(sector => sector.Data.Length == 512 && sector.Data[511] == 0xF6 && sector.Side == 1).Should().BeTrue();
        byte[] results = Run(drives, 0x4A, 0x04);
        results[..3].Should().Equal(0x04, 0, 0);
        results[6].Should().Be(2);
        byte[] memory = new byte[512];
        Transfer(drives, memory, 512, 0x46, 0x04, 0, 1, 8, 2, 8, 0x2A, 0xFF)[0].Should().Be(0x04);
        memory.Should().OnlyContain(value => value == 0xF6);
    }

    /// <summary>
    ///  Read a track takes the sectors as they pass from the index hole, and notes those that aren't in order.
    /// </summary>
    [TestMethod]
    public void ReadsATrack()
    {
        Upd765FloppyDrives drives = Drives();
        FloppyDisk disk = new();
        disk.Add(0, 0, Sector(0, 0, 1));
        disk.Add(0, 0, Sector(0, 0, 4, crcError: true));
        disk.Add(0, 0, Sector(0, 0, 3));
        drives.Insert(0, disk);
        byte[] memory = new byte[4096];
        Transfer(drives, memory, 0, 0x42, 0x00, 0, 0, 1, 2, 3, 0x2A, 0xFF)[..3].Should().Equal(0x00, 0x24, 0x20);
        new[] { memory[0], memory[512], memory[1024], memory[1536] }.Should().Equal(1, 4, 3, 0);
    }

    /// <summary>
    ///  A scan stops at the first sector that meets its condition, or says that none did.
    /// </summary>
    /// <param name="command">The command byte.</param>
    /// <param name="value">The byte the program gives throughout.</param>
    /// <param name="first">The first sector.</param>
    /// <param name="step">The step from one sector to the next.</param>
    /// <param name="status2">Status register 2.</param>
    /// <param name="sector">The sector the results name.</param>
    [TestMethod]
    [DataRow(0x51, 4, 1, 1, 0x08, 4)]
    [DataRow(0x51, 20, 1, 1, 0x04, 1)]
    [DataRow(0x5D, 5, 2, 2, 0x00, 6)]
    [DataRow(0x5D, 5, 1, 2, 0x08, 5)]
    [DataRow(0x59, 5, 1, 1, 0x00, 1)]
    public void ScansForData(int command, int value, int first, int step, int status2, int sector)
    {
        Upd765FloppyDrives drives = Drives();
        byte[] memory = [.. Enumerable.Repeat((byte)value, 0x2000)];
        byte[] results = Transfer(drives, memory, 0, (byte)command, 0x00, 0, 0, (byte)first, 2, 9, 0x2A, (byte)step);
        results[..3].Should().Equal(0x00, 0x00, (byte)status2);
        results[5].Should().Be((byte)sector);
    }

    /// <summary>
    ///  A scan that the terminal count ends before anything was compared doesn't say it found a match.
    /// </summary>
    [TestMethod]
    public void ScanEndedEarlyFindsNothing()
    {
        Upd765FloppyDrives drives = Drives();
        Upd765 chip = drives.Controller;
        foreach (bool found in new[] { false, true })
        {
            Send(drives, 0x51, 0x00, 0, 0, 1, 2, 9, 0x2A, 1);
            while (found && !chip.DataRequest) { chip.Advance(Service); }
            chip.TerminalCount();
            chip.Advance(Clock / 100);
            Results(drives)[..3].Should().Equal(0x00, 0x00, 0x04);
        }
    }

    /// <summary>
    ///  Without DMA the program moves the bytes itself, as the Tandy 1000's BIOS does, when the main status register or the
    ///  interrupt asks.
    /// </summary>
    [TestMethod]
    public void ProgramMovesDataWithoutDma()
    {
        Upd765FloppyDrives drives = Drives();
        Upd765 chip = drives.Controller;
        Run(drives, 0x03, 0xDF, 0x03);
        Send(drives, 0x46, 0x00, 0, 0, 2, 2, 9, 0x2A, 0xFF);
        chip.ReadStatus().Should().Be(0x70);
        List<byte> data = [];
        while (data.Count < 512)
        {
            chip.Advance(Service);
            (chip.ReadStatus() == 0xF0).Should().Be(chip.Interrupt);
            chip.DataRequest.Should().BeFalse();
            if (chip.Interrupt) { data.Add(chip.ReadData()); }
        }

        chip.TerminalCount();
        data.Should().Equal(Fill(0, 0, 2));
        while (!chip.Interrupt) { chip.Advance(Service); }
        chip.ReadStatus().Should().Be(0xD0);
        Results(drives).Should().Equal(0, 0, 0, 0, 0, 3, 2);
    }

    /// <summary>
    ///  With no disk turning a command waits until the controller is reset, and a disk put in then turns under it.
    /// </summary>
    [TestMethod]
    public void EmptyDriveWaits()
    {
        Upd765FloppyDrives drives = Drives();
        Upd765 chip = drives.Controller;
        FloppyDisk? disk = drives.Disk(0);
        drives.Insert(0, disk: null);
        Send(drives, 0x4A, 0x00);
        chip.Advance(5L * Clock);
        chip.Interrupt.Should().BeFalse();
        drives.IsBusy.Should().BeTrue();
        drives.Insert(0, disk);
        chip.Advance(Clock / 5);
        chip.Interrupt.Should().BeTrue();
        Results(drives)[..3].Should().Equal(0, 0, 0);
        drives.SetMotor(0, on: false);
        Send(drives, 0x4A, 0x00);
        chip.Advance(Clock);
        chip.Interrupt.Should().BeFalse("the disk stands still");
        chip.ResetLine = true;
        drives.IsBusy.Should().BeFalse();
    }

    /// <summary>
    ///  A high-density disk reads at 500 kilobits a second, and a double-density one at 300 in a drive that turns at 360 rpm.
    /// </summary>
    [TestMethod]
    public void DataRateMatchesTheDisk()
    {
        Upd765FloppyDrives drives = new(Clock, new Upd765DriveKind(LastCylinder: 79, RotationsPerMinute: 360));
        drives.Select(0);
        drives.SetMotor(0, on: true);

        // The drive's READY is seen first, whose interrupt the first command forgets.
        drives.Controller.Advance(Clock / 100);
        Run(drives, 0x03, 0xDF, 0x02);
        foreach ((int sectors, int rate) in new[] { (15, 500_000), (9, 300_000) })
        {
            drives.Insert(0, Disk(sectors));
            foreach (int set in new[] { 250_000, 300_000, 500_000 })
            {
                drives.Controller.DataRate = set;
                byte[] memory = new byte[1024];
                byte[] results = Transfer(drives, memory, 1024, 0x46, 0x00, 0, 0, 1, 2, (byte)sectors, 0x2A, 0xFF);
                results[1].Should().Be(set == rate ? (byte)0 : (byte)1);
                memory[512].Should().Be(set == rate ? (byte)2 : (byte)0);
            }
        }
    }

    /// <summary>
    ///  A command there isn't gives a status of $80 and no interrupt.
    /// </summary>
    /// <param name="command">The command byte.</param>
    [TestMethod]
    [DataRow(0x00)]
    [DataRow(0x1F)]
    [DataRow(0x88)]
    [DataRow(0x65)]
    public void InvalidCommandsSaySo(int command)
    {
        Upd765FloppyDrives drives = Drives();
        Send(drives, (byte)command);
        drives.Controller.Interrupt.Should().BeFalse();
        Results(drives).Should().Equal(0x80);
    }
}
