// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh 128K's and 512K's drives: the speed the sound words' low bytes set, the IWM's and the VIA's lines,
///  and the disks a host puts in; and Apple's ROM starting a System disk.
/// </summary>
[TestClass]
public class MacDrivesTests
{
    // The Finder of the MacWorks XL System Disk, as MAME's mac128k has it in memory: the SHA-256 of the 21,888 bytes.
    // Its mac512k has the same.
    private const string FinderScreen = "010f3a0f6ca1a8da1d399143264ec0cea0a040718ab306d59d908259af19909f";

    /// <summary>
    ///  The ROM's bytes, its register run backward from <c>$0B</c>, leave a step less of the line each, from 40.
    /// </summary>
    [TestMethod]
    public void RomsBytesGoUpByAStep()
    {
        int value = 0x0B;
        for (int step = 0; step <= 40; step++)
        {
            MacDiskSpeed.StepsLeft((byte)value).Should().Be(40 - step);
            MacDiskSpeed.StepsLeft((byte)(value | 0xC0)).Should().Be(40 - step, "the high bits aren't used");
            value = (value >> 1) | (((value ^ (value >> 1)) & 1) << 5);
        }

        MacDiskSpeed.StepsLeft(value: 0).Should().Be(0);
    }

    /// <summary>
    ///  The motor settles at the average of the lines' speeds.
    /// </summary>
    [TestMethod]
    public void MotorAveragesTheLines()
    {
        MacDiskSpeed speed = new();
        for (int line = 0; line < 12_000; line++) { speed.AddLine(value: line % 10 < 5 ? (byte)0x0B : (byte)0x05); }
        speed.Speed.Should().BeApproximately(MacDiskSpeed.SpeedFor(39.5 / 44), 0.5);
    }

    /// <summary>
    ///  The drive's speeds are in its specification's ranges (699-0285-A, 2.17.1).
    /// </summary>
    [TestMethod]
    public void SpeedsAreTheDrives()
    {
        MacDiskSpeed.SpeedFor(0.094).Should().BeInRange(305, 380);
        MacDiskSpeed.SpeedFor(0.91).Should().BeInRange(625, 780);
    }

    /// <summary>
    ///  The IWM's first drive is the internal one, and its second the external one, whose lines float until it is
    ///  plugged in; PA5 is SEL.
    /// </summary>
    [TestMethod]
    public void IwmReachesTheDrives()
    {
        MacintoshMachine machine = new(MacModel.Mac128K, new byte[MacModel.Mac128K.RomSize]);
        MacDrives drives = machine.Bus.Drives;
        ((IMachine)machine).Devices.Should().Equal(drives.Internal, machine.Bus.ModemPort.Device, machine.Bus.PrinterPort.Device);
        drives.Sense.Should().BeTrue("no drive is enabled");

        drives.SetLines(phases: 7, drive: 1);
        drives.Select(select: false);
        drives.Sense.Should().BeFalse("the drive is there");
        drives.Internal.Head.Selected.Should().BeTrue();
        drives.SetLines(phases: 7, drive: 2);
        drives.Sense.Should().BeTrue("no external drive is");
        drives.HasExternal = true;
        drives.Sense.Should().BeFalse();
        ((IMachine)machine).Devices.Should().Equal(
            drives.Internal,
            drives.External,
            machine.Bus.ModemPort.Device,
            machine.Bus.PrinterPort.Device);

        // Line 8, no disk, needs SEL, and line 0 is the direction, inward. The VIA's PA5 makes SEL.
        drives.SetLines(phases: 0, drive: 2);
        MacBusTests.WriteByte(machine.Bus, address: 0xEF_E7FE, value: 0x20);
        MacBusTests.WriteByte(machine.Bus, address: 0xEF_FFFE, value: 0xDF);
        drives.Sense.Should().BeFalse();
        MacBusTests.WriteByte(machine.Bus, address: 0xEF_FFFE, value: 0x20);
        drives.Sense.Should().BeTrue();
        drives.External.Insert(Blank(drives.External));
        drives.Sense.Should().BeFalse();
    }

    /// <summary>
    ///  A host's disk keeps its name and changes, and one the machine ejects waits for the host.
    /// </summary>
    [TestMethod]
    public void DrivesHoldTheHostsDisks()
    {
        MacintoshMachine machine = new(MacModel.Mac128K, new byte[MacModel.Mac128K.RomSize]);
        MacDrives drives = machine.Bus.Drives;
        MacFloppyDrive drive = drives.Internal;
        drive.Media.Should().BeNull();
        drive.Eject().Should().BeNull();
        Action protect = () => drive.SetWriteProtected(writeProtected: true);
        protect.Should().Throw<InvalidOperationException>();

        DiskCopyImage disk = Blank(drive);
        int generation = drive.MountGeneration;
        drive.Mount(disk, "a.dc42", "DC42");
        drive.MountGeneration.Should().NotBe(generation);
        drive.Media.Should().Be(new MediaState("a.dc42", "DC42", WriteProtected: false, Changed: false));
        drive.Medium.Should().BeSameAs(disk);
        drive.SetWriteProtected(writeProtected: true);
        disk.IsWriteProtected.Should().BeTrue();
        drive.Saved("b.dc42", "DC42", whole: true);
        drive.Media.Should().Be(new MediaState("b.dc42", "DC42", WriteProtected: true, Changed: false));

        generation = drive.MountGeneration;
        drives.Select(select: false);
        drives.SetLines(phases: 7, drive: 1);
        drive.HasEjected.Should().BeFalse();
        drives.SetLines(phases: 0xF, drive: 1);
        drive.HasEjected.Should().BeTrue();
        drive.MountGeneration.Should().NotBe(generation);
        drive.Media.Should().BeNull();
        drive.TakeEjected().Should().Equal(new EjectedMedium(disk, "b.dc42", "DC42"));
        drive.TakeEjected().Should().BeEmpty();

        DiskCopyImage twoSides = DiskCopyImage.Create("", new byte[1600 * 512], [], formatByte: 0x22);
        Action insert = () => drive.Insert(twoSides);
        insert.Should().Throw<ArgumentException>();
        Action blank = () => drive.CreateBlank("800K", size: null);
        blank.Should().Throw<ArgumentException>();
        drive.Activity.Should().Be(DeviceActivity.Idle);
    }

    /// <summary>
    ///  Apple's ROM starts the Finder from a System disk, with the screen that MAME's machine has.
    /// </summary>
    /// <param name="is512K">Whether it is the 512K, else the 128K.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SystemDiskStartsTheFinder(bool is512K)
    {
        MacintoshMachine machine = MacRoms.LoadMachine(is512K ? MacModel.Mac512K : MacModel.Mac128K);
        machine.Bus.Drives.Internal.Insert(SystemDisk());
        RunUntil(machine, () => ScreenHash(machine) == FinderScreen, seconds: 60).Should().BeTrue();
    }

    /// <summary>
    ///  The Finder initializes a blank disk in the external drive: it formats every track, reads it back, and writes a
    ///  directory with the name typed. Its package has the formatting code.
    /// </summary>
    /// <param name="skips">Whether the disk speed is Skip.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FinderInitializesADisk(bool skips)
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.Mac128K);
        MacDebugTarget target = new(machine);
        MediaSpeedPolicy policy = new(target);
        policy.Apply((Tape: null, Disk: skips ? MediaSpeed.Skip : MediaSpeed.Fast));
        machine.Bus.Drives.HasExternal = true;
        machine.Bus.Drives.Internal.Insert(SystemDisk());
        RunUntil(machine, () => ScreenHash(machine) == FinderScreen, seconds: 60).Should().BeTrue();

        MacFloppyDrive drive = machine.Bus.Drives.External;
        DiskCopyImage disk = Blank(drive);
        drive.Insert(disk);
        machine.Run(8 * MacintoshMachine.ClocksPerSecond);

        // The Initialize button of the Finder's "This is not a Macintosh disk".
        Point(machine, x: 347, y: 153);
        machine.Bus.Mouse.ButtonPressed = true;
        machine.Run(MacintoshMachine.ClocksPerSecond / 5);
        machine.Bus.Mouse.ButtonPressed = false;
        Run(() => drive.Drive.Track == 79, seconds: 60).Should().BeTrue("it formats the disk");
        Run(() => !drive.Drive.IsMotorOn, seconds: 60).Should().BeTrue();
        machine.Run(MacintoshMachine.ClocksPerSecond);
        foreach (char character in "Test\r") { machine.Bus.Keyboard.Type(character).Should().BeTrue(); }
        Run(() => disk.IsDirty, seconds: 30).Should().BeTrue();
        Run(() => !drive.Drive.IsMotorOn, seconds: 30).Should().BeTrue();

        // Block 2: the signature of the first file system, and the volume's name.
        ReadOnlySpan<byte> directory = disk.Data.Slice(2 * DiskCopyImage.SectorSize, DiskCopyImage.SectorSize);
        directory[..2].ToArray().Should().Equal(0xD2, 0xD7);
        directory.Slice(36, 5).ToArray().Should().Equal("\u0004Test"u8.ToArray());

        // Looks four times a second, as RunUntil does.
        bool Run(Func<bool> done, int seconds)
        {
            for (int i = 0; i < seconds * 4; i++)
            {
                ulong end = target.MachineTicks + (ulong)(target.MachineHertz / 4);
                while (target.MachineTicks < end) { policy.RunWithinMachineTicks(end - target.MachineTicks, 1000); }
                if (done()) { return true; }
            }

            return false;
        }
    }

    private static DiskCopyImage Blank(MacFloppyDrive drive) => (DiskCopyImage)drive.CreateBlank("400K", size: null);

    /// <summary>
    ///  Loads the 400K System disk, or ends the test inconclusive without it.
    /// </summary>
    /// <returns>The disk.</returns>
    internal static DiskCopyImage SystemDisk() => DiskCopyImage.Load(File.ReadAllBytes(
        Path.Join(MacWorksDisks.Directory(), "MacWorks XL", "MacWorks XL System Disk.dc42")));

    private static string ScreenHash(MacintoshMachine machine) => MacintoshMachineTests.ScreenHash(machine);

    /// <summary>
    ///  Runs a machine until something is so, looking four times a second.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="done">Whether it is so.</param>
    /// <param name="seconds">The most seconds to run.</param>
    /// <returns>Whether it came to be so.</returns>
    internal static bool RunUntil(MacintoshMachine machine, Func<bool> done, int seconds)
    {
        for (int i = 0; i < seconds * 4; i++)
        {
            machine.Run(MacintoshMachine.ClocksPerSecond / 4);
            if (done()) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Moves the mouse in small steps, which the ROM doesn't speed up, until the ROM has the pointer at a place.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="x">The place's column.</param>
    /// <param name="y">The place's line.</param>
    internal static void Point(MacintoshMachine machine, int x, int y)
    {
        const int Vertical = 0x830;
        for (int i = 0; i < 400; i++)
        {
            Span<byte> ram = machine.Bus.Ram;
            int down = y - ((ram[Vertical] << 8) | ram[Vertical + 1]);
            int right = x - ((ram[Vertical + 2] << 8) | ram[Vertical + 3]);
            if (down == 0 && right == 0) { return; }
            machine.Bus.Mouse.Move(Math.Clamp(right, -4, 4), Math.Clamp(down, -4, 4));
            machine.Run(MacintoshMachine.ClocksPerSecond / 30);
        }

        Assert.Fail("The pointer didn't get there.");
    }
}
