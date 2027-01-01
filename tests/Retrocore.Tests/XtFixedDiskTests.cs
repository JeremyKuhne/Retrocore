// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The PC XT's fixed disk adapter as Western Digital made it, against its manual's and IBM's description of the
///  registers and commands.
/// </summary>
[TestClass]
public class XtFixedDiskTests
{
    private const int Hertz = 14_318_182;

    private const byte Selected = 0x0D;
    private const byte ForComputer = 0x0B;
    private const byte FromComputer = 0x09;
    private const byte Completed = 0x0F;

    /// <summary>
    ///  Makes a BIOS as <see cref="Rom"/> does, with the drives' table of one of IBM's.
    /// </summary>
    /// <param name="cylinders">The drives' cylinders.</param>
    /// <param name="heads">The drives' heads.</param>
    /// <returns>The BIOS.</returns>
    internal static byte[] IbmRom(int[] cylinders, int[] heads)
    {
        byte[] rom = Rom();
        for (int entry = 0; entry < cylinders.Length; entry++)
        {
            int place = 0x38 + (entry * 16);
            rom[place] = (byte)cylinders[entry];
            rom[place + 1] = (byte)(cylinders[entry] >> 8);
            rom[place + 2] = (byte)heads[entry];
        }

        return rom;
    }

    /// <summary>
    ///  Makes a BIOS that has only what the adapter looks at: the mark of an option ROM and the drives' table.
    /// </summary>
    /// <returns>The BIOS.</returns>
    internal static byte[] Rom()
    {
        byte[] rom = new byte[XtFixedDiskAdapter.RomSize];
        rom[0] = 0x55;
        rom[1] = 0xAA;
        rom[2] = 0x10;

        // The adapter's own code: the first of them returns.
        rom[3] = 0xCB;
        int place = 0x38;
        foreach ((int cylinders, int heads) in new[] { (612, 4), (615, 6), (977, 5), (615, 4) })
        {
            rom[place] = (byte)cylinders;
            rom[place + 1] = (byte)(cylinders >> 8);
            rom[place + 2] = (byte)heads;
            place += 16;
        }

        return rom;
    }

    private static XtFixedDiskAdapter Create(out MemoryBlockDevice disk)
    {
        XtFixedDiskAdapter adapter = new(Rom(), Hertz);
        disk = new(new byte[615 * 4 * 17 * 512], isReadOnly: false);
        adapter.Drives[0].Mount(disk, "disk.img", "img");
        Await(adapter);

        // As the BIOS does at the start: Initialize Drive Characteristics.
        Complete(adapter, 0, [0x0C], [0x02, 0x67, 0x04, 0x02, 0x67, 0x00, 0x00, 0x0B]);
        return adapter;
    }

    // Runs until the adapter has done its work, and gives the time in milliseconds.
    private static double Await(XtFixedDiskAdapter adapter)
    {
        const int Step = 100;
        long clocks = 0;
        while (adapter.Status == 0x08)
        {
            adapter.Advance(Step);
            clocks += Step;
            clocks.Should().BeLessThan(200L * Hertz);
        }

        return clocks * 1000.0 / Hertz;
    }

    // Selects the adapter and gives it a command, whose missing bytes are 0.
    private static void Send(XtFixedDiskAdapter adapter, params ReadOnlySpan<byte> command)
    {
        adapter.WritePort(2, 0);
        for (int index = 0; index < 6; index++)
        {
            adapter.Status.Should().Be(Selected);
            adapter.WritePort(0, index < command.Length ? command[index] : (byte)0);
        }

        // It takes up the command after a moment, in which it is busy.
        adapter.Status.Should().Be(0x08);
        adapter.Advance(Hertz / 10_000);
    }

    private static void Complete(XtFixedDiskAdapter adapter, byte completion, byte[] command, byte[]? data = null)
    {
        Send(adapter, command);
        foreach (byte value in data ?? [])
        {
            adapter.Status.Should().Be(FromComputer);
            adapter.WritePort(0, value);
        }

        Await(adapter);
        End(adapter, completion);
    }

    private static void End(XtFixedDiskAdapter adapter, byte completion)
    {
        adapter.Status.Should().Be(Completed);
        adapter.ReadPort(0).Should().Be(completion);
        adapter.Status.Should().Be(0);
    }

    private static byte[] Take(XtFixedDiskAdapter adapter, int length)
    {
        byte[] data = new byte[length];
        for (int index = 0; index < length; index++)
        {
            adapter.Status.Should().Be(ForComputer);
            data[index] = adapter.ReadPort(0);
        }

        return data;
    }

    // Asks for the error: the sense bytes.
    private static byte[] Sense(XtFixedDiskAdapter adapter, int drive = 0)
    {
        Send(adapter, 0x03, (byte)(drive << 5));
        byte[] sense = Take(adapter, 4);
        End(adapter, (byte)(drive << 5));
        return sense;
    }

    private static byte[] Block(MemoryBlockDevice disk, uint block)
    {
        byte[] data = new byte[512];
        disk.ReadBlock(block, data);
        return data;
    }

    private static byte[] Filled(byte value)
    {
        byte[] data = new byte[512];
        data.AsSpan().Fill(value);
        return data;
    }

    /// <summary>
    ///  The adapter takes only a BIOS with the drives' table it is made for, and the interrupts that it has jumpers for.
    /// </summary>
    [TestMethod]
    public void TheBiosIsChecked()
    {
        byte[] other = Rom();
        other[0x3A] = 5;
        Action table = () => _ = new XtFixedDiskAdapter(other, Hertz);
        Action size = () => _ = new XtFixedDiskAdapter(new byte[0x1000], Hertz);
        Action line = () => _ = new XtFixedDiskAdapter(Rom(), Hertz, interruptLine: 3);
        table.Should().Throw<ArgumentException>();
        size.Should().Throw<ArgumentException>();
        line.Should().Throw<ArgumentException>();
        new XtFixedDiskAdapter(Rom(), Hertz).Rom[..2].ToArray().Should().Equal(0x55, 0xAA);
    }

    /// <summary>
    ///  Each blank is an entry of the BIOS's table, an image of another size is the largest that it holds, and the
    ///  jumpers tell the BIOS which.
    /// </summary>
    [TestMethod]
    public void ImagesSetTheJumpers()
    {
        XtFixedDiskAdapter adapter = new(Rom(), Hertz, interruptLine: 2);
        XtFixedDisk drive = adapter.Drives[0];
        adapter.ReadPort(2).Should().Be(0xBF);
        (string Id, int Cylinders, int Heads, byte Jumpers)[] expected =
            [("20MB", 615, 4, 0xBF), ("32MB", 615, 6, 0xBD), ("42MB", 977, 5, 0xBE)];

        drive.Info.Blanks.Select(blank => blank.Id).Should().Equal(expected.Select(blank => blank.Id));
        foreach ((string id, int cylinders, int heads, byte jumpers) in expected)
        {
            drive.Mount(drive.CreateBlank(id, size: null), id, "img");
            (drive.Cylinders, drive.Heads).Should().Be((cylinders, heads));
            drive.BlockCount.Should().Be(cylinders * heads * 17);
            adapter.ReadPort(2).Should().Be(jumpers);
        }

        drive.Mount(new MemoryBlockDevice(new byte[612 * 4 * 17 * 512], isReadOnly: false), "ibm.img", "img");
        (drive.Cylinders, drive.Heads).Should().Be((612, 4));
        adapter.Drives[1].Mount(adapter.Drives[1].CreateBlank("32MB", size: null), "two", "img");
        adapter.ReadPort(2).Should().Be(0xB4);
        drive.Eject();
        drive.IsConnected.Should().BeFalse();
        adapter.ReadPort(2).Should().Be(0xB7);
        new XtFixedDiskAdapter(Rom(), Hertz).ReadPort(2).Should().Be(0xFF, "bit 6 is IRQ 5's");
    }

    /// <summary>
    ///  IBM's two BIOSes have other tables, and read drive 0's switches in bits 2 and 3, the other way around from
    ///  Western Digital's.
    /// </summary>
    /// <param name="year">The BIOS's year.</param>
    /// <param name="blank">The first blank, the XT's own drive.</param>
    /// <param name="heads">The heads of the drives in the table.</param>
    /// <param name="cylinders">Their cylinders.</param>
    /// <param name="switches">The port with that blank in drive 0 and none in drive 1.</param>
    [TestMethod]
    [DataRow(1982, "10MB", new[] { 306, 375, 306, 306 }, new[] { 2, 8, 6, 4 }, 0xFF)]
    [DataRow(1985, "20MB", new[] { 306, 612, 615, 306 }, new[] { 4, 4, 4, 8 }, 0xFB)]
    public void IbmsBiosesHaveTheirDrives(int year, string blank, int[] cylinders, int[] heads, int switches)
    {
        XtFixedDiskAdapter adapter = new(IbmRom(cylinders, heads), Hertz);
        XtFixedDisk drive = adapter.Drives[0];
        drive.Info.Blanks[0].Id.Should().Be(blank, $"the BIOS is of {year}");
        drive.Mount(drive.CreateBlank(blank, size: null), "disk.img", "img");
        drive.Heads.Should().Be(4);
        adapter.ReadPort(2).Should().Be((byte)switches);

        // The second drive's are the lower two.
        adapter.Drives[1].Mount(new MemoryBlockDevice(new byte[cylinders[0] * heads[0] * 17 * 512], isReadOnly: false), "two", "img");
        adapter.ReadPort(2).Should().Be((byte)(switches & 0xFC));
    }

    /// <summary>
    ///  A read of many sectors crosses tracks and cylinders, and has one completion byte at its end.
    /// </summary>
    [TestMethod]
    public void ReadCrossesCylinders()
    {
        XtFixedDiskAdapter adapter = Create(out MemoryBlockDevice disk);
        uint first = (((300 * 4) + 3) * 17) + 15;
        for (uint index = 0; index < 4; index++) { disk.WriteBlock(first + index, Filled((byte)(0x10 + index))); }

        // Cylinder 300 has its bits 8 and 9 in the sector's byte.
        Send(adapter, 0x08, 0x03, 0x40 | 15, 300 - 256, 4);
        adapter.IsBusy.Should().BeTrue();
        for (int index = 0; index < 4; index++)
        {
            Await(adapter).Should().BeGreaterThan(0);
            Take(adapter, 512).Should().Equal(Filled((byte)(0x10 + index)));
        }

        End(adapter, 0);
        adapter.IsBusy.Should().BeFalse();
        adapter.Drives[0].Cylinder.Should().Be(301);
        adapter.Drives[0].LastBlock.Should().Be(first + 3);
        Sense(adapter).Should().Equal(0x80, 0x00, 0x40 | 1, 301 - 256);
    }

    /// <summary>
    ///  A write takes each sector before it looks for its place, and a verify moves nothing.
    /// </summary>
    [TestMethod]
    public void WriteTakesEachSector()
    {
        XtFixedDiskAdapter adapter = Create(out MemoryBlockDevice disk);
        Send(adapter, 0x0A, 0x00, 0x00, 0x05, 2);
        for (int index = 0; index < 2; index++)
        {
            for (int place = 0; place < 512; place++)
            {
                adapter.Status.Should().Be(FromComputer);
                adapter.WritePort(0, (byte)(0x21 + index));
            }

            adapter.Status.Should().Be(0x08);
            Await(adapter);
        }

        End(adapter, 0);
        Block(disk, 5 * 4 * 17).Should().Equal(Filled(0x21));
        Block(disk, (5 * 4 * 17) + 1).Should().Equal(Filled(0x22));
        Complete(adapter, 0, [0x05, 0x00, 0x00, 0x05, 0x02]);
        Sense(adapter).Should().Equal(0x80, 0x00, 0x02, 0x05);

        // A count of 0 is 256 sectors: fifteen tracks and one more.
        Complete(adapter, 0, [0x05]);
        Sense(adapter).Should().Equal(0x80, 0x03, 0x01, 0x03);
    }

    /// <summary>
    ///  What a command can't do ends with an error, which Request Sense Status then gives with the address it was at.
    /// </summary>
    [TestMethod]
    public void ErrorsShowInTheSenseBytes()
    {
        XtFixedDiskAdapter adapter = Create(out _);

        // A command it doesn't have.
        Complete(adapter, 0x02, [0x02]);
        Sense(adapter)[0].Should().Be(0x20);
        Sense(adapter)[0].Should().Be(0x20, "only another command takes the error away");

        // A head past the drive's, by what the computer has said of it, and a sector past the track's.
        Complete(adapter, 0x02, [0x08, 0x04, 0x02, 0x01, 0x01]);
        Sense(adapter).Should().Equal(0xA1, 0x04, 0x02, 0x01);
        Complete(adapter, 0x02, [0x08, 0x00, 0x11, 0x00, 0x01]);
        Sense(adapter)[0].Should().Be(0xA1);

        // The last cylinder, and then past it.
        Send(adapter, 0x08, 0x03, 0x80 | 16, 614 - 512, 2);
        Await(adapter);
        Take(adapter, 512);
        End(adapter, 0x02);
        Sense(adapter)[0].Should().Be(0xA1);

        // No second drive.
        Complete(adapter, 0x22, [0x00, 0x20]);
        Sense(adapter, drive: 1).Should().Equal(0x04, 0x20, 0x00, 0x00);
        Complete(adapter, 0, [0x00]);
        Sense(adapter)[0].Should().Be(0x00);
    }

    /// <summary>
    ///  A locked image refuses to be written, and keeps what it has.
    /// </summary>
    [TestMethod]
    public void ALockedDiskIsAWriteFault()
    {
        XtFixedDiskAdapter adapter = Create(out _);
        MemoryBlockDevice locked = new(new byte[615 * 4 * 17 * 512], isReadOnly: true);
        adapter.Drives[0].Mount(locked, "locked.img", "img");
        Complete(adapter, 0x02, [0x0A, 0x00, 0x00, 0x00, 0x01], Filled(0x33));
        Sense(adapter)[0].Should().Be(0x83);
        Complete(adapter, 0x02, [0x06, 0x00, 0x00, 0x00, 0x03]);
        Block(locked, 0).Should().Equal(Filled(0));
    }

    /// <summary>
    ///  A format writes the sector buffer, which the buffer's diagnostic fills with a pattern, on a track or on all of
    ///  the drive from there.
    /// </summary>
    [TestMethod]
    public void FormatWritesTheBuffer()
    {
        XtFixedDiskAdapter adapter = Create(out MemoryBlockDevice disk);
        Complete(adapter, 0, [0x0F], Filled(0x01));
        Complete(adapter, 0, [0xE0]);
        Send(adapter, 0x0E);
        byte[] pattern = Take(adapter, 512);
        End(adapter, 0);
        pattern[..10].Should().Equal(0x00, 0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x00);

        Complete(adapter, 0, [0x0F], Filled(0x01));
        Complete(adapter, 0, [0xE4]);
        Send(adapter, 0x0E);
        Take(adapter, 512).Should().Equal(pattern);
        End(adapter, 0);
        Complete(adapter, 0, [0x0F], Filled(0x6C));
        Complete(adapter, 0, [0x06, 0x01, 0x00, 0x02, 0x03]);
        uint track = ((2 * 4) + 1) * 17;
        Block(disk, track - 1).Should().Equal(Filled(0));
        Block(disk, track).Should().Equal(Filled(0x6C));
        Block(disk, track + 16).Should().Equal(Filled(0x6C));
        Block(disk, track + 17).Should().Equal(Filled(0));

        // All from cylinder 612, head 2: ten tracks, each a turn and what the disk takes to come to its start, and the
        // seeks there, 97 ms and twice 14.
        const double Turn = 60_000.0 / 3573;
        Send(adapter, 0x04, 0x02, 0x80, 612 - 512, 0x03, 0x05);
        Await(adapter).Should().BeInRange(10 * Turn, (20 * Turn) + 125);
        End(adapter, 0);
        uint start = ((612 * 4) + 2) * 17;
        Block(disk, start - 1).Should().Equal(Filled(0));
        for (uint block = start; block < 615 * 4 * 17; block++) { Block(disk, block).Should().Equal(Filled(0x6C)); }

        // An interleave of a whole track is none.
        Complete(adapter, 0x02, [0x06, 0x00, 0x00, 0x00, 0x11]);
        Sense(adapter)[0].Should().Be(0xA0);
    }

    /// <summary>
    ///  Read Long gives the sector's four ECC bytes after its data, and Write Long takes four that go nowhere.
    /// </summary>
    [TestMethod]
    public void LongCommandsMoveTheCheckBytes()
    {
        XtFixedDiskAdapter adapter = Create(out MemoryBlockDevice disk);
        Complete(adapter, 0, [0xE6, 0x00, 0x00, 0x00, 0x01], [.. Filled(0x44), 1, 2, 3, 4]);
        Block(disk, 0).Should().Equal(Filled(0x44));
        byte[] first = Long(0);
        first[..512].Should().Equal(Filled(0x44));
        byte[] blank = Long(1);
        blank[..512].Should().Equal(Filled(0));
        first[512..].Should().NotEqual(blank[512..]);
        Long(0).Should().Equal(first);

        byte[] Long(byte sector)
        {
            Send(adapter, 0xE5, 0x00, sector, 0x00, 0x01);
            Await(adapter);
            byte[] data = Take(adapter, 516);
            End(adapter, 0);
            return data;
        }
    }

    /// <summary>
    ///  A seek ends once the drive has its step pulses, while the heads still move, and Test Drive Ready says so.
    /// </summary>
    [TestMethod]
    public void SeeksGoOnByThemselves()
    {
        XtFixedDiskAdapter adapter = Create(out _);
        Send(adapter, 0x0B, 0x00, 0x80, 614 - 512, 0x00, 0x05);
        Await(adapter).Should().BeApproximately(43, 1, "614 pulses of 70 microseconds");
        End(adapter, 0);
        adapter.Drives[0].Cylinder.Should().Be(614);
        Complete(adapter, 0x02, [0x00]);
        Sense(adapter)[0].Should().Be(0x08);
        for (int time = 0; time < 60; time++) { adapter.Advance(Hertz / 1000); }
        Complete(adapter, 0, [0x00]);

        // A recalibration and a second seek wait for the heads.
        Send(adapter, 0x01);
        Await(adapter).Should().BeGreaterThan(97);
        End(adapter, 0);
        adapter.Drives[0].Cylinder.Should().Be(0);
        Complete(adapter, 0, [0x0B, 0x00, 0x80, 614 - 512, 0x00, 0x05]);
        Send(adapter, 0x0B, 0x00, 0x00, 0x00, 0x00, 0x05);
        Await(adapter).Should().BeApproximately(97, 2, "54 ms are left of the first, and then its own 43");
        End(adapter, 0);
    }

    /// <summary>
    ///  The mask lets the interrupt and the DMA request through, and a reset takes both away and begins the self-test.
    /// </summary>
    [TestMethod]
    public void TheMaskGatesTheRequests()
    {
        XtFixedDiskAdapter adapter = Create(out _);
        adapter.WritePort(3, 0x03);
        Send(adapter, 0x08, 0x00, 0x00, 0x00, 0x01);
        adapter.DataRequest.Should().BeFalse();
        Await(adapter);
        adapter.DataRequest.Should().BeTrue();
        adapter.Interrupt.Should().BeFalse();
        adapter.Status.Should().Be(ForComputer | 0x10);
        for (int index = 0; index < 512; index++) { adapter.ReadData(); }
        adapter.DataRequest.Should().BeFalse();
        adapter.Interrupt.Should().BeTrue();
        adapter.Status.Should().Be(Completed | 0x20);
        adapter.ReadPort(0).Should().Be(0);
        adapter.Interrupt.Should().BeFalse();

        // A reset stops a command, and the adapter isn't busy during its self-test.
        Send(adapter, 0x08, 0x00, 0x00, 0x00, 0x01);
        adapter.WritePort(1, 0);
        adapter.Status.Should().Be(0);
        adapter.Advance(Hertz / 100);
        adapter.Status.Should().Be(0);
        Send(adapter, 0x00);
        Await(adapter);
        adapter.Interrupt.Should().BeFalse("the reset cleared the mask");
        End(adapter, 0);

        // The self-test has left its pattern in the buffer.
        Send(adapter, 0x0E);
        Take(adapter, 512)[..4].Should().Equal(0x00, 0x01, 0x02, 0x04);
        End(adapter, 0);
    }

    /// <summary>
    ///  A drive whose image goes away during a command is not ready.
    /// </summary>
    [TestMethod]
    public void TheDiskCanGoAwayDuringARead()
    {
        XtFixedDiskAdapter adapter = Create(out _);
        Send(adapter, 0x08, 0x00, 0x00, 0x00, 0x01);
        adapter.Drives[0].Eject();
        Await(adapter);
        End(adapter, 0x02);
        Sense(adapter)[0].Should().Be(0x84);

        // Also while the computer has the turn.
        adapter = Create(out _);
        Send(adapter, 0x0A, 0x00, 0x00, 0x00, 0x01);
        adapter.Drives[0].Eject();
        for (int place = 0; place < 512; place++) { adapter.WritePort(0, 0x11); }
        Await(adapter);
        End(adapter, 0x02);
        Sense(adapter)[0].Should().Be(0x84);
        adapter.Drives[0].Cylinder.Should().Be(0);
    }
}
