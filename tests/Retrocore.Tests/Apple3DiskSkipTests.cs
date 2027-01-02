// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple3;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Skip disk speed on the Apple III: the transfers of its boot ROM and of SOS take less time and do the same as at
///  Fast.
/// </summary>
[TestClass]
public class Apple3DiskSkipTests
{
    private const byte ReadCommand = 1, WriteCommand = 2;

    // The boot block's loop, and its routine, which has the numbers after it: the buffer's page, the block, and how many
    // blocks are done and left. Then the errors.
    private const ushort Loop = 0xA000, Routine = 0xA003, Numbers = 0xA0F0, Errors = 0xA080, Buffer = 0x2000;

    /// <summary>
    ///  Blocks that the boot ROM reads and writes are as at Fast, in under half the time.
    /// </summary>
    [TestMethod]
    public void TheRomsTransfersTakeLessTime()
    {
        (byte[] Memory, byte[] Disk, ulong Ticks) fast = Run(MediaSpeed.Fast);
        (byte[] Memory, byte[] Disk, ulong Ticks) skip = Run(MediaSpeed.Skip);
        skip.Memory.SequenceEqual(fast.Memory).Should().BeTrue();
        skip.Disk.SequenceEqual(fast.Disk).Should().BeTrue();
        ((double)skip.Ticks / fast.Ticks).Should().BeLessThan(0.5);

        static (byte[] Memory, byte[] Disk, ulong Ticks) Run(MediaSpeed speed)
        {
            byte[] image = Image();
            WozDisk disk = SectorDiskConverter.Convert(image, proDosOrder: true);
            disk.IsWriteProtected = false;
            Apple3DebugTarget target = Started(disk, speed);
            ulong ticks = Transfer(target, speed, ReadCommand, first: 9, step: 7, count: 24);
            byte[] memory = Memory(target, Buffer, 24 * 512);
            for (int i = 0; i < 24; i++)
            {
                memory.AsSpan(i * 512, 512).SequenceEqual(image.AsSpan((9 + (i * 7)) * 512, 512)).Should().BeTrue();
            }

            Memory(target, Errors, 24).Should().AllBeEquivalentTo(expectation: (byte)0);

            // Goes on with the same blocks to other places.
            ticks += Transfer(target, speed, WriteCommand, first: 100, step: 2, count: 16);
            Memory(target, Errors, 16).Should().AllBeEquivalentTo(expectation: (byte)0);
            byte[] written = SectorDiskReader.Read(disk, proDosOrder: true);
            for (int i = 0; i < 32; i++)
            {
                ReadOnlySpan<byte> wanted = i % 2 == 0 ? memory.AsSpan(i * 256, 512) : image.AsSpan((100 + i) * 512, 512);
                written.AsSpan((100 + i) * 512, 512).SequenceEqual(wanted).Should().BeTrue();
            }

            return (memory, written, ticks);
        }
    }

    /// <summary>
    ///  A damaged sector gives the ROM's error, and the next block is read.
    /// </summary>
    /// <param name="field">The field that is damaged, in each sector of a track.</param>
    [TestMethod]
    [DataRow("address")]
    [DataRow("data")]
    public void DamagedSectorsAreStillErrors(string field)
    {
        WozDisk disk = SectorDiskConverter.Convert(Image(), proDosOrder: true);
        Apple2DiskSkipTests.Damage(disk.Track(5 * 4) ?? throw new AssertFailedException("No track."), field);
        Apple3DebugTarget target = Started(disk, MediaSpeed.Skip);
        Transfer(target, MediaSpeed.Skip, ReadCommand, first: 39, step: 9, count: 2);
        Transfer(target, MediaSpeed.Skip, ReadCommand, first: 42, step: 9, count: 2);
        Memory(target, Errors, 2).Should().Equal(0x82, 0x00);
    }

    /// <summary>
    ///  SOS starts sooner, and what it loaded of the interpreter is the same.
    /// </summary>
    [TestMethod]
    public void SosStartsSooner()
    {
        // An interpreter that loops at its start, and is big enough to take some reading.
        byte[] code = new byte[0x5000];
        new Random(17).NextBytes(code);
        ((ReadOnlySpan<byte>)[0x4C, 0x00, 0x20]).CopyTo(code);
        byte[] image = Apple3SdkModules.BuildSosBootDisk(SosBootDiskTests.SdkDirectory, "SKIP", 0x2000, code)
            .Build(proDosOrder: false);

        (byte[] Memory, ulong Ticks) fast = Run(MediaSpeed.Fast);
        (byte[] Memory, ulong Ticks) skip = Run(MediaSpeed.Skip);
        skip.Memory.SequenceEqual(code).Should().BeTrue();
        fast.Memory.SequenceEqual(code).Should().BeTrue();
        ((double)skip.Ticks / fast.Ticks).Should().BeLessThan(0.7);

        (byte[] Memory, ulong Ticks) Run(MediaSpeed speed)
        {
            Apple3Machine machine = Apple3MachineTests.Machine();
            machine.Drives[0].Insert(SectorDiskConverter.Convert(image, proDosOrder: false), "sdk", "DSK");
            Apple3DebugTarget target = new(machine);
            ulong ticks = RunUntil(target, speed, () => target.ProgramCounter == 0x2000
                && machine.Bus.Peek(0x2000) == 0x4C
                && machine.Bus.Peek(0x2002) == 0x20);

            return (Memory(target, 0x2000, code.Length), ticks);
        }
    }

    // A disk whose blocks are all different, and whose boot block waits.
    private static byte[] Image()
    {
        byte[] image = new byte[280 * 512];
        new Random(13).NextBytes(image);

        // JMP Loop. Routine: LDA #0, STA IBBUFP, LDA the page, STA IBBUFP+1, LDA the block, LDX #0, JSR BLOCKIO, LDX those
        // done, STA Errors,X, INC those done, INC the page twice, LDA the block, CLC, ADC #step, STA, DEC those left, BNE
        // and JMP Loop.
        ((ReadOnlySpan<byte>)
        [
            0x4C, 0x00, 0xA0,
            0xA9, 0x00, 0x85, 0x85, 0xAD, 0xF0, 0xA0, 0x85, 0x86, 0xAD, 0xF1, 0xA0, 0xA2, 0x00, 0x20, 0x79, 0xF4,
            0xAE, 0xF2, 0xA0, 0x9D, 0x80, 0xA0, 0xEE, 0xF2, 0xA0, 0xEE, 0xF0, 0xA0, 0xEE, 0xF0, 0xA0,
            0xAD, 0xF1, 0xA0, 0x18, 0x6D, 0xF4, 0xA0, 0x8D, 0xF1, 0xA0, 0xCE, 0xF3, 0xA0, 0xD0, 0xD1,
            0x4C, 0x00, 0xA0
        ]).CopyTo(image);

        return image;
    }

    // A machine that has run the boot block.
    private static Apple3DebugTarget Started(WozDisk disk, MediaSpeed speed)
    {
        Apple3Machine machine = Apple3MachineTests.Machine();
        machine.Drives[0].Insert(disk, "DISK", "PO");
        Apple3DebugTarget target = new(machine);
        RunUntil(target, speed, () => target.ProgramCounter == Loop);

        // The ROM keeps the motor on for a second.
        target.RunCycles(3_000_000);
        return target;
    }

    private static ulong Transfer(Apple3DebugTarget target, MediaSpeed speed, byte command, byte first, byte step, byte count)
    {
        Apple3Machine machine = target.Machine;
        while (!target.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Bus.Write(0x87, command);
        byte[] numbers = [Buffer >> 8, first, 0, count, step];
        for (int i = 0; i < numbers.Length; i++) { machine.Bus.Write((ushort)(Numbers + i), numbers[i]); }

        ProcessorRegisters registers = machine.Processor.Registers;
        registers.ProgramCounter = Routine;
        machine.Processor.Registers = registers;
        return RunUntil(target, speed, () => target.ProgramCounter == Loop);
    }

    // The time in batches of the size that the hosts run.
    private static ulong RunUntil(Apple3DebugTarget target, MediaSpeed speed, Func<bool> done)
    {
        MediaSpeedPolicy policy = new(target);
        policy.Apply((Tape: null, Disk: speed));
        ulong start = target.MachineTicks;
        int skips = 0;
        for (int batch = 0; batch == 0 || !done(); batch++)
        {
            batch.Should().BeLessThan(400_000, "the program ends");
            if (policy.RunCycles(256) is { } drive)
            {
                skips++;
                drive.Should().BeSameAs(target.Machine.Drives[0]);
            }
        }

        skips.Should().Be(speed == MediaSpeed.Skip ? 1 : 0, "a run of sectors is reported once");
        return target.MachineTicks - start;
    }

    private static byte[] Memory(Apple3DebugTarget target, ushort address, int count) =>
        [.. Enumerable.Range(address, count).Select(at => target.Machine.Bus.Peek((ushort)at))];
}
