// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The Color Computer's disk controller cartridge running Disk Extended Color BASIC.
/// </summary>
[TestClass]
public class CocoDiskTests
{
    private const int ControllerClock = (int)(2 * CocoTiming.ClockHertz);
    private const int CyclesPerMillisecond = ControllerClock / 1000;

    /// <summary>
    ///  The 1 MHz WD1793's Type I rates do not change when the control latch selects FM instead of MFM.
    /// </summary>
    /// <param name="doubleDensity">The density.</param>
    /// <param name="rate">The command's rate bits.</param>
    /// <param name="milliseconds">The step interval.</param>
    [TestMethod]
    [DataRow(false, 0, 6)]
    [DataRow(false, 1, 12)]
    [DataRow(false, 2, 20)]
    [DataRow(false, 3, 30)]
    [DataRow(true, 0, 6)]
    [DataRow(true, 1, 12)]
    [DataRow(true, 2, 20)]
    [DataRow(true, 3, 30)]
    public void TypeOneUsesWd1793Rates(bool doubleDensity, int rate, int milliseconds)
    {
        CocoDiskController controller = new(new byte[CocoRoms.BasicSize]);
        controller.Write(0xFF40, 0x29);
        if (!doubleDensity)
        {
            controller.Reset();
            controller.Chip.DoubleDensity.Should().BeFalse("reset selects FM, not an FD1771");
            controller.Write(0xFF40, 0x09);
        }

        controller.Write(0xFF48, (byte)(0x50 | rate));
        controller.Tick(milliseconds * CyclesPerMillisecond - 1);
        controller.Chip.IsBusy.Should().BeTrue();
        controller.Chip.InterruptRequest.Should().BeFalse();
        controller.Tick(1);
        controller.Chip.IsBusy.Should().BeFalse();
        controller.Chip.InterruptRequest.Should().BeTrue();
        controller.Chip.Cylinder(0).Should().Be(1);
        controller.Chip.Track.Should().Be(1);
    }

    /// <summary>
    ///  A missing ID ends the WD1793's read sector or read address at the fifth index edge, in either density.
    /// </summary>
    /// <param name="doubleDensity">The selected density, opposite the disk's.</param>
    /// <param name="command">Read sector or read address.</param>
    [TestMethod]
    [DataRow(false, 0x80)]
    [DataRow(false, 0xC0)]
    [DataRow(true, 0x80)]
    [DataRow(true, 0xC0)]
    public void MissingIdWaitsForFiveIndexPulses(bool doubleDensity, int command)
    {
        CocoDiskController controller = new(new byte[CocoRoms.BasicSize]);
        FloppyDisk disk = new();
        disk.Add(0, 0, new(0, 0, 1, new byte[128], !doubleDensity));
        controller.Chip.Insert(0, disk);
        controller.Write(0xFF40, doubleDensity ? (byte)0xA9 : (byte)0x89);
        controller.Write(0xFF4A, 1);

        // Begin outside the initial index pulse, so all five counted edges are unambiguous.
        int indexWidth = 4 * CyclesPerMillisecond;
        int revolution = 200 * CyclesPerMillisecond;
        controller.Tick(indexWidth);
        controller.Write(0xFF48, (byte)command);
        controller.Tick(revolution - indexWidth);
        for (int pulse = 1; pulse <= 4; pulse++)
        {
            controller.Chip.IsBusy.Should().BeTrue($"index pulse {pulse} is not the fifth");
            controller.Chip.InterruptRequest.Should().BeFalse();
            controller.Chip.DataRequest.Should().BeFalse("the other density's ID is not readable");
            if (pulse < 4) { controller.Tick(revolution); }
        }

        controller.Tick(revolution - 1);
        controller.Chip.IsBusy.Should().BeTrue("the fifth index edge has not arrived");
        controller.Tick(1);
        controller.Chip.IsBusy.Should().BeFalse();
        controller.Chip.InterruptRequest.Should().BeTrue();
        controller.Chip.Peek(0).Should().Be(0x10, "record not found, not lost data or not ready");
        controller.Halt.Should().BeFalse("INTRQ clears halt enable even in FM");
        controller.NonMaskableInterrupt.Should().Be(doubleDensity, "bit 5 gates NMI");
        controller.Read(0xFF48, 0).Should().Be(0x10);
        controller.Chip.InterruptRequest.Should().BeFalse();
        controller.NonMaskableInterrupt.Should().BeFalse();
    }

    /// <summary>
    ///  READY is tied true, so a read written before its drive is selected waits for the disk, as OS-9 Level One's
    ///  driver has it, rather than ending as not ready.
    /// </summary>
    [TestMethod]
    public void CommandBeforeSelectWaitsForTheDisk()
    {
        CocoDiskController controller = new(new byte[CocoRoms.BasicSize]);
        controller.Chip.Insert(0, JvcFormat.Formatted());
        controller.Write(0xFF40, 0x08);
        controller.Write(0xFF4A, 1);
        controller.Write(0xFF48, 0x80);
        controller.Tick(2_000 * CyclesPerMillisecond);
        controller.Chip.IsBusy.Should().BeTrue("no index pulse has come to count");
        controller.Read(0xFF48, 0).Should().Be(0x01, "busy, and ready");

        controller.Write(0xFF40, 0x29);
        controller.NonMaskableInterrupt.Should().BeFalse("the command has not ended");
        for (int cycle = 0; !controller.Chip.DataRequest && cycle < 250 * CyclesPerMillisecond; cycle++)
        {
            controller.Tick(1);
        }

        controller.Chip.DataRequest.Should().BeTrue();
        controller.Read(0xFF4B, 0).Should().Be(0xFF, "the sector's first byte");
    }

    /// <summary>
    ///  With no disk a read goes on until a force interrupt ends it, READY being tied true.
    /// </summary>
    [TestMethod]
    public void EmptyDriveSearchesUntilInterrupted()
    {
        CocoDiskController controller = new(new byte[CocoRoms.BasicSize]);
        controller.Write(0xFF40, 0x29);
        controller.Write(0xFF48, 0x80);
        controller.Tick(3_000 * CyclesPerMillisecond);
        controller.Chip.IsBusy.Should().BeTrue();
        controller.Write(0xFF48, 0xD0);
        controller.Chip.IsBusy.Should().BeFalse();
        controller.NonMaskableInterrupt.Should().BeFalse("$D0 ends a command without INTRQ");
    }

    /// <summary>
    ///  A write to a protected disk selected after the command, when the controller could no longer refuse it, leaves
    ///  the disk alone: the drive does not write.
    /// </summary>
    [TestMethod]
    public void ProtectedDiskSelectedDuringAWriteIsKept()
    {
        CocoDiskController controller = new(new byte[CocoRoms.BasicSize]);
        FloppyDisk disk = JvcFormat.Formatted();
        disk.IsWriteProtected = true;
        controller.Chip.Insert(0, disk);
        controller.Write(0xFF40, 0x08);
        controller.Write(0xFF4A, 1);
        controller.Write(0xFF48, 0xA0);
        controller.Write(0xFF40, 0x29);
        for (int cycle = 0; controller.Chip.IsBusy && cycle < 500 * CyclesPerMillisecond; cycle++)
        {
            if (controller.Chip.DataRequest) { controller.Write(0xFF4B, 0x42); }
            controller.Tick(1);
        }

        controller.Chip.IsBusy.Should().BeFalse();
        disk.IsDirty.Should().BeFalse();
        disk.Track(0, 0)[0].Data.ToArray().Should().AllBeEquivalentTo((byte)0xFF);
    }

    /// <summary>
    ///  Disk BASIC gives an I/O error for a drive with no disk: it times the controller out itself.
    /// </summary>
    [TestMethod]
    public void EmptyDriveIsAnIoError()
    {
        CocoMachine machine = Create(CocoModel.Coco2);
        CocoMachineTests.Type(machine, "dir\r");
        WaitForOk(machine, limit: 60, disk: MediaSpeed.Normal);
        CocoMachineTests.Screen(machine).Should().Contain("?IO ERROR");
    }

    /// <summary>
    ///  FM and MFM keep their byte rates, but both use the WD1793's deleted-record status and write mark.
    /// </summary>
    /// <param name="doubleDensity">The density.</param>
    /// <param name="mark">The initial record mark.</param>
    [TestMethod]
    [DataRow(false, 0xFB)]
    [DataRow(false, 0xF8)]
    [DataRow(true, 0xFB)]
    [DataRow(true, 0xF8)]
    public void TransfersUseWd1793RecordMarks(bool doubleDensity, int mark)
    {
        CocoDiskController controller = new(new byte[CocoRoms.BasicSize]);
        byte[] data = [.. Enumerable.Range(0, 128).Select(index => (byte)index)];
        FloppyDisk disk = new();
        FloppySector sector = new(0, 0, 1, data, doubleDensity, (byte)mark);
        disk.Add(0, 0, sector);
        controller.Chip.Insert(0, disk);
        byte control = doubleDensity ? (byte)0xA9 : (byte)0x89;
        controller.Write(0xFF40, control);
        controller.Write(0xFF4A, 1);
        controller.Write(0xFF48, 0x80);
        controller.Halt.Should().BeTrue();
        List<byte> read = [];
        int previous = -1;
        int byteCycles = ControllerClock / (doubleDensity ? 31250 : 15625);
        for (int cycle = 0; cycle < ControllerClock && controller.Chip.IsBusy; cycle++)
        {
            controller.Tick(1);
            if (!controller.Chip.DataRequest) { continue; }
            controller.Halt.Should().BeFalse("DRQ releases HALT");
            if (previous >= 0) { (cycle - previous).Should().Be(byteCycles); }
            previous = cycle;
            read.Add(controller.Read(0xFF4B, 0));
        }

        controller.Chip.IsBusy.Should().BeFalse();
        read.Should().Equal(data);
        controller.Chip.Peek(0).Should().Be(mark == 0xFB ? (byte)0 : (byte)0x20);
        controller.NonMaskableInterrupt.Should().Be(doubleDensity);
        controller.Halt.Should().BeFalse();
        controller.Read(0xFF48, 0);

        controller.Write(0xFF40, control);
        controller.Write(0xFF48, 0xA1);
        int written = 0;
        for (int cycle = 0; cycle < ControllerClock && controller.Chip.IsBusy; cycle++)
        {
            controller.Tick(1);
            if (!controller.Chip.DataRequest) { continue; }
            controller.Write(0xFF4B, 0x55);
            written++;
        }

        controller.Chip.IsBusy.Should().BeFalse();
        written.Should().Be(data.Length);
        controller.Chip.Peek(0).Should().Be(0);
        sector.DataAddressMark.Should().Be(0xF8, "WD1793 a0 selects $F8, not FD1771's $FA");
        sector.Data.ToArray().Should().OnlyContain(value => value == 0x55);
    }

    /// <summary>
    ///  Both installed media kinds unpace only while their selected drive is active.
    /// </summary>
    /// <param name="model">The Color Computer model.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco1)]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void MediaSpeedTracksCassetteAndDisk(CocoModel model)
    {
        int kilobytes = model == CocoModel.Coco3 ? 128 : 64;
        CocoDiskController controller = new(CocoTestRoms.DiskBasic());
        CocoMachine machine = new(
            new() { Model = model, RamKilobytes = kilobytes },
            CocoTestRoms.Load(model),
            controller);

        machine.Bus.Pia1.Write(1, 0x34);
        MediaSpeedPolicy speed = new(new CocoDebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));
        speed.HasTape.Should().BeTrue();
        speed.HasDisk.Should().BeTrue();
        speed.Accelerated.Should().BeFalse();

        machine.Cassette.Play(new CassetteImage([0x55, 0x3C]), "test");
        machine.Bus.Pia1.Write(1, 0x3C);
        speed.Active(tape: true).Should().BeSameAs(machine.Cassette);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: true, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: true, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        machine.Bus.Cassette.Stop();
        speed.Active(tape: true).Should().BeNull();
        speed.Accelerated.Should().BeFalse("a closed relay does not make a stopped tape active");
        machine.Cassette.Play(new CassetteImage([0x55, 0x3C]), "test");
        speed.Accelerated.Should().BeTrue();
        machine.Bus.Pia1.Write(1, 0x34);
        speed.Active(tape: true).Should().BeNull();
        speed.Accelerated.Should().BeFalse();

        controller.Drives[0].Insert(JvcFormat.Formatted(), "test", "JVC");
        machine.Bus.Write(0xFF40, 0x29);
        machine.Bus.Write(0xFF4A, 1);
        machine.Bus.Write(0xFF48, 0x80);
        controller.Drives[0].Activity.Should().Be(DeviceActivity.Reading);
        speed.Active(tape: false).Should().BeSameAs(controller.Drives[0]);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        machine.Bus.Write(0xFF48, 0xD0);
        speed.Active(tape: false).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
    }

    /// <summary>
    ///  Disk BASIC formats a blank disk, saves a program, lists the directory and loads the program back.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void FormatsSavesAndLoads(CocoModel model)
    {
        CocoMachine machine = Create(model);
        CocoMachineTests.Screen(machine).Should().Contain("DISK EXTENDED COLOR BASIC");

        FloppyDisk disk = new();
        machine.Bus.DiskController?.Drives[0].Insert(disk, "blank", "dsk");
        CocoMachineTests.Type(machine, "dskini0\r");
        double seconds = WaitForOk(machine, limit: 120, disk: MediaSpeed.Normal);
        Console.WriteLine($"DSKINI took {seconds:F1} s");
        CocoMachineTests.Screen(machine).Should().NotContain("ERROR");
        disk.Cylinders.Should().Be(JvcFormat.Tracks);

        // DSKINI leaves what JvcFormat.Formatted makes.
        JvcFormat.Write(disk).Should().Equal(JvcFormat.Write(JvcFormat.Formatted()));

        CocoMachineTests.Type(machine, "10 print \"saved\";6*7\rsave \"hello\"\r");
        WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Type(machine, "new\rdir\r");
        WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Screen(machine).Should().Contain("HELLO").And.Contain("BAS");

        CocoMachineTests.Type(machine, "load \"hello\"\r");
        WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Type(machine, "run\r");
        string screen = CocoMachineTests.Screen(machine);
        Console.WriteLine(screen);
        screen.Should().Contain("SAVED 42");

        // The disk reads back as a JVC image Disk BASIC's own format matches.
        byte[] image = JvcFormat.Write(disk);
        image.Should().HaveCount(JvcFormat.Tracks * JvcFormat.SectorsPerTrack * JvcFormat.SectorSize);
    }

    /// <summary>
    ///  A disk formatted by <see cref="JvcFormat.Formatted"/> reads as an empty disk with all its space free.
    /// </summary>
    [TestMethod]
    public void FormattedDiskIsEmpty()
    {
        CocoMachine machine = Create(CocoModel.Coco2);
        machine.Bus.DiskController?.Drives[0].Insert(JvcFormat.Formatted(), "formatted", "dsk");
        CocoMachineTests.Type(machine, "print free(0)\r");
        WaitForOk(machine, limit: 10, disk: MediaSpeed.Normal);
        CocoMachineTests.Screen(machine).Should().Contain(" 68 ");
    }

    /// <summary>
    ///  JVC images keep their sectors through a write and read.
    /// </summary>
    [TestMethod]
    public void JvcRoundTrips()
    {
        byte[] image = new byte[JvcFormat.Tracks * JvcFormat.SectorsPerTrack * JvcFormat.SectorSize];
        new Random(7).NextBytes(image);
        JvcFormat.Write(JvcFormat.Read(image)).Should().Equal(image);

        // A header of two sides doubles the tracks' sectors.
        byte[] sided = [JvcFormat.SectorsPerTrack, 2, .. image, .. image];
        FloppyDisk disk = JvcFormat.Read(sided);
        disk.Sides.Should().Be(2);
        disk.Track(0, 1)[0].Data.ToArray().Should().Equal(image[(18 * 256)..(19 * 256)]);
        JvcFormat.Write(disk).Should().Equal(sided);
    }

    /// <summary>
    ///  A headerless image of an OS-9 disk has the sides its identification sector gives, and saves back without a
    ///  header; one whose sector does not describe the image has one side.
    /// </summary>
    [TestMethod]
    public void Os9DiskGivesItsSides()
    {
        // DD.TOT, 1,440 sectors; DD.FMT, two sides and double density; DD.SPT, 18.
        byte[] image = new byte[1440 * JvcFormat.SectorSize];
        new Random(9).NextBytes(image);
        ((ReadOnlySpan<byte>)[0x00, 0x05, 0xA0]).CopyTo(image);
        ((ReadOnlySpan<byte>)[0x03, 0x00, 0x12]).CopyTo(image.AsSpan(0x10));
        FloppyDisk disk = JvcFormat.Read(image);
        disk.Sides.Should().Be(2);
        disk.Cylinders.Should().Be(40);
        disk.Track(0, 1)[0].Data.ToArray().Should().Equal(image[(18 * 256)..(19 * 256)]);
        JvcFormat.Write(disk).Should().Equal(image);
        JvcFormat.Encode(disk, []).Bytes.Should().Equal(image);

        // Without that sector the two sides need a header.
        FloppySector identification = disk.Track(0, 0)[0];
        disk.Write(identification, new byte[256], 0xFB);
        byte[] saved = JvcFormat.Write(disk);
        saved[..2].Should().Equal([18, 2]);
        JvcFormat.Read(saved).Sides.Should().Be(2);

        // One side of 80 tracks whose first sector describes two of 40 needs one that says one.
        image[0x10] = 0x02;
        disk = JvcFormat.Read(image);
        disk.Sides.Should().Be(1);
        disk.Cylinders.Should().Be(80);
        JvcFormat.Write(disk).Should().Equal(image);
        image[0x10] = 0x03;
        disk.Write(disk.Track(0, 0)[0], image.AsSpan(0, 256), 0xFB);
        saved = JvcFormat.Write(disk);
        saved.Should().Equal([18, 1, .. image]);
        JvcFormat.Read(saved).Sides.Should().Be(1);
    }

    /// <summary>
    ///  A disk with tracks of more sectors than Disk BASIC's writes them with a header that says so, and one whose
    ///  tracks differ is not written, rather than losing the rest.
    /// </summary>
    [TestMethod]
    public void JvcKeepsTracksOfOtherGeometries()
    {
        byte[] image = [19, .. new byte[19 * JvcFormat.SectorSize]];
        FloppyDisk disk = JvcFormat.Read(image);
        disk.Track(0, 0).Should().HaveCount(19);
        JvcFormat.Write(disk).Should().Equal(image);

        disk.Add(1, 0, new(1, 0, 1, new byte[JvcFormat.SectorSize], doubleDensity: true));
        Action write = () => JvcFormat.Write(disk);
        write.Should().Throw<InvalidOperationException>().WithMessage("*Sectors 1-19 missing*track 1*");
    }

    /// <summary>
    ///  Runs until the screen's last line with text is OK.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="limit">The most seconds to run.</param>
    /// <param name="disk">The disk speed; controller, ROM and save fidelity tests select Normal.</param>
    /// <returns>The seconds it took.</returns>
    internal static double WaitForOk(CocoMachine machine, double limit, MediaSpeed disk = MediaSpeed.Skip)
    {
        ulong start = machine.Processor.CycleCount;
        CocoDebugTarget target = new(machine);
        MediaRun.Until(target, Done, (ulong)(limit * CocoTiming.ClockHertz), "CoCo BASIC's OK prompt", disk: disk);
        return (machine.Processor.CycleCount - start) / CocoTiming.ClockHertz;

        bool Done()
        {
            string last = machine.Bus.TextRows().Select(row => row.Trim()).LastOrDefault(row => row.Length > 0) ?? "";
            return last == "OK";
        }
    }

    /// <summary>
    ///  Creates a machine with the disk controller and runs it until BASIC is ready.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The machine.</returns>
    internal static CocoMachine Create(CocoModel model)
    {
        int kilobytes = model == CocoModel.Coco3 ? 128 : 64;
        CocoMachine machine = new(
            new() { Model = model, RamKilobytes = kilobytes },
            CocoTestRoms.Load(model),
            new CocoDiskController(CocoTestRoms.DiskBasic()));

        machine.Run(3 * (ulong)CocoTiming.ClockHertz);
        return machine;
    }
}
