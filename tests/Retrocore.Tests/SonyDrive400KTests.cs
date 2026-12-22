// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The 400K drive against Apple's specification, 699-0285-A (December 1984).
/// </summary>
[TestClass]
public class SonyDrive400KTests
{
    // Ten clocks a microsecond, so that at the track's own speed a cell is a little over 20.
    private const int ClocksPerMillisecond = 10_000;
    private const int CellsPerMinute = 489_600 * 60;
    private const double Cell = 1000.0 * ClocksPerMillisecond / 489_600;
    private const int BitsOnTrack0 = CellsPerMinute / 394;

    private static readonly byte[] s_tags = CreateBytes(800 * DiskCopyImage.TagSize, seed: 3);

    private static SonyDrive Drive(out DiskCopyImage disk)
    {
        SonyDrive drive = new(ClockRate.FromHertz(ClocksPerMillisecond * 1000), SonyDriveKind.SingleSided);
        disk = DiskCopyImage.Create("", CreateBytes(800 * DiskCopyImage.SectorSize, seed: 4), s_tags, formatByte: 0x02);
        drive.Insert(disk);
        Command(drive, line: 0x2);
        return drive;
    }

    private static byte[] CreateBytes(int count, int seed)
    {
        byte[] bytes = new byte[count];
        new Random(seed).NextBytes(bytes);
        return bytes;
    }

    private static bool Sense(SonyDrive drive, int line)
    {
        drive.SetLines(line & 7, select: (line & 8) != 0, enabled: true);
        return drive.Sense;
    }

    private static void Command(SonyDrive drive, int line)
    {
        drive.SetLines(line & 7, select: (line & 8) != 0, enabled: true);
        drive.SetLines((line & 7) | 8, select: (line & 8) != 0, enabled: true);
        drive.SetLines(line & 7, select: (line & 8) != 0, enabled: true);
    }

    // The bits that pass the head, from the first 1.
    private static byte[] Bits(SonyDrive drive, int count, double cell, bool select = false)
    {
        drive.SetLines(phases: 4, select, enabled: true);
        byte[] bits = new byte[(count + 7) / 8];
        for (int i = 0; i < 100; i++)
        {
            drive.Read((int)cell, out bool isFirst);
            if (isFirst) { break; }
        }

        bits[0] = 0x80;
        int end = (int)((count - 0.5) * cell);
        for (int time = 0; time < end;)
        {
            time += drive.Read(end - time, out bool pulse);
            int index = (int)Math.Round(time / cell);
            if (pulse) { bits[index >> 3] |= (byte)(0x80 >> (index & 7)); }
        }

        return bits;
    }

    /// <summary>
    ///  It has one side, steps in 12 ms, and has nothing on the lines the 800K drive adds.
    /// </summary>
    [TestMethod]
    public void LinesAreTheSingleSidedDrives()
    {
        SonyDrive drive = Drive(out DiskCopyImage disk);
        drive.Medium.Should().BeSameAs(disk);
        drive.Disk.Should().BeNull();
        Sense(drive, line: 0x6).Should().BeFalse("it has one side");
        Sense(drive, line: 0x7).Should().BeFalse("it is there");
        Command(drive, line: 0xC);
        Sense(drive, line: 0x3).Should().BeTrue();
        drive.Wait(1000 * ClocksPerMillisecond);
        Sense(drive, line: 0xE).Should().BeTrue();
        Sense(drive, line: 0xF).Should().BeFalse("Apple's drive status codes tell it from the 800K one by this");

        Command(drive, line: 0x1);
        drive.Wait((12 * ClocksPerMillisecond) - 1);
        Sense(drive, line: 0x1).Should().BeFalse();
        drive.Wait(1);
        Sense(drive, line: 0x1).Should().BeTrue();
        Command(drive, line: 0x7);
        drive.Ejected.Should().BeSameAs(disk);
        drive.Medium.Should().BeNull();
        drive.IsMotorOn.Should().BeFalse();
        Command(drive, line: 0x2);
        drive.IsMotorOn.Should().BeFalse("the motor doesn't start without a disk");
    }

    /// <summary>
    ///  The bits come as fast as the computer turns the disk, in proportion to the track's own speed, and the tachometer
    ///  gives the speed.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <param name="own">The track's own speed, in revolutions a minute.</param>
    /// <param name="speed">The speed the computer sets.</param>
    [TestMethod]
    [DataRow(0, 394, 394)]
    [DataRow(0, 394, 300)]
    [DataRow(15, 394, 590)]
    [DataRow(16, 429, 394)]
    [DataRow(79, 590, 610)]
    public void DiskTurnsAtTheSpeedSet(int track, int own, int speed)
    {
        SonyDrive drive = Drive(out DiskCopyImage disk);
        drive.Speed = speed;
        for (int i = 0; i < track; i++) { Command(drive, line: 0x1); }

        bool last = Sense(drive, line: 0xB);
        int pulses = 0;
        for (int time = 0; time < 1000 * ClocksPerMillisecond; time += ClocksPerMillisecond / 10)
        {
            drive.Wait(ClocksPerMillisecond / 10);
            bool now = drive.Sense;
            if (now && !last) { pulses++; }
            last = now;
        }

        pulses.Should().BeInRange(speed - 1, speed + 1);

        int count = CellsPerMinute / own;
        byte[] bits = Bits(drive, count, Cell * own / speed);
        DiskCopyImage read = DiskCopyImage.Create("", new byte[800 * 512], [], formatByte: 0x02);
        int sectors = DiskCopyImage.SectorsOnTrack(track);
        SonyGcrTrack.ReadSectors(bits, count, read, track, side: 0).Should().Be(sectors);
        for (int sector = 0; sector < sectors; sector++)
        {
            read.SectorData(track, 0, sector).SequenceEqual(disk.SectorData(track, 0, sector)).Should().BeTrue();
            read.SectorTags(track, 0, sector).SequenceEqual(disk.SectorTags(track, 0, sector)).Should().BeTrue();
        }
    }

    /// <summary>
    ///  There is no upper head, though the disk has two sides.
    /// </summary>
    [TestMethod]
    public void NothingReadsTheOtherSide()
    {
        SonyDrive drive = Drive(out _);
        drive.Insert(DiskCopyImage.Create("", CreateBytes(1600 * 512, seed: 5), [], formatByte: 0x22));
        Command(drive, line: 0x2);
        Bits(drive, count: 1000, Cell, select: true).Skip(1).Should().AllBeEquivalentTo(expectation: (byte)0);
        Bits(drive, count: 1000, Cell).Skip(1).Should().Contain(value => value != 0);
    }

    /// <summary>
    ///  What is written goes in the image, tags too.
    /// </summary>
    [TestMethod]
    public void WritesKeepTheTags()
    {
        SonyDrive drive = Drive(out DiskCopyImage disk);
        byte[] data = CreateBytes(800 * 512, seed: 6);
        byte[] tags = CreateBytes(800 * DiskCopyImage.TagSize, seed: 7);
        DiskCopyImage written = DiskCopyImage.Create("", data, tags, formatByte: 0x02);
        byte[] track = SonyGcrTrack.Build(written, track: 0, side: 0, BitsOnTrack0);
        drive.SetLines(phases: 4, select: false, enabled: true);
        for (int i = 0; i < BitsOnTrack0; i++)
        {
            drive.Write(clocks: 20, (track[i >> 3] & (0x80 >> (i & 7))) != 0);
        }

        drive.IsWriting.Should().BeTrue();
        disk.IsDirty.Should().BeFalse();
        drive.Read(clocks: 1, out _);
        drive.IsWriting.Should().BeFalse();
        disk.IsDirty.Should().BeTrue();
        for (int sector = 0; sector < 12; sector++)
        {
            disk.SectorData(0, 0, sector).SequenceEqual(written.SectorData(0, 0, sector)).Should().BeTrue();
            disk.SectorTags(0, 0, sector).SequenceEqual(written.SectorTags(0, 0, sector)).Should().BeTrue();
        }
    }
}
