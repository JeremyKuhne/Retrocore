// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Media;
using static Retrocore.Tests.Apple2gsSlotFirmwareTests;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's SmartPort firmware: its calls to unit 0, the RAM disk, and the units of the devices.
///  <see cref="Apple2gsSlotFirmwareTests"/> has slot 5's entries, and <see cref="Apple2gsDisk35FirmwareTests"/> the
///  3.5-inch drives' calls.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsSmartPortFirmwareTests
{
    // The commands. An extended call has bit 6 set, with addresses of four bytes.
    private const byte Status = 0, ReadBlock = 1, WriteBlock = 2, Control = 4, Init = 5, Extended = 0x40;
    private const ushort Buffer = 0x2000;

    // The battery RAM's settings: the startup device, and the RAM disk's least and most size, in units of 32 KB.
    private const int Startup = 0x28, RamDiskMinimum = 0x36, RamDiskMaximum = 0x37;
    private const byte StartupScan = 0, StartupRamDisk = 8;

    /// <summary>
    ///  Unit 0 gives its status to standard and extended calls, refuses the control codes for interrupts and others,
    ///  and does not read. Init finds the devices again.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void UnitZeroIsSmartPortItself(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        Call(machine, Status, unit: 0, [0]).Should().Be((0, false));
        Bytes(machine, Buffer, 8).Should().Equal(2, 0, 0, 0, 0, 0, 0, 0);
        machine.Processor.Registers.X.Should().Be(8);
        machine.Processor.Registers.Y.Should().Be(0);
        Poke(machine, 0x57, [0xA5, 0xA5, 0xA5, 0xA5]);
        Call(machine, Status, unit: 0, [1]).Should().Be((0x21, true));

        // A call that gives no count leaves its return address in X and Y, and ROMs 00 and 01 leave it at $57 too: the
        // last byte of the JSR, which is the program's first instruction.
        machine.Processor.Registers.X.Should().Be(0x02);
        machine.Processor.Registers.Y.Should().Be(0x03);
        Bytes(machine, 0x57, 4).Should().Equal(
            version == Apple2gsRomVersion.Rom03 ? [0xA5, 0xA5, 0xA5, 0xA5] : [0x02, 0x03, 0x00, 0x00]);

        // An extended call's list has the buffer in four bytes, here in bank $01.
        Call(machine, Extended | Status, unit: 0, [0x01, 0x00, 0]).Should().Be((0, false));
        Bytes(machine, 0x01_0000 + Buffer, 8).Should().Equal(2, 0, 0, 0, 0, 0, 0, 0);

        Call(machine, Control, unit: 0, [0]).Should().Be((0x1F, true));
        Call(machine, Control, unit: 0, [1]).Should().Be((0x1F, true));
        Call(machine, Control, unit: 0, [2]).Should().Be((0x21, true));
        Call(machine, ReadBlock, unit: 0, [0, 0, 0]).Should().Be((0x11, true));

        // Status gives the count that the firmware keeps, here changed to a wrong one, and Init counts again.
        Poke(machine, 0xE1_0FB8, [7]);
        Call(machine, Status, unit: 0, [0]).Should().Be((0, false));
        Bytes(machine, Buffer, 1).Should().Equal(7);
        Poke(machine, List, [1, 0]);
        CallList(machine, Init).Should().Be((0, false));
        Call(machine, Status, unit: 0, [0]).Should().Be((0, false));
        Bytes(machine, Buffer, 1).Should().Equal(2);
    }

    /// <summary>
    ///  The RAM disk is unit 2, after the first drive, unless the machine starts from it. It keeps a block, and gives it
    ///  to auxiliary memory when that is on for writes.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="startup">The startup device of the settings.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00, StartupScan)]
    [DataRow(Apple2gsRomVersion.Rom01, StartupScan)]
    [DataRow(Apple2gsRomVersion.Rom03, StartupScan)]
    [DataRow(Apple2gsRomVersion.Rom00, StartupRamDisk)]
    [DataRow(Apple2gsRomVersion.Rom01, StartupRamDisk)]
    [DataRow(Apple2gsRomVersion.Rom03, StartupRamDisk)]
    public void RamDiskHasItsUnit(Apple2gsRomVersion version, byte startup)
    {
        Apple2gsMachine machine = MachineWithRamDisk(version, startup);
        byte ramDisk = startup == StartupRamDisk ? (byte)1 : (byte)2;
        Call(machine, Status, unit: 0, [0]).Should().Be((0, false));
        Bytes(machine, Buffer, 1).Should().Equal(3);

        Name(ramDisk).Should().Be("RAMCARD");
        Name((byte)(3 - ramDisk)).Should().Be("DISK 3.5");
        Name(unit: 3).Should().Be("DISK 3.5");

        Poke(machine, Buffer, [.. Enumerable.Repeat((byte)0x5A, 512)]);
        Call(machine, WriteBlock, ramDisk, [5, 0, 0]).Should().Be((0, false));
        Poke(machine, Buffer, new byte[512]);
        Call(machine, ReadBlock, ramDisk, [5, 0, 0]).Should().Be((0, false));
        Bytes(machine, Buffer, 512).Should().AllBeEquivalentTo(0x5A);

        // STA $C005 before the call sends writes to auxiliary memory, and STA $C004 after it back to main memory.
        Poke(machine, Buffer, new byte[512]);
        Call(machine, ReadBlock, ramDisk, [5, 0, 0], auxiliary: true).Should().Be((0, false));
        Bytes(machine, Buffer, 512).Should().AllBeEquivalentTo(0);
        Bytes(machine, 0x01_0000 + Buffer, 512).Should().AllBeEquivalentTo(0x5A);

        string Name(byte unit)
        {
            Call(machine, Status, unit, [3]).Should().Be((0, false));
            byte[] information = Bytes(machine, Buffer, 21);
            return Encoding.ASCII.GetString(information, 5, information[4]).TrimEnd();
        }
    }

    /// <summary>
    ///  UniDisk 3.5 drives on the disk port are found over its lines and get the units after the port's own drives, and
    ///  the firmware's calls reach each.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void UniDisksAreOnTheBus(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        DiskPort port = machine.Bus.MegaII.Disks;
        port.AddUniDisks(2);
        Disk35Disk disk = Disk35Disk.Blank(Disk35Format.Gcr800);
        port.UniDisks[1].Insert(disk, "test", "PO");
        Poke(machine, List, [1, 0]);
        CallList(machine, Init).Should().Be((0, false));
        Call(machine, Status, unit: 0, [0]).Should().Be((0, false));
        byte count = Bytes(machine, Buffer, 1)[0];
        byte first = (byte)(count - 1);
        count.Should().Be(4);

        Call(machine, Status, first, [3]).Should().Be((0, false));
        machine.Processor.Registers.X.Should().Be(25);
        byte[] information = [0xE8, 0, 0, 0, 8, .. "DISK 3.5        "u8, 1, 0, 0, 0];
        Bytes(machine, Buffer, 25).Should().Equal(information);
        Call(machine, Status, count, [0]).Should().Be((0, false));
        Bytes(machine, Buffer, 4).Should().Equal(0xF8, 0x40, 0x06, 0);
        Call(machine, Status, count, [1]).Should().Be((0x21, true));
        Call(machine, Status, count, [5]).Should().Be((0, false));
        Bytes(machine, Buffer, 7).Should().Equal(0, 0, 0, 0, 0, 0, 0xFF);

        // An extended call sends its data all the same, and the drive says that it doesn't know the command.
        Call(machine, Extended | WriteBlock, count, [0, 0, 0, 0, 0, 0]).Should().Be((0x01, true));

        byte[] block = [.. Enumerable.Range(0, 512).Select(i => (byte)((i * 7) ^ (i >> 8)))];
        Poke(machine, Buffer, block);
        Call(machine, WriteBlock, first, [5, 0, 0]).Should().Be((0x2F, true));
        Call(machine, WriteBlock, count, [0x3F, 0x06, 0]).Should().Be((0, false));
        byte[] written = new byte[512];
        disk.ReadBlock(0x63F, written);
        written.Should().Equal(block);
        Poke(machine, Buffer, new byte[512]);
        Call(machine, ReadBlock, count, [0x3F, 0x06, 0]).Should().Be((0, false));
        Bytes(machine, Buffer, 512).Should().Equal(block);
        Call(machine, ReadBlock, count, [0x40, 0x06, 0]).Should().Be((0x2D, true));

        // Read, of a block with the tags of a Macintosh's.
        Call(machine, command: 8, count, [0x0C, 0x02, 0x3F, 0x06, 0]).Should().Be((0, false));
        Bytes(machine, Buffer, 524).Should().Equal([.. new byte[12], .. block]);

        disk.IsReadOnly = true;
        Call(machine, WriteBlock, count, [0, 0, 0]).Should().Be((0x2B, true));
        Poke(machine, Buffer, [0, 0]);
        Call(machine, Control, count, [4]).Should().Be((0, false));
        port.UniDisks[1].Disk.Should().BeNull();
        port.UniDisks[1].TakeEjected().Should().ContainSingle();
    }

    /// <summary>
    ///  The RAM disk has an empty directory after the start, which reads it: Pascal's in ROMs 00 and 01, as ProDOS is not
    ///  there then, and ProDOS's in ROM 03.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void RamDiskHasADirectory(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithRamDisk(version, StartupRamDisk);
        CheckDirectory(hasProDos: version == Apple2gsRomVersion.Rom03);
        if (version != Apple2gsRomVersion.Rom01) { return; }

        // Without the mark of a directory it gets a new one: ProDOS's when its entry has a jump.
        Poke(machine, 0xE1_164A, [0, 0]);
        Poke(machine, 0xBF00, [0x4C]);
        CheckDirectory(hasProDos: true);

        // Blocks 0-6 are used.
        Call(machine, ReadBlock, unit: 1, [6, 0, 0]).Should().Be((0, false));
        Bytes(machine, Buffer, 3).Should().Equal(0x01, 0xFF, 0xFF);

        void CheckDirectory(bool hasProDos)
        {
            Call(machine, ReadBlock, unit: 1, [2, 0, 0]).Should().Be((0, false));
            byte[] directory = Bytes(machine, Buffer, 512);
            Encoding.ASCII.GetString(directory, hasProDos ? 5 : 7, 4).Should().Be("RAM5");

            // 128 KB are 256 blocks.
            int count = hasProDos ? 0x29 : 0x0E;
            directory[count..(count + 2)].Should().Equal(0, 1);
        }
    }

    // A machine at the prompt whose settings give it a RAM disk of 128 KB.
    private static Apple2gsMachine MachineWithRamDisk(Apple2gsRomVersion version, byte startup)
    {
        byte[] settings = Applesoft(version).Bus.MegaII.Vgc.RealTimeClock.Ram.ToArray();
        settings[Startup] = startup;
        settings[RamDiskMinimum] = 4;
        settings[RamDiskMaximum] = 4;
        Apple2gsBatteryRam.WriteChecksum(settings);

        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version, expansion: 0x10_0000);
        settings.CopyTo(machine.Bus.MegaII.Vgc.RealTimeClock.Ram);
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");
        return machine;
    }

    // Calls a command with the buffer and what follows its two bytes in the list.
    private static (byte Error, bool Carry) Call(
        Apple2gsMachine machine,
        byte command,
        byte unit,
        ReadOnlySpan<byte> parameters,
        bool auxiliary = false)
    {
        Poke(machine, List, [3, unit, Buffer & 0xFF, Buffer >> 8, .. parameters]);
        return CallList(machine, command, auxiliary);
    }

    private static (byte Error, bool Carry) CallList(Apple2gsMachine machine, byte command, bool auxiliary = false)
    {
        uint entry = 0xC503u + machine.Bus.Peek(0xC5FF);
        ReadOnlySpan<byte> bank = (command & Extended) != 0 ? [0, 0] : [];
        byte[] call = [0x20, (byte)entry, (byte)(entry >> 8), command, (byte)(List & 0xFF), (byte)(List >> 8), .. bank];
        return Run(machine, auxiliary ? [0x8D, 0x05, 0xC0, .. call, 0x8D, 0x04, 0xC0] : call);
    }

    private static byte[] Bytes(Apple2gsMachine machine, uint address, int count) =>
        [.. Enumerable.Range(0, count).Select(offset => machine.Bus.Peek(address + (uint)offset))];
}
