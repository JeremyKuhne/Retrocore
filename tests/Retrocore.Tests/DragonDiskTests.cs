// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The Dragon's disk controller cartridge, and the DOSes that run on it and on the Color Computer's.
/// </summary>
[TestClass]
public class DragonDiskTests
{
    private const int TicksPerMillisecond = 1777;

    private static DragonDiskController Controller() => new(new byte[CocoDiskPak.RomSize]);

    // A side of 18 sectors, each filled with its side and number.
    private static FloppyDisk Disk(int sides = 2, int cylinders = 2, int size = JvcFormat.SectorSize)
    {
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < cylinders; cylinder++)
        {
            for (int side = 0; side < sides; side++)
            {
                for (int sector = 1; sector <= JvcFormat.SectorsPerTrack; sector++)
                {
                    byte[] data = new byte[size];
                    data.AsSpan().Fill((byte)((side << 7) | sector));
                    disk.Add(cylinder, side, new((byte)cylinder, (byte)side, (byte)sector, data, doubleDensity: true));
                }
            }
        }

        return disk;
    }

    // Ticks until the command ends or a limit, taking or giving each byte DRQ asks for.
    private static List<byte> Transfer(DragonDiskController controller, byte command, byte? write = null)
    {
        controller.Write(0xFF40, command, scs: true);
        List<byte> bytes = [];
        for (int tick = 0; tick < 2000 * TicksPerMillisecond && controller.Chip.IsBusy; tick++)
        {
            controller.Tick(1);
            if (!controller.Chip.DataRequest) { continue; }
            if (write is { } value) { controller.Write(0xFF43, value, scs: true); }
            else { bytes.Add(controller.Read(0xFF43, scs: true, floating: 0) ?? 0); }
        }

        controller.Chip.IsBusy.Should().BeFalse();
        return bytes;
    }

    /// <summary>
    ///  The chip answers where A2 and A3 are low, the latch takes writes where A3 is high, and the rest floats, all
    ///  repeated through SCS's 32 bytes.
    /// </summary>
    [TestMethod]
    public void DecodesA2AndA3()
    {
        DragonDiskController controller = Controller();
        controller.Tick(400 * TicksPerMillisecond);
        foreach (ushort bank in (ushort[])[0xFF40, 0xFF50])
        {
            controller.Write((ushort)(bank + 1), 0x21, scs: true);
            controller.Write((ushort)(bank + 6), 0x99, scs: true);
            controller.Read((ushort)(bank + 1), scs: true, floating: 0xA5).Should().Be(0x21);
            controller.Read((ushort)(bank + 2), scs: true, floating: 0xA5).Should().NotBe(0x99);
            controller.Peek((ushort)(bank + 5), scs: true, floating: 0xA5).Should().Be(0xA5);
            controller.Read((ushort)(bank + 8), scs: true, floating: 0xA5).Should().Be(0xA5);
            controller.Write((ushort)(bank + 0xF), 0x07, scs: true);
            controller.Control.Should().Be(0x07);
            controller.Chip.SelectedDrive.Should().Be(3);
            controller.Write((ushort)(bank + 8), 0x03, scs: true);
            controller.Chip.SelectedDrive.Should().Be(-1, "the motor's bit lets the drive be selected");
            controller.Read(bank, scs: false, floating: 0xA5).Should().BeNull();
        }
    }

    /// <summary>
    ///  The latch's bits: the drive, the motors, single density, and INTRQ's way to NMI. RESET clears it.
    /// </summary>
    [TestMethod]
    public void TheLatchSelects()
    {
        DragonDiskController controller = Controller();
        controller.Tick(400 * TicksPerMillisecond);
        controller.Chip.InterruptRequest.Should().BeTrue("the reset's Restore ends");
        controller.NonMaskableInterrupt.Should().BeFalse();
        controller.Write(0xFF48, 0x2D, scs: true);
        controller.Chip.SelectedDrive.Should().Be(1);
        controller.Chip.MotorOn.Should().BeTrue();
        controller.Chip.DoubleDensity.Should().BeFalse();
        controller.NonMaskableInterrupt.Should().BeTrue();
        controller.Halt.Should().BeFalse("nothing on the board drives HALT");
        controller.Write(0xFF48, 0x04, scs: true);
        controller.Chip.DoubleDensity.Should().BeTrue();
        controller.NonMaskableInterrupt.Should().BeFalse();

        controller.Reset();
        controller.Control.Should().Be(0);
        controller.Chip.MotorOn.Should().BeFalse();
        controller.Chip.Sector.Should().Be(1);
    }

    /// <summary>
    ///  Bit 1 of a sector command picks the side, which the ID must name, and DRQ drives CART.
    /// </summary>
    [TestMethod]
    public void CommandsPickTheSide()
    {
        DragonDiskController controller = Controller();
        controller.Chip.Insert(0, Disk());
        controller.Write(0xFF48, 0x04, scs: true);
        controller.Tick(400 * TicksPerMillisecond);
        controller.Write(0xFF42, 5, scs: true);
        Transfer(controller, 0x88).Should().HaveCount(256).And.AllBeEquivalentTo((byte)0x05);
        Transfer(controller, 0x8A).Should().HaveCount(256).And.AllBeEquivalentTo((byte)0x85);
        controller.Chip.Side.Should().Be(1);
        controller.Write(0xFF40, 0x03, scs: true);
        controller.Chip.Side.Should().Be(1, "a Type I command leaves the side select output");
        controller.Reset();
        controller.Chip.Side.Should().Be(0);

        controller.Write(0xFF48, 0x04, scs: true);
        controller.Tick(400 * TicksPerMillisecond);
        controller.Write(0xFF42, 5, scs: true);
        controller.Write(0xFF40, 0x88, scs: true);
        while (!controller.Chip.DataRequest)
        {
            controller.Cart(q: true).Should().BeFalse();
            controller.Tick(1);
        }

        controller.Cart(q: false).Should().BeTrue();
    }

    /// <summary>
    ///  An ID whose side byte is not the side select output's is not found.
    /// </summary>
    [TestMethod]
    public void ComparesTheIdsSide()
    {
        FloppyDisk disk = new();
        disk.Add(0, 1, new(0, 0, 1, new byte[256], doubleDensity: true));
        DragonDiskController controller = Controller();
        controller.Chip.Insert(0, disk);
        controller.Write(0xFF48, 0x04, scs: true);
        controller.Tick(400 * TicksPerMillisecond);
        controller.Write(0xFF42, 1, scs: true);
        Transfer(controller, 0x8A).Should().BeEmpty();
        (controller.Read(0xFF40, scs: true, floating: 0) & 0x10).Should().Be(0x10, "record not found");
    }

    /// <summary>
    ///  The L flag picks the table that turns an ID's length code into bytes. A length that is not the field's ends in a
    ///  CRC error, and leaves one when it writes.
    /// </summary>
    /// <param name="size">The sector's size.</param>
    /// <param name="command">Read sector, with and without the L flag.</param>
    /// <param name="moved">The bytes the command moves.</param>
    [TestMethod]
    [DataRow(128, 0x88, 128)]
    [DataRow(256, 0x88, 256)]
    [DataRow(1024, 0x88, 1024)]
    [DataRow(128, 0x80, 256)]
    [DataRow(512, 0x80, 1024)]
    [DataRow(1024, 0x80, 128)]
    public void TheLengthFlagPicksTheTable(int size, int command, int moved)
    {
        FloppyDisk disk = new();
        byte[] data = new byte[size];
        data.AsSpan().Fill(0x11);
        disk.Add(0, 0, new(0, 0, 1, data, doubleDensity: true));
        DragonDiskController controller = Controller();
        controller.Chip.Insert(0, disk);
        controller.Write(0xFF48, 0x04, scs: true);
        controller.Tick(400 * TicksPerMillisecond);
        controller.Write(0xFF42, 1, scs: true);
        List<byte> read = Transfer(controller, (byte)command);
        read.Should().HaveCount(moved);
        read.Take(size).Should().AllBeEquivalentTo((byte)0x11);
        int crcError = controller.Read(0xFF40, scs: true, floating: 0) & 0x08 ?? 0;
        crcError.Should().Be(size == moved ? 0 : 0x08);

        Transfer(controller, (byte)(command | 0x20), write: 0x22);
        FloppySector sector = disk.Track(0, 0)[0];
        sector.CrcError.Should().Be(size != moved);
        sector.Data.ToArray().Count(value => value == 0x22).Should().Be(Math.Min(size, moved));
    }

    /// <summary>
    ///  A Dragon takes its own controller and the Color Computer's; a Color Computer and its Multi-Pak refuse the
    ///  Dragon's.
    /// </summary>
    [TestMethod]
    public void GoesInADragon()
    {
        CocoRoms dragon = CocoRoms.ForDragon64(new byte[CocoRoms.DragonBasicSize], new byte[CocoRoms.DragonBasicSize]);
        CocoConfiguration configuration = new() { Model = CocoModel.Dragon64 };
        CocoMachine machine = new(configuration, dragon, Controller());
        machine.Bus.DiskController.Should().BeOfType<DragonDiskController>();
        machine.Devices.Select(device => device.Id).Should().Contain(["disk0", "disk3"]);
        machine.Bus.DiskController = new CocoDiskController(new byte[CocoDiskPak.RomSize], CocoModel.Dragon64);
        machine.Bus.DiskController.Should().BeOfType<CocoDiskController>();

        FluentActions.Invoking(() => machine.Bus.DiskController = new CocoDiskController(new byte[CocoDiskPak.RomSize]))
            .Should().Throw<ArgumentException>().WithMessage("*clock*");

        CocoMachine coco = new(new(), CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], []));
        FluentActions.Invoking(() => coco.Bus.DiskController = Controller())
            .Should().Throw<ArgumentException>().WithMessage("*goes in a Dragon*");

        FluentActions.Invoking(() => new CocoMultiPak(1).Fit(4, Controller()))
            .Should().Throw<ArgumentException>().WithMessage("*goes in a Dragon*");

        FluentActions.Invoking(() => new DragonDiskController(new byte[CocoDiskPak.RomSize], CocoModel.Coco2))
            .Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Tandy's cartridge names its drives as the machine's DOS does: from 0 in a Color Computer, and from 1 in a Dragon.
    /// </summary>
    /// <param name="model">The machine.</param>
    /// <param name="first">The first drive's number.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2, 0)]
    [DataRow(CocoModel.Tano64, 1)]
    public void TandysCartridgeNumbersItsDrivesAsTheDosDoes(CocoModel model, int first)
    {
        CocoDiskController pak = new(new byte[CocoRoms.BasicSize], model);
        pak.Drives.Select(drive => drive.Info.ShortName).Should().Equal([.. Enumerable.Range(first, 4).Select(drive => $"{drive}")]);
        pak.Drives[0].Info.Name.Should().Be($"Drive {first}");
    }

    /// <summary>
    ///  DragonDOS on Dragon Data's controller, and SuperDOS on the Color Computer's, format a disk, save a program, list the
    ///  directory and load the program back, through BASIC.
    /// </summary>
    /// <param name="model">The machine.</param>
    /// <param name="superDos">Whether it runs SuperDOS.</param>
    /// <param name="sides">The sides formatted.</param>
    [TestMethod]
    [DataRow(CocoModel.Dragon32, false, 1)]
    [DataRow(CocoModel.Dragon64, false, 2)]
    [DataRow(CocoModel.Tano64, true, 1)]
    [TestCategory("Integration")]
    public void FormatsSavesAndLoads(CocoModel model, bool superDos, int sides)
    {
        byte[] rom = CocoTestRoms.DragonDos(superDos);
        CocoDiskPak pak = superDos ? new CocoDiskController(rom, model) : new DragonDiskController(rom, model);
        CocoMachine machine = new(new() { Model = model }, CocoTestRoms.Dragon(model), pak);
        FloppyDisk disk = new();
        pak.Drives[0].Insert(disk, "blank", "DMK");
        Run(machine, 3, $"DSKINIT1,{sides}\r");
        Run(machine, 3);
        while (disk.Cylinders < 40 || pak.Chip.MotorOn) { Run(machine, 1); }
        Run(machine, 0, "10 PRINT 6*7\rSAVE\"ANSWER\"\r");
        Run(machine, 8, "NEW\rDIR\r");
        Run(machine, 8, "LOAD\"ANSWER\"\r");
        Run(machine, 6, "RUN\r");
        Run(machine, 3);
        string screen = string.Join('\n', machine.Bus.TextRows());
        Console.WriteLine(screen);
        screen.Should().Contain("ANSWER  .BAS").And.Contain("FREE").And.Contain("\n 42");
        disk.Cylinders.Should().Be(40);
        disk.Sides.Should().Be(sides);
        VdkFormat.Encode(disk).Losses.Should().BeEmpty();
    }

    /// <summary>
    ///  A VDK image reads by its header, whatever its extension, and saves back with it, its tracks and sides grown to
    ///  the disk's.
    /// </summary>
    [TestMethod]
    public void VdkKeepsItsHeader()
    {
        byte[] header = [(byte)'d', (byte)'k', 16, 0, 0x10, 0x10, 2, 0x10, 40, 1, 1, 4 << 3, .. "GAME"u8];
        byte[] body = new byte[40 * 18 * 256];
        for (int at = 0; at < body.Length; at++) { body[at] = (byte)(at >> 8); }
        byte[] image = [.. header, .. body];

        (FloppyDisk disk, string format) = Trs80DiskImage.ReadCoco(image, ".dsk");
        format.Should().Be("VDK");
        disk.Track(3, 0)[2].Data[0].Should().Be((3 * 18) + 2);
        disk.Track(3, 0)[2].Sector.Should().Be(3);
        FloppyImageCodec codec = FloppyImageCodec.ForImage(format, image) ?? throw new AssertFailedException("No codec.");
        codec.Encode(disk.Snapshot()).Bytes.Should().Equal(image);
        FloppyImageCodec? kept = FloppyImageCodec.ForLayout(format, codec.Layout ?? []);
        kept?.Encode(disk.Snapshot()).Bytes.Should().Equal(image, "a recovery journal keeps the header");

        for (byte sector = 1; sector <= 18; sector++)
        {
            disk.Add(41, 1, new(41, 1, sector, new byte[256], doubleDensity: true));
        }

        EncodedImage grown = codec.Encode(disk.Snapshot());
        grown.Losses.Should().NotBeEmpty("track 40 and most of side 1 have no sectors");
        grown.Bytes[8..12].Should().Equal(42, 2, 1, 4 << 3);
        grown.Bytes.Should().HaveCount(16 + (42 * 2 * 18 * 256));
        VdkFormat.Encode(VdkFormat.Read(image)).Bytes[..12].Should().Equal((byte)'d', (byte)'k', 12, 0, 0x10, 0x10, 3, 0, 40, 1, 0, 0);
    }

    /// <summary>
    ///  A file with a compressed body, a wrong length or another signature is no VDK image.
    /// </summary>
    /// <param name="offset">The byte changed.</param>
    /// <param name="value">Its value.</param>
    [TestMethod]
    [DataRow(0, 'D')]
    [DataRow(2, 11)]
    [DataRow(8, 41)]
    [DataRow(9, 3)]
    [DataRow(11, 1)]
    public void RefusesOtherFiles(int offset, int value)
    {
        byte[] image = VdkFormat.Encode(Disk(sides: 1, cylinders: 40)).Bytes;
        VdkFormat.IsVdk(image).Should().BeTrue();
        image[offset] = (byte)value;
        VdkFormat.IsVdk(image).Should().BeFalse();
        FluentActions.Invoking(() => Trs80DiskImage.ReadCoco(image, ".vdk")).Should().Throw<InvalidDataException>();
    }

    private static void Run(CocoMachine machine, double seconds, string type = "")
    {
        machine.Run((ulong)(seconds * machine.Configuration.Board.ClockHertz));
        foreach (char character in type) { machine.Bus.Keyboard.Type((byte)character); }
    }
}
