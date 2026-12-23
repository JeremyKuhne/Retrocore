// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Ti99;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Myarc's Hard and Floppy Disk Controller card (<see cref="Ti99HfdcController"/>): its memory, CRU bits, switches and
///  clock, with a made-up DSR ROM whose bytes are their page's number, and its hard disks. <see cref="Ti99RomTests"/>
///  runs the card's own ROM.
/// </summary>
[TestClass]
public class Ti99HfdcControllerTests
{
    private const ushort FirstBit = Ti99DiskCard.CruAddress >> 1;

    private static Ti99HfdcController Card()
    {
        byte[] rom = new byte[Ti99HfdcController.RomSize];
        for (int i = 0; i < rom.Length; i++) { rom[i] = (byte)(i >> 12); }
        Ti99HfdcController card = new(rom);
        card.PowerOn();
        Set(card, 0, value: true);
        Set(card, 1, value: true);
        return card;
    }

    private static void Set(Ti99HfdcController card, int bit, bool value) =>
        card.WriteCru((ushort)(FirstBit + bit), value);

    private static bool? Get(Ti99HfdcController card, int bit) => card.ReadCru((ushort)(FirstBit + bit));

    /// <summary>
    ///  The ROM's page is outputs 3 and 4, high bit first, and the RAM's page 8 is at <c>&gt;5000</c>, with any page in
    ///  each of the three windows above it.
    /// </summary>
    [TestMethod]
    public void PagesTheRomAndTheRam()
    {
        Ti99HfdcController card = Card();
        for (int page = 0; page < 4; page++)
        {
            Set(card, 3, (page & 2) != 0);
            Set(card, 4, (page & 1) != 0);
            card.RomPage.Should().Be(page);
            card.ReadMemory(0x4000).Should().Be((byte)page);
            card.ReadMemory(0x4FBF).Should().Be((byte)page);
        }

        card.ReadMemory(0x4FC0).Should().BeNull();
        card.WriteMemory(0x5000, 0x88);
        card.ReadDma(8 * 0x400).Should().Be(0x88);
        int[] first = [9, 14, 19];
        for (int window = 0; window < first.Length; window++)
        {
            int page = 0b10010 + window;
            for (int bit = 0; bit < 5; bit++) { Set(card, first[window] + bit, (page & (1 << bit)) != 0); }
            ushort address = (ushort)(0x5400 + (window * 0x400) + 3);
            card.WriteMemory(address, (byte)(0xA0 + window));
            card.ReadDma((page * 0x400) + 3).Should().Be((byte)(0xA0 + window));
            card.ReadMemory(address).Should().Be((byte)(0xA0 + window));
        }

        card.KindAt(0x4000).Should().Be(MemoryKind.Rom);
        card.KindAt(0x4FD0).Should().Be(MemoryKind.Io);
        card.KindAt(0x5000).Should().Be(MemoryKind.Ram);
        Set(card, 0, value: false);
        card.ReadMemory(0x4000).Should().BeNull();
        card.ReadMemory(0x5000).Should().BeNull();
        card.KindAt(0x5000).Should().Be(MemoryKind.None);
    }

    /// <summary>
    ///  The controller is read at <c>&gt;4FD0</c> and <c>&gt;4FD4</c> and written two bytes on, at even addresses only,
    ///  and a debugger's look moves nothing.
    /// </summary>
    [TestMethod]
    public void TheControllersAddresses()
    {
        Ti99HfdcController card = Card();
        card.WriteMemory(0x4FD6, 0x40);
        card.WriteMemory(0x4FD2, 0x12);
        card.WriteMemory(0x4FD3, 0x99);
        card.WriteMemory(0x4FD0, 0x99);
        card.WriteMemory(0x4FD2, 0x34);
        card.WriteMemory(0x4FD6, 0x40);
        card.PeekMemory(0x4FD0).Should().Be(0x12);
        card.ReadMemory(0x4FD1).Should().BeNull();
        card.ReadMemory(0x4FD2).Should().BeNull();
        card.ReadMemory(0x4FD0).Should().Be(0x12);
        card.ReadMemory(0x4FD0).Should().Be(0x34);
        card.ReadMemory(0x4FD4).Should().Be(0x20, "setting the pointer is done");

        Set(card, 1, value: false);
        card.Controller.IsInReset.Should().BeTrue();
    }

    /// <summary>
    ///  Output 4 chooses what the inputs give: the controller's lines and the motors, or the switches, from 4 down to 1
    ///  and 8 down to 5, 1 for off.
    /// </summary>
    [TestMethod]
    public void TheCruInputs()
    {
        Ti99HfdcController card = Card();
        Enumerable.Range(0, 8).Select(bit => Get(card, bit)).Should()
            .Equal(false, false, true, false, false, false, false, false);

        Set(card, 2, value: true);
        card.MotorOn.Should().BeTrue();
        Get(card, 2).Should().BeFalse();
        Set(card, 2, value: false);
        card.Advance(14_900_000);
        card.MotorOn.Should().BeTrue("they run on for 5 seconds");
        card.Advance(200_000);
        card.MotorOn.Should().BeFalse();

        card.WriteMemory(0x4FD6, 0x49);
        card.WriteMemory(0x4FD2, 0x20);
        card.WriteMemory(0x4FD6, 0x01);
        card.Advance(300);
        Get(card, 0).Should().BeTrue();

        Set(card, 4, value: true);
        Enumerable.Range(0, 8).Select(bit => Get(card, bit)).Should().OnlyContain(input => input == true);

        // Switches 1 and 6 on.
        card.Switches = 0b0010_0001;
        Enumerable.Range(0, 8).Select(bit => Get(card, bit)).Should()
            .Equal(true, true, true, false, true, true, false, true);
    }

    /// <summary>
    ///  The clock's digits are at <c>&gt;4FE2</c> up, lower digit first; one that is stopped, set and started goes on
    ///  from there, and a digit written while it runs is lost.
    /// </summary>
    [TestMethod]
    public void TheClock()
    {
        Ti99HfdcController card = Card();
        DateTime now = new(1987, 12, 23, 17, 45, 6, 700);
        card.Clock.Now = () => now;
        string Digits() => string.Concat(Enumerable.Range(1, 14).Select(digit => card.ReadMemory(Register(digit))));
        static ushort Register(int digit) => (ushort)(Ti99HfdcController.ClockStart + (digit * 2));

        // Tenths, seconds, minutes, hours, day, month, year and Wednesday.
        Digits().Should().Be("76054713221784");
        card.ReadMemory(Register(0));
        card.ReadMemory(Register(0)).Should().Be(0);
        now += TimeSpan.FromSeconds(1);
        card.PeekMemory(Register(0)).Should().Be(8, "the time changed");
        card.ReadMemory(Register(0)).Should().Be(8);
        card.ReadMemory(Register(0)).Should().Be(0);

        card.WriteMemory(Register(2), 0);
        Digits().Should().Be("77054713221784");

        card.WriteMemory(Register(0), 4);
        string set = "00000000120883";
        for (int digit = 1; digit <= set.Length; digit++)
        {
            card.WriteMemory(Register(digit), (byte)(set[digit - 1] - '0'));
        }

        now += TimeSpan.FromHours(1);
        Digits().Should().Be(set, "it is stopped");
        card.WriteMemory(Register(0), 0);
        card.Clock.Time.Should().Be(new DateTime(1988, 2, 10));
        now += TimeSpan.FromDays(1) + TimeSpan.FromMinutes(1);
        Digits().Should().Be("00010001120884");
    }

    /// <summary>
    ///  A blank hard disk has its volume's name, its allocation units and its geometry, with the index record allocated
    ///  after the first 64 sectors; units grow to two sectors when a disk has more sectors than the bit map's bits.
    /// </summary>
    /// <param name="cylinders">The cylinders.</param>
    /// <param name="unitSize">The sectors an allocation unit.</param>
    [TestMethod]
    [DataRow(153, 1)]
    [DataRow(615, 2)]
    public void BlankHardDisks(int cylinders, int unitSize)
    {
        byte[] image = Ti99HardDisk.CreateBlank(cylinders, "WORK");
        image.Length.Should().Be(cylinders * 4 * 32 * 256);
        image.AsSpan(0, 10).ToArray().Should().Equal("WORK      "u8.ToArray());
        BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(10)).Should().Be((ushort)(cylinders * 128 / unitSize));
        BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(24)).Should().Be((ushort)(64 / unitSize));
        image.Skip(256).Take(31 * 256).Sum(value => byte.PopCount(value)).Should().Be((64 / unitSize) + 1);
        Ti99HardDisk.Geometry(image).Should().Be((cylinders, 4, 32));
    }

    /// <summary>
    ///  A disk's geometry is its volume information block's; an image without one has 4 heads and 32 sectors a track,
    ///  and one that isn't whole sectors, or is too large for the controller, is refused.
    /// </summary>
    [TestMethod]
    public void HardDiskGeometry()
    {
        byte[] image = new byte[100 * 6 * 17 * 256];
        Ti99HardDisk.Geometry(image).Should().Be((80, 4, 32), "its last cylinder is a part of one");
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(10), 100 * 6 * 17);
        image[12] = 17;
        image[16] = 5;
        Ti99HardDisk.Geometry(image).Should().Be((100, 6, 17));

        Action partial = () => Ti99HardDisk.Geometry(new byte[300]);
        partial.Should().Throw<InvalidDataException>();
        Action large = () => Ti99HardDisk.Geometry(new byte[2049 * 128 * 256]);
        large.Should().Throw<InvalidDataException>().WithMessage("*2049*");
    }

    /// <summary>
    ///  A hard disk drive's name and numbers, its blank media, and its disk, whose changes the host sees.
    /// </summary>
    [TestMethod]
    public void HardDriveMedia()
    {
        Ti99HfdcController card = Card();
        card.HardDrives.Select(drive => (drive.Id, drive.Info.Name)).Should()
            .Equal(("wds1", "WDS1"), ("wds2", "WDS2"), ("wds3", "WDS3"));

        Ti99HardDrive drive = card.HardDrives[1];
        drive.Media.Should().BeNull();
        foreach (BlankMedium blank in drive.Info.Blanks)
        {
            drive.Mount(drive.CreateBlank(blank.Id, size: null), "new.img", "IMG");
            drive.Drive.Geometry.Heads.Should().Be(4);
            drive.BlockCount.Should().Be(drive.Drive.Geometry.Cylinders * 128);
        }

        drive.Media?.Changed.Should().BeFalse();
        drive.Disk?.WriteBlock(1, new byte[512]);
        drive.Media?.Changed.Should().BeTrue();
        drive.Unmount().Should().BeOfType<MemoryBlockDevice>();
        drive.Media.Should().BeNull();
        Action unknown = () => drive.CreateBlank("1GB", size: null);
        unknown.Should().Throw<ArgumentException>();
    }
}
