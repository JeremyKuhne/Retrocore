// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  A 1541 on the 128's serial bus (<see cref="C128Machine.AddDisk(Cbm1541Roms, int)"/>), which each mode's kernal
///  drives as a slow serial drive, as the 64's does (the guide's chapter 16).
/// </summary>
/// <remarks>
///  <para>
///   The drive's ROMs are MAME's <c>c1541</c> set or the SDK's build (<see cref="C64DiskTests.DriveRoms"/>). The C64
///   mode test runs on the 64's ROMs, the dumps or the SDK's build; the C128 mode one on the 128's, the dumps or the
///   SDK's builds.
///  </para>
/// </remarks>
[TestClass]
public class C128DiskTests
{
    /// <summary>
    ///  In C64 mode the 64's kernal formats a blank disk, saves a program, loads it back and runs it.
    /// </summary>
    [TestMethod]
    public void C64ModeFormatsSavesAndLoads()
    {
        C128Machine machine = new(C128MachineTests.SixtyFourRoms());
        Cbm1541 drive = machine.AddDisk(C64DiskTests.DriveRoms());
        machine.Mmu.WriteIo(5, 0xF7);
        C128TapeTests.WaitForReady(machine);
        FormatSaveAndLoad(machine, drive.Drive);
    }

    /// <summary>
    ///  In C128 mode the 128's kernal, finding no fast serial drive, does the same over the slow serial bus.
    /// </summary>
    [TestMethod]
    public void C128ModeFormatsSavesAndLoads()
    {
        C128Machine machine = C128MachineTests.Machine();
        Cbm1541 drive = machine.AddDisk(C64DiskTests.DriveRoms());
        // BASIC's start-up calls PHOENIX, which looks for an auto-boot disk in device 8 (the guide's chapter 13,
        // PHOENIX and BOOT CALL) before READY.
        C128TapeTests.WaitForReady(machine);
        FormatSaveAndLoad(machine, drive.Drive);
    }

    /// <summary>
    ///  A drive's number is taken while it is on the bus; taken off, it no longer answers (the 64's kernal reports
    ///  <c>DEVICE NOT PRESENT</c>), and its number is free again.
    /// </summary>
    [TestMethod]
    public void ADriveComesOffTheBus()
    {
        C128Machine machine = new(C128MachineTests.SixtyFourRoms());
        machine.AddDisk(C64DiskTests.DriveRoms());
        Assert.ThrowsExactly<ArgumentException>(() => machine.AddDisk(C64DiskTests.DriveRoms()));
        machine.Mmu.WriteIo(5, 0xF7);
        C128TapeTests.WaitForReady(machine);
        Assert.IsTrue(machine.RemoveDisk(8));
        Assert.AreEqual(0, machine.Disks.Count);
        Assert.IsFalse(machine.RemoveDisk(8));
        C128TapeTests.Type(machine, "LOAD\"$\",8\r");
        C128TapeTests.WaitForReady(machine);
        StringAssert.Contains(C128TapeTests.Screen(machine), "DEVICE NOT PRESENT");
        machine.AddDisk(C64DiskTests.DriveRoms());
        Assert.AreEqual(1, machine.Disks.Count);
    }

    /// <summary>
    ///  The reset line resets the drives with the 128: a drive's processor starts again at its reset vector, which it
    ///  reaches after the reset's seven cycles.
    /// </summary>
    [TestMethod]
    public void ResetResetsTheDrives()
    {
        C128Machine machine = new(C128MachineTests.SixtyFourRoms());
        Cbm1541 drive = machine.AddDisk(C64DiskTests.DriveRoms());
        machine.RunUntil(static _ => false, 500_000);
        ushort vector = (ushort)(drive.Bus.Read(0xFFFC) | (drive.Bus.Read(0xFFFD) << 8));
        ushort before = drive.Processor.Registers.ProgramCounter;
        Assert.IsFalse(before >= vector && before <= vector + 4, "The drive has left its reset code.");
        machine.Reset();

        // Twelve of the 128's cycles, 11 or 12 of the drive's: the reset's seven, then an instruction or two.
        machine.RunUntil(static _ => false, 12);
        ushort pc = drive.Processor.Registers.ProgramCounter;
        Assert.IsTrue(pc >= vector && pc <= vector + 4, $"The drive is at 0x{pc:X4}, its vector 0x{vector:X4}.");
    }

    /// <summary>
    ///  Formats a blank disk in the drive, then saves a program, loads it back and runs it.
    /// </summary>
    /// <param name="machine">The machine, at READY.</param>
    /// <param name="drive">Device 8's drive.</param>
    internal static void FormatSaveAndLoad(C128Machine machine, CommodoreFloppyDrive drive)
    {
        CommodoreDisk disk = CommodoreDisk.Blank();
        drive.Insert(disk, "blank", "G64", changed: true);
        StringAssert.Contains(Command(machine, "N0:RETROCORE,RC"), "RESULT 0 OK");
        SaveAndLoad(machine);
    }

    /// <summary>
    ///  Saves a program to the disk in device 8, loads it back and runs it.
    /// </summary>
    /// <param name="machine">The machine, at READY.</param>
    internal static void SaveAndLoad(C128Machine machine)
    {
        C128TapeTests.Type(machine, "NEW\r10 PRINT \"DISK\";6*7\r");
        C128TapeTests.Type(machine, "SAVE\"PROG\",8\r");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Type(machine, "NEW\r");
        C128TapeTests.Type(machine, "LOAD\"PROG\",8\r");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Type(machine, "RUN\r");
        C128TapeTests.WaitForReady(machine);
        StringAssert.Contains(C128TapeTests.Screen(machine), "DISK 42");
    }

    /// <summary>
    ///  Sends a DOS command on channel 15 from a program that clears the screen and prints the drive's answer.
    /// </summary>
    /// <param name="machine">The machine, at READY.</param>
    /// <param name="command">The command.</param>
    /// <returns>The screen, with <c>RESULT</c>, the number and the message.</returns>
    internal static string Command(C128Machine machine, string command)
    {
        string open = "OPEN15,8,15,\"" + command + "\"";
        C128TapeTests.Type(machine, "NEW\r5 PRINTCHR$(147)\r");
        C128TapeTests.Type(machine, "10 " + open + ":INPUT#15,A,B$:PRINT\"RESULT\";A;B$:CLOSE15\r");
        C128TapeTests.Type(machine, "RUN\r");
        C128TapeTests.WaitForReady(machine);
        return C128TapeTests.Screen(machine);
    }
}
