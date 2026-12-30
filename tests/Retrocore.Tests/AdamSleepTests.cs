// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines.Coleco;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  Runs an Adam whose network's 6801s sleep while they wait beside one whose 6801s run every cycle.
/// </summary>
[TestClass]
public class AdamSleepTests
{
    /// <summary>
    ///  The network's line and the Z80 are the same in every cycle, and the 6801s are the same whenever they are looked
    ///  at, while disks, packs and write protection change. A look does not come before every wake, so the 6801s also
    ///  wake by themselves.
    /// </summary>
    /// <param name="boots">
    ///  Whether it is reset now and then, to boot what is in the drives, or left in SmartWriter, whose printer types.
    /// </param>
    [TestMethod]
    [Timeout(300_000)]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SleepingChangesNothing(bool boots)
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRoms(dataPack: true, disk: true, printer: true);
        AdamMachine sleeping = new(roms);
        AdamMachine awake = new(roms);
        KeepAwake(awake.Bus);
        Random random = new(6801);
        byte[] disk = new byte[AdamDiskFormat.SingleSidedLength];
        byte[] pack = new byte[AdamDataPack.ImageSize];
        random.NextBytes(disk);
        random.NextBytes(pack);

        const int Seconds = 24;
        int cycles = Seconds * ColecoTiming.ClockHertz;
        int action = ColecoTiming.ClockHertz / 2;
        int look = 1000;
        long[] slept = new long[5];
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            sleeping.StepCycle();
            awake.StepCycle();
            if (sleeping.Bus.Net.Level != awake.Bus.Net.Level
                || sleeping.Processor.Registers.PC != awake.Processor.Registers.PC
                || sleeping.Processor.IsBusReleased != awake.Processor.IsBusReleased)
            {
                Assert.Fail($"The machines differ in cycle {cycle}.");
            }

            if (cycle == look)
            {
                Count(sleeping.Bus, slept);
                Compare(sleeping.Bus, awake.Bus, cycle);
                look += random.Next(4) == 0 ? random.Next(1, 200) : random.Next(1, 40_000);
            }

            if (cycle == action)
            {
                int what = random.Next(boots ? 0 : 1, boots ? 5 : 9);
                char key = (char)random.Next('a', 'z' + 1);
                bool on = random.Next(2) == 0;
                Act(sleeping, what, key, on, disk, pack);
                Act(awake, what, key, on, disk, pack);
                action += random.Next(1, ColecoTiming.ClockHertz / 4);

                // What a change does at once shows for part of a loop's turn.
                look = cycle + random.Next(1, 250);
            }
        }

        AdamPrinterMechanism printed = Printer(sleeping.Bus).Mechanism;
        if (!boots) { printed.Strikes.Should().BeGreaterThan(5); }

        printed.Text.Should().Be(Printer(awake.Bus).Mechanism.Text);
        slept.Should().OnlyContain(count => count > 100);
    }

    /// <summary>
    ///  A disk drive's 6801 reads the status in every turn of its waiting loop, with no drive selected. It is as if awake
    ///  while the motor runs, after it stops, after a command, and when the disk's write protection changes.
    /// </summary>
    [TestMethod]
    [Timeout(300_000)]
    public void DiskStatusIsAsRead()
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRoms(disk: true);
        AdamMachine sleeping = new(roms);
        AdamMachine awake = new(roms);
        _ = Disk(awake.Bus).Processor.Processor;
        Random random = new(2793);
        Run(cycles: ColecoTiming.ClockHertz);
        FloppyDisk[] disks = [new(), new()];
        Disk(sleeping.Bus).Insert(disks[0]);
        Disk(awake.Bus).Insert(disks[1]);
        Run(cycles: ColecoTiming.ClockHertz / 10);

        // A restore, whose end interrupts, given by neither 6801: the look wakes the sleeping one, which is then told.
        Look(cycles: 1);
        Disk(sleeping.Bus).Processor.ForgetLoop();
        Disk(sleeping.Bus).Chip.Write(0, 0);
        Disk(awake.Bus).Chip.Write(0, 0);
        for (int look = 0; look < 20_000; look++) { Look(random.Next(1, 2000)); }

        int slept = 0;
        for (int change = 0; change < 400; change++)
        {
            Run(random.Next(2000, 4000));
            if (Disk(sleeping.Bus).Processor.IsAsleep) { slept++; }
            foreach (FloppyDisk disk in disks) { disk.IsWriteProtected = !disk.IsWriteProtected; }

            Look(random.Next(1, 600));
        }

        slept.Should().BeGreaterThan(200);

        void Look(int cycles)
        {
            Run(cycles);
            State(Disk(sleeping.Bus).Processor).Should().Be(State(Disk(awake.Bus).Processor));
        }

        void Run(int cycles)
        {
            sleeping.Run((ulong)cycles);
            awake.Run((ulong)cycles);
        }
    }

    private static void Act(AdamMachine machine, int what, char key, bool on, byte[] disk, byte[] pack)
    {
        AdamDiskController drive = Disk(machine.Bus);
        AdamDataPackDrive tape = DataPack(machine.Bus).Drives[0];
        switch (what)
        {
            case 0: machine.Bus.Reset(game: false); break;
            case 1: drive.Insert(on ? AdamDiskFormat.Read(disk) : null); break;
            case 2: drive.Disk?.IsWriteProtected = on; break;
            case 3 when on: tape.Insert(new AdamDataPack(pack)); break;
            case 3: tape.Eject(); break;
            default: machine.Bus.Typing.Type(key); break;
        }
    }

    // A look at the processor itself keeps a 6801 from sleeping from then on.
    private static void KeepAwake(AdamBus bus)
    {
        _ = bus.Master.Processor;
        _ = DataPack(bus).Processor.Processor;
        _ = Printer(bus).Processor.Processor;
        _ = Disk(bus).Processor.Processor;
        _ = Disk2(bus).Processor.Processor;
    }

    private static void Count(AdamBus bus, long[] slept)
    {
        int index = 0;
        foreach (IM6801View chip in Chips(bus)) { slept[index++] += chip.IsAsleep ? 1 : 0; }
    }

    private static IM6801View[] Chips(AdamBus bus) =>
        [bus.Master, DataPack(bus).Processor, Printer(bus).Processor, Disk(bus).Processor, Disk2(bus).Processor];

    private static void Compare(AdamBus sleeping, AdamBus awake, int cycle)
    {
        IM6801View[] chips = Chips(sleeping);
        IM6801View[] others = Chips(awake);
        for (int index = 0; index < chips.Length; index++)
        {
            string at = $"chip {index} in cycle {cycle}";
            chips[index].CycleCount.Should().Be(others[index].CycleCount, at);
            State(chips[index]).Should().Be(State(others[index]), at);
            chips[index].CycleCount.Should().Be(others[index].CycleCount, at);
        }
    }

    private static string State(IM6801View chip)
    {
        M6800Registers registers = chip.Registers;
        Cpu.ProcessorCycle last = chip.LastCycle;
        byte[] memory = new byte[0x100];
        for (int address = 0; address < memory.Length; address++) { memory[address] = chip.Peek((ushort)address); }
        return $"{registers.PC:X4} {registers.S:X4} {registers.X:X4} {registers.A:X2} {registers.B:X2} {registers.CC:X2} "
            + $"{chip.IsInstructionBoundary} {chip.FetchedOpcode} {chip.IsTakingInterrupt} "
            + $"{last.Operation} {last.Address:X4} {last.Value:X2} {Convert.ToHexString(memory)}";
    }

    private static AdamDataPackController DataPack(AdamBus bus) => bus.DataPack ?? throw new InvalidOperationException();

    private static AdamPrinter Printer(AdamBus bus) => bus.Printer ?? throw new InvalidOperationException();

    private static AdamDiskController Disk(AdamBus bus) => bus.Disk ?? throw new InvalidOperationException();

    private static AdamDiskController Disk2(AdamBus bus) => bus.Disk2 ?? throw new InvalidOperationException();
}
