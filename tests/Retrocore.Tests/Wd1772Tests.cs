// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The WD1772 as Western Digital's WD1770/1772 data sheet describes it, where it differs from a WD179x: the motors, the
///  status register's bits 7 and 5, the forced interrupt, and the step rates Atari's documents give.
/// </summary>
[TestClass]
public class Wd1772Tests
{
    private const int Millisecond = 1000;
    private const int Revolution = 200 * Millisecond;

    private const byte Busy = 0x01;
    private const byte TrackZero = 0x04;
    private const byte NotFound = 0x10;
    private const byte SpunUp = 0x20;
    private const byte WriteProtected = 0x40;
    private const byte MotorOn = 0x80;

    /// <summary>
    ///  A command that finds the motors stopped starts them and waits six index pulses; bit 5 then shows the spin-up
    ///  done. Ten pulses after the command they stop, and bit 7 with them.
    /// </summary>
    [TestMethod]
    public void SpinUpDoesNotCountTheIndexAlreadyAtTheHead()
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.MotorOn.Should().BeFalse();
        chip.Write(0, 0x00);
        chip.Peek(0).Should().Be(Busy | TrackZero | MotorOn | 0x02, "the index hole is at the head as the disk starts");
        chip.Advance((6 * Revolution) - 1);
        (chip.Peek(0) & (Busy | SpunUp)).Should().Be(Busy);
        chip.InterruptRequest.Should().BeFalse();
        chip.Advance(1);
        (chip.Peek(0) & (Busy | SpunUp)).Should().Be(Busy | SpunUp);
        chip.Advance(Millisecond);
        chip.InterruptRequest.Should().BeTrue();
        chip.Peek(0).Should().Be(TrackZero | SpunUp | MotorOn | 0x02);

        // The next command starts at once.
        chip.Write(0, 0x00);
        chip.InterruptRequest.Should().BeFalse();
        chip.Advance(Millisecond);
        chip.InterruptRequest.Should().BeTrue();

        chip.Advance((10 * Revolution) - (3 * Millisecond));
        chip.MotorOn.Should().BeTrue();
        chip.Advance(2 * Millisecond);
        chip.MotorOn.Should().BeFalse();
        (chip.Read(0) & (MotorOn | SpunUp)).Should().Be(0);
    }

    /// <summary>
    ///  The h bit skips the spin-up sequence, so its bit doesn't show.
    /// </summary>
    [TestMethod]
    public void TheHBitSkipsTheSpinUp()
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.Write(0, 0x08);
        chip.Advance(Millisecond);
        (chip.Peek(0) & (Busy | SpunUp | MotorOn)).Should().Be(MotorOn);
    }

    /// <summary>
    ///  The two low bits of a step command are Atari's rates: 6, 12, 2 and 3 ms.
    /// </summary>
    /// <param name="rate">The bits.</param>
    /// <param name="milliseconds">The time of a step.</param>
    [TestMethod]
    [DataRow(0, 6)]
    [DataRow(1, 12)]
    [DataRow(2, 2)]
    [DataRow(3, 3)]
    public void TheStepRatesAreAtaris(int rate, int milliseconds)
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.Write(3, 10);
        chip.Write(0, (byte)(0x18 | rate));
        chip.Advance((10 * milliseconds * Millisecond) - 100);
        chip.IsBusy.Should().BeTrue();
        chip.Advance(200);
        chip.IsBusy.Should().BeFalse();
        chip.Cylinder(0).Should().Be(10);
        chip.Track.Should().Be(10);
    }

    /// <summary>
    ///  With no disk no index pulse comes, so a command waits, and the motors run on after it; a disk put in lets the
    ///  pulses be counted.
    /// </summary>
    [TestMethod]
    public void TheMotorsWaitForAnIndexPulse()
    {
        WesternDigitalFloppyDiskController chip = Create();
        FloppyDisk? disk = chip.Disk(0);
        chip.Insert(0, disk: null);
        chip.Write(0, 0x00);
        chip.Advance(50 * Revolution);
        chip.IsBusy.Should().BeTrue();
        chip.Write(0, 0xD0);
        chip.IsBusy.Should().BeFalse();
        chip.InterruptRequest.Should().BeFalse();
        chip.Advance(50 * Revolution);
        chip.MotorOn.Should().BeTrue();

        // Four pulses, then none while no drive is selected, then the other six.
        chip.Insert(0, disk);
        chip.Advance((4 * Revolution) - 1);
        chip.SelectDrive(-1, 0);
        chip.Advance(50 * Revolution);
        chip.MotorOn.Should().BeTrue();
        chip.SelectDrive(0, 1);
        chip.Side.Should().Be(1);
        chip.Advance(5 * Revolution);
        chip.MotorOn.Should().BeTrue();
        chip.Advance(2 * Revolution);
        chip.MotorOn.Should().BeFalse();
    }

    /// <summary>
    ///  A Restore with no drive selected gives up after 255 steps, and says so only if the command asks for a verify.
    /// </summary>
    /// <param name="command">The Restore.</param>
    /// <param name="error">The seek error bit after it.</param>
    [TestMethod]
    [DataRow(0x0B, 0)]
    [DataRow(0x0F, NotFound)]
    public void ARestoreWithoutADriveFails(int command, int error)
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.SelectDrive(-1, 0);
        chip.Write(0, (byte)command);
        chip.Advance((255 * 3 * Millisecond) - 100);
        chip.IsBusy.Should().BeTrue();
        chip.Advance(200);
        chip.IsBusy.Should().BeFalse();
        (chip.Peek(0) & (NotFound | TrackZero)).Should().Be(error);
    }

    /// <summary>
    ///  A read finds its sector and hands over its bytes; one that isn't there is not found after five index pulses.
    ///  The status after either has the motors in bit 7.
    /// </summary>
    [TestMethod]
    public void ASectorIsReadOrNotFound()
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.Write(2, 2);
        chip.Write(0, 0x80);
        List<byte> read = [];
        for (int cycle = 0; cycle < 8 * Revolution && chip.IsBusy; cycle++)
        {
            chip.Tick();
            if (chip.DataRequest) { read.Add(chip.Read(3)); }
        }

        read.Should().Equal(Enumerable.Repeat((byte)2, 512));
        chip.Read(0).Should().Be(MotorOn);

        chip.Write(2, 10);
        chip.Write(0, 0x80);
        chip.Advance(4 * Revolution);
        chip.IsBusy.Should().BeTrue();
        chip.Advance(Revolution + Millisecond);
        chip.Read(0).Should().Be(MotorOn | NotFound);
    }

    /// <summary>
    ///  A verify whose track isn't there looks for it for five index pulses.
    /// </summary>
    [TestMethod]
    public void AVerifyLooksForFiveTurns()
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.Write(3, 1);
        chip.Write(0, 0x1E);
        chip.Advance(4 * Revolution);
        chip.IsBusy.Should().BeTrue();
        chip.Advance(Revolution + (40 * Millisecond));
        chip.IsBusy.Should().BeFalse();
        (chip.Read(0) & NotFound).Should().Be(NotFound);

        // A pulse while the head settles doesn't count.
        chip = Create();
        chip.Write(0, 0x08);
        chip.Advance(Revolution - (20 * Millisecond));
        chip.Write(3, 1);
        chip.Write(0, 0x1E);
        chip.Advance(15 * Millisecond);
        chip.Activity(0).Should().Be(DeviceActivity.Seeking);
        chip.Advance((5 * Millisecond) + (5 * Revolution) - Millisecond);
        chip.IsBusy.Should().BeTrue();
        chip.Advance(2 * Millisecond);
        chip.IsBusy.Should().BeFalse();
    }

    /// <summary>
    ///  A write to a protected disk ends once the chip looks at the line, without asking for data.
    /// </summary>
    /// <param name="command">Write sector or write track.</param>
    [TestMethod]
    [DataRow(0xA8)]
    [DataRow(0xF8)]
    public void AProtectedDiskRefusesAWrite(int command)
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.Insert(0, new FloppyDisk { IsWriteProtected = true });
        chip.Write(0, (byte)command);
        chip.IsBusy.Should().BeTrue();
        chip.DataRequest.Should().BeFalse();
        chip.Advance(100);
        chip.IsBusy.Should().BeFalse();
        chip.InterruptRequest.Should().BeTrue();
        chip.Read(0).Should().Be(MotorOn | WriteProtected);
    }

    /// <summary>
    ///  $D8 interrupts and holds INTRQ through status reads, until $D0 lets one clear it; $D4 interrupts at each index
    ///  pulse.
    /// </summary>
    [TestMethod]
    public void AForcedInterruptHoldsUntilD0()
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.Write(0, 0xD8);
        chip.InterruptRequest.Should().BeTrue();
        chip.Read(0);
        chip.InterruptRequest.Should().BeTrue();
        chip.Write(0, 0xD4);
        chip.Read(0);
        chip.InterruptRequest.Should().BeTrue("only $D0 lets it go");
        chip.Write(0, 0xD0);
        chip.InterruptRequest.Should().BeTrue();
        chip.Read(0);
        chip.InterruptRequest.Should().BeFalse();

        chip.Write(0, 0x08);
        chip.Advance(10 * Millisecond);
        chip.InterruptRequest.Should().BeTrue();
        chip.Write(0, 0xD4);
        for (int turn = 0; turn < 3; turn++)
        {
            chip.InterruptRequest.Should().BeFalse();
            chip.Advance(Revolution);
            chip.InterruptRequest.Should().BeTrue();
            chip.Read(0);
        }

        chip.Write(0, 0xD0);
        chip.Advance(2 * Revolution);
        chip.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  Antiques starts each batch of reads with a forced index interrupt, even if the spindle stopped between batches.
    /// </summary>
    [TestMethod]
    public void AntiquesRestartsTheMotorForTheNextIndexInterrupt()
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.Write(0, 0x08);
        chip.Advance(Millisecond);
        chip.Read(0);
        chip.Advance(10 * Revolution);
        chip.MotorOn.Should().BeFalse();

        chip.Write(0, 0xD4);
        chip.MotorOn.Should().BeTrue();
        chip.IsBusy.Should().BeFalse();
        chip.InterruptRequest.Should().BeFalse();
        chip.Advance(Revolution);
        chip.InterruptRequest.Should().BeTrue();
        (chip.Read(0) & SpunUp).Should().Be(0);

        chip.InterruptRequest.Should().BeFalse();
        chip.Advance(Revolution);
        chip.InterruptRequest.Should().BeTrue();
    }

    /// <summary>
    ///  A captured state goes on as the original does, the motors' count with it.
    /// </summary>
    [TestMethod]
    public void ACapturedStateGoesOn()
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.Write(0, 0x00);
        chip.Advance(7 * Revolution);
        WesternDigitalFloppyDiskController copy = Create();
        copy.Insert(0, chip.Disk(0));
        copy.RestoreState(chip.CaptureState());
        for (int step = 0; step < 100; step++)
        {
            copy.Peek(0).Should().Be(chip.Peek(0), $"step {step}");
            chip.Advance(20 * Millisecond);
            copy.Advance(20 * Millisecond);
        }

        copy.MotorOn.Should().BeFalse();
    }

    /// <summary>
    ///  The track and sector registers take a value while a command runs, though the data sheet says not to write them
    ///  then: FTL's <i>Oids</i> depends on it.
    /// </summary>
    [TestMethod]
    public void RegistersLoadWhileACommandRuns()
    {
        WesternDigitalFloppyDiskController chip = Create();
        chip.Write(3, 0);
        chip.Write(0, 0x10);
        chip.IsBusy.Should().BeTrue();
        chip.Write(2, 9);
        chip.Sector.Should().Be(9);
        chip.Write(1, 4);
        chip.Track.Should().Be(4);
    }

    /// <summary>
    ///  A protected disk's random bits differ from one read to the next, and the others don't.
    /// </summary>
    [TestMethod]
    public void RandomBitsDiffer()
    {
        byte[] mask = new byte[512];
        mask.AsSpan(10, 20).Fill(0x0F);
        WesternDigitalFloppyDiskController chip = CreateProtected(
            new FloppySector(0, 0, 1, new byte[512], doubleDensity: true)
            {
                Angle = 0.1,
                RandomBits = mask,
                CrcError = true
            });

        byte[] first = ReadSector(chip, 1, out _);
        byte[] second = ReadSector(chip, 1, out _);
        (chip.Peek(0) & 0x08).Should().Be(0x08, "its CRC is always wrong");
        first.AsSpan(10, 20).SequenceEqual(second.AsSpan(10, 20)).Should().BeFalse();
        first.Concat(second).Should().OnlyContain(value => (value & 0xF0) == 0);
        first[..10].Concat(first[30..]).Concat(second[..10]).Concat(second[30..]).Should().OnlyContain(value => value == 0);
    }

    /// <summary>
    ///  A sector takes as long to read as its image says: a usual one 32 µs a byte, one with a time that, and one with
    ///  a time for each 16 bytes those.
    /// </summary>
    [TestMethod]
    public void SectorsTakeTheirTime()
    {
        ushort[] times = [.. Enumerable.Repeat((ushort)127, 16), .. Enumerable.Repeat((ushort)132, 16)];
        WesternDigitalFloppyDiskController chip = CreateProtected(
            new(0, 0, 1, new byte[512], doubleDensity: true) { Angle = 0.1 },
            new(0, 0, 2, new byte[512], doubleDensity: true) { Angle = 0.3, ReadTime = 17100 },
            new(0, 0, 3, new byte[512], doubleDensity: true) { Angle = 0.5, BlockTimes = times, ReadTime = 100 });

        ReadSector(chip, 1, out int usual);
        ReadSector(chip, 2, out int slow);
        ReadSector(chip, 3, out int varied);

        // From the first byte to the last, 511 bytes.
        usual.Should().BeCloseTo(511 * 32, 64);
        slow.Should().BeCloseTo(17100 * 511 / 512, 64);
        varied.Should().BeCloseTo(((256 * 32) + (16 * 133 * 4)) * 511 / 512, 64);
    }

    /// <summary>
    ///  An ID field with no data gives record not found, as one whose CRC is wrong does, and Read Address finds the
    ///  first.
    /// </summary>
    [TestMethod]
    public void IdFieldsAloneAreNotFound()
    {
        WesternDigitalFloppyDiskController chip = CreateProtected(
            new(0, 0, 1, new byte[512], doubleDensity: true) { Angle = 0.1, HasData = false },
            new(0, 0, 2, new byte[512], doubleDensity: true) { Angle = 0.5, HasData = false, IdCrcError = true });

        foreach (byte sector in (byte[])[1, 2])
        {
            chip.Write(2, sector);
            chip.Write(0, 0x88);
            chip.Advance(8 * Revolution);
            chip.IsBusy.Should().BeFalse();
            (chip.Peek(0) & NotFound).Should().Be(NotFound);
        }

        // The ID field: the track, the side, the sector, the size and two bytes of CRC.
        List<byte> id = [];
        chip.Write(0, 0xC8);
        for (int tick = 0; tick < 2 * Revolution && chip.IsBusy; tick++)
        {
            chip.Tick();
            if ((chip.Peek(0) & 0x02) != 0) { id.Add(chip.Read(3)); }
        }

        id.Take(4).Should().Equal((byte)0, (byte)0, (byte)1, (byte)2);
    }

    /// <summary>
    ///  Read Track gives the track's bytes as its image has them, in one turn whatever their number.
    /// </summary>
    [TestMethod]
    public void ReadTrackGivesTheImage()
    {
        byte[] image = [.. Enumerable.Range(0, 6350).Select(value => (byte)(value * 11))];
        FloppyDisk disk = new();
        disk.Add(0, 0, new(0, 0, 1, new byte[512], doubleDensity: true) { Angle = 0.1 });
        disk.SetTrackImage(0, 0, image);
        WesternDigitalFloppyDiskController chip = Create();
        chip.Insert(0, disk);
        chip.Write(0, 0xE8);
        List<byte> read = [];
        int start = 0;
        int end = 0;
        for (int tick = 0; tick < 3 * Revolution && chip.IsBusy; tick++)
        {
            chip.Tick();
            if ((chip.Peek(0) & 0x02) == 0) { continue; }
            if (read.Count == 0) { start = tick; }
            end = tick;
            read.Add(chip.Read(3));
        }

        read.Should().Equal(image);
        (end - start).Should().BeCloseTo(Revolution, 64);
    }

    /// <summary>
    ///  Advancing in pieces preserves the clocks of register and pin changes, and writes the same disk.
    /// </summary>
    /// <param name="positioned">Whether the image gives the sectors' angles.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void RandomPiecesMatchSingleClocks(bool positioned)
    {
        FloppyDisk firstDisk = NewDisk();
        FloppyDisk secondDisk = NewDisk();
        WesternDigitalFloppyDiskController stepped = NewChip(firstDisk);
        WesternDigitalFloppyDiskController batched = NewChip(secondDisk);
        Random random = new(positioned ? 115 : 1772);
        const int Turn = Revolution / 4;
        int clock = 0;
        int transferred = 0;

        RunCommand(0x80);
        Assert.AreEqual(128, transferred);
        RunCommand(0xA8);
        Assert.AreEqual(128, transferred);
        CollectionAssert.AreEqual(
            firstDisk.Track(0, 0)[0].Data.ToArray(),
            secondDisk.Track(0, 0)[0].Data.ToArray());

        RunCommand(0xE8);
        Assert.IsTrue(transferred > 6000);
        RunCommand(0xF8);
        Assert.IsTrue(transferred > 6000);
        CollectionAssert.AreEqual(
            firstDisk.Track(0, 0).Single().Data.ToArray(),
            secondDisk.Track(0, 0).Single().Data.ToArray());

        Write(3, 3);
        RunCommand(0x1E);
        Assert.AreEqual(3, batched.Cylinder(0));
        Write(3, 0);
        RunCommand(0x1A);

        // Remove the disk during a search, wait without index pulses, then resume on a different disk.
        Write(0, 0x88);
        Run(Turn / 100);
        stepped.Insert(0, disk: null);
        batched.Insert(0, disk: null);
        Run(2 * Turn);
        Assert.IsTrue(batched.IsBusy);
        stepped.Insert(0, NewDisk());
        batched.Insert(0, NewDisk());
        Run(2 * Turn, 0x88);
        Assert.IsFalse(batched.IsBusy);

        // Interrupt a track read, then keep looking for index until D0 cancels it.
        Write(0, 0xE8);
        Run(Turn / 100);
        Assert.IsTrue(batched.IsBusy);
        Write(0, 0xD4);
        Run(3 * Turn);
        Write(0, 0xD0);
        Run(10 * Turn);
        Assert.IsFalse(batched.MotorOn);

        static WesternDigitalFloppyDiskController NewChip(FloppyDisk disk)
        {
            WesternDigitalFloppyDiskController chip = new(250_000, wd1772: true);
            chip.SetDensity(doubleDensity: true);
            chip.Insert(0, disk);
            chip.SelectDrive(0, 0);
            chip.Write(2, 1);
            return chip;
        }

        FloppyDisk NewDisk()
        {
            FloppyDisk disk = new();
            disk.Add(0, 0, new(0, 0, 1, new byte[128], doubleDensity: true) { Angle = positioned ? 0.37 : null });
            return disk;
        }

        void Write(int register, byte value)
        {
            stepped.Write(register, value);
            batched.Write(register, value);
            Assert.AreEqual(Observe(stepped), Observe(batched), $"clock {clock}");
        }

        void RunCommand(byte command)
        {
            transferred = 0;
            Write(0, command);
            Run(9 * Turn, command);
            Assert.IsFalse(batched.IsBusy, $"command {command:X2}");
        }

        void Run(int ticks, byte command = 0)
        {
            while (ticks > 0 && (command == 0 || stepped.IsBusy))
            {
                var before = Observe(stepped);
                int limit = Math.Min(ticks, random.Next(1, Turn / 3));
                int piece = 0;
                do
                {
                    stepped.Tick();
                    piece++;
                }
                while (piece < limit && Observe(stepped) == before);

                if (piece > 1 && Observe(stepped) != before && random.Next(2) == 0)
                {
                    batched.Advance(piece - 1);
                    Assert.AreEqual(before, Observe(batched), $"before clock {clock + piece}");
                    batched.Advance(1);
                }
                else
                {
                    batched.Advance(piece);
                }

                clock += piece;
                ticks -= piece;
                Assert.AreEqual(Observe(stepped), Observe(batched), $"clock {clock}");
                if (stepped.InterruptRequest)
                {
                    Assert.AreEqual(stepped.Read(0), batched.Read(0));
                }

                if (!stepped.DataRequest || command == 0) { continue; }
                if (command == 0xA8 || command == 0xF8)
                {
                    byte value = transferred switch
                    {
                        0 => 0xFE,
                        1 or 2 or 4 => 0,
                        3 => 1,
                        5 => 0xFB,
                        _ => 0x4E
                    };

                    Write(3, command == 0xA8 ? (byte)(transferred ^ 0xAA) : value);
                }
                else
                {
                    Assert.AreEqual(stepped.Read(3), batched.Read(3), $"byte at clock {clock}");
                }

                transferred++;
            }
        }

        static (byte Status, bool Interrupt, bool Request, int Cylinder, bool DiskChanged) Observe(
            WesternDigitalFloppyDiskController chip)
        {
            return (chip.Peek(0), chip.InterruptRequest, chip.DataRequest, chip.Cylinder(0), chip.DiskChanged);
        }
    }

    private static WesternDigitalFloppyDiskController CreateProtected(params FloppySector[] sectors)
    {
        FloppyDisk disk = new();
        foreach (FloppySector sector in sectors) { disk.Add(0, 0, sector); }
        WesternDigitalFloppyDiskController chip = Create();
        chip.Insert(0, disk);
        return chip;
    }

    // Reads a sector, and the microseconds from its first byte to its last.
    private static byte[] ReadSector(WesternDigitalFloppyDiskController chip, byte sector, out int time)
    {
        List<byte> data = [];
        chip.Write(2, sector);
        chip.Write(0, 0x88);
        int start = 0;
        int end = 0;
        for (int tick = 0; tick < 3 * Revolution && chip.IsBusy; tick++)
        {
            chip.Tick();
            if ((chip.Peek(0) & 0x02) == 0) { continue; }
            if (data.Count == 0) { start = tick; }
            end = tick;
            data.Add(chip.Read(3));
        }

        time = end - start;
        data.Count.Should().Be(512);
        return [.. data];
    }

    // Drive 0 selected with a disk whose cylinder 0 has nine sectors, each filled with its number; the other cylinders
    // are blank.
    private static WesternDigitalFloppyDiskController Create()
    {
        FloppyDisk disk = new();
        for (byte sector = 1; sector <= 9; sector++)
        {
            byte[] data = new byte[512];
            Array.Fill(data, sector);
            disk.Add(0, 0, new FloppySector(0, 0, sector, data, doubleDensity: true));
        }

        WesternDigitalFloppyDiskController chip = new(1000 * Millisecond, wd1772: true);
        chip.SetDensity(doubleDensity: true);
        chip.Insert(0, disk);
        chip.SelectDrive(0, 0);
        return chip;
    }
}
