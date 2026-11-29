// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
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
