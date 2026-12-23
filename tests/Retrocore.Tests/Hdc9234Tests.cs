// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Ti99;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  SMC's HDC9234 (<see cref="Hdc9234"/>) by its data sheet, on Myarc's card, whose floppies are on its drive select 0
///  and whose hard disks are on 1-3.
/// </summary>
[TestClass]
public class Hdc9234Tests
{
    // Commands, and the interrupt status they end with: INT and DONE, and the termination code in bits 4-3.
    private const byte Restore = 0x02;
    private const byte StepIn = 0x04;
    private const byte StepOut = 0x06;
    private const byte SelectFloppy = 0x2C;
    private const byte SelectHardDisk = 0x25;
    private const byte SeekAndVerify = 0x55;
    private const byte ReadPhysical = 0x59;
    private const byte ReadLogical = 0x5D;
    private const byte WriteLogical = 0xB0;
    private const byte WriteDeleted = 0xA0;
    private const byte FormatTrack = 0x70;
    private const byte Good = 0xA0;
    private const byte IdError = 0xA8;
    private const byte VerifyError = 0xB0;
    private const byte DataError = 0xB8;

    // Chip status bits.
    private const byte SyncError = 0x08;
    private const byte CompareError = 0x04;

    // The card with an 18-sector double-density disk in drive 1, whose sector n's bytes are n, and a hard disk of 10
    // cylinders whose sector n's bytes are n's low byte.
    private static Ti99HfdcController Card()
    {
        Ti99HfdcController card = new(new byte[Ti99HfdcController.RomSize]);
        card.PowerOn();
        byte[] floppy = new byte[2 * Ti99DiskFormat.Tracks * 18 * Ti99DiskFormat.SectorSize];
        for (int i = 0; i < floppy.Length; i++) { floppy[i] = (byte)(i / Ti99DiskFormat.SectorSize); }
        card.Insert(0, Ti99DiskFormat.Read(floppy));
        byte[] hard = new byte[10 * Ti99HardDisk.Heads * Ti99HardDisk.SectorsPerTrack * Ti99HardDisk.SectorSize];
        for (int i = 0; i < hard.Length; i++) { hard[i] = (byte)(i / Ti99HardDisk.SectorSize); }

        // Its sector 0 is all zeros, no volume information block, so it has the common 4 heads and 32 sectors.
        card.HardDrives[0].Insert(new MemoryBlockDevice(hard, isReadOnly: false));
        Bit(card, 1, value: true);
        Bit(card, 2, value: true);
        return card;
    }

    private static void Bit(Ti99HfdcController card, int bit, bool value) =>
        card.WriteCru((ushort)((Ti99DiskCard.CruAddress >> 1) + bit), value);

    private static void Set(Hdc9234 chip, int register, params byte[] values)
    {
        chip.WriteCommand((byte)(0x40 | register));
        foreach (byte value in values) { chip.WriteData(value); }
    }

    private static byte Get(Hdc9234 chip, int register)
    {
        chip.WriteCommand((byte)(0x40 | register));
        return chip.ReadData();
    }

    // Runs a command to its end, up to ten seconds, and gives the interrupt status.
    private static byte Run(Ti99HfdcController card, byte command)
    {
        card.Controller.WriteCommand(command);
        for (int i = 0; i < 100_000 && card.Controller.IsBusy; i++) { card.Advance(300); }
        card.Controller.IsBusy.Should().BeFalse();
        return card.Controller.ReadStatus();
    }

    // Selects a drive with an interrupt when each command is done, the user outputs for drive 1 and no retries.
    private static Hdc9234 Select(Ti99HfdcController card, byte select)
    {
        Hdc9234 chip = card.Controller;
        Set(chip, 7, 0xF1, 0x40, 0x20, 0);
        Run(card, select).Should().Be(Good);
        chip.SelectedDrive.Should().Be(select & 3);
        chip.UserOutputs.Should().Be(1);
        return chip;
    }

    /// <summary>
    ///  The register pointer goes where its command says and moves on with each read or write, up to the data register;
    ///  reset clears all, and holds the chip while it lasts.
    /// </summary>
    [TestMethod]
    public void TheRegisterPointer()
    {
        Ti99HfdcController card = Card();
        Hdc9234 chip = card.Controller;
        Set(chip, 0, 0x11, 0x22, 0x33, 0x44);
        Get(chip, 0).Should().Be(0x11);
        chip.PeekData().Should().Be(0x22);
        chip.ReadData().Should().Be(0x22);
        chip.ReadData().Should().Be(0x33);
        chip.ReadData().Should().Be(0x44);
        Set(chip, 10, 0x55, 0x66);
        Get(chip, 10).Should().Be(0x66);
        chip.ReadData().Should().Be(0x66, "the pointer stays at the data register");

        chip.WriteCommand(0);
        Get(chip, 0).Should().Be(0);
        Bit(card, 1, value: false);
        chip.WriteCommand(0x40);
        chip.WriteData(0x77);
        Bit(card, 1, value: true);
        Get(chip, 0).Should().Be(0);
    }

    /// <summary>
    ///  A command that is done sets DONE, and the interrupt when the termination register asks for it, which reading
    ///  the status clears.
    /// </summary>
    [TestMethod]
    public void DoneInterruptsWhenAsked()
    {
        Ti99HfdcController card = Card();
        Hdc9234 chip = Select(card, SelectFloppy);
        chip.PeekStatus().Should().Be(0x20);
        chip.WriteCommand(Restore);
        chip.IsBusy.Should().BeTrue();
        chip.Activity.Should().Be(DeviceActivity.Seeking);
        for (int i = 0; i < 1000 && !chip.Interrupt; i++) { card.Advance(300); }
        chip.Interrupt.Should().BeTrue();
        chip.PeekStatus().Should().Be(Good);
        chip.Interrupt.Should().BeTrue("a peek clears nothing");
        chip.ReadStatus().Should().Be(Good);
        chip.Interrupt.Should().BeFalse();

        Set(chip, 9, 0);
        Run(card, Restore).Should().Be(0x20);
    }

    /// <summary>
    ///  Step commands move the heads one track, restore brings them to track 0, whose status shows in the drive status
    ///  with ready and seek complete, and the step rate sets how long they take.
    /// </summary>
    [TestMethod]
    public void StepsAndRestores()
    {
        Ti99HfdcController card = Card();
        Hdc9234 chip = Select(card, SelectFloppy);
        (Get(chip, 9) & 0x32).Should().Be(0x32);
        for (int i = 0; i < 3; i++) { Run(card, StepIn).Should().Be(Good); }
        card.Drives[0].Head.Track.Should().Be(3);
        (Get(chip, 9) & 0x32).Should().Be(0x22);
        Run(card, StepOut).Should().Be(Good);
        card.Drives[0].Head.Track.Should().Be(2);

        // Rate 5, 16 ms a step: two steps and the look at track 0.
        Set(chip, 8, 0x45);
        chip.WriteCommand(Restore);
        card.Advance(30 * 3000);
        chip.IsBusy.Should().BeTrue();
        card.Advance(4 * 3000);
        chip.IsBusy.Should().BeFalse();
        card.Drives[0].Head.Track.Should().Be(0);
    }

    /// <summary>
    ///  A logical read finds how far the cylinder is from the first ID field that passes, seeks, and reads the sectors
    ///  by number to memory, moving the DMA address, the sector and the count.
    /// </summary>
    /// <param name="select">The drive select command.</param>
    /// <param name="perTrack">The sectors a track.</param>
    /// <param name="surfaces">The surfaces the sectors run on through before the next cylinder.</param>
    [TestMethod]
    [DataRow(SelectFloppy, 18, 1)]
    [DataRow(SelectHardDisk, 32, 4)]
    public void LogicalReadsSeekAndFollowTheNumbers(byte select, int perTrack, int surfaces)
    {
        Ti99HfdcController card = Card();
        Hdc9234 chip = Select(card, select);
        Set(chip, 0, 0x00, 0x20, 0, 5, 0, 7, 3);
        Run(card, ReadLogical).Should().Be(Good);
        int first = (7 * perTrack * surfaces) + 5;
        for (int sector = 0; sector < 3; sector++)
        {
            card.ReadDma(0x2000 + (sector * 256)).Should().Be((byte)(first + sector));
            card.ReadDma(0x20FF + (sector * 256)).Should().Be((byte)(first + sector));
        }

        card.ReadDma(0x2300).Should().Be(0);
        Get(chip, 1).Should().Be(0x23);
        Get(chip, 3).Should().Be(7, "the last sector read stays");
        Get(chip, 5).Should().Be(7, "the ID field's cylinder");
    }

    /// <summary>
    ///  A physical read takes the sectors as they pass from the first it finds, so an interleaved hard disk's come in
    ///  another order than their numbers, and ends with the track.
    /// </summary>
    [TestMethod]
    public void PhysicalReadsFollowTheTrack()
    {
        Ti99HfdcController card = Card();
        Hdc9234 chip = Select(card, SelectHardDisk);
        Set(chip, 0, 0, 0, 0, 0, 0, 0, 32);
        Run(card, ReadPhysical).Should().Be(Good);
        byte[] numbers = [.. Enumerable.Range(0, 32).Select(sector => card.ReadDma(sector * 256))];
        numbers.Order().Should().Equal(Enumerable.Range(0, 32).Select(number => (byte)number));
        numbers[0].Should().Be(0);
        numbers[1].Should().NotBe(1);
        numbers[3].Should().Be(1, "the interleave is 3");
    }

    /// <summary>
    ///  A logical write puts memory on the disk, and a write to a protected one ends with a data transfer error and
    ///  changes nothing when the termination register says so.
    /// </summary>
    /// <param name="select">The drive select command.</param>
    [TestMethod]
    [DataRow(SelectFloppy)]
    [DataRow(SelectHardDisk)]
    public void WritesSectors(byte select)
    {
        Ti99HfdcController card = Card();
        Hdc9234 chip = Select(card, select);
        for (int i = 0; i < 256; i++) { card.WriteDma(0x1000 + i, (byte)(i ^ 0x5A)); }
        Set(chip, 0, 0x00, 0x10, 0, 4, 0, 2, 1);
        Run(card, WriteLogical).Should().Be(Good);
        Set(chip, 0, 0x00, 0x30, 0, 4, 0, 2, 1);
        Run(card, ReadLogical).Should().Be(Good);
        for (int i = 0; i < 256; i++) { card.ReadDma(0x3000 + i).Should().Be((byte)(i ^ 0x5A)); }

        if (select == SelectFloppy)
        {
            card.Drives[0].SetWriteProtected(writeProtected: true);
        }
        else
        {
            card.HardDrives[0].SetWriteProtected(writeProtected: true);
        }

        (Get(chip, 9) & 0x04).Should().Be(0x04);
        Set(chip, 9, 0x24);
        card.WriteDma(0x1000, 0);
        Set(chip, 0, 0x00, 0x10, 0, 4, 0, 2, 1);
        Run(card, WriteLogical).Should().Be(DataError);
        Set(chip, 0, 0x00, 0x30, 0, 4, 0, 2, 1);
        Run(card, ReadLogical).Should().Be(Good);
        card.ReadDma(0x3000).Should().Be(0x5A);
    }

    /// <summary>
    ///  Bit 4 of a write is the data mark, the normal one with it set, and a read of a deleted one says so in the chip
    ///  status.
    /// </summary>
    [TestMethod]
    public void DeletedData()
    {
        Ti99HfdcController card = Card();
        Hdc9234 chip = Select(card, SelectFloppy);
        foreach ((byte command, byte mark, byte status) in
            new (byte, byte, byte)[] { (WriteDeleted, 0xF8, 0x10), (WriteLogical, 0xFB, 0) })
        {
            Set(chip, 0, 0, 0, 0, 4, 0, 2, 1);
            Run(card, command).Should().Be(Good);
            FloppyDisk disk = card.Drives[0].Disk ?? throw new AssertFailedException("The drive is empty.");
            disk.Track(2, 0).Single(sector => sector.Sector == 4).DataAddressMark.Should().Be(mark);
            Set(chip, 0, 0, 0, 0, 4, 0, 2, 1);
            Run(card, ReadLogical).Should().Be(Good);
            (Get(chip, 8) & 0x3C).Should().Be(status);
        }

        // With the termination register's flag for it, a deleted sector is the last one read.
        Set(chip, 0, 0, 0, 0, 4, 0, 2, 1);
        Run(card, WriteDeleted).Should().Be(Good);
        Set(chip, 9, 0x30);
        Set(chip, 0, 0, 0, 0, 3, 0, 2, 5);
        Run(card, ReadLogical).Should().Be(Good);
        Get(chip, 3).Should().Be(4);
        Get(chip, 1).Should().Be(2, "two sectors");
    }

    /// <summary>
    ///  A physical read tries a sector whose data field has a CRC error again as often as the retry count says, and
    ///  ends at that sector, the ones before it in memory.
    /// </summary>
    [TestMethod]
    public void PhysicalReadsRetryTheSectorThatFailed()
    {
        Ti99HfdcController card = Card();
        FloppyDisk disk = new();
        disk.Format(0, 0, Enumerable.Range(0, 3).Select(number => new FloppySector(
            0,
            0,
            (byte)number,
            Enumerable.Repeat((byte)(0x10 + number), 256).ToArray(),
            doubleDensity: true)
        {
            CrcError = number == 1
        }));

        card.Insert(0, disk);
        Hdc9234 chip = Select(card, SelectFloppy);
        Set(chip, 0, 0, 0, 0, 0, 0, 0, 3, 0xD1);
        Run(card, ReadPhysical).Should().Be(DataError);
        (Get(chip, 8) & 0xBC).Should().Be(0xA0, "a retry and a CRC error");
        Get(chip, 3).Should().Be(1);
        card.ReadDma(0x0000).Should().Be(0x10);
        card.ReadDma(0x0100).Should().Be(0x11);
        card.ReadDma(0x0200).Should().Be(0);
    }

    /// <summary>
    ///  A sector with an ID field and no data field reads as a sync error, and a write gives it its data.
    /// </summary>
    [TestMethod]
    public void WritesASectorThatHadNoData()
    {
        Ti99HfdcController card = Card();
        FloppyDisk disk = new();
        disk.Format(0, 0, [new(0, 0, 1, new byte[256], doubleDensity: true) { HasData = false }]);
        card.Insert(0, disk);
        Hdc9234 chip = Select(card, SelectFloppy);
        Set(chip, 0, 0, 0, 0, 1, 0, 0, 1);
        Run(card, ReadLogical).Should().Be(DataError);
        (Get(chip, 8) & 0x3C).Should().Be(SyncError);
        card.WriteDma(0xFF, 0x5A);
        Set(chip, 0, 0, 0, 0, 1, 0, 0, 1);
        Run(card, WriteLogical).Should().Be(Good);
        FloppySector written = disk.Track(0, 0).Single();
        written.HasData.Should().BeTrue();
        written.Data[255].Should().Be(0x5A);
    }

    /// <summary>
    ///  A format told to write data fields that are no sector size leaves an empty track.
    /// </summary>
    /// <param name="blocks">The register's complemented count of 128-byte blocks.</param>
    [TestMethod]
    [DataRow(data: 0x00)]
    [DataRow(data: 0xFC)]
    [DataRow(data: 0xFF)]
    public void FormatsNothingReadableInOddSizes(int blocks)
    {
        Ti99HfdcController card = Card();
        Hdc9234 chip = Select(card, SelectFloppy);
        Set(chip, 4, 0, 0, 0xFC, (byte)blocks);
        Run(card, FormatTrack).Should().Be(Good);
        FloppyDisk disk = card.Drives[0].Disk ?? throw new AssertFailedException("The drive is empty.");
        disk.Track(0, 0).Should().BeEmpty();
        disk.Track(1, 0).Should().HaveCount(18);
    }

    /// <summary>
    ///  A sector that isn't there ends the command in its verify sequence with a compare error, and a track with no ID
    ///  field in its read ID sequence with a sync error.
    /// </summary>
    [TestMethod]
    public void MissingSectorsEndTheCommand()
    {
        Ti99HfdcController card = Card();
        Hdc9234 chip = Select(card, SelectFloppy);
        Set(chip, 0, 0, 0, 0, 40, 0, 0, 1);
        Run(card, ReadLogical).Should().Be(VerifyError);
        (Get(chip, 8) & 0x3C).Should().Be(CompareError);

        card.Insert(0, disk: null);
        Set(chip, 0, 0, 0, 0, 1, 0, 0, 1);
        Run(card, ReadLogical).Should().Be(IdError);
        (Get(chip, 8) & 0x3C).Should().Be(SyncError);
    }

    /// <summary>
    ///  A hard disk's ID fields have the cylinder's bits 8-10 in bits 4-6 of the head byte, which a seek uses, and its
    ///  drive says it is seeking until the heads settle.
    /// </summary>
    [TestMethod]
    public void HardDisksSeekPastCylinder255()
    {
        Ti99HfdcController card = Card();
        card.HardDrives[1].Insert(
            new MemoryBlockDevice(Ti99HardDisk.CreateBlank(cylinders: 615, "BIG"), isReadOnly: false));

        Hdc9234 chip = card.Controller;
        Set(chip, 7, 0xF1, 0x40, 0x20);
        Run(card, 0x26).Should().Be(Good);
        Set(chip, 3, 0, 0x22, 0x01);
        Run(card, SeekAndVerify).Should().Be(Good);
        card.HardDrives[1].Drive.Cylinder.Should().Be(0x201);
        Get(chip, 4).Should().Be(0x02, "the ID field first read, before the seek");
        Run(card, SeekAndVerify).Should().Be(Good);
        card.HardDrives[1].Drive.Cylinder.Should().Be(0x201);
        Get(chip, 4).Should().Be(0x22);
        Get(chip, 5).Should().Be(0x01);

        // Rate 0 steps in 21.8 µs, and a move of one cylinder settles in 3.3 ms.
        Set(chip, 8, 0x40);
        chip.WriteCommand(StepIn);
        card.Advance(300);
        chip.IsBusy.Should().BeFalse();
        (Get(chip, 9) & 0x20).Should().Be(0);
        card.Advance(3 * 3000);
        (Get(chip, 9) & 0x20).Should().Be(0);
        card.Advance(3000);
        (Get(chip, 9) & 0x20).Should().Be(0x20);
    }

    /// <summary>
    ///  A format writes the ID fields of the table in memory that the drive select command found the address of, each
    ///  with a data field of the size in register 7, in the density the mode says.
    /// </summary>
    /// <param name="singleDensity">Whether to format in single density, whose ID fields have no ident byte.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FormatsATrack(bool singleDensity)
    {
        Ti99HfdcController card = Card();
        card.Insert(0, new());
        Bit(card, 3, singleDensity);
        Bit(card, 2, !singleDensity);
        Hdc9234 chip = card.Controller;
        int address = 0x0800;
        foreach (byte sector in new byte[] { 2, 0, 1 })
        {
            byte[] id = singleDensity ? [0, 1, sector, 1] : [0xFE, 0, 1, sector, 1];
            foreach (byte value in id) { card.WriteDma(address++, value); }
        }

        Set(chip, 0, 0x00, 0x08, 0, 0, 0, 0, 0, 0xF1, (byte)(singleDensity ? 0x50 : 0x40), 0x20);
        Run(card, SelectFloppy).Should().Be(Good);

        // Head 1; three sectors of two 128-byte blocks, both counts complemented.
        Set(chip, 4, 1, 0, 0xFC, 0xFD);
        Run(card, FormatTrack).Should().Be(Good);
        FloppyDisk disk = card.Drives[0].Disk ?? throw new AssertFailedException("The drive is empty.");
        disk.Track(0, 0).Should().BeEmpty();
        var track = disk.Track(0, 1);
        track.Select(sector => (int)sector.Sector).Should().Equal(2, 0, 1);
        track.Should().OnlyContain(sector => sector.DoubleDensity != singleDensity
            && sector.Side == 1
            && sector.DataAddressMark == 0xFB);

        byte[] expected = [.. Enumerable.Repeat((byte)0xE5, 256)];
        foreach (FloppySector sector in track) { sector.Data.ToArray().Should().Equal(expected); }
    }
}
