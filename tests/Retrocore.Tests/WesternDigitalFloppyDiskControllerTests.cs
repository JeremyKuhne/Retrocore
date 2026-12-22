// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  Rotation boundaries of the shared FD1771/WD179x controller, without firmware fixtures.
/// </summary>
[TestClass]
public class WesternDigitalFloppyDiskControllerTests
{
    /// <summary>
    ///  A board that wires only READY and the track 0 line, as the 1050's does: READY is the disk's, whether or not the
    ///  motor runs, and the track 0 bit follows the line, not the head's cylinder.
    /// </summary>
    [TestMethod]
    public void WiredStatusShowsTheDiskAndTheTrackZeroLine()
    {
        WesternDigitalFloppyDiskController controller = new(1_000_000, wd179x: true, sensorsWired: false, statusWired: true);
        controller.Control(0, 0, motor: false, doubleDensity: false);
        controller.Write(0, 0xD0);
        (controller.Peek(0) & 0x84).Should().Be(0x80, "there is no disk, and the line is off");
        controller.TrackZeroLine = true;
        (controller.Peek(0) & 0x84).Should().Be(0x84);
        controller.Insert(0, new FloppyDisk());
        (controller.Peek(0) & 0x84).Should().Be(0x04, "a disk is READY with the motor off");
        controller.TrackZeroLine = false;
        (controller.Peek(0) & 0x84).Should().Be(0);
    }

    /// <summary>
    ///  A master reset sets the sector register to 1 and starts a Restore, which a force interrupt ends.
    /// </summary>
    [TestMethod]
    public void ResetStartsARestore()
    {
        WesternDigitalFloppyDiskController controller = new(1_000_000, wd179x: true, sensorsWired: false, statusWired: true);
        controller.Control(0, 0, motor: false, doubleDensity: false);
        controller.Write(0, 0xD0);
        controller.Write(2, 9);
        controller.Reset();
        controller.Read(2).Should().Be(1);
        (controller.Peek(0) & 1).Should().Be(1, "the Restore is running, with no disk");
        controller.Write(0, 0xD0);
        (controller.Peek(0) & 1).Should().Be(0);
    }

    /// <summary>
    ///  A type I command with the h bit shows the head loaded as it starts, and one without it doesn't.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <param name="loaded">Whether the head loads.</param>
    [TestMethod]
    [DataRow(0x48, true)]
    [DataRow(0x40, false)]
    public void HeadLoadsAsTheCommandStarts(int command, bool loaded)
    {
        WesternDigitalFloppyDiskController controller = new(1_000_000, wd179x: true);
        controller.Insert(0, new FloppyDisk());
        controller.Control(0, 0, motor: true, doubleDensity: false);
        controller.Write(0, (byte)command);
        Tick(controller, 1000);
        (controller.Peek(0) & 0x21).Should().Be(loaded ? 0x21 : 0x01);
    }

    /// <summary>
    ///  Accepted constructor inputs with a zero period still fail only when the motor advances.
    /// </summary>
    /// <param name="clockHertz">The tick rate.</param>
    /// <param name="rpm">The requested speed.</param>
    [TestMethod]
    [DataRow(1, 0)]
    [DataRow(1000, 60_001)]
    public void ZeroRevolutionStillThrowsOnlyWhenTheMotorAdvances(int clockHertz, int rpm)
    {
        WesternDigitalFloppyDiskController controller = new(clockHertz, rotationsPerMinute: rpm);
        controller.Tick();
        controller.Control(0, 0, motor: true, doubleDensity: false);
        Action tick = controller.Tick;
        tick.Should().Throw<DivideByZeroException>();
        tick.Should().Throw<DivideByZeroException>();
        controller.Control(0, 0, motor: false, doubleDensity: false);
        controller.Tick();
    }

    /// <summary>
    ///  A negative requested RPM retains the original signed-divisor modulo rather than an unbounded angle.
    /// </summary>
    [TestMethod]
    public void NegativeRevolutionRetainsModuloIndexBoundaries()
    {
        WesternDigitalFloppyDiskController controller = new(1000, rotationsPerMinute: -300);
        controller.Insert(0, new FloppyDisk());
        controller.Control(0, 0, motor: true, doubleDensity: false);
        for (int cycle = 1; cycle <= 404; cycle++)
        {
            controller.Tick();
            (controller.Peek(0) & 2).Should().Be((cycle % -200) < 4 ? 2 : 0);
        }
    }

    /// <summary>
    ///  The configured revolution wraps on its last cycle, retaining its angle through motor and density changes.
    /// </summary>
    /// <param name="clockHertz">The caller's controller tick rate.</param>
    /// <param name="eightInch">Whether the drive uses the 8-inch default speed.</param>
    /// <param name="rpm">An explicit speed, or the default.</param>
    /// <param name="revolution">The existing, truncated revolution length.</param>
    [TestMethod]
    [DataRow(1_774_080, false, 0, 354_800)]
    [DataRow(2_027_520, false, 0, 405_400)]
    [DataRow(1_789_772, false, 0, 357_800)]
    [DataRow(2_500_000, false, 0, 500_000)]
    [DataRow(4_000_000, true, 0, 666_666)]
    [DataRow(500_000, false, 288, 104_166)]
    [DataRow(500_000, false, 360, 83_333)]
    public void RotationWrapPreservesIndexAcrossMotorAndDensityChanges(int clockHertz, bool eightInch, int rpm, int revolution)
    {
        WesternDigitalFloppyDiskController controller = new(clockHertz, wd179x: true, eightInch, rpm);
        controller.Insert(0, new FloppyDisk());
        controller.Control(0, 0, motor: true, doubleDensity: false);
        int indexWidth = 4 * (clockHertz / 1000);
        for (int turn = 0; turn < 3; turn++)
        {
            (controller.Peek(0) & 2).Should().Be(2);
            Tick(controller, indexWidth - 1);
            (controller.Peek(0) & 2).Should().Be(2);
            controller.Tick();
            (controller.Peek(0) & 2).Should().Be(0);
            Tick(controller, revolution - indexWidth - 1);
            (controller.Peek(0) & 2).Should().Be(0);

            controller.SetDensity((turn & 1) == 0);
            controller.Control(0, 0, motor: false, controller.DoubleDensity);
            Tick(controller, 17);
            controller.Control(0, 0, motor: true, controller.DoubleDensity);
            (controller.Peek(0) & 2).Should().Be(0, "stopping the motor retains the cycle before wrap");
            controller.Tick();
            (controller.Peek(0) & 2).Should().Be(2, "the next motor-on cycle is exactly the next revolution");
        }
    }

    /// <summary>
    ///  Timed motor expiration decrements before rotation, so its final tick does not advance the platter.
    /// </summary>
    [TestMethod]
    public void TimedMotorExpirationRetainsTheCycleBeforeWrap()
    {
        WesternDigitalFloppyDiskController controller = new(1000);
        controller.Insert(0, new FloppyDisk());
        controller.SelectTimed(0, 0, doubleDensity: false);
        Tick(controller, 2999);
        controller.MotorOn.Should().BeTrue();
        (controller.Peek(0) & 2).Should().Be(0);
        controller.Tick();
        controller.MotorOn.Should().BeFalse();
        Tick(controller, 200);
        controller.Control(0, 0, motor: true, doubleDensity: true);
        (controller.Peek(0) & 2).Should().Be(0);
        controller.Tick();
        (controller.Peek(0) & 2).Should().Be(2);
    }

    /// <summary>
    ///  The Atari 810's external index does not replace its 288 rpm angle when an ID field is searched.
    /// </summary>
    [TestMethod]
    public void Atari810ReadAddressFindsTheIdAfterRotationWrap()
    {
        WesternDigitalFloppyDiskController controller = new(
            500_000, rotationsPerMinute: 288, sensorsWired: false, fd1771At1Megahertz: true);

        FloppyDisk disk = new();
        disk.Add(0, 0, new(0, 0, 42, new byte[128], doubleDensity: false));
        controller.Insert(0, disk);
        controller.Control(0, 0, motor: true, doubleDensity: false);
        Tick(controller, 104_165);
        controller.Write(0, 0xC0);
        controller.Tick();
        controller.IndexPulse = true;
        Tick(controller, 2000 + 32 - 1);
        controller.DataRequest.Should().BeFalse();
        controller.Tick();
        controller.DataRequest.Should().BeTrue();
        controller.Read(3).Should().Be(0);
        Tick(controller, 32);
        controller.Read(3).Should().Be(0);
        Tick(controller, 32);
        controller.Read(3).Should().Be(42);
    }

    /// <summary>
    ///  A command that steps out ends with the track register clear once the drive's head is at track 0, wherever a seek
    ///  was to go, as LDOS relies on when it first uses a drive.
    /// </summary>
    /// <param name="cylinder">Where the head is.</param>
    /// <param name="track">The track register.</param>
    /// <param name="command">The command.</param>
    /// <param name="data">Where a seek is to go.</param>
    /// <param name="head">Where the head then is.</param>
    /// <param name="after">The track register then.</param>
    [TestMethod]
    [DataRow(0, 255, 0x18, 20, 0, 0)]
    [DataRow(3, 255, 0x18, 20, 0, 0)]
    [DataRow(3, 20, 0x18, 17, 0, 17)]
    [DataRow(30, 25, 0x18, 20, 25, 20)]
    [DataRow(0, 5, 0x18, 20, 15, 20)]
    [DataRow(0, 5, 0x70, 0, 0, 0)]
    [DataRow(0, 5, 0x60, 0, 0, 0)]
    [DataRow(2, 5, 0x60, 0, 1, 5)]
    [DataRow(1, 5, 0x70, 0, 0, 4)]
    public void SteppingOutEndsAtTrackZero(int cylinder, int track, int command, int data, int head, int after)
    {
        WesternDigitalFloppyDiskController controller = new(1_000_000, wd179x: true);
        controller.Insert(0, new FloppyDisk());
        controller.SelectTimed(0, 0, doubleDensity: true);
        controller.SetCylinder(0, cylinder);
        controller.Write(1, (byte)track);
        controller.Write(3, (byte)data);
        controller.Write(0, (byte)command);
        for (int cycle = 0; cycle < 1_000_000 && controller.IsBusy; cycle++) { controller.Tick(); }
        controller.InterruptRequest.Should().BeTrue();
        controller.Cylinder(0).Should().Be(head);
        controller.Track.Should().Be((byte)after);
    }

    /// <summary>
    ///  With no drive selected nothing says that a head is at track 0, so the track register follows a seek.
    /// </summary>
    [TestMethod]
    public void SteppingOutWithNoDriveKeepsTheTrack()
    {
        WesternDigitalFloppyDiskController controller = new(1_000_000, wd179x: true);
        controller.SelectTimed(-1, 0, doubleDensity: true);
        controller.Write(1, 20);
        controller.Write(3, 17);
        controller.Write(0, 0x18);
        for (int cycle = 0; cycle < 1_000_000 && controller.IsBusy; cycle++) { controller.Tick(); }
        controller.Track.Should().Be(17);
    }

    private static void Tick(WesternDigitalFloppyDiskController controller, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++) { controller.Tick(); }
    }
}
