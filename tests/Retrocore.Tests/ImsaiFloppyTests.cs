// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Imsai;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The IMSAI's FIF floppy system with its firmware, against the programming part of its manual (pages 1-43 to 1-58) and
///  the firmware's listing.
/// </summary>
[TestClass]
public class ImsaiFloppyTests
{
    private const byte Success = 0x01;

    // The commands of a command string, in the high 4 bits.
    private const byte ReadRaw = 0x00;
    private const byte Write = 0x10;
    private const byte Read = 0x20;
    private const byte Format = 0x30;
    private const byte Verify = 0x40;
    private const byte Delete = 0x50;
    private const byte OtherTrack = 0x60;

    /// <summary>
    ///  A sector from anywhere on the disk reads into the computer's memory, in either half of it.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <param name="sector">The sector.</param>
    [TestMethod]
    [DataRow(0, 1)]
    [DataRow(1, 26)]
    [DataRow(43, 13)]
    [DataRow(44, 2)]
    [DataRow(76, 26)]
    public void ReadsASector(int track, int sector)
    {
        ImsaiFloppyRig rig = new();
        rig.Insert(ImsaiFloppyRig.NumberedDisk());
        rig.RunSector(Read, (byte)track, (byte)sector).Should().Be(Success);
        rig.Load(ImsaiFloppyRig.Buffer, 128).Should().Equal(ImsaiFloppyRig.NumberedSector(track, sector));
        rig.Floppy.Interface.Drives[0].Track.Should().Be(track);
        rig.Run([Read | 1, 0, 0, 5, 7, 0x00, 0x30]).Should().Be(Success);
        rig.Load(0x3000, 128).Should().Equal(ImsaiFloppyRig.NumberedSector(5, 7));
    }

    /// <summary>
    ///  A written sector is on the disk, reads back, and leaves the others as they were.
    /// </summary>
    [TestMethod]
    public void WritesASector()
    {
        ImsaiFloppyRig rig = new();
        FloppyDisk disk = ImsaiFloppyRig.NumberedDisk();
        rig.Insert(disk);
        byte[] data = [.. Enumerable.Range(0, 128).Select(index => (byte)(index * 151))];
        rig.Store(ImsaiFloppyRig.Buffer, data);
        disk.IsDirty.Should().BeFalse();
        rig.RunSector(Write, 60, 12).Should().Be(Success);
        disk.IsDirty.Should().BeTrue();

        IReadOnlyList<FloppySector> track = disk.Track(60, side: 0);
        track.Should().HaveCount(26);
        foreach (FloppySector sector in track)
        {
            sector.CrcError.Should().BeFalse();
            sector.Data.ToArray().Should().Equal(
                sector.Sector == 12 ? data : ImsaiFloppyRig.NumberedSector(60, sector.Sector));
        }

        rig.Store(ImsaiFloppyRig.Buffer, new byte[128]);
        rig.RunSector(Read, 60, 12).Should().Be(Success);
        rig.Load(ImsaiFloppyRig.Buffer, 128).Should().Equal(data);
    }

    /// <summary>
    ///  VERIFY SECTOR reads a sector's CRC and leaves the buffer alone, and a sector with a bad CRC is an error for it and
    ///  for a read.
    /// </summary>
    [TestMethod]
    public void VerifiesASector()
    {
        ImsaiFloppyRig rig = new();
        FloppyDisk disk = ImsaiFloppyRig.NumberedDisk();
        disk.Write(disk.Track(3, side: 0)[4], new byte[128], dataAddressMark: 0xFB, crcError: true);
        rig.Insert(disk);
        rig.RunSector(Verify, 3, 4).Should().Be(Success);
        rig.RunSector(Verify, 3, 5).Should().Be(0x96);
        rig.RunSector(Read, 3, 5).Should().Be(0x96);
        rig.Load(ImsaiFloppyRig.Buffer, 128).Should().OnlyContain(value => value == 0);
    }

    /// <summary>
    ///  A deleted sector has a deleted mark, and reading it gives its error. Writing it brings it back.
    /// </summary>
    [TestMethod]
    public void DeletesASector()
    {
        ImsaiFloppyRig rig = new();
        FloppyDisk disk = ImsaiFloppyRig.NumberedDisk();
        rig.Insert(disk);
        rig.Run(command: [Delete | 1, 0, 0, 9, 20]).Should().Be(Success);
        disk.Track(9, side: 0)[19].DataAddressMark.Should().Be(0xF8);
        rig.RunSector(Read, 9, 20).Should().Be(0x97);
        rig.RunSector(Read, 9, 19).Should().Be(Success);
        rig.RunSector(Write, 9, 20).Should().Be(Success);
        rig.RunSector(Read, 9, 20).Should().Be(Success);
        disk.Track(9, side: 0)[19].DataAddressMark.Should().Be(0xFB);
    }

    /// <summary>
    ///  FORMAT TRACK writes 26 sectors of zeros, on a track that had them or that had nothing.
    /// </summary>
    /// <param name="blank">Whether the track has nothing.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FormatsATrack(bool blank)
    {
        ImsaiFloppyRig rig = new();
        FloppyDisk disk = ImsaiFloppyRig.NumberedDisk();
        if (blank) { disk.Format(76, side: 0, []); }
        rig.Insert(disk);
        rig.Run([Format | 1, 0, 0, 76]).Should().Be(Success);

        IReadOnlyList<FloppySector> track = disk.Track(76, side: 0);
        track.Select(sector => (int)sector.Sector).Should().Equal(Enumerable.Range(1, 26));
        foreach (FloppySector sector in track)
        {
            sector.Track.Should().Be(76);
            sector.CrcError.Should().BeFalse();
            sector.Data.ToArray().Should().Equal(new byte[128]);
        }

        rig.Store(ImsaiFloppyRig.Buffer, ImsaiFloppyRig.NumberedSector(1, 1));
        rig.RunSector(Write, 76, 26).Should().Be(Success);
        rig.RunSector(Read, 76, 26).Should().Be(Success);
        rig.RunSector(Read, 75, 26).Should().Be(Success, "the next track is as it was");
    }

    /// <summary>
    ///  Commands 7 to 10 give the track number that the ID fields have. Without it, a track with another's number is an
    ///  error.
    /// </summary>
    [TestMethod]
    public void TakesAnotherTrackNumber()
    {
        ImsaiFloppyRig rig = new();
        FloppyDisk disk = ImsaiFloppyRig.NumberedDisk();
        rig.Insert(disk);
        rig.Run([(Format + OtherTrack) | 1, 0, 0, 10, 0, 70]).Should().Be(Success);
        disk.Track(10, side: 0).Should().OnlyContain(sector => sector.Track == 70);

        rig.Store(ImsaiFloppyRig.Buffer, ImsaiFloppyRig.NumberedSector(1, 1));
        rig.Run([(Write + OtherTrack) | 1, 0, 0, 10, 3, 0x00, 0x90, 0, 70]).Should().Be(Success);
        rig.Run([(Read + OtherTrack) | 1, 0, 0, 10, 3, 0x00, 0x30, 0, 70]).Should().Be(Success);
        rig.Load(0x3000, 128).Should().Equal(ImsaiFloppyRig.NumberedSector(1, 1));
        rig.Run([(Verify + OtherTrack) | 1, 0, 0, 10, 3, 0, 70]).Should().Be(Success);
        rig.RunSector(Read, 10, 3).Should().Be(0x92);
    }

    /// <summary>
    ///  READ ALL gives 64 bytes with their clocks from the index on: the gap's zeros, and the index mark, whose clocks
    ///  $D7 are.
    /// </summary>
    [TestMethod]
    public void ReadsATrackRaw()
    {
        ImsaiFloppyRig rig = new();
        rig.Insert(ImsaiFloppyRig.NumberedDisk());
        rig.Run([ReadRaw | 1, 0, 0, 2, 0, 0x00, 0x90]).Should().Be(Success);
        byte[] raw = rig.Load(ImsaiFloppyRig.Buffer, 128);
        raw[0].Should().Be(0xFF, "the clocks come first");
        raw[1].Should().Be(0x00);

        // Nothing has found a mark, so where bytes start is chance, and the pulses are put together again here.
        string clocks = string.Concat(Enumerable.Range(0, 64).Select(index => $"{raw[index * 2]:B8}"));
        string data = string.Concat(Enumerable.Range(0, 64).Select(index => $"{raw[(index * 2) + 1]:B8}"));
        int mark = data.IndexOf($"{0xFC:B8}", StringComparison.Ordinal);
        mark.Should().BeGreaterThan(30 * 8);
        clocks.Substring(mark, 8).Should().Be($"{0xD7:B8}");
    }

    /// <summary>
    ///  A command string that is wrong gets the error the listing counts up to, and doesn't move the head.
    /// </summary>
    /// <param name="command">The string, in hexadecimal.</param>
    /// <param name="status">The error.</param>
    [TestMethod]
    [DataRow("20 00 00 05 01 00 90", 0xC2, DisplayName = "No drive")]
    [DataRow("23 00 00 05 01 00 90", 0xC3, DisplayName = "Two drives")]
    [DataRow("61 00 00 05 01 00 90 00 05", 0xC4, DisplayName = "Command 6")]
    [DataRow("B1 00 00 05 01 00 05", 0xC4, DisplayName = "Command 11, which the manual has")]
    [DataRow("21 00 01 05 01 00 90", 0xC5, DisplayName = "The track's high byte")]
    [DataRow("21 00 00 4D 01 00 90", 0xC5, DisplayName = "Track 77")]
    [DataRow("21 00 00 05 00 00 90", 0xC6, DisplayName = "Sector 0")]
    [DataRow("21 00 00 05 1B 00 90", 0xC6, DisplayName = "Sector 27")]
    [DataRow("81 00 00 05 01 00 90 00 4D", 0xC8, DisplayName = "Track 77 in the ID fields")]
    [DataRow("21 05 00 05 01 00 90", 0xC1, DisplayName = "A status that is not 0")]
    [DataRow("22 00 00 05 01 00 90", 0xA1, DisplayName = "A drive without a disk")]
    public void RejectsABadString(string command, int status)
    {
        ImsaiFloppyRig rig = new();
        rig.Insert(ImsaiFloppyRig.NumberedDisk());
        rig.Run(Convert.FromHexString(command.Replace(" ", "", StringComparison.Ordinal))).Should().Be((byte)status);
        rig.Floppy.Interface.Drives[0].Track.Should().Be(0);
        rig.Floppy.Interface.HeadLoaded.Should().BeFalse();
        rig.Floppy.Interface.RequestsInterrupt.Should().BeTrue("every end of a string asks for it");
        rig.RunSector(Read, 5, 1).Should().Be(Success, "the next string works");
    }

    /// <summary>
    ///  A disk that is protected, or a drive that command 3 protected, can be read but not written, and command 4 lets the
    ///  drive be written again.
    /// </summary>
    [TestMethod]
    public void ProtectsFromWriting()
    {
        ImsaiFloppyRig rig = new();
        FloppyDisk disk = ImsaiFloppyRig.NumberedDisk();
        disk.IsWriteProtected = true;
        rig.Insert(disk);
        rig.RunSector(Write, 5, 1).Should().Be(0xA2);
        rig.RunSector(Read, 5, 1).Should().Be(Success);

        disk.IsWriteProtected = false;
        rig.Send([0x31]);
        rig.RunSector(Write, 5, 1).Should().Be(0xA3);
        rig.Run([Format | 1, 0, 0, 5]).Should().Be(0xA3);
        rig.RunSector(Read, 5, 1).Should().Be(Success);
        disk.IsDirty.Should().BeFalse();
        rig.Send([0x41]);
        rig.RunSector(Write, 5, 1).Should().Be(Success);
    }

    /// <summary>
    ///  A track without the sector is an error once every try has seen the index three times.
    /// </summary>
    [TestMethod]
    public void AMissingSectorIsAnError()
    {
        ImsaiFloppyRig rig = new();
        FloppyDisk disk = ImsaiFloppyRig.NumberedDisk();
        disk.Format(8, side: 0, [.. disk.Track(8, side: 0).Take(25)]);
        rig.Insert(disk);
        ulong start = rig.Machine.Processor.CycleCount;
        rig.RunSector(Read, 8, 26).Should().Be(0x93);
        double seconds = (rig.Machine.Processor.CycleCount - start) / 2e6;
        seconds.Should().BeInRange(22 / 6.0, 34 / 6.0, "11 tries take 2 to 3 of the 6 turns a second each");
        rig.RunSector(Read, 8, 25).Should().Be(Success);
    }

    /// <summary>
    ///  A disk taken out in the middle of a command ends it with an error.
    /// </summary>
    [TestMethod]
    public void AnEmptyDriveEndsACommand()
    {
        ImsaiFloppyRig rig = new();
        rig.Insert(ImsaiFloppyRig.NumberedDisk());
        rig.RunSector(Read, 0, 1).Should().Be(Success);
        rig.Store(ImsaiFloppyRig.String, [Read | 1, 0, 0, 60, 1, 0x00, 0x90]);
        rig.Send([0x02]);
        rig.Machine.Run(100_000);
        rig.Status.Should().Be(0);
        rig.Floppy.Interface.Drives[0].Track.Should().BeInRange(1, 59);
        rig.Floppy.Interface.Drives[0].Eject();
        rig.Machine.Run(100_000);
        rig.Status.Should().Be(0x91);

        rig.Insert(ImsaiFloppyRig.NumberedDisk());
        rig.RunSector(Read, 60, 1).Should().Be(Success, "the drive finds track 0 first");
        rig.Load(ImsaiFloppyRig.Buffer, 128).Should().Equal(ImsaiFloppyRig.NumberedSector(60, 1));
    }

    /// <summary>
    ///  Byte command 1 moves a pointer, and command 2 sends a drive's head back to track 0.
    /// </summary>
    [TestMethod]
    public void ByteCommandsSetPointersAndRestoreDrives()
    {
        ImsaiFloppyRig rig = new();
        rig.Insert(ImsaiFloppyRig.NumberedDisk());
        rig.Insert(ImsaiFloppyRig.NumberedDisk(), drive: 1);
        rig.Store(0xA123, [Read | 2, 0, 0, 30, 4, 0x00, 0x90]);
        rig.Send([0x1F, 0x23, 0xA1, 0x0F]);
        rig.Machine.Run(3_000_000);
        rig.Machine.Bus.Peek(0xA124).Should().Be(Success);
        rig.Load(ImsaiFloppyRig.Buffer, 128).Should().Equal(ImsaiFloppyRig.NumberedSector(30, 4));
        rig.Floppy.Interface.Drives[1].Track.Should().Be(30);

        rig.Send([0x22]);
        rig.Machine.Run(3_000_000);
        rig.Floppy.Interface.Drives[1].Track.Should().Be(0);
    }

    /// <summary>
    ///  A byte sent while the FIF hasn't taken the one before holds the computer's CPU until it has.
    /// </summary>
    [TestMethod]
    public void ACommandHoldsTheComputerUntilTheLastIsTaken()
    {
        ImsaiFloppyRig rig = new();
        rig.Insert(ImsaiFloppyRig.NumberedDisk());
        rig.RunSector(Read, 0, 1).Should().Be(Success);
        rig.Send([0x50, 0x50]).Should().BeLessThan(5_000, "an idle FIF takes a byte on its next look");

        // The FIF takes the pointer's number and reads the sector, a turn or so, before it takes the next byte.
        rig.Store(ImsaiFloppyRig.String, [Read | 1, 0, 0, 0, 1, 0x00, 0x90]);
        rig.Send([0x02, 0x50, 0x50]).Should().BeGreaterThan(50_000);
        rig.Status.Should().Be(Success);
    }

    /// <summary>
    ///  With a disk in drive 0, a reset puts a jump and a loader in the computer's memory. A stopped computer takes at
    ///  most a byte each time the front panel gives it a cycle, and the loader takes 34 presses of EXAMINE. RUN then
    ///  loads track 0, sector 1 and starts it.
    /// </summary>
    [TestMethod]
    public void BootsADisk()
    {
        // MVI A,$A5; STA $4000; HLT.
        ImsaiMachine machine = BootToRun(BootDisk([0x3E, 0xA5, 0x32, 0x00, 0x40, 0x76]), out int presses);
        presses.Should().Be(34);
        machine.Bus.Peek(0).Should().Be(0xC3);
        machine.Bus.Peek(1).Should().Be(0x87);
        machine.FrontPanel.Run();
        machine.Run(2_000_000);
        machine.Bus.Peek(0x4000).Should().Be(0xA5);
    }

    /// <summary>
    ///  One EXAMINE is enough before RUN: the computer loops on the jump to 0 while the FIF writes the loader, and goes
    ///  on to it once the FIF changes the jump.
    /// </summary>
    [TestMethod]
    public void OneExamineAndRunBoot()
    {
        ImsaiMachine machine = Insert(BootDisk([0x3E, 0xA5, 0x32, 0x00, 0x40, 0x76]));
        machine.FrontPanel.Examine();
        machine.Run(20_000);
        machine.FrontPanel.Run();
        machine.Run(2_000_000);
        machine.Bus.Peek(0x4000).Should().Be(0xA5);
    }

    /// <summary>
    ///  A boot sector that can't be read shows its error in the PROGRAMMED OUTPUT lights, a light for each 0 bit.
    /// </summary>
    [TestMethod]
    public void ABadBootSectorShowsItsError()
    {
        FloppyDisk disk = ImsaiFloppyRig.NumberedDisk();
        disk.Write(disk.Track(0, side: 0)[0], new byte[128], dataAddressMark: 0xFB, crcError: true);
        ImsaiMachine machine = BootToRun(disk);
        machine.FrontPanel.Run();
        machine.Run(12_000_000);
        machine.Bus.ProgrammedOutput.Should().Be(0x96 ^ 0xFF);
    }

    /// <summary>
    ///  Puts a disk in drive 0 of a stopped machine, resets it and presses EXAMINE until the FIF's loader is in.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="printer">Whether it has the LIF.</param>
    /// <returns>The machine, for RUN to boot.</returns>
    internal static ImsaiMachine BootToRun(FloppyDisk disk, bool printer = false) => BootToRun(disk, out _, printer);

    private static FloppyDisk BootDisk(byte[] sector)
    {
        FloppyDisk disk = ImsaiFloppyRig.NumberedDisk();
        disk.Write(disk.Track(0, side: 0)[0], [.. sector, .. new byte[128 - sector.Length]], dataAddressMark: 0xFB);
        return disk;
    }

    // A machine just reset, with the disk in drive 0, once the FIF waits to write its first byte.
    private static ImsaiMachine Insert(FloppyDisk disk, bool printer = false)
    {
        ImsaiMachine machine = new(
            new ImsaiConfiguration
            {
                FloppyFirmware = ImsaiFloppyRig.Firmware,
                LinePrinter = printer,

                // CP/M 1.3 takes its IOBYTE from the switches at a cold start: this chooses the printer for LST:.
                Switches = (ushort)(printer ? 0x8000 : 0)
            });

        ImsaiFloppyController floppy = machine.Bus.Floppy ?? throw new InvalidOperationException("The machine has no FIF.");
        floppy.Interface.Drives[0].Insert(disk, "test", "3740");
        machine.Reset();
        machine.Run(200_000);
        return machine;
    }

    private static ImsaiMachine BootToRun(FloppyDisk disk, out int presses, bool printer = false)
    {
        ImsaiMachine machine = Insert(disk, printer);
        for (presses = 0; presses < 40 && machine.Bus.Peek(1) != 0x87; presses++)
        {
            machine.FrontPanel.Examine();
            machine.Run(20_000);
        }

        return machine;
    }
}
