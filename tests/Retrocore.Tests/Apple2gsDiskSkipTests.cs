// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Skip disk speed on the Apple IIgs: its firmware's transfers of 3.5-inch and 5.25-inch disks take less time and
///  do the same as at Fast.
/// </summary>
[TestClass]
public class Apple2gsDiskSkipTests
{
    private const byte ReadBlock = 1, WriteBlock = 2;

    // The program's list for SmartPort, its count of calls done and to do, and the errors they gave.
    private const ushort Code = 0x1000, List = 0x1100, Done = 0x1107, ToDo = 0x1108, Errors = 0x1200, Buffer = 0x2000;

    /// <summary>
    ///  Blocks from all over a 3.5-inch disk come into memory as at Fast, in under half the time, and the client hears
    ///  of it once.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void BlocksAreReadSooner(Apple2gsRomVersion version)
    {
        (Apple2gsDebugTarget Target, ulong Ticks) fast = Run(MediaSpeed.Fast);
        (Apple2gsDebugTarget Target, ulong Ticks) skip = Run(MediaSpeed.Skip);
        Memory(fast.Target, Errors, 32).Should().AllBeEquivalentTo(expectation: (byte)0);
        byte[] data = Memory(skip.Target, Buffer, 0x4000);
        data.SequenceEqual(Memory(fast.Target, Buffer, 0x4000)).Should().BeTrue();
        Disk35Disk disk = (Disk35Disk)Medium(skip.Target);
        byte[] block = new byte[512];
        for (int i = 0; i < 32; i++)
        {
            disk.ReadBlock((uint)(20 + (i * 41)), block);
            data.AsSpan(i * 512, 512).SequenceEqual(block).Should().BeTrue();
        }

        Memory(skip.Target, Errors, 32).Should().AllBeEquivalentTo(expectation: (byte)0);
        ((double)skip.Ticks / fast.Ticks).Should().BeLessThan(0.5);

        (Apple2gsDebugTarget Target, ulong Ticks) Run(MediaSpeed speed)
        {
            Apple2gsDebugTarget target = Target(version, MacDiskSkipTests.Disk(800, isRecorded: false));
            ulong ticks = Transfer(target, speed, ReadBlock, first: 20, step: 41, count: 32);
            return (target, ticks);
        }
    }

    /// <summary>
    ///  A sector whose address or data is damaged gives the same error as at Fast, and the sectors after it are read.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="field">The field that is damaged, in each sector of a track.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00, "address")]
    [DataRow(Apple2gsRomVersion.Rom00, "data")]
    [DataRow(Apple2gsRomVersion.Rom01, "address")]
    [DataRow(Apple2gsRomVersion.Rom01, "data")]
    [DataRow(Apple2gsRomVersion.Rom03, "address")]
    [DataRow(Apple2gsRomVersion.Rom03, "data")]
    public void DamagedSectorsAreStillErrors(Apple2gsRomVersion version, string field)
    {
        byte[][] errors = [.. new[] { MediaSpeed.Fast, MediaSpeed.Skip }.Select(speed =>
        {
            RecordedDisk35 disk = (RecordedDisk35)MacDiskSkipTests.Disk(800, isRecorded: true);
            MacDiskSkipTests.Damage(disk, track: 3, side: 0, field);
            Apple2gsDebugTarget target = Target(version, disk);

            // Track 2's last block, track 3's first two, and one on its other side.
            Transfer(target, speed, ReadBlock, first: 71, step: 1, count: 3);
            byte[] first = Memory(target, Errors, 3);
            Transfer(target, speed, ReadBlock, first: 84, step: 1, count: 1);
            return (byte[])[.. first, .. Memory(target, Errors, 1)];
        })];

        errors[1].Should().Equal(errors[0]);
        errors[1][0].Should().Be(0);
        errors[1][1].Should().NotBe(0);
        errors[1][2].Should().NotBe(0);
        errors[1][3].Should().Be(0);
    }

    /// <summary>
    ///  A program that has changed the mark of the address fields still gets the sector that has its mark, when the track
    ///  has an ordinary one by the same number too.
    /// </summary>
    [TestMethod]
    public void AProgramsOwnMarksAreRead()
    {
        RecordedDisk35 disk = (RecordedDisk35)MacDiskSkipTests.Disk(800, isRecorded: true);
        DiskTrack cells = disk.Track(track: 3, side: 0)?.Cells ?? throw new AssertFailedException("No track.");

        // Every mark ends in $97, but for sector 6's, whose field becomes a copy of sector 0's.
        List<int> fields = [];
        uint window = 0;
        for (int i = 0; i < cells.BitCount; i++)
        {
            window = ((window << 1) | (cells.ReadBit(i) ? 1u : 0)) & 0xFF_FFFF;
            if (window == 0xD5AA96) { fields.Add(i + 1); }
        }

        int real = fields.First(at => Nibble(at + 8) == SectorDiskConverter.Gcr[0]);
        int other = fields.First(at => Nibble(at + 8) == SectorDiskConverter.Gcr[6]);
        for (int bit = 0; bit < 40; bit++) { cells.WriteBit(other + bit, cells.ReadBit(real + bit)); }
        foreach (int field in fields.Where(at => at != other)) { SetNibble(field - 8, 0x97); }

        Apple2gsDebugTarget target = Target(Apple2gsRomVersion.Rom01, disk);

        // The firmware's variable has the mark's last byte first.
        target.Machine.Bus.Peek(0xE1_0F69).Should().Be(0x96);
        target.Machine.Bus.Poke(0xE1_0F69, 0x97);
        Transfer(target, MediaSpeed.Skip, ReadBlock, first: 72, step: 1, count: 1);
        Memory(target, Errors, 1)[0].Should().Be(0);
        byte[] block = new byte[512];
        ((Disk35Disk)MacDiskSkipTests.Disk(800, isRecorded: false)).ReadBlock(72, block);
        Memory(target, Buffer, 512).SequenceEqual(block).Should().BeTrue();

        byte Nibble(int at)
        {
            int value = 0;
            for (int bit = 0; bit < 8; bit++) { value = (value << 1) | (cells.ReadBit(at + bit) ? 1 : 0); }
            return (byte)value;
        }

        void SetNibble(int at, byte value)
        {
            for (int bit = 0; bit < 8; bit++) { cells.WriteBit(at + bit, (value & (0x80 >> bit)) != 0); }
        }
    }

    /// <summary>
    ///  Blocks written in Skip are on the disk as at Fast, those beside them stay, and they are written sooner.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="isRecorded">Whether the disk has tracks of cells.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00, false)]
    [DataRow(Apple2gsRomVersion.Rom01, false)]
    [DataRow(Apple2gsRomVersion.Rom01, true)]
    [DataRow(Apple2gsRomVersion.Rom03, false)]
    public void WritesReachTheDisk(Apple2gsRomVersion version, bool isRecorded)
    {
        ulong[] ticks = [.. new[] { MediaSpeed.Fast, MediaSpeed.Skip }.Select(speed =>
        {
            Apple2gsDebugTarget target = Target(version, MacDiskSkipTests.Disk(800, isRecorded));
            byte[] data = new byte[0x2000];
            new Random(11).NextBytes(data);
            for (int i = 0; i < data.Length; i++) { target.Machine.Bus.Poke(Buffer + (uint)i, data[i]); }
            ulong ticks = Transfer(target, speed, WriteBlock, first: 100, step: 2, count: 16);
            Memory(target, Errors, 16).Should().AllBeEquivalentTo(expectation: (byte)0);

            // What lies between them comes after each.
            Transfer(target, speed, ReadBlock, first: 100, step: 1, count: 32);
            Memory(target, Errors, 32).Should().AllBeEquivalentTo(expectation: (byte)0);
            byte[] read = Memory(target, Buffer, 0x4000);
            Disk35Disk original = (Disk35Disk)MacDiskSkipTests.Disk(800, isRecorded: false);
            byte[] block = new byte[512];
            for (int i = 0; i < 16; i++)
            {
                read.AsSpan(i * 1024, 512).SequenceEqual(data.AsSpan(i * 512, 512)).Should().BeTrue();
                original.ReadBlock((uint)(101 + (i * 2)), block);
                read.AsSpan((i * 1024) + 512, 512).SequenceEqual(block).Should().BeTrue();
            }

            return ticks;
        })];

        ((double)ticks[1] / ticks[0]).Should().BeLessThan(0.7);
    }

    /// <summary>
    ///  The firmware formats a 3.5-inch disk, writes a block on it and reads it back.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void FirmwareFormatsADisk(Apple2gsRomVersion version)
    {
        byte[] image = Apple2gsDiskTests.FormattingProgram();
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.Bus.MegaII.Disks.Drive35(drive: 1).Insert(Disk35Disk.Load(image));
        Apple2gsDebugTarget target = new(machine, version);

        // The format itself has little to shorten for longer than a run lasts, so what follows it is another.
        RunUntil(
            target,
            MediaSpeed.Skip,
            () => machine.Screen().Contains(new string('G', 40), StringComparison.Ordinal),
            runs: 2);

        Disk35Disk disk = (Disk35Disk)Medium(target);
        byte[] block = new byte[512];
        disk.ReadBlock(5, block);
        block.AsSpan(0, 256).SequenceEqual(image.AsSpan(256, 256)).Should().BeTrue();
        foreach (uint formatted in (uint[])[0, 4, 6, 800, 1599])
        {
            disk.ReadBlock(formatted, block);
            block.Should().AllBeEquivalentTo(expectation: (byte)0);
        }
    }

    /// <summary>
    ///  Each ROM starts a 5.25-inch disk sooner, with the same sectors in memory.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void A525DiskStartsSooner(Apple2gsRomVersion version)
    {
        // The first byte is how many of the track's sectors to read, and the program fills the screen's first line.
        // The ROM gives up after 255 fields that it has no use for, so it can't read many sectors this way.
        byte[] image = new byte[35 * 16 * 256];
        new Random(5).NextBytes(image);
        ((ReadOnlySpan<byte>)[0x06, 0xA2, 0x27, 0xA9, 0xC7, 0x9D, 0x00, 0x04, 0xCA, 0x10, 0xFA, 0x4C, 0x0B, 0x08])
            .CopyTo(image);

        (Apple2gsDebugTarget Target, ulong Ticks) fast = Run(MediaSpeed.Fast);
        (Apple2gsDebugTarget Target, ulong Ticks) skip = Run(MediaSpeed.Skip);
        Memory(skip.Target, 0x0800, 0x0600).SequenceEqual(Memory(fast.Target, 0x0800, 0x0600)).Should().BeTrue();
        ((double)skip.Ticks / fast.Ticks).Should().BeLessThan(0.5);

        (Apple2gsDebugTarget Target, ulong Ticks) Run(MediaSpeed speed)
        {
            Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
            Apple2gsDebugTarget target = new(machine, version);
            machine.Bus.MegaII.Disks.Mount525(drive: 1, SectorDiskConverter.Convert(image, proDosOrder: false));
            RunUntil(target, speed, () => target.Devices.Installed.Any(device => device is DiskPort525Drive
                && device.Activity != DeviceActivity.Idle));

            ulong ticks = RunUntil(
                target,
                speed,
                () => machine.Screen().Contains(new string('G', 40), StringComparison.Ordinal));

            return (target, ticks);
        }
    }

    // A machine at AppleSoft's prompt with a disk in drive 1.
    private static Apple2gsDebugTarget Target(Apple2gsRomVersion version, IMedium disk)
    {
        Apple2gsMachine machine = Apple2gsSlotFirmwareTests.Applesoft(version);
        ((IMediumSlot)((IMachine)machine).Devices.First(device => device is DiskPort35Drive)).Mount(disk, "DISK", "PO");
        return new(machine, version);
    }

    private static IMedium Medium(Apple2gsDebugTarget target) =>
        ((IMediumSlot)target.Devices.Installed.First(device => device is DiskPort35Drive)).Medium
            ?? throw new AssertFailedException("No disk.");

    // Calls SmartPort for blocks, whose data follow each other in the buffer, and gets the time it took.
    private static ulong Transfer(
        Apple2gsDebugTarget target,
        MediaSpeed speed,
        byte command,
        int first,
        byte step,
        byte count)
    {
        Apple2gsMachine machine = target.Machine;
        uint entry = 0xC503u + machine.Bus.Peek(0xC5FF);

        // JSR entry, its command and list; LDX Done, STA Errors,X, INC Done; INC List+3, twice; LDA List+4, CLC, ADC #step,
        // STA List+4, BCC, INC List+5; DEC ToDo, BNE, and JMP to itself.
        byte[] code =
        [
            0x20, (byte)entry, (byte)(entry >> 8), command, 0x00, 0x11,
            0xAE, 0x07, 0x11, 0x9D, 0x00, 0x12, 0xEE, 0x07, 0x11,
            0xEE, 0x03, 0x11, 0xEE, 0x03, 0x11,
            0xAD, 0x04, 0x11, 0x18, 0x69, step, 0x8D, 0x04, 0x11, 0x90, 0x03, 0xEE, 0x05, 0x11,
            0xCE, 0x08, 0x11, 0xD0, 0xD8,
            0x4C, 0x28, 0x10
        ];

        Apple2gsSlotFirmwareTests.Poke(machine, Code, code);
        Apple2gsSlotFirmwareTests.Poke(
            machine,
            List,
            [3, 1, Buffer & 0xFF, Buffer >> 8, (byte)first, (byte)(first >> 8), 0, 0, count]);

        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = new(
            Accumulator: 0,
            X: 0,
            Y: 0,
            StackPointer: 0x01FF,
            DirectPage: 0,
            DataBank: 0,
            ProgramBank: 0,
            ProgramCounter: Code,
            Status: 0x34,
            Emulation: true);

        return RunUntil(target, speed, () => machine.Bus.Peek(ToDo) == 0);
    }

    private static ulong RunUntil(Apple2gsDebugTarget target, MediaSpeed speed, Func<bool> done, int runs = 1)
    {
        MediaSpeedPolicy policy = new(target);
        policy.Apply((Tape: null, Disk: speed));
        ulong start = target.MachineTicks;
        int skips = 0;
        for (int batch = 0; !done(); batch++)
        {
            batch.Should().BeLessThan(40_000, "the program ends");
            if (policy.RunCycles(4096) is { } drive)
            {
                skips++;
                drive.Should().BeAssignableTo<IDiskDrive>();
            }
        }

        skips.Should().BeLessThanOrEqualTo(speed == MediaSpeed.Skip ? runs : 0, "a run of transfers is reported once");
        return target.MachineTicks - start;
    }

    private static byte[] Memory(Apple2gsDebugTarget target, uint address, int count) =>
        [.. Enumerable.Range(0, count).Select(i => target.Machine.Bus.Peek(address + (uint)i))];
}
