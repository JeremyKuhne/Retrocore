// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using System.Security.Cryptography;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Spectrum;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  What a Spectrum +2A and +3 have that a 128 hasn't: a second bank register with four ROMs and RAM in all of the Z80's
///  space, a gate array that makes the Z80 wait at other times, a printer port and the +3's disk drives.
/// </summary>
[TestClass]
public class SpectrumPlus3Tests
{
    private const ushort BankPort = 0x7FFD;
    private const ushort SecondBankPort = 0x1FFD;
    private const ushort PrinterPort = 0x0FFD;
    private const ushort DiskStatusPort = 0x2FFD;
    private const ushort DiskDataPort = 0x3FFD;

    /// <summary>
    ///  Bit 4 of the first register and bit 2 of the second choose the ROM.
    /// </summary>
    [TestMethod]
    public void FourRoms()
    {
        SpectrumBus bus = Machine().Bus;
        for (int rom = 0; rom < 4; rom++)
        {
            bus.Out(BankPort, (byte)((rom & 1) << 4));
            bus.Out(SecondBankPort, (byte)((rom & 2) << 1));
            bus.Read(0).Should().Be((byte)(0x10 + rom));
            bus.RomNumber.Should().Be(rom);
            bus.AreaAt(0).ToString().Should().Be(rom == 0 ? "Rom" : $"Rom{rom}");
            bus.Write(0, 0xEE);
            bus.Read(0).Should().Be((byte)(0x10 + rom));
        }
    }

    /// <summary>
    ///  Bit 0 of the second register puts RAM in all of the Z80's space, as bits 1 and 2 say, whatever the first one has.
    /// </summary>
    /// <param name="bank">The second register.</param>
    /// <param name="pages">The pages, from <c>$0000</c> up.</param>
    [TestMethod]
    [DataRow((byte)1, new[] { 0, 1, 2, 3 })]
    [DataRow((byte)3, new[] { 4, 5, 6, 7 })]
    [DataRow((byte)5, new[] { 4, 5, 6, 3 })]
    [DataRow((byte)7, new[] { 4, 7, 6, 3 })]
    public void AllRam(byte bank, int[] pages)
    {
        SpectrumBus bus = Machine().Bus;
        bus.Out(BankPort, 0x16);
        bus.Out(SecondBankPort, bank);
        bus.IsAllRam.Should().BeTrue();
        for (int slot = 0; slot < 4; slot++)
        {
            ushort address = (ushort)((slot * SpectrumBus.PageSize) + 0x123);
            bus.PageAt(address).Should().Be(pages[slot]);
            bus.IsShared(address).Should().Be(pages[slot] >= 4, "the gate array shares pages 4 to 7");
            bus.Write(address, (byte)(0x80 + slot));
            bus.Page(pages[slot])[0x123].Should().Be((byte)(0x80 + slot));
            bus.Read(address).Should().Be((byte)(0x80 + slot));
        }

        // Only a page out of its usual place has its number.
        bus.AreaAt(0).ToString().Should().Be($"Page{pages[0]}");
        bus.Out(SecondBankPort, 0);
        bus.AreaAt(0).Should().Be(SpectrumMemoryArea.Rom1);
        bus.PageAt(0xC000).Should().Be(6);
    }

    /// <summary>
    ///  Each register answers its own ports only, and reading them neither changes them nor finds anything.
    /// </summary>
    [TestMethod]
    public void BankPorts()
    {
        SpectrumBus bus = Machine().Bus;
        bus.Out(0x3FFD, 0x11);
        bus.Out(0x5FFF, 0x11);
        (bus.BankRegister, bus.SecondBankRegister).Should().Be((0, 0));
        bus.Out(0x4001, 0x11);
        (bus.BankRegister, bus.SecondBankRegister).Should().Be((0x11, 0));
        bus.Out(0x1001, 0x04);
        (bus.BankRegister, bus.SecondBankRegister).Should().Be((0x11, 0x04));
        bus.In(BankPort).Should().Be(0xFF);
        bus.In(SecondBankPort).Should().Be(0xFF);
        (bus.BankRegister, bus.SecondBankRegister).Should().Be((0x11, 0x04));
    }

    /// <summary>
    ///  The lock keeps the memory of both registers until a reset, and leaves the motors.
    /// </summary>
    [TestMethod]
    public void Lock()
    {
        SpectrumMachine machine = Machine();
        SpectrumBus bus = machine.Bus;
        bus.Out(SecondBankPort, 0x04);
        bus.Out(BankPort, 0x30);
        bus.Out(BankPort, 0x07);
        bus.Out(SecondBankPort, 0x09);
        bus.Read(0).Should().Be(0x13);
        bus.BankRegister.Should().Be(0x30);
        bus.SecondBankRegister.Should().Be(0x0C);
        (bus.Disks?.IsMotorOn(0)).Should().BeTrue();
        (bus.Disks?.IsMotorOn(1)).Should().BeTrue("both drives have the one motor line");
        machine.Reset();
        bus.Read(0).Should().Be(0x10);
        (bus.Disks?.IsMotorOn(0)).Should().BeFalse();
    }

    /// <summary>
    ///  The printer takes the character at <c>$0FFD</c> as its strobe, bit 4 of the second register, goes high,
    ///  whatever was there while it was low, and shows that it is busy in bit 0.
    /// </summary>
    [TestMethod]
    public void Printer()
    {
        SpectrumMachine machine = Machine(SpectrumModel.Plus2A);
        SpectrumBus bus = machine.Bus;
        SlowPrinter printer = new(ticksPerCharacter: 50_000);
        bus.PrinterPort?.Connect(printer);
        foreach (byte character in "OK"u8)
        {
            (bus.In(PrinterPort) & 1).Should().Be(0);
            bus.Out(PrinterPort, 0xFF);
            bus.Out(SecondBankPort, 0x00);
            bus.Out(PrinterPort, character);
            printer.Characters.Count.Should().Be(character == 'O' ? 0 : 1);
            bus.Out(SecondBankPort, 0x10);
            (bus.In(PrinterPort) & 1).Should().Be(1);
            machine.Run(100_000);
        }

        printer.Characters.Should().Equal("OK"u8.ToArray());
    }

    /// <summary>
    ///  A +2A has no disk controller, and neither takes a ZX Interface 2's cartridge.
    /// </summary>
    [TestMethod]
    public void Devices()
    {
        SpectrumMachine small = Machine(SpectrumModel.Plus2A);
        small.Devices.Select(device => device.Id).Should().Equal("cassette", "printer");
        small.Bus.In(DiskStatusPort).Should().Be(0xFF);
        Machine().Devices.Select(device => device.Id).Should().Equal("cassette", "disk0", "disk1", "printer");
        ((Action)(() => _ = new SpectrumMachine(SpectrumModel.Plus3, new(new byte[0x4000], new byte[0x4000]))))
            .Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  An opcode's fetch from pages 4 to 7 waits for the picture in the FAQ's pattern, but 4 T-states earlier, where
    ///  photographs of a +2A and a +3 running Patrik Rak's Timing Test have it and MAME doesn't. One from another page,
    ///  or an internal T-state or port with an address in the shared RAM, doesn't wait.
    /// </summary>
    /// <param name="cycle">The T-state.</param>
    /// <param name="wait">The T-states of the wait.</param>
    [TestMethod]
    [DataRow(14360, 0)]
    [DataRow(14361, 1)]
    [DataRow(14362, 0)]
    [DataRow(14363, 7)]
    [DataRow(14364, 6)]
    [DataRow(14369, 1)]
    [DataRow(14370, 0)]
    [DataRow(14371, 7)]
    [DataRow(14363 + 228, 7)]
    [DataRow(14363 + (191 * 228), 7)]
    [DataRow(14363 + (192 * 228), 0)]
    public void FetchesWaitForThePicture(int cycle, int wait)
    {
        SpectrumMachine machine = Machine();
        machine.Bus.Ula.CyclesPerFrame.Should().Be(70908);
        machine.Bus.Out(BankPort, 4);
        foreach ((ushort address, int expected) in (ReadOnlySpan<(ushort, int)>)[(0x6000, wait), (0xE000, wait), (0x8000, 0)])
        {
            Step(machine, cycle, address, [0x00]).Should().Be(4 + expected);
        }

        // LD A,I has an internal T-state with I on the bus, and OUT (C),A a port.
        machine.Processor.Registers = machine.Processor.Registers with { I = 0x40, BC = 0x40FE };
        Step(machine, cycle, 0x8000, [0xED, 0x57]).Should().Be(9);
        Step(machine, cycle, 0x8000, [0xED, 0x79]).Should().Be(12);
    }

    /// <summary>
    ///  The printer's port has the gate array's reads of the picture, with bit 0 set while no printer is ready, and
    ///  between them the last byte that it or the Z80 had in its RAM, as a photograph of a +2A running Hikaru's
    ///  +2A/+3 Floating Bus Test has it. MAME has $FF there.
    /// </summary>
    [TestMethod]
    public void PrinterPortHasTheLastByteInThePicturesMemory()
    {
        const int First = 14367;
        SpectrumMachine machine = Machine();
        SpectrumBus bus = machine.Bus;
        SlowPrinter printer = new(ticksPerCharacter: long.MaxValue);
        printer.Strobe(0);
        bus.PrinterPort?.Connect(printer);
        foreach ((ushort address, byte value) in (ReadOnlySpan<(ushort, byte)>)
            [(0x4000, 0x82), (0x5800, 0x02), (0x4001, 0x84), (0x5801, 0x04), (0x401F, 0xC0), (0x581F, 0x40)])
        {
            bus.Write(address, value);
        }

        Read(First - 1, PrinterPort).Should().Be(0xAB, "the Z80 wrote it");
        bus.Write(0x6000, 0x54);
        Read(First - 1, PrinterPort, opcode: 0x7E).Should().Be(0x55, "the Z80 read it");
        Read(First, PrinterPort).Should().Be(0x83);
        Read(First + 1, PrinterPort).Should().Be(0x03);
        Read(First + 2, PrinterPort).Should().Be(0x85);
        Read(First + 3, PrinterPort).Should().Be(0x05);
        Read(First + 7, PrinterPort).Should().Be(0x05);
        Read(First + 122, PrinterPort).Should().Be(0xC1);
        Read(First + 123, PrinterPort).Should().Be(0x41);
        Read(First + 140, PrinterPort).Should().Be(0x41);
        Read(First, 0x4FFD).Should().Be(0xFF, "no other port has it");
        bus.Out(BankPort, 0x20);
        Read(First, PrinterPort).Should().Be(0xFF, "the bank registers are locked");

        // LD (HL),B or LD A,(HL) uses the picture's RAM, and IN A,(C) takes its data in its last T-state.
        byte Read(int cycle, ushort port, byte opcode = 0x70)
        {
            const int InCycles = 12;
            bus.Ula.MoveTo(First - 1000);
            bus.Write(0x8000, opcode);
            bus.Write(0x8001, 0xED);
            bus.Write(0x8002, 0x78);
            machine.Processor.Registers = machine.Processor.Registers with { HL = 0x6000, BC = 0xAA00, PC = 0x8000 };
            machine.StepInstruction();
            bus.Ula.MoveTo(cycle + 1 - InCycles);
            machine.Processor.Registers = machine.Processor.Registers with { BC = port };
            machine.StepInstruction().Cycles.Should().Be(InCycles);
            return machine.Processor.Registers.A;
        }
    }

    /// <summary>
    ///  The controller answers at its two ports, its unit's low bit selects the drive, and its status has the write
    ///  protection where another machine's has the second side.
    /// </summary>
    [TestMethod]
    public void DriveStatus()
    {
        SpectrumMachine machine = Machine();
        SpectrumBus bus = machine.Bus;
        FloppyDrive second = bus.Drives[1];
        second.Insert(new FloppyDisk(), "b", "IMD");
        SenseDrive(machine, 0).Should().Be(0x58, "an empty 3-inch drive reads as write-protected");
        SenseDrive(machine, 1).Should().Be(0x11, "its motor is off");
        bus.Out(SecondBankPort, 0x08);
        SenseDrive(machine, 0).Should().Be(0x58, "it is empty");
        SenseDrive(machine, 1).Should().Be(0x31);
        SenseDrive(machine, 3).Should().Be(0x33, "US1 goes nowhere");
        second.SetWriteProtected(writeProtected: true);
        SenseDrive(machine, 1).Should().Be(0x79);
    }

    /// <summary>
    ///  A .z80 file of a +2A or +3 has both bank registers, and runs only on them.
    /// </summary>
    /// <param name="hardware">The machine's number.</param>
    /// <param name="extra">The bytes added to the header; 55 has the second register.</param>
    [TestMethod]
    [DataRow((byte)7, 55)]
    [DataRow((byte)8, 55)]
    [DataRow((byte)13, 54)]
    public void Snapshot(byte hardware, int extra)
    {
        byte[] file = SnapshotFile(hardware, extra, second: 0x03);
        SpectrumSnapshot.ModelOf(file).Should().Be(SpectrumModel.Plus3);
        SpectrumSnapshot snapshot = SpectrumSnapshot.Read(file);
        foreach (SpectrumModel model in (ReadOnlySpan<SpectrumModel>)[SpectrumModel.Plus2A, SpectrumModel.Plus3])
        {
            SpectrumMachine machine = Machine(model);
            machine.Bus.Out(SecondBankPort, 0x01);
            machine.Load(snapshot);
            machine.Bus.BankRegister.Should().Be(0x27);
            machine.Bus.SecondBankRegister.Should().Be((byte)(extra == 55 ? 0x03 : 0x04));
            machine.Processor.Registers.PC.Should().Be(0x1234);
            machine.Bus.Read(0xC000).Should().Be(0xA7);
        }

        // A snapshot that sets the register's printer bit prints nothing.
        SlowPrinter printer = new(ticksPerCharacter: 50_000);
        SpectrumMachine printing = Machine(SpectrumModel.Plus3);
        printing.Bus.PrinterPort?.Connect(printer);
        printing.Load(SpectrumSnapshot.Read(SnapshotFile(hardware, extra: 55, second: 0x14)));
        printer.Characters.Should().BeEmpty();

        SpectrumMachine other = new(SpectrumModel.Plus2, new(new byte[0x4000], new byte[0x4000]));
        ((Action)(() => other.Load(snapshot))).Should().Throw<ArgumentException>().WithMessage("*+3*");
    }

    /// <summary>
    ///  A 48K machine's snapshot runs on a +3 with 48K BASIC's ROM and the memory locked, and a 128's with that ROM where
    ///  the 128 has its own.
    /// </summary>
    [TestMethod]
    public void SnapshotsOfOthers()
    {
        SpectrumMachine machine = Machine();
        byte[] snapshot = SpectrumInstructionProgram.CreateSnapshot(0x3F);
        SpectrumSnapshot.ModelOf(snapshot).Should().Be(SpectrumModel.Spectrum48K);
        machine.Load(SpectrumSnapshot.Read(snapshot));
        machine.Bus.Read(0).Should().Be(0x13);
        machine.Bus.Out(BankPort, 0x07);
        machine.Bus.PageAt(0xC000).Should().Be(0);

        snapshot = SpectrumInstructionProgram.To128(snapshot, bank: 0x11);
        SpectrumSnapshot.ModelOf(snapshot).Should().Be(SpectrumModel.Spectrum128);
        machine.Load(SpectrumSnapshot.Read(snapshot));
        machine.Bus.Read(0).Should().Be(0x13);
        machine.Bus.PageAt(0xC000).Should().Be(1);
    }

    /// <summary>
    ///  The ROM finds both drives, and +3 BASIC formats a disk, saves a program to it, loads it again and lists the disk.
    /// </summary>
    [TestMethod]
    public void RomUsesDisks()
    {
        SpectrumMachine machine = new(SpectrumModel.Plus3, SpectrumMameTraces.LoadRoms(SpectrumModel.Plus3));
        FloppyDisk disk = new();
        machine.Bus.Drives[0].Insert(disk, "a", "IMD");
        Frames(machine, 150);
        string[] menu = [.. Enumerable.Range(0, 24).Select(row => SpectrumMachineTests.ScreenText(machine, row))];
        menu.Should().Contain("Drives A:, B: and M: available.", "the empty drive B is there");
        Enter("\u001F", seconds: 1);
        Enter("format \"a:\"", seconds: 45);
        disk.Cylinders.Should().Be(40);
        disk.Track(39, 0).Should().HaveCount(9);

        // The first key after a report only brings the editor back.
        Enter("", seconds: 1);
        Enter("10 print 6*7", seconds: 1);
        Enter("save \"answer\"", seconds: 10);
        Enter("", seconds: 1);
        Enter("new", seconds: 2);
        Enter("\u001F", seconds: 1);
        Enter("load \"answer\"", seconds: 8);
        Enter("", seconds: 1);
        Enter("run", seconds: 1);
        SpectrumMachineTests.ScreenText(machine, 0).Should().Be("42");

        void Enter(string line, int seconds)
        {
            Type(machine, line + "\r");
            Frames(machine, 50 * seconds);
        }
    }

    /// <summary>
    ///  +3 BASIC's LPRINT sends a carriage return and a line feed after each line, so the printer adds none.
    /// </summary>
    [TestMethod]
    public void BasicPrints()
    {
        SpectrumMachine machine = new(SpectrumModel.Plus2A, SpectrumMameTraces.LoadRoms(SpectrumModel.Plus2A));
        SlowPrinter printer = new(ticksPerCharacter: 50_000);
        machine.Bus.PrinterPort?.Connect(printer);
        Frames(machine, 150);
        Type(machine, "\u001F\r");
        Frames(machine, 50);
        Type(machine, "lprint \"HELLO\"\r");
        Frames(machine, 100);
        printer.Characters.Should().Equal("HELLO\r\n"u8.ToArray());
    }

    /// <summary>
    ///  The menu's Loader starts a game whose tracks are each one sector of 8K, longer than the track, as many
    ///  copy-protected disks have, and it goes by what follows the data.
    /// </summary>
    /// <param name="asDsk">
    ///  Whether the disk is written as a <c>.dsk</c> image first, which holds what the game checks too.
    /// </param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ProtectedDiskStarts(bool asDsk)
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRoms(SpectrumModel.Plus3);
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_SPECTRUM_MEDIA");
        string? path = directory is null ? null : Path.Join(directory, "specpls3_flop", "specpls3_flop", "italia90.zip");
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_SPECTRUM_MEDIA to a folder with MAME's specpls3_flop list.");
        }

        using ZipArchive archive = ZipFile.OpenRead(path);
        using Stream stream = archive.Entries[0].Open();
        using MemoryStream bytes = new();
        stream.CopyTo(bytes);
        SpectrumMachine machine = new(SpectrumModel.Plus3, roms);
        FloppyDisk disk = IpfFormat.Read(bytes.ToArray());
        if (asDsk) { disk = CpcDskFormat.Read(CpcDskFormat.Encode(disk).Bytes); }
        machine.Bus.Drives[0].Insert(disk, "a", asDsk ? "EDSK" : "IPF");
        Frames(machine, 150);
        Type(machine, "\r");
        Frames(machine, 50 * 40);

        // The screen asks "Is your telly black and white?" in the game's own letters.
        Convert.ToHexString(SHA256.HashData(machine.Bus.Page(machine.Bus.ShownPage)[..0x1800]))[..8].Should().Be("35FCD822");
    }

    /// <summary>
    ///  Makes a .z80 file of a +2A or +3, with the first bank register locked at page 7 and ROM 0 or 2.
    /// </summary>
    /// <param name="hardware">The machine's number.</param>
    /// <param name="extra">The bytes added to the header; 55 has the second register.</param>
    /// <param name="second">The second register.</param>
    /// <returns>The file.</returns>
    internal static byte[] SnapshotFile(byte hardware, int extra, byte second)
    {
        byte[] header = new byte[32 + extra];
        header[30] = (byte)extra;
        BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(32), 0x1234);
        header[34] = hardware;
        header[35] = 0x27;
        if (extra == 55) { header[86] = second; }
        return [.. header, .. Pages()];
    }

    private static byte SenseDrive(SpectrumMachine machine, byte unit)
    {
        Send(machine, 0x04);
        Send(machine, unit);
        Await(machine, 0xC0);
        return machine.Bus.In(DiskDataPort);
    }

    private static void Send(SpectrumMachine machine, byte value)
    {
        Await(machine, 0x80);
        machine.Bus.Out(DiskDataPort, value);
    }

    // Bit 7 is that the controller is ready for a byte, and bit 6 that it has one.
    private static void Await(SpectrumMachine machine, byte status)
    {
        for (int wait = 0; (machine.Bus.In(DiskStatusPort) & 0xC0) != status; wait++)
        {
            Assert.IsLessThan(1000, wait, "The controller isn't ready.");
            machine.Run(10);
        }
    }

    private static int Step(SpectrumMachine machine, int cycle, ushort address, ReadOnlySpan<byte> code)
    {
        for (int offset = 0; offset < code.Length; offset++)
        {
            machine.Bus.Write((ushort)(address + offset), code[offset]);
        }

        machine.Bus.Ula.MoveTo(cycle);
        machine.Processor.Registers = machine.Processor.Registers with { PC = address };
        return (int)machine.StepInstruction().Cycles;
    }

    private static void Frames(SpectrumMachine machine, int frames) =>
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * (ulong)frames);

    private static void Type(SpectrumMachine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.StepCycle(); }
    }

    // A .z80 file's blocks, each page full of $A0 and its number.
    private static IEnumerable<byte> Pages() => Enumerable.Range(0, 8).SelectMany(page =>
        (byte[])[0xFF, 0xFF, (byte)(page + 3), .. Enumerable.Repeat((byte)(0xA0 + page), SpectrumBus.PageSize)]);

    // ROMs that start with $10 to $13.
    private static SpectrumRoms Roms()
    {
        byte[][] roms = [.. Enumerable.Range(0, 4).Select(_ => new byte[SpectrumRoms.RomSize])];
        for (int rom = 0; rom < roms.Length; rom++) { roms[rom][0] = (byte)(0x10 + rom); }
        return new(roms[0], roms[1], roms[2], roms[3]);
    }

    private static SpectrumMachine Machine(SpectrumModel model = SpectrumModel.Plus3) => new(model, Roms());
}
