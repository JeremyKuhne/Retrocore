// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  A 1541 on the 128's serial bus (<see cref="C128Machine.AddDisk"/>), which each mode's kernal drives as a slow
///  serial drive, as the 64's does (the guide's chapter 16).
/// </summary>
/// <remarks>
///  <para>
///   The drive's ROMs are MAME's <c>c1541</c> set or the SDK's build (<see cref="C64DiskTests.DriveRoms"/>). The C64
///   mode test runs on the 64's ROMs, the dumps or the SDK's build; the C128 mode one needs the 128's dumps.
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
        FormatSaveAndLoad(machine, drive);
    }

    /// <summary>
    ///  In C128 mode the 128's kernal, finding no fast serial drive, does the same over the slow serial bus.
    /// </summary>
    [TestMethod]
    public void C128ModeFormatsSavesAndLoads()
    {
        C128Machine machine = C128MachineTests.Machine();
        Cbm1541 drive = machine.AddDisk(C64DiskTests.DriveRoms());
        // BASIC's start-up calls PHOENIX, which looks for an auto-boot disk in drive 8 (the guide's chapter 13, PHOENIX
        // and BOOT CALL); the empty drive answers, and BASIC goes on.
        C128TapeTests.WaitForReady(machine);
        FormatSaveAndLoad(machine, drive);
    }

    /// <summary>
    ///  A drive taken off the bus no longer answers, and its number is free again.
    /// </summary>
    [TestMethod]
    public void ADriveComesOffTheBus()
    {
        C128Machine machine = new(C128MachineTests.SixtyFourRoms());
        machine.AddDisk(C64DiskTests.DriveRoms());
        Assert.ThrowsExactly<ArgumentException>(() => machine.AddDisk(C64DiskTests.DriveRoms()));
        Assert.IsTrue(machine.RemoveDisk(8));
        Assert.AreEqual(0, machine.Disks.Count);
        Assert.IsFalse(machine.RemoveDisk(8));
        machine.AddDisk(C64DiskTests.DriveRoms());
        Assert.AreEqual(1, machine.Disks.Count);
    }

    private static void FormatSaveAndLoad(C128Machine machine, Cbm1541 drive)
    {
        CommodoreDisk disk = CommodoreDisk.Blank();
        drive.Drive.Insert(disk, "blank", "G64", changed: true);
        StringAssert.Contains(Command(machine, "N0:RETROCORE,RC"), "RESULT 0 OK");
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

    // Sends a DOS command on channel 15 from a program that clears the screen and prints the drive's answer.
    private static string Command(C128Machine machine, string command)
    {
        string open = "OPEN15,8,15,\"" + command + "\"";
        C128TapeTests.Type(machine, "NEW\r5 PRINTCHR$(147)\r");
        C128TapeTests.Type(machine, "10 " + open + ":INPUT#15,A,B$:PRINT\"RESULT\";A;B$:CLOSE15\r");
        C128TapeTests.Type(machine, "RUN\r");
        C128TapeTests.WaitForReady(machine);
        return C128TapeTests.Screen(machine);
    }
}
