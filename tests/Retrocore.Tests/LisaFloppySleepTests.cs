// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Lisa;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa's floppy disk controller asleep in its program's waiting loop, beside one that runs every cycle.
/// </summary>
[TestClass]
public class LisaFloppySleepTests
{
    // The clocks until the program takes commands: about 2.6 seconds.
    private const int Ready = 15_000_000;

    /// <summary>
    ///  Both have the same registers, RAM and latches in the same cycle, whenever they are looked at, given a command or
    ///  a disk.
    /// </summary>
    /// <param name="chip">The controller's ROM.</param>
    [TestMethod]
    [DataRow(LisaRoms.FloppyRom)]
    [DataRow(LisaRoms.SunFloppyRom)]
    public void SleepingIsNotSeen(string chip)
    {
        Random random = new(6504);
        LisaBus sleeping = Create(chip);
        LisaBus awake = Create(chip);
        awake.Floppy.IdleSleepEnabled = false;
        DiskCopyImage[] disks = [CreateDisk(), CreateDisk()];
        LisaSonyDrive[] drives = [sleeping.Floppy.Drive, awake.Floppy.Drive];
        ulong clock = 0;
        int asleep = 0;
        int steps = 0;
        Run(Ready, step: 400);
        for (int look = 0; look < 1500; look++)
        {
            if (look % 100 == 0) { Run(random.Next(2_000_000), step: 400); }
            Run(random.Next(20_000), step: 40);
            Same();
            switch (look % 25)
            {
                case 3: Command(0x86, 0x80); break;
                case 7: Command(0x81, 0x00, 0x80, 0x00, (byte)random.Next(12), (byte)random.Next(80), 0x00, 0xFF); break;
                case 9:
                    if (look % 3 != 0) { break; }
                    bool eject = random.Next(2) == 0;
                    foreach ((LisaSonyDrive drive, DiskCopyImage disk) in drives.Zip(disks))
                    {
                        // The drive, as a host keeps it, without a look at the controller.
                        if (eject) { drive.Eject(); }
                        else { drive.Insert(disk); }
                    }

                    break;
                case 11: Write(random.Next(0x10, 0x100), (byte)random.Next(256)); break;
                case 17:
                    if (look % 11 != 0) { break; }
                    sleeping.Floppy.Reset();
                    awake.Floppy.Reset();
                    Run(Ready, step: 400);
                    break;
            }
        }

        asleep.Should().BeGreaterThan(steps / 10);

        void Run(int clocks, int step)
        {
            ulong end = clock + (ulong)clocks;
            while (clock < end)
            {
                clock += (ulong)random.Next(4, step);
                sleeping.RunTo(clock);
                awake.RunTo(clock);
                steps++;
                if (sleeping.IsFloppyAsleep) { asleep++; }
            }
        }

        void Command(params ReadOnlySpan<byte> bytes)
        {
            for (int index = bytes.Length - 1; index >= 0; index--) { Write(index, bytes[index]); }
        }

        void Write(int index, byte value) => sleeping.Floppy.TryWrite(index, value)
            .Should()
            .Be(awake.Floppy.TryWrite(index, value));

        void Same()
        {
            LisaFloppyController one = sleeping.Floppy;
            LisaFloppyController other = awake.Floppy;
            Assert.AreEqual(other.Cycles, one.Cycles);
            Assert.AreEqual(other.NextCycleClock, one.NextCycleClock);
            Assert.AreEqual(other.Processor.Registers, one.Processor.Registers);
            Assert.AreEqual(other.Processor.LastCycle, one.Processor.LastCycle);
            Assert.AreEqual(other.Latches, one.Latches);
            Assert.AreEqual(other.State, one.State);
            Assert.AreEqual(other.DataLatch, one.DataLatch);
            Assert.AreEqual(other.Drive.Track, one.Drive.Track);
            Assert.AreEqual(other.Drive.BitPosition, one.Drive.BitPosition);
            Assert.IsTrue(one.Ram.SequenceEqual(other.Ram));
        }
    }

    /// <summary>
    ///  A disk put in while the motor still turns after a command passes the head at once, though the controller slept.
    /// </summary>
    [TestMethod]
    public void DiskUnderATurningMotorEndsTheSleep()
    {
        string[] positions = [.. new[] { true, false }.Select(Positions)];
        Assert.AreEqual(positions[1], positions[0]);

        static string Positions(bool sleeps)
        {
            LisaBus bus = Create(LisaRoms.FloppyRom);
            LisaSonyDrive drive = bus.Floppy.Drive;
            bus.Floppy.IdleSleepEnabled = sleeps;
            DiskCopyImage disk = CreateDisk();
            drive.Insert(disk);
            ulong clock = Ready;
            bus.RunTo(clock);

            // Interrupts on, and a read of track 0, sector 0.
            Command(0x86, 0x80);
            RunUntil(() => bus.Floppy.TryRead(0, out byte command) && command == 0);
            Command(0x81, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00, 0xFF);
            RunUntil(() => bus.Floppy.InterruptRequest);

            drive.Eject();
            clock += 100_000;
            bus.RunTo(clock);
            drive.IsMotorOn.Should().BeTrue();
            bus.IsFloppyAsleep.Should().Be(sleeps);
            drive.Insert(disk);
            string positions = "";
            for (int look = 0; look < 20; look++)
            {
                // The position is the drive's own, so looking at it doesn't wake the controller.
                clock += 50;
                bus.RunTo(clock);
                positions += $"{drive.BitPosition} ";
            }

            return $"{positions}{bus.Floppy.Processor.Registers} {bus.Floppy.DataLatch}";

            void RunUntil(Func<bool> isDone)
            {
                while (!isDone())
                {
                    clock += 100;
                    bus.RunTo(clock);
                    clock.Should().BeLessThan(5 * Ready);
                }
            }

            void Command(params ReadOnlySpan<byte> bytes)
            {
                for (int index = bytes.Length - 1; index >= 0; index--)
                {
                    bus.Floppy.TryWrite(index, bytes[index]).Should().BeTrue();
                }
            }
        }
    }

    private static DiskCopyImage CreateDisk() =>
        DiskCopyImage.Create("Blank", new byte[409_600], [], formatByte: 2);

    private static LisaBus Create(string chip) => new(
        new byte[LisaBus.BootRomSize],
        LisaVideoProms.Synthetic,
        LisaVideoProms.IdleCop,
        LisaRoms.Chip(chip),
        LisaRoms.Chip(LisaRoms.FloppyStateProm));
}
