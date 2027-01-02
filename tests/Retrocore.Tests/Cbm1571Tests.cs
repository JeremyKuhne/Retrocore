// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The 1571 (<see cref="Cbm1571"/>) on the 128's serial bus: its 1541 mode and the fast bus with its
///  1571 mode.
/// </summary>
/// <remarks>
///  <para>
///   The drive's ROM is MAME's <c>c1571</c> set, from the <c>c1571</c> folder beside the 128's under
///   <c>RETROCORE_C128_ROMS</c>, or without it the SDK's byte-identical build (<see cref="Roms"/>).
///  </para>
/// </remarks>
[TestClass]
public partial class Cbm1571Tests
{
    /// <summary>
    ///  The map is the gate array's decode (the service manual) with the 32K ROM from <c>$8000</c> (<em>1571
    ///  Internals</em>, 5.2.1): the 2K of RAM again at <c>$0800</c>, the VIAs at <c>$1800</c> and
    ///  <c>$1C00</c> and again with A11 clear, the WD1770's four registers through <c>$2000-$3FFF</c>, the CIA's 16
    ///  through <c>$4000-$7FFF</c>.
    /// </summary>
    [TestMethod]
    public void TheMapIsTheGateArraysDecode()
    {
        Cbm1571Roms roms = Roms();
        Cbm1571 drive = new(roms, new SerialBus());
        Cbm1571Bus bus = drive.Bus;
        bus.Write(0x0123, 0x5A);
        Assert.AreEqual(0x5A, bus.Read(0x0923));
        Assert.AreEqual(roms.Rom[0x0000], bus.Read(0x8000));
        Assert.AreEqual(roms.Rom[0x7FFC], bus.Read(0xFFFC));

        // VIA 1's port A direction register, at $1803, again at $1003; VIA 2's at $1C03 and $1403.
        bus.Write(0x1803, 0x66);
        Assert.AreEqual(0x66, bus.Read(0x1003));
        bus.Write(0x1C03, 0xFF);
        Assert.AreEqual(0xFF, bus.Read(0x1403));
        Assert.AreEqual(0x66, bus.Read(0x1803), "VIA 1 and VIA 2 are apart");

        // The WD1770's track register, at $2001, again at $3FFD; the CIA's timer A latch, low at $4004 and high
        // through $7FF5.
        bus.Write(0x2001, 0x22);
        Assert.AreEqual(0x22, bus.Read(0x3FFD));
        bus.Write(0x4004, 0x34);
        bus.Write(0x7FF5, 0x12);
        Assert.AreEqual(0x1234, drive.Cia.TimerALatch);
    }

    /// <summary>
    ///  After its reset the DOS answers on channel 15 with its version, error 73: <c>CBM DOS V3.0 1571</c> (the
    ///  guide's appendix B), and stays in the 1541 mode.
    /// </summary>
    [TestMethod]
    public void TheDosAnswersWithItsVersion()
    {
        C128Machine machine = new(C128MachineTests.SixtyFourRoms());
        Cbm1571 drive = machine.AddDisk(Roms());
        machine.Mmu.WriteIo(5, 0xF7);
        C128TapeTests.WaitForReady(machine);
        string screen = Answer(machine);
        StringAssert.Contains(screen, "RESULT 73 CBM DOS V3.0 1571");
        Assert.IsFalse(drive.FastMode);
    }

    /// <summary>
    ///  In C64 mode the 64's kernal formats a blank disk, saves a program, loads it back and runs it, the drive in
    ///  its 1541 mode.
    /// </summary>
    [TestMethod]
    public void C64ModeFormatsSavesAndLoads()
    {
        C128Machine machine = new(C128MachineTests.SixtyFourRoms());
        Cbm1571 drive = machine.AddDisk(Roms());
        machine.Mmu.WriteIo(5, 0xF7);
        C128TapeTests.WaitForReady(machine);
        C128DiskTests.FormatSaveAndLoad(machine, drive.Drive);
        Assert.IsFalse(drive.FastMode);
    }

    /// <summary>
    ///  In C128 mode the 128's kernal sends its fast byte, the drive answers on the fast bus and turns to its 1571
    ///  mode, and a program saves, loads and runs on a formatted single-sided image.
    /// </summary>
    [TestMethod]
    public void C128ModeSavesAndLoadsOverTheFastBus()
    {
        C128Machine machine = C128MachineTests.Machine();
        Cbm1571 drive = machine.AddDisk(Roms());
        C128TapeTests.WaitForReady(machine);
        Insert(drive, FormattedD64());
        C128DiskTests.SaveAndLoad(machine);
        Assert.IsTrue(drive.FastMode);
    }

    /// <summary>
    ///  In the 1571 mode the DOS formats both sides of a blank disk: the BAM marks the disk double-sided (byte 3
    ///  <c>$80</c>), counts the second side's free sectors from <c>$DD</c> and keeps its map on track 53 (the 1571
    ///  User's Guide, appendix C), so the disk saves as a D71, which loads and runs in another 128.
    /// </summary>
    [TestMethod]
    public void C128ModeFormatsBothSides()
    {
        C128Machine machine = C128MachineTests.Machine();
        Cbm1571 drive = machine.AddDisk(Roms());
        C128TapeTests.WaitForReady(machine);
        C128DiskTests.FormatSaveAndLoad(machine, drive.Drive);
        Assert.IsTrue(drive.FastMode);

        CommodoreDisk disk = drive.Drive.Disk ?? throw new AssertFailedException("The drive has no disk.");
        EncodedImage d71 = new CommodoreDiskCodec("D71").Encode(disk.Snapshot());
        Assert.IsEmpty(d71.Losses, string.Join("; ", d71.Losses));
        int bam = TrackOffset(18);
        Assert.AreEqual(0x80, d71.Bytes[bam + 3], "The BAM marks the disk double-sided.");
        int bam53 = D64Format.Size + TrackOffset(53 - 35);
        Assert.AreEqual(21, d71.Bytes[bam + 0xDD], "Track 36's free sectors are in the first BAM.");
        Assert.AreEqual(0xFF, d71.Bytes[bam53], "Track 53 sector 0 holds the second side's map, track 36's first.");

        C128Machine other = C128MachineTests.Machine();
        Cbm1571 another = other.AddDisk(Roms());
        C128TapeTests.WaitForReady(other);
        Insert(another, d71.Bytes);
        C128TapeTests.Type(other, "LOAD\"PROG\",8\r");
        C128TapeTests.WaitForReady(other);
        C128TapeTests.Type(other, "RUN\r");
        C128TapeTests.WaitForReady(other);
        StringAssert.Contains(C128TapeTests.Screen(other), "DISK 42");
    }

    /// <summary>
    ///  The 128's kernal loads a 19-block file with the burst command over the fast bus (the guide's chapter 16)
    ///  in under half the 1541's time over the slow bus, the same bytes either way.
    /// </summary>
    [TestMethod]
    public void ABurstLoadIsFasterThanTheSlowBus()
    {
        byte[] image = FormattedD64();
        byte[] data = AddProgram(image, "BIG", 0x3000, blocks: 19);
        ulong fast = Load(machine => machine.AddDisk(Roms()), image, data);
        ulong slow = Load(machine => machine.AddDisk(C64DiskTests.DriveRoms()), image, data);
        Assert.IsLessThan(slow / 2, fast, $"Fast {fast} cycles, slow {slow}.");
    }

    /// <summary>
    ///  The WD1770 reads a Kaypro II disk, ten 512-byte MFM sectors a track numbered 0-9: the USER 0 command that
    ///  reads the next sector header leaves the IBM flag and the job's result in <c>$5E</c> and the ID field from
    ///  <c>$24</c>, and the one that reads a sector into the drive's buffer without sending it leaves its bytes at
    ///  <c>$0300</c> (<em>1571 Internals</em>, 3.1.4), which M-R reads back.
    /// </summary>
    [TestMethod]
    public void ReadsAKayproSector()
    {
        byte[] image = KayproImage();
        (C128Machine machine, _) = WithFloppy(KayproFormat.Read(image));
        string screen = RunBasic(
            machine,
            "10 OPEN15,8,15:PRINT#15,\"U0\"CHR$(4)",
            "20 A=94:GOSUB90:FORA=36TO39:GOSUB90:NEXT:PRINT",
            "30 PRINT#15,\"U0\"CHR$(128)CHR$(3)CHR$(5)",
            "40 FORA=768TO771:GOSUB90:NEXT:PRINT:CLOSE15:END");

        // $5E: $A1, the IBM format ($80) and result 1, OK, with bit 5, which 1571 Internals leaves out; the ID field:
        // track 0, side 0, a sector of 0-9 (whichever passes first), 512 bytes (2).
        StringAssert.Matches(screen, FirstSideHeader());
        int at = ((3 * KayproFormat.SectorsPerTrack) + 5) * KayproFormat.SectorSize;
        StringAssert.Contains(screen, $" {image[at]}  {image[at + 1]}  {image[at + 2]}  {image[at + 3]}");
    }

    /// <summary>
    ///  Bit 4 of a USER 0 command picks the second side, through VIA 1's PA2: a Kaypro 4 disk's, whose sectors there
    ///  are numbered 10-19.
    /// </summary>
    [TestMethod]
    public void ReadsTheSecondSide()
    {
        byte[] image = KayproImage(sides: 2);
        (C128Machine machine, _) = WithFloppy(KayproFormat.Read(image));
        string screen = RunBasic(
            machine,
            "10 OPEN15,8,15:PRINT#15,\"U0\"CHR$(20)",
            "20 FORA=36TO39:GOSUB90:NEXT:PRINT",
            "30 PRINT#15,\"U0\"CHR$(144)CHR$(5)CHR$(13)",
            "40 FORA=768TO771:GOSUB90:NEXT:PRINT:CLOSE15:END");

        // The next ID field on side 2 at track 0: track 0, side 0 (as Kaypro 4 disks have it), a sector of 10-19,
        // 512 bytes.
        StringAssert.Matches(screen, SecondSideHeader());
        int at = ((((5 * 2) + 1) * KayproFormat.SectorsPerTrack) + 3) * KayproFormat.SectorSize;
        StringAssert.Contains(screen, $" {image[at]}  {image[at + 1]}  {image[at + 2]}  {image[at + 3]}");
    }

    /// <summary>
    ///  The WD1770 writes a sector: bytes put in the buffer at <c>$0300</c> with M-W go to the disk with the USER 0
    ///  write command, sent without the computer's bytes (bit 7).
    /// </summary>
    [TestMethod]
    public void WritesAKayproSector()
    {
        byte[] image = KayproImage();
        (C128Machine machine, Cbm1571 drive) = WithFloppy(KayproFormat.Read(image));
        RunBasic(
            machine,
            "10 OPEN15,8,15:PRINT#15,\"U0\"CHR$(4)",
            "20 PRINT#15,\"U0\"CHR$(128)CHR$(7)CHR$(2)",
            "30 PRINT#15,\"M-W\"CHR$(0)CHR$(3)CHR$(3)CHR$(1)CHR$(2)CHR$(3)",
            "40 PRINT#15,\"U0\"CHR$(130)CHR$(7)CHR$(9):CLOSE15:END");

        FloppyDisk disk = drive.Drive.Floppy ?? throw new AssertFailedException("The drive has no MFM disk.");
        byte[] written = KayproFormat.Encode(disk).Bytes;
        int from = ((7 * KayproFormat.SectorsPerTrack) + 2) * KayproFormat.SectorSize;
        int to = ((7 * KayproFormat.SectorsPerTrack) + 9) * KayproFormat.SectorSize;
        byte[] expected = image[from..(from + KayproFormat.SectorSize)];
        expected[0] = 1;
        expected[1] = 2;
        expected[2] = 3;
        CollectionAssert.AreEqual(expected, written[to..(to + KayproFormat.SectorSize)]);
        Assert.IsTrue(disk.IsDirty);
    }

    /// <summary>
    ///  A write to a write-protected MFM disk is refused: the WD1770 shows busy, then write protect, the DOS leaves
    ///  result 8 (the job code of error 26, WRITE PROTECT ON) in <c>$5E</c>, and the disk is unchanged.
    /// </summary>
    [TestMethod]
    public void RefusesToWriteAProtectedDisk()
    {
        byte[] image = KayproImage();
        FloppyDisk disk = KayproFormat.Read(image);
        disk.IsWriteProtected = true;
        (C128Machine machine, _) = WithFloppy(disk);
        string screen = RunBasic(
            machine,
            "10 OPEN15,8,15:PRINT#15,\"U0\"CHR$(4)",
            "20 PRINT#15,\"U0\"CHR$(130)CHR$(7)CHR$(9)",
            "30 A=94:GOSUB90:PRINT:CLOSE15:END");

        // $A8: the IBM format and result 8.
        Assert.AreEqual("168", FirstLine(screen));
        CollectionAssert.AreEqual(image, KayproFormat.Encode(disk).Bytes);
    }

    /// <summary>
    ///  With a GCR disk in, a USER 0 sector read ends rather than leaving the drive waiting on the WD1770, whose
    ///  search the index sensor times out: <c>$5E</c> holds result 1 without the IBM flag, a Commodore disk.
    /// </summary>
    [TestMethod]
    public void AnMfmReadOfAGcrDiskEnds()
    {
        C128Machine machine = C128MachineTests.Machine();
        Cbm1571 drive = machine.AddDisk(Roms());
        C128TapeTests.WaitForReady(machine);
        Insert(drive, FormattedD64());
        string screen = RunBasic(
            machine,
            "10 OPEN15,8,15:PRINT#15,\"U0\"CHR$(128)CHR$(3)CHR$(5)",
            "20 A=94:GOSUB90:PRINT:CLOSE15:END");

        Assert.AreEqual("1", FirstLine(screen));
    }

    /// <summary>
    ///  The USER 0 format command writes IBM System 34 tracks through the WD1770 (<em>1571 Internals</em>, 3.1.4 and
    ///  the formatting program of 4.2.3): here three tracks of a blank disk, one side, ten 512-byte sectors from 0,
    ///  filled with <c>$E5</c>.
    /// </summary>
    [TestMethod]
    public void FormatsIbmTracks()
    {
        (C128Machine machine, Cbm1571 drive) = WithFloppy(new FloppyDisk());

        // After "U0" and the command (6: format, one side, side 1), the 4th to 11th characters: 128, IBM format from
        // sector 0; 0, interval 1 (less 1); 2, size code (512 bytes); 2, the last track; 10, the sectors; 0 and 0, the
        // first logical and physical tracks; 229, the fill byte. That is the 4.2.3 program's order and meaning: 3.1.4
        // calls the 8th the largest sector number, but the program sends the count, as does this.
        RunBasic(
            machine,
            "10 B$=\"U0\"+CHR$(6)+CHR$(128)+CHR$(0)+CHR$(2)+CHR$(2)+CHR$(10)+CHR$(0)+CHR$(0)+CHR$(229)",
            "20 OPEN15,8,15,B$:CLOSE15:END");

        FloppyDisk disk = drive.Drive.Floppy ?? throw new AssertFailedException("The drive has no MFM disk.");
        Assert.AreEqual(3, disk.Cylinders);
        for (int track = 0; track < 3; track++)
        {
            IReadOnlyList<FloppySector> sectors = disk.Track(track, side: 0);
            Assert.HasCount(KayproFormat.SectorsPerTrack, sectors, $"Track {track}");
            for (int i = 0; i < sectors.Count; i++)
            {
                FloppySector sector = sectors[i];
                Assert.AreEqual((track, 0, i), ((int)sector.Track, (int)sector.Side, (int)sector.Sector), $"Track {track}");
                Assert.IsTrue(sector.DoubleDensity);
                Assert.AreEqual(KayproFormat.SectorSize, sector.Data.Length);
                Assert.IsTrue(sector.Data.ToArray().All(static b => b == 0xE5), $"Track {track} sector {i}");
            }
        }
    }

    // $5E and the ID field of a Kaypro disk's first side: IBM, OK, track 0, side 0, sectors 0-9, 512 bytes.
    [GeneratedRegex(" 161  0  0  [0-9]  2 ")]
    private static partial Regex FirstSideHeader();

    // The ID field of a Kaypro 4 disk's second side: track 0, side 0, sectors 10-19, 512 bytes.
    [GeneratedRegex(" 0  0  1[0-9]  2 ")]
    private static partial Regex SecondSideHeader();

    // The screen's first line with text, trimmed.
    private static string FirstLine(string screen) =>
        screen.Split('\n').Select(static line => line.Trim()).First(static line => line.Length != 0);

    // A Kaypro II image, or with two sides a Kaypro 4 one, whose bytes follow their sector's place in the image.
    private static byte[] KayproImage(int sides = 1)
    {
        byte[] image = new byte[sides * KayproFormat.SingleSidedLength];
        for (int i = 0; i < image.Length; i++) { image[i] = (byte)((i / KayproFormat.SectorSize) + (i % 7)); }
        return image;
    }

    // A 128 at READY with a 1571 in its 1571 mode holding an MFM disk.
    private static (C128Machine Machine, Cbm1571 Drive) WithFloppy(FloppyDisk disk)
    {
        C128Machine machine = C128MachineTests.Machine();
        Cbm1571 drive = machine.AddDisk(Roms());
        C128TapeTests.WaitForReady(machine);
        drive.Drive.Insert(disk, "disk", "IMD");
        return (machine, drive);
    }

    // Runs a BASIC program, given its lines, after a line that clears the screen and with a subroutine at 90 that
    // prints the byte at drive address A, and returns the screen.
    private static string RunBasic(C128Machine machine, params string[] lines)
    {
        C128TapeTests.Type(machine, "NEW\r5 PRINTCHR$(147)\r");
        foreach (string line in lines) { C128TapeTests.Type(machine, line + "\r"); }
        C128TapeTests.Type(
            machine,
            "90 PRINT#15,\"M-R\"CHR$(AAND255)CHR$(A/256)CHR$(1):GET#15,A$:PRINTASC(A$+CHR$(0));:RETURN\r");

        C128TapeTests.Type(machine, "RUN\r");
        C128TapeTests.WaitForReady(machine);
        return C128TapeTests.Screen(machine);
    }

    // Loads BIG to $3000 in C128 mode from a drive the delegate adds, and returns the 128's cycles from the LOAD to
    // READY.
    private static ulong Load(Func<C128Machine, ISerialDrive> add, byte[] image, byte[] data)
    {
        C128Machine machine = C128MachineTests.Machine();
        ISerialDrive drive = add(machine);
        C128TapeTests.WaitForReady(machine);
        Insert(drive, image);
        ulong before = machine.Cycles;
        C128TapeTests.Type(machine, "LOAD\"BIG\",8,1\r");
        C128TapeTests.WaitForReady(machine);
        ulong cycles = machine.Cycles - before;
        CollectionAssert.AreEqual(data, machine.Bus.Ram.Slice(0x3000, data.Length).ToArray());
        return cycles;
    }

    // Puts a disk image in the drive.
    private static void Insert(ISerialDrive drive, byte[] image)
    {
        (CommodoreDisk disk, CommodoreDiskCodec codec) = CommodoreDiskCodec.Load(image);
        ((CommodoreFloppyDrive)drive.Drive).Insert(disk, "disk", codec.Format, changed: true);
    }

    // Puts a program file on the disk: its blocks on track 19 from sector 0 and its entry first in the directory.
    private static byte[] AddProgram(byte[] image, string name, int address, int blocks)
    {
        byte[] data = new byte[(blocks * 254) - 2];
        for (int index = 0; index < data.Length; index++) { data[index] = (byte)((index * 7) + (index >> 8)); }
        byte[] file = [(byte)address, (byte)(address >> 8), .. data];
        int track19 = TrackOffset(19);
        for (int block = 0; block < blocks; block++)
        {
            int at = track19 + (block * 256);
            bool last = block == blocks - 1;
            image[at] = (byte)(last ? 0 : 19);
            image[at + 1] = (byte)(last ? 255 : block + 1);
            file.AsSpan(block * 254, 254).CopyTo(image.AsSpan(at + 2));
        }

        int bam = TrackOffset(18);
        image[bam + (19 * 4)] = (byte)(19 - blocks);
        int free = ((1 << 19) - 1) & ~((1 << blocks) - 1);
        image[bam + (19 * 4) + 1] = (byte)free;
        image[bam + (19 * 4) + 2] = (byte)(free >> 8);
        image[bam + (19 * 4) + 3] = (byte)(free >> 16);
        int entry = bam + 256 + 2;
        image[entry] = 0x82;
        image[entry + 1] = 19;
        image[entry + 2] = 0;
        image.AsSpan(entry + 3, 16).Fill(0xA0);
        System.Text.Encoding.ASCII.GetBytes(name).CopyTo(image.AsSpan(entry + 3));
        image[entry + 28] = (byte)blocks;
        return data;
    }

    // The offset of a track's first sector in a D64.
    private static int TrackOffset(int track)
    {
        int sectors = 0;
        for (int at = 1; at < track; at++) { sectors += at <= 17 ? 21 : at <= 24 ? 19 : at <= 30 ? 18 : 17; }
        return sectors * 256;
    }

    // A formatted, empty single-sided disk: the BAM at track 18 sector 0 with every sector free but the BAM's and the
    // directory's, and an empty directory at sector 1.
    private static byte[] FormattedD64()
    {
        byte[] image = new byte[174848];
        int bam = TrackOffset(18);
        image[bam] = 18;
        image[bam + 1] = 1;
        image[bam + 2] = (byte)'A';
        for (int track = 1; track <= 35; track++)
        {
            int sectors = track <= 17 ? 21 : track <= 24 ? 19 : track <= 30 ? 18 : 17;
            int bits = (1 << sectors) - 1;
            if (track == 18) { bits &= ~3; }
            int at = bam + (track * 4);
            image[at] = (byte)(track == 18 ? sectors - 2 : sectors);
            image[at + 1] = (byte)bits;
            image[at + 2] = (byte)(bits >> 8);
            image[at + 3] = (byte)(bits >> 16);
        }

        image.AsSpan(bam + 0x90, 27).Fill(0xA0);
        "RETROCORE"u8.CopyTo(image.AsSpan(bam + 0x90));
        "RC"u8.CopyTo(image.AsSpan(bam + 0xA2));
        "2A"u8.CopyTo(image.AsSpan(bam + 0xA5));
        image[bam + 256 + 1] = 0xFF;
        return image;
    }

    /// <summary>
    ///  Reads the error channel without a command, the drive's last message, with a BASIC program.
    /// </summary>
    /// <param name="machine">The machine, at <c>READY.</c>.</param>
    /// <returns>The screen, with the message after <c>RESULT</c>.</returns>
    internal static string Answer(C128Machine machine)
    {
        C128TapeTests.Type(machine, "NEW\r5 PRINTCHR$(147)\r");
        C128TapeTests.Type(machine, "10 OPEN15,8,15:INPUT#15,A,B$:PRINT\"RESULT\";A;B$:CLOSE15\r");
        C128TapeTests.Type(machine, "RUN\r");
        C128TapeTests.WaitForReady(machine);
        return C128TapeTests.Screen(machine);
    }

    /// <summary>
    ///  Loads the 1571's ROM, 310654-05, or without the dump the SDK's byte-identical build of it.
    /// </summary>
    /// <returns>The ROM.</returns>
    internal static Cbm1571Roms Roms()
    {
        string directory = Path.Join(C128MachineTests.RomRoot, "c1571");
        return File.Exists(Path.Join(directory, "310654-05.u2"))
            ? Cbm1571Roms.LoadFromDirectory(directory)
            : s_sdkRoms.Value;
    }

    private static readonly Lazy<Cbm1571Roms> s_sdkRoms = new(static () => C128SdkModules.BuildDriveRoms());
}
