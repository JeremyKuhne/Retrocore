// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The 1581 (<see cref="Cbm1581"/>) on the 64's and the 128's serial bus.
/// </summary>
/// <remarks>
///  <para>
///   The drive's ROM is MAME's <c>c1581</c> chip, from the <c>c1581</c> folder beside the 128's under
///   <c>RETROCORE_C128_ROMS</c>; without it, the SDK's build of the same bytes.
///  </para>
/// </remarks>
[TestClass]
public class Cbm1581Tests
{
    /// <summary>
    ///  The map is the schematic's decode: 8K of RAM, nothing at <c>$2000</c>, the CIA's 16 registers through
    ///  <c>$4000-$5FFF</c>, the WD1772's four through <c>$6000-$7FFF</c> and the ROM from <c>$8000</c>.
    /// </summary>
    [TestMethod]
    public void TheMapIsTheSchematics()
    {
        byte[] rom = new byte[0x8000];
        rom[0] = 0x12;
        rom[0x7FFC] = 0x34;
        Cbm1581 drive = new(new Cbm1581Roms(rom), new SerialBus());
        Cbm1581Bus bus = drive.Bus;
        bus.Write(0x1FFF, 0x5A);
        bus.Read(0x1FFF).Should().Be(0x5A);
        bus.Write(0x3FFF, 0xA5);
        bus.Read(0x3FFF).Should().Be(0x3F);
        bus.Read(0x8000).Should().Be(0x12);
        bus.Read(0xFFFC).Should().Be(0x34);
        bus.Write(0x4004, 0x34);
        bus.Write(0x5FF5, 0x12);
        drive.Cia.TimerALatch.Should().Be(0x1234);
        bus.Write(0x6001, 0x22);
        bus.Read(0x7FFD).Should().Be(0x22);
        bus.Peek(0x7FFD).Should().Be(0x22);
    }

    /// <summary>
    ///  The CIA's pins are the schematic's: the bus's lines inverted, the switches, the write protect, READY and DISK
    ///  CHANGE lines, the side and the motor; the gate pulls DATA while ATN is held and PB4 is high.
    /// </summary>
    [TestMethod]
    public void ThePortsAreTheSchematics()
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        Cbm1581 drive = new(new Cbm1581Roms(new byte[0x8000]), bus, 10);
        Write(1, 0x00);
        Write(3, 0x3A);
        bus.Low.Should().Be(SerialLines.None);
        (Read(0) & 0x18).Should().Be(0x10, "device 10's switches");

        computer.Pull(SerialLines.Atn, low: true);
        (Read(1) & 0x85).Should().Be(0x80, "ATN is held, and the gate waits for ATNA");
        (Read(0x0D) & 0x10).Should().Be(0x10, "ATN's fall reaches FLAG");
        Write(1, 0x10);
        bus.Low.Should().Be(SerialLines.Atn | SerialLines.Data);
        computer.Pull(SerialLines.Atn, low: false);
        bus.Low.Should().Be(SerialLines.None, "the gate lets go with ATN");
        Write(1, 0x0A);
        bus.Low.Should().Be(SerialLines.Clock | SerialLines.Data);
        (Read(1) & 0x05).Should().Be(0x05);
        Write(1, 0x00);

        // An empty drive is neither ready nor unchanged, and its write protect line is not held.
        Write(2, 0x65);
        Write(0, 0x01);
        (drive.Controller.MotorOn, drive.Controller.Side).Should().Be((true, 0));
        (Read(0) & 0x82).Should().Be(0x02);
        (Read(1) & 0x40).Should().Be(0x40);
        FloppyDisk disk = new() { IsWriteProtected = true };
        drive.Drive.Insert(disk, "disk", "DMK");
        Write(0, 0x00);
        drive.Controller.Side.Should().Be(1, "the DOS's side 0 is the head that others call 1");
        (Read(0) & 0x82).Should().Be(0x00, "the disk is ready, and has changed until the head steps");
        (Read(1) & 0x40).Should().Be(0x00);
        Write(0, 0x44);
        drive.Controller.MotorOn.Should().BeFalse();
        drive.ActivityLight.Should().BeTrue();
        (Read(0) & 0x02).Should().Be(0x02);

        // A step in clears the change. The ROM's zeros are BRKs, which leave the chips alone.
        Write(0, 0x00);
        drive.Bus.Write(0x6000, 0x48);
        for (int microsecond = 0; microsecond < 7_000; microsecond++) { drive.StepCycle(); }
        drive.Controller.Cylinder(0).Should().Be(1);
        drive.Drive.Head.Track.Should().Be(2, "the DOS numbers tracks from 1");
        (Read(0) & 0x80).Should().Be(0x80);
        drive.Drive.Eject();
        drive.StepCycle();
        (Read(0) & 0x82).Should().Be(0x02);

        byte Read(int register) => drive.Bus.Read((ushort)(0x4000 + register));
        void Write(int register, byte value) => drive.Bus.Write((ushort)(0x4000 + register), value);
    }

    /// <summary>
    ///  Another disk put in shows its own directory, and a protected one refuses a file with the DOS's error 26.
    /// </summary>
    [TestMethod]
    public void AnotherDiskAndAProtectedOne()
    {
        C64Machine machine = C64MachineTests.Machine();
        Cbm1581 drive = machine.AddDisk(Roms());
        drive.Drive.Insert(Demo(), "1581demo.d81", D81Format.Name);
        C64MachineTests.RunToReady(machine);
        C64DiskTests.Command(machine, "R0:TEST=PARTITION AID").Should().Contain("RESULT 0 OK", State(drive));

        FloppyDisk second = Demo();
        second.IsWriteProtected = true;
        drive.Drive.Eject();
        machine.Run(500_000);
        drive.Drive.Insert(second, "second.d81", D81Format.Name);
        C64MachineTests.Type(machine, "NEW\rLOAD\"$\",8\r");
        C64DiskTests.WaitForReady(machine);
        C64MachineTests.Type(machine, "LIST\r");
        C64DiskTests.WaitForReady(machine);
        C64DiskTests.Screen(machine).Should().Contain("\"PARTITION AID\"", State(drive));
        C64DiskTests.Command(machine, "R0:TEST=PARTITION AID").Should().Contain("RESULT 26 WRITE PROTECT ON", State(drive));
        second.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  <c>LOAD "$",8</c> on the 64 reads the directory of the disk that came with the drive, over the slow serial bus.
    /// </summary>
    [TestMethod]
    public void The64ListsTheDemoDisk()
    {
        C64Machine machine = C64MachineTests.Machine();
        Cbm1581 drive = machine.AddDisk(Roms());
        drive.Drive.Insert(Demo(), "1581demo.d81", D81Format.Name);
        C64MachineTests.RunToReady(machine);
        C64MachineTests.Type(machine, "LOAD\"$\",8\r");
        C64DiskTests.WaitForReady(machine);
        C64MachineTests.Type(machine, "LIST\r");
        C64DiskTests.WaitForReady(machine);
        C64DiskTests.Screen(machine).Should().Contain("\"PARTITION AID\"", State(drive)).And.Contain("BLOCKS FREE.");
    }

    /// <summary>
    ///  On the 128 the drive answers on the fast bus: the demo disk's directory lists, and the DOS names itself.
    /// </summary>
    [TestMethod]
    public void The128ListsTheDemoDisk()
    {
        C128Machine machine = C128MachineTests.Machine();
        Cbm1581 drive = machine.AddDisk(Roms());
        C128TapeTests.WaitForReady(machine);
        C128DiskTests.Command(machine, "UI").Should().Contain("RESULT 73 COPYRIGHT CBM DOS V10 1581", State(drive));
        drive.Drive.Insert(Demo(), "1581demo.d81", D81Format.Name);
        C128TapeTests.Type(machine, "LOAD\"$\",8\r");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Type(machine, "LIST\r");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Screen(machine).Should().Contain("\"PARTITION AID\"", State(drive)).And.Contain("BLOCKS FREE.");
    }

    /// <summary>
    ///  The 64 and the 128 each format a blank disk, save a program on it, load it back and run it, and the disk saves as
    ///  a D81 that holds it, with nothing left out.
    /// </summary>
    /// <param name="c128">Whether it is the 128, which uses the fast bus.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FormatsSavesAndLoads(bool c128)
    {
        FloppyDisk disk = new();
        Cbm1581 drive;
        if (c128)
        {
            C128Machine machine = C128MachineTests.Machine();
            drive = machine.AddDisk(Roms());
            drive.Drive.Insert(disk, "blank", "DMK");
            C128TapeTests.WaitForReady(machine);
            C128DiskTests.Command(machine, "N0:RETROCORE,RC").Should().Contain("RESULT 0 OK", State(drive));
            C128DiskTests.SaveAndLoad(machine);
        }
        else
        {
            C64Machine machine = C64MachineTests.Machine();
            drive = machine.AddDisk(Roms());
            drive.Drive.Insert(disk, "blank", "DMK");
            C64MachineTests.RunToReady(machine);
            C64DiskTests.Command(machine, "N0:RETROCORE,RC").Should().Contain("RESULT 0 OK", State(drive));
            C64MachineTests.Type(machine, "NEW\r10 PRINT \"DISK\";6*7\rSAVE\"PROG\",8\r");
            C64DiskTests.WaitForReady(machine);
            C64MachineTests.Type(machine, "NEW\rLOAD\"PROG\",8\r");
            C64DiskTests.WaitForReady(machine);
            C64MachineTests.Type(machine, "RUN\r");
            C64DiskTests.WaitForReady(machine);
            C64DiskTests.Screen(machine).Should().Contain("DISK 42", State(drive));
        }

        EncodedImage image = D81Format.Encode(disk);
        image.Losses.Should().BeEmpty();
        image.Bytes.AsSpan(((39 * 40) + 3) * 256, 256).IndexOf("PROG"u8).Should().BePositive("the directory names the file");
    }

    /// <summary>
    ///  The 128's fast bus loads a file from the drive several times as fast as the 64's slow one.
    /// </summary>
    [TestMethod]
    public void TheFastBusIsFaster()
    {
        C64Machine slow = C64MachineTests.Machine();
        slow.AddDisk(Roms()).Drive.Insert(Demo(), "1581demo.d81", D81Format.Name);
        C64MachineTests.RunToReady(slow);
        C64MachineTests.Type(slow, "LOAD\"PARTITION AID\",8\r");
        ulong slowCycles = 0;
        while (!C64DiskTests.Screen(slow).TrimEnd().EndsWith("READY.", StringComparison.Ordinal) && slowCycles < 60_000_000)
        {
            slow.Run(50_000);
            slowCycles += 50_000;
        }


        C128Machine fast = C128MachineTests.Machine();
        fast.AddDisk(Roms()).Drive.Insert(Demo(), "1581demo.d81", D81Format.Name);
        C128TapeTests.WaitForReady(fast);
        C128TapeTests.Type(fast, "LOAD\"PARTITION AID\",8\r");
        ulong start = fast.Cycles;
        C128TapeTests.WaitForReady(fast);
        ulong fastCycles = fast.Cycles - start;
        (slowCycles / 3).Should().BeGreaterThan(fastCycles, $"it is {slowCycles} cycles against {fastCycles}");
    }

    private static FloppyDisk Demo() => D81Format.Read(C128CpmTests.Image("1581demo.d81", "1581demo"));

    private static string State(Cbm1581 drive) =>
        $"PC {drive.Processor.Registers.ProgramCounter:X4} port A {drive.Cia.PortA:X2} B {drive.Cia.PortB:X2}, WD last command "
            + $"{drive.Controller.LastCommand:X2}, cylinder {drive.Controller.Cylinder(0)}, jobs {Convert.ToHexString(drive.Ram[..16])}";

    /// <summary>
    ///  Loads the 1581's ROM, 318045-02, or without the dump the SDK's byte-identical build of it.
    /// </summary>
    /// <returns>The ROM.</returns>
    internal static Cbm1581Roms Roms()
    {
        string directory = Path.Join(C128MachineTests.RomRoot, "c1581");
        return File.Exists(Path.Join(directory, Cbm1581Roms.FileName()))
            ? Cbm1581Roms.LoadFromDirectory(directory)
            : s_sdkRoms.Value;
    }

    private static readonly Lazy<Cbm1581Roms> s_sdkRoms = new(static () => Cbm1581Drives.BuildRoms());
}
