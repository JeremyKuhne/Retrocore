// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The 800K drive against Sony's specification, 699-0452-A (Apple, 1986).
/// </summary>
[TestClass]
public partial class SonyDriveTests
{
    // Ten clocks a microsecond, so that a cell is 20.
    private const int ClocksPerMillisecond = 10_000;
    private const int Cell = 20;
    private const int Inward = 0x0;
    private const int StepDone = 0x1;
    private const int MotorOff = 0x2;
    private const int Switched = 0x3;
    private const int Outward = 0x4;
    private const int StopMotor = 0x6;
    private const int EjectDisk = 0x7;
    private const int NoDisk = 0x8;
    private const int WriteEnabled = 0x9;
    private const int NotTrack0 = 0xA;
    private const int Tachometer = 0xB;
    private const int ClearSwitched = 0xC;
    private const int NotReady = 0xE;
    private const int SuperDrive = 0x5;
    private const int MfmMode = 0xD;
    private const int NotHighDensity = 0xF;
    private const int SetMfm = 0x9;
    private const int SetGcr = 0xD;

    private static SonyDrive Drive() => new(ClockRate.FromHertz(ClocksPerMillisecond * 1000));

    private static Disk35Disk Disk(int blocks = 1600)
    {
        byte[] image = new byte[blocks * 512];
        new Random(1).NextBytes(image);
        return Disk35Disk.Load(image);
    }

    private static bool Sense(SonyDrive drive, int line)
    {
        drive.SetLines(line & 7, select: (line & 8) != 0, enabled: true);
        return drive.Sense;
    }

    private static void Command(SonyDrive drive, int line)
    {
        drive.SetLines(line & 7, select: (line & 8) != 0, enabled: true);
        drive.SetLines((line & 7) | 8, select: (line & 8) != 0, enabled: true);
        drive.SetLines(line & 7, select: (line & 8) != 0, enabled: true);
    }

    private static void Turn(SonyDrive drive, int clocks)
    {
        while (clocks > 0) { clocks -= drive.Read(clocks, out _); }
    }

    // The bits that pass one side's head in a number of cells, each transition in the cell nearest to it.
    private static byte[] Bits(SonyDrive drive, int side, int count)
    {
        drive.SetLines(phases: 4, select: side != 0, enabled: true);
        byte[] bits = new byte[(count + 7) / 8];
        for (int time = 0; time < count * Cell;)
        {
            time += drive.Read((count * Cell) - time, out bool pulse);
            int cell = ((time + (Cell / 2)) / Cell) - 1;
            if (pulse) { bits[cell >> 3] |= (byte)(0x80 >> (cell & 7)); }
        }

        return bits;
    }

    private static void Write(SonyDrive drive, byte[] bits, int count, int cell)
    {
        for (int i = 0; i < count; i++)
        {
            bool flux = (bits[i >> 3] & (0x80 >> (i & 7))) != 0;
            if (i == 0) { drive.Write(cell / 2, flux); }
            else
            {
                // Looking at the blocks in the middle of a cell leaves the write as it was.
                drive.Write(cell - 1, transition: false);
                if (i % 1000 == 0) { drive.Store(); }
                drive.Write(clocks: 1, flux);
            }
        }

        Turn(drive, clocks: 1);
    }

    /// <summary>
    ///  The lines say what is in the drive, and that a disk went in or out until that is cleared.
    /// </summary>
    [TestMethod]
    public void LinesGiveTheDisk()
    {
        SonyDrive drive = Drive();
        Sense(drive, NoDisk).Should().BeTrue();
        Sense(drive, Switched).Should().BeFalse();
        Sense(drive, WriteEnabled).Should().BeFalse("an empty drive's disk is protected");
        Sense(drive, 0x6).Should().BeTrue("the drive has two sides");
        Sense(drive, 0x7).Should().BeFalse("the drive is there");

        Disk35Disk disk = Disk();
        drive.Insert(disk);
        Sense(drive, NoDisk).Should().BeFalse();
        Sense(drive, Switched).Should().BeTrue();
        Sense(drive, WriteEnabled).Should().BeTrue();
        disk.IsWriteProtected = true;
        Sense(drive, WriteEnabled).Should().BeFalse();
        Command(drive, ClearSwitched);
        Sense(drive, Switched).Should().BeFalse();

        Command(drive, EjectDisk);
        Sense(drive, NoDisk).Should().BeTrue();
        Sense(drive, Switched).Should().BeTrue();
        drive.Ejected.Should().BeSameAs(disk);
        Command(drive, EjectDisk);
        drive.Ejected.Should().BeSameAs(disk, "an empty drive ejects nothing");
        drive.SetLines(phases: 0, select: true, enabled: false);
        drive.Sense.Should().BeTrue("the line floats high");

        Action mfm = () => drive.Insert(Disk35Disk.Blank(Disk35Format.Mfm720));
        mfm.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The drive takes a step in 72 microseconds, and is ready 36 ms after it, or 152 where the speed changes; the
    ///  head stops at the first and last tracks.
    /// </summary>
    [TestMethod]
    public void HeadSteps()
    {
        SonyDrive drive = Drive();
        drive.Insert(Disk());
        Turn(drive, 1000 * ClocksPerMillisecond);
        Sense(drive, MotorOff).Should().BeTrue();
        Command(drive, MotorOff);
        Sense(drive, MotorOff).Should().BeFalse();
        Turn(drive, (600 * ClocksPerMillisecond) - 1);
        Sense(drive, NotReady).Should().BeTrue();
        Turn(drive, clocks: 1);
        Sense(drive, NotReady).Should().BeFalse();

        Command(drive, Outward);
        Command(drive, StepDone);
        drive.Track.Should().Be(0);
        Turn(drive, 36 * ClocksPerMillisecond);
        Command(drive, Inward);
        Sense(drive, Inward).Should().BeFalse();
        const int StepTime = 72 * ClocksPerMillisecond / 1000;
        for (int track = 1; track <= 16; track++)
        {
            Command(drive, StepDone);
            drive.Track.Should().Be(track);
            Turn(drive, StepTime - 1);
            Sense(drive, StepDone).Should().BeFalse();
            Turn(drive, clocks: 1);
            Sense(drive, StepDone).Should().BeTrue();
            Turn(drive, ((track == 16 ? 152 : 36) * ClocksPerMillisecond) - StepTime - 1);
            Sense(drive, NotReady).Should().BeTrue();
            Turn(drive, clocks: 1);
            Sense(drive, NotReady).Should().BeFalse();
        }

        Sense(drive, NotTrack0).Should().BeTrue();
        for (int i = 0; i < 100; i++) { Command(drive, StepDone); }
        drive.Track.Should().Be(79);

        drive.SetLines(phases: 0, select: false, enabled: false);
        Sense(drive, MotorOff).Should().BeTrue("disabling the drive stops the motor");
    }

    /// <summary>
    ///  Time passes in a drive that nothing is read from: the disk turns with the motor on, and a step ends while the
    ///  drive is disabled, which stops the motor.
    /// </summary>
    [TestMethod]
    public void TimePassesWithoutReading()
    {
        SonyDrive drive = Drive();
        drive.Insert(Disk());
        Command(drive, MotorOff);
        drive.Wait(600 * ClocksPerMillisecond);
        Sense(drive, NotReady).Should().BeFalse();
        byte[] start = Bits(drive, side: 0, count: 1000);
        const int Revolution = 30_000_000 / 394;
        drive.Wait((Revolution - 2000) * Cell);
        Turn(drive, 1000 * Cell);
        Bits(drive, side: 0, count: 1000).Should().Equal(start);

        Command(drive, StepDone);
        Sense(drive, StepDone).Should().BeFalse();
        drive.SetLines(phases: 0, select: false, enabled: false);
        drive.Wait(ClocksPerMillisecond / 10);
        Sense(drive, StepDone).Should().BeTrue();
        drive.IsMotorOn.Should().BeFalse();
    }

    /// <summary>
    ///  Steps sent while the head moves add 6 ms each, and the drive is ready 30 ms after it reaches the last track.
    /// </summary>
    [TestMethod]
    public void HeadFollowsTheSteps()
    {
        SonyDrive drive = Drive();
        drive.Insert(Disk());
        Command(drive, MotorOff);
        drive.Wait(600 * ClocksPerMillisecond);
        for (int step = 0; step < 10; step++)
        {
            Command(drive, StepDone);
            Sense(drive, StepDone).Should().BeFalse();
            drive.Wait(72 * ClocksPerMillisecond / 1000);
            Sense(drive, StepDone).Should().BeTrue();
        }

        drive.Track.Should().Be(10);
        drive.Wait((90 * ClocksPerMillisecond) - (10 * (72 * ClocksPerMillisecond / 1000)) - 1);
        Sense(drive, NotReady).Should().BeTrue();
        drive.Wait(clocks: 1);
        Sense(drive, NotReady).Should().BeFalse();
    }

    /// <summary>
    ///  A disk turns by itself for 2 seconds as it goes in an enabled drive, and one taken out by hand leaves the motor off.
    /// </summary>
    [TestMethod]
    public void AnInsertedDiskTurnsAndARemovedOneStopsTheMotor()
    {
        SonyDrive drive = Drive();
        drive.SetLines(phases: 0, select: false, enabled: false);
        drive.Insert(Disk());
        Turn(drive, 600 * ClocksPerMillisecond);
        Sense(drive, NotReady).Should().BeTrue("a drive that is not enabled does not turn it");

        drive.Insert(Disk());
        Turn(drive, 600 * ClocksPerMillisecond);
        Sense(drive, MotorOff).Should().BeTrue();
        Sense(drive, NotReady).Should().BeFalse();
        Turn(drive, 1400 * ClocksPerMillisecond);
        Sense(drive, NotReady).Should().BeTrue();

        Command(drive, MotorOff);
        Turn(drive, 600 * ClocksPerMillisecond);
        Sense(drive, NotReady).Should().BeFalse();
        drive.Eject();
        Sense(drive, MotorOff).Should().BeTrue();
        Sense(drive, NotReady).Should().BeTrue();
    }

    /// <summary>
    ///  The tachometer gives 60 pulses a turn at each zone's speed.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <param name="speed">The speed, in revolutions a minute.</param>
    [TestMethod]
    [DataRow(0, 394)]
    [DataRow(31, 429)]
    [DataRow(32, 472)]
    [DataRow(63, 525)]
    [DataRow(79, 590)]
    public void TachometerGivesTheZonesSpeed(int track, int speed)
    {
        SonyDrive drive = Drive();
        drive.Insert(Disk());
        Command(drive, MotorOff);
        for (int i = 0; i < track; i++) { Command(drive, StepDone); }
        bool last = Sense(drive, Tachometer);
        int pulses = 0;
        const int Step = ClocksPerMillisecond / 10;
        for (int time = 0; time < 1000 * ClocksPerMillisecond; time += Step)
        {
            Turn(drive, Step);
            bool now = drive.Sense;
            if (now && !last) { pulses++; }
            last = now;
        }

        pulses.Should().BeInRange(speed - 1, speed + 1);
    }

    /// <summary>
    ///  Each head reads its side's sectors, and only with the data lines set.
    /// </summary>
    [TestMethod]
    public void HeadsReadTheirSides()
    {
        SonyDrive drive = Drive();
        Disk35Disk disk = Disk();
        drive.Insert(disk);
        Command(drive, MotorOff);
        const int Count = 30_000_000 / 394;
        for (int side = 0; side < 2; side++)
        {
            DiskCopyImage read = DiskCopyImage.Create("", new byte[1600 * 512], [], formatByte: 0x22);
            SonyGcrTrack.ReadSectors(Bits(drive, side, Count), Count, read, track: 0, side).Should().Be(12);
            byte[] block = new byte[512];
            for (int sector = 0; sector < 12; sector++)
            {
                disk.ReadBlock((uint)((side * 12) + sector), block);
                read.SectorData(track: 0, side, sector).SequenceEqual(block).Should().BeTrue();
            }
        }

        drive.SetLines(phases: 0, select: false, enabled: true);
        for (int i = 0; i < 1000; i++)
        {
            drive.Read(clocks: 1000, out bool pulse);
            pulse.Should().BeFalse();
        }

        Command(drive, StopMotor);
        Bits(drive, side: 0, count: 1000).Should().AllBeEquivalentTo(expectation: (byte)0);
    }

    /// <summary>
    ///  What is written over a track goes in the disk's blocks, though the controller's cells are shorter than the
    ///  drive's; a protected disk, and the missing side of a 400K one, stay as they were.
    /// </summary>
    [TestMethod]
    public void WritesGoInTheBlocks()
    {
        const int Count = 30_000_000 / 394;
        byte[] data = new byte[1600 * 512];
        new Random(2).NextBytes(data);
        byte[] track = SonyGcrTrack.Build(DiskCopyImage.Create("", data, [], formatByte: 0x22), track: 0, side: 1, Count);

        SonyDrive drive = Drive();
        Disk35Disk disk = Disk();
        byte[] before = disk.ToImage();
        drive.Insert(disk);
        Command(drive, MotorOff);
        drive.SetLines(phases: 4, select: true, enabled: true);
        disk.IsWriteProtected = true;
        Write(drive, track, Count, Cell);
        disk.ToImage().AsSpan().SequenceEqual(before).Should().BeTrue();

        disk.IsWriteProtected = false;
        Write(drive, track, Count, Cell - 1);
        byte[] after = disk.ToImage();
        after.AsSpan(12 * 512, 12 * 512).SequenceEqual(data.AsSpan(12 * 512, 12 * 512)).Should().BeTrue();
        after.AsSpan(0, 12 * 512).SequenceEqual(before.AsSpan(0, 12 * 512)).Should().BeTrue();
        after.AsSpan(24 * 512).SequenceEqual(before.AsSpan(24 * 512)).Should().BeTrue();

        // The disk put in again while it is written keeps the write.
        disk.WriteBlock(12, new byte[512]);
        drive.Insert(disk);
        for (int i = 0; i < Count; i++) { drive.Write(Cell, (track[i >> 3] & (0x80 >> (i & 7))) != 0); }
        drive.Insert(disk);
        DiskCopyImage read = DiskCopyImage.Create("", new byte[1600 * 512], [], formatByte: 0x22);
        SonyGcrTrack.ReadSectors(Bits(drive, side: 1, Count), Count, read, track: 0, side: 1).Should().Be(12);
        read.SectorData(track: 0, side: 1, sector: 0).SequenceEqual(data.AsSpan(12 * 512, 512)).Should().BeTrue();

        Disk35Disk single = Disk(blocks: 800);
        drive.Insert(single);
        Write(drive, track, Count, Cell);
        single.IsDirty.Should().BeFalse();
        Bits(drive, side: 1, count: 1000).Should().AllBeEquivalentTo(expectation: (byte)0);
    }

    /// <summary>
    ///  Only a SuperDrive takes MFM disks and its mode's commands, and says what it is and what its disk is.
    /// </summary>
    [TestMethod]
    public void ASuperDriveSaysWhatItIs()
    {
        Disk35Disk highDensity = Disk35Disk.Blank(Disk35Format.Mfm1440);
        SonyDrive plain = Drive();
        Sense(plain, SuperDrive).Should().BeFalse();
        Command(plain, SetMfm);
        plain.IsMfm.Should().BeFalse();
        Action insert = () => plain.Insert(highDensity);
        insert.Should().Throw<ArgumentException>();

        SonyDrive drive = new(ClockRate.FromHertz(ClocksPerMillisecond * 1000), SonyDriveKind.SuperDrive);
        Sense(drive, SuperDrive).Should().BeTrue();
        Sense(drive, NotHighDensity).Should().BeTrue();
        drive.Insert(highDensity);
        Sense(drive, NotHighDensity).Should().BeFalse();
        Sense(drive, MfmMode).Should().BeFalse();
        Command(drive, SetMfm);
        Sense(drive, MfmMode).Should().BeTrue();
        Command(drive, SetGcr);
        Sense(drive, MfmMode).Should().BeFalse();
        drive.Insert(Disk35Disk.Blank(Disk35Format.Mfm720));
        Sense(drive, NotHighDensity).Should().BeTrue();
    }

    /// <summary>
    ///  In MFM the tachometer's line has one pulse in a revolution: 200 milliseconds of a high-density disk, and 100 of
    ///  another.
    /// </summary>
    /// <param name="format">The kind of disk.</param>
    /// <param name="milliseconds">A revolution.</param>
    [TestMethod]
    [DataRow(Disk35Format.Mfm1440, 200)]
    [DataRow(Disk35Format.Mfm720, 100)]
    public void AnIndexPulseComesOnceARevolution(Disk35Format format, int milliseconds)
    {
        SonyDrive drive = new(ClockRate.FromHertz(ClocksPerMillisecond * 1000), SonyDriveKind.SuperDrive);
        drive.Insert(Disk35Disk.Blank(format));
        Command(drive, SetMfm);
        Command(drive, 0x2);
        List<int> starts = [];
        bool was = Sense(drive, Tachometer);
        for (int time = 0; time < 5 * milliseconds * 10; time++)
        {
            Turn(drive, ClocksPerMillisecond / 10);
            bool now = Sense(drive, Tachometer);
            if (now && !was) { starts.Add(time); }
            was = now;
        }

        starts.Should().HaveCountGreaterThanOrEqualTo(4);
        starts.Zip(starts.Skip(1), (first, second) => second - first).Should().OnlyContain(time => Math.Abs(time - (milliseconds * 10)) <= 1);
    }

    /// <summary>
    ///  A disk of either kind gives transitions in both modes, so a controller that tries the wrong one hears something.
    /// </summary>
    /// <param name="format">The kind of disk.</param>
    /// <param name="isMfm">Whether to read it in MFM mode.</param>
    [TestMethod]
    [DataRow(Disk35Format.Gcr800, true)]
    [DataRow(Disk35Format.Mfm720, false)]
    public void ADiskReadInTheOtherModeStillGivesTransitions(Disk35Format format, bool isMfm)
    {
        SonyDrive drive = new(ClockRate.FromHertz(ClocksPerMillisecond * 1000), SonyDriveKind.SuperDrive);
        drive.Insert(Disk35Disk.Blank(format));
        Command(drive, isMfm ? SetMfm : SetGcr);
        Command(drive, 0x2);
        drive.SetLines(phases: 4, select: false, enabled: true);
        int pulses = 0;
        for (int clocks = 0; clocks < 10 * ClocksPerMillisecond;)
        {
            clocks += drive.Read(ClocksPerMillisecond, out bool pulse);
            if (pulse) { pulses++; }
        }

        pulses.Should().BeGreaterThan(500);
    }
}
