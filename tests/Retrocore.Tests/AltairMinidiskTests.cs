// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using Retrocore.Media.Altair;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Altair's 88-MDS Minidisk controller and drives: the status, sector position and data ports at the cycles MITS's
///  manual and schematics give, the motor's start and the disable timer, stepping, reading and writing sectors; and MITS's
///  and others' Minidisk software booting through MDBL.
/// </summary>
/// <remarks>
///  <para>
///   The expected text and the digests of the disks afterwards are from the same sessions on SIMH's <c>altairz80</c>
///   (open-simh <c>87eb7d5</c>), as <see cref="AltairDiskSessionTests"/>' are. The disks are in
///   <c>RETROCORE_ALTAIR_DISK</c> or the external test data's <c>altair-disk</c> folder, from deramp.com. The tests that need
///   them are inconclusive without them; the timing tests need nothing.
///  </para>
/// </remarks>
[TestClass]
public sealed class AltairMinidiskTests
{
    private const ushort Status = 0x08;
    private const ushort Control = 0x09;
    private const ushort Sector = 0x09;
    private const ushort Data = 0x0A;

    /// <summary>
    ///  With no drive on, or one with no disk, the status and sector position read $FF. Turning on a drive with a disk
    ///  loads its head, which the status shows settled a second later, and the position shows from the first sector 0
    ///  after that. Turning the drive off disables the controller's interrupts.
    /// </summary>
    [TestMethod]
    public void ADriveTurnedOnIsReadyInASecond()
    {
        AltairMachine machine = Machine();
        machine.Bus.In(Status).Should().Be(0xFF);
        machine.Bus.In(Sector).Should().Be(0xFF);
        machine.Bus.Out(Status, 1);
        machine.Bus.In(Status).Should().Be(0xFF, "an empty drive turns itself off");
        machine.Run(100);
        machine.Bus.Out(Status, 0);
        ulong ready = machine.Processor.CycleCount + AltairMinidiskTiming.MotorCycles;
        machine.Bus.In(Status).Should().Be(0xA5, "NRDA, INTE and head status off; track 0 and move-head on; bits 3 and 4 zero");
        Drive(machine).HeadLoaded.Should().BeTrue();
        RunTo(machine, ready - 1);
        (machine.Bus.In(Status) & 0x04).Should().Be(0x04, "the motor is still starting");
        RunTo(machine, ready);
        (machine.Bus.In(Status) & 0x04).Should().Be(0, "the head has settled");

        ulong index = NextRevolution(ready);
        RunTo(machine, index - 1);
        machine.Bus.In(Sector).Should().Be(0xFF, "sector 0 has not begun since");
        RunTo(machine, index);
        machine.Bus.In(Sector).Should().Be(0xC0, "Sector True is low, in sector 0");
        RunTo(machine, index + AltairMinidiskTiming.SectorTrueCycles);
        machine.Bus.In(Sector).Should().Be(0xC1);
        RunTo(machine, index + (15 * AltairMinidiskTiming.SectorCycles));
        machine.Bus.In(Sector).Should().Be(0xC0 | (15 << 1));
        RunTo(machine, index + AltairMinidiskTiming.RevolutionCycles);
        machine.Bus.In(Sector).Should().Be(0xC0, "16 sectors make a revolution");

        machine.Bus.Out(Control, 0x10);
        machine.Bus.Disk?.InterruptEnabled.Should().BeTrue();
        machine.Bus.Out(Status, 0x80);
        machine.Bus.In(Status).Should().Be(0xFF, "bit 7 turns the drive off");
        machine.Bus.Disk?.InterruptEnabled.Should().BeFalse();
    }

    /// <summary>
    ///  Turning on the drive that is on changes nothing. Turning on another turns the first off, and starts the other's
    ///  motor.
    /// </summary>
    [TestMethod]
    public void AnotherDriveStartsItsOwnMotor()
    {
        AltairMachine machine = Ready();
        Drive(machine, 1).Insert(Disk(), "other.dsk", AltairDiskCodec.Name);
        machine.Bus.Out(Status, 0);
        machine.Bus.In(Sector).Should().NotBe(0xFF, "the drive was on already");
        machine.Bus.Out(Status, 1);
        Drive(machine).HeadLoaded.Should().BeFalse();
        Drive(machine, 1).HeadLoaded.Should().BeTrue();
        ulong ready = machine.Processor.CycleCount + AltairMinidiskTiming.MotorCycles;
        RunTo(machine, ready - 1);
        (machine.Bus.In(Status) & 0x04).Should().Be(0x04);
        RunTo(machine, ready);
        (machine.Bus.In(Status) & 0x04).Should().Be(0);
    }

    /// <summary>
    ///  The drive turns off when 512 sectors, 6.4 seconds, pass without a step or a timer reset. They count only once the
    ///  motor is up to speed.
    /// </summary>
    /// <param name="command">The command given halfway, or 0 for none.</param>
    /// <param name="restarts">Whether it starts the time again.</param>
    [TestMethod]
    [DataRow(0x00, false)]
    [DataRow(0x04, true)]
    [DataRow(0x01, true)]
    [DataRow(0x02, true)]
    [DataRow(0x18, false)]
    public void AnIdleDriveTurnsOff(int command, bool restarts)
    {
        AltairMachine machine = Machine();
        machine.Run(100);
        machine.Bus.Out(Status, 0);
        ulong first = NextSector(machine.Processor.CycleCount + AltairMinidiskTiming.MotorCycles);
        ulong halfway = first + (200 * AltairMinidiskTiming.SectorCycles) + 1_000;
        RunTo(machine, halfway);
        machine.Bus.Out(Control, (byte)command);
        ulong last = (restarts ? NextSector(halfway) : first) + (511 * AltairMinidiskTiming.SectorCycles);
        RunTo(machine, last - 1);
        machine.Bus.In(Status).Should().NotBe(0xFF);
        RunTo(machine, last);
        machine.Bus.In(Status).Should().Be(0xFF);
        machine.Bus.Disk?.Selected.Should().BeNull();
    }

    /// <summary>
    ///  A step holds off head movement, the head status and the sector position for 50 ms, and track 0 follows it after
    ///  its 0.3 ms pulse. The head goes from track 0 to track 34, and may step while the motor starts.
    /// </summary>
    [TestMethod]
    public void SteppingFollowsTheControllersTiming()
    {
        AltairMachine machine = Ready();
        AltairDiskDrive drive = Drive(machine);
        ulong stepped = machine.Processor.CycleCount;
        machine.Bus.Out(Control, 0x01);
        (machine.Bus.In(Status) & 0x46).Should().Be(0x06, "track 0 shows until the pulse ends");
        machine.Bus.In(Sector).Should().Be(0xFF);
        RunTo(machine, stepped + AltairMinidiskTiming.StepPulseCycles);
        (machine.Bus.In(Status) & 0x40).Should().Be(0x40);
        RunTo(machine, stepped + AltairMinidiskTiming.StepCycles - 1);
        (machine.Bus.In(Status) & 0x06).Should().Be(0x06);
        RunTo(machine, stepped + AltairMinidiskTiming.StepCycles);
        (machine.Bus.In(Status) & 0x06).Should().Be(0);
        machine.Bus.In(Sector).Should().NotBe(0xFF, "the index was verified before the step");

        for (int step = 0; step < 40; step++) { machine.Bus.Out(Control, 0x01); }
        drive.Track.Should().Be(34);
        for (int step = 0; step < 40; step++) { machine.Bus.Out(Control, 0x02); }
        drive.Track.Should().Be(0);

        machine.Bus.Out(Status, 0x80);
        machine.Bus.Out(Status, 0);
        (machine.Bus.In(Status) & 0x02).Should().Be(0, "a step may come before the motor is up to speed");
    }

    /// <summary>
    ///  A sector's bytes come 64 µs apart, the first 1.152 ms into the sector, with NRDA until each is read, and zeros
    ///  follow them until the sector ends.
    /// </summary>
    [TestMethod]
    public void ReadingGivesAByteEach64Microseconds()
    {
        AltairMachine machine = Ready();
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = SectorAt(start);
        for (int index = 0; index < AltairDisk.SectorBytes + 2; index++)
        {
            ulong arrives = start + AltairMinidiskTiming.FirstByteCycles + (ulong)(index * AltairMinidiskTiming.ByteCycles);
            RunTo(machine, arrives - 1);
            (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "byte {0} is not in yet", index);
            RunTo(machine, arrives);
            (machine.Bus.In(Status) & 0x80).Should().Be(0);
            machine.Bus.In(Data).Should().Be(index < AltairDisk.SectorBytes ? SectorBytes(0, sector)[index] : (byte)0);
            (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "reading takes the byte");
        }

        AltairMinidiskTiming.FirstByteCycles.Should().Be(2_304, "the manual's 1.152 ms");
    }

    /// <summary>
    ///  A write while the motor starts doesn't make the disk give bytes before it is up to speed.
    /// </summary>
    [TestMethod]
    public void AWriteLeavesTheMotorStarting()
    {
        AltairMachine machine = Machine();
        machine.Bus.Out(Status, 0);
        ulong ready = machine.Processor.CycleCount + AltairMinidiskTiming.MotorCycles;
        machine.Bus.Out(Control, 0x80);
        while (machine.Processor.CycleCount < ready - AltairMinidiskTiming.SectorCycles)
        {
            machine.Run(AltairMinidiskTiming.ByteCycles);
            (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "no byte comes yet");
        }
    }

    /// <summary>
    ///  A write runs to the next sector's start, asking for a byte each 64 µs from its write enable, once the sector's first
    ///  millisecond has passed. The head may not step meanwhile, and may at once after it.
    /// </summary>
    [TestMethod]
    public void WritingTakesAByteEachHandshake()
    {
        AltairMachine machine = Ready();
        AltairDisk disk = Drive(machine).Disk ?? throw new InvalidOperationException("The disk is missing.");
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = SectorAt(start);
        RunTo(machine, start + 40);
        machine.Bus.Out(Control, 0x80);
        byte[] written = new byte[AltairDisk.SectorBytes];
        for (int index = 0; index < written.Length; index++) { written[index] = (byte)(0x80 ^ (index * 3)); }

        // Byte times from an enable 40 cycles in are at 40 and every 128 after: 2,088 is the first past 2,000.
        ulong first = start + 2_088;
        RunTo(machine, first - 1);
        (machine.Bus.In(Status) & 0x03).Should().Be(0x03, "ENWD waits for the write clear time, and no step while writing");
        for (int index = 0; index < written.Length; index++)
        {
            ulong handshake = first + (ulong)(index * AltairMinidiskTiming.ByteCycles);
            RunTo(machine, handshake);
            (machine.Bus.In(Status) & 0x01).Should().Be(0, "ENWD asks for byte {0}", index);
            if (index % 2 == 0) { RunTo(machine, handshake + AltairMinidiskTiming.ByteCycles - 1); }
            machine.Bus.Out(Data, written[index]);
            (machine.Bus.In(Status) & 0x01).Should().Be(0x01, "writing the port clears ENWD");
        }

        ulong end = start + AltairMinidiskTiming.SectorCycles;
        RunTo(machine, end - 1);
        machine.Bus.Disk?.Writing.Should().BeTrue();
        RunTo(machine, end);
        machine.Bus.Disk?.Writing.Should().BeFalse("the next sector's start ends the write");
        (machine.Bus.In(Status) & 0x03).Should().Be(0x01);
        byte[] read = new byte[AltairDisk.SectorBytes];
        disk.ReadSector(0, sector, read);
        read.Should().Equal(written);
        disk.IsDirty.Should().BeTrue();
    }

    /// <summary>
    ///  RESET and CLR leave the drive on. Taking its disk out turns it off.
    /// </summary>
    [TestMethod]
    public void OnlyTheDiskLeavingTurnsTheDriveOff()
    {
        AltairMachine machine = Ready();
        machine.Reset();
        machine.ExternalClear();
        Drive(machine).HeadLoaded.Should().BeTrue();
        Drive(machine).Eject();
        machine.Bus.In(Status).Should().Be(0xFF);
    }

    /// <summary>
    ///  Each controller's drives take only its own disks, and it has only as many drives as it can address.
    /// </summary>
    [TestMethod]
    public void DrivesTakeTheirOwnDisks()
    {
        AltairMachine machine = new(new() { DiskDrives = 4, Minidisk = true });
        Drive(machine).Info.Description.Should().Contain("5.25-inch");
        Action eightInch = () => Drive(machine).Insert(AltairDisk.Blank(), "a.dsk", AltairDiskCodec.Name);
        eightInch.Should().Throw<ArgumentException>().WithMessage("*the 88-MDS and takes Minidisk disks, not 8-inch ones.*");
        AltairMachine other = new(new() { DiskDrives = 4 });
        Action minidisk = () => Drive(other).Insert(AltairDisk.Blank(AltairDiskLayout.Minidisk), "a.dsk", AltairDiskCodec.Name);
        minidisk.Should().Throw<ArgumentException>().WithMessage("*the 88-DCDD and takes 8-inch disks, not Minidisk ones.*");
        Action drives = () => new AltairConfiguration { DiskDrives = 5, Minidisk = true }.Validate();
        drives.Should().Throw<ArgumentException>().WithMessage("The 88-MDS takes 0 to 4 drives.");
    }

    /// <summary>
    ///  Minidisk BASIC, booted from drive 0, formats a blank disk in drive 1, saves a program on it, loads it back and runs
    ///  it, and leaves the disk as SIMH does. Formatting takes nearly four minutes of the machine's time, two revolutions a
    ///  sector, so only one of the two versions does it.
    /// </summary>
    [TestMethod]
    public void BasicFormatsAndSavesAsOnSimh()
    {
        AltairMachine machine = Booted("minidisk-basic-300-5-f.dsk");
        Drive(machine, 1).Insert(AltairDisk.Blank(AltairDiskLayout.Minidisk), "blank.dsk", AltairDiskCodec.Name);
        AltairDiskSessionTests.Enter(machine, "", "O", "1", "1", "0");
        AltairDiskTests.Screen(machine).TrimEnd().Should().Contain("VERSION 300-5-F [21MAY79]").And.EndWith("OK");
        foreach (char key in "DSKINI 1\r") { Type(machine, key); }
        AltairDiskSessionTests.Settle(machine, minutes: 5);
        AltairDiskSessionTests.EndsWith(machine, "DSKINI 1", "OK");
        AltairDiskSessionTests.Enter(machine, "MOUNT 1", "10 FOR I=1 TO 5", "20 PRINT I;I*I", "30 NEXT");
        AltairDiskSessionTests.Enter(machine, "SAVE \"SQUARES\",1", "NEW", "LOAD \"SQUARES\",1", "RUN");
        AltairDiskSessionTests.EndsWith(machine, "RUN", " 1  1", " 2  4", " 3  9", " 4  16", " 5  25", "OK");
        AltairDiskSessionTests.Enter(machine, "FILES 1", "UNLOAD 1");
        AltairDiskSessionTests.EndsWith(machine, "FILES 1", "SQUARES", "OK", "UNLOAD 1", "OK");
        AltairDiskSessionTests.Digest(machine, 1)
            .Should().Be("7874B2695DE0D6C13B3CAE3799D259963173EE744E32FD15E4DB16FB5020ACD6");
    }

    /// <summary>
    ///  The other versions of BASIC and Altair DOS start too.
    /// </summary>
    /// <param name="image">The disk image's file name.</param>
    /// <param name="answers">The answers to its questions, separated by commas.</param>
    /// <param name="end">What it shows then.</param>
    [TestMethod]
    [DataRow("minidisk-basic-300-5-e.dsk", ",O,1,1,0", "VERSION 300-5-E [30NOV78]\nCOPYRIGHT 1978 BY MITS INC.\n\nOK")]
    [DataRow("minidisk-dos-1.01.dsk", ",N,1,2,0", "DOS MONITOR VER 1.01\nCOPYRIGHT 1977 BY MITS INC\n.")]
    public void OtherVersionsStart(string image, string answers, string end)
    {
        AltairMachine machine = Booted(image);
        AltairDiskSessionTests.Enter(machine, answers.Split(','));
        AltairDiskSessionTests.EndsWith(machine, end);
    }

    /// <summary>
    ///  Altair DOS boots from one Minidisk, runs its editor from another put in its place, writes a file and lists it, and
    ///  leaves the disk as SIMH does.
    /// </summary>
    [TestMethod]
    public void AltairDosEditsAFileAsOnSimh()
    {
        AltairMachine machine = Booted("minidisk-dos-1.0.dsk");
        AltairDiskSessionTests.Enter(machine, "", "N", "1", "2", "0");
        AltairDiskSessionTests.EndsWith(machine, "DOS MONITOR VER 1.0", "COPYRIGHT 1977 BY MITS INC", ".");
        Drive(machine).Insert(
            AltairDisk.Load(AltairDiskTests.Fixture("minidisk-dos-programs.dsk")),
            "minidisk-dos-programs.dsk",
            AltairDiskCodec.Name);

        AltairDiskSessionTests.Enter(machine, "MNT 0", "EDIT TEST 0", "THIS IS A TEST", "LINE TWO", "", "P");
        AltairDiskSessionTests.EndsWith(machine, "*P", "", "000100  THIS IS A TEST", "000110  LINE TWO", "*");
        AltairDiskSessionTests.Enter(machine, "E", "DIR 0");
        AltairDiskTests.Screen(machine).Should().Contain("#CNS            &TEST           #RELCNV");
        AltairDiskSessionTests.Enter(machine, "DSM 0");
        AltairDiskSessionTests.Digest(machine, 0).Should().Be("2D7AC120F4019C3B1839159C97CE51B2D7D03AF047C568F0D7049927C435A5B6");
    }

    /// <summary>
    ///  Mike Douglas's CP/M 2.2b for the Minidisk boots, copies a file with PIP and erases another, as on SIMH.
    /// </summary>
    [TestMethod]
    public void CpmCopiesAndErasesAsOnSimh()
    {
        AltairMachine machine = Booted("minidisk-cpm22b-56k.dsk");
        AltairDiskSessionTests.EndsWith(machine, "56K CP/M 2.2b v2.3", "For Altair Mini Disk", "", "A>");
        AltairDiskSessionTests.Enter(machine, "PIP TEST.COM=STAT.COM", "STAT TEST.COM");
        AltairDiskSessionTests.EndsWith(
            machine,
            " Recs  Bytes  Ext Acc",
            "   42     6k    1 R/W A:TEST.COM",
            "Bytes Remaining On A: 0k",
            "",
            "A>");

        AltairDiskSessionTests.Enter(machine, "ERA DUMP.COM", "DIR DUMP.COM");
        AltairDiskSessionTests.EndsWith(machine, "A>DIR DUMP.COM", "No file", "A>");
        AltairDiskSessionTests.Digest(machine, 0).Should().Be("57E8B01A59E43E7D02BF8A799CEB53AF512C9D931D95EBD6534A80E118EDE691");
    }

    /// <summary>
    ///  A launch's first disk chooses the disk controller by its size, and the controller its PROM, unless
    ///  <c>diskController</c> or <c>startProm</c> says. A disk that the controller doesn't take is refused.
    /// </summary>
    /// <param name="options">The launch's options, where MINI is a Minidisk's image and LARGE an 8-inch disk's.</param>
    /// <param name="controller">The controller fitted.</param>
    /// <param name="prom">The PROM at $FF00, where it starts.</param>
    [TestMethod]
    [DataRow("\"disks\": [MINI]", "88-MDS", AltairMemoryArea.Mdbl)]
    [DataRow("\"disks\": [null, MINI]", "88-MDS", AltairMemoryArea.Mdbl)]
    [DataRow("\"disks\": [LARGE]", "88-DCDD", AltairMemoryArea.Dbl)]
    [DataRow("\"diskController\": \"minidisk\"", "88-MDS", AltairMemoryArea.Mdbl)]
    [DataRow("\"diskController\": true", "88-DCDD", AltairMemoryArea.Dbl)]
    [DataRow("\"disks\": [LARGE], \"startProm\": \"dbl33\"", "88-DCDD", AltairMemoryArea.Dbl33)]
    [DataRow("\"disks\": [LARGE], \"proms\": [\"dbl33\"]", "88-DCDD", AltairMemoryArea.Dbl33)]
    public void TheFirstDiskChoosesTheController(string options, string controller, AltairMemoryArea prom)
    {
        using AltairDebugTarget target = Launch(options);
        target.Machine.Bus.Disk?.Name.Should().Be(controller);
        target.Drives.Count.Should().Be(4);
        target.Machine.Bus.Area(0xFF00).Should().Be(prom);
        target.Machine.Bus.Area(0xFE00).Should().Be(AltairMemoryArea.Ram);
        target.ProgramCounter.Should().Be(0xFF00);
        target.Hardware().Single(row => row.Id == "disk").Name.Should().Be(controller);
    }

    /// <summary>
    ///  A launch is refused with a disk for the other controller, disks and no controller, an unknown controller, or two
    ///  PROMs at one address.
    /// </summary>
    /// <param name="options">The launch's options, where MINI is a Minidisk's image and LARGE an 8-inch disk's.</param>
    /// <param name="message">The error.</param>
    [TestMethod]
    [DataRow("\"disks\": [MINI, LARGE]", "*the 88-MDS and takes Minidisk disks, not 8-inch ones.*")]
    [DataRow("\"disks\": [MINI], \"diskController\": true", "*the 88-DCDD and takes 8-inch disks, not Minidisk ones.*")]
    [DataRow("\"disks\": [MINI], \"diskController\": false", "Disks need a disk controller (diskController).")]
    [DataRow("\"diskController\": \"mds\"", "diskController must be true (the 88-DCDD), false, minidisk (the 88-MDS) or northStar.")]
    [DataRow("\"proms\": [\"dbl\", \"mdbl\"]", "DBL and MDBL are both at $FF00, so only one can be fitted.")]
    [DataRow("\"proms\": [\"dbl\", \"mdbl\", \"dbl33\"]", "DBL, MDBL and DBL 3.3 are all at $FF00, so only one can be fitted.")]
    public void OtherLaunchesAreRefused(string options, string message)
    {
        Action launch = () => Launch(options).Dispose();
        launch.Should().Throw<ArgumentException>().WithMessage(message);
    }

    private static AltairDebugTarget Launch(string options)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-minidisk-").FullName;
        try
        {
            string mini = Path.Join(folder, "mini.dsk");
            string large = Path.Join(folder, "large.dsk");
            File.WriteAllBytes(mini, AltairDisk.Blank(AltairDiskLayout.Minidisk).ToImage());
            File.WriteAllBytes(large, AltairDisk.Blank().ToImage());
            options = options.Replace("MINI", JsonSerializer.Serialize(mini)).Replace("LARGE", JsonSerializer.Serialize(large));
            JsonObject launch = JsonNode.Parse($"{{ {options} }}") as JsonObject ?? [];
            launch["roms"] = "sdk";
            return AltairDebugTarget.Launch(launch);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static AltairDiskDrive Drive(AltairMachine machine, int number = 0) =>
        machine.Bus.Disk?.Drives[number] ?? throw new InvalidOperationException("The machine has no drives.");

    // A machine whose 8080 loops in place, with a disk in drive 0 whose sectors each have bytes of their own.
    private static AltairMachine Machine()
    {
        AltairMachine machine = new(new() { DiskDrives = 4, Minidisk = true });
        ushort address = 0;
        foreach (byte value in (byte[])[0xC3, 0x00, 0x00]) { machine.Bus.Write(address++, value); }
        Drive(machine).Insert(Disk(), "test.dsk", AltairDiskCodec.Name);
        return machine;
    }

    // The machine with drive 0 on and its index verified.
    private static AltairMachine Ready()
    {
        AltairMachine machine = Machine();
        machine.Bus.Out(Status, 0);
        RunTo(machine, NextRevolution(machine.Processor.CycleCount + AltairMinidiskTiming.MotorCycles) + 100);
        machine.Bus.In(Sector).Should().Be(0xC1);
        return machine;
    }

    private static void Type(AltairMachine machine, char key)
    {
        machine.Terminal.Type((byte)key);
        machine.Run(AltairTiming.ClockHertz / 20);
    }

    private static AltairDisk Disk()
    {
        AltairDisk disk = AltairDisk.Blank(AltairDiskLayout.Minidisk);
        for (int track = 0; track < disk.Layout.Tracks; track++)
        {
            for (int sector = 0; sector < disk.Layout.SectorsPerTrack; sector++)
            {
                disk.WriteSector(track, sector, SectorBytes(track, sector));
            }
        }

        return disk;
    }

    private static byte[] SectorBytes(int track, int sector) =>
        [(byte)(0x80 | track), .. Enumerable.Range(1, AltairDisk.SectorBytes - 1).Select(index => (byte)((sector * 16) + index))];

    private static ulong NextSector(ulong cycle) =>
        ((cycle / AltairMinidiskTiming.SectorCycles) + 1) * AltairMinidiskTiming.SectorCycles;

    private static ulong NextRevolution(ulong cycle) =>
        ((cycle / AltairMinidiskTiming.RevolutionCycles) + 1) * AltairMinidiskTiming.RevolutionCycles;

    private static int SectorAt(ulong cycle) => (int)(cycle / AltairMinidiskTiming.SectorCycles % 16);

    private static void RunTo(AltairMachine machine, ulong cycle)
    {
        ulong now = machine.Processor.CycleCount;
        if (cycle > now) { machine.Run(cycle - now); }
    }

    // Boots an image in drive 0 through MDBL from the SDK's source, with the terminal on the 88-2SIO.
    private static AltairMachine Booted(string image)
    {
        AltairRoms roms = AltairSdkModules.Build([AltairProm.Mdbl], Path.Join(AppContext.BaseDirectory, "Inputs", "Altair"));
        AltairMachine machine = new(new() { DiskDrives = 4, Minidisk = true, UpperCase = true }, roms);
        Drive(machine).Insert(AltairDisk.Load(AltairDiskTests.Fixture(image)), image, AltairDiskCodec.Name);
        I8080Registers registers = machine.Processor.Registers;
        registers.PC = AltairBus.MdblAddress;
        machine.Processor.Registers = registers;
        machine.Run(8 * AltairTiming.ClockHertz);
        AltairDiskSessionTests.Settle(machine);
        return machine;
    }
}
