// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  A Commodore drive mechanism's spindle and what it reports, and the PET's sound output's rates, with no ROMs.
/// </summary>
[TestClass]
public class CommodoreFloppyDriveTests
{
    /// <summary>
    ///  The PET's IEEE-488 drives take D67 as well as D64 and G64, but each saves sectors in its own DOS format;
    ///  the serial 1540 and 1541 take and save D64 and G64, and also take NIB and NBZ.
    /// </summary>
    [TestMethod]
    public void FormatsFollowTheDriveVariant()
    {
        CommodoreFloppyDrive pet4040 = new(8, 0, "4040");
        CommodoreFloppyDrive pet2040 = new(8, 1, "2040");
        pet4040.Info.Formats.Should().Equal("d64", "d67", "g64", "a2r", "scp", "raw");
        pet2040.Info.Formats.Should().Equal("d64", "d67", "g64", "a2r", "scp", "raw");
        pet4040.Info.SaveFormats.Should().Equal("g64", "d64");
        pet2040.Info.SaveFormats.Should().Equal("g64", "d67");

        foreach (string model in (string[])["1540", "1541"])
        {
            Cbm1541 serial = new(new Cbm1541Roms(new byte[8192], new byte[8192], model), new SerialBus());
            serial.Drive.Info.Formats.Should().Equal("d64", "g64", "nib", "nbz", "a2r", "scp", "raw");
            serial.Drive.Info.SaveFormats.Should().Equal("g64", "d64");
        }
    }

    /// <summary>
    ///  A serial drive refuses a D67 before ejecting its current disk, including when the file's name says D64.
    /// </summary>
    [TestMethod]
    public void SerialDrivesRefuseD67BeforeReplacingTheirDisk()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-commodore-formats").FullName;
        try
        {
            string d64 = Path.Join(folder, "work.d64");
            string d67 = Path.Join(folder, "wrong.d64");
            File.WriteAllBytes(d64, new byte[D64Format.Size]);
            File.WriteAllBytes(d67, new byte[D67Format.Size]);
            foreach (string model in (string[])["1540", "1541"])
            {
                Cbm1541 serial = new(new Cbm1541Roms(new byte[8192], new byte[8192], model), new SerialBus());
                Vic20DebugTarget.Insert(serial.Drive, d64);
                CommodoreDisk mounted = serial.Drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
                Action wrong = () => Vic20DebugTarget.Insert(serial.Drive, d67);
                wrong.Should().Throw<ArgumentException>().WithMessage("*not .d67*");
                serial.Drive.Disk.Should().BeSameAs(mounted);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  An address that nothing answers reads the byte the 1541's data lines last held, as VICE's openbus programs do on
    ///  a real one, and the debugger's looking at an address leaves that byte alone.
    /// </summary>
    [TestMethod]
    public void The1541sUnusedAddressesReadTheLastByte()
    {
        Cbm1541Bus bus = new Cbm1541(new Cbm1541Roms(new byte[8192], new byte[8192], "1541"), new SerialBus()).Bus;
        bus.Write(0x0010, 0x5A);
        bus.Write(0x0011, 0xC3);
        bus.Read(0x0010);
        bus.Peek(0x0011).Should().Be(0xC3);
        bus.Peek(0x0800).Should().Be(0x5A);
        bus.Read(0x0800).Should().Be(0x5A);
        bus.Read(0x37FF).Should().Be(0x5A);
        bus.Write(0x1000, 0x99);
        bus.Peek(0x1000).Should().Be(0x99);
        bus.Read(0x1000).Should().Be(0x99);
        bus.Write(0xC000, 0x66);
        bus.Read(0x1000).Should().Be(0x66, "the ROM doesn't take the byte, but the lines had it");
    }

    /// <summary>
    ///  The lines of the 1541's VIA 2 port B that it leaves undriven read high, as measured on a real one.
    /// </summary>
    [TestMethod]
    public void The1541sUndrivenMotorLinesReadHigh()
    {
        Cbm1541Bus bus = new Cbm1541(new Cbm1541Roms(new byte[8192], new byte[8192], "1541"), new SerialBus()).Bus;
        (bus.Read(0x1C00) & 0x6F).Should().Be(0x6F);
        bus.Write(0x1C02, 0x6F);
        (bus.Read(0x1C00) & 0x6F).Should().Be(0);
    }

    /// <summary>
    ///  The stepper's phase draws the head from where it is: pushed against the stop at track 1, it stays in step, and
    ///  the opposite phase leaves it.
    /// </summary>
    [TestMethod]
    public void TheHeadStaysInStepAtItsStop()
    {
        CommodoreFloppyDrive drive =
            new Cbm1541(new Cbm1541Roms(new byte[8192], new byte[8192], "1541"), new SerialBus()).Drive;

        drive.Motor = false;
        drive.Step(1);
        drive.Position.Should().Be(0, "the motor is off");
        drive.Motor = true;
        drive.Step(3);
        drive.Position.Should().Be(0);
        drive.Step(0);
        drive.Position.Should().Be(0);
        drive.Step(2);
        drive.Position.Should().Be(0);
        drive.Step(1);
        drive.Position.Should().Be(1);
        drive.Step(2);
        drive.Position.Should().Be(2);
        drive.Step(1);
        drive.Position.Should().Be(1);
    }

    /// <summary>
    ///  A 4040's DOS holds track 1 with phase 3, so its first step inward is to phase 0.
    /// </summary>
    [TestMethod]
    public void The4040HoldsTrack1WithPhase3()
    {
        CommodoreFloppyDrive drive = new(8, 0, "4040") { Motor = true };
        drive.Step(3);
        drive.Position.Should().Be(0);
        drive.Step(0);
        drive.Position.Should().Be(1);
        drive.Step(1);
        drive.Position.Should().Be(2);
        drive.Step(0);
        drive.Step(3);
        drive.Step(2);
        drive.Position.Should().Be(0);
    }

    /// <summary>
    ///  The Datasette advertises PRG as an input, not as a format it can save a tape back to.
    /// </summary>
    [TestMethod]
    public void DatasetteAdvertisesPrgAsAnInput()
    {
        CommodoreDatasette deck = new("cassette", "Cassette", "A Commodore's port", cpuHertz: 1_000_000);
        deck.Info.Formats.Should().Equal("tap", "wav", "prg", "t64");
        deck.Info.SaveFormats.Should().Equal("tap", "wav");
    }

    /// <summary>
    ///  Turning many revolutions at once leaves the angle within one turn.
    /// </summary>
    [TestMethod]
    public void ManyTurnsWrapTheAngle()
    {
        CommodoreFloppyDrive drive = new(8, 0, "4040") { Motor = true };
        drive.Turn((int)(CommodoreFloppyDrive.TicksPerTurn * 4) + 7);
        drive.Angle.Should().Be(7);
    }

    /// <summary>
    ///  A mechanism reads while its motor runs, and writes while the controller has it selected for writing.
    /// </summary>
    [TestMethod]
    public void ItSaysWhenItWrites()
    {
        CommodoreFloppyDrive drive = new(8, 0, "4040");
        drive.Activity.Should().Be(DeviceActivity.Idle);
        drive.Insert(CommodoreDisk.Blank(), "blank", "D64", changed: true);
        drive.Motor = true;
        drive.Activity.Should().Be(DeviceActivity.Reading);
        drive.Writing = true;
        drive.Activity.Should().Be(DeviceActivity.Writing);
    }

    /// <summary>
    ///  A Datasette recording writes a pulse at each rise of the write line; the record tab broken off while RECORD is
    ///  down lets the key up, and the tape and its position stay as they were.
    /// </summary>
    [TestMethod]
    public void BreakingTheTabStopsARecording()
    {
        CommodoreDatasette deck = new("cassette1", "Cassette #1", "A PET's port 1", cpuHertz: 1_000_000);
        CommodoreTape tape = new();
        deck.Insert(tape, "blank", "TAP", changed: true);
        deck.Record();
        Pulse(deck, 100);
        Pulse(deck, 100);
        Pulse(deck, 100);
        tape.Pulses.Should().Equal(100, 100);
        int position = deck.Position;

        tape.IsWriteProtected = true;
        Pulse(deck, 100);
        deck.Mode.Should().Be(TapeMode.Stopped);
        tape.Pulses.Should().HaveCount(2);
        deck.Position.Should().Be(position);

        // A rise after the given cycles, the motor running.
        static void Pulse(CommodoreDatasette deck, int cycles)
        {
            for (int cycle = 1; cycle < cycles; cycle++) { deck.Tick(motor: true, write: false); }
            deck.Tick(motor: true, write: true);
        }
    }

    /// <summary>
    ///  The sound output takes a rate of a sample a CPU cycle at most.
    /// </summary>
    /// <param name="rate">The rate.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(-1)]
    [DataRow(2_000_000)]
    public void SoundRatesAreChecked(int rate)
    {
        Action create = () => _ = new PetAudio(rate);
        create.Should().Throw<ArgumentOutOfRangeException>();
        new PetAudio(PetTiming.CpuHertz).SampleRate.Should().Be(PetTiming.CpuHertz);
    }
}
