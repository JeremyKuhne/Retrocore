// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Apple2gs;
using Retrocore.Media;
using static Retrocore.Tests.Apple2gsSlotFirmwareTests;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's firmware for its 3.5-inch drives, called through SmartPort as programs call it.
///  <see cref="Apple2gsDiskTests"/> starts and formats disks with it.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsDisk35FirmwareTests
{
    // The commands, and where the tests put what a command gives or takes, and a hook's routine.
    private const byte Status = 0, ReadBlock = 1, Control = 4, Read = 8, SetOptions = 10, GetOptions = 11, ReadRaw = 12;
    private const ushort Buffer = 0x2000, Hook = 0x1000;

    // The control codes.
    private const byte Reset = 0, Eject = 4, SetHook = 5, ResetHook = 6, SetMark = 7, SetInterleave = 10;

    /// <summary>
    ///  The drive describes itself, reads a block without its tags and with them, and refuses a block that the disk
    ///  does not have.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void DriveReadsBlocks(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithDisk(version);

        Call(machine, Status, [3]).Should().Be((0, false));
        Bytes(machine, 4).Should().Equal(0xF8, 0x40, 0x06, 0x00);
        Encoding.ASCII.GetString(Bytes(machine, 21)[5..]).Should().Be("DISK 3.5        ");
        Bytes(machine, 23)[21..].Should().Equal(0x01, 0xC0);

        Call(machine, ReadBlock, [0x07, 0x00, 0x00]).Should().Be((0, false));
        Bytes(machine, 513).Should().Equal([.. Enumerable.Repeat((byte)7, 512), 0x00]);

        // The tags come first: the disk's are all zeros. ROM 00 leaves the number's low byte in its high byte too.
        (byte Error, bool Carry) read = Call(machine, Read, [0x0C, 0x02, 0x08, 0x00, 0x00]);
        if (version == Apple2gsRomVersion.Rom00)
        {
            read.Should().Be((0x2D, true));
        }
        else
        {
            read.Should().Be((0, false));
            Bytes(machine, 525).Should().Equal([.. new byte[12], .. Enumerable.Repeat((byte)8, 512), 0x00]);
        }

        Call(machine, ReadBlock, [0x40, 0x06, 0x00]).Should().Be((0x2D, true));
    }

    /// <summary>
    ///  A hook calls a program's routine before the drive's own, or in its place, until it is reset.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void HooksCallAProgramsRoutine(Apple2gsRomVersion version)
    {
        // Adds 1 to $001100: PHA, LDA, INC, STA, PLA, CLC and RTL.
        Apple2gsMachine machine = MachineWithDisk(version);
        Poke(machine, Hook, [0x48, 0xAF, 0x00, 0x11, 0x00, 0x1A, 0x8F, 0x00, 0x11, 0x00, 0x68, 0x18, 0x6B]);
        Poke(machine, 0x1100, [0]);

        // Before Read Data Field.
        SendControl(machine, SetHook, [0x02, Hook & 0xFF, Hook >> 8, 0x00]).Should().Be((0, false));
        Call(machine, ReadBlock, [0x07, 0x00, 0x00]).Should().Be((0, false));
        machine.Bus.Peek(0x1100).Should().Be(1);
        Bytes(machine, 2).Should().Equal(7, 7);

        // In its place: the block stays as the last read left it.
        SendControl(machine, SetHook, [0x82, Hook & 0xFF, Hook >> 8, 0x00]).Should().Be((0, false));
        Call(machine, ReadBlock, [0x08, 0x00, 0x00]).Should().Be((0, false));
        machine.Bus.Peek(0x1100).Should().Be(2);
        Bytes(machine, 2).Should().Equal(7, 7);

        SendControl(machine, ResetHook, [0x02, 0x00, 0x00, 0x00]).Should().Be((0, false));
        Call(machine, ReadBlock, [0x08, 0x00, 0x00]).Should().Be((0, false));
        machine.Bus.Peek(0x1100).Should().Be(2);
        Bytes(machine, 2).Should().Equal(8, 8);

        SendControl(machine, SetHook, [0x09, 0x00, 0x00, 0x00]).Should().Be((0x30, true));
    }

    /// <summary>
    ///  The control calls check their lists, but for a list that does not fit the marks, whose error is lost, and eject
    ///  the disk.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ControlCallsCheckTheirLists(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithDisk(version);
        byte interleave = version == Apple2gsRomVersion.Rom03 ? (byte)8 : (byte)12;
        SendControl(machine, SetInterleave, [interleave]).Should().Be((0, false));
        SendControl(machine, SetInterleave, [(byte)(interleave + 1)]).Should().Be((0x32, true));
        SendControl(machine, SetInterleave, [0x02, 0x00]).Should().Be((0x22, true));
        SendControl(machine, 0x0B, []).Should().Be((0x21, true));
        SendControl(machine, SetMark, [21, 0xFF]).Should().Be((0, false));
        SendControl(machine, SetMark, [22, 0xFF]).Should().Be((0, false));
        SendControl(machine, Reset, []).Should().Be((0, false));

        machine.Bus.MegaII.Disks.Drive35(drive: 1).Disk.Should().NotBeNull();
        SendControl(machine, Eject, []).Should().Be((0, false));
        machine.Bus.MegaII.Disks.Drive35(drive: 1).Disk.Should().BeNull();
        Call(machine, ReadBlock, [0x07, 0x00, 0x00]).Should().Be((0x2F, true));
    }

    /// <summary>
    ///  ROM 03 gives a drive's choices for a format, as GS/OS asks for them, and takes one.
    /// </summary>
    [TestMethod]
    public void DriveGivesItsFormatOptions()
    {
        Apple2gsMachine machine = MachineWithDisk(Apple2gsRomVersion.Rom03);

        // The list needs 58 bytes for its 56.
        Call(machine, GetOptions, [57, 0]).Should().Be((0x22, true));
        Call(machine, GetOptions, [58, 0]).Should().Be((0, false));
        Bytes(machine, 56).Should().Equal(
            [
                // Three options, all to show, number 12 to recommend, and the disk's own, 4.
                0x03, 0x00, 0x03, 0x00, 0x0C, 0x00, 0x04, 0x00,

                // Each has its number, its link, its flags, its blocks, their size, its interleave and its kilobytes.
                0x0C, 0x00, 0x00, 0x00, 0x05, 0x00, 0x40, 0x06, 0x00, 0x00, 0x00, 0x02, 0x02, 0x00, 0x20, 0x03,
                0x04, 0x00, 0x00, 0x00, 0x05, 0x00, 0x40, 0x06, 0x00, 0x00, 0x00, 0x02, 0x04, 0x00, 0x20, 0x03,
                0x02, 0x00, 0x00, 0x00, 0x05, 0x00, 0x20, 0x03, 0x00, 0x00, 0x00, 0x02, 0x02, 0x00, 0x90, 0x01
            ]);

        // The next format's interleave and sides.
        Option(2).Should().Be((0, false));
        Format().Should().Be((2, 0x00));
        Option(12, 0, 5).Should().Be((0, false));
        Format().Should().Be((5, 0x80));
        Option(12, 0, 9).Should().Be((0x22, true));
        Option(3).Should().Be((0x21, true));
        Option(14).Should().Be((0x21, true));
        Option(2).Should().Be((0, false));
        Option(0).Should().Be((0, false));
        Format().Should().Be((4, 0x80));

        (byte Error, bool Carry) Option(params byte[] list)
        {
            Poke(machine, Buffer, [.. list, 0]);
            return Call(machine, SetOptions, [(byte)(list.Length + 1), 0]);
        }

        (byte Interleave, byte Sides) Format() => (machine.Bus.Peek(0xE1_0F4F), machine.Bus.Peek(0xE1_0F50));
    }

    /// <summary>
    ///  ROM 03 reads whole tracks, and nibbles as they are on the disk, for an extended call.
    /// </summary>
    [TestMethod]
    public void DriveReadsTracksAndNibbles()
    {
        Apple2gsMachine machine = MachineWithDisk(Apple2gsRomVersion.Rom03);
        Call(machine, ReadRaw, [0, 0, 0, 0]).Should().Be((0x01, true));

        // The disk went in after the start, which an extended call hears of once.
        Raw(8, 0, 2, 0, 0, 0x80, 2, 0).Should().Be((0x2E, true));

        // Both sides of track 1, which has blocks 24 to 47, each in its place.
        Raw(8, 0, 2, 0, 0, 0x80, 2, 0).Should().Be((0, false));
        Bytes(machine, 24 * 512).Should().Equal(Enumerable.Range(24 * 512, 24 * 512).Select(at => (byte)(at / 512)));

        // The five nibbles of an address field on track 0, after its mark, and the field's end.
        Raw(13, 0, 0, 0, 0, 0, 7, 0, 2, 0, 0xD5, 0xAA, 0x96).Should().Be((0, false));
        byte[] field = Bytes(machine, 7);
        field[0].Should().Be(0x96);
        field[2].Should().Be(0x96);
        field[5..].Should().Equal(0xDE, 0xAA);

        // The same by the list's sector: 1 finds any address field, and the mark comes back last byte first.
        Raw(8, 0, 0, 0, 1, 0, 12, 0).Should().Be((0, false));
        field = Bytes(machine, 12);
        field[..6].Should().Equal(0x96, 0xAA, 0xD5, 0xAA, 0x96, 0x96);
        field[10..].Should().Equal(0xDE, 0xAA);

        Raw(7).Should().Be((0x22, true));

        // An extended call, with four bytes for the buffer and for the command's own list.
        (byte Error, bool Carry) Raw(params byte[] list)
        {
            const ushort OwnList = 0x1200;
            Poke(machine, OwnList, list);
            Poke(machine, List, [4, 1, Buffer & 0xFF, Buffer >> 8, 0, 0, 0, 0, OwnList & 0xFF, OwnList >> 8, 0, 0]);
            uint entry = 0xC503u + machine.Bus.Peek(0xC5FF);
            return Run(machine, [0x20, (byte)entry, (byte)(entry >> 8), 0x40 | ReadRaw, (byte)(List & 0xFF), (byte)(List >> 8), 0, 0]);
        }
    }

    // A machine at the prompt, with a disk in drive 1 whose blocks are full of their numbers' low bytes.
    private static Apple2gsMachine MachineWithDisk(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        byte[] image = new byte[1600 * 512];
        for (int i = 0; i < image.Length; i++) { image[i] = (byte)(i / 512); }
        machine.Bus.MegaII.Disks.Drive35(drive: 1).Insert(Disk35Disk.Load(image));
        return machine;
    }

    // A SmartPort call to unit 1, with the buffer and what follows it in the list.
    private static (byte Error, bool Carry) Call(Apple2gsMachine machine, byte command, ReadOnlySpan<byte> parameters)
    {
        byte count = command is Read or ReadRaw ? (byte)4 : (byte)3;
        Poke(machine, List, [count, 1, Buffer & 0xFF, Buffer >> 8, .. parameters]);
        uint entry = 0xC503u + machine.Bus.Peek(0xC5FF);
        return Run(machine, [0x20, (byte)entry, (byte)(entry >> 8), command, (byte)(List & 0xFF), (byte)(List >> 8)]);
    }

    private static (byte Error, bool Carry) SendControl(Apple2gsMachine machine, byte code, ReadOnlySpan<byte> list)
    {
        Poke(machine, Buffer, [(byte)list.Length, 0, .. list]);
        return Call(machine, Control, [code]);
    }

    private static byte[] Bytes(Apple2gsMachine machine, int count) =>
        [.. Enumerable.Range(Buffer, count).Select(address => machine.Bus.Peek((uint)address))];
}
