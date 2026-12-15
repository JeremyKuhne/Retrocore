// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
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

        DiskCopyImage disk = Blank();
        drive.Insert(disk);
        Sense(drive, 0x8).Should().BeFalse();
        Sense(drive, 0x3).Should().BeFalse("inserting a disk clears the change flag");
        Sense(drive, 0x9).Should().BeTrue("it isn't write-protected");
        disk.IsWriteProtected = true;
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
    ///  The disk turns a bit cell every 8 clocks, a revolution of <see cref="LisaSonyDrive.BitCount"/> bits, and at the
    ///  speed byte the program starts tracks 0-15 with, the tachometer's 60 periods turn 0.3% slower.
    /// </summary>
    [TestMethod]
    public void DiskTurns()
    {
        LisaSonyDrive drive = new() { Speed = 0xD5 };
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
        changes.Should().Be(119, "the tachometer turns 0.3% slower than the bits");
    }

    /// <summary>
    ///  The tachometer turns at the speed byte's speed: each byte the program starts a zone
    ///  with (<c>$1139</c>) gives a count, six periods of a 36-cycle loop at 2 MHz, in that zone's window
    ///  (<c>$1100</c>).
    /// </summary>
    /// <param name="speed">The speed byte.</param>
    /// <param name="low">The window's lowest count.</param>
    /// <param name="high">The window's highest count.</param>
    [TestMethod]
    [DataRow(0xD5, 803, 835)]
    [DataRow(0xC0, 738, 766)]
    [DataRow(0xA7, 668, 695)]
    [DataRow(0x89, 599, 624)]
    [DataRow(0x64, 533, 555)]
    public void TachometerFollowsTheSpeedByte(int speed, int low, int high)
    {
        LisaSonyDrive drive = new() { Speed = (byte)speed };
        drive.Insert(Blank());
        Run(drive, 0x2);
        drive.SetLines(0x3, select: true);

        // Six periods from a rising edge, in state machine clocks: a count's 36 cycles at 2 MHz are 72 at 4 MHz.
        int clocks = 0;
        int edges = 0;
        bool tachometer = drive.Sense;
        while (edges < 7)
        {
            drive.Tick(writing: false, flux: false);
            if (edges > 0)
            {
                clocks++;
            }

            if (drive.Sense != tachometer)
            {
                tachometer = !tachometer;
                if (tachometer)
                {
                    edges++;
                }
            }
        }

        (clocks / 72).Should().BeInRange(low, high);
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

        LisaSonyDrive locked = new();
        DiskCopyImage kept = Blank();
        kept.IsWriteProtected = true;
        locked.Insert(kept);
        Run(locked, 0x2);
        Write(locked, track, bits);
        locked.Activity.Should().Be(DeviceActivity.Reading, "a write-protected disk records nothing");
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

    /// <summary>
    ///  The drive is a media slot: each mount is a new generation, it shows the disk's label, format, lock and unsaved
    ///  changes, and reading its medium reads back a track still being written.
    /// </summary>
    [TestMethod]
    public void IsAMediaSlot()
    {
        LisaSonyDrive drive = new();
        drive.Media.Should().BeNull();
        drive.Activity.Should().Be(DeviceActivity.Idle);
        int empty = drive.MountGeneration;

        DiskCopyImage disk = Blank();
        drive.Insert(disk, "boot.image", "IMAGE");
        int mounted = drive.MountGeneration;
        mounted.Should().NotBe(empty);
        drive.Media.Should().Be(new MediaState("boot.image", "IMAGE", WriteProtected: false, Changed: false));

        drive.SetWriteProtected(writeProtected: true);
        disk.IsWriteProtected.Should().BeTrue();
        drive.Media.Should().Be(new MediaState("boot.image", "IMAGE", WriteProtected: true, Changed: false));
        drive.SetWriteProtected(writeProtected: false);

        Run(drive, 0x2);
        drive.Head.Should().Be(new DiskHead(Motor: true, Selected: true, Track: 0, Side: 0, Sector: null));
        drive.Activity.Should().Be(DeviceActivity.Reading);
        int bits = LisaSonyDrive.BitCount(0);
        byte[] data = new byte[512];
        data[0] = 0x5A;
        DiskCopyImage changed = Blank();
        changed.WriteSector(0, 0, 0, new byte[12], data);
        Write(drive, SonyGcrTrack.Build(changed, 0, 0, bits), bits);
        drive.Activity.Should().Be(DeviceActivity.Writing);
        disk.IsDirty.Should().BeFalse("the write hasn't ended");
        drive.Media.Should().Be(
            new MediaState("boot.image", "IMAGE", WriteProtected: false, Changed: true),
            "the track holds written bits");

        long version = disk.Version;
        drive.Medium.Should().BeSameAs(disk);
        disk.SectorData(0, 0, 0).ToArray().Should().Equal(data, "reading the medium read the track back");
        disk.Version.Should().BeGreaterThan(version);

        drive.Saved("copy.dc42", "DC42", whole: true);
        drive.Media.Should().Be(new MediaState("copy.dc42", "DC42", WriteProtected: false, Changed: false));
        drive.MountGeneration.Should().Be(mounted, "saving doesn't change the mount");

        Action wrong = () => drive.Mount(new TaggedBlockDevice(1, 20), "x", "y");
        wrong.Should().Throw<ArgumentException>();
        drive.Unmount().Should().BeSameAs(disk);
        drive.MountGeneration.Should().NotBe(mounted);
        drive.Media.Should().BeNull();
        drive.Mount(disk, "boot.image", "IMAGE");
        drive.Medium.Should().BeSameAs(disk);
        Action saveEmpty = () => new LisaSonyDrive().Saved("x", "y", whole: true);
        saveEmpty.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  The 800K drive of Sun Remarketing's upgrade says it has two sides (register 6), reads the side SEL picks,
    ///  turns each zone at the Macintosh 800K drive's speed, and reads nothing on side 1 of a single-sided disk. The
    ///  400K drive refuses an 800K disk, and can't take the place of an 800K drive that holds one.
    /// </summary>
    [TestMethod]
    public void DoubleSidedDriveReadsEitherSide()
    {
        LisaSonyDrive drive = new() { IsDoubleSided = true };
        drive.Info.Sides.Should().Be(2);
        Sense(drive, 0x6).Should().BeTrue("it has two sides");

        byte[] data = new byte[512];
        data[0] = 0xA5;
        DiskCopyImage disk = DiskCopyImage.Create("Two", new byte[819_200], [], formatByte: 0x22);
        disk.WriteSector(0, 1, 0, new byte[12], data);
        drive.Insert(disk);
        Run(drive, 0x2);

        // 394 rpm in the outer zone: 30,000,000 / 394 cells of 2 microseconds a revolution.
        int bits = 76_142;
        byte[] track = SonyGcrTrack.Build(disk, 0, 1, bits);
        track.Should().NotEqual(SonyGcrTrack.Build(disk, 0, 0, bits));
        drive.SetLines(0, select: true);
        drive.Side.Should().Be(1);
        drive.Head.Side.Should().Be(1);
        for (int bit = 0; bit < bits; bit++)
        {
            bool one = (track[bit >> 3] & (0x80 >> (bit & 7))) != 0;
            drive.Tick(writing: false, flux: false).Should().Be(one, $"bit {bit}");
            for (int clock = 1; clock < 8; clock++)
            {
                drive.Tick(writing: false, flux: false);
            }
        }

        drive.BitPosition.Should().Be(0, "the revolution has ended");

        LisaSonyDrive single = new() { IsDoubleSided = true };
        single.Insert(Blank());
        Run(single, 0x2);
        single.SetLines(0, select: true);
        for (int tick = 0; tick < 8 * 1000; tick++)
        {
            single.Tick(writing: false, flux: false).Should().BeFalse("side 1 of a 400K disk holds nothing");
        }

        Action refused = () => new LisaSonyDrive().Insert(disk);
        refused.Should().Throw<ArgumentException>();
        Action narrowed = () => drive.IsDoubleSided = false;
        narrowed.Should().Throw<InvalidOperationException>();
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
