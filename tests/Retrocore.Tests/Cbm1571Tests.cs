// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Tests;

/// <summary>
///  The 1571 (<see cref="Cbm1571"/>) on the 128's serial bus, in its 1541 mode (phase D3a).
/// </summary>
/// <remarks>
///  <para>
///   The drive's ROM is MAME's <c>c1571</c> set, from the <c>c1571</c> folder beside the 128's under
///   <c>RETROCORE_C128_ROMS</c>; without it the tests are inconclusive.
///  </para>
/// </remarks>
[TestClass]
public class Cbm1571Tests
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
        C128DiskTests.FormatSaveAndLoad(machine, drive);
        Assert.IsFalse(drive.FastMode);
    }

    /// <summary>
    ///  In C128 mode the 128's kernal, finding no fast serial reply while the fast bus is unwired, does the same over
    ///  the slow serial bus. The drive stays in the 1541 mode for now: <em>1571 Internals</em> (5.2.5) has the 128
    ///  send <c>U0&gt;M1</c> at reset, which the kernal here does not reach for a drive that never answered its fast
    ///  byte (inferred), so D3b, which wires the fast bus, changes this.
    /// </summary>
    [TestMethod]
    public void C128ModeFormatsSavesAndLoads()
    {
        C128Machine machine = C128MachineTests.Machine();
        Cbm1571 drive = machine.AddDisk(Roms());
        C128TapeTests.WaitForReady(machine);
        C128DiskTests.FormatSaveAndLoad(machine, drive);
        Assert.IsFalse(drive.FastMode);
    }

    // Reads the error channel without a command: the drive's last message.
    private static string Answer(C128Machine machine)
    {
        C128TapeTests.Type(machine, "NEW\r5 PRINTCHR$(147)\r");
        C128TapeTests.Type(machine, "10 OPEN15,8,15:INPUT#15,A,B$:PRINT\"RESULT\";A;B$:CLOSE15\r");
        C128TapeTests.Type(machine, "RUN\r");
        C128TapeTests.WaitForReady(machine);
        return C128TapeTests.Screen(machine);
    }

    /// <summary>
    ///  Loads the 1571's ROM, 310654-05, or marks the test inconclusive without it.
    /// </summary>
    /// <returns>The ROM.</returns>
    internal static Cbm1571Roms Roms()
    {
        string directory = Path.Join(C128MachineTests.RomRoot, "c1571");
        if (!File.Exists(Path.Join(directory, "310654-05.u2")))
        {
            Assert.Inconclusive("Set RETROCORE_C128_ROMS to a folder with MAME's c1571 set unzipped as c1571.");
        }

        return Cbm1571Roms.LoadFromDirectory(directory);
    }
}
