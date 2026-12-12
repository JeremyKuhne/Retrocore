// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Lisa;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa 2's Sony drive: its registers, its commands and its turning disk.
/// </summary>
[TestClass]
public class LisaSonyDriveTests
{
    private const int Strobe = 8;

    /// <summary>
    ///  The registers read as MAME's Macintosh drive's, with no disk and then with one.
    /// </summary>
    [TestMethod]
    public void RegistersReport()
    {
        LisaSonyDrive drive = new();
        Sense(drive, 0x7).Should().BeFalse("a drive is there");
        Sense(drive, 0x6).Should().BeFalse("it has one side");
        Sense(drive, 0x8).Should().BeTrue("no disk is in");
        Sense(drive, 0x2).Should().BeTrue("the motor is off");
        Sense(drive, 0xA).Should().BeFalse("the head is on track 0");
        Sense(drive, 0xE).Should().BeTrue("it isn't ready");
        Sense(drive, 0x1).Should().BeTrue("no step is under way");
        Sense(drive, 0x3).Should().BeTrue("the change flag starts set");

        drive.Insert(Blank());
        Sense(drive, 0x8).Should().BeFalse();
        Sense(drive, 0x3).Should().BeFalse("inserting a disk clears the change flag");
        Sense(drive, 0x9).Should().BeTrue("it isn't write-protected");
        drive.IsWriteProtected = true;
        Sense(drive, 0x9).Should().BeFalse();
        Run(drive, 0x2);
        Sense(drive, 0x2).Should().BeFalse();
        Sense(drive, 0xE).Should().BeFalse("it is ready");
    }

    /// <summary>
    ///  Command 0 sets the direction inward, 4 outward, and 1 steps, the head staying on tracks 0-79.
    /// </summary>
    [TestMethod]
    public void Steps()
    {
        LisaSonyDrive drive = new();
        Run(drive, 0x4);
        drive.StepsOutward.Should().BeTrue();
        Sense(drive, 0x0).Should().BeTrue();
        Run(drive, 0x1);
        drive.Track.Should().Be(0);
        Run(drive, 0x0);
        Sense(drive, 0x0).Should().BeFalse();
        for (int i = 0; i < 100; i++)
        {
            Run(drive, 0x1);
        }

        drive.Track.Should().Be(79);
        Sense(drive, 0xA).Should().BeTrue();
        Run(drive, 0x4);
        Run(drive, 0x1);
        drive.Track.Should().Be(78);
    }

    /// <summary>
    ///  A command runs on LSTRB's rising edge only.
    /// </summary>
    [TestMethod]
    public void CommandsRunOnTheStrobe()
    {
        LisaSonyDrive drive = new();
        drive.Insert(Blank());
        drive.SetLines(0x2, select: false);
        drive.IsMotorOn.Should().BeFalse();
        drive.SetLines(0x2 | Strobe, select: false);
        drive.IsMotorOn.Should().BeTrue();
        drive.SetLines(0x6 | Strobe, select: false);
        drive.IsMotorOn.Should().BeTrue("LSTRB didn't rise again");
        drive.SetLines(0x6, select: false);
        drive.SetLines(0x6 | Strobe, select: false);
        drive.IsMotorOn.Should().BeFalse();
        Run(drive, 0x7);
        drive.Disk.Should().BeNull("command 7 ejects");
        Sense(drive, 0x3).Should().BeTrue("an eject sets the change flag");
        Run(drive, 0xC);
        Sense(drive, 0x3).Should().BeFalse("the controller cleared it");
    }

    /// <summary>
    ///  The disk turns a bit cell every 8 clocks, a revolution of <see cref="LisaSonyDrive.BitCount"/> bits, with 60
    ///  tachometer periods.
    /// </summary>
    [TestMethod]
    public void DiskTurns()
    {
        LisaSonyDrive drive = new();
        DiskCopyImage disk = Blank();
        drive.Insert(disk);
        drive.Tick(writing: false, flux: false).Should().BeFalse("the motor is off");
        Run(drive, 0x2);
        int bits = LisaSonyDrive.BitCount(0);
        bits.Should().Be(73_710);
        LisaSonyDrive.BitCount(79).Should().Be(48_960);
        byte[] track = SonyGcrTrack.Build(disk, 0, 0, bits);
        drive.SetLines(0x3, select: true);
        int changes = 0;
        bool tachometer = drive.Sense;
        for (int bit = 0; bit < bits; bit++)
        {
            bool one = (track[bit >> 3] & (0x80 >> (bit & 7))) != 0;
            drive.Tick(writing: false, flux: false).Should().Be(one, $"bit {bit}");
            for (int clock = 1; clock < 8; clock++)
            {
                drive.Tick(writing: false, flux: false).Should().BeFalse();
            }

            if (drive.Sense != tachometer)
            {
                tachometer = !tachometer;
                changes++;
            }
        }

        drive.BitPosition.Should().Be(0);
        changes.Should().Be(120);
    }

    /// <summary>
    ///  While writing, each cell takes a 1 if the write data line changed during it; the drive reads the written bits
    ///  from then on and, when the write ends, reads the track's sectors back into the disk. A write-protected disk
    ///  keeps its sectors.
    /// </summary>
    [TestMethod]
    public void WritesBits()
    {
        LisaSonyDrive drive = new();
        DiskCopyImage disk = Blank();
        drive.Insert(disk);
        Run(drive, 0x2);
        int bits = LisaSonyDrive.BitCount(0);

        // A copy of the track with sector 0's first data byte changed, written over the whole revolution.
        byte[] data = new byte[512];
        data[0] = 0xC3;
        DiskCopyImage changed = Blank();
        changed.WriteSector(0, 0, 0, new byte[12], data);
        byte[] track = SonyGcrTrack.Build(changed, 0, 0, bits);
        Write(drive, track, bits);
        disk.IsDirty.Should().BeFalse("the write hasn't ended");

        // The first clock of bit 0 ends the last cell's window and the write.
        for (int bit = 0; bit < bits; bit++)
        {
            bool one = (track[bit >> 3] & (0x80 >> (bit & 7))) != 0;
            drive.Tick(writing: false, flux: false).Should().Be(one, $"bit {bit}");
            for (int clock = 1; clock < 8; clock++)
            {
                drive.Tick(writing: false, flux: false);
            }
        }

        Run(drive, 0x6);
        disk.IsDirty.Should().BeTrue();
        disk.SectorData(0, 0, 0).ToArray().Should().Equal(data);

        LisaSonyDrive locked = new() { IsWriteProtected = true };
        DiskCopyImage kept = Blank();
        locked.Insert(kept);
        Run(locked, 0x2);
        Write(locked, track, bits);
        Run(locked, 0x6);
        kept.IsDirty.Should().BeFalse("the disk is write-protected");
    }

    /// <summary>
    ///  A track written and not yet read back reaches its disk when the disk is ejected or another goes in, and a
    ///  write window open at the eject doesn't land on the next disk.
    /// </summary>
    [TestMethod]
    public void EjectAndInsertReadBackTheTrack()
    {
        int bits = LisaSonyDrive.BitCount(0);
        byte[] data = new byte[512];
        data[0] = 0x3C;
        DiskCopyImage changed = Blank();
        changed.WriteSector(0, 0, 0, new byte[12], data);
        byte[] track = SonyGcrTrack.Build(changed, 0, 0, bits);

        LisaSonyDrive drive = new();
        DiskCopyImage first = Blank();
        drive.Insert(first);
        Run(drive, 0x2);
        Write(drive, track, bits);
        drive.Tick(writing: false, flux: false);
        first.IsDirty.Should().BeTrue("the write ended");

        DiskCopyImage second = Blank();
        drive.Insert(second);
        Write(drive, track, bits);
        drive.Eject().Should().BeSameAs(second);
        second.IsDirty.Should().BeTrue("the eject read the track back");
        second.SectorData(0, 0, 0).ToArray().Should().Equal(data);

        DiskCopyImage third = Blank();
        drive.Insert(third);
        Write(drive, track, bits);
        DiskCopyImage fourth = Blank();
        drive.Insert(fourth);
        third.SectorData(0, 0, 0).ToArray().Should().Equal(data, "inserting another disk read the track back");
        for (int i = 0; i < 8 * bits; i++)
        {
            drive.Tick(writing: false, flux: false);
        }

        fourth.IsDirty.Should().BeFalse("no write reached the new disk");
    }

    // Writes a revolution: the write data line changes once in each cell that holds a 1, at its fourth clock. The
    // last cell's window ends at the next cell's first clock.
    private static void Write(LisaSonyDrive drive, byte[] track, int bits)
    {
        for (int bit = 0; bit < bits; bit++)
        {
            bool one = (track[bit >> 3] & (0x80 >> (bit & 7))) != 0;
            for (int clock = 0; clock < 8; clock++)
            {
                drive.Tick(writing: true, flux: one && clock == 3);
            }
        }
    }

    private static DiskCopyImage Blank() => DiskCopyImage.Create("Blank", new byte[409_600], [], formatByte: 2);

    // Reads a register: SEL is its bit 3, CA2-CA0 its low bits.
    private static bool Sense(LisaSonyDrive drive, int register)
    {
        drive.SetLines(register & 7, select: register >= 8);
        return drive.Sense;
    }

    // Runs a command: selects it, then raises LSTRB and lowers it.
    private static void Run(LisaSonyDrive drive, int command)
    {
        drive.SetLines(command & 7, select: command >= 8);
        drive.SetLines((command & 7) | Strobe, select: command >= 8);
        drive.SetLines(command & 7, select: command >= 8);
    }
}
