// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  CorComp's and Myarc's disk controller cards (<see cref="Ti99CorCompController"/> and
///  <see cref="Ti99MyarcController"/>): their registers, ROM banks, RAM, CRU bits and switches, with made-up DSR ROMs
///  whose bytes are their bank's number. <see cref="Ti99RomTests"/> runs the cards' own.
/// </summary>
[TestClass]
public class Ti99DoubleDensityControllerTests
{
    // The cards' first CRU bit address (>1100 / 2).
    private const ushort Bit = Ti99FloppyCard.CruAddress >> 1;

    private static byte[] Rom(int bankSize) =>
        [.. Enumerable.Repeat((byte)1, bankSize), .. Enumerable.Repeat((byte)2, bankSize)];

    // The cards paged in, with a double-sided double-density disk in drive 1, whose sector n's bytes are n + their offset.
    private static Ti99CorCompController CorComp(int drives = Ti99CorCompController.MaximumDrives)
    {
        Ti99CorCompController card = new(Rom(0x2000), drives);
        card.Insert(0, Disk(18));
        card.WriteCru(Bit, value: true);
        return card;
    }

    private static Ti99MyarcController Myarc()
    {
        Ti99MyarcController card = new(Rom(0x1000));
        card.Insert(0, Disk(16));
        card.PowerOn();
        card.WriteCru(Bit, value: true);
        return card;
    }

    private static FloppyDisk Disk(int sectorsPerTrack)
    {
        byte[] image = new byte[2 * Ti99DiskFormat.Tracks * sectorsPerTrack * Ti99DiskFormat.SectorSize];
        for (int i = 0; i < image.Length; i++) { image[i] = (byte)((i / Ti99DiskFormat.SectorSize) + i); }
        return Ti99DiskFormat.Read(image);
    }

    /// <summary>
    ///  CorComp's registers are where TI's are, without the inversion; output 11 switches the ROM's banks, and the second
    ///  has 128 bytes of RAM at its start that keep D0-D3 only.
    /// </summary>
    [TestMethod]
    public void CorCompsMemory()
    {
        Ti99CorCompController card = CorComp();
        card.ReadMemory(0x4000).Should().Be(1);
        card.WriteMemory(0x5FFA, 0x0A);
        card.Controller.Track.Should().Be(0x0A);
        card.ReadMemory(0x5FF2).Should().Be(0x0A);
        card.KindAt(0x4000).Should().Be(MemoryKind.Rom);
        card.KindAt(0x5FF2).Should().Be(MemoryKind.Io);
        card.WriteMemory(0x4000, 0x55);
        card.ReadMemory(0x4000).Should().Be(1, "the first bank has no RAM");

        card.WriteCru(Bit + 11, value: true);
        card.IsSecondBank.Should().BeTrue();
        card.ReadMemory(0x4000).Should().Be(0);
        card.WriteMemory(0x4000, 0xA5);
        card.WriteMemory(0x407F, 0xFF);
        card.WriteMemory(0x4080, 0xFF);
        card.ReadMemory(0x4000).Should().Be(0xA0);
        card.ReadMemory(0x407F).Should().Be(0xF0);
        card.ReadMemory(0x4080).Should().Be(2);
        card.ReadMemory(0x5FEF).Should().Be(2);
        card.ReadMemory(0x5FF2).Should().Be(0x0A, "the registers are in both banks");
        card.KindAt(0x407F).Should().Be(MemoryKind.Ram);
        card.KindAt(0x4080).Should().Be(MemoryKind.Rom);

        card.WriteCru(Bit, value: false);
        card.ReadMemory(0x4000).Should().BeNull();
        card.KindAt(0x4000).Should().NotBe(MemoryKind.Ram);
    }

    /// <summary>
    ///  CorComp's CRU bits: drives 1-3 at 4-6 and 4 at 8, the side at 7, 1 for single density at 10, the motors at input
    ///  9, and the switches at 17-24, whose last two also answer at 15 and 14.
    /// </summary>
    [TestMethod]
    public void CorCompsCruBits()
    {
        Ti99CorCompController card = CorComp();
        int[] selects = [4, 5, 6, 8];
        for (int drive = 0; drive < selects.Length; drive++)
        {
            card.WriteCru((ushort)(Bit + selects[drive]), value: true);
            card.Controller.SelectedDrive.Should().Be(drive);
            card.WriteCru((ushort)(Bit + selects[drive]), value: false);
        }

        card.Controller.SelectedDrive.Should().Be(-1);
        card.WriteCru(Bit + 7, value: true);
        card.Controller.Side.Should().Be(1);
        card.Controller.DoubleDensity.Should().BeTrue();
        card.WriteCru(Bit + 10, value: true);
        card.Controller.DoubleDensity.Should().BeFalse();

        card.ReadCru(Bit + 9).Should().BeTrue();
        card.WriteCru(Bit + 1, value: true);
        card.ReadCru(Bit + 9).Should().BeFalse("the strobe starts the motors");

        // As shipped, each drive's low bit is 0 and its high bit 1, for 10 ms.
        new[] { 18, 21, 20, 19 }.Should().OnlyContain(input => card.ReadCru((ushort)(Bit + input)) == false);
        new[] { 22, 23, 24, 17 }.Should().OnlyContain(input => card.ReadCru((ushort)(Bit + input)) == true);

        // Switch n's input, from the ROM's reading of each drive's pair.
        int[] inputs = [18, 22, 21, 23, 20, 24, 19, 17];
        for (int index = 0; index < inputs.Length; index++)
        {
            card.Switches = (byte)(1 << index);
            for (int input = 17; input <= 24; input++)
            {
                card.ReadCru((ushort)(Bit + input)).Should().Be(input == inputs[index], $"switch {index + 1}, input {input}");
            }

            card.ReadCru(Bit + 15).Should().Be(inputs[index] == 23);
            card.ReadCru(Bit + 14).Should().Be(inputs[index] == 24);
        }

        card.ReadCru(Bit + 16).Should().BeNull();
    }

    /// <summary>
    ///  CorComp's step rates are the manual's 3, 6, 10 and 15 ms, and Myarc's the WD1770's 6, 12, 20 and 30.
    /// </summary>
    /// <param name="myarc">Whether it is Myarc's card.</param>
    /// <param name="rate">The Seek command's rate bits.</param>
    /// <param name="milliseconds">The time for a step.</param>
    [TestMethod]
    [DataRow(false, 0, 3)]
    [DataRow(false, 1, 6)]
    [DataRow(false, 2, 10)]
    [DataRow(false, 3, 15)]
    [DataRow(true, 0, 6)]
    [DataRow(true, 1, 12)]
    [DataRow(true, 2, 20)]
    [DataRow(true, 3, 30)]
    public void TheStepRates(bool myarc, int rate, int milliseconds)
    {
        Ti99FloppyCard card = myarc ? Myarc() : CorComp();
        int command = myarc ? 0x5F01 : 0x5FF8;
        int track = myarc ? 0x5F03 : 0x5FFA;
        int data = myarc ? 0x5F07 : 0x5FFE;
        card.WriteCru(Bit + 4, value: true);
        if (!myarc) { card.WriteCru(Bit + 1, value: true); }

        // Seeks of 10 and of 30 tracks, with the head loaded or the spin-up left out, differ by 20 steps.
        long Seek(byte to)
        {
            card.WriteMemory((ushort)track, 0);
            card.WriteMemory((ushort)data, to);
            card.WriteMemory((ushort)command, (byte)(0x18 | rate));
            long clocks = 0;
            for (; !card.Controller.InterruptRequest; clocks += 30) { card.Advance(30); }
            return clocks;
        }

        long steps = -Seek(10) + Seek(30);
        double each = steps / 20.0 / (3 * Ti99FloppyCard.ControllerHz / 1000);
        each.Should().BeApproximately(milliseconds, 0.05);
    }

    /// <summary>
    ///  Myarc's card has its ROM's banks at <c>&gt;4000</c>, RAM at <c>&gt;5000</c> and the WD1770 at the odd bytes from
    ///  <c>&gt;5F00</c>, repeating; CRU output 3 switches the bank with the density.
    /// </summary>
    [TestMethod]
    public void MyarcsMemory()
    {
        Ti99MyarcController card = Myarc();
        card.ReadMemory(0x4000).Should().Be(1);
        card.ReadMemory(0x4FFF).Should().Be(1);
        card.Controller.DoubleDensity.Should().BeTrue();
        card.WriteCru(Bit + 3, value: true);
        card.IsSecondBank.Should().BeTrue();
        card.ReadMemory(0x4000).Should().Be(2);
        card.Controller.DoubleDensity.Should().BeFalse();

        card.WriteMemory(0x5000, 0x12);
        card.WriteMemory(0x57FF, 0x34);
        card.WriteMemory(0x4000, 0x56);
        card.ReadMemory(0x5000).Should().Be(0x12);
        card.ReadMemory(0x57FF).Should().Be(0x34);
        card.ReadMemory(0x4000).Should().Be(2);
        card.ReadMemory(0x5800).Should().BeNull();
        card.KindAt(0x5000).Should().Be(MemoryKind.Ram);
        card.KindAt(0x4FFF).Should().Be(MemoryKind.Rom);

        card.WriteMemory(0x5F05, 0x07);
        card.Controller.Sector.Should().Be(0x07);
        card.ReadMemory(0x5F05).Should().Be(0x07);
        card.ReadMemory(0x5FFD).Should().Be(0x07, "the registers repeat every eight bytes");
        card.ReadMemory(0x5F04).Should().BeNull("the 1770 answers odd bytes");
        card.KindAt(0x5F05).Should().Be(MemoryKind.Io);

        card.WriteCru(Bit, value: false);
        card.ReadMemory(0x5000).Should().BeNull();
        card.ReadMemory(0x5F05).Should().BeNull();
    }

    /// <summary>
    ///  Myarc's CRU bits: the side at 2, the drives at 4-7, INTRQ and DRQ at inputs 0 and 1, the check after a write at 2
    ///  and the drives' switches at 7-4.
    /// </summary>
    [TestMethod]
    public void MyarcsCruBits()
    {
        Ti99MyarcController card = Myarc();
        for (int drive = 0; drive < 4; drive++)
        {
            card.WriteCru((ushort)(Bit + 4 + drive), value: true);
            card.Controller.SelectedDrive.Should().Be(drive);
            card.WriteCru((ushort)(Bit + 4 + drive), value: false);
            card.Switches = (byte)(1 << drive);
            for (int input = 4; input < 8; input++)
            {
                card.ReadCru((ushort)(Bit + input)).Should().Be(input == 7 - drive);
            }
        }

        card.Controller.SelectedDrive.Should().Be(-1);
        card.WriteCru(Bit + 2, value: true);
        card.Controller.Side.Should().Be(1);
        card.ReadCru(Bit + 2).Should().BeTrue();
        card.ReadCru(Bit).Should().Be(card.Controller.InterruptRequest);
        card.ReadCru(Bit + 1).Should().BeFalse();
        card.ReadCru(Bit + 8).Should().BeNull();
    }

    /// <summary>
    ///  Each card reads a double-density sector: CorComp's with the wait, as TI's, and Myarc's by polling DRQ on the CRU,
    ///  without holding the processor.
    /// </summary>
    [TestMethod]
    public void TheyReadDoubleDensitySectors()
    {
        Ti99CorCompController corComp = CorComp();
        corComp.WriteCru(Bit + 4, value: true);
        corComp.WriteCru(Bit + 1, value: true);
        corComp.WriteMemory(0x5FFC, 17);
        corComp.WriteMemory(0x5FF8, 0x88);
        corComp.WriteCru(Bit + 2, value: true);
        byte[] data = new byte[Ti99DiskFormat.SectorSize];
        for (int i = 0; i < data.Length; i++)
        {
            data[i] = corComp.ReadMemory(0x5FF6) ?? throw new AssertFailedException("Nothing answered.");
        }

        data.Should().Equal(Disk(18).Track(0, 0)[17].Data.ToArray());
        corComp.TakeReadyClocks().Should().BeGreaterThan(254L * 32 * 3, "a byte comes each 32 µs");

        Ti99MyarcController myarc = Myarc();
        myarc.WriteCru(Bit + 4, value: true);
        myarc.WriteMemory(0x5F05, 15);
        myarc.WriteMemory(0x5F01, 0x88);
        myarc.MotorOn.Should().BeTrue("the 1770 runs the motors");
        for (int i = 0; i < data.Length; i++)
        {
            while (myarc.ReadCru(Bit + 1) == false)
            {
                myarc.ReadCru(Bit).Should().BeFalse("the sector isn't over");
                myarc.Advance(3);
            }

            data[i] = myarc.ReadMemory(0x5F07) ?? throw new AssertFailedException("Nothing answered.");
        }

        data.Should().Equal(Disk(16).Track(0, 0)[15].Data.ToArray());
        myarc.Advance(3_000);
        myarc.ReadCru(Bit).Should().BeTrue("the sector is over");
        myarc.TakeReadyClocks().Should().Be(0);
    }

    /// <summary>
    ///  The memory view changes a selected card's RAM, and not its ROM or registers.
    /// </summary>
    [TestMethod]
    public void TheMemoryViewChangesTheRam()
    {
        Ti99MyarcController card = Myarc();
        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size]));
        machine.Attach(new Ti99ExpansionBox(card));
        IMemoryInspection memory = machine;
        card.WriteCru(Bit, value: true);

        memory.CanPoke(0x5000).Should().BeTrue();
        memory.Poke(0x5000, 0x5A);
        card.ReadMemory(0x5000).Should().Be(0x5A);
        memory.KindAt(0x5000).Should().Be(MemoryKind.Ram);
        memory.CanPoke(0x4000).Should().BeFalse();
        memory.CanPoke(0x5F05).Should().BeFalse();
        card.WriteCru(Bit, value: false);
        memory.CanPoke(0x5000).Should().BeFalse();
    }

    /// <summary>
    ///  A reset turns off the outputs and clears the RAM; a ROM of the wrong size, or too many drives, is refused.
    /// </summary>
    [TestMethod]
    public void ResetAndWrongParts()
    {
        Ti99CorCompController corComp = CorComp(drives: 2);
        corComp.Drives.Should().HaveCount(2);
        corComp.WriteCru(Bit + 11, value: true);
        corComp.WriteMemory(0x4000, 0xF0);
        corComp.PowerOn();
        corComp.Outputs.Should().Be(0);
        corComp.WriteCru(Bit, value: true);
        corComp.WriteCru(Bit + 11, value: true);
        corComp.ReadMemory(0x4000).Should().Be(0);

        Ti99MyarcController myarc = Myarc();
        myarc.WriteCru(Bit + 3, value: true);
        myarc.WriteMemory(0x5000, 0xFF);
        myarc.PowerOn();
        myarc.Outputs.Should().Be(0);
        myarc.WriteCru(Bit, value: true);
        myarc.ReadMemory(0x5000).Should().Be(0);

        Action[] refused =
        [
            () => _ = new Ti99CorCompController(new byte[0x2000]),
            () => _ = new Ti99MyarcController(new byte[0x1000]),
            () => _ = new Ti99MyarcController(new byte[0x2000], connectedDrives: 5)
        ];

        foreach (Action action in refused) { action.Should().Throw<ArgumentException>(); }
    }
}
