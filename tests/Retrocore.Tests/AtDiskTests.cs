// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The AT's fixed disk and diskette drive adapter, against IBM's description of its registers and commands.
/// </summary>
[TestClass]
public class AtDiskTests
{
    private const byte Ready = 0x50;
    private const byte DataRequest = 0x08;

    /// <summary>
    ///  Each blank is a type of the BIOS's table, and an image of another size is the largest type that it holds.
    /// </summary>
    [TestMethod]
    public void ImagesHaveTypes()
    {
        AtFixedDisk drive = new AtFixedDiskAdapter(() => { }).Drives[0];
        (drive.Type, drive.Cylinders, drive.Heads).Should().Be((0, 0, 0));
        (string Id, int Type, int Cylinders, int Heads)[] expected =
            [("10MB", 1, 306, 4), ("20MB", 2, 615, 4), ("30MB", 8, 733, 5), ("44MB", 14, 733, 7), ("117MB", 9, 900, 15)];

        drive.Info.Blanks.Select(blank => blank.Id).Should().Equal(expected.Select(blank => blank.Id));
        foreach ((string id, int type, int cylinders, int heads) in expected)
        {
            drive.Mount(drive.CreateBlank(id, size: null), id, "img");
            (drive.Type, drive.Cylinders, drive.Heads).Should().Be((type, cylinders, heads));
            drive.BlockCount.Should().Be(cylinders * heads * 17);
        }

        drive.Insert(Blocks((615 * 4 * 17) + 100));
        drive.Type.Should().Be(2);
        drive.Insert(Blocks(50));
        drive.Type.Should().Be(1);
        drive.Eject();
        drive.Type.Should().Be(0);

        Action wrongKind = () => drive.CreateBlank("MB", 5);
        Action wrongSize = () => drive.CreateBlank("20MB", 5);
        wrongKind.Should().Throw<ArgumentException>();
        wrongSize.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A read of many sectors crosses tracks and cylinders, with an interrupt for each sector and none at the end.
    /// </summary>
    [TestMethod]
    public void ReadCrossesCylinders()
    {
        AtFixedDiskAdapter adapter = Create(out MemoryBlockDevice disk);
        uint first = (((9 * 4) + 3) * 17) + 15;
        byte[] data = new byte[512];
        for (uint index = 0; index < 4; index++)
        {
            data.AsSpan().Fill((byte)(0x10 + index));
            disk.WriteBlock(first + index, data);
        }

        SetTaskFile(adapter, count: 4, sector: 16, cylinder: 9, head: 3);
        adapter.WritePort(7, 0x20);
        adapter.Status.Should().Be(0x80);
        adapter.ReadPort(3).Should().Be(0x80);
        for (int index = 0; index < 4; index++)
        {
            Await(adapter);
            adapter.Status.Should().Be(Ready | DataRequest);
            for (int word = 0; word < 256; word++)
            {
                adapter.ReadData(isWord: true).Should().Be((ushort)((0x10 + index) * 0x101));
            }
        }

        adapter.Status.Should().Be(Ready);
        Run(adapter, 20);
        adapter.Interrupt.Should().BeFalse();
        Registers(adapter).Should().Be((0, 2, 10, 0xA0));
        adapter.Drives[0].Cylinder.Should().Be(10);
        adapter.Drives[0].LastBlock.Should().Be(first + 3);
    }

    /// <summary>
    ///  The status takes the interrupt away when it is read after a sector's data, with the next one on its way, as the
    ///  AT's BIOS reads it. DOS's boot sector reads four sectors at once.
    /// </summary>
    [TestMethod]
    public void BusyStatusClearsInterrupt()
    {
        AtFixedDiskAdapter adapter = Create(out _);
        SetTaskFile(adapter, count: 2, sector: 1, cylinder: 0, head: 0);
        adapter.WritePort(7, 0x20);
        while (!adapter.Interrupt) { adapter.Advance(4); }
        for (int word = 0; word < 256; word++) { adapter.ReadData(isWord: true); }
        adapter.Interrupt.Should().BeTrue();
        adapter.ReadPort(6).Should().Be(0x80);
        adapter.Interrupt.Should().BeTrue();
        adapter.ReadPort(7).Should().Be(0x80);
        adapter.Interrupt.Should().BeFalse();
        Await(adapter);
        adapter.Status.Should().Be(Ready | DataRequest);
    }

    /// <summary>
    ///  A write asks for its first sector with no interrupt, for the others with one, and ends with one.
    /// </summary>
    [TestMethod]
    public void WriteAsksForEachSector()
    {
        AtFixedDiskAdapter adapter = Create(out MemoryBlockDevice disk);
        SetTaskFile(adapter, count: 2, sector: 1, cylinder: 0, head: 0);
        adapter.WritePort(7, 0x30);
        adapter.Interrupt.Should().BeFalse();
        for (int index = 0; index < 2; index++)
        {
            adapter.Status.Should().Be(Ready | DataRequest);
            for (int word = 0; word < 256; word++) { adapter.WriteData((ushort)(0x4321 + index), isWord: true); }
            adapter.Status.Should().Be(0x80);
            Await(adapter);
        }

        adapter.Status.Should().Be(Ready);
        byte[] data = new byte[512];
        disk.ReadBlock(1, data);
        data[..4].Should().Equal(0x22, 0x43, 0x22, 0x43);
        disk.ReadBlock(2, data);
        data.Should().OnlyContain(value => value == 0);

        // A locked image is a write fault.
        adapter.Drives[0].SetWriteProtected(writeProtected: true);
        SetTaskFile(adapter, count: 1, sector: 1, cylinder: 0, head: 0);
        adapter.WritePort(7, 0x30);
        for (int word = 0; word < 256; word++) { adapter.WriteData(0, isWord: true); }
        Await(adapter);
        adapter.Status.Should().Be(Ready | 0x21);
        adapter.ReadPort(1).Should().Be(0x04);
    }

    /// <summary>
    ///  Commands fail as the manual says: no such sector, no such command, and no drive.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <param name="drive">The drive.</param>
    /// <param name="cylinder">The cylinder.</param>
    /// <param name="head">The head.</param>
    /// <param name="sector">The sector.</param>
    /// <param name="error">The error register.</param>
    /// <param name="status">The status.</param>
    [TestMethod]
    [DataRow(0x20, 0, 0, 0, 18, 0x10, 0x51)]
    [DataRow(0x20, 0, 0, 0, 0, 0x10, 0x51)]
    [DataRow(0x40, 0, 0, 4, 1, 0x10, 0x51)]
    [DataRow(0x20, 0, 615, 0, 1, 0x10, 0x51)]
    [DataRow(0x24, 0, 0, 0, 1, 0x04, 0x51)]
    [DataRow(0x80, 0, 0, 0, 1, 0x04, 0x51)]
    [DataRow(0x10, 1, 0, 0, 1, 0x04, 0x01)]
    public void CommandsFail(int command, int drive, int cylinder, int head, int sector, int error, int status)
    {
        AtFixedDiskAdapter adapter = Create(out _);
        SetTaskFile(adapter, count: 1, (byte)sector, cylinder, head, drive);
        adapter.WritePort(7, (byte)command);
        Await(adapter);
        adapter.Status.Should().Be((byte)status);
        adapter.ReadPort(1).Should().Be((byte)error);
    }

    /// <summary>
    ///  Seeks take IBM's times and 12 ms to settle, a verify reads with one interrupt, and a format clears its track.
    /// </summary>
    [TestMethod]
    public void OtherCommands()
    {
        AtFixedDiskAdapter adapter = Create(out MemoryBlockDevice disk);
        foreach ((int cylinder, int milliseconds) in new[] { (614, 97), (409, 52), (410, 14) })
        {
            SetTaskFile(adapter, count: 0, sector: 0, cylinder, head: 0);
            adapter.WritePort(7, 0x70);
            Await(adapter).Should().BeInRange(milliseconds - 1, milliseconds);
            adapter.Drives[0].Cylinder.Should().Be(cylinder);
        }

        adapter.WritePort(7, 0x10);
        Await(adapter);
        adapter.Drives[0].Cylinder.Should().Be(0);

        SetTaskFile(adapter, count: 34, sector: 1, cylinder: 0, head: 0);
        adapter.WritePort(7, 0x40);
        Await(adapter).Should().BeInRange(80, 140);
        Registers(adapter).Should().Be((0, 17, 0, 0xA1));

        byte[] data = new byte[512];
        data.AsSpan().Fill(0xAA);
        disk.WriteBlock(16, data);
        disk.WriteBlock(17, data);
        disk.WriteBlock(34, data);
        SetTaskFile(adapter, count: 17, sector: 1, cylinder: 0, head: 1);
        adapter.WritePort(7, 0x50);
        for (int word = 0; word < 256; word++) { adapter.WriteData(0, isWord: true); }
        Await(adapter);
        disk.ReadBlock(17, data);
        data.Should().OnlyContain(value => value == 0);
        disk.ReadBlock(16, data);
        data.Should().OnlyContain(value => value == 0xAA);
        disk.ReadBlock(34, data);
        data.Should().OnlyContain(value => value == 0xAA);
    }

    /// <summary>
    ///  A long read gives the sector's data a word at a time and its four ECC bytes one at a time. They are what the
    ///  polynomial gives: the code of the data and its own code is 0.
    /// </summary>
    [TestMethod]
    public void LongReadHasErrorCode()
    {
        AtFixedDiskAdapter adapter = Create(out MemoryBlockDevice disk);
        byte[] data = [.. Enumerable.Range(0, 512).Select(index => (byte)(index * 7))];
        disk.WriteBlock(0, data);
        SetTaskFile(adapter, count: 1, sector: 1, cylinder: 0, head: 0);
        adapter.WritePort(7, 0x22);
        Await(adapter);
        for (int word = 0; word < 256; word++) { adapter.ReadData(isWord: true); }
        adapter.Status.Should().Be(Ready | DataRequest);
        byte[] code = [adapter.ReadPort(0), adapter.ReadPort(0), adapter.ReadPort(0), adapter.ReadPort(0)];
        adapter.Status.Should().Be(Ready);

        // X32 + X28 + X26 + X19 + X17 + X10 + X6 + X2 + 1.
        uint polynomial = 0;
        foreach (int power in new[] { 28, 26, 19, 17, 10, 6, 2, 0 }) { polynomial |= 1u << power; }
        uint remainder = uint.MaxValue;
        foreach (byte value in (byte[])[0xA1, 0xF8, .. data, .. code])
        {
            for (int bit = 7; bit >= 0; bit--)
            {
                bool top = (remainder >> 31 & 1) != (value >> bit & 1);
                remainder = remainder << 1 ^ (top ? polynomial : 0);
            }
        }

        remainder.Should().Be(0);
    }

    /// <summary>
    ///  The fixed disk register turns the interrupt off and resets the controller, whose test leaves 1 in the error
    ///  register with no interrupt; the diagnose command ends with one. Heads from 8 need the register's bit 3, without
    ///  which head 9 is head 1.
    /// </summary>
    [TestMethod]
    public void FixedDiskRegister()
    {
        AtFixedDiskAdapter adapter = Create(out _);
        SetTaskFile(adapter, count: 1, sector: 1, cylinder: 0, head: 0);
        adapter.WriteControl(0x02);
        adapter.WritePort(7, 0x20);
        Run(adapter, 60);
        adapter.Interrupt.Should().BeFalse();
        adapter.WriteControl(0x00);
        adapter.Interrupt.Should().BeTrue();
        adapter.ReadPort(7).Should().Be(Ready | DataRequest);
        adapter.Interrupt.Should().BeFalse();

        adapter.WriteControl(0x04);
        adapter.Status.Should().Be(0x80);
        Run(adapter, 10);
        adapter.Status.Should().Be(0x80);
        adapter.WriteControl(0x00);
        Run(adapter, 10);
        (adapter.Status, adapter.ReadPort(1), adapter.Interrupt).Should().Be((Ready, 0x01, false));
        adapter.WritePort(7, 0x90);
        Await(adapter);
        adapter.ReadPort(1).Should().Be(0x01);

        adapter.Drives[0].Mount(adapter.Drives[0].CreateBlank("117MB", size: null), "large", "img");
        MemoryBlockDevice large = adapter.Drives[0].Disk ?? throw new InvalidOperationException();
        large.WriteBlock(9 * 17, [.. Enumerable.Repeat((byte)0x5A, 512)]);
        large.WriteBlock(1 * 17, [.. Enumerable.Repeat((byte)0x11, 512)]);
        foreach ((byte control, ushort expected) in new (byte, ushort)[] { (0x00, 0x1111), (0x08, 0x5A5A) })
        {
            adapter.WriteControl(control);
            SetTaskFile(adapter, count: 1, sector: 1, cylinder: 0, head: 9);
            adapter.WritePort(7, 0x20);
            Await(adapter);
            adapter.ReadData(isWord: true).Should().Be(expected);
        }
    }

    /// <summary>
    ///  A 1.2 MB drive finds a 40-track disk's tracks at every other step, and between them nothing; a disk of its own
    ///  has one at each.
    /// </summary>
    [TestMethod]
    public void HeadsStepTwiceForOldDisks()
    {
        AtDisketteAdapter adapter = new(AtDriveKind.HighCapacity);
        FloppyDisk old = new();
        FloppyDisk high = new();
        for (byte cylinder = 0; cylinder < 80; cylinder++)
        {
            for (byte sector = 1; sector <= 15; sector++)
            {
                high.Add(cylinder, 0, new(cylinder, 0, sector, new byte[512], doubleDensity: true));
                if (cylinder < 40 && sector <= 9)
                {
                    old.Add(cylinder, 0, new(cylinder, 0, sector, new byte[512], doubleDensity: true));
                }
            }
        }

        adapter.WritePort(2, 0x1C);
        IUpd765Drive drive = ((IUpd765Board)adapter.Drives).Drive(0) ?? throw new InvalidOperationException();
        adapter.Slots[0].Insert(old, "old", "img");
        drive.Sectors(0, 300_000).Should().HaveCount(9);
        drive.Sectors(0, 250_000).Should().BeEmpty();
        drive.Step(inward: true);
        drive.Sectors(0, 300_000).Should().BeEmpty();
        drive.Step(inward: true);
        drive.Sectors(0, 300_000)[0].Track.Should().Be(1);

        adapter.Slots[0].Insert(high, "high", "img");
        drive.Sectors(0, 500_000)[0].Track.Should().Be(2);
        drive.Step(inward: true);
        drive.Sectors(0, 500_000)[0].Track.Should().Be(3);
        drive.Sectors(0, 300_000).Should().BeEmpty();
    }

    /// <summary>
    ///  A command whose disk is changed ends as aborted, and the new disk keeps what it has. The other drive's disk
    ///  doesn't matter to it.
    /// </summary>
    [TestMethod]
    public void ChangedDiskEndsCommand()
    {
        foreach (byte command in new byte[] { 0x20, 0x30, 0x50 })
        {
            AtFixedDiskAdapter adapter = Create(out _);
            SetTaskFile(adapter, count: 2, sector: 1, cylinder: 0, head: 0);
            adapter.WritePort(7, command);
            for (int word = 0; word < 256; word++) { adapter.WriteData(0x5555, isWord: true); }
            adapter.Drives[1].Insert(Blocks(50));
            adapter.Status.Should().Be(0x80);

            MemoryBlockDevice other = Blocks(615 * 4 * 17);
            byte[] data = [.. Enumerable.Repeat((byte)0xAA, 512)];
            other.WriteBlock(1, data);
            other.WriteBlock(0, data);
            adapter.Drives[0].Insert(other);
            Await(adapter);
            adapter.Status.Should().Be(Ready | 0x01);
            adapter.ReadPort(1).Should().Be(0x04);
            Run(adapter, 100);
            for (uint block = 0; block < 2; block++)
            {
                other.ReadBlock(block, data);
                data.Should().OnlyContain(value => value == 0xAA);
            }
        }
    }

    /// <summary>
    ///  Formatting at every other step makes a disk of 40 tracks, also of one that had 80, and at every step one of 80.
    /// </summary>
    [TestMethod]
    public void FormatMakesThePitch()
    {
        AtDisketteAdapter adapter = new(AtDriveKind.HighCapacity);
        adapter.WritePort(2, 0x1C);
        FloppyDisk disk = new();
        adapter.Slots[0].Insert(disk, "disk", "img");
        IUpd765Drive drive = ((IUpd765Board)adapter.Drives).Drive(0) ?? throw new InvalidOperationException();
        foreach ((int step, int sectors) in new[] { (1, 15), (2, 9), (1, 15) })
        {
            while (!drive.IsTrackZero) { drive.Step(inward: false); }
            for (byte cylinder = 0; cylinder < 80 / step; cylinder++)
            {
                for (byte head = 0; head < 2; head++)
                {
                    drive.Format(head, [.. Enumerable.Range(1, sectors).Select(sector =>
                        new FloppySector(cylinder, head, (byte)sector, new byte[512], doubleDensity: true))]);
                }

                for (int count = 0; count < step; count++) { drive.Step(inward: true); }
            }

            disk.Cylinders.Should().Be(80 / step);
            disk.Tracks().Should().OnlyContain(track =>
                track.Sectors.Count == sectors && track.Sectors[0].Track == track.Cylinder);
        }
    }

    /// <summary>
    ///  Port <c>3F7h</c> says that the door has been open until the heads move, and always for an empty drive, while
    ///  the drive's motor runs. The 360 KB drive has no such line.
    /// </summary>
    [TestMethod]
    public void DiskChange()
    {
        AtDisketteAdapter adapter = new(AtDriveKind.HighCapacity);
        adapter.WritePort(2, 0x1C);
        IUpd765Drive drive = ((IUpd765Board)adapter.Drives).Drive(0) ?? throw new InvalidOperationException();
        adapter.ReadPort(7).Should().Be(0xFF);
        drive.Step(inward: true);
        adapter.ReadPort(7).Should().Be(0xFF);
        adapter.Slots[0].Insert(new(), "disk", "img");
        adapter.ReadPort(7).Should().Be(0xFF);
        drive.Step(inward: true);
        adapter.ReadPort(7).Should().Be(0x7F);
        adapter.Slots[0].Eject();
        adapter.ReadPort(7).Should().Be(0xFF);
        adapter.WritePort(2, 0x0C);
        adapter.ReadPort(7).Should().Be(0x7F);

        adapter = new(AtDriveKind.DoubleSided);
        adapter.WritePort(2, 0x1C);
        adapter.ReadPort(7).Should().Be(0x7F);
    }

    /// <summary>
    ///  Port <c>3F7h</c> gives the controller its data rate.
    /// </summary>
    [TestMethod]
    public void DataRates()
    {
        AtDisketteAdapter adapter = new(AtDriveKind.HighCapacity, AtDriveKind.DoubleSided);
        int[] rates = new int[3];
        for (byte value = 0; value < 3; value++)
        {
            adapter.WritePort(7, value);
            rates[value] = adapter.Drives.Controller.DataRate;
        }

        rates.Should().Equal(500_000, 300_000, 250_000);
    }

    private static MemoryBlockDevice Blocks(int count) => new(new byte[count * 512], isReadOnly: false);

    // An adapter with the 20 MB type, of 4 heads, as its first drive, and its parameters set.
    private static AtFixedDiskAdapter Create(out MemoryBlockDevice disk)
    {
        AtFixedDiskAdapter adapter = new(() => { });
        disk = Blocks(615 * 4 * 17);
        adapter.Drives[0].Insert(disk);
        SetTaskFile(adapter, count: 17, sector: 0, cylinder: 0, head: 3);
        adapter.WritePort(7, 0x91);
        Await(adapter);
        adapter.Status.Should().Be(Ready);
        return adapter;
    }

    private static void SetTaskFile(AtFixedDiskAdapter adapter, byte count, byte sector, int cylinder, int head, int drive = 0)
    {
        adapter.WritePort(2, count);
        adapter.WritePort(3, sector);
        adapter.WritePort(4, (byte)cylinder);
        adapter.WritePort(5, (byte)(cylinder >> 8));
        adapter.WritePort(6, (byte)(0xA0 | (drive << 4) | head));
    }

    private static (int Count, int Sector, int Cylinder, int DriveHead) Registers(AtFixedDiskAdapter adapter) => (
        adapter.ReadPort(2),
        adapter.ReadPort(3),
        (adapter.ReadPort(5) << 8) | adapter.ReadPort(4),
        adapter.ReadPort(6));

    // Runs until the interrupt, clears it as a status read does, and gives the milliseconds that took. The index would
    // set a bit of the status, so this leaves it behind.
    private static int Await(AtFixedDiskAdapter adapter)
    {
        int clocks = 0;
        while (!adapter.Interrupt && clocks < PcTiming.ClockHertz)
        {
            adapter.Advance(4);
            clocks += 4;
        }

        adapter.Interrupt.Should().BeTrue();
        while ((adapter.Status & 0x02) != 0) { adapter.Advance(4); }
        adapter.ReadPort(7);
        adapter.Interrupt.Should().BeFalse();
        return clocks * 1000 / PcTiming.ClockHertz;
    }

    private static void Run(AtFixedDiskAdapter adapter, int milliseconds)
    {
        for (int clock = 0; clock < milliseconds * PcTiming.ClockHertz / 1000; clock += 4) { adapter.Advance(4); }
        while ((adapter.Status & 0x82) == 0x02) { adapter.Advance(4); }
    }
}
