// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Chips;
using Retrocore.Media.Atari;

namespace Retrocore.Tests;

/// <summary>
///  An idle 810 or 1050 sleeps instead of running its firmware's idle loop, and is found exactly where it would have been
///  running every cycle. A drive followed instruction by instruction never sleeps, so it's the one compared with.
/// </summary>
[TestClass]
public class AtariDriveIdleTests
{
    /// <summary>
    ///  Two drives given the same serial lines, disks and write protection at the same cycles, one free to sleep and one
    ///  not, are in the same state whenever they're looked at.
    /// </summary>
    /// <param name="is1050">Whether they're 1050s.</param>
    /// <param name="revision">Their firmware's revision, for a 1050.</param>
    /// <param name="seed">Chooses what happens and when.</param>
    [TestMethod]
    [DataRow(false, 'C', 1)]
    [DataRow(false, 'C', 2)]
    [DataRow(true, 'H', 3)]
    [DataRow(true, 'J', 4)]
    [DataRow(true, 'K', 5)]
    [DataRow(true, 'L', 6)]
    public void ASleepingDriveKeepsUp(bool is1050, char revision, int seed)
    {
        AtariDiskDrive sleeping = Drive(is1050, revision);
        AtariDiskDrive stepped = Drive(is1050, revision);
        Follow(stepped);
        Random random = new(seed);
        long slept = 0;
        long low = 0;
        long differences = 0;
        int starts = 0;
        int stops = 0;
        long cycles = 0;
        bool data = true;
        bool command = false;
        bool motor = false;
        for (int step = 0; step < 400; step++)
        {
            if (step % 50 == 10) { SendReadCommand(); }
            if (step % 100 == 60) { Rest(); }
            switch (random.Next(8))
            {
                case 0:
                case 1:
                    data = !data;
                    break;
                case 2:
                    command = true;
                    break;
                case 3 when random.Next(8) == 0:
                    bool enhanced = is1050 && random.Next(2) == 0;
                    sleeping.Insert(AtariDisk.Create(enhanced ? 1040 : 720));
                    stepped.Insert(AtariDisk.Create(enhanced ? 1040 : 720));
                    break;
                case 4 when random.Next(8) == 0:
                    sleeping.Eject();
                    stepped.Eject();
                    break;
                case 5 when sleeping.Disk is { } first && stepped.Disk is { } second:
                    first.IsWriteProtected = !first.IsWriteProtected;
                    second.IsWriteProtected = first.IsWriteProtected;
                    break;
                default:
                    command = false;
                    break;
            }

            // Sometimes the line changes for a cycle or three and back, which may fall within an instruction.
            if (random.Next(4) == 0)
            {
                Set(sleeping, !data, command);
                Set(stepped, !data, command);
                Run(random.Next(1, 4));
            }

            // Mostly less than a turn or a few turns of the loop, sometimes far more.
            int length = random.Next(20) == 0 ? random.Next(1_000_000) : random.Next(random.Next(2) == 0 ? 60 : 20_000);
            Set(sleeping, data, command);
            Set(stepped, data, command);
            Run(length);
            if (stepped.Head.Motor != motor)
            {
                motor = !motor;
                (starts, stops) = motor ? (starts + 1, stops) : (starts, stops + 1);
            }

            IsAsleep(stepped).Should().BeFalse();
            StateOf(sleeping).Should().Be(StateOf(stepped), $"step {step}, after {cycles} cycles");
        }

        slept.Should().BeGreaterThan(cycles / 20, "an idle drive sleeps");
        starts.Should().BeGreaterThan(0);
        stops.Should().BeGreaterThan(0);
        low.Should().BeGreaterThan(1000, "the drive answers the computer");
        differences.Should().Be(0, "it sends each bit at the same cycle");

        void Run(int length)
        {
            cycles += length;
            for (; length != 0; length--)
            {
                if (IsAsleep(sleeping)) { slept++; }
                StepCycle(sleeping);
                StepCycle(stepped);
                if (SerialOutput(sleeping) != SerialOutput(stepped)) { differences++; }
                if (!SerialOutput(stepped)) { low++; }
            }
        }

        // The computer's command to read sector 1 of D1:, at 19,200 baud. The drive runs its motor, reads and sends.
        void SendReadCommand()
        {
            int bit = (is1050 ? Atari1050.ClockHertz : Atari810.ClockHertz) / 19_200;
            Line(level: true, 20 * bit);
            foreach (int value in (ReadOnlySpan<int>)[0x31, 0x52, 0x01, 0x00, 0x84])
            {
                // A start bit, the byte from its low bit up, and a stop bit.
                for (int bits = (value << 1) | 0x200; bits != 0; bits >>= 1) { Line((bits & 1) != 0, bit); }
            }

            Line(level: true, 10 * bit);
            Set(sleeping, data: true, command: false);
            Set(stepped, data: true, command: false);
            Run(random.Next(200_000));
        }

        // Twelve seconds with nothing on the bus, long enough for the motor to stop.
        void Rest()
        {
            Set(sleeping, data: true, command: false);
            Set(stepped, data: true, command: false);
            Run(12 * (is1050 ? Atari1050.ClockHertz : Atari810.ClockHertz));
        }

        void Line(bool level, int length)
        {
            Set(sleeping, level, command: true);
            Set(stepped, level, command: true);
            Run(length);
        }
    }

    /// <summary>
    ///  With the motor stopped and nothing on the bus a drive goes to sleep, stays asleep, and wakes when it's looked at.
    /// </summary>
    /// <param name="is1050">Whether it's a 1050.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AnIdleDriveSleepsUntilLookedAt(bool is1050)
    {
        AtariDiskDrive drive = Drive(is1050, 'L');
        IsAsleep(drive).Should().BeTrue("it was switched on some time ago");
        IAtariDriveProcessor processor = (IAtariDriveProcessor)drive;
        ulong before = processor.CycleCount;
        IsAsleep(drive).Should().BeFalse();
        for (int cycle = 0; cycle < 10_000; cycle++) { StepCycle(drive); }
        IsAsleep(drive).Should().BeTrue();
        processor.CycleCount.Should().Be(before + 10_000);
    }

    /// <summary>
    ///  A machine whose drives may sleep boots a disk and runs exactly as one whose drives may not.
    /// </summary>
    /// <param name="kind">The drives.</param>
    [TestMethod]
    [DataRow(AtariDiskDriveKind.Atari810)]
    [DataRow(AtariDiskDriveKind.Atari1050)]
    public void AMachineRunsTheSame(AtariDiskDriveKind kind)
    {
        AtariMachine[] machines = [Machine(kind), Machine(kind)];
        foreach (AtariDiskDrive drive in machines[1].Drives) { Follow(drive); }
        for (int second = 0; second < 6; second++)
        {
            Parallel.ForEach(machines, machine => machine.RunFor(TimeSpan.FromSeconds(2)));
            machines[0].Processor.CycleCount.Should().Be(machines[1].Processor.CycleCount);
            machines[0].Processor.Registers.Should().Be(machines[1].Processor.Registers);
            byte[][] memory = [.. machines.Select(machine =>
                Enumerable.Range(0, 0xC000).Select(address => machine.Bus.Peek((ushort)address)).ToArray())];

            memory[0].AsSpan().SequenceEqual(memory[1]).Should().BeTrue($"RAM after {(second + 1) * 2} seconds");
            for (int drive = 0; drive < machines[0].Drives.Count; drive++)
            {
                StateOf(machines[0].Drives[drive]).Should().Be(StateOf(machines[1].Drives[drive]));
            }
        }
    }

    /// <summary>
    ///  Advancing a 6532's timer many clocks at once leaves it where that many single ones do, wherever it runs out.
    /// </summary>
    [TestMethod]
    public void TheTimerAdvancesAsItTicks()
    {
        Random random = new(7);
        Riot6532 advanced = new();
        Riot6532 ticked = new();
        for (int step = 0; step < 2000; step++)
        {
            if (random.Next(4) == 0)
            {
                int register = 0x14 | random.Next(4) | (random.Next(2) << 3);
                byte value = (byte)random.Next(4);
                advanced.Write(register, value);
                ticked.Write(register, value);
            }

            int clocks = random.Next(3) == 0 ? random.Next(3) : random.Next(700);
            advanced.Advance(clocks);
            for (int clock = 0; clock < clocks; clock++) { ticked.Tick(); }
            advanced.OutputVersion.Should().Be(ticked.OutputVersion);
            advanced.TimerCounting.Should().Be(ticked.TimerCounting);
            advanced.TimerExpired.Should().Be(ticked.TimerExpired);
            advanced.Peek(4).Should().Be(ticked.Peek(4), $"step {step}");

            // A read in the clock the timer ran out leaves its flag.
            if (random.Next(3) == 0) { advanced.Read(4).Should().Be(ticked.Read(4)); }
            advanced.TimerExpired.Should().Be(ticked.TimerExpired);
        }
    }

    private static AtariMachine Machine(AtariDiskDriveKind kind)
    {
        AtariMachine machine = new(AtariMachineTests.Roms(drive: kind), diskDrives: 2, driveKind: kind);
        AtariDisk disk = AtariDisk.Create();
        byte[] sector = new byte[128];

        // 60 boot sectors from $0700, which hold JMP $0706 at $0706: a few seconds of reading.
        ((ReadOnlySpan<byte>)[0x00, 60, 0x00, 0x07, 0x06, 0x07, 0x4C, 0x06, 0x07]).CopyTo(sector);
        disk.WriteSector(1, sector);
        machine.Drives[0].Insert(disk);
        return machine;
    }

    private static void Follow(AtariDiskDrive drive)
    {
        if (drive is Atari1050 atari1050)
        {
            atari1050.InstructionStarting = static () => { };
        }
        else
        {
            ((Atari810)drive).InstructionStarting = static () => { };
        }
    }

    private static string StateOf(AtariDiskDrive drive)
    {
        (Riot6532 riot, WesternDigitalFloppyDiskController fdc, byte[] ram) = drive is Atari1050 atari1050
            ? (atari1050.Riot, atari1050.Fdc, atari1050.Ram.ToArray())
            : (((Atari810)drive).Riot, ((Atari810)drive).Fdc, ((Atari810)drive).Ram.ToArray());

        IAtariDriveProcessor processor = (IAtariDriveProcessor)drive;
        ProcessorRegisters registers = processor.Registers;
        ProcessorCycle last = processor.LastCycle;
        return string.Join(
            ' ',
            processor.CycleCount,
            processor.Boundaries,
            $"{registers.ProgramCounter:X4} {registers.Accumulator:X2} {registers.X:X2} {registers.Y:X2}",
            $"{registers.StackPointer:X2} {registers.Status} {processor.IsInstructionBoundary}",
            $"{last.Number} {last.Operation} {last.Address:X4} {last.Value:X2}",
            $"{riot.Peek(0):X2} {riot.Peek(2):X2} {riot.Peek(4):X2} {riot.Peek(5):X2} {riot.InterruptRequested}",
            $"{fdc.Peek(0):X2} {fdc.Peek(1):X2} {fdc.Peek(2):X2} {fdc.Peek(3):X2} {fdc.InterruptRequest} {fdc.DataRequest}",
            $"{drive.Head} {drive.Activity} {SerialOutput(drive)}",
            Convert.ToHexString(ram),
            Convert.ToHexString(riot.Ram));
    }

    // A drive on its own.
    private static AtariDiskDrive Drive(bool is1050, char revision) => is1050
        ? new Atari1050(bus: null, number: 1, AtariMachineTests.Firmware1050(revision))
        : new Atari810(bus: null, number: 1, AtariMachineTests.Roms().DiskDrive);

    private static bool IsAsleep(AtariDiskDrive drive) =>
        drive is Atari1050 atari1050 ? atari1050.IsAsleep : ((Atari810)drive).IsAsleep;

    private static bool SerialOutput(AtariDiskDrive drive) =>
        drive is Atari1050 atari1050 ? atari1050.SerialOutput : ((Atari810)drive).SerialOutput;

    private static void Set(AtariDiskDrive drive, bool data, bool command)
    {
        if (drive is Atari1050 atari1050)
        {
            (atari1050.SerialInput, atari1050.CommandLine) = (data, command);
        }
        else
        {
            Atari810 atari810 = (Atari810)drive;
            (atari810.SerialInput, atari810.CommandLine) = (data, command);
        }
    }

    private static void StepCycle(AtariDiskDrive drive)
    {
        if (drive is Atari1050 atari1050)
        {
            atari1050.StepCycle();
        }
        else
        {
            ((Atari810)drive).StepCycle();
        }
    }
}
